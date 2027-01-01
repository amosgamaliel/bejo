import test from "node:test";
import assert from "node:assert/strict";
import { closing, vehicle, categories, publicEntry } from "./domain";
import { dashboard } from "./domain";
const day = "2026-12-23",
  menus = [
    {
      id: "a",
      data: {
        unit: "potong",
        salesUnit: "potong",
        name: "Ayam",
        history: [{ date: day, hpp: 10000 }],
      },
    },
    { id: "b", data: { name: "Lainnya", history: [] } },
  ];
const i = {
  menu: "a",
  price: 17000,
  start: 169,
  add: 0,
  left: 30,
  sold: 135,
  damaged: 0,
  adjust: 0,
};
const d = {
  items: [i, { ...i, menu: "b", price: 4165000, start: 1, sold: 1, left: 0 }],
  expenses: [529, 930, 1148, 505, 1280, 1796].map((v, j) => ({
    category: categories[j],
    name: "Contoh",
    amount: v * 1000,
    source: "Kas",
    operating: !j,
  })),
  payments: [4738, 171, 2502].map((v) => ({ name: "Tes", amount: v * 1000 })),
  meals: [],
  discount: 0,
  fee: 0,
  note: "Periksa",
};
test("Formulir 23 Desember", () => {
  const c = closing(d, menus, day),
    r = c.result;
  assert.deepEqual(
    [r.paid, r.out, r.remaining, r.gap, r.profit],
    [7411000, 6188000, 1223000, 951000, null],
  );
  assert.match(r.warnings[0], /stok 4/);
  assert.throws(() => closing({ ...d, note: "" }, menus, day));
  assert.equal(publicEntry({ data: c }, false).data.items[0].hpp, undefined);
  assert.equal(
    dashboard([{ kind: "closings", date: day, data: c }], {
      from: day,
      to: day,
    }).profit,
    null,
  );
});
test("HPP terkunci dan konsumsi", () => {
  const raw = {
    ...d,
    items: [i],
    payments: [{ name: "Kas", amount: 2295000 }],
    meals: [{ name: "Ani", qty: 4, menu: "a" }],
  };
  const c = closing(raw, menus, day);
  assert.equal(c.result.profit, 2295000 - 1350000 - 40000 - 529000);
  assert.deepEqual(c.result.warnings, []);
  const edited = structuredClone(menus);
  edited[0].data.history[0].hpp = 12000;
  assert.equal(
    closing(raw, edited, day, { date: day, data: c }).result.profit,
    c.result.profit,
  );
});
test("Titipan, pengembalian, penjualan", () => {
  const ledger = ["Deposit", "Perbaikan", "Perbaikan"].map((kind, j) => ({
    kind,
    name: "AC",
    date: day,
    amount: [5000000, 750000, 500000][j],
  }));
  const v = {
    brand: "Toyota",
    model: "A",
    type: "X",
    plate: "B",
    color: "Red",
    year: 2020,
    km: 200,
    seller: "B",
    buy: 100000000,
    broker: 0,
    extra: 0,
    travel: 0,
    ledger,
    status: "Perbaikan",
  };
  const r = vehicle(v, day).result;
  assert.deepEqual([r.balance, r.capital], [3750000, 101250000]);
  ledger.push({
    kind: "Pengembalian",
    name: "Sisa",
    date: day,
    amount: 3750000,
  });
  const s = vehicle(
    {
      ...v,
      status: "Terjual",
      buyer: "A",
      sell: 110000000,
      saleDate: "2026-12-25",
      saleBroker: 500000,
      saleTravel: 0,
      saleExtra: 0,
    },
    day,
  ).result;
  assert.deepEqual([s.balance, s.profit, s.days], [0, 8250000, 2]);
});

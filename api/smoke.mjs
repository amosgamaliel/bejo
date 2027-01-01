// Hanya untuk database uji yang baru dibuat.
import assert from "node:assert/strict";
import { randomUUID } from "node:crypto";
const base = "http://127.0.0.1:3000/v1/";
async function req(path, token, body, status = body ? 201 : 200) {
  const r = await fetch(base + path, {
    method: body ? "POST" : "GET",
    headers: {
      "Content-Type": "application/json",
      Authorization: "Bearer " + token,
    },
    body: JSON.stringify(body),
  });
  const data = await r.json();
  assert.equal(r.status, status, path + " " + JSON.stringify(data));
  return data;
}
const login = async (id) =>
  (
    await req("auth/login", "", {
      login: id,
      password:
        id === "owner" ? process.env.OWNER_PASSWORD : process.env.DEMO_PASSWORD,
    })
  ).token;
const owner = await login("owner"),
  staff = await login("ayam"),
  cars = await login("mobil");
await req("dashboard", staff, undefined, 403);
await req("users", staff, undefined, 403);
const day = "2026-12-23",
  branch = "branches:ayam";
const menu = {
  id: "menus:0",
  version: 1,
  date: day,
  branch,
  key: randomUUID(),
  reason: "Setup",
  data: {
    name: "Ayam",
    unit: "potong",
    salesUnit: "potong",
    price: 17000,
    hpp: 10000,
  },
};
await req("menus", owner, menu);
assert(!JSON.stringify(await req("menus", staff)).includes("hpp"));
const payload = {
  version: 0,
  key: randomUUID(),
  date: day,
  branch,
  data: {
    items: [
      {
        menu: menu.id,
        start: 1,
        add: 0,
        left: 0,
        adjust: 0,
        damaged: 0,
        sold: 1,
        price: 17000,
      },
    ],
    expenses: [],
    payments: [{ name: "Kas", amount: 17000 }],
    meals: [],
    discount: 0,
    fee: 0,
  },
};
await req("closings", cars, payload, 403);
const first = await req("closings", staff, payload);
assert.equal(first.data.result, undefined);
assert.equal(first.data.items[0].hpp, undefined);
assert.equal((await req("closings", staff, payload)).id, first.id);
await req("closings", staff, { ...payload, key: randomUUID() }, 409);
await req(
  "closings",
  staff,
  { ...payload, version: 1, key: randomUUID() },
  403,
);
const board = () => req("dashboard?from=" + day + "&to=" + day, owner);
assert.equal((await board()).profit, 7000);
await req("menus", owner, {
  ...menu,
  key: randomUUID(),
  version: 2,
  data: { ...menu.data, hpp: 15000 },
});
assert.equal((await board()).profit, 7000);
await req("closings", owner, {
  ...payload,
  key: randomUUID(),
  reason: "Biaya platform",
  version: 1,
  data: { ...payload.data, fee: 500 },
});
assert.equal((await board()).profit, 6500);
assert.equal((await req("reports/audit?id=" + first.id, owner)).length, 2);
for (const ext of ["pdf", "xlsx"]) {
  const r = await fetch(
    base + "reports/" + ext + "?from=" + day + "&to=" + day,
    { headers: { Authorization: "Bearer " + owner } },
  );
  assert.equal(r.status, 200);
  assert((await r.arrayBuffer()).byteLength > 500);
}
console.log("Akses, kirim ulang, koreksi, rekap dan ekspor lulus.");

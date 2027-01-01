export class InvalidInput extends Error {
  statusCode = 400;
}
export const categories = [
  "Pengeluaran malam",
  "Belanja malam",
  "Belanja sayuran",
  "Barang lain",
  "Belanja gudang",
  "Ayam dan sate-satean",
];
export function check(ok: any, msg = "Data tidak valid") {
  if (!ok) throw new InvalidInput(msg);
}
export function str(v: any) {
  check(
    typeof v === "string" && !!v.trim() && v.length <= 1000,
    "Isian wajib belum lengkap",
  );
  return v.trim();
}
export function date(v: string) {
  check(
    /^\d{4}-\d\d-\d\d$/.test(v) &&
      Number.isFinite(Date.parse(v)) &&
      new Date(v).toISOString().startsWith(v),
    "Tanggal tidak valid",
  );
  return v;
}
function safe(n: number) {
  check(Number.isSafeInteger(n), "Nilai di luar batas");
  return n;
}
export function num(v: any, min = 0) {
  check(safe(v) >= min, "Jumlah tidak valid");
  return v as number;
}
function rows(v: any): any[] {
  check(Array.isArray(v) && v.length <= 500);
  return v;
}
export function sum(a: any[], fn: (x: any) => number) {
  return a.reduce((s, x) => safe(s + fn(x)), 0);
}
export function price(menu: any, day: string) {
  return menu.data.history
    .filter((h) => h.date <= day)
    .sort((a, b) => b.date.localeCompare(a.date))[0];
}
export function closing(d: any, menus: any[], day: string, previous?: any) {
  const meal: Record<string, number> = Object.create(null);
  for (const m of rows(d.meals)) {
    str(m.name);
    str(m.menu);
    meal[m.menu] = (meal[m.menu] || 0) + num(m.qty, 1);
  }
  const warnings: string[] = [];
  let complete = true,
    cost = 0,
    loss = 0,
    ops = 0;
  const seen = new Set();
  const items = rows(d.items).map((i) => {
    const menu = menus.find((m) => m.id === i.menu);
    check(menu && !seen.has(i.menu), "Menu tidak dikenal atau ganda");
    seen.add(i.menu);
    const p = price(menu, day);
    const saved =
      previous?.date === day
        ? previous.data.items.find((x) => x.menu === i.menu)
        : null;
    const hpp = saved ? saved.hpp : (p?.hpp ?? null);
    const eaten = meal[i.menu] || 0;
    const qty = num(i.sold),
      damaged = num(i.damaged),
      adjust = num(i.adjust, -1000000);
    const sub = safe(qty * num(i.price));
    const gap =
      num(i.start) + num(i.add) + adjust - num(i.left) - qty - eaten - damaged;
    if (damaged || adjust) str(i.reason);
    if (menu.data.unit === menu.data.salesUnit && gap)
      warnings.push(menu.data.name + " • selisih stok " + gap);
    if ((qty || damaged || eaten) && hpp == null) complete = false;
    cost = safe(cost + qty * (hpp ?? 0));
    loss = safe(loss + (eaten + damaged) * (hpp ?? 0));
    return {
      ...i,
      name: menu.data.name,
      hpp,
      eaten,
      sub,
      contribution: hpp == null ? null : safe(sub - qty * hpp),
    };
  });
  check(
    Object.keys(meal).every((id) => seen.has(id)),
    "Tambahkan menu konsumsi ke stok",
  );
  const expenses = rows(d.expenses).map((e) => {
    check(categories.includes(e.category));
    str(e.name);
    str(e.source);
    check(typeof e.operating === "boolean");
    const amount = e.qty ? safe(num(e.qty, 1) * num(e.price)) : num(e.amount);
    if (e.operating) ops = safe(ops + amount);
    return { ...e, amount };
  });
  const paid = sum(rows(d.payments), (p) => {
    str(p.name);
    return num(p.amount);
  });
  const sales = sum(items, (i) => i.sub),
    out = safe(sum(expenses, (e) => e.amount) + num(d.fee));
  const gap = safe(paid - sales + num(d.discount));
  if (gap) {
    complete = false;
    warnings.push("Selisih omzet Rp " + gap.toLocaleString("id-ID"));
  }
  if (warnings.length)
    check(
      d.note?.trim(),
      "Jelaskan selisih sebelum kirim • " + warnings.join(", "),
    );
  const gross = safe(paid - cost);
  return {
    ...d,
    expenses,
    items,
    result: {
      sales,
      paid,
      out,
      gap,
      warnings,
      remaining: paid - out,
      complete,
      gross: complete ? gross : null,
      profit: complete ? safe(gross - ops - loss - d.fee) : null,
      loss,
      ops,
      cost,
    },
  };
}
export const states = ["Pembelian", "Perbaikan", "Siap Dijual", "Terjual"];
export function vehicle(d: any, day: string) {
  for (const f of ["brand", "model", "type", "plate", "color", "seller"])
    str(d[f]);
  num(d.year, 1886);
  num(d.km);
  check(states.includes(d.status));
  let balance = 0,
    repair = 0,
    last = date(day);
  const ledger = rows(d.ledger).map((l) => {
    check(date(l.date) >= last, "Urutkan tanggal buku perbaikan");
    last = l.date;
    str(l.name);
    check(["Deposit", "Perbaikan", "Pengembalian"].includes(l.kind));
    const n = num(l.amount, 1);
    if (l.kind === "Perbaikan") repair = safe(repair + n);
    balance = safe(balance + (l.kind === "Deposit" ? n : -n));
    check(balance >= 0, "Dana titipan tidak cukup");
    return { ...l, balance };
  });
  const capital = safe(
    num(d.buy, 1) + num(d.broker) + num(d.travel) + num(d.extra) + repair,
  );
  let revenue = 0,
    net = 0,
    profit = 0,
    days = 0;
  if (d.status === "Terjual") {
    check(date(d.saleDate) >= last, "Tanggal jual terlalu awal");
    str(d.buyer);
    revenue = num(d.sell, 1);
    net = safe(
      revenue - num(d.saleBroker) - num(d.saleTravel) - num(d.saleExtra),
    );
    profit = safe(net - capital);
    days = (Date.parse(d.saleDate) - Date.parse(day)) / 86400000;
  }
  return {
    ...d,
    ledger,
    result: {
      balance,
      repair,
      capital,
      revenue,
      net,
      profit,
      days,
      margin: revenue ? Number(((100 * profit) / revenue).toFixed(2)) : 0,
    },
  };
}
export function publicEntry(e: any, owner: boolean) {
  const data = structuredClone(e.data);
  delete data.hash;
  if (!owner) {
    delete data.result;
    for (const i of data.items || []) {
      delete i.hpp;
      delete i.contribution;
    }
    for (const h of data.history || []) delete h.hpp;
  }
  return { ...e, data };
}

function group(rows: any[], key, value) {
  const m = new Map<string, number>();
  for (const row of rows) m.set(key(row), (m.get(key(row)) || 0) + value(row));
  return [...m]
    .map(([name, value]) => ({ name, value }))
    .sort((a, b) => b.value - a.value);
}
export function dashboard(all: any[], q) {
  const from = date(q.from),
    to = date(q.to);
  check(from <= to);
  const inside = (d) => d >= from && d <= to;
  const entries = all.filter((e) => !q.branch || e.branch === q.branch);
  const branches = entries.filter((e) => e.kind === "branches");
  const cars = entries.filter((e) => e.kind === "vehicles"),
    active = cars.filter((e) => !e.data.result.revenue);
  const sold = cars.filter(
    (e) => e.data.result.revenue && inside(e.data.saleDate),
  );
  const food = entries.filter((e) => e.kind === "closings" && inside(e.date));
  const items = food.flatMap((e) => e.data.items);
  const data = [...sold, ...food]
    .map((e) => ({
      date: e.kind === "vehicles" ? e.data.saleDate : e.date,
      name: branches.find((b) => b.id === e.branch)?.data.name,
      ref: e.data.plate || "Tutup kas",
      revenue: e.data.result.revenue ?? e.data.result.paid,
      profit: e.data.result.profit,
    }))
    .sort((a, b) => b.date.localeCompare(a.date));
  const carProfit = sum(sold, (e) => e.data.result.profit),
    carSales = sum(sold, (e) => e.data.result.revenue);
  const paid = sum(food, (e) => e.data.result.paid),
    out = sum(food, (e) => e.data.result.out);
  const complete = food.every((e) => e.data.result.complete);
  const foodProfit = complete ? sum(food, (e) => e.data.result.profit) : null;
  const warnings = food.flatMap((e) =>
    e.data.result.warnings.map((w) => e.date + " • " + e.branch + " • " + w),
  );
  for (const b of branches)
    if (
      b.data.type === "closings" &&
      !food.some((e) => e.branch === b.id && e.date === to)
    )
      warnings.push(b.data.name + " belum tutup kas • " + to);
  for (const e of active)
    if (Date.parse(to) - Date.parse(e.date) > 30 * 86400000)
      warnings.push(e.data.plate + " tersimpan lebih dari 30 hari");
  return {
    from,
    to,
    data,
    warnings,
    revenue: paid + carSales,
    profit: complete ? carProfit + foodProfit : null,
    complete,
    active: active.length,
    repairing: active.filter((e) => e.data.status === "Perbaikan").length,
    ready: active.filter((e) => e.data.status === "Siap Dijual").length,
    sold: sold.length,
    capital: sum(active, (e) => e.data.result.capital),
    deposit: sum(cars, (e) => e.data.result.balance),
    repairs: sum(cars, (e) => e.data.result.repair),
    carProfit,
    carSales,
    margin: carSales ? +((100 * carProfit) / carSales).toFixed(2) : 0,
    paid,
    out,
    remaining: paid - out,
    gross: complete ? sum(food, (e) => e.data.result.gross) : null,
    foodProfit,
    trend: group(
      data,
      (x) => x.date,
      (x) => x.revenue,
    ).sort((a, b) => a.name.localeCompare(b.name)),
    comparison: group(
      data,
      (x) => x.name,
      (x) => x.revenue,
    ),
    top: group(
      items,
      (i) => i.name,
      (i) => i.sold,
    ),
    contribution: group(
      items.filter((i) => i.contribution != null),
      (i) => i.name,
      (i) => i.contribution,
    ),
    costs: group(
      food.flatMap((e) => [
        ...e.data.expenses,
        { category: "Platform", amount: e.data.fee },
      ]),
      (x) => x.category,
      (x) => x.amount,
    ),
    payments: group(
      food.flatMap((e) => e.data.payments),
      (x) => x.name,
      (x) => x.amount,
    ),
  };
}

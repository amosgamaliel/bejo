 // Run from Bejo with Get-Content -Raw api/seed-demo.cjs | docker compose exec -T api node
// Local demo only. An optional DEMO_END (YYYY-MM-DD) pins the last completed day.
const { PrismaClient } = require("@prisma/client");
const { closing, vehicle, dashboard, date, price } = require("./dist/domain");
const assert = require("node:assert/strict");
const db = new PrismaClient();
const today = new Date().toLocaleDateString("sv-SE", {timeZone:"Asia/Jakarta"});
const end = date(process.env.DEMO_END || new Date(Date.parse(today)-86400000).toISOString().slice(0,10));
const day = i => new Date(Date.parse(end)+(i-13)*86400000).toISOString().slice(0,10);
const food = "branches:ayam", cars = "branches:mobil";
const tag = "Demo Bejo 14 hari";
// Adapted from Wachi POS AyamBakarDemoTransactionSeeder. Quantities use Bejo's selling units.
// Name, normal daily sales, selling price, simulated cost per serving.
const menu = [
  ["Ayam",174,18000,10900], ["Bebek",14,29000,18200],
  ["Lele",59,13000,7300], ["Nila",26,22000,13500],
  ["Ati ampela",23,6000,3500], ["Sate usus",31,4000,2300],
  ["Sate kulit",85,5000,3100], ["Tahu",51,2000,950],
  ["Tempe",49,2000,900], ["Nasi",240,5000,2100],
  ["Terong",42,5000,2200], ["Kangkung",15,8000,3600],
  ["Pete",18,7000,4200], ["Telur",70,5000,2400]
];
const variance = [-28,-17,8,22,-9,31,-23,0,14,-5,34,-31,18,-12];

function kitchen(i, menus, previous) {
  // Keep the original busy/quiet pattern within Rp6–9M per day.
  const factor = .975 + variance[i]/210;
  const meals = [{name:"Tim dapur",menu:menus[0].id,qty:3},
                 {name:"Tim dapur",menu:menus[9].id,qty:3}];
  const items = menus.map((m,j)=>{
    const sold = Math.round(menu[j][1]*factor*(.94+((i*3+j*5)%13)/100));
    const start = previous?.data.items.find(x=>x.menu===m.id)?.left ?? 0;
    const left = j===9 ? 0 : (i+j)%5;
    const damaged = j===0 && i%4===2 ? 2 : 0;
    const eaten = meals.find(x=>x.menu===m.id)?.qty ?? 0;
    return {menu:m.id,price:price(m,day(i)).price,start,left,sold,damaged,adjust:0,
      add:sold+damaged+eaten+left-start,reason:damaged?"Gosong saat dibakar":""};
  });
  const discount = i%3===0 ? 75000 : 0;
  const paid = items.reduce((s,x)=>s+x.price*x.sold,0)-discount;
  const online = Math.round(paid*(12+i%6)/100000)*1000;
  const qris = Math.round(paid*(27+i%9)/100000)*1000;
  const payments = [{name:"Tunai",amount:paid-online-qris},{name:"QRIS",amount:qris},
                    {name:"Gojek/GoFood",amount:online}];
  const expenses = [
    ["Ayam dan sate-satean","Ayam potong",items[0].add,8200],
    ["Ayam dan sate-satean","Sate dan ati",items[4].add+items[5].add+items[6].add,2600],
    ["Belanja malam","Lele, nila dan bebek",1,Math.round(940*factor)*1000],
    ["Belanja sayuran","Cabai, tomat dan lalapan",1,Math.round(530*factor)*1000],
    ["Barang lain","Telur",items[13].add,2000],
    ["Belanja gudang","Beras, minyak dan bumbu",1,Math.round(650*factor)*1000],
    ["Pengeluaran malam","Gas",2+i%2,35000,true],
    ["Pengeluaran malam","Upah tim",1,480000,true],
    ["Pengeluaran malam","Air dan kebersihan",1,81000,true]
  ].map(([category,name,qty,price,operating=false])=>({category,name,qty,price,operating,source:"Kas"}));
  const result = closing({items,meals,payments,discount,expenses,fee:Math.round(online*.2),
    note:tag+" • "+(discount?"Promo makan siang":"Tutup kas malam")},menus,day(i));
  assert(result.result.complete && !result.result.warnings.length);
  assert(result.result.paid>=6000000 && result.result.paid<=9000000);
  return result;
}

// Purchase day, sale day, vehicle, year, purchase and sale in millions, repair in thousands.
const fleet = [
  [0,4,"Toyota","Avanza","G",2019,144,158,2100],
  [1,9,"Honda","Brio","Satya E",2021,139,151,1200],
  [5,13,"Suzuki","Ertiga","GX",2020,151,166,3000],
  [7,null,"Toyota","Innova","V",2018,225,0,2400],
  [10,null,"Daihatsu","Sigra","R",2022,107,0,950],
  [12,null,"Honda","Jazz","RS",2017,164,0,1300],
  [13,null,"Mitsubishi","Xpander","Sport",2021,195,0,0]
];
// Randomized once so repeat runs and resets keep the same fictional plates.
const plates = ["B 1914 PSM","D 1378 AGI","AB 1498 KW","AD 1341 BU","H 1655 FC","L 1349 RZ","F 1407 AB"];
function showroom([start,sale,brand,model,type,year,buy,sell,cost],i) {
  const status = sell?"Terjual":i===3?"Siap Dijual":cost?"Perbaikan":"Pembelian";
  const ledger = [];
  if(cost) {
    ledger.push({date:day(start),kind:"Deposit",name:"Titipan bengkel",amount:4000000},
      {date:day(start+1),kind:"Perbaikan",name:["Servis kaki-kaki","Poles bodi","Ban dan rem"][i%3],amount:cost*1000});
    if(sell || i===3) ledger.push({date:day(start+2),kind:"Pengembalian",name:"Sisa titipan",amount:4000000-cost*1000});
  }
  return vehicle({brand,model,type,year,plate:plates[i],status,ledger,
    color:["Hitam","Putih","Silver"][i%3],km:83000-5100*i,seller:"Mitra demo "+(i+1),
    buy:buy*1e6,broker:1000000,travel:450000,extra:250000,note:tag,
    buyer:sell?"Pembeli demo "+(i+1):"",saleDate:sell?day(sale):"",sell:sell*1e6,
    saleBroker:sell?1000000:0,saleTravel:sell?300000:0,saleExtra:0},day(start));
}

async function seed(tx) {
  assert(process.env.DEMO_PASSWORD && end<today, "Requires demo mode and completed days");
  const rows = await tx.entry.findMany({where:{branch:{in:[food,cars]},kind:{in:["menus","closings","vehicles","branches"]}}});
  const entries = new Map(rows.map(e=>[e.id,e]));
  assert(entries.get(food)?.data.type==="closings" && entries.get(cars)?.data.type==="vehicles");
  const menus = menu.map(([name,,price,hpp])=>{
    const m = rows.find(e=>e.kind==="menus" && e.branch===food && e.data.name===name);
    assert(m,"Missing menu "+name);
    // Apply simulated costs to demo snapshots only, never to live menu history.
    return {...m,data:{...m.data,history:[{date:day(0),price,hpp}]}};
  });
  const created = [];
  function add(id,kind,branch,date,data) {
    const e = {id,kind,branch,date,data,version:1};
    created.push(e);
    entries.set(id,e);
  }
  const key = i=>"closings:"+food+":"+day(i);
  let updated = 0;
  for(let i=0;i<14;i++) {
    const old = entries.get(key(i));
    if(old) {
      // Explicit one-time upgrade only for untouched original seed snapshots.
      if(process.env.RESCALE_DEMO !== "1" || ![1,2].includes(old.version)) continue;
      const keyPrefix = old.version===1 ? "demo14/" : "demo14-scale/";
      const original = await tx.change.findUnique({where:{key:keyPrefix+old.id}});
      if(original?.actor !== "demo:seed" ||
         !require("node:util").isDeepStrictEqual(original.snapshot,old)) continue;
      const data = kitchen(i,menus,entries.get(key(i-1)));
      if(require("node:util").isDeepStrictEqual(data,old.data)) continue;
      const version = old.version+1;
      const snapshot = await tx.entry.update({where:{id:old.id,version:old.version},data:{data,version}});
      await tx.change.create({data:{key:"demo14-daily/"+old.id,actor:"demo:seed",
        entry:old.id,version,reason:"Target omzet demo harian",snapshot}});
      entries.set(old.id,snapshot);
      updated++;
      continue;
    }
    add(key(i),"closings",food,day(i),kitchen(i,menus,entries.get(key(i-1))));
  }
  for(const [i,car] of fleet.entries()){
    const id = "vehicles:demo-bejo-"+(i+1);
    const old=entries.get(id);
    if(rows.some(e=>e.kind==="vehicles" && e.data.plate===plates[i])) continue;
    if(!old){
      add(id,"vehicles",cars,day(car[0]),showroom(car,i));
      continue;
    }
    if(old.data.plate!=="DEMO "+(1001+i) || old.data.note!==tag) continue;
    const original=await tx.change.findUnique({where:{key:"demo14/"+id}});
    if(original?.actor!=="demo:seed") continue;
    const version=old.version+1;
    const snapshot=await tx.entry.update({where:{id,version:old.version},
      data:{version,data:{...old.data,plate:plates[i]}}});
    await tx.change.create({data:{key:"demo14-plate/"+id,actor:"demo:seed",entry:id,
      reason:"Nomor polisi simulasi",version,snapshot}});
    entries.set(id,snapshot);
    updated++;
  }
  const b = dashboard([...entries.values()],{from:day(0),to:end});
  assert.equal(b.trend.length,14);
  if(created.length) {
    await tx.entry.createMany({data:created});
    await tx.change.createMany({data:created.map(e=>({
      key:"demo14/"+e.id,actor:"demo:seed",entry:e.id,version:1,reason:tag,
      at:new Date(),snapshot:e
    }))});
  }
  const daily = Array.from({length:14},(_,i)=>entries.get(key(i)).data.result.paid);
  console.log(JSON.stringify({updated,daily,created:created.length,from:b.from,to:end,days:b.trend.length,
    paid:b.paid,out:b.out,foodProfit:b.foodProfit,carProfit:b.carProfit,sold:b.sold,
    active:b.active,revenue:b.revenue,profit:b.profit,warnings:b.warnings}));
}
db.$transaction(seed,{isolationLevel:"Serializable"}).catch(e=>{
  console.error(e); process.exitCode=1;
}).finally(()=>db.$disconnect());

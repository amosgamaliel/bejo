const {PGlite}=require('@electric-sql/pglite')
const fs=require('node:fs')
const assert=require('node:assert/strict')
async function verify(){
 const pg=new PGlite()
 await pg.waitReady
 await pg.exec(fs.readFileSync('prisma/migrations/001_init/migration.sql','utf8'))
 let {rows}=await pg.query("select tablename from pg_tables where schemaname='public' order by tablename")
 assert.deepEqual(rows.map(x=>x.tablename),['Attachment','Change','Entry','Session'])
 await pg.exec("INSERT INTO \"Entry\" VALUES ('menus:1','menus','branch:1','2026-12-23',1,'{}')")
 const data=await pg.dumpDataDir()
 await pg.close()
 const copy=await PGlite.create({loadDataDir:data})
 assert.equal((await copy.query('select * from "Entry"')).rows[0].id,'menus:1')
 await copy.close()
 console.log('SQL + restore PGlite OK')
}
verify().catch(e=>{console.error(e);process.exitCode=1})

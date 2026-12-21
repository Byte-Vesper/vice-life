import {DatabaseSync} from 'node:sqlite';
import fs from 'node:fs';
import assert from 'node:assert/strict';
const server=fs.readFileSync('resources/dealership/server.luau','utf8');
const sql=new DatabaseSync(':memory:');
try{
  sql.exec(server.match(/"(CREATE TABLE IF NOT EXISTS showroom_trades[^"]+)"/)[1]);
  const statements=[...server.matchAll(/query="([^"]+)"/g)].map(m=>m[1]);
  sql.prepare(statements.find(s=>s.startsWith('INSERT'))).run('owner','ticket','buy','newcar',1000);
  assert.equal(sql.prepare('SELECT phase FROM showroom_trades').get().phase,'pending');
  sql.prepare(statements.find(s=>s.startsWith('UPDATE'))).run('owner','ticket');
  assert.equal(sql.prepare('SELECT phase FROM showroom_trades').get().phase,'committed');
  sql.prepare(statements.find(s=>s.startsWith('DELETE'))).run('owner');
  assert.equal(sql.prepare('SELECT COUNT(*) AS n FROM showroom_trades').get().n,0);
}finally{sql.close();}
console.log('PASS: actual showroom SQL pending, committed and resolved records');

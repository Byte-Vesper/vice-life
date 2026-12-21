import fs from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import assert from 'node:assert/strict';
const book=fs.readFileSync('resources/vice-places/pin-book.luau','utf8');
const regular=fs.readFileSync('resources/vice-places/sunset-store.luau','utf8');
const db=new DatabaseSync(':memory:');
const sql=key=>db.prepare(book.match(new RegExp('local '+key+'="([^"]+)"'))[1]);
const tx=fn=>{db.exec('BEGIN');try{fn();db.exec('COMMIT')}catch(e){db.exec('ROLLBACK');throw e}};
try{
  for(const [,q] of regular.matchAll(/"(CREATE TABLE [^"]+)"/g))db.exec(q);
  db.exec("INSERT INTO sunset_games VALUES ('game1',7,'pier','first'); INSERT INTO sunset_scores VALUES ('game1',1,29,'unchanged'); INSERT INTO sunset_album VALUES ('a','water')");
  for(let i=0;i<2;i++){sql('CREATE').run();sql('SEAL').run()}
  const put=(a,b,id,p)=>sql('PUT').run(a,b,id,p);
  put('a','b','first','remembered');put('a','c','another','private');
  assert.throws(()=>put('b','a','reversed','bad'),/CHECK/);
  assert.throws(()=>put('b','c','first','bad'),/UNIQUE/);
  put('a','b','first','won');
  assert.throws(()=>tx(()=>{sql('REMOVE').run('a','b','first');sql('END').run('game1');put('c','c','x','bad')}),/CHECK/);
  assert.equal(sql('READ').all().length,2);
  assert.equal(sql('READ').all().find(r=>r.card==='first').payload,'won');
  put('a','b','new','replacement');sql('REMOVE').run('a','b','first');
  assert.equal(sql('READ').all().length,2);
  tx(()=>{sql('REMOVE').run('a','b','new');sql('END').run('game1')});
  sql('TRIM').run();assert(sql('READ').all().some(r=>r.lo===''&&r.card==='game1'));
  db.exec("UPDATE sunset_games SET phase='closed' WHERE id='game1'");sql('TRIM').run();
  assert.deepEqual(sql('READ').all().map(r=>r.card),['another']);
  assert.equal(db.prepare('SELECT total FROM sunset_scores').get().total,29);
  assert.equal(db.prepare('SELECT payload FROM sunset_album').get().payload,'water');
  console.log('PASS: Club schema, stable ordered pairs, rollback, stale delete, one pair replacement, seal pruning and independent scores');
}finally{db.close()}

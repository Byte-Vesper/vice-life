import {DatabaseSync} from 'node:sqlite';
import fs from 'node:fs';
import assert from 'node:assert/strict';
const db=new DatabaseSync(':memory:');
function open(file){
  const src=fs.readFileSync('resources/coop-deliveries/'+file+'.luau','utf8');
  const create=src.match(/"(CREATE TABLE IF NOT EXISTS [^"]+)"/)[1];
  db.exec(create);
  return {
    read:()=>JSON.parse(db.prepare(src.match(/"(SELECT payload FROM [^"]+)"/)[1]).get(1).payload),
    put:o=>db.prepare(src.match(/query="(INSERT INTO [^"]+)"/)[1]).run(JSON.stringify(o))
  };
}
try{
  const legacy={schema:1,serial:1,receipts:{one:{state:'review',job:1,amount:320}}};
  const book=open('server');
  book.put(legacy);
  const yard=open('yard'),pt={x:-1678,y:-2191,z:12,heading:42};
  yard.put(pt);assert.deepEqual(open('yard').read(),pt);
  yard.put({...pt,heading:271});
  assert.deepEqual(open('server').read(),legacy);
  assert.equal(db.prepare('SELECT COUNT(*) n FROM parts_yard').get().n,1);
  db.exec('BEGIN');yard.put(pt);db.exec('ROLLBACK');
  assert.equal(yard.read().heading,271);
  assert.deepEqual(book.read(),legacy);
}finally{db.close()}
console.log('PASS: actual yard SQL creation, relocation and rollback leave preexisting delivery receipts intact');

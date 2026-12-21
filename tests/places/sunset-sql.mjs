import fs from 'node:fs';
import {DatabaseSync} from 'node:sqlite';
import assert from 'node:assert/strict';
const src=fs.readFileSync('resources/vice-places/sunset-store.luau','utf8');
const db=new DatabaseSync(':memory:');
const sql=key=>db.prepare(src.match(new RegExp('local '+key+'="([^"]+)"'))[1]);
try{
  for(const [,q] of src.matchAll(/"(CREATE TABLE [^"]+)"/g))db.exec(q);
  db.exec("CREATE TABLE sundial_state(id INTEGER PRIMARY KEY,payload TEXT); INSERT INTO sundial_state VALUES(1,'unchanged')");
  const game=(num,phase='lane')=>sql('SAVE').run('demo',num,phase,JSON.stringify({pins:[3,6,10],rev:num}));
  const action=(request,revision,slot)=>sql('LOG').run('demo','fixture',request,revision,slot,'intent','accepted');
  const write=fn=>{db.exec('BEGIN');try{fn();db.exec('COMMIT')}catch(e){db.exec('ROLLBACK');throw e}};
  write(()=>{action('first',1,'start');game(1)});
  write(()=>{action('ball1',2,'ball/1/1/1');game(2)});
  assert.equal(sql('REPLAY').get('fixture','ball1').receipt,'accepted');
  assert.equal(sql('REPLAY').get('other','ball1'),undefined);
  for(const collide of [['ball1',3,'new'],['other',2,'new'],['other',3,'ball/1/1/1']]){
    assert.throws(()=>write(()=>{game(3);action(...collide)}),/UNIQUE/);
    assert.equal(sql('READ').get().revision,2);
  }
  write(()=>{action('done',3,'ball/1/3/2');game(3,'pier');sql('SCORE').run('demo',1,22,'[]')});
  assert.throws(()=>write(()=>{action('second',4,'again');game(4);sql('SCORE').run('demo',1,30,'[]')}),/UNIQUE/);
  assert.equal(sql('READ').get().revision,3);
  assert.equal(db.prepare('select total from sunset_scores').get().total,22);
  assert.equal(sql('REPLAY').get('fixture','second'),undefined);
  sql('STOP').run('lanes','{}');sql('CARD').run('fixture','{"art":"water"}');
  assert.equal(sql('STOPS').all().length,1);assert.equal(sql('CARDS').all().length,1);
  write(()=>{action('leave',4,'end');game(4,'closed')});
  assert.equal(sql('READ').all().length,0);
  assert.equal(db.prepare('select payload from sundial_state').get().payload,'unchanged');
  console.log('PASS: Sunset SQLite unique actor request, revision, ball and final score collisions roll back atomically');
}finally{db.close()}

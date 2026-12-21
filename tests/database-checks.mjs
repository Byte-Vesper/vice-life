// Exercise the actual adapter queries against a disposable in-memory SQLite database.
import {DatabaseSync} from 'node:sqlite';
import fs from 'node:fs';
import assert from 'node:assert/strict';
const src=fs.readFileSync('resources/coop-repo/field-server.luau','utf8');
const schema=Array.from(src.matchAll(/"(CREATE (?:TABLE|INDEX) IF NOT EXISTS [^"]+)"/g),m=>m[1]);
assert.equal(schema.length,6);
const sql=src.match(/local historySQL=\[\[([\s\S]+?)\]\]/)[1];
const db=new DatabaseSync(':memory:');
try{
  db.exec(schema[0]);
  const insert=table=>db.prepare(src.match(new RegExp('"(INSERT INTO '+table+'[^"]+)"'))[1]);
  const yard=insert('recovery_slips');
  const expected=[];
  function write(stmt,tag){stmt.run(tag);expected.push(tag)}
  for(let i=1;i<=31;i++)write(yard,'legacy-'+i);
  const before=db.prepare('SELECT * FROM recovery_slips ORDER BY id').all();
  for(let i=0;i<2;i++)for(const ddl of schema)db.exec(ddl);
  const desk=insert('dispatch_slips');
  for(let i=1;i<=35;i++)write(desk,'desk-'+i);
  // Alpha 2 cannot see new callouts, and can still add its own returns.
  assert.deepEqual(db.prepare('SELECT * FROM recovery_slips ORDER BY id').all(),before);
  for(let i=1;i<=20;i++){
    write(yard,'return-'+i);
    if(i%2===0)write(desk,'next-'+i);
  }
  const old=fs.readFileSync('tests/alpha3-history.sql','utf8');
  const oldView=()=>{
    const priorReader=db.prepare(old),records=[];
    let vehicle=0,desk=0;
    for(;;){
      const page=priorReader.all(vehicle,desk);
      for(const r of page){
        if(r.desk){ assert(r.id>desk);desk=r.id; }
        else {assert(r.id>vehicle);vehicle=r.id;}
        records.push(r.payload);
      }
      if(page.length<32)return records;
    }
  };
  const prior=oldView();assert.deepEqual(prior,expected);
  const special=insert('pursuit_slips');
  // Cross an exact 32-row boundary in a single block, then interleave older calls.
  for(let i=1;i<=33;i++)write(special,'track-'+i);
  assert.deepEqual(oldView(),prior);
  write(desk,'rollback-d');write(special,'track-34');write(yard,'rollback-y');
  write(special,'track-35');write(desk,'post-y');write(special,'track-36');
  const premium=insert('valet_slips');
  for(let i=1;i<=35;i++)write(premium,'valet-'+i);
  write(special,'track-37');write(premium,'valet-36');
  write(desk,'back-d');write(premium,'valet-37');write(yard,'back-y');write(premium,'valet-38');
  write(special,'track-38');write(premium,'valet-39');
  const priorFour=db.prepare(fs.readFileSync('tests/alpha4-history.sql','utf8'));
  const seen=[];let a=0,b=0,c=0;
  for(;;){
    const group=priorFour.all(a,b,c);
    for(const r of group){
      if(r.desk===2)c=r.id;else if(r.desk===1)b=r.id;else a=r.id;
      seen.push(r.payload);
    }
    assert(seen.length<=expected.length);
    if(group.length<32)break;
  }
  assert.deepEqual(seen,expected.filter(x=>!x.startsWith('valet-')));
  const elite=insert('night_slips');
  for(let i=1;i<=34;i++)write(elite,'night-'+i);
  write(premium,'valet-40');write(elite,'night-35');write(special,'track-39');
  write(elite,'night-36');write(desk,'new-d');write(elite,'night-37');write(yard,'new-y');write(elite,'night-38');
  const five=db.prepare(fs.readFileSync('tests/alpha5-history.sql','utf8'));
  const cursor=[0,0,0,0],visible=[];
  for(;;){
    const group=five.all(...cursor);
    for(const r of group){cursor[r.desk]=r.id;visible.push(r.payload)}
    assert(visible.length<=expected.length);
    if(group.length<32)break;
  }
  assert.deepEqual(visible,expected.filter(x=>!x.startsWith('night-')));
  const rows=db.prepare(sql);const result=[];
  let y=0,d=0,s=0,p=0,k=0,pages=0,more=true;
  while(more){
    const page=rows.all(y,d,s,p,k);
    assert(++pages<=7);
    assert(page.length<=32);
    for(const row of page){
      if(row.desk===4){assert.equal(row.anchor,y);assert.equal(row.boundary,d);assert.equal(row.track,s);assert.equal(row.gate,p);assert(row.id>k);k=row.id}
      else if(row.desk===3){assert.equal(row.anchor,y);assert.equal(row.boundary,d);assert.equal(row.track,s);assert(row.id>p);p=row.id}
      else if(row.desk===2){assert.equal(row.anchor,y);assert.equal(row.boundary,d);assert(row.id>s);s=row.id}
      else if(row.desk){assert.equal(row.anchor,y);assert(row.id>d);d=row.id}
      else {assert(row.id>y);y=row.id}
      result.push(row.payload);
    }
    more=page.length===32;
  }
  assert.deepEqual(result,expected);
  assert.deepEqual(oldView(),expected.filter(x=>!x.startsWith('track-')&&!x.startsWith('valet-')&&!x.startsWith('night-')));
  assert.equal(result.length,220);assert.equal(pages,7);
  const sunday=fs.readFileSync('resources/coop-repo/sunday.luau','utf8');
  const stmt=name=>sunday.match(new RegExp('local '+name+'="([^"]+)"'))[1];
  db.exec(stmt('schema'));db.exec(stmt('schema'));
  const push=db.prepare(stmt('insertRow')),readAfter=db.prepare(stmt('selectRows'));
  for(let i=0;i<70;i++)push.run('team-'+i%10,Math.floor(i/10)+1,'event-'+i);
  assert.throws(()=>push.run('team-0',1,'again'),/UNIQUE/);
  const journal=[];
  for(let from=0;from<70;){
    const page=readAfter.all(from);
    assert.equal(page.length,Math.min(32,70-from));
    journal.push(...page.map(x=>x.payload));from=page.at(-1).id;
  }
  assert.deepEqual(journal,Array.from({length:70},(_,i)=>'event-'+i));
  assert.equal(readAfter.all(70).length,0);
  assert.deepEqual(oldView(),expected.filter(x=>!x.startsWith('track-')&&!x.startsWith('valet-')&&!x.startsWith('night-')));
  console.log('PASS: Sunday journal schema, 70 interleaved entries, three pages, unique crew/revision and unaffected older slips');
  const owners=fs.readFileSync('resources/coop-repo/owners.luau','utf8');
  const yardSQL=name=>owners.match(new RegExp('local '+name+'="([^"]+)"'))[1];
  db.exec(yardSQL('schema'));db.exec(yardSQL('schema'));
  const addEntry=db.prepare(yardSQL('insertRow')),journalAfter=db.prepare(yardSQL('selectRows'));
  for(let n=1;n<=68;n++)assert.equal(addEntry.run(n,n%2+1,JSON.stringify({n})).lastInsertRowid,n);
  assert.throws(()=>addEntry.run(68,1,'duplicate'),/UNIQUE/);
  const history=[...journalAfter.all(0),...journalAfter.all(32),...journalAfter.all(64)];
  assert.deepEqual(history.map(e=>JSON.parse(e.body).n),Array.from({length:68},(_,i)=>i+1));
  assert.equal(db.prepare('SELECT count(*) AS n FROM sunday_journal').get().n,70);
  assert.equal(journalAfter.all(68).length,0);
  console.log('PASS: Southside SQLite sequence collision, 68 rows, two crews, three pages, intact Sunday history');
  assert.equal(db.prepare('PRAGMA integrity_check').get().integrity_check,'ok');
  console.log('PASS: SQLite paging, mixed history, idempotent schema, 220 records, K/P/S/D/legacy ordering, rollback visibility and stable ties');
}finally{db.close()}

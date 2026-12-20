import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import assert from 'node:assert/strict';
import {fileURLToPath} from 'node:url';
import {execFileSync} from 'node:child_process';

const root=fileURLToPath(new URL('.',import.meta.url));
const read=f=>fs.readFileSync(path.join(root,f),'utf8');
const res=(name,file)=>read('resources/'+name+'/'+file);
const test=name=>read('tests/'+name+'.luau');
const list=dir=>fs.readdirSync(path.join(root,dir),{recursive:true,withFileTypes:true})
  .filter(e=>{assert(!e.isSymbolicLink(),'Unexpected symlink '+e.name);return e.isFile()})
  .map(e=>path.relative(path.join(root,dir),path.join(e.parentPath,e.name)).split(path.sep).join('/')).sort();
const modules=['coop-deliveries','coop-repo','dealership','friends-wardrobe'];
const credits={'coop-deliveries':['CREDITS.txt'],'coop-repo':[],dealership:['NOTICE.md','KEROSENE-LICENSE','GPL-3.0.txt'],'friends-wardrobe':['NOTICE.md','KEROSENE-LICENSE']};
const run=(cmd,args,quiet=false)=>execFileSync(cmd,args,{cwd:root,stdio:['ignore',quiet?'ignore':'inherit','inherit']});
const compile=process.env.LUAU_COMPILE||'luau-compile';
const cli=process.env.LUAU||'luau';
const commands=new Set();
const version=read('VERSION').trim();
assert.match(version,/^\d+\.\d+\.\d+-alpha\.\d+$/);
assert.deepEqual(fs.readdirSync(path.join(root,'resources')).sort(),modules);
let scripts=0;
for(const name of modules){
  const get=file=>res(name,file);
  const toml=get('resource.toml');
  const manifest=k=>JSON.parse(toml.match(new RegExp('^'+k+'\\s*=\\s*(\\[.*?\\])','m'))?.[1]||'[]');
  const server=manifest('server_scripts'),client=manifest('client_scripts'),files=manifest('files');
  assert(server.length && client.length && /^version = "[^"]+"/m.test(toml),name);
  const declared=[...new Set(['resource.toml',...server,...client,...files,...credits[name]])].sort();
  assert.deepEqual(list('resources/'+name),declared,'Check manifest and public file list for '+name);
  const entry=toml.match(/^ui_page\s*=\s*"(.+)"/m)?.[1];
  if(entry){
    assert(files.includes(entry));
    for(const [,link] of get(entry).matchAll(/\b(?:src|href)="([^"]+)"/g))
      assert(files.includes(path.posix.join(path.posix.dirname(entry),link)),name+' missing '+link);
  }
  for(const file of declared){
    const p=path.join(root,'resources',name,file);
    if(file.endsWith('.js'))run(process.execPath,['--check',p],true);
    if(!file.endsWith('.luau'))continue;
    const code=get(file);
    if(name==='coop-repo'&&!file.startsWith('field'))assert(!/\b(spawn_car|remove_object|set_car_looks)\b/.test(code));
    for(const [,cmd] of code.matchAll(/register_command\(\s*"([^"]+)"/g)){
      assert(!commands.has(cmd),'Duplicate command '+cmd);commands.add(cmd);
    }
    for(const [,verb] of code.matchAll(/call\s*\(\s*"online"\s*,\s*"([^"]+)"/g)){
      assert((name==='dealership' && verb==='balance') || (name==='coop-deliveries' && ['balance','pay'].includes(verb)),name+' unexpected Online request '+verb);
    }
    run(compile,['--null',p],true);scripts++;
  }
}
for(const cmd of ['wardrobe','showroom','coop','recovery'])assert(commands.has(cmd));
const wardrobe=f=>res('friends-wardrobe',f),showroom=f=>res('dealership',f);
const models=JSON.parse(wardrobe('models.json'));
assert.deepEqual(JSON.parse(wardrobe('ui/models.js').split('=').slice(1).join('=').trim().replace(/;$/,'')),models);
assert.equal(models.length,1172);
const garments=JSON.parse(wardrobe('ui/garments.js').split('=').slice(1).join('=').trim().replace(/;$/,''));
assert.equal(garments.length,2347);
const pieces=wardrobe('garments.luau');
for(const item of garments)assert(pieces.includes('["'+item.id+'"]={category="'+item.category+'",gender='+item.gender+'}'),'Mismatch for '+item.id);
assert.equal([...showroom('catalog.luau').matchAll(/price=\d+/g)].length,200);
console.log('PASS: four manifests, '+scripts+' scripts, unique commands, UI references and matching catalogs');

const lib=n=>res('coop-repo',n+'.luau'),wrap=src=>'do\n'+src+'\nend';
const engine=lib('case'),server=wrap(lib('server')),adapter=lib('field-server');
const field=[engine,lib('field'),lib('shift'),test('field-checks'),adapter];
const co=f=>res('coop-deliveries',f+'.luau'),del=f=>test('deliveries/'+f);
const suites={
  case:[engine,test('case-checks')],
  walkthrough:[engine,test('walkthrough-checks')],
  server:[engine,test('server-fixture'),server,test('server-checks'),server,test('restart-checks')],
  field:[...field,test('field-event-checks')],
  shift:[...field,test('shift-checks'),adapter,test('shift-reload-checks')],
  client:[test('client-fixture'),lib('client'),test('client-checks')],
  deliveries:[del('fixture'),co('server'),del('checks')],
  recovery:[del('fixture'),'disk.receipts={morgan={job=9,amount=250,state="refused"}}',co('server'),del('recovered')],
  markers:[del('client'),co('client'),del('client-checks')],
  routes:[co('config'),'assert(#COOP.stops==40)\nfor _,a in COOP.stops do local usable=false;for _,b in COOP.stops do local d=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2);if d>=COOP.min_trip and d<=COOP.max_trip then usable=true end end;assert(usable,a.name) end\nprint("PASS: each of 40 stops has a destination in range")']
};
for(const kind of ['server','client']){
  suites['wardrobe-'+kind]=[test('wardrobe/'+kind+'-fixture'),wardrobe('garments.luau'),wardrobe(kind+'.luau'),test('wardrobe/'+kind+'-checks')];
  suites['dealer-'+kind]=[test('dealership/'+kind+'-checks'),kind==='server'?showroom('catalog.luau'):'',showroom(kind+'.luau'),test('dealership/'+kind+'-assertions')];
}
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'vice-life-'));
try {
  for(const [name,code] of Object.entries(suites)){
    const f=path.join(tmp,name+'.luau');
    fs.writeFileSync(f,code.join('\n'));
    try {run(cli,[f]);} finally {fs.unlinkSync(f);}
  }
}finally{fs.rmdirSync(tmp)}
for(const ui of ['dealership','wardrobe'])run(process.execPath,['tests/'+ui+'/ui-checks.mjs']);
console.log('Vice Life '+version+' passed '+Object.keys(suites).length+' Luau and 2 UI suites offline.');

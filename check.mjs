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
const modules=['coop-deliveries','coop-repo','dealership','friends-wardrobe','vice-change','vice-evening','vice-places'];
// Preserve the two dormant Evening helpers without loading them as scripts.
const companions={'vice-change':[],'vice-evening':['curb.luau','dispatch.luau'],'vice-places':['CREDITS.txt'],'coop-deliveries':['CREDITS.txt'],'coop-repo':['CREDITS.txt'],dealership:['NOTICE.md','KEROSENE-LICENSE','GPL-3.0.txt'],'friends-wardrobe':['NOTICE.md','KEROSENE-LICENSE']};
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
  const declared=[...new Set(['resource.toml',...server,...client,...files,...companions[name]])].sort();
  assert.deepEqual(list('resources/'+name),declared,'Check manifest and public file list for '+name);
  const entry=toml.match(/^ui_page\s*=\s*"(.+)"/m)?.[1];
  if(entry){
    assert(files.includes(entry));
    for(const [,link] of get(entry).matchAll(/\b(?:src|href)="([^"]+)"/g))
      assert(link.startsWith('#')?get(entry).includes('id="'+link.slice(1)+'"'):files.includes(path.posix.join(path.posix.dirname(entry),link)),name+' missing '+link);
  }
  for(const file of declared){
    const p=path.join(root,'resources',name,file);
    if(file.endsWith('.js'))run(process.execPath,['--check',p],true);
    if(!file.endsWith('.luau'))continue;
    const code=get(file);
    if(name==="vice-places"){
      assert(!/net\.emit\([^)]*["']sixm:robbery|wanted\.(clear|set)\s*\(/.test(code),'No shop or wanted mutations');
      if(file.startsWith("getaway"))assert(!/\b(wallet|db|call|charge|pay|inventory|give_weapon)\b/.test(code.replace(/--.*$/gm,'')),'Keep the getaway outside the economy');
    }
    assert(!/\bwallet[ \t]*(?:\.[ \t]*(?!get\b)\w+|\[)|net\.emit\([^)]*["']wallet:/m.test(code),'Game money is read-only in '+name+'/'+file);
    if(name==='coop-repo')assert(!/\bcall\s*\(\s*["']online["']/.test(code),'Suncoast stays simulated');
    if(name==='vice-places')assert(!/\b(spawn_car|remove_object|garage_request|garage_confirm|set_car_looks|teleport|charge|pay)\s*\(/.test(code),'Keep City Guide away from world and wallet mutations');
    if(name==='coop-repo'&&!file.startsWith('field'))assert(!/\b(spawn_car|remove_object|set_car_looks)\b/.test(code));
    for(const [,cmd] of code.matchAll(/register_command\(\s*"([^"]+)"/g)){
      assert(!commands.has(cmd),'Duplicate command '+cmd);commands.add(cmd);
    }
    for(const [,verb] of code.matchAll(/call\s*\(\s*"online"\s*,\s*"([^"]+)"/g)){
      assert((name==='vice-places' && (['dealer_rules','garage_cars','dealer_catalog'].includes(verb)||file==='house.luau' && ['charge','balance'].includes(verb))) || (name==='friends-wardrobe' && file==='counter.luau' && ['balance','charge'].includes(verb)) || (name==='dealership' && verb==='balance') || (name==='coop-deliveries' && ['balance','pay'].includes(verb)),name+' unexpected Online request '+verb);
    }
    run(compile,['--null',p],true);scripts++;
  }
}
for(const cmd of ['wardrobe','showroom','coop','recovery'])assert(commands.has(cmd));
const {createHash}=await import('node:crypto');
const resources=list('resources');
const manifest=JSON.parse(read('tests/alpha33-files.json'));
assert.equal(resources.length,141);
assert.equal(scripts,84);
const actual=Object.fromEntries(resources.map(k=>['resources/'+k,createHash('sha256').update(fs.readFileSync(path.join(root,'resources',k))).digest('hex')]));
assert.deepEqual(actual,manifest,'Runtime files differ from the reviewed release');
assert.doesNotMatch(res('vice-places','server.luau'),/checkout\s*=/);
assert.match(res('vice-change','profile.luau'),/verified=false/);
assert.match(res('vice-evening','points.luau'),/EveningPoints=nil/);
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'vice-life-check-'));
try{
  const file=path.join(tmp,'shops.luau');
  fs.writeFileSync(file,[res('vice-places','food-board.luau'),res('vice-places','checkout.luau'),test('shop-defaults')].join('\n'));
  run(cli,[file]);
}finally{fs.rmSync(tmp,{recursive:true,force:true});}
console.log('PASS',version,modules.length,'resources,',scripts,'Luau files,',resources.length,'reviewed files');

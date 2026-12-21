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
const modules=['coop-deliveries','coop-repo','dealership','friends-wardrobe','vice-places'];
const credits={'vice-places':['CREDITS.txt'],'coop-deliveries':['CREDITS.txt'],'coop-repo':['CREDITS.txt'],dealership:['NOTICE.md','KEROSENE-LICENSE','GPL-3.0.txt'],'friends-wardrobe':['NOTICE.md','KEROSENE-LICENSE']};
const run=(cmd,args,quiet=false)=>execFileSync(cmd,args,{cwd:root,stdio:['ignore',quiet?'ignore':'inherit','inherit']});
const compile=process.env.LUAU_COMPILE||'luau-compile';
const cli=process.env.LUAU||'luau';
run(process.execPath,['menu-kit/sync.mjs']);
run(process.execPath,['menu-kit/phone-icon.mjs']);
run(process.execPath,['menu-kit/city-icon.mjs']);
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
const wardrobe=f=>res('friends-wardrobe',f),showroom=f=>res('dealership',f);
const models=JSON.parse(wardrobe('models.json'));
assert.deepEqual(JSON.parse(wardrobe('ui/models.js').split('=').slice(1).join('=').trim().replace(/;$/,'')),models);
assert.equal(models.length,1172);
const garments=JSON.parse(wardrobe('ui/garments.js').split('=').slice(1).join('=').trim().replace(/;$/,''));
assert.equal(garments.length,2970);
assert.equal(garments.filter(c=>!c.price).length,2347);
assert.equal(new Set(garments.map(c=>c.id)).size,garments.length);
const pieces=wardrobe('garments.luau');
for(const c of garments.filter(c=>c.price))assert(pieces.includes('["'+c.id+'"]={category="'+c.category+'",gender='+c.gender+',price='+c.price+'}'));
for(const item of garments.filter(c=>!c.price))assert(pieces.includes('["'+item.id+'"]={category="'+item.category+'",gender='+item.gender+'}'),'Mismatch for '+item.id);
assert(!fs.existsSync(path.join(root,'resources/dealership/catalog.luau')),'Use the live Online catalog');
assert(!/online\("(?:pay|charge)"/.test(showroom('server.luau')),'Trade through the supported garage API only');
console.log('PASS: five manifests, '+scripts+' scripts, unique commands, UI references and matching catalogs');

const lib=n=>res('coop-repo',n+'.luau'),wrap=src=>'do\n'+src+'\nend';
const engine=lib('case'),server=wrap(lib('server')),adapter=lib('field-server');
const field=[engine,lib('field'),lib('dispatch'),lib('last-stop'),lib('white-glove'),lib('last-key'),lib('sunday'),lib('owners'),lib('roadside'),lib('transfer'),lib('shift'),test('field-checks'),adapter];
const co=f=>(f==='server'?wrap(res('coop-deliveries','yard.luau'))+'\n':f==='client'?wrap(res('coop-deliveries','sunrise.luau'))+'\n'+wrap(res('coop-deliveries','mobile.luau'))+'\n':'')+res('coop-deliveries',f+'.luau'),del=f=>test('deliveries/'+f);
const points=co('config').replaceAll('\r','').split('stops=')[1].trim().slice(0,-1);
assert(lib('transfer').replaceAll('\r','').includes('local drops='+points),'Suncoast and courier drop lists differ');
assert.equal(res('coop-repo','CREDITS.txt').replaceAll('\r',''),res('coop-deliveries','CREDITS.txt').replaceAll('\r',''));
const yard=[del('fixture'),co('config'),del('yard-fixture'),wrap(co('server'))];
const suites={
  mobileServer:[...yard,del('mobile-server')],
  yardCarry:[...yard,del('carry')],
  runnerPose:[del('client'),wrap(co('client')),del('motion')],
  rearTransfer:[...yard,del('rear-checks')],
  yardReload:[...yard,del('yard-finish'),wrap(co('server')),del('yard-reload')],
  yardDenials:[...yard,del('yard-denials')],
  yardTrip:[...yard,del('yard-trip')],
  yardState:[...yard,del('yard-state')],
  yardFallback:[...yard,del('yard-fallback')],
  case:[engine,test('case-checks')],
  walkthrough:[engine,test('walkthrough-checks')],
  server:[engine,test('server-fixture'),server,test('server-checks'),server,test('restart-checks')],
  field:[...field,test('field-event-checks')],
  transferFailure:[...field.slice(0,-1),'local removeCalls=0;remove_object=function() removeCalls+=1;error("no reply") end',adapter,test('transfer-failure')],
  roadside:[...field.slice(0,-1),test('road-fixture'),adapter,test('road-checks')],
  roadClient:[test("client-fixture"),wrap(lib("roadside-client")),lib("client"),test("road-client")],
  fleet:[...field.slice(0,-1),test('fleet-fixture'),adapter,test('fleet-checks'),adapter,test('fleet-reload')],
  walletView:[del('client'),del('native-fixture'),wrap(co('client')),del('wallet')],
  transfer:[...field,test('transfer-checks'),adapter,test('transfer-reload')],
  shift:[...field,test('shift-checks'),adapter,test('shift-reload-checks')],
  yardSolo:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('yard-open'),test('yard-solo'),adapter,
    test('yard-solo-reload'),adapter,test('yard-solo-final'),adapter,'assert(enterOffice(1).count==10 and boards[1].yard.balance>0)'],
  yardChapter:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('night-walk'),adapter,
    test('yard-open'),test('yard-chapter'),test('night-live'),adapter,test('yard-chapter-closed'),adapter,
    'assert(enterOffice(4).deed and not boards[4].yard.trial and boards[4].yard.till==0)'],
  buyout:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('yard-open'),test('yard-deed'),adapter,
    test('yard-close'),adapter,test('yard-projects'),adapter,test('yard-return'),adapter,
    'assert(enterOffice(2).till==275 and #boards[2].yard.built==2)',
    'yardRows[1].body.price=1',adapter,'office(1);assert(boards[1].yard.step=="wait");dispatch(1);assert(shift.ready and offeredTo(1,"solo"))'],
  sundayCrew:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('sunday-team'),adapter,test('sunday-team-reload')],
  sunday:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('sunday-open'),adapter,
    test('sunday-calls'),adapter,test('sunday-reload'),adapter,
    'findBook(1,"Riley");assert(sound(1,"complete").till==275 and #sundayRows==13)',
    'sundayRows[1].payload.choice="unknown"',adapter,
    'try(1,"view");use(1,"sunday");assert(not offeredTo(1,"sunSolo"));use(1,"sunExit");assert(shift.ready and offeredTo(1,"solo"))'],
  elite:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('night-walk'),adapter,
    test('night-live'),adapter,test('night-reload'),adapter,
    'assert(shift.ready and try(1,"view").nights==2 and try(2,"view").nights==1 and not try(3,"view").firstKey)',
    test('night-guest'),adapter,
    'assert(shift.ready and try(1,"view").nights==3 and try(3,"view").firstKey=="K-3" and boards[3].badge.points==125)',
    'nightRows[1].payload.night.seal="bad"',adapter,
    'assert(not shift.ready and #shift.snapshot(people[1]).actions==0,"A corrupt release must pause dispatch")'],
  professional:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('valet-walk'),adapter,
    test('valet-live'),adapter,test('valet-reload'),adapter,test('sunday-chapter'),adapter,
    'assert(shift.ready and try(1,"view").badge.points==4500 and try(2,"view").badge.points==4000)',
    'valetRows[1].payload.valet.deduction=200',adapter,
    'assert(not shift.ready and #shift.snapshot(people[1]).actions==0,"Altered waiver must pause dispatch")'],
  specialist:[...field.slice(0,-1),test('contract-fixture'),test('specialist-fixture'),adapter,test('specialist-checks'),adapter,
    test('specialist-reload'),adapter,
    'assert(shift.ready and try(1,"view").badge.points==2300 and try(3,"view").firstTrail=="S-2" and try(2,"view").receipt.id=="S-1")',
    'trailRows[1].payload.trail.plate="mismatch"',adapter,
    'assert(not shift.ready and #shift.snapshot(people[1]).actions==0,"A damaged Specialist receipt must pause dispatch")'],
  contractor:[...field.slice(0,-1),test('contract-fixture'),adapter,test('contract-checks'),adapter,test('contract-reload'),adapter,
    'assert(shift.ready and try(1,"view").badge.points==1625 and boards[1].badge.rank=="Specialist" and boards[1].receipt.id=="D-4")',
    'try(1,"ack",stale);assert(inserts==5 and try(2,"view").badge.points==375 and spawns==3 and #removed==2)',
    'deskRows[4].payload.proof.paid="corrupt"',adapter,
    'assert(not shift.ready and #shift.snapshot(people[1]).actions==0,"A malformed proof must pause dispatch")'],
  lunch:[...field,test('lunch-checks'),adapter,test('locker-checks'),adapter,
    'assert(not shift.ready and #shift.snapshot(people[1]).actions==0 and spawns==4,"Invalid receipt must pause dispatch")'],
  fleetClient:[test('client-fixture'),lib('client'),test('fleet-client')],
  client:[test('client-fixture'),lib('client'),test('client-checks')],
  deliveryBoard:[del('fixture'),co('server'),del('board')],
  deliveries:[del('fixture'),co('server'),del('checks')],
  recovery:[del('fixture'),'disk.receipts={morgan={job=9,amount=250,state="refused"}}',co('server'),del('recovered')],
  commits:[del('fixture'),co('server'),del('async')],
  writes:[del('fixture'),co('server'),del('failure')],
  queue:[del('fixture'),co('server'),del('queue')],
  review:[del('fixture'),'disk.receipts={morgan={job=9,amount=250,state="refused"},riley={job=9,amount=250,state="sending"}}',co('server'),del('review')],
  interruption:[del('fixture'),wrap(co('server')),del('interrupted'),wrap(co('server')),del('resume')],
  replay:[del('fixture'),wrap(co('server')),del('submitted'),wrap(co('server')),del('restart')],
  unknown:[del('fixture'),co('server'),del('wallet-unknown')],
  nativeCourier:[del('client'),del('native-fixture'),wrap(co('client')),del('native-checks')],
  markers:[del('client'),co('client'),del('client-checks')],
  routes:[co('config'),'assert(#COOP.stops==40)\nfor _,a in COOP.stops do local usable=false;for _,b in COOP.stops do local d=math.sqrt((a.x-b.x)^2+(a.y-b.y)^2);if d>=COOP.min_trip and d<=COOP.max_trip then usable=true end end;assert(usable,a.name) end\nprint("PASS: each of 40 stops has a destination in range")']
};
for(const kind of ['server','client']){
  suites['wardrobe-'+kind]=[test('wardrobe/'+kind+'-fixture'),wardrobe('garments.luau'),wardrobe(kind+'.luau'),test('wardrobe/'+kind+'-checks')];
  suites['personal-'+kind]=[test('wardrobe/'+kind+'-fixture'),wardrobe('garments.luau'),wardrobe(kind+'.luau'),test('wardrobe/identity-'+kind)];
  if(kind==='client')suites['dealer-'+kind]=[test('dealership/'+kind+'-checks'),showroom(kind+'.luau'),test('dealership/'+kind+'-assertions')];
}
suites.retail=[test('wardrobe/server-fixture'),test('wardrobe/counter-fixture'),wardrobe('garments.luau'),wrap(wardrobe('counter.luau')),wrap(wardrobe('server.luau')),test('wardrobe/counter-checks')];
suites['dealer-trades']=['local function loadServer(env) local function boot()\n'+showroom('server.luau')+'\nend;setfenv(boot,env);boot() end',test('dealership/trades')];
const city=f=>res('vice-places',f+'.luau'),pt=f=>test('places/'+f);
const asLuau=v=>Array.isArray(v)?'{'+v.map(asLuau).join(',')+'}':v&&typeof v==='object'?'{'+Object.entries(v).map(([k,n])=>'['+JSON.stringify(k)+']='+asLuau(n)).join(',')+'}':JSON.stringify(v);
const examples=JSON.parse(read('tests/places/sunset-examples.json'));
suites.sunsetScore=[wrap(city('lane')),'local practice='+asLuau(examples),pt('lane')];
const sunsetBase=[pt('server-fixture'),wrap(city('lane')),wrap(city('sunset-store')),wrap(city('pin-book')),wrap(city('one-pin')),wrap(city('street')),wrap(city('sunset')),pt('sunset-fixture')];
for(const n of ['pair','recovery','evening','club','club-recovery','club-identity','club-privacy'])suites['sunset-'+n]=[...sunsetBase,...(n.startsWith('club')?[pt('sunset-club-base')]:[]),pt('sunset-'+n)];
suites.streetJobs=[...sunsetBase,pt('street-jobs')];
suites.streetDelivery=[del('fixture'),co('config'),del('yard-fixture'),"local exposes={};function provide(k,f) exposes[k]=f end",wrap(co('server')),wrap(city('street')),del('face')];
suites.sunsetStreet=[...sunsetBase,pt('street-pair')];
suites.nativeShop=[pt('client-fixture'),pt('native-fixture'),wrap(city('pin')),wrap(city('phone')),wrap(city('street-client')),wrap(city('client')),pt('native-shop')];
suites.getaway=[...sunsetBase.slice(0,-1),wrap(city("getaway")),
 'local stars={[1]=0,[2]=0,[3]=0};wanted={get=function(i) return stars[i] end}',
 pt('sunset-fixture'),'local recovery=false;local crewCall=call;function call(r,k,id) if r=="coop-repo" and k=="suncoast_active" then return recovery end;return crewCall(r,k,id) end',pt('getaway')];
suites.getawayView=[pt("client-fixture"),pt("native-fixture"),wrap(city("getaway-client")),wrap(city("street-client")),pt("getaway-client")];
const cityServer=[pt('server-fixture'),wrap(city('shops')),wrap(city('server'))];
const houseBase=[pt('server-fixture'),pt('house-fixture'),wrap(city('shops')),wrap(city('house')),wrap(city('server'))];
suites.homeGarage=[...houseBase,pt('home-garage')];
suites.home=[...houseBase,pt('home'),wrap(city('server')),pt('home-reload')];
suites.orders=[...houseBase,pt('orders')];
suites.picnic=[...sunsetBase,'events={};rpc={};timers={};out={};call=currentCall;local stars={0,0,0};wanted={get=function(i) return stars[i] end};local recovering=false',
  pt("house-fixture"),'local stock=call;function call(r,v,...) if r=="coop-repo" and v=="suncoast_active" then return recovering end;return stock(r,v,...) end',
  wrap(city('getaway')),wrap(city("shops")),wrap(city("picnic")),wrap(city("house")),wrap(city("server")),pt("picnic")];
suites.breakView=[pt('client-fixture'),wrap(city("break-client")),pt('break-client')];
suites.findCar=[...cityServer,pt('find-car')];
const liftServer=[...sunsetBase,'events={};rpc={};timers={};out={};call=currentCall;local stars={0,0,0};wanted={get=function(i) return stars[i] end};local recovery=false',
  pt('house-fixture'),'local baseCall=call;function call(r,k,id,...) if r=="coop-repo" and k=="suncoast_active" then return recovery end;return baseCall(r,k,id,...) end',
  wrap(city('getaway')),wrap(city("shops")),wrap(city("lift")),wrap(city("server")),pt('ride-base')];
suites.lift=[...liftServer,pt('ride')];
suites.liftCancel=[...liftServer,pt('ride-cancel')];
suites.cityMeet=[...cityServer,pt('meet')];
suites.streetStops=[...sunsetBase,'events={};rpc={};timers={};out={};call=currentCall;wanted={get=function() return 0 end}',
  wrap(city('getaway')),wrap(city('shops')),wrap(city('server')),pt('street-stops')];
suites.cityPavement=[...cityServer,pt('pavement'),wrap(city('server')),pt('door-reload')];
suites.cityArrival=[...cityServer,pt('arrival')];
suites.citySalons=[...cityServer,pt('salons')];
suites.cityParking=[...cityServer,pt('parking')];
suites.cityClerks=[...cityServer,pt('staff'),wrap(city('server')),pt('staff-reload')];
const cityClient=[pt('client-fixture'),wrap(city('pin')),wrap(city('phone')),wrap(city('client'))];
// Exercise the real network payloads without sharing the two runtimes' globals.
suites.cityTrip=[...cityServer,'events.resource_started();local game=tick;local rpcAsk=ask;local leave=events.player_left',
  'local now,on,me,player,execute,IsNuiFocused,input,net,ui,label,target,car,map,phone,marker,CityPhone,CityPinIcon',
  ...cityClient,pt('trip')];
suites.sunsetClient=[pt('client-fixture'),pt('sunset-client'),wrap(city('pin')),wrap(city('evening')),wrap(city('phone')),wrap(city('client')),pt('sunset-input')];
suites.homePhone=[...cityClient,pt('house-phone')];
suites.liftPhone=[...cityClient,pt('ride-phone')];
suites.cityPhone=[...cityClient,pt('screens')];
suites.cityStorefront=[...cityClient,pt('storefront')];
suites.cityVisits=[...cityClient,pt('visits')];
suites.cityMissing=[pt('client-fixture'),'phone=nil;target=nil;label=nil;map=nil',wrap(city('pin')),wrap(city('phone')),wrap(city('client')),pt('fallback')];
suites.cityCrew=[del('fixture'),co('config'),del('yard-fixture'),"local exposes={};function provide(k,f) exposes[k]=f end",wrap(co('server')),pt('crew')];
const tmp=fs.mkdtempSync(path.join(os.tmpdir(),'vice-life-'));
try {
  for(const [name,code] of Object.entries(suites)){
    const f=path.join(tmp,name+'.luau');
    fs.writeFileSync(f,code.join('\n'));
    try {process.stdout.write(execFileSync(cli,[f],{cwd:root,encoding:'utf8'}));} catch(e) {
      const line=Number((String(e.stderr||e.message).match(/\.luau:(\d+)/)||[])[1]);
      if(line)console.error('Luau failure in '+name+' on '+line+' '+code.join('\n').split('\n')[line-1]);
      throw e;
    } finally {fs.unlinkSync(f);}
  }
}finally{fs.rmdirSync(tmp)}
for(const ui of ['dealership','wardrobe','deliveries'])run(process.execPath,['tests/'+ui+'/ui-checks.mjs']);
run(process.execPath,['tests/board-checks.mjs']);
run(process.execPath,['--experimental-sqlite','tests/database-checks.mjs']);
run(process.execPath,['--experimental-sqlite','tests/garage-sql.mjs']);
run(process.execPath,['--experimental-sqlite','tests/places/store-sql.mjs']);
run(process.execPath,['--experimental-sqlite','tests/places/sunset-sql.mjs']);
run(process.execPath,['--experimental-sqlite','tests/places/club-sql.mjs']);
run(process.execPath,['--experimental-sqlite','tests/deliveries/yard-sql.mjs']);
console.log('Vice Life '+version+' passed '+Object.keys(suites).length+' Luau suites, 4 UI suites and SQLite checks offline.');

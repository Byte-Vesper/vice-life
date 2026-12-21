import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
const nodes={}, messages={}, sent=[];
class Element {
  constructor(){this.children=[];this.style={};this.attributes={};this.textContent='';this.hidden=false;this.classList={toggle(){}}}
  replaceChildren(){this.children=[]}
  append(child){this.children.push(child)}
  contains(child){return this.children.includes(child)}
  querySelectorAll(){return this.children.flatMap(e=>e.type==='button'?[e]:e.querySelectorAll())}
  querySelector(){return this.querySelectorAll().find(e=>e.actionKey==='picker')}
  setAttribute(name,value){this.attributes[name]=value}
  click(){this.onclick()}
  focus(){document.activeElement=this}
  read(){return [this.textContent,...this.children.map(x=>x.read())].join(" ")}
}
const dir='resources/coop-repo/ui/';
for(const [,id] of fs.readFileSync(dir+'index.html','utf8').matchAll(/ id="([^"]+)"/g))nodes[id]=new Element();
nodes.drawing.content={cloneNode:()=>new Element()};
const document={getElementById:id=>nodes[id],createElement:()=>new Element()};
const context={document,window:{addEventListener:(name,f)=>messages[name]=f},clearTimeout(){},setTimeout(){},
  fetch:async(path,req)=>{sent.push({path,...JSON.parse(req.body)});return {ok:true,json:async()=>({ok:true})}}};
vm.runInNewContext(fs.readFileSync(dir+'board.js','utf8'),context);
const show=(data,type='state')=>messages.message({data:{type,data}});
const act=(id,label=id)=>({id,label});
const click=async label=>{
  const btn=['controls','routes','cases','backlinks','details'].flatMap(n=>nodes[n].hidden?[]:nodes[n].querySelectorAll('button')).find(e=>e.textContent===label);
  assert(btn,'Missing '+label);btn.onclick();await new Promise(resolve=>setImmediate(resolve));
};
const survey={phase:'survey',order:2,stamp:'a',revision:3,members:[{role:'driver',name:'<sample>',ready:true}],actions:[act('switch'),act('cancel')]};
show(survey,'open');
assert.equal(nodes.title.textContent,'The Lunch Box');
assert.match(nodes.details.read(),/Ready/);
await click('switch');assert.equal(sent.length,0);
await click('Change call & clear approvals');assert.deepEqual(sent.pop(),{path:'/act',id:'switch',stamp:'a'});
await click('cancel');assert.equal(sent.length,0);
const favor={phase:'favor',order:2,stamp:'b',sticker:'rocket',actions:[act('turtle'),act('rocket'),act('door'),act('bumper')]};
show(favor);
assert.match(nodes.details.read(),/silver rocket/);assert.match(nodes.details.read(),/left door/);
assert.doesNotMatch(nodes.details.read(),/72|27|Since pickup/);
await click('rocket');assert.deepEqual(sent.pop(),{path:'/act',id:'rocket',stamp:'b'});
show({...favor,box:'Riley',actions:[act('door'),act('bumper')]});
assert.match(nodes.details.read(),/Handed back by Riley/);assert.doesNotMatch(nodes.controls.read(),/rocket/);
show({},'close');assert.equal(nodes.board.hidden,true);assert.equal(nodes.hud.hidden,false);assert.match(nodes.hud.read(),/002.*Box returned/);
const receipt={id:2,order:2,base:1250,total:1400,rush:150,seconds:300,search:16,hints:0,route:'Direct',shares:[{name:'Riley',amount:700,role:'spotter',credits:['Returned the lunch box']}]};
show({phase:'board',page:'locker',stamp:'c',history:[receipt,{...receipt,id:1,order:undefined}],returns:2,drawing:2,bothRoles:true,actions:[act('desk')]},'open');
assert(nodes.ticket.hidden && nodes.hud.hidden);
assert.match(nodes.details.read(),/You saved lunch!.*slip #2.*The Lunch Box.*5:00.*\$700.*Returned the lunch box.*Two of a Kind/);
assert.equal(nodes.refresh.textContent,'Back to dispatch');
await nodes.refresh.onclick();assert.deepEqual(sent.pop(),{path:'/act',id:'desk',stamp:'c'});
show({phase:'board',stamp:'d',order:1,actions:[]});
assert.equal(nodes.refresh.textContent,'Refresh');assert.equal(nodes.ticket.hidden,false);assert.doesNotMatch(nodes.details.read(),/Riley|You saved lunch!/);
messages.keydown({key:'Escape',preventDefault(){}});assert.equal(sent.pop().path,'/close');
console.log('PASS: board UI confirms changed calls, reads family clue, updates HUD, renders isolated locker and supports a direct return to dispatch');
const badge={rank:'Rookie',points:375,goal:500,floor:0,nextRank:'Contractor'};
const paid={order:3,issued:'14 May',registration:'KJ 418',stamp:'p1',badge,award:125,actions:[act('other'),act('locker')]};
show({...paid,phase:'board',locked:true},'open');
assert.equal(nodes.title.textContent,'Paid in Full');assert.match(nodes.details.read(),/125 to Contractor.*Locked.*\$600.*\$300/);
assert.doesNotMatch(nodes.details.read(),/1,250|Park by|rush clock/);
show({...paid,phase:'evidence',paid:'16 May',paymentBy:'Riley',reading:'plate',actions:[act('plate1','Report KJ 418')]});
assert.match(nodes.details.read(),/Issued 14 May.*KJ 418.*16 May.*Riley.*DANI’S TWO SIGHTINGS/i);
await click('Report KJ 418');assert.deepEqual(sent.pop(),{path:'/act',id:'plate1',stamp:'p1'});
show({...paid,phase:'standdown',members:[{role:'driver',name:'Morgan',ack:true},{role:'spotter',name:'Riley'}],actions:[act('ack')]});
assert.match(nodes.details.read(),/Copied.*Awaiting reply/);
await click('ack');assert.deepEqual(sent.pop(),{path:'/act',id:'ack',stamp:'p1'});
show({...paid,phase:'complete',receipt:{order:3,id:'D-4',total:600,proof:{issued:'14 May',paid:'16 May',plate:'KJ 418'},shares:[{name:'Riley',amount:300,role:'driver',rep:125,credits:[]}]}});
assert.match(nodes.details.read(),/D-4.*Paid 16 May.*\$600.*\$300.*125 rep/);
assert.doesNotMatch(nodes.details.read(),/Rush|undefined|NaN|1,250/);
console.log('PASS: case file, rank and fee previews, evidence button, stand-down acknowledgments and signed callout');
nodes.nightPatch.content={cloneNode:()=>new Element()};
const radio={phase:'predict',order:4,role:'spotter',stamp:'r-1',objective:'Pick a stop.',actions:[act('stopa'),act('stopb'),act('cancel')],
  runSheet:{round:1,plate:'JF 218',area:'Harbor loop',first:'Traffic.',clue:'Two silver stacks',a:'Bait counter',b:'Ice house',signA:'Striped awning',signB:'Silver chimneys'}};
show({...radio,phase:'board',locked:true,runSheet:null,actions:[]},'open');
assert.equal(nodes.title.textContent,'Last Stop');assert.match(nodes.details.read(),/1,500 rep to host/);
show(radio);assert.match(nodes.details.read(),/Harbor loop.*JF 218.*Two silver stacks.*Striped awning.*Silver chimneys/);
await click('stopb');assert.deepEqual(sent.pop(),{path:'/act',id:'stopb',stamp:'r-1'});
show({...radio,phase:'watch',stamp:'r-2',runSheet:{...radio.runSheet,chosen:'B',distance:14,remaining:56},actions:[act('watch')]});
assert.match(nodes.details.read(),/Ice house.*14 m from red.*0:56/);assert.doesNotMatch(nodes.details.read(),/Bait counter/);
show({},'close');assert.match(nodes.hud.read(),/Ice house.*0:56/);
show({phase:'identified',order:1,object:12,stamp:'a1',actions:[]},'open');
assert.match(nodes.details.read(),/Confirmed/);assert.doesNotMatch(nodes.details.read(),/Check the sighting|Painted plane/);
const special={...receipt,order:4,id:'S-1',trail:{plate:'JF 218',stop:'B',area:'Harbor loop',rounds:2,name:'Ice house'}};
show({phase:'complete',order:4,receipt:special,firstTrail:'S-1',trails:1,stamp:'r-3',actions:[]});
assert.match(nodes.details.read(),/S-1.*Ice house.*1 missed.*night shift patch/);
show({phase:'board',page:'locker',returns:5,trails:1,firstTrail:'S-1',drawing:3,firstDesk:'D-1',bend:4,history:[special],actions:[]});
assert.match(nodes.details.read(),/night shift patch.*D-1.*Slip #4.*You saved lunch.*Ice house/);
console.log('PASS: Specialist preview, prediction, lookout meter, HUD, obsolete 001 clue removal, patch and earlier keepsakes');
nodes.valetBadge.content=nodes.coupePlan.content={cloneNode:()=>new Element()};
const valet={hotel:'The Marlin',time:'18:40',guest:'R. Sol',gate:'Palm',route:'Wide',note:'The valet caught the low wall just below the left headlight.'};
const hotelCrew=[{name:'Morgan',role:'driver',me:true},{name:'Riley',role:'spotter'}];
const panelCase={order:5,role:'driver',phase:'search',number:12,stamp:'v5',members:hotelCrew,object:3412,target:{x:0},valet,objective:'Driver • Stand within 8 m of red. Match the old scrape to the panel.',last:'Ellis • Compare object numbers. Leave one Paragon parked and empty for three seconds. Driver checks the panel.',actions:[{id:'panel1',label:'Front bumper'},{id:'panel2',label:'Driver’s door'},{id:'panel3',label:'Rear quarter'},{id:'cancel',label:'Cancel call for free',style:'danger'}]};
const signed={order:5,phase:'complete',stamp:'p5',badge:{rank:'Professional',points:4000,floor:3500,goal:7500,nextRank:'Elite'},firstValet:'P-1',valets:1,objective:'Handoff complete. Compare credits or take another call.',receipt:{order:5,id:'P-1',base:1250,total:1400,rush:150,route:'Wide',seconds:79,search:52,valet:{...valet,note:null,panel:'Front bumper',deduction:0},shares:[{...hotelCrew[0],credits:['Presented appointment','Logged pre-existing scrape','Signed for pickup','Cleared service arch','Delivered the Paragon'],amount:700,rep:500},{...hotelCrew[1],credits:['Cleared Palm gate','Booked service arch','Opened the intake sheet'],amount:700,rep:500}]},actions:[{id:'desk',label:'Another call',style:'primary'},{id:'locker',label:'Crew locker'}]};
show({phase:'board',order:5,stamp:'w1',walk:true,actions:[]},'open');
assert.match(nodes.details.read(),/No car, slip, fees or rep.*3,500/);assert.doesNotMatch(nodes.details.read(),/1,250|rush|625/);
assert.equal(nodes.feeMode.textContent,'WALK-THROUGH');
show({...panelCase,phase:'exitplan',object:null,walk:true,valet:{...valet,gate:'Palm',note:null,extra:32,route:null},actions:[act('service','Service arch')]});
assert.match(nodes.details.read(),/The Marlin.*18:40.*Palm gate.*32 m farther/);
await click('Service arch');assert.deepEqual(sent.pop(),{path:'/act',id:'service',stamp:'v5'});
show(panelCase);
assert.equal(nodes.title.textContent,'White Glove');assert.equal(nodes.feeMode.textContent,'SIMULATED FEES');
assert.match(nodes.details.read(),/left headlight.*Assigned #3412.*Inspect the panel/i);
assert.doesNotMatch(nodes.details.read(),/Dominator|Painted plane|Bait counter/);
await click('Front bumper');assert.deepEqual(sent.pop(),{path:'/act',id:'panel1',stamp:'v5'});
show({},'close');assert.match(nodes.hud.read(),/Marlin.*18:40.*headlight/);
show(signed,'open');assert.match(nodes.details.read(),/P-1.*Existing scrape.*Front bumper.*\$0.*No deduction.*\$1,400.*500 rep.*brass valet tag/);
show({...signed,phase:'board',page:'locker',history:[signed.receipt],returns:10,firstDesk:'D-1',firstTrail:'S-1',trails:5,bend:4,drawing:3});
assert.match(nodes.details.read(),/brass valet tag.*night shift patch.*D-1.*Slip #4.*You saved lunch.*P-1/);
console.log('PASS: hotel pass, practice boundary, detour, diagram, action stamps, HUD, waived scrape, P slip and mixed locker');

const nightCrew=[{name:'Morgan',role:'driver'},{name:'Riley',role:'spotter',me:true}];
const signalCase={order:6,phase:'signal',stamp:'k6',role:'spotter',members:nightCrew,bay:{x:30},walk:true,
  night:{address:'41 Beacon St',seal:'F-62',via:'Canal',line:'Signal open · East lane closed for the tide.',stopped:true},
  objective:'Choose the open lane while the driver stays stopped.',last:'Dani • On foot only. Driver to the signal, spotter at blue.',
  actions:[{id:'lane1',label:'Open East lane'},{id:'lane2',label:'Open West lane'},{id:'cancel',label:'Cancel call for free',style:'danger'}]};
const keySlip={order:6,stamp:'key',phase:'complete',firstKey:'K-1',nights:1,badge:{points:7500,rank:'Elite'},
  objective:'Dani • Hang the key by your locker. The night desk is yours.',
  receipt:{id:'K-1',order:6,night:{address:'41 Beacon St',seal:'F-62',via:'Canal',lane:'West'},base:1250,rush:150,seconds:88,total:1400,
    shares:[{...nightCrew[0],amount:700,credits:['Read the street sign','Verified release F-62','Inspected the Tempesta','Signed for pickup','Stopped at the signal','Brought the last key home']},
      {...nightCrew[1],amount:700,credits:['Corrected the address','Booked Canal approach','Opened West lane']}]},
  actions:[{id:'desk',label:'Another call',style:'primary'},{id:'locker',label:'Crew locker'}]};

nodes.lastKey.content=nodes.nightPier.content={cloneNode:()=>new Element()};
show({order:6,phase:'board',walk:true,stamp:'walk',actions:[]},'open');
assert.equal(nodes.title.textContent,'The Last Key');assert.match(nodes.details.read(),/7,500/);assert.doesNotMatch(nodes.details.read(),/625|1,250|Paragon/);
show(signalCase);assert.match(nodes.details.read(),/Night desk.*41 Beacon St.*F-62.*East lane closed/);
assert.equal(nodes.feeMode.textContent,'WALK-THROUGH');
await click('Open West lane');assert.deepEqual(sent.pop(),{path:'/act',id:'lane2',stamp:'k6'});
show({...signalCase,role:'driver',turn:{x:55},bay:null,actions:[],stamp:'driver'});
assert.match(nodes.controls.read(),/GPS/);assert.doesNotMatch(nodes.controls.read(),/lane/);
show({},'close');assert.match(nodes.hud.read(),/006.*East lane closed/);
show(keySlip,'open');assert.match(nodes.details.read(),/K-1.*Canal → West.*Brought the last key home.*Hook 06.*Night jacket/);
assert.doesNotMatch(nodes.details.read(),/undefined|NaN/);
show({...keySlip,page:'locker',phase:'board',history:[keySlip.receipt],actions:[act('again2','Replay 002')],stamp:'shelf'});
assert.match(nodes.details.read(),/Replays unlocked/);await click('Replay 002');assert.deepEqual(sent.pop(),{path:'/act',id:'again2',stamp:'shelf'});
console.log('PASS: Elite night board, practice terms, stage-specific GPS, signal handoff, HUD, K receipt, key hook and replay shortcut');
import {sunday,sundayLedger} from './sunday-states.mjs';
nodes.sundayPhone.content={cloneNode:()=>new Element()};
show(sunday,'open');
assert(nodes.ticket.hidden && nodes.hud.hidden);
assert.match(nodes.details.read(),/Sundays Off.*Morgan.*Riley.*\$750 each.*Sunrise Bakery.*June Park.*\$125 wage.*475/);
await click('Hire June Park · +$475');
assert.deepEqual(sent.pop(),{path:'/act',id:'sunHire',stamp:'sun-1'});
show({...sunday,stamp:'sun-2',sunday:{...sunday.sunday,step:'task',method:'crew',service:'Crew',net:600,note:'M. Vega · Blue awning.'},actions:[]});
assert.match(nodes.details.read(),/M. Vega/);assert.doesNotMatch(nodes.controls.read(),/Hire/);
show({...sunday,stamp:'sun-3',sunday:{...sunday.sunday,entries:[sundayLedger.sunday.entries[0]],count:1}});
assert.match(nodes.details.read(),/warm rolls for Morgan & Riley/);
show(sundayLedger);
assert.match(nodes.details.read(),/Awaiting signature.*Signed.*Omar Vélez.*\$3,600 crew.*\$1,800 each.*\$1,475.*Second phone line.*−\$1,200.*\$275/);
await click('Sign · Second phone line · $1,200');
assert.deepEqual(sent.pop(),{path:'/act',id:'sunSign',stamp:'sun-7'});
show({...sundayLedger,stamp:'sun-8',sunday:{...sundayLedger.sunday,step:'complete',closed:true,till:275,preview:'Line 2 · Pier Nine'},actions:[]});
assert.match(nodes.details.read(),/Closing till.*\$275.*Line 2/);assert.doesNotMatch(nodes.details.read(),/undefined|NaN/);
show({...sundayLedger,stamp:'sun-9',sunday:{...sundayLedger.sunday,step:'compare',compare:2,options:[{name:'Hire relief',current:true,net:475,till:1475}]},actions:[]});
assert.match(nodes.details.read(),/Riley.*Driver · Morgan.*✓ Hire relief.*read-only/);
for(const step of ['saving','busy','reviewStorage','lobby']){
  show({...sunday,sunday:{step},actions:[],objective:'Check status.'});
  assert.match(nodes.details.read(),/Check status/);assert.doesNotMatch(nodes.details.read(),/Riley|Vélez|NaN|undefined/);
}
show(survey);assert(!nodes.ticket.hidden);assert.equal(nodes.feeMode.textContent,'SIMULATED FEES');
assert.doesNotMatch(nodes.details.read(),/Sundays Off/);
console.log('PASS: Sunday counter, seats, note, stamped controls, wage, till, comparison, signatures and clean board exit');
import {family,southside,openingDay} from './yard-states.mjs';
nodes.yardKeys.content={cloneNode:()=>new Element()};
show(family,'open');
assert(nodes.ticket.hidden && nodes.hud.hidden);
assert.match(nodes.details.read(),/Twin Palms.*Morgan.*Pending.*6,250.*Riley.*Signed.*5,750.*Only you.*Left after signing.*5,750/);
await click('Sign my copy · $6,250');
assert.deepEqual(sent.pop(),{path:'/act',id:'ySign',stamp:'paper-y1'});
show({...family,yard:{...family.yard,after:-250,balance:6000},stamp:'short',actions:[]});
assert.match(nodes.details.read(),/\$250 short/);assert.doesNotMatch(nodes.controls.read(),/Sign my copy/);
show(southside);
assert.match(nodes.details.read(),/S–9.*Yard till · available.*\$1,475.*Your paper balance.*\$7,550.*Last ferry.*Omar Vélez.*Before the ovens/);
await click('Projects & branches');assert.deepEqual(sent.pop(),{path:'/act',id:'yProjects',stamp:'paper-y2'});
show(openingDay);assert.match(nodes.details.read(),/Reserved.*4,800.*Available.*275.*Opening Day.*1 of 2.*tower reads 17/);
await click('Shed 17');assert.deepEqual(sent.pop(),{path:'/act',id:'yGate1',stamp:'paper-y3'});
show({...family,objective:'Join the crew for one call.',yard:{step:'job',visitor:true,job:1,client:'Pier',lead:'Riley',friend:'Morgan',call:'Ferry',request:'Check the ramp.',pay:1500},actions:[]});
assert.match(nodes.details.read(),/guest pass.*750 each/i);assert.doesNotMatch(nodes.details.read(),/till|deed|balance|savings|NaN|undefined/i);
show({...family,yard:{step:'directory',price:12000,guest:{name:'Guest job',number:1,deed:9,pay:750}},actions:[]});
assert.match(nodes.details.read(),/Guest slip S–9.*750/);
show(survey);assert(!nodes.ticket.hidden);assert.doesNotMatch(nodes.details.read(),/Twin Palms|Southside/);
console.log('PASS: Owner offer, private shortfall, signatures, ledger, guest pay and reserved branch controls');

// Role-specific controls are derived from the current, stamped server offer.
import {dispatch,partners,ballot,job} from './ui-pass-states.mjs';
const byKey=(name,key)=>nodes[name].querySelectorAll('button').find(b=>b.actionKey===key);
const keyDown=key=>messages.keydown({key,preventDefault(){}});
const settle=()=>new Promise(resolve=>setImmediate(resolve));
show(dispatch,'open');
assert.match(nodes.details.read(),/Each in a pair.*625.*700.*Crew fee.*1,250/);
assert.deepEqual(nodes.routes.querySelectorAll('button').map(b=>b.actionKey),['picker','sunday','yard','locker']);
await click('Calls ▾');assert(!nodes.cases.hidden);
assert.equal(nodes.cases.querySelectorAll('button').length,5);
assert.match(nodes.cases.read(),/004.*Last Stop.*Specialist preview/);
keyDown('Escape');assert(nodes.cases.hidden && document.activeElement.actionKey==='picker');
const tabs=nodes.routes.querySelectorAll('button');
tabs.forEach((btn,i)=>{btn.getBoundingClientRect=()=>({left:i*100,width:100,top:0,height:30})});
for(const btn of [...nodes.controls.querySelectorAll('button'),nodes.refresh,nodes.exit])btn.getBoundingClientRect=()=>({left:0,top:240,width:70,height:40});
keyDown('ArrowRight');assert.equal(document.activeElement.actionKey,'sunday');
await click('Calls ▾');await click('002   The Lunch Box');
assert.deepEqual(sent.pop(),{path:'/act',id:'other',stamp:'dispatch-001'});
show({...dispatch,stamp:'new-call',order:2,actions:dispatch.actions.map(a=>a.id==='other'?act('other','View 001 · Two of a Kind'):a)});
assert(nodes.cases.hidden);assert.equal(nodes.title.textContent,'The Lunch Box');
await click('Southside');assert.deepEqual(sent.pop(),{path:'/act',id:'yard',stamp:'new-call'});
show(partners);
assert.match(nodes.details.read(),/2 \/ 4 signed.*Parker.*Pending.*\$0.*Jordan.*Signed.*\$0/);
const oldSign=byKey('controls','ySign'),prev=sent.length;
byKey('controls','yLess').focus();nodes.scroll.scrollTop=105;
show({phase:'board',page:'yard',yard:{step:'wait'},stamp:'busy',objective:'Filing.',actions:[]});
const changed={...partners,stamp:'adjusted',actions:partners.actions.filter(a=>a.id!=='ySign'),yard:{...partners.yard,total:11750,charge:6000,after:6000,members:partners.yard.members.map(m=>({...m,signed:false,pledge:m.me?6000:m.pledge}))}};
show(changed);assert.equal(nodes.scroll.scrollTop,105);assert.equal(document.activeElement,byKey('controls','yLess'));
assert.match(nodes.details.read(),/250 needed.*0 \/ 4 signed/);
oldSign.click();await settle();assert.equal(sent.length,prev);
show(ballot);assert.match(nodes.details.read(),/Waiting for Riley/);
assert.equal(nodes.scroll.scrollTop,0);
await click('Cancel project · Release hold');assert.equal(sent.length,prev);
show({...ballot,stamp:'new-vote'});assert(!nodes.controls.read().includes('Confirm project cancellation'));
await click('Cancel project · Release hold');await click('Confirm project cancellation');
assert.deepEqual(sent.pop(),{path:'/act',id:'yStopPlan',stamp:'new-vote'});
show(job);assert.match(nodes.details.read(),/Each in a pair.*750.*Solo pay.*1,500/);
await click('Invite for this job · Riley');assert.deepEqual(sent.pop(),{path:'/act',id:'yHelp_pair_2_3',stamp:job.stamp});
show(sundayLedger);
assert.equal(nodes.details.querySelectorAll('button').length,3);
assert(!nodes.controls.read().includes('Compare ·'));
byKey('details','sunCompare2').click();await settle();
assert.deepEqual(sent.pop(),{path:'/act',id:'sunCompare2',stamp:sundayLedger.stamp});
await click('← Dispatch');assert.deepEqual(sent.pop(),{path:'/act',id:'sunExit',stamp:sundayLedger.stamp});
show(survey);assert(nodes.routes.hidden&&nodes.cases.hidden&&nodes.backlinks.hidden);
assert(!nodes.notice.textContent.includes('Unable to read'));
console.log('PASS: UI navigation, directional keys, offers, focus across pending saves, stale buttons, confirmation reset, pay and inline comparisons');

// The server reuses "other" for 002 from 001 and 001 from every other call.
for(const order of [1,2,3,4,5,6]){
  const ids=['','other','second','third','fourth','fifth','sixth'];
  const offered=[1,2,3,4,5,6].filter(n=>n!==order);
  const actions=[act('yard'),act('locker'),...offered.map(n=>act(order===1&&n===2?'other':ids[n],'View 00'+n))];
  show({...dispatch,admin:false,order,actions,stamp:'public-'+order,locked:order===4,walk:order>=5},'open');
  assert(!nodes.routes.hidden && !byKey('routes','sunday'));
  assert(!nodes.controls.querySelectorAll('button').length);
  const summary=nodes.details.read();
  assert.doesNotMatch(summary,/undefined|NaN|Invite Riley|Solo available/);
  if(order>=5){assert.match(summary,/No car, fees, slip or rep/);assert.doesNotMatch(summary,/Crew fee|rep on completion/);}
  else if(order===3)assert.match(summary,/Each in a pair.*300.*Crew fee.*600/);
  else if(order===4){assert.match(summary,/Host rank required/);assert.doesNotMatch(summary,/rep on completion/);}
  await click('Calls ▾');
  assert.deepEqual(nodes.cases.querySelectorAll('button').map(btn=>Number(btn.textContent.slice(0,3))),offered);
  keyDown('Escape');
}
console.log('PASS: all six call pickers, visitor restrictions, locked previews, stand-down shares and unpaid walk-throughs');

const roadJob={order:1,phase:'board',stamp:'road1',award:125,transfer:{name:'Depot',metres:2200},objective:'Stand in a parking space.',actions:[act('story'),act('yard'),act('locker'),act('solo','Mark pickup · Solo')]};
show(roadJob,'open');assert.equal(nodes.title.textContent,'Depot');
assert.match(nodes.details.read(),/Automatic handoff.*escort.*125/);
assert.doesNotMatch(nodes.details.read(),/Search|plate|digits|inspection/i);
show({...roadJob,phase:'returning',role:'driver',stamp:'road2',distance:723,elapsed:12,object:42,actions:[],objective:'Park within 25 m.'});
show(null,'close');assert.match(nodes.hud.read(),/Depot.*723 m.*Park within 25 m.*4:48/);
show({...roadJob,phase:'returned',stamp:'road3',hold:2,duration:3,elapsed:30,object:42,objective:'Stay nearby.'});
assert.match(nodes.hud.read(),/Handoff.*1s/);
show({phase:'complete',stamp:'road4',order:1,receipt:{id:33,transfer:'Depot',order:1,shares:[],seconds:50,rush:150,base:1250,total:1400},actions:[]},'open');
assert.match(nodes.details.read(),/Transfer · Depot/);assert.doesNotMatch(nodes.details.read(),/Search|hints|Two of a Kind/);
console.log('PASS: transfer pickup, role guidance, park countdown and separate transfer slip');
const service={name:'Southside Xero',first:900,remaining:1200};
const via={...roadJob,stamp:'fuel1',transfer:{...roadJob.transfer,service},actions:[...roadJob.actions,act('fuel','Go direct')]};
show(via,'open');
assert.match(nodes.details.read(),/Southside Xero.*quarter tank.*tap the horn/);
await click('Go direct');assert.deepEqual(sent.pop(),{path:'/act',id:'fuel',stamp:'fuel1'});
const sample={plate:'SC001 27',seen:true,before:97,after:81,doors:1,windows:0,station:service.name};
show({...via,stamp:'fuel2',fuelStop:true,phase:'returning',vehicle:sample,role:'driver',object:42,distance:14,actions:[act('refuel','Fill tank')]});
await click('Fill tank');assert.deepEqual(sent.pop(),{path:'/act',id:'refuel',stamp:'fuel2'});
show(null,'close');assert.match(nodes.hud.read(),/Fuel stop.*Southside Xero.*SC001 27.*Then Depot/);
const fleetSlip={phase:'complete',stamp:'fuel3',order:1,receipt:{id:34,transfer:'Depot',order:1,shares:[],seconds:55,rush:150,base:1250,total:1400,vehicle:sample},actions:[]};
show(fleetSlip,'open');assert.match(nodes.details.read(),/Plate read.*SC001 27.*97% → 81%.*Windows 0.*Doors 1.*Southside Xero/);
show({...fleetSlip,receipt:{...fleetSlip.receipt,vehicle:{plate:'SC888 27'}}});
assert.match(nodes.details.read(),/Assigned plate.*Incomplete readings/);
assert.doesNotMatch(nodes.details.read(),/New damage|undefined|NaN/);
console.log('PASS: fuel option, horn fallback, plate, inspection and no made-up comparison');

const breakdown={...roadJob,stamp:'roadside',transfer:{...roadJob.transfer,roadside:true},actions:[...roadJob.actions,act('roadside','Switch to regular transfer')]};
show(breakdown,'open');assert.match(nodes.details.read(),/Empty tank/);
await click('Switch to regular transfer');assert.deepEqual(sent.pop(),{path:'/act',id:'roadside',stamp:'roadside'});
show({...breakdown,phase:'boarding',role:'spotter',vehicle:{plate:'SC023 27',tank:0},object:42,roadside:true,work:{kind:'rescue'},duration:4,hold:2,objective:'Priming the fuel system.',actions:[]});
show(null,'close');assert.match(nodes.hud.read(),/Roadside help.*Fuel 0%.*Priming.*Service · 2s/);
console.log('PASS: roadside selection, empty tank and timed service HUD');

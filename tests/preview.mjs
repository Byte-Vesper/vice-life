import http from 'node:http';
import fs from 'node:fs';
const root=new URL('../resources/coop-repo/ui/',import.meta.url)
const demo={order:2,stamp:'demo',members:[{name:'Morgan',role:'driver'},{name:'Riley',role:'spotter',me:true}],role:'spotter',object:42,target:{x:1}};
const variants={
  family:{...demo,phase:'favor',sticker:'turtle',objective:'Match the family’s sticker to the right box. No rush clock yet.',last:'Mari • Stay on foot within 8 m. Read both notes. You can split the work or do both in sequence.',actions:[{id:'turtle',label:'Return turtle box'},{id:'rocket',label:'Return rocket box'},{id:'door',label:'Log door dent'},{id:'bumper',label:'Log bumper scrape'},{id:'cancel',label:'Cancel call for free',style:'danger'}]},
  board:{phase:'board',objective:'Choose a partner or take the call solo. Start on foot.',actions:[{id:'pair_2_1',label:'Invite Riley',style:'primary'},{id:'solo',label:'Take call solo'}]},
  survey:{phase:'survey',number:1,revision:3,target:{x:1},bay:{x:45},objective:'Both check the lot and approve on foot. Stand at blue for dispatch.',members:[{name:'Morgan',role:'driver',me:true},{name:'Riley',role:'spotter',ready:true}],last:'Riley approved the current fee, roles and lot.',actions:[{id:'ready',label:'Approve terms v3',style:'primary'},{id:'target',label:'Move pickup here'},{id:'bay',label:'Move return bay here'},{id:'turn',label:'Mark optional wide turn'},{id:'swap',label:'Swap starting roles'},{id:'check',label:'Check pickup clearance'},{id:'cancel',label:'Cancel call for free',style:'danger'}]},
  search:{phase:'search',number:1,role:'spotter',object:42,target:{x:1},objective:'Spotter • Compare the sightings with order 27. Pin a lead.',last:'Mari • One Dominator assigned. Check both screens for duplicates. Use the report cards for plate digits. No passengers on this run.',actions:[{id:'photo',label:'Read painted-plane report'},{id:'pin',label:'Pin rear lot for both'},{id:'inspect',label:'Check plate on foot',style:'primary'},{id:'hint',label:'Ask Mari for a hint'},{id:'cancel',label:'Cancel call for free',style:'danger'}]},
  complete:{phase:'complete',actions:[{id:'pair_2_1',label:'Invite Riley',style:'primary'},{id:'solo',label:'Take call solo'}],objective:'Choose a partner or take the call solo. Start on foot.',receipt:{id:7,total:1400,base:1250,rush:150,route:'Wide',seconds:289,search:41,hints:0,shares:[{amount:700,name:'Morgan',role:'driver',credits:['Signed for pickup','Delivered the Dominator']},{amount:700,name:'Riley',role:'spotter',credits:['Cleared plate 72','Matched plate 27','Called the route']}]}}
}
variants.locker={phase:'board',page:'locker',drawing:8,returns:2,bothRoles:true,actions:[{id:'desk',label:'Back to dispatch',style:'primary'}],history:[{...variants.complete.receipt,id:8,order:2,favor:true,shares:[{name:'Riley',role:'driver',amount:700,credits:['Recorded the old door dent','Delivered the Dominator']},{name:'Morgan',role:'spotter',amount:700,credits:['Returned the lunch box','Opened the intake sheet']}]},variants.complete.receipt]};
variants.lunch={phase:'board',order:2,objective:'Choose a call, then invite a partner or go solo.',actions:[{id:'other',label:'View 001 · Two of a Kind'},{id:'locker',label:'Crew locker · 2'},...variants.board.actions],drawing:8,receipt:variants.locker.history[0]};
variants.board.actions.unshift({id:'other',label:'View 002 · The Lunch Box'},{id:'locker',label:'Crew locker · 0'});
variants.survey.actions.push({id:'switch',label:'Propose The Lunch Box'});
const badge={rank:'Contractor',points:750,floor:500,goal:1500,nextRank:'Specialist'};
const crew=[{name:'Morgan',role:'driver',me:true},{name:'Riley',role:'spotter'}];
const cancel={id:'cancel',label:'Cancel call for free',style:'danger'};
const sample={order:3,stamp:'desk1',issued:'14 May',registration:'KJ 418',role:'driver',members:crew,award:250,badge};
variants.paid={...sample,phase:'board',members:[],objective:'Choose a call, then invite a partner or go solo.',actions:[{id:'other',label:'View 001 · Two of a Kind'},{id:'second',label:'View 002 · The Lunch Box'},{id:'locker',label:'Crew locker · 5'},{id:'pair_2',label:'Invite Riley',style:'primary'},{id:'solo',label:'Take call solo'}]};
variants.evidence={...sample,phase:'evidence',target:{x:1},reading:'plate',paid:'16 May',paymentBy:'Riley',objective:'Red • Match the registration to the sighting card on foot.',last:'Riley found the newer receipt dated 16 May.',actions:[{id:'plate1',label:'Report KJ 418'},{id:'plate2',label:'Report KJ 481'},cancel]};
variants.standdown={...sample,phase:'standdown',paid:'16 May',paymentBy:'Riley',plateBy:'Morgan',members:[crew[0],{...crew[1],ack:true}],objective:'Mari confirmed the balance is clear. Leave the car and acknowledge the stand-down.',last:'Riley copied the stand-down. Waiting for the other confirmation.',actions:[{id:'ack',label:'Acknowledge stand-down',style:'primary'},cancel]};
variants.filed={...sample,phase:'complete',members:[],objective:'Order withdrawn. The owner keeps the car.',receipt:{id:'D-1',order:3,proof:{issued:'14 May',paid:'16 May',plate:'KJ 418'},total:600,rush:0,base:600,shares:[{...crew[0],credits:['Matched KJ 418','Confirmed stand-down'],amount:300,rep:250},{...crew[1],credits:['Found payment on 16 May','Called dispatch','Confirmed stand-down'],amount:300,rep:125}]},actions:[{id:'desk',label:'Another call',style:'primary'},{id:'locker',label:'Crew locker'}]};
variants.locker.badge=badge;
variants.locker.firstDesk='D-1';variants.locker.standdowns=1;variants.locker.history.unshift(variants.filed.receipt);
const sheet={round:1,plate:'JF 218',area:'Harbor loop',a:'Bait counter',b:'Ice house',signA:'Striped awning',signB:'Silver chimneys',first:'Freight gate • heading out with the early ferry traffic.',clue:'Under two silver stacks. I can see vapor from the roof.'};
const specialist={rank:'Specialist',points:1900,goal:3500,floor:1500,nextRank:'Professional'};
variants.predict={...demo,order:4,phase:'predict',object:null,runSheet:sheet,objective:'Match Dani’s latest clue to a stop. The driver has 75 seconds once you pin it.',last:'Morgan sent the latest radio report. Compare it with the stop signs.',actions:[{id:'stopa',label:'A · Bait counter'},{id:'stopb',label:'B · Ice house'},cancel]};
variants.watch={...demo,order:4,phase:'watch',role:'driver',members:crew,object:null,runSheet:{...sheet,chosen:'B',remaining:54,distance:16},objective:'Driver • Stop on foot 8–24 m from red. Keep the parking space clear.',last:'Riley pinned stop B. Approach on foot and leave red clear.',actions:[{id:'watch',label:'Check the stop on foot',style:'primary'},cancel]};
variants.patch={order:4,phase:'complete',stamp:'s-1',badge:specialist,firstTrail:'S-1',trails:1,objective:'Handoff complete. Compare credits or take another call.',actions:variants.filed.actions,receipt:{...variants.complete.receipt,id:'S-1',order:4,seconds:62,route:'Direct',trail:{rounds:1,area:'Harbor loop',name:'Ice house',plate:'JF 218',stop:'B'},shares:[{...crew[0],amount:700,rep:400,credits:['Relayed Dani’s update','Confirmed the sighting','Signed for pickup','Delivered the Dominator']},{...crew[1],amount:700,rep:400,credits:['Predicted the stop','Checked parked car','Called the route','Opened the intake sheet']}]}};
variants.shelf={...variants.locker,firstTrail:'S-1',trails:1,returns:5,standdowns:4,firstDesk:'D-1',drawing:3,bend:4,badge:specialist,history:[variants.patch.receipt,variants.filed.receipt]};
const valet={hotel:'The Marlin',time:'18:40',guest:'R. Sol',gate:'Palm',route:'Wide',note:'The valet caught the low wall just below the left headlight.'};
const hotelCrew=[{name:'Morgan',role:'driver',me:true},{name:'Riley',role:'spotter'}];
const panelCase={order:5,role:'driver',phase:'search',number:12,stamp:'v5',members:hotelCrew,object:3412,target:{x:0},valet,objective:'Driver • Stand within 8 m of red. Match the old scrape to the panel.',last:'Ellis • Compare object numbers. Leave one Paragon parked and empty for three seconds. Driver checks the panel.',actions:[{id:'panel1',label:'Front bumper'},{id:'panel2',label:'Driver’s door'},{id:'panel3',label:'Rear quarter'},{id:'cancel',label:'Cancel call for free',style:'danger'}]};
const signed={order:5,phase:'complete',stamp:'p5',badge:{rank:'Professional',points:4000,floor:3500,goal:7500,nextRank:'Elite'},firstValet:'P-1',valets:1,objective:'Handoff complete. Compare credits or take another call.',receipt:{order:5,id:'P-1',base:1250,total:1400,rush:150,route:'Wide',seconds:79,search:52,valet:{...valet,note:null,panel:'Front bumper',deduction:0},shares:[{...hotelCrew[0],credits:['Presented appointment','Logged pre-existing scrape','Signed for pickup','Cleared service arch','Delivered the Paragon'],amount:700,rep:500},{...hotelCrew[1],credits:['Cleared Palm gate','Booked service arch','Opened the intake sheet'],amount:700,rep:500}]},actions:[{id:'desk',label:'Another call',style:'primary'},{id:'locker',label:'Crew locker'}]};
variants.inspection=panelCase;variants.valet=signed;
variants.concierge={...panelCase,phase:'exitplan',role:'spotter',members:demo.members,object:null,target:null,bay:{x:30},walk:true,valet:{...valet,extra:42,note:null,route:null},objective:'Spotter • Book a way out. The service arch is wider but adds a checkpoint.',last:'Concierge • You’re on the list. The courtyard is tight. We can open the service arch.',actions:[{id:'courtyard',label:'Direct · Courtyard'},{id:'service',label:'Wide · Service arch'},cancel]};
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
variants.signal=signalCase;variants.hook=keySlip;
import {sunday,sundayLedger} from './sunday-states.mjs';
Object.assign(variants,{sunday,sundayLedger});
import {family,southside,openingDay} from './yard-states.mjs';
Object.assign(variants,{familyOffer:family,southside,openingDay});
import * as uiPass from './ui-pass-states.mjs';
Object.assign(variants,uiPass);
const srv=http.createServer((req,res)=>{
  const url=new URL(req.url,'http://localhost')
  if(req.method==='POST'&&['/act','/close'].includes(url.pathname)){res.writeHead(200,{'Content-Type':'application/json'});res.end('{"ok":true}');return}
  if(url.pathname==='/'){
    const state=variants[url.searchParams.get('stage')]||variants.dispatch
    res.writeHead(200,{'Content-Type':'text/html;charset=utf-8','Cache-Control':'no-store'})
    res.end(fs.readFileSync(new URL('index.html',root),'utf8').replace('</body>','<style>body{background:#15272e}</style><script>addEventListener("load",()=>postMessage('+JSON.stringify({type:url.searchParams.has('hud')?'state':'open',data:state})+',location.origin))</script></body>'))
    return
  }
  if(['/board.css','/board.js'].includes(url.pathname)){
    res.writeHead(200,{'Content-Type':url.pathname.endsWith('.js')?'text/javascript':'text/css','Cache-Control':'no-store'})
    res.end(fs.readFileSync(new URL(url.pathname.slice(1),root)));return
  }
  res.writeHead(404);res.end()
})
if(process.env.VICE_PREVIEW_SECONDS)setTimeout(()=>srv.close(),Math.max(30,Number(process.env.VICE_PREVIEW_SECONDS))*1000).unref()
srv.listen(0,'127.0.0.1',()=>console.log('http://127.0.0.1:'+srv.address().port+'/'))

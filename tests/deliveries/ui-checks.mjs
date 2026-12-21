import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
const root='resources/coop-deliveries/ui/',events={},calls=[],nodes={};
class Element{
  constructor(tag){this.tag=tag;this.hidden=false;this.style={};this.children=[];this.textContent='';}
  append(node){this.children.push(node)}
  replaceChildren(){this.children=[]}
  setAttribute(key,value){this[key]=value}
  querySelectorAll(){return this.children.filter(b=>b.tag==='button')}
  text(){return [this.textContent,...this.children.map(c=>c.text())].join(' ')}
  click(){if(!this.disabled)this.onclick()}
  focus(){document.activeElement=this}
}
for(const [,id] of fs.readFileSync(root+'index.html','utf8').matchAll(/ id="([^"]+)"/g))nodes[id]=new Element();
const document={getElementById:id=>nodes[id],createElement:tag=>new Element(tag)};
let poll;
const context={document,window:{addEventListener:(event,fn)=>events[event]=fn},GetParentResourceName:()=> 'coop-deliveries',
  setInterval:fn=>{poll=fn},setTimeout:()=>{},fetch:async(url,options)=>{calls.push({url,data:JSON.parse(options.body)});return {ok:true,json:async()=>({ok:true})}}};
vm.runInNewContext(fs.readFileSync(root+'menu.js','utf8'),context);
const send=data=>events.message({data}),escape=()=>events.keydown({key:'Escape',preventDefault(){}});
const action=id=>nodes.actions.children.find(b=>b.verb===id);
let seq=0;
const show=o=>send({type:'courier-state',data:{session:7,seq:++seq,name:'Morgan',stamp:seq,ready:true,free:true,hold:4,reach:25,gather:100,...o}});
send({type:'courier-open',session:7});
show({stage:'crew',people:{}});
assert.match(nodes.details.text(),/Waiting for a free partner/);
show({stage:'crew',people:[{id:2,name:'Riley'}]});
action('invite_2').click();action('invite_2').click();
assert.equal(calls.length,1);assert.deepEqual(calls[0].data,{session:7,action:'invite_2',stamp:2});
show({stage:'crew',invite:{name:'Riley',left:36}});action('accept').click();
assert.equal(calls.at(-1).data.action,'accept');
show({stage:'ready',partner:'Riley',leader:false,together:true});
assert(!action('start'));assert.match(nodes.details.text(),/Waiting for Riley/);
show({stage:'ready',partner:'Riley',leader:true,together:true,canStart:true});
action('start').click();assert.equal(calls.at(-1).data.action,'start');
const run={stage:'pickup',partner:'Riley',job:{id:9,pickup:'Depot',destination:'Bakery',left:83,pay:320,arrived:2,held:3}};
show(run);assert.match(nodes.details.text(),/320.*1:23.*Depot.*Bakery.*2\/2.*3 \/ 4/);
const oldCancel=action('cancel');oldCancel.click();assert.match(oldCancel.text(),/without pay/);escape();
assert(!nodes.panel.hidden);assert.equal(calls.length,3);
show({...run,stage:'delivery'});oldCancel.click();assert.equal(calls.length,3);
action('cancel').click();action('cancel').click();assert.equal(calls.at(-1).data.action,'cancel');
nodes['receipt-tab'].click();
for(const state of ['processing','review','submitted','settled']){
  show({stage:'ready',receipt:{state,amount:320,job:9}});assert(!action('claim'));assert.match(nodes.details.text(),/320/);
}
show({stage:'ready',canClaim:true,receipt:{state:'owed',amount:320,job:9}});
const stamp=seq;action('claim').click();assert.equal(calls.length,4);
show({stage:'ready',stamp,canClaim:true,receipt:{state:'owed',amount:320,job:9}});
action('claim').click();action('claim').click();assert.equal(calls.length,5);
assert.deepEqual(calls.at(-1).data,{session:7,stamp,action:'claim'});
show({stage:'ready',receipt:{state:'submitted',amount:320,job:9}});
show({session:6,stage:'crew'});show({seq:1,stage:'crew'});
assert.match(nodes.details.text(),/Submitted to Online/);assert(!action('claim'));
escape();poll();assert(nodes.panel.hidden);assert.equal(calls.length,6);assert.match(calls.at(-1).url,/\/close$/);
console.log('PASS: courier invitations, stage clock, hold, cancel confirmation, claim states, stale replies and focus release');

send({type:'courier-open',session:7});
show({stage:'ready',canStart:true,leader:true,together:true,partner:'Riley',offer:{pickup:'Depot',destination:'Bakery',metres:1700,pay:320,cargo:'Linen bags'}});
assert.match(nodes.details.text(),/Depot.*Bakery/);assert.match(action('start').text(),/320 each/);
assert.match(nodes.reference.text(),/1.7 km/);
send({type:'courier-close'});
const roadPanel=nodes['road-hud'];
const frame={stage:'pickup',hold:4,reach:25,held:2,arrived:2,distance:22,pickup:'Depot',destination:'Bakery',left:113,pay:320,cargo:'Linen bags',partner:'Riley'};
send({type:'courier-hud',data:frame});assert.match(roadPanel.text(),/Pickup.*Depot.*Loading.*2s/);
send({type:'courier-hud',data:{...frame,stage:'delivery',arrived:1,inside:true}});
assert.match(roadPanel.text(),/Bakery.*Waiting for Riley/);
send({type:'courier-hud',data:{...frame,stage:'delivery'}});
assert.match(roadPanel.text(),/Unloading/);
send({type:'courier-clear'});assert(roadPanel.hidden);
for(const [state,title] of [['review','Host review'],['owed','Unsubmitted'],['submitted','Submitted to Online']]){
  send({type:'courier-result',data:{state,id:12,pay:320}});
  assert(roadPanel.text().includes(title)&&!roadPanel.hidden);
}
console.log('PASS: offer preview, driving, waiting, loading, drop and distinct receipt outcomes');
const parts={...frame,field:true,phase:'load',role:'Runner',hint:'Aim at the car',pay:256,destination:'Tequesta'};
for(const [phase,title] of [['collect','Collect the bag'],['load','Load the car'],['drive','Tequesta'],['unload','Unload the car'],['give','Meet Ellis']]){
  send({type:'courier-hud',data:{...parts,phase}});
  assert.match(roadPanel.text(),/Runner/);
  assert(roadPanel.text().includes(title)&&roadPanel.text().includes(parts.hint));
  assert.doesNotMatch(roadPanel.text(),/Stay here|together within|Waiting for/);
}
send({type:'courier-hud',data:{...parts,atRear:1}});
assert.match(roadPanel.text(),/Loading.*1s/);
send({type:'courier-hud',data:{...parts,phase:'unload',atRear:0}});
assert.match(roadPanel.text(),/Unloading.*2s/);
send({type:'courier-hud',data:{...parts,recover:true}});
assert.match(roadPanel.text(),/Recover the bag/);
send({type:'courier-hud',data:{...parts,phase:'drive',street:'Bayside Ave'}});
assert.match(roadPanel.text(),/Bayside Ave/);
send({type:'courier-clear'});assert(roadPanel.hidden);
send({type:'courier-open',session:7});
show({stage:'delivery',partner:'Riley',job:parts});
assert.match(nodes.details.text(),/Aim at the car/);
assert.doesNotMatch(nodes.details.text(),/Hold |stay within/i);
assert(action('cancel')&&!action('start'));
nodes['receipt-tab'].click();
show({stage:'ready',receipt:{state:'submitted',amount:256,parts:2,job:10}});
assert.match(nodes.details.text(),/Southside parts runs.*2/);
console.log('PASS: five in-world prompts, driving desk and saved parts count');
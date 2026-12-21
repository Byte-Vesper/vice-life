import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
import {fileURLToPath} from 'node:url';
const root=new URL('../../',import.meta.url);
const html=fs.readFileSync(new URL('resources/dealership/ui/index.html',root),'utf8');
const nodes={},events={},requests=[];
let context,time=1000,nextTimer=0;
const timers=new Map();
const advance=ms=>{time+=ms;for(const fn of [...timers.values()])fn();};
class Element{
  constructor(){this.style={};this.value='';this.children=[];this.hidden=false;this.disabled=false;this.textContent='';this.maxLength=80;this.selectionStart=this.selectionEnd=0;}
  replaceChildren(...nodes){this.children=nodes;} append(...nodes){this.children.push(...nodes);} add(node){this.children.push(node);}
  setAttribute(k,v){this[k]=v;}
  focus(){context.document.activeElement=this;} select(){}
  setRangeText(text,start,end){this.value=this.value.slice(0,start)+text+this.value.slice(end);this.selectionStart=this.selectionEnd=start+text.length;}
  click(){if(!this.disabled)this.onclick?.();}
}
for(const [,id]of html.matchAll(/\bid="([^"]+)"/g))nodes[id]=new Element();
nodes.panel.hidden=nodes.confirm.hidden=true;
context={performance:{now:()=>time},setInterval(fn){const id=++nextTimer;timers.set(id,fn);return id;},clearInterval(id){timers.delete(id);},document:{getElementById:id=>nodes[id],createElement:()=>new Element(),body:new Element()},Option:function(text,value){this.text=text;this.value=value;},
  window:{addEventListener:(name,fn)=>events[name]=fn},GetParentResourceName:()=> 'dealership',
  fetch:async(url,options)=>{requests.push({url,data:JSON.parse(options.body)});return {ok:true,json:async()=>({ok:true})};},console};
vm.runInNewContext(fs.readFileSync(new URL('resources/dealership/ui/menu.js',root),'utf8'),context);
const send=data=>events.message({data});
const catalog={cash:5000,cars:[{name:'newcar',category:'Sports',price:1000}],owned:[{name:'oldcar',category:'Owned',price:500}],nearby:true,purchaseEnabled:true};
const state=changes=>send({type:'dealer-state',state:structuredClone({...catalog,...changes})});
const open=(session=1)=>{send({type:'dealer-loading',session,query:'',canType:false});state();};
send({type:'dealer-loading',session:91,query:'newcar',canType:true});
state({cars:[{name:'newcar2',price:20,category:'Sports'},catalog.cars[0]]});
assert.equal(nodes.cars.children[0].children[0].textContent,'newcar');
assert.equal(context.document.activeElement,nodes['buy-tab']);
assert.equal(requests.length,0,'finding a model must never request text capture or a trade');
send({type:'dealer-close'});
const review=()=>{advance(800);nodes.cars.children[0].children[3].click();};
const reply=(q,extra={})=>send({type:'dealer-quote',data:{request:requests.at(-1).data.request,session:requests.at(-1).data.session,quote:q,...extra}});
const offer={id:'public-offer',name:'newcar',action:'buy',amount:1000,cash:5000};
open();assert.equal(nodes.cars.children.length,1);assert.equal(nodes.balance.textContent,'$5,000');
review();assert.equal(nodes.confirm.hidden,false);assert.equal(nodes.commit.disabled,true);assert.match(requests.at(-1).url,/\/quote$/);
assert.equal(requests.at(-1).data.price,undefined);assert.equal(requests.at(-1).data.id,undefined);
nodes.commit.click();assert.equal(requests.length,1,'Cannot confirm until a server offer arrives');
reply(offer);assert.equal(nodes.commit.disabled,false);assert.equal(nodes.commit.textContent,'Buy for $1,000');assert.equal(nodes.after.textContent,'$4,000');
nodes.cancel.click();assert.equal(requests.filter(r=>r.url.endsWith('/confirm')).length,0,'Cancelling never trades');
review();reply(offer);nodes.commit.click();nodes.commit.click();
assert.equal(requests.filter(r=>r.url.endsWith('/confirm')).length,1,'Double click sends one confirmation');
assert.equal(requests.at(-1).data.quote,'public-offer');assert.equal(requests.at(-1).data.price,undefined);
state({trade:{action:'buy',name:'newcar',amount:1000,status:'pending'}});
assert.match(nodes.status.textContent,/waiting to save/);assert.equal(nodes.cars.children[0].children[3].disabled,true);
nodes.cancel.click();nodes['check-status'].click();assert.match(requests.at(-1).url,/\/status$/);
state({trade:{action:'buy',name:'newcar',amount:1000,status:'committed'},cash:4000});
assert.match(nodes.status.textContent,/confirmed and saved/);assert.equal(nodes.balance.textContent,'$4,000');
assert.equal(nodes.cars.children[0].children[3].disabled,false);
nodes['sell-tab'].click();review();
assert.equal(requests.at(-1).data.action,'sell');assert.equal(requests.at(-1).data.name,'oldcar');
reply({...offer,id:'sale-offer',action:'sell',name:'oldcar',amount:500});assert.equal(nodes.commit.textContent,'Sell for $500');assert.equal(nodes.after.textContent,'$5,500');
nodes.commit.click();
assert.equal(nodes.commit.textContent,'Checking trade…','Earlier purchase cannot acknowledge a new sale');
state({trade:{action:'buy',name:'newcar',amount:1000,status:'committed'},cash:4000});
assert.equal(nodes.commit.textContent,'Checking trade…');assert.doesNotMatch(nodes['confirm-info'].textContent,/confirmed and saved/);
state({trade:{action:'sell',name:'oldcar',amount:500,status:'committed'},cash:5500,owned:[]});
assert.equal(nodes.commit.textContent,'Saved');assert.match(nodes['confirm-info'].textContent,/confirmed and saved/);
nodes.cancel.click();state({trade:{action:'buy',name:'newcar',amount:1000,status:'review'}});
assert.match(nodes.status.textContent,/not confirmed/);assert.equal(nodes.cars.children[0].children[3].disabled,true);
const confirmations=requests.filter(r=>r.url.endsWith('/confirm')).length;
nodes['check-status'].click();nodes.refresh.click();assert.equal(requests.filter(r=>r.url.endsWith('/confirm')).length,confirmations);
open(2);review();const oldRequest=requests.at(-1).data.request;nodes.cancel.click();
send({type:'dealer-quote',data:{session:2,request:oldRequest,quote:offer}});assert.equal(nodes.confirm.hidden,true);
review();send({type:'dealer-quote',data:{session:1,request:requests.at(-1).data.request,quote:offer}});assert.equal(nodes.commit.disabled,true);
reply(null,{error:'The price changed. Refresh.'});assert.match(nodes['confirm-info'].textContent,/price changed/);assert.equal(nodes.commit.disabled,true);
nodes.cancel.click();state({owned:{}});nodes['sell-tab'].click();assert.equal(nodes.cars.children.length,0);
open(3);nodes.search.value='missing';nodes.search.oninput();assert.equal(nodes.cars.children.length,0);
nodes.search.value='new';nodes.search.oninput();assert.equal(nodes.cars.children.length,1);
nodes.search.focus();nodes.search.selectionStart=nodes.search.selectionEnd=3;
nodes.search.onkeydown({key:'c'});nodes.search.onkeyup({key:'c'});assert.equal(nodes.search.value,'newc');
open(4);context.window.SixMPad={openKeyboard:()=>true,dismiss:()=>{}};
send({type:'dealer-loading',session:4,canType:true});state();
send({type:'dealer-edit',session:4,edit:'new'});assert.equal(nodes.search.value,'new');
send({type:'dealer-edit',session:3,edit:'bad'});assert.equal(nodes.search.value,'new');
review();events.keydown({key:'Escape',preventDefault(){}});assert.equal(nodes.confirm.hidden,true);
events.keydown({key:'Escape',preventDefault(){}});assert.equal(nodes.panel.hidden,true);
console.log('PASS: buy/sell review and confirmation, pending/committed UI, no replay, private data exclusion, empty garage, stale replies, search and Escape');

open(8);state({cars:[{name:'Over',category:'Sports',price:8700},{name:'City',category:'Coupe',price:4300},{name:'Daily',category:'Sedan',price:2800}]});
nodes.budget.click();assert.equal(nodes.cars.children.length,2);
nodes.sort.click();assert.equal(nodes.cars.children[0].children[0].textContent,'Daily');
nodes.search.value='City';nodes.search.oninput();assert.equal(nodes.matches.textContent,'1 vehicle');
nodes['sell-tab'].click();assert.equal(nodes.search.value,'');assert(nodes.budget.hidden);
assert.equal(nodes.cars.children[0].children[0].textContent,'oldcar');
console.log('PASS: sale and purchase projections, budget, sorting, count and inventory switch');

// No live connection. Drop an offer, deliver it late, then replace the price.
const count=name=>requests.filter(r=>r.url.endsWith('/'+name)).length;
const previous=count('confirm');
open(9);review();
const lost=requests.at(-1).data;
advance(8500);
assert.match(nodes['confirm-info'].textContent,/didn.t arrive|timed out/i,'Missing quote must leave the loading state');
assert(!nodes.renew.hidden&&nodes.commit.disabled);
nodes.renew.click();nodes.renew.click();
const second=requests.at(-1).data;
assert.equal(second.name,lost.name);assert.notEqual(second.request,lost.request);
send({type:'dealer-quote',data:{...lost,quote:offer}});
assert(nodes.commit.disabled);
reply({...offer,amount:1200,seconds:30});
assert.equal(nodes.after.textContent,'$3,800');
advance(25000);assert.match(nodes['offer-time'].textContent,/5s/);
time+=5000; // the browser was suspended and missed the last timer tick
nodes.commit.click();assert.equal(count('confirm'),previous);
assert(nodes.commit.disabled&&!nodes.renew.hidden&&nodes.breakdown.hidden);
nodes.renew.click();reply({...offer,amount:1400,seconds:30,id:'replacement'});
assert.equal(nodes.commit.textContent,'Buy for $1,400');
assert(!nodes['changed-price'].hidden);assert.equal(nodes['changed-price'].textContent,'Price changed from $1,200 to $1,400.');
assert.equal(nodes.after.textContent,'$3,600');assert.equal(count('confirm'),previous);
nodes.commit.click();nodes.commit.click();
assert.equal(count('confirm'),previous+1);assert.equal(requests.at(-1).data.quote,'replacement');
assert(nodes.renew.hidden&&nodes['offer-window'].hidden);
advance(60000);assert(nodes.renew.hidden);assert.equal(timers.size,0);
nodes['review-status'].click();assert.equal(requests.at(-1).url.split('/').pop(),'status');
assert.equal(count('confirm'),previous+1);
state({trade:{name:'newcar',amount:1400,action:'buy',status:'committed'}});
assert.equal(nodes.commit.textContent,'Saved');assert(nodes['review-status'].hidden);
nodes.cancel.click();
open(10);review();nodes.cancel.click();
const beforeFast=count('quote');
nodes.cars.children[0].children[3].click();
assert.equal(count('quote'),beforeFast);
advance(800);assert.equal(count('quote'),beforeFast+1);
nodes.cancel.click();nodes.cars.children[0].children[3].click();nodes.cancel.click();advance(1000);
assert.equal(count('quote'),beforeFast+1);assert.equal(timers.size,0);
nodes['sell-tab'].click();review();
reply({...offer,action:'sell',name:'oldcar',amount:500,seconds:3});
advance(3000);assert(!nodes.renew.hidden&&nodes.commit.disabled);
nodes.renew.click();reply({...offer,action:'sell',name:'oldcar',amount:550,seconds:30});
assert.equal(nodes.after.textContent,'$5,550');assert.equal(count('confirm'),previous+1);
assert.match(nodes['changed-price'].textContent,/Sale proceeds changed/);
state({purchaseEnabled:false});nodes.commit.click();
assert(nodes.commit.disabled&&nodes.renew.hidden&&nodes['changed-price'].hidden);
assert.equal(count('confirm'),previous+1);
send({type:'dealer-close'});advance(35000);
assert.equal(timers.size,0);assert(nodes.panel.hidden);
console.log('PASS: missing and stale quotes, clock expiry, new prices, rapid reviews, buy/sell recovery and read-only trade status');

import fs from 'node:fs';
import vm from 'node:vm';
import assert from 'node:assert/strict';
class Element{
  constructor(){this.value='';this.children=[];this.hidden=true;this.textContent='';}
  replaceChildren(...nodes){this.children=nodes;}
  append(...nodes){this.children.push(...nodes);}
  add(node){this.children.push(node);}
  focus(){} select(){}
  click(){this.onclick?.();}
}
const nodes=Object.fromEntries(['panel','dealer','location','balance','garage','close','category','search','refresh','status','cars','confirm','confirm-title','confirm-info','command','cancel'].map(id=>[id,new Element()]));
const events={},requests=[];
const context={document:{getElementById:id=>nodes[id],createElement:()=>new Element()},Option:function(text,value){this.text=text;this.value=value;},window:{addEventListener:(name,fn)=>events[name]=fn},GetParentResourceName:()=> 'dealership',fetch:async(url)=>{requests.push(url);return {ok:true,json:async()=>({ok:true})};},console};
vm.runInNewContext(fs.readFileSync('resources/dealership/ui/menu.js','utf8'),context);
const send=data=>events.message({data});
send({type:'dealer-loading'});assert.equal(nodes.panel.hidden,false);
send({type:'dealer-state',state:{cash:16000,cars:[{name:'banshee',category:'Sports',price:15000},{name:'emerus',category:'Super',price:35000}]}});
assert.equal(nodes.balance.textContent,'$16,000');assert.equal(nodes.cars.children.length,2);
nodes.category.value='Sports';nodes.category.onchange();assert.equal(nodes.cars.children.length,1);
nodes.cars.children[0].children[3].click();assert.equal(nodes.confirm.hidden,false);assert.equal(nodes.command.value,'/buy banshee');
nodes.cancel.click();assert.equal(nodes.confirm.hidden,true);assert.equal(requests.length,0,'Opening and cancelling never spends money');
nodes.category.value='';nodes.search.value='emer';nodes.search.oninput();assert.equal(nodes.cars.children.length,1);
nodes.cars.children[0].children[3].click();assert.match(nodes['confirm-info'].textContent, /\$19,000 more/);
events.keydown({key:'Escape',preventDefault(){}});assert.equal(nodes.confirm.hidden,true);assert.equal(nodes.panel.hidden,false);
events.keydown({key:'Escape',preventDefault(){}});assert.equal(nodes.panel.hidden,true);assert.deepEqual(requests,['https://dealership/close']);
send({type:'dealer-state',state:{cash:100,cars:{}}});assert.match(nodes.status.textContent,/invalid catalog/);
assert.equal(requests.some(url=>/buy|charge|spent/.test(url)),false);
console.log('PASS: catalog, categories, search, details, insufficient reference funds, cancel, Esc, invalid payload, zero purchase requests');

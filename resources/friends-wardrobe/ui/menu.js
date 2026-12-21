'use strict';
const el=id=>document.getElementById(id);let models=[],busy=false,ready=false,saving=false,saveTimer=null,deleting=null,deleteTimer=null;
const status=text=>{el('status').textContent=text;};
let clothing=false,garmentSelections={},bag={owned:{}},dressed=[],quote=null,body=null;
const stock=()=>window.WARDROBE_GARMENTS||[];
const garment=id=>stock().find(c=>c.id===id);
function invalidatePreview(){
 if(!clothing||!ready)return;
 ready=false;quote=null;dressed=[];el('checked').checked=false;
 el('checkout').hidden=true;el('apply').disabled=true;el('inspect').disabled=true;
 post('cancel');status('Preview your new combination before checking out.');
}
function checkout(){
 quote=null;el('quote-box').hidden=true;
 const pieces=dressed.map(garment).filter(c=>c?.price&&!bag.owned?.[c.id]);
 el('checkout').hidden=!ready||!clothing||!pieces.length;
 el('price').hidden=!!bag.hold;
 el('basket').textContent=bag.hold?'Pending receipt #'+bag.hold.number+' · Do not retry':pieces.map(c=>c.name+' $'+c.price).join(' + ');
 el('my-bag').textContent=Object.keys(bag.owned||{}).length+' boutique pieces owned'+(bag.hold?' · Pending #'+bag.hold.number:bag.last?' · Last receipt #'+bag.last.number+' · $'+bag.last.cost:'');
 el('apply').disabled=busy||!ready||!!pieces.length;
}
el('collection').onchange=()=>{invalidatePreview();if(body)garmentControls(body);};
el('price').onclick=()=>{if(!el('checked').checked)return status('Check the mannequin first.');post('quote',{checked:true});};
el('pass').onclick=checkout;
el('purchase').onclick=()=>{
 if(!quote||!el('checked').checked)return status('Check the preview and request a fresh quote.');
 const token=quote.token;checkout();el('price').hidden=true;
 status('Waiting for your receipt…');post('purchase',{token,checked:true});
};
let page=0;
const sections={
 profile:['profile-tab','Make yourself at home','Choose a character and decide what you wear on arrival.'],
 catalog:['characters','Character presets','Try a mannequin before changing your look.'],
 clothing:['clothing-tab','Clothing workshop','Choose three pieces. Check the fit on the mannequin.'],
 saved:['saved-tab','Saved looks','Your private collection of presets and outfits.']
};
function showTab(id){
 for(const [key,[tab]] of Object.entries(sections)){
  el(key).hidden=id!==key;el(tab).setAttribute('aria-pressed',String(key===id));
 }
 el('fitting').hidden=!ready&&(id==='saved'||id==='profile'||(id==='clothing'&&!clothing));
 el('screen').textContent=sections[id][1];el('hint').textContent=sections[id][2];
 if(!saving&&deleting===null&&!busy)status('');
}
for(const field of ['search','name','nickname']){
 el(field+'-key').onclick=()=>{el(field).focus();window.SixMPad?.openKeyboard?.(el(field));};
}
el('prev').onclick=()=>{if(page>0){page--;render();}};
el('next').onclick=()=>{page++;render();};
function garmentControls(gender){
 garmentSelections={};el('garment-controls').replaceChildren();
 const catalog=Array.isArray(window.WARDROBE_GARMENTS)?window.WARDROBE_GARMENTS:[];
 for(const category of ['Tops','Trousers','Shoes']){
  const rack=el('collection').value;
  const items=catalog.filter(c=>c.category===category&&(c.gender===0||c.gender===gender)&&(!c.price||rack==='shop'||rack==='owned'&&bag.owned?.[c.id]));
  const priority=c=>rack==='shop'?(c.price?0:1):rack==='owned'?(bag.owned?.[c.id]?0:1):0;
  items.sort((a,b)=>priority(a)-priority(b)||a.name.localeCompare(b.name));
  const row=document.createElement('div');row.className='garment-row';const label=document.createElement('label');label.textContent=category;
  const style=document.createElement('select'),variant=document.createElement('select');style.setAttribute('aria-label',category+' style');variant.setAttribute('aria-label',category+' colour');
  for(const name of [...new Set(items.map(c=>c.name))]){
   const entry=items.find(c=>c.name===name);style.add(new Option((entry.price?'$'+entry.price+' · ':'')+name,name));
  }
  function variants(){variant.replaceChildren();for(const item of items.filter(c=>c.name===style.value))variant.add(new Option((item.price?(bag.owned?.[item.id]?'Owned · ':'$'+item.price+' · '):'')+item.variant,item.id));garmentSelections[category]=variant.value;}
  style.onchange=()=>{invalidatePreview();variants();};variant.onchange=()=>{invalidatePreview();garmentSelections[category]=variant.value;};variants();label.append(style,variant);row.append(label);el('garment-controls').append(row);
 }
}
async function post(name,data={}){
 try{const r=await fetch(`https://${GetParentResourceName()}/${name}`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)});if(!r.ok)throw Error();const result=await r.json();if(!result.ok)status(result.message||'This action is unavailable right now.');return result;}
 catch{status('The wardrobe could not be reached. Try again or close the menu.');return {ok:false};}
}
function lock(value){busy=value;el('save').disabled=value||saving||deleting!==null;el('base').disabled=value;el('apply').disabled=value||!ready;el('inspect').disabled=value||!ready;for(const button of document.querySelectorAll('[data-change]'))button.disabled=value||saving||deleting!==null;}
function render(){
 el('models').replaceChildren();el('model-list').scrollTop=0;let count=0;
 for(const model of models){if(el('category').value&&model.category!==el('category').value)continue;if(!model.name.toLowerCase().includes(el('search').value.toLowerCase()))continue;
  if(++count<=page*60||count>(page+1)*60)continue;
  const card=document.createElement('article');card.className='card';const title=document.createElement('strong');title.textContent=model.name;
  const text=document.createElement('p');text.textContent=model.category+' · Preset preview';const button=document.createElement('button');button.dataset.change='true';button.disabled=busy;button.textContent='Preview mannequin';button.onclick=()=>post('preview',{model:model.model});card.append(title,text,button);el('models').append(card);
 }
 el('prev').disabled=page===0;el('next').disabled=(page+1)*60>=count;
 el('count').textContent=count?(1+page*60)+'–'+Math.min(count,(page+1)*60)+' of '+count.toLocaleString('en-US'):'0 matches';
 el('no-match').hidden=count>0;
}
let person=null,decision=null,faceIndex=0;
function showPerson(value){
 person=value||null;decision=null;
 el('person-question').hidden=true;
 el('resident').textContent=person?.name||'New in town';
 el('person-actions').hidden=!person;
 el('return-mode').textContent=person?(person.auto?'Wear on arrival · Free Roam':'Manual return · Free Roam'):'Try a face below or keep your current character.';
 el('auto-person').textContent=person?.auto?'Turn auto off':'Use on join';
 el('on-join').checked=!!person?.auto;
 el('keep-person').textContent=person?'Replace saved character':'Keep current character';
}
function confirmPerson(request,question){
 decision=request;el('person-prompt').textContent=question;
 el('person-question').hidden=false;el('person-question').scrollIntoView?.({block:'nearest'});
}
el('profile-tab').onclick=()=>{showTab('profile');post('list');};
el('try-face').onclick=()=>{
 if(busy)return;
 const pool=models.filter(m=>m.category===el('person-body').value&&m.name.includes(el('person-style').value)&&!/(nude|nudist|underwear|swim|stripper)/i.test(m.name));
 if(!pool.length)return status('Try another collection.');
 const pick=pool[faceIndex++%pool.length];
 post('preview',{model:pick.model});
};
el('dress-person').onclick=()=>el('clothing-tab').click();
el('wear-person').onclick=()=>post('person',{mode:'wear'});
el('auto-person').onclick=()=>{if(person)post('person',{mode:'auto',auto:!person.auto});};
el('forget-person').onclick=()=>confirmPerson({mode:'forget'},'Remove this ID? You keep your current appearance and saved looks.');
el('keep-person').onclick=()=>{
 const name=el('nickname').value.trim()||person?.name;
 if(!name)return status('Choose a name for your character.');
 if(ready||busy)return status('Finish your preview before saving.');
 const auto=el('on-join').checked;
 confirmPerson({mode:'keep',name,auto},(person?'Replace '+person.name+' with ':'Save ')+name+(auto?' and wear this look on arrival?':' for manual use?'));
};
el('abort-person').onclick=()=>{decision=null;el('person-question').hidden=true;};
el('confirm-person').onclick=()=>{
 if(!decision||busy)return;
 const request=decision;decision=null;el('person-question').hidden=true;
 status('Waiting for your saved character…');post('person',request);
};
function saved(list){
 const n=Array.isArray(list)?list.length:0;
 el('saved-count').textContent=n+(n===1?' saved look':' saved looks');
 el('empty-looks').hidden=n!==0;
 el('looks').replaceChildren();for(const look of Array.isArray(list)?list:[]){
 const card=document.createElement('article');card.className='card';const name=document.createElement('strong');name.textContent=look.name;const detail=document.createElement('p');detail.textContent=look.outfit?'Saved three-piece outfit':look.model?'Saved character preset':'Original character';
 const wear=document.createElement('button');wear.textContent='Wear look';wear.dataset.change='true';wear.disabled=busy;wear.onclick=()=>post('wear',{name:look.name});
 const remove=document.createElement('button');remove.className='danger';remove.textContent='Delete saved slot';remove.dataset.change='true';remove.disabled=busy||saving||deleting!==null;
 const question=document.createElement('div');question.className='delete-question';question.hidden=true;question.setAttribute('role','group');question.setAttribute('aria-label','Confirm deletion of '+look.name);
 const warning=document.createElement('p');warning.textContent='Delete saved slot “'+look.name+'”? Your current appearance stays equipped.';
 const confirm=document.createElement('button');confirm.textContent='Confirm delete';confirm.className='danger';
 const cancel=document.createElement('button');cancel.textContent='Keep outfit';
 cancel.onclick=()=>{question.hidden=true;remove.hidden=false;};
 remove.onclick=()=>{if(busy||saving||deleting!==null)return;question.hidden=false;remove.hidden=true;};
 confirm.onclick=async()=>{
  if(busy||saving||deleting!==null)return;
  deleting=look.name;confirm.disabled=true;cancel.disabled=true;lock(busy);status('Deleting saved slot — waiting for the server…');
  deleteTimer=setTimeout(()=>{deleting=null;lock(busy);status('No delete acknowledgement arrived. Refresh Saved looks before retrying.');},10000);
  const result=await post('delete',{name:look.name});
  if(!result.ok){clearTimeout(deleteTimer);deleting=null;lock(busy);confirm.disabled=false;cancel.disabled=false;}
 };
 question.append(warning,confirm,cancel);card.append(name,detail,wear,remove,question);el('looks').append(card);
}}
function close(){window.SixMPad?.dismiss?.(false,false);post('close');el('panel').hidden=true;}
el('close').onclick=close;el('characters').onclick=()=>showTab('catalog');el('saved-tab').onclick=()=>{showTab('saved');post('list');};
el('clothing-tab').onclick=()=>{showTab('clothing');el('garment-controls').replaceChildren();garmentSelections={};post('clothing');};
el('preview-outfit').onclick=()=>{const items=['Tops','Trousers','Shoes'].map(c=>garmentSelections[c]);if(items.some(i=>!i)){status('Wait for a supported body and all three clothing choices.');return;}post('outfit-preview',{items});};
el('category').onchange=el('search').oninput=()=>{page=0;render();};el('cancel').onclick=()=>post('cancel');
el('inspect').onclick=()=>post('inspect');
el('apply').onclick=async()=>{if(!ready||busy)return;if(clothing&&!el('checked').checked){status('Inspect all three garments, then tick the confirmation box.');return;}lock(true);const r=await post('apply',{checked:clothing&&el('checked').checked});if(!r.ok)lock(false);};
el('base').onclick=async()=>{lock(true);const r=await post('base');if(!r.ok)lock(false);};
el('save').onclick=async()=>{
 if(busy||saving||deleting!==null)return;
 const name=el('name').value.trim();if(!name){status('Enter a name for this look.');return;}
 saving=true;el('save').disabled=true;status('Saving outfit — waiting for the server…');
 saveTimer=setTimeout(()=>{saving=false;el('save').disabled=busy;status('No save acknowledgement arrived. Refresh Saved looks before trying again.');},10000);
 const result=await post('save',{name});
 if(!result.ok){clearTimeout(saveTimer);saving=false;el('save').disabled=busy;}
};el('refresh').onclick=()=>post('list');
window.addEventListener('keydown',e=>{if(e.key==='Escape'&&!el('panel').hidden){
  e.preventDefault();
  const dialog=el('looks').querySelector?.('.delete-question:not([hidden])');
  if(dialog&&!el('saved').hidden){dialog.querySelector('button:last-child')?.click();return;}
  close();
 }});
window.addEventListener('message',({data})=>{
 if(data?.type==='look-open'){
  page=0;
  for(const field of ['search','name','nickname'])el(field+'-key').hidden=typeof window.SixMPad?.openKeyboard!=='function';
  showPerson(null);el('nickname').value='';el('on-join').checked=false;showTab(data.section==='saved'?'saved':data.section==='fitting'||(ready&&clothing)?'clothing':'profile');
  models=Array.isArray(window.WARDROBE_MODELS)?window.WARDROBE_MODELS:[];el('panel').hidden=false;el('category').replaceChildren(new Option('All characters',''));for(const c of [...new Set(models.map(m=>m.category))].sort())el('category').add(new Option(c,c));render();if(!models.length)status('The character catalog could not load. Close and reopen the wardrobe.');
 }
 if(data?.type==='look-close')el('panel').hidden=true;
 if(data?.type==='look-preview'){ready=data.ready===true;clothing=data.clothing===true;el('checked').checked=false;el('outfit-check').hidden=!clothing;el('apply').disabled=busy||!ready;el('inspect').disabled=busy||!ready;el('preview-status').textContent=data.message;el('preview-help').hidden=ready;el('fitting').hidden=!ready&&(!el('saved').hidden||!el('profile').hidden||(!el('clothing').hidden&&!clothing));}
 if(data?.type==='look-preview'){dressed=data.items||[];checkout();}
 if(data?.type==='look-offer'&&ready&&clothing){
  if(!Array.isArray(data.data?.items)||!data.data.items.every(id=>dressed.includes(id))
    ||data.data.items.reduce((sum,id)=>sum+(garment(id)?.price||0),0)!==data.data.cost)return status('The price changed. Check the outfit again.');
  quote=data.data;el('price').hidden=true;el('quote-box').hidden=false;
  el('basket').textContent=quote.items.map(id=>{const c=garment(id);return c.name+' · '+c.variant+' $'+c.price;}).join(' + ');
  el('total').textContent=quote.place+' · Online $'+quote.before+' → $'+(quote.before-quote.cost);
  el('purchase').textContent='Buy for $'+quote.cost;
 }
 if(data?.type==='look-clothing'){
  if(data.fitting)el('collection').value='shop';
  el('body-info').textContent='Leave three metres clear for the mannequin.';body=data.gender;garmentControls(body);checkout();status(data.fitting?'Preview a look first. Nothing is charged until you confirm the price.':'Everyday pieces are free. Visit a fitting room for boutique checkout.');}
 if(data?.type==='look-applying'){lock(true);status(data.message);}
 if(data?.type==='look-applied'){lock(false);status(data.message);}
 if(data?.type==='look-saved'){if(data.data?.requestId!=null){clearTimeout(saveTimer);clearTimeout(deleteTimer);saving=false;deleting=null;lock(busy);}saved(data.data?.looks);if(data.data&&'person' in data.data)showPerson(data.data.person);if(data.data?.bag){bag=data.data.bag;checkout();}if(data.data?.message)status(data.data.message);}
});

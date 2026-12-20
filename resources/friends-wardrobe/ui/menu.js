'use strict';
const el=id=>document.getElementById(id);let models=[],busy=false,ready=false,saving=false,saveTimer=null,deleting=null,deleteTimer=null;
const status=text=>{el('status').textContent=text;};
let clothing=false,garmentSelections={};
function showTab(id){for(const tab of ['catalog','saved','clothing'])el(tab).hidden=tab!==id;}
function garmentControls(gender){
 garmentSelections={};el('garment-controls').replaceChildren();
 const catalog=Array.isArray(window.WARDROBE_GARMENTS)?window.WARDROBE_GARMENTS:[];
 for(const category of ['Tops','Trousers','Shoes']){
  const items=catalog.filter(c=>c.category===category&&(c.gender===0||c.gender===gender));
  const row=document.createElement('div');row.className='garment-row';const label=document.createElement('label');label.textContent=category;
  const style=document.createElement('select'),variant=document.createElement('select');style.setAttribute('aria-label',category+' style');variant.setAttribute('aria-label',category+' colour');
  for(const name of [...new Set(items.map(c=>c.name))].sort())style.add(new Option(name,name));
  function variants(){variant.replaceChildren();for(const item of items.filter(c=>c.name===style.value))variant.add(new Option(item.variant,item.id));garmentSelections[category]=variant.value;}
  style.onchange=variants;variant.onchange=()=>{garmentSelections[category]=variant.value;};variants();label.append(style,variant);row.append(label);el('garment-controls').append(row);
 }
}
async function post(name,data={}){
 try{const r=await fetch(`https://${GetParentResourceName()}/${name}`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)});if(!r.ok)throw Error();const result=await r.json();if(!result.ok)status(result.message||'This action is unavailable right now.');return result;}
 catch{status('The wardrobe could not be reached. Try again or close the menu.');return {ok:false};}
}
function lock(value){busy=value;el('save').disabled=value||saving||deleting!==null;el('base').disabled=value;el('apply').disabled=value||!ready;el('inspect').disabled=value||!ready;for(const button of document.querySelectorAll('[data-change]'))button.disabled=value||saving||deleting!==null;}
function render(){
 el('models').replaceChildren();let count=0;
 for(const model of models){if(el('category').value&&model.category!==el('category').value)continue;if(!model.name.toLowerCase().includes(el('search').value.toLowerCase()))continue;
  if(++count>60)continue;
  const card=document.createElement('article');card.className='card';const title=document.createElement('strong');title.textContent=model.name;
  const text=document.createElement('p');text.textContent=model.category+' · Preset preview';const button=document.createElement('button');button.dataset.change='true';button.disabled=busy;button.textContent='Preview mannequin';button.onclick=()=>post('preview',{model:model.model});card.append(title,text,button);el('models').append(card);
 }
 if(count>60)status('Showing the first 60 matches. Search or choose a category to narrow the list.');
}
function saved(list){el('looks').replaceChildren();for(const look of Array.isArray(list)?list:[]){
 const card=document.createElement('article');card.className='card';const name=document.createElement('strong');name.textContent=look.name;const detail=document.createElement('p');detail.textContent=look.outfit?'Saved three-piece outfit':look.model?'Saved character preset':'Original character';
 const wear=document.createElement('button');wear.textContent='Wear look';wear.dataset.change='true';wear.disabled=busy;wear.onclick=()=>post('wear',{name:look.name});
 const remove=document.createElement('button');remove.textContent='Delete saved slot';remove.dataset.change='true';remove.disabled=busy||saving||deleting!==null;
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
function close(){post('close');el('panel').hidden=true;}
el('close').onclick=close;el('characters').onclick=()=>showTab('catalog');el('saved-tab').onclick=()=>{showTab('saved');post('list');};
el('clothing-tab').onclick=()=>{showTab('clothing');el('garment-controls').replaceChildren();garmentSelections={};post('clothing');};
el('preview-outfit').onclick=()=>{const items=['Tops','Trousers','Shoes'].map(c=>garmentSelections[c]);if(items.some(i=>!i)){status('Wait for a supported body and all three clothing choices.');return;}post('outfit-preview',{items});};
el('category').onchange=render;el('search').oninput=render;el('cancel').onclick=()=>post('cancel');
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
window.addEventListener('keydown',e=>{if(e.key==='Escape'){e.preventDefault();close();}});
window.addEventListener('message',({data})=>{
 if(data?.type==='look-open'){
  models=Array.isArray(window.WARDROBE_MODELS)?window.WARDROBE_MODELS:[];el('panel').hidden=false;el('category').replaceChildren(new Option('All characters',''));for(const c of [...new Set(models.map(m=>m.category))].sort())el('category').add(new Option(c,c));render();if(!models.length)status('The character catalog could not load. Close and reopen the wardrobe.');
 }
 if(data?.type==='look-close')el('panel').hidden=true;
 if(data?.type==='look-preview'){ready=data.ready===true;clothing=data.clothing===true;el('checked').checked=false;el('outfit-check').hidden=!clothing;el('apply').disabled=busy||!ready;el('inspect').disabled=busy||!ready;el('preview-status').textContent=data.message;}
 if(data?.type==='look-clothing'){el('body-info').textContent='Current model: '+data.name;garmentControls(data.gender);status('Choose a style and colour in each category, then preview the outfit.');}
 if(data?.type==='look-applying'){lock(true);status(data.message);}
 if(data?.type==='look-applied'){lock(false);status(data.message);}
 if(data?.type==='look-saved'){if(data.data?.requestId!=null){clearTimeout(saveTimer);clearTimeout(deleteTimer);saving=false;deleting=null;lock(busy);}saved(data.data?.looks);if(data.data?.message)status(data.data.message);}
});

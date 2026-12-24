'use strict';
const el=id=>document.getElementById(id);let models=[],busy=false,ready=false,saving=false,saveTimer=null,deleting=null,deleteTimer=null;
const status=text=>{el('status').textContent=text;};
let clothing=false,garmentSelections={},bag={owned:{}},dressed=[],body=null;
const stock=()=>window.WARDROBE_GARMENTS||[];
const garment=id=>stock().find(c=>c.id===id);
// A fitting is a private draft. Browsing and repricing never contact the till.
let closetKnown=false,rail=null,mirrorDraft=null,fitNumber=0,requestedFit=null;
const dollars=n=>'$'+n.toLocaleString('en-US');
const validTag=c=>!!c&&(!Object.hasOwn(c,'price')||(Number.isSafeInteger(c.price)&&c.price>0));
const owned=c=>closetKnown&&bag.owned?.[c.id]===true;
const included=c=>validTag(c)&&(!c.price||owned(c));
const priceOf=c=>included(c)?0:c.price;
const onSaleRack=()=>['shop','low'].includes(el('collection').value);
const fits=(c,i,g)=>!!c&&c.category===cats[i]&&(!c.gender||c.gender===g);
const selectedIds=()=>cats.map(k=>garmentSelections[k]);
const exactFit=(ids,other)=>Array.isArray(ids)&&ids.length===3&&ids.every((id,i)=>id===other[i]);
function pieceTag(c){
 if(!validTag(c))return 'Unavailable';
 if(!c.price)return 'Free';
 if(!closetKnown)return 'Checking…';
 if(owned(c))return 'Owned';
 return bag.hold?'Pending':dollars(c.price);
}
function previewOnly(){
 if(!clothing)return false;
 return !Array.isArray(dressed)||dressed.length!==3||!dressed.every(id=>included(garment(id)))||
   (rail&&requestedFit&&!exactFit(dressed,selectedIds()));
}
function refreshTicket(){
 const pieces=selectedIds().map(garment);
 const ok=pieces.every((c,i)=>fits(c,i,body)&&validTag(c));
 const pending=closetKnown&&bag.hold;
 const count=pieces.filter(c=>c&&!included(c)).length;
 const amount=ok?pieces.reduce((n,c)=>n+priceOf(c),0):NaN;
 let total='',note='',label='Practice estimate';
 if(pending){
   label='Receipt #'+pending.number;total='Pending';note='Don’t pay again. You can still try things on.';
 }else if(!ok||!Number.isSafeInteger(amount)){
   total='Unavailable';note='Check each piece or put it back.';
 }else if(!closetKnown){
   total='Checking…';note='Waiting for your closet. Fittings are free.';
 }else if(count){
   total=dollars(amount);
   note=count+(count===1?' new piece':' new pieces')+' · Try on only. No charge.';
 }else{
   total='$0';note='Free or already yours. Check the fit to wear it.';
 }
 el('rack-tag').hidden=!onSaleRack()&&!pending;
 el('rack-tag').dataset.review=String(!!pending||!ok);
 el('rack-label').textContent=label;
 el('rack-total').textContent=total;
 el('rack-note').textContent=note;
 el('preview-outfit').disabled=!ok||busy||!!requestedFit||!Number.isSafeInteger(amount);
 el('preview-outfit').textContent=requestedFit?(ready?'On the mannequin':'Preparing fitting…'):'Try on for free';
 el('my-bag').textContent=onSaleRack()?'':!closetKnown?'Checking your closet…':
    el('collection').value==='owned'?'Free styles and colours you own.':'Everyday pieces are free.';
 el('screen').textContent=onSaleRack()?'Hem & Haw':'Clothing workshop';
 el('hint').textContent=onSaleRack()?'Swap one piece or try a whole look.':'Check the fit on the mannequin.';
}
function checkout(){
 const locked=previewOnly();
 el('checkout').hidden=!ready||!locked;
 el('basket').textContent=bag.hold?'Receipt #'+bag.hold.number+' pending. Do not pay again.':
    'For a look you can wear, choose Mine & free.';
 el('apply').disabled=busy||!ready||locked;
 el('outfit-check').hidden=!clothing||locked;
 if(rail&&!el('clothing').hidden)refreshTicket();
}
function clearFitting(){
 if(!requestedFit&&!(clothing&&ready))return;
 const fit=requestedFit?.number;
 requestedFit=null;ready=false;clothing=false;dressed=[];
 el('checked').checked=false;el('checkout').hidden=true;el('fitting').hidden=true;
 el('apply').disabled=true;el('inspect').disabled=true;
 post('cancel',{fit});
 if(rail)refreshTicket();
}
function newRail(data){
 const g=data.gender;
 if(![1,2].includes(g))return status('Choose a supported character to try these on.');
 if(data.fitting)el('collection').value='shop';
 if(!rail||body!==g||data.fitting||mirrorDraft){
   const draft=mirrorDraft;
   mirrorDraft=null;
   // Older saved looks may list the three items in another order.
   const ordered=ids=>Array.isArray(ids)&&ids.length===3?
     cats.map((_,i)=>ids.find(id=>fits(garment(id),i,g))):[];
   const draftIds=ordered(draft),worn=ordered(data.equipped);
   const useDraft=fitItems(draftIds,g);
   const useWorn=worn.length===3&&worn.every(id=>validTag(garment(id)));
   const start=useDraft?draftIds:useWorn?worn:starters[g][0].slice();
   rail={start,wanted:start.slice(),origin:useDraft?'Your mirror look':useWorn?'Your worn outfit':'A free sample outfit'};
 }
 body=g;
 el('body-info').textContent='Starting look · '+rail.origin;
 buildRail();
 if(data.fitting)el('collection').focus();
}
function labelGroup(group){
 const tags=new Set(group.map(pieceTag));
 if(tags.size===1)return [...tags][0];
 if(tags.has('Owned'))return 'Owned colour';
 if(tags.has('Free'))return 'Free colour';
 return 'See colours';
}
function buildRail(){
 if(!rail)return;
 const controls=el('garment-controls'),mode=el('collection').value;
 // Build 198 takes a copy of option labels when its picker opens. Retire the
 // snapshot without accepting a highlighted item before refreshing prices.
 if(!el('panel').hidden&&!el('clothing').hidden&&controls.childElementCount)
   window.SixMPad?.dismiss?.(false,true);
 const previous=selectedIds(),focus=document.activeElement;
 const restore=controls.contains(focus)?focus.dataset.control:null;
 const scroll=controls.scrollTop;
 const rows=[];
 garmentSelections={};
 for(const [i,category] of cats.entries()){
   const available=c=>fits(c,i,body)&&(onSaleRack()||(validTag(c)&&(!c.price||mode==='owned'&&owned(c))));
   const list=stock().filter(available);
   // Skip hundreds of zero-dollar styles when comparing priced alternatives.
   // Keep the original, the item in hand, and categories with no paid stock.
   const compare=mode==='low'&&list.some(c=>c.price);
   const keep=new Set([rail.start[i],rail.wanted[i]].map(id=>garment(id)?.name));
   const groups=new Map();
   for(const c of list){
     if(compare&&!c.price&&!keep.has(c.name))continue;
     if(!groups.has(c.name))groups.set(c.name,[]);
     groups.get(c.name).push(c);
   }
   const row=document.createElement('section');row.className='garment-row';
   row.innerHTML='<div class="line"><h3></h3><span class="piece-price"></span></div><div class="garment-options"><select></select><select></select></div><button class="put-back" hidden>Put back</button>';
   const [style,colour]=row.querySelectorAll('select'),back=row.querySelector('button'),price=row.querySelector('.piece-price');
   row.querySelector('h3').textContent=category;
   for(const [control,role] of [[style,'style'],[colour,'colour'],[back,'put back']]){
     control.dataset.control=i+'-'+role;
     control.setAttribute('aria-label',category+' '+role);
   }
   const rank=group=>Math.min(...group.map(c=>validTag(c)?priceOf(c):Infinity));
   const priceSort=compare&&closetKnown&&!bag.hold;
   const names=[...groups.keys()].sort((a,b)=>
     (priceSort?rank(groups.get(a))-rank(groups.get(b)):0)||a.localeCompare(b,'en'));
   function option(label,id,tag){
     const opt=new Option(label,id);
     opt.dataset.plain=label;
     opt.dataset.tagged=label+(onSaleRack()?' · '+tag:'');
     opt.textContent=opt.dataset.tagged;
     return opt;
   }
   for(const name of names)style.add(option(name,name,labelGroup(groups.get(name))));
   const original=garment(rail.start[i]);
   const fallback=available(original)?original:garment(starters[body][0][i]);
   const wanted=garment(rail.wanted[i]);
   const pick=available(wanted)?wanted:fallback;
   function paintChoice(change){
     const c=garment(colour.value);
     garmentSelections[category]=colour.value;
     if(change){
       clearFitting();
       rail.wanted[i]=colour.value;
       el('checked').checked=false;
       status('');
     }
     back.hidden=!c||c.id===fallback.id;
     back.title='Return to '+fallback.name+' · '+fallback.variant;
     price.textContent=pieceTag(c);price.dataset.included=String(included(c));
     // The chosen piece already has a price chip. Other options show the
     // cost before selection, including which colours are in the closet.
     for(const control of [style,colour]){
       const prev=control.lastShown,active=control.selectedOptions[0];
       if(prev&&prev!==active)prev.textContent=prev.dataset.tagged;
       if(active)active.textContent=active.dataset.plain;
       control.lastShown=active;
       control.title=active?.dataset.tagged||'';
     }
     if(change)refreshTicket();
   }
   function variants(id,change){
     const options=groups.get(style.value)||[];
     colour.replaceChildren(...options.map(c=>option(c.variant,c.id,pieceTag(c))));
     const next=options.find(c=>c.id===id)||options.find(owned)||options.find(included)||options[0];
     if(next)colour.value=next.id;
     colour.disabled=options.length<=1;
     paintChoice(change);
   }
   style.onchange=()=>variants(null,true);
   colour.onchange=()=>paintChoice(true);
   back.onclick=()=>{style.value=fallback.name;variants(fallback.id,true);style.focus();};
   style.value=pick.name;variants(pick.id,false);
   rows.push(row);
 }
 controls.replaceChildren(...rows);controls.scrollTop=scroll;
 if(restore){
   const ref=controls.querySelector('[data-control="'+restore+'"]');
   const next=ref&&!ref.hidden&&!ref.disabled?ref:controls.querySelector('select');
   next.focus({preventScroll:true});
   next.scrollIntoView({block:'nearest'});
 }
 if(previous.every(Boolean)&&!exactFit(previous,selectedIds()))clearFitting();
 checkout();
}
el('collection').onchange=()=>{if(rail)buildRail();};
async function tryFit(){
 if(busy||requestedFit||!rail||el('preview-outfit').disabled)return;
 const items=selectedIds();
 if(!items.every((id,i)=>fits(garment(id),i,body)&&validTag(garment(id))))return;
 const stamp={number:++fitNumber,items};
 requestedFit=stamp;
 el('checked').checked=false;el('apply').disabled=true;ready=false;
 refreshTicket();
 const result=await post('outfit-preview',{items,fit:stamp.number});
 if(requestedFit===stamp&&!result.ok){requestedFit=null;refreshTicket();}
}

let page=0,returnToId=null;
const sections={
 profile:['profile-tab','My ID','Wear it now or choose what happens when you join.'],
 catalog:['characters','Character presets','Try a mannequin before changing your look.'],
 clothing:['clothing-tab','Clothing workshop','Choose three pieces. Check the fit on the mannequin.'],
 saved:['saved-tab','Saved looks','Full looks include the face. Clothing alone lives in the mirror.']
};
function showTab(id){
 decision=null;el('person-question').hidden=true;returnToId=null;
 const oldQuestion=el('looks').querySelector?.('.delete-question:not([hidden])');
 if(oldQuestion&&deleting===null)oldQuestion.querySelector('button:last-child')?.click();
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

async function post(name,data={}){
 try{const r=await fetch(`https://${GetParentResourceName()}/${name}`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({...data,session:uiSession})});if(!r.ok)throw Error();const result=await r.json();if(!result.ok)status(result.message||'This action is unavailable right now.');return result;}
 catch{status('The wardrobe could not be reached. Try again or close the menu.');return {ok:false};}
}
function lock(value){busy=value;el('save').disabled=value||saving||deleting!==null;el('base').disabled=value;el('apply').disabled=value||!ready||previewOnly();el('inspect').disabled=value||!ready;for(const button of document.querySelectorAll('[data-change]'))button.disabled=value||saving||deleting!==null;}
function render(){
 el('models').replaceChildren();el('model-list').scrollTop=0;let count=0;
 const counts=new Map();
 for(const model of models){
  const number=1+(counts.get(model.category)||0);counts.set(model.category,number);
  const code=model.name.includes('_');
  const label=code?model.category+' · '+String(number).padStart(2,'0'):model.name;
  if(el('category').value&&model.category!==el('category').value)continue;const query=el('search').value.toLowerCase().trim();if(!model.name.toLowerCase().includes(query)&&!label.toLowerCase().includes(query))continue;
  if(++count<=page*60||count>(page+1)*60)continue;
  const card=document.createElement('article');card.className='card';const title=document.createElement('strong');title.textContent=label;title.title=model.name;
  const text=document.createElement('p');text.textContent=code?model.name:model.category+' · Private preview';const button=document.createElement('button');button.dataset.change='true';button.disabled=busy;button.textContent='Preview mannequin';button.onclick=()=>post('preview',{model:model.model});card.append(title,text,button);el('models').append(card);
 }
 el('prev').disabled=page===0;el('next').disabled=(page+1)*60>=count;
 el('count').textContent=count?(1+page*60)+'–'+Math.min(count,(page+1)*60)+' of '+count.toLocaleString('en-US'):'0 matches';
 el('no-match').hidden=count>0;
}
let person=null,decision=null,faceIndex=0;
// Keep every edit local until a live, checked mannequin is explicitly reviewed.
let uiSession=0,lastRevision=0,draft=null,reviewTicket=null,closedMirror=false,closet=[];
const room=el('sundial-vl'),sv=s=>room.querySelector(s),many=s=>[...room.querySelectorAll(s)];
const rackKeys=['pick-top','pick-legs','pick-feet'],cats=['Tops','Trousers','Shoes'];
const starters={
  2:[['a9c764da','af5a26ef','2cad880b'],['a4a24f96','0527b547','a0d3c73c'],['c9667db6','af5a26ef','67ba550a']],
  1:[['a090efba','70b3d736','af70594a'],['c4b6175e','a39c3bea','bf3bb660'],['0cdbda20','918988bb','af70594a']]
};
const swatches={Yellow:'#f4ca72','Pale Teal':'#75bca9',Coral:'#eb876f',Black:'#30383e',White:'#fff9e9',Brown:'#885842',Cream:'#edddbe',Blue:'#6b99cb','Light Pink':'#e8afc1','Light Blue':'#99c4df'};
const fitItems=(ids,gender)=>Array.isArray(ids)&&ids.length===3&&ids.every((id,i)=>{
 const c=garment(id);return c&&!c.price&&c.category===cats[i]&&(!c.gender||c.gender===gender);
});
function piece(id,short=false){
 const c=garment(id);
 if(!short)return c.variant+' · '+c.name;
 const item=c.name.endsWith('T-Shirt')?'tee':c.name.endsWith('Tank')?'tank':
   c.name.endsWith('Joggers')?'joggers':c.name.endsWith('Chinos')?'chinos':
   c.name.endsWith('Sandals')?'sandals':c.name.endsWith('Trainers')?'trainers':c.category.toLowerCase();
 return c.variant+' '+item;
}
function scaleRoom(){room.style.setProperty('--mirror-scale',String(innerHeight/493));}
function endMirror(){
 // A fast reopen may precede the browser's deferred blur of a hidden button.
 // Never let the previous close or commit button consume the next Accept.
 if(room.contains?.(document.activeElement))document.activeElement.blur();
 draft=null;reviewTicket=null;closedMirror=true;room.hidden=true;
}
function feedback(text=''){
 const n=sv('.sv-feedback');n.textContent=text;n.hidden=!text;
}
function roomPreferred(){
 if(!draft)return sv('.sv-exit');
 return ({face:sv('.sv-heads [aria-pressed=true]'),dress:sv('.sv-clothes [aria-pressed=true]'),details:el('pick-top'),hanger:sv('.sv-hanger input'),review:el('fit-ok'),confirm:el('id-name'),done:sv('.sv-action')})[draft.page];
}
function configureRack(){
 const d=draft;
 d.visibleCloset=closet.slice();
 for(const [i,key] of rackKeys.entries()){
   const entries=stock().filter(c=>!c.price&&c.category===cats[i]&&(!c.gender||c.gender===d.gender));
   const select=el(key);select.replaceChildren(...entries.map(c=>new Option(piece(c.id),c.id)));
   select.value=d.items[i];
 }
 el('shelf-row').hidden=!closet.length;
 el('outfit-rack').replaceChildren(new Option('Choose a saved outfit',''),...closet.map((c,i)=>new Option(c.name,String(i))));
}
function pageRoom(page,note='',focus=true){
 const d=draft;if(!d)return;
 d.page=page;
 room.dataset.page=page;room.dataset.body=String(page!=='face');
 for(const key of ['face','dress','details','hanger','review','confirm','done']){
   sv('.sv-'+(key==='done'?'finished':key)).hidden=key!==page;
 }
 sv('.sv-tabs').hidden=!['face','dress'].includes(page);
 for(const b of many('[data-go]'))b.setAttribute('aria-pressed',String(b.dataset.go===page));
 if(page==='details')configureRack();
 if(page==='hanger')sv('.sv-hanger input').value='';
 if(page==='review')el('fit-ok').checked=false;
 if(page==='confirm'){
   sv('.sv-confirm input[type=checkbox]').checked=false;
   el('id-name').value=person?.name||'';
   sv('.sv-replace').textContent=person?'Replace '+person.name+' with this look? Your current appearance stays the same.':'Remember this look privately. Wear it separately.';
 }
 if(page==='done'){sv('.sv-result').textContent=d.title;sv('.sv-finaltext').textContent=note;note='';}
 paint(note);
 if(focus)roomPreferred()?.focus({preventScroll:true});
}
function paint(note=''){
 const d=draft;if(!d)return;
 const {page,before}=d,waiting=!!d.waiting;
 const primary=sv('.sv-action'),back=sv('.sv-back'),sample=d.phase==='sample';
 const short=d.style+' '+String(d.face+1).padStart(2,'0');
 sv('.sv-cut').textContent=short;
 sv('.sv-boutique').hidden=!d.shop||page!=='dress'||before;
 many('[data-person]').forEach((b,i)=>{
    b.hidden=!d.faces[i];b.querySelector('span').textContent=String(i+1).padStart(2,'0');
    b.setAttribute('aria-pressed',String(i===d.face));
    b.setAttribute('aria-label',d.style+' face '+(i+1));
 });
 sv('.sv-angle span').textContent=d.side?'Front view':'Side view';
 many('[data-look]').forEach((b,i)=>{
    const ids=i===d.look?d.items:starters[d.gender][i];
    const c=garment(ids[0]);
    b.setAttribute('aria-pressed',String(i===d.look));
    b.querySelector('span').textContent=i===d.look&&d.named?d.named:piece(ids[0],true);
    b.querySelector('i').style.backgroundColor=swatches[c.variant]||'transparent';
    b.title=ids.map(x=>piece(x)).join(' / ');
 });
 sv('.sv-mates').textContent=d.items.slice(1).map(x=>piece(x,true)).join(' · ');
 sv('.sv-pick').textContent=short+' · '+d.items.map(x=>piece(x,true)).join(' · ');
 sv('.sv-before').hidden=!before;
 sv('.sv-compare').hidden=!['dress','review'].includes(page);
 sv('.sv-compare').setAttribute('aria-pressed',String(before));
 sv('.sv-compare span').textContent=before?'Back to draft':'Before';
 sv('.sv-name').hidden=page!=='dress'||before;
 sv('.sv-shelf').hidden=page!=='dress'||before||!closet.length;
 sv('.sv-save').hidden=page!=='review'||before;
 const retry=sample&&['face','dress','review'].includes(page);
 primary.querySelector('span:last-child').textContent=before?'Back to draft':retry?'Retry preview':
    ({face:'Try outfits',dress:'Review look',details:'Try changes',review:'Wear now',hanger:'Save outfit',confirm:'Save ID',done:'Close'})[page];
 back.querySelector('span:last-child').textContent=page==='face'?'Come as I am':'Back';
 back.hidden=page==='done';
 for(const b of many('button,input,select')){
    b.disabled=(waiting&&b!==sv('.sv-exit'))||(before&&!b.matches('.sv-back,.sv-compare,.sv-action,.sv-exit'));
 }
 if(!before&&!waiting){
    if(!retry&&['dress','review','confirm','hanger'].includes(page))primary.disabled=d.phase!=='ready';
    sv('.sv-name').disabled=d.phase!=='ready';sv('.sv-save').disabled=d.phase!=='ready';
 }
 for(const b of many('.sv-key'))b.hidden=typeof window.SixMPad?.openKeyboard!=='function';
 feedback(note|| (sample?'Preview unavailable. Retry on clear ground or choose another look.':d.phase==='pending'?'Preparing the mannequin…':''));
 sv('.sv-say').textContent=page==='face'?short:page==='dress'?piece(d.items[0],true):page;
}
async function fit(){
 const d=draft;if(!d||d.waiting)return;
 d.rev=++lastRevision;d.phase='pending';el('fit-ok').checked=false;
 const revision=d.rev;
 paint(d.before?'Putting the mannequin away…':'Preparing the mannequin…');
 const reply=await post('mirror',{mode:d.before?'before':'draft',revision,model:d.faces[d.face].model,side:d.side,items:d.items});
 if(draft!==d||d.rev!==revision||reply.ok)return;
 d.phase='sample';paint(reply.message||'Fitting unavailable. Retry or close.');
}
function setFace(i){
 const d=draft;
 d.face=i;d.gender=d.faces[i].category==='Men'?1:2;
 if(!fitItems(d.items,d.gender)){
   d.named='';d.items=starters[d.gender][d.look].slice();
 }
}
function startRoom(dress=false,mixed=false,gender){
 if(draft||ready||busy||saving||deleting!==null||decision)return status('Finish the current action first.');
 const style=mixed?'casual':el('person-style').value;
 const pool=g=>models.filter(m=>m.category===g&&m.name.includes(style)&&!/(nude|nudist|underwear|swim|stripper)/i.test(m.name));
 const first=gender===1?'Men':'Women',other=first==='Women'?'Men':'Women';
 const faces=mixed?[pool(first)[0],pool(other)[0],pool(first)[1]].filter(Boolean):pool(el('person-body').value).slice(0,3);
 if(!faces.length||![1,2].every(g=>starters[g].every(ids=>fitItems(ids,g))))return status('Fitting unavailable. Browse the full catalogue instead.');
 draft={faces,shop:dress,face:0,look:0,side:false,before:false,phase:'pending',style:mixed?'Everyday':el('person-style').selectedOptions[0].textContent};
 setFace(0);
 el('panel').hidden=true;room.hidden=false;scaleRoom();
 pageRoom(dress?'dress':'face','',false);fit();
}
function compare(){
 const d=draft;if(!d||d.waiting)return;
 d.before=!d.before;fit();
}
function roomBack(){
 const d=draft;if(!d)return;
 if(d.waiting||d.page==='done')return close();
 if(d.before)return compare();
 if(d.page==='face')return close();
 pageRoom(({review:'dress',hanger:'dress',details:'dress',confirm:'review',dress:'face'})[d.page]);
}
async function advanced(){
 const d=draft;if(!d||d.waiting)return;
 const boutique=d.shop&&d.page==='dress';
 d.waiting='browse';paint();
 const r=await post('mirror',{mode:'details',revision:d.rev});
 if(d!==draft)return;
 if(!r.ok){d.waiting=null;paint('Finish loading, then retry.');return;}
 endMirror();closedMirror=false;el('panel').hidden=false;
 if(boutique){
   mirrorDraft=d.items.slice();
   showTab('clothing');el('collection').value='shop';el('collection').focus();
   post('clothing');return;
 }
 showTab('profile');el('open-mirror').focus();
}
async function commitRoom(kind){
 const d=draft;if(!d||d.waiting||d.phase!=='ready')return;
 const name=kind==='outfit'?sv('.sv-hanger input').value.trim():el('id-name').value.trim();
 if(!name)return feedback('Enter a name first.');
 if(kind==='id'&&!el('fit-ok').checked)return feedback('Go back and check all three pieces.');
 d.waiting=kind;paint('Waiting for confirmation…');
 const reply=await post('mirror-save',{kind,revision:d.rev,confirm:true,checked:kind==='id'&&el('fit-ok').checked,name,auto:kind==='id'&&sv('.sv-confirm input[type=checkbox]').checked});
 if(d!==draft||reply.ok||d.waiting!==kind)return;
 d.waiting=null;paint(reply.message||'Save unavailable. Check your draft.');
}
async function roomAction(){
 const d=draft;if(!d||d.waiting)return;
 if(d.before)return compare();
 if(d.phase==='sample'&&['face','dress','review'].includes(d.page))return fit();
 if(d.page==='face')return pageRoom('dress');
 if(d.page==='dress')return pageRoom('review');
 if(d.page==='done')return close();
 if(d.page==='hanger')return commitRoom('outfit');
 if(d.page==='confirm')return commitRoom('id');
 if(d.page==='details'){
   const ids=rackKeys.map(k=>el(k).value);
   if(!fitItems(ids,d.gender))return feedback('Choose three pieces that fit this character.');
   d.items=ids;d.named=d.selectedName||'';d.selectedName='';pageRoom('dress');return fit();
 }
 if(!el('fit-ok').checked)return feedback('Check all three pieces before wearing.');
 d.waiting='review';paint('Checking the fitting…');
 const reply=await post('mirror',{mode:'review',revision:d.rev});
 if(d===draft&&!reply.ok&&d.waiting==='review'){d.waiting=null;d.phase='sample';paint();}
}
function mirrorMessage(data){
 if(!data)return true;
 if(data.type==='look-open'){
    if(data.session!=null&&data.session<=uiSession)return true;
    endMirror();uiSession=data.session??uiSession;lastRevision=0;closedMirror=false;closet=[];
    rail=null;mirrorDraft=null;requestedFit=null;el('preview-outfit').disabled=true;
    closetKnown=false;bag={owned:{}};body=null;garmentSelections={};
    el('garment-controls').replaceChildren();el('rack-tag').hidden=true;el('my-bag').textContent='';
    el('checkout').hidden=true;el('collection').value='free';
    ready=false;clothing=false;dressed=[];busy=false;el('checked').checked=false;
    el('apply').disabled=true;el('inspect').disabled=true;
    return false;
 }
 if(data.session!=null&&(data.session!==uiSession||closedMirror))return true;
 if(data.type==='look-close'){endMirror();return false;}
 const d=draft;
 if(data.type==='look-saved'&&Array.isArray(data.data?.outfits)){
   closet=data.data.outfits;
   if(d&&d.page==='dress'&&!d.before&&!d.waiting)sv('.sv-shelf').hidden=!closet.length;
 }
 if(data.type==='mirror-state'){
   if(d&&data.session===uiSession&&data.revision===d.rev&&!d.waiting){
     d.phase=data.phase;paint();
   }
   return true;
 }
 if(data.type==='room-saved'){
   if(!d||data.session!==uiSession||data.revision!==d.rev||!['outfit','id'].includes(d.waiting))return true;
   const kind=d.waiting;d.waiting=null;
   if(!data.data?.ok){paint(data.data?.message||'Save unconfirmed.');return true;}
   closet=Array.isArray(data.data.outfits)?data.data.outfits:closet;
   if(kind==='id'){showPerson(data.data.person);d.title='My ID saved';pageRoom('done',data.data.message);}
   else{d.named=sv('.sv-hanger input').value.trim();pageRoom('dress',data.data.message);}
   return true;
 }
 if(data.type==='look-preview'&&data.review!=null){
   if(!d||data.session!==uiSession||data.review!==d.rev||d.waiting!=='review'||!el('fit-ok').checked||!data.ready)return true;
   d.waiting='apply';paint('Waiting for Free Roam…');
   post('apply',{checked:true,review:d.rev}).then(reply=>{
      if(!reply.ok&&d===draft&&d.waiting==='apply'){d.waiting=null;d.title='Wear unavailable';pageRoom('done','Close and try again.');}
   });
   return true;
 }
 if(d&&data.type==='look-preview')return true;
 if(d&&data.type==='look-applying'){feedback(data.message);return true;}
 if(d&&data.type==='look-applied'){
   if(d.waiting==='apply'){d.waiting=null;d.title='Fitting result';pageRoom('done',data.message);}
   return true;
 }
 return false;
}
function mirrorKeys(e){
 if(e.defaultPrevented||e.isComposing)return;
 if(e.key==='Escape'){e.preventDefault();roomBack();return;}
 if(e.target.matches?.('input[type=text],select')&&e.key!=='Tab')return;
 if(!['Tab','ArrowDown','ArrowUp','ArrowLeft','ArrowRight'].includes(e.key))return;
 const buttons=many('button:enabled,input:enabled,select:enabled').filter(b=>b.getClientRects().length);
 if(!buttons.length)return;
 e.preventDefault();
 const i=buttons.indexOf(document.activeElement),step=e.shiftKey||['ArrowLeft','ArrowUp'].includes(e.key)?-1:1;
 buttons[(i+buttons.length+step)%buttons.length].focus();
}
el('open-mirror').onclick=()=>startRoom();
if(room.querySelector){
 window.addEventListener('resize',scaleRoom);
 sv('.sv-exit').onclick=close;sv('.sv-action').onclick=roomAction;sv('.sv-back').onclick=roomBack;
 sv('.sv-angle').onclick=()=>{draft.side=!draft.side;fit();};
 sv('.sv-recall').onclick=advanced;sv('.sv-boutique').onclick=advanced;
 sv('.sv-compare').onclick=compare;
 sv('.sv-mates').onclick=()=>{draft.selectedName='';pageRoom('details');};
 sv('.sv-shelf').onclick=()=>{draft.selectedName='';pageRoom('details');el('outfit-rack').focus();};
 sv('.sv-name').onclick=()=>pageRoom('hanger');
 sv('.sv-save').onclick=()=>{
   if(!el('fit-ok').checked)return feedback('Check the fit before saving your ID.');
   pageRoom('confirm');
 };
 for(const b of many('[data-go]'))b.onclick=()=>pageRoom(b.dataset.go);
 for(const b of many('[data-person]'))b.onclick=()=>{if(+b.dataset.person===draft.face)return;setFace(+b.dataset.person);fit();};
 for(const b of many('[data-look]'))b.onclick=()=>{draft.look=+b.dataset.look;draft.items=starters[draft.gender][draft.look].slice();draft.named='';fit();};
 for(const b of many('.sv-key'))b.onclick=()=>{const field=b.closest('section').querySelector('input');field.focus();window.SixMPad?.openKeyboard?.(field);};
 for(const key of rackKeys)el(key).onchange=()=>{draft.selectedName='';el('outfit-rack').value='';};
 el('outfit-rack').onchange=()=>{
   if(el('outfit-rack').value==='')return;
   const slot=draft.visibleCloset[+el('outfit-rack').value];
   if(!fitItems(slot?.items,draft.gender)){el('outfit-rack').value='';return feedback('These clothes need a different character. Your outfit is still saved.');}
   rackKeys.forEach((k,i)=>el(k).value=slot.items[i]);draft.selectedName=slot.name;feedback('');
 };
}
function showPerson(value){
 person=value||null;decision=null;
 el('person-question').hidden=true;
 el('resident').textContent=person?.name||'New in town';
 el('person-actions').hidden=!person;
 el('return-mode').textContent=person?(person.auto?'Wear on arrival · Free Roam':'Wear manually · Free Roam'):'Try a face below or keep your current character.';
 el('auto-person').textContent=person?.auto?'Turn auto off':'Use on join';
 // Saving a new ID never inherits the previous character’s arrival preference.
 el('keep-person').textContent=person?'Replace My ID':'Save to My ID';
}
function confirmPerson(request,question){
 returnToId=request.mode==='forget'?'forget-person':'keep-person';
 decision=request;el('person-prompt').textContent=question;
 el('person-question').hidden=false;el('abort-person').focus?.();el('person-question').scrollIntoView?.({block:'nearest'});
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
el('abort-person').onclick=()=>{decision=null;el('person-question').hidden=true;if(returnToId)el(returnToId).focus?.();returnToId=null;};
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
 const card=document.createElement('article');card.className='card';const name=document.createElement('strong');name.textContent=look.name;const detail=document.createElement('p');detail.textContent=look.outfit?'Character and three-piece outfit':look.model?'Saved character preset':'Original character';
 const wear=document.createElement('button');wear.textContent='Wear look';wear.dataset.change='true';wear.disabled=busy;wear.onclick=()=>post('wear',{name:look.name});
 const remove=document.createElement('button');remove.className='danger';remove.textContent='Delete saved slot';remove.dataset.change='true';remove.disabled=busy||saving||deleting!==null;
 const question=document.createElement('div');question.className='delete-question';question.hidden=true;question.setAttribute('role','group');question.setAttribute('aria-label','Confirm deletion of '+look.name);
 const warning=document.createElement('p');warning.textContent='Delete saved slot “'+look.name+'”? Your current appearance stays equipped.';
 const confirm=document.createElement('button');confirm.textContent='Confirm delete';confirm.className='danger';
 const cancel=document.createElement('button');cancel.textContent='Keep outfit';
 cancel.onclick=()=>{question.hidden=true;remove.hidden=false;remove.focus?.();};
 remove.onclick=()=>{if(busy||saving||deleting!==null)return;const prior=el('looks').querySelector?.('.delete-question:not([hidden])');prior?.querySelector('button:last-child')?.click();question.hidden=false;remove.hidden=true;cancel.focus?.();};
 confirm.onclick=async()=>{
  if(busy||saving||deleting!==null||question.hidden||el('panel').hidden||card.isConnected===false)return;
  deleting=look.name;confirm.disabled=true;cancel.disabled=true;lock(busy);status('Deleting saved slot — waiting for the server…');
  deleteTimer=setTimeout(()=>{deleting=null;lock(busy);status('No delete acknowledgement arrived. Refresh Saved looks before retrying.');},10000);
  const result=await post('delete',{name:look.name});
  if(!result.ok){clearTimeout(deleteTimer);deleting=null;lock(busy);confirm.disabled=false;cancel.disabled=false;}
 };
 question.append(warning,confirm,cancel);card.append(name,detail,wear,remove,question);el('looks').append(card);
}}
function close(){endMirror();window.SixMPad?.dismiss?.(false,false);post('close');el('panel').hidden=true;}
el('close').onclick=close;el('characters').onclick=()=>showTab('catalog');el('saved-tab').onclick=()=>{showTab('saved');post('list');};
el('clothing-tab').onclick=()=>{showTab('clothing');post('clothing');};
el('preview-outfit').onclick=tryFit;
el('category').onchange=el('search').oninput=()=>{page=0;render();};el('cancel').onclick=()=>{if(requestedFit)clearFitting();else post('cancel');};
el('inspect').onclick=()=>post('inspect');
el('apply').onclick=async()=>{if(!ready||busy||previewOnly())return;if(clothing&&!el('checked').checked){status('Inspect all three garments, then tick the confirmation box.');return;}lock(true);const r=await post('apply',{review:reviewTicket,fit:requestedFit?.number,checked:clothing&&el('checked').checked});if(!r.ok)lock(false);};
el('base').onclick=async()=>{lock(true);const r=await post('base');if(!r.ok)lock(false);};
el('save').onclick=async()=>{
 if(busy||saving||deleting!==null)return;
 const name=el('name').value.trim();if(!name){status('Enter a name for this look.');return;}
 saving=true;el('save').disabled=true;status('Saving outfit — waiting for the server…');
 saveTimer=setTimeout(()=>{saving=false;el('save').disabled=busy;status('No save acknowledgement arrived. Refresh Saved looks before trying again.');},10000);
 const result=await post('save',{name});
 if(!result.ok){clearTimeout(saveTimer);saving=false;el('save').disabled=busy;}
};el('refresh').onclick=()=>post('list');
window.addEventListener('keydown',e=>{if(draft){mirrorKeys(e);return;}if(e.key==='Escape'&&!el('panel').hidden){
  e.preventDefault();
  if(!el('profile').hidden&&!el('person-question').hidden){el('abort-person').click();return;}
  const dialog=el('looks').querySelector?.('.delete-question:not([hidden])');
  if(dialog&&!el('saved').hidden){dialog.querySelector('button:last-child')?.click();return;}
  close();
 }});
window.addEventListener('message',({data})=>{
 if(mirrorMessage(data))return;
 if(data?.type==='look-open'){
  page=0;el('name').value='';el('search').value='';el('looks').replaceChildren();el('empty-looks').hidden=true;el('saved-count').textContent='Reading saved looks…';
  for(const field of ['search','name','nickname'])el(field+'-key').hidden=typeof window.SixMPad?.openKeyboard!=='function';
  showPerson(null);el('nickname').value='';el('on-join').checked=false;showTab(data.section==='saved'?'saved':data.section==='fitting'||(ready&&clothing)?'clothing':'profile');
  models=Array.isArray(window.WARDROBE_MODELS)?window.WARDROBE_MODELS:[];el('panel').hidden=false;el('category').replaceChildren(new Option('All characters',''));for(const c of [...new Set(models.map(m=>m.category))].sort())el('category').add(new Option(c,c));render();if(!models.length)status('The character catalog could not load. Close and reopen the wardrobe.');
  if(data.room)startRoom(data.room==='dress',true,data.gender);else if(el('panel').contains?.(document.activeElement))document.activeElement.blur();
 }
 if(data?.type==='look-close'){window.SixMPad?.dismiss?.(false,false);el('panel').hidden=true;}
 if(data?.type==='look-preview'){
   if(data.fit!=null&&data.fit!==requestedFit?.number)return;
   if(data.ready&&data.clothing&&requestedFit&&(!exactFit(data.items,requestedFit.items)||data.fit!==requestedFit.number))return;
   if(!data.clothing)requestedFit=null;
 }
 if(data?.type==='look-preview'){ready=data.ready===true;clothing=data.clothing===true;el('checked').checked=false;el('outfit-check').hidden=!clothing;el('apply').disabled=busy||!ready;el('inspect').disabled=busy||!ready;el('preview-status').textContent=data.message;el('preview-help').hidden=ready;el('fitting').hidden=!ready&&(!el('saved').hidden||!el('profile').hidden||(!el('clothing').hidden&&!clothing));}
 if(data?.type==='look-preview'){dressed=data.items||[];checkout();}
 if(data?.type==='look-offer')return status('Fitting only. No checkout.')
 if(data?.type==='look-clothing'){
  if(draft)return;
  newRail(data);
 }
 if(data?.type==='look-applying'){lock(true);status(data.message);}
 if(data?.type==='look-applied'){lock(false);status(data.message);}
 if(data?.type==='look-saved'){if(data.data?.requestId!=null){clearTimeout(saveTimer);clearTimeout(deleteTimer);saving=false;deleting=null;lock(busy);}saved(data.data?.looks);if(data.data&&'person' in data.data)showPerson(data.data.person);if(data.data?.bag){bag=data.data.bag;closetKnown=!!bag.owned&&typeof bag.owned==='object';if(rail)buildRail();else checkout();}if(data.data?.message)status(data.data.message);}
});

// Native FasterMP navigation is active only on an open interactive surface.
if(typeof window.SixMPad?.bind==='function'){
  // :focus-visible can remain off after a mouse click when a pad takes over.
  const ring=document.createElement('style');
  ring.textContent='html[data-sixm-input="pad"] :is(button,select,input,textarea):focus{outline:3px solid #ffc371!important;outline-offset:-3px}';
  document.head.append(ring);
  const visible=b=>b&&!b.disabled&&!b.closest('[hidden],[inert]')&&b.getClientRects().length;
  const connect=(root,back,preferred,order,custom)=>{
    const label=root.querySelector('.foot > span:last-child,footer > span:last-child');
    const initial=label?.textContent;
    const reset=()=>{if(label)label.textContent=initial;};
    if(label)for(const key of ['pointerdown','keydown'])window.addEventListener(key,reset,true);
    window.SixMPad.bind(root,{back,preferred,handle(action,active,source){
      if(label)label.textContent=source==='keyboard'?initial:'Back · Close';
      if(action==='back')return false;
      if(!['accept','down','up','left','right'].includes(action))return false;
      if(custom?.(action,active))return true;
      const items=(order?order():[...root.querySelectorAll('button,input,select,textarea')]).filter(visible);
      const i=items.indexOf(active);
      // A disappearing row must never turn the next press into a purchase
      // or an invitation to a different player. Restore focus first.
      if(i<0){
        const first=preferred();
        if(items.includes(first))first.focus();
        else items[0]?.focus();
        return true;
      }
      if(action==='down'||action==='up'){
        const next=items[(i+items.length+(action==='down'?1:-1))%items.length];
        next.focus();next.scrollIntoView({block:'nearest',inline:'nearest'});
        return true;
      }
      return false;
    }});
  };

    connect(el('sundial-vl'),roomBack,roomPreferred);
    function question(){
      if(!el('profile').hidden&&!el('person-question').hidden)return el('person-question');
      if(!el('saved').hidden)return el('looks').querySelector('.delete-question:not([hidden])');
    }
    const cancel=q=>q===el('person-question')?el('abort-person'):q.querySelector('button:last-child');
    connect(el('panel'),()=>{
      const q=question();
      if(q)cancel(q).click();else close();
    },()=>question()?cancel(question()):el('panel').querySelector('.tabs [aria-pressed=true]'),
      ()=>[...(question()||el('panel')).querySelectorAll('button,input,select')]);
}

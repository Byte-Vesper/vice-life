'use strict';
const el=id=>document.getElementById(id), money=n=>'$'+Number(n).toLocaleString('en-US');
let state=null, inventory='buy', affordable=false, sortPrice=false;
let submittedOffer=null,offer=null,requestSerial=0,awaitingOffer=0,submitting=false;
const search=el('search');
let pendingKey=null;
let session=0,canType=false,keypadOpen=false;
function focusSearch(){search.focus({preventScroll:true});}
function hidePanel(){
  offer=null;submittedOffer=null;awaitingOffer=0;submitting=false;
  pendingKey=null;canType=false;keypadOpen=false;
  window.SixMPad?.dismiss?.(false,false);
  el('panel').hidden=true;el('confirm').hidden=true;
}
function openPanel({query,session:id,canType:enabled}){
  offer=null;submittedOffer=null;awaitingOffer=0;submitting=false;
  session=id;canType=enabled===true;keypadOpen=false;
  state=null;pendingKey=null;
  el('panel').hidden=false;el('confirm').hidden=true;
  el('balance').textContent='—';el('garage').textContent='';
  el('category').value='';
  inventory='buy';affordable=false;sortPrice=false;
  el('matches').textContent='';el('empty').hidden=true;el('location').textContent='Finding the nearest dealer…';syncTools();
  search.value=typeof query==='string'?query.slice(0,80):'';
  el('keyboard').hidden=typeof window.SixMPad?.openKeyboard!=='function';
  render();focusSearch();requestTyping(true);
}
const post=async(name,payload={})=>{
  const response=await fetch(`https://${GetParentResourceName()}/${name}`,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(payload)});
  if(!response.ok)throw Error('Connection unavailable');
  return response.json();
};
function message(text){el('status').textContent=text;}
function requestTyping(enabled){
  if(!canType||el('panel').hidden)return;
  const id=session;
  post('typing',{session:id,enabled}).then(reply=>{
    if(!reply?.ok)throw Error('Input unavailable');
  }).catch(()=>{
    if(session===id&&!el('panel').hidden)message('Use Keyboard or search in chat with /showroom dominator.');
  });
}
function back(){
  if(el('panel').hidden)return;
  if(keypadOpen){window.SixMPad?.dismiss?.(false,true);return;}
  if(!el('confirm').hidden){el('cancel').click();return;}
  close();
}
function nativeEdit(data){
  if(!canType||session!==data.session||el('panel').hidden||keypadOpen)return;
  if(data.back){back();return;}
  if(!el('confirm').hidden||typeof data.edit!=='string')return;
  // The game holds the keyboard in pointer-only mode. Its browser can
  // blur the frame to the body when the user clicks the search field.
  if(document.activeElement!==search&&document.activeElement!==document.body)return;
  if(document.activeElement!==search)focusSearch();
  pendingKey=null;
  for(const key of data.edit.slice(0,160)){
    const start=search.selectionStart,end=search.selectionEnd;
    if(key==='\b')search.setRangeText('',start===end?Math.max(0,start-1):start,end,'end');
    else if(/^[a-zA-Z0-9_ ()]$/.test(key)&&(start!==end||search.value.length<search.maxLength))
      search.setRangeText(key,start,end,'end');
  }
  render();
}
function syncTools(){
  const sell=inventory==='sell';
  el('sell-tab').setAttribute('aria-pressed',String(sell));
  el('buy-tab').setAttribute('aria-pressed',String(!sell));
  el('budget').setAttribute('aria-pressed',String(affordable));
  el('budget').hidden=sell;
  el('sort').setAttribute('aria-pressed',String(sortPrice));
  el('sort').textContent=sortPrice?'Price ↑':'Sort by price';
}
function render(){
  const list=el('cars');list.replaceChildren();el('results').scrollTop=0;el('empty').hidden=true;el('matches').textContent='';
  if(!state||state.error){message(state?.error||'Loading catalog…');return;}
  el('dealer').textContent=inventory==='sell'?'My garage':'Showroom';
  el('location').textContent=inventory==='sell'?'Sell anywhere for half the original price, rounded down.':state.nearby?'At the dealer · Purchases available':state.distance!=null?state.dealer+' · '+state.distance+' m away. Visit to buy.':'Visit a dealership to buy.';
  el('balance').textContent=money(state.cash);el('garage').textContent=`${state.owned.length} / 10`;
  const selling=inventory==='sell';
  const rows=[...(selling?state.owned:state.cars)];
  if(sortPrice)rows.sort((a,b)=>a.price-b.price);
  for(const car of rows){
    if(!selling&&affordable&&car.price>state.cash)continue;
    if(el('category').value&&car.category!==el('category').value)continue;
    if(!car.name.toLowerCase().includes(el('search').value.toLowerCase()))continue;
    const card=document.createElement('article');card.className='car';
    const title=document.createElement('h2');title.textContent=car.name;
    const cat=document.createElement('p');cat.textContent=car.category;
    const price=document.createElement('strong');price.textContent=money(car.price);
    const owned=!selling&&state.owned.some(c=>c.name.toLowerCase()===car.name.toLowerCase());
    if(!selling&&(owned||car.price>state.cash)){
      const hint=document.createElement('span');
      hint.textContent=owned?'Owned':money(car.price-state.cash)+' short';price.append(hint);
    }
    const button=document.createElement('button');button.textContent=selling?'Review sale':'Review purchase';
    button.disabled=submitting||state.purchaseEnabled!==true||!!(state.trade&&state.trade.status!=='committed');
    button.onclick=()=>{
      if(button.disabled||el('panel').hidden||!el('confirm').hidden||submitting)return;
      el('breakdown').hidden=true;
      offer=null;awaitingOffer=++requestSerial;
      el('confirm-title').textContent=car.name;
      el('confirm-info').textContent='Checking the current price and your garage…';
      el('commit').disabled=true;el('commit').textContent='Waiting for offer…';
      el('confirm').hidden=false;el('cancel').focus();requestTyping(false);
      const request=awaitingOffer,id=session;
      post('quote',{action:selling?'sell':'buy',name:car.name,request,session:id}).then(reply=>{
        if(!reply?.ok)throw Error('Offer unavailable');
      }).catch(()=>{if(session===id&&awaitingOffer===request)el('confirm-info').textContent='Could not load the offer. Go back and select the vehicle again.';});
    };
    card.append(title,cat,price,button);list.append(card);
  }
  const total=list.children.length;
  el('matches').textContent=total+' '+(total===1?'vehicle':'vehicles');
  if(!total){
    el('empty').hidden=false;el('empty').textContent=selling&&!rows.length?'Your garage is empty. Browse the showroom to find a car.':'Try another category or clear the search and budget filters.';
    message('No vehicles match your filters.');
  }
  else message(selling?'Select an owned vehicle to review its sale price.':'Select a vehicle to review a purchase.');
  if(state.trade){
    const t=state.trade;
    const label=t.action==='sell'?'Sale':'Purchase';
    const text=t.status==='committed'?`${label} confirmed and saved: ${t.name}, ${money(t.amount)}.`:
      t.status==='review'?'Your previous trade is not confirmed. Check trade status and /garage; ask the host to review if it stays uncertain. No second trade will be submitted.':
      `${label} for ${t.name} is ${t.status==='preparing'?'being prepared':'waiting to save'}. Check trade status before trying another.`;
    message(text);
    if(!el('confirm').hidden&&!offer&&el('commit').textContent==='Checking trade…'){
      el('confirm-info').textContent=text;el('commit').disabled=true;
      if(t.status==='committed')el('commit').textContent='Saved';
    }
  }
  if(state.notice){
    message(state.notice);
    if(!state.trade&&!el('confirm').hidden&&!offer){el('confirm-info').textContent=state.notice;el('commit').disabled=true;}
  }
  if(state.purchaseEnabled!==true)message('Trading is unavailable while your wallet, garage or receipt storage is checked.');
}
function apply(next){
  state=next;
  if(state&&!state.error){
    // Empty Luau tables can arrive as objects rather than JSON arrays.
    if(state.owned&&typeof state.owned==='object'&&!Array.isArray(state.owned)&&Object.keys(state.owned).length===0)state.owned=[];
    if(state.cars&&typeof state.cars==='object'&&!Array.isArray(state.cars)&&Object.keys(state.cars).length===0)state.cars=[];
    if(!Array.isArray(state.cars)||!Array.isArray(state.owned)||typeof state.cash!=='number')state={error:'The server returned an invalid catalog. Refresh to retry.'};
  }
  // A late catalog response may still describe the last saved trade.
  if(submittedOffer&&state?.trade?.status==='committed'){
    const t=state.trade;
    if(t.name!==submittedOffer.name||t.action!==submittedOffer.action||t.amount!==submittedOffer.amount){
      state={...state,trade:null,waiting:!state.notice,notice:state.notice||'No matching receipt yet. Use Check trade.'};
    }
  }
  if(state?.trade?.status==='committed'||(!state?.trade&&state?.notice&&!state.waiting)){
    submitting=false;submittedOffer=null;
  }
  const category=el('category'),old=category.value;category.replaceChildren(new Option('All vehicles',''));
  const rows=state&&!state.error?(inventory==='sell'?state.owned:state.cars):[];
  for(const cat of [...new Set(rows.map(c=>c.category))].sort())category.add(new Option(cat,cat));
  category.value=old;render();
}
function close(){hidePanel();post('close').catch(()=>message('Could not release focus. Press Ctrl+Shift+F8.'));}
el('close').onclick=close;el('cancel').onclick=()=>{offer=null;awaitingOffer=0;el('confirm').hidden=true;focusSearch();requestTyping(true);};
function switchInventory(tab){
  if(inventory===tab||!el('confirm').hidden)return;
  inventory=tab;el('category').value='';search.value='';syncTools();apply(state);
}
el('sell-tab').onclick=()=>switchInventory('sell');
el('buy-tab').onclick=()=>switchInventory('buy');
el('budget').onclick=()=>{affordable=!affordable;syncTools();render();};
el('sort').onclick=()=>{sortPrice=!sortPrice;syncTools();render();};
el('check-status').onclick=()=>post('status').catch(()=>message('Status unavailable. Your trade will not be resubmitted. Try again shortly.'));
el('commit').onclick=()=>{
  if(!offer||submitting||el('commit').disabled||el('confirm').hidden)return;
  const quote=offer.id;submittedOffer=offer;offer=null;submitting=true;el('commit').disabled=true;
  // Never use the previous saved receipt to acknowledge this submission.
  state={...state,trade:null,notice:null};
  el('breakdown').hidden=true;el('commit').textContent='Checking trade…';el('confirm-info').textContent='Submitting once. Waiting for a saved receipt…';
  post('confirm',{quote,session}).then(reply=>{if(!reply?.ok)throw Error('Not acknowledged');}).catch(()=>{
    message('The result is uncertain. Use Check trade; do not submit another purchase.');
    el('confirm-info').textContent='The result is uncertain. Close this dialog and use Check trade.';
  });
  render();
};
el('category').onchange=render;
search.onclick=()=>{focusSearch();if(!keypadOpen)requestTyping(true);};
search.oninput=()=>{pendingKey=null;render();};
search.onblur=()=>{pendingKey=null;};
// A captured game window can forward a key without its text event. Let
// normal edits win. Repair only unmodified catalog characters on key release.
search.onkeydown=e=>{
  pendingKey=null;
  if(e.defaultPrevented||e.isComposing||e.ctrlKey||e.metaKey||e.altKey||e.repeat||
      !/^[a-zA-Z0-9_ ()]$/.test(e.key)||el('panel').hidden||!el('confirm').hidden)return;
  pendingKey={key:e.key,value:search.value,start:search.selectionStart,end:search.selectionEnd};
};
search.onkeyup=e=>{
  const edit=pendingKey;
  if(!edit||edit.key!==e.key)return;
  pendingKey=null;
  if(e.isComposing||e.ctrlKey||e.metaKey||e.altKey||document.activeElement!==search||
      el('panel').hidden||!el('confirm').hidden||search.value!==edit.value||
      search.selectionStart!==edit.start||search.selectionEnd!==edit.end||
      (edit.start===edit.end&&search.value.length>=search.maxLength))return;
  search.setRangeText(edit.key,edit.start,edit.end,'end');
  render();
};
el('keyboard').onclick=()=>{
  focusSearch();
  if(window.SixMPad?.openKeyboard?.(search)){
    keypadOpen=true;requestTyping(false);
  }else message('Close this menu and try /showroom dominator in chat.');
};
search.onfocus=()=>{
  if(keypadOpen){keypadOpen=false;requestTyping(true);}
};
el('refresh').onclick=()=>{offer=null;awaitingOffer=0;el('confirm').hidden=true;message('Refreshing…');post('refresh').catch(()=>message('Refresh failed. Try again.'));};
window.addEventListener('keydown',e=>{if(e.key==='Escape'&&!el('panel').hidden){e.preventDefault();back();}});
window.addEventListener('message',({data})=>{
  if(data?.type==='dealer-close')hidePanel();
  if(data?.type==='dealer-loading')openPanel(data);
  if(data?.type==='dealer-edit')nativeEdit(data);
  if(data?.type==='dealer-state')apply(data.state);
  if(data?.type==='dealer-quote'){
    const reply=data.data;
    if(!awaitingOffer||el('panel').hidden||el('confirm').hidden||reply?.session!==session||reply.request!==awaitingOffer||submitting)return;
    offer=null;el('commit').disabled=true;
    if(reply.error){el('confirm-info').textContent=reply.error;el('commit').textContent='Unavailable';return;}
    const q=reply.quote;
    if(!q||typeof q.id!=='string'||!['buy','sell'].includes(q.action)||typeof q.amount!=='number'||q.amount<0||typeof q.name!=='string')return;
    offer=q;awaitingOffer=0;el('confirm-title').textContent=q.name;
    if(Number.isFinite(q.cash)){
      el('breakdown').hidden=false;
      el('cost-label').textContent=q.action==='sell'?'Sale proceeds':'Purchase price';
      el('cost').textContent=money(q.amount);
      el('after').textContent=money(q.cash+(q.action==='sell'?q.amount:-q.amount));
    }
    el('confirm-info').textContent=q.action==='sell'?`Sell this owned vehicle for ${money(q.amount)}? The vehicle leaves your garage when the sale saves.`:`Buy this vehicle for ${money(q.amount)}? Your balance is ${money(q.cash)}. It will be saved in your Online garage.`;
    el('commit').textContent=(q.action==='sell'?'Sell for ':'Buy for ')+money(q.amount);el('commit').disabled=false;
  }
});

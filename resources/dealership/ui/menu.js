'use strict';
const el=id=>document.getElementById(id), money=n=>'$'+Number(n).toLocaleString('en-US');
let state=null, inventory='buy', affordable=false, sortPrice=false;
let submittedOffer=null,offer=null,requestSerial=0,awaitingOffer=0,submitting=false;
const search=el('search');
let pendingKey=null, shelves={};
let session=0,canType=false,keypadOpen=false;
function focusSearch(){search.focus({preventScroll:true});}
// Only a price lookup can be delayed or repeated. A confirmation is sent
// exactly once, by the separate commit handler, and never by this clock.
let reviewItem=null, clockId=null, lastLookup=-Infinity;
const quoteGap=650, replyLimit=8000;
function stopClock(){
  if(clockId!==null)clearInterval(clockId);
  clockId=null;
  el('offer-window').hidden=true;el('changed-price').hidden=true;
}
function clearReview(){
  stopClock();reviewItem=null;offer=null;awaitingOffer=0;
  el('review-status').hidden=true;
  el('renew').hidden=true;
}
function quoteFailure(text,retry=true){
  stopClock();offer=null;awaitingOffer=0;
  el('breakdown').hidden=true;
  el('confirm-info').textContent=text;
  el('commit').disabled=true;
  el('commit').hidden=retry;
  el('commit').textContent='Unavailable';
  el('renew').hidden=!retry;
  if(document.activeElement===el('commit'))el('cancel').focus();
}
function updateOffer(){
  if(!reviewItem||submitting||el('confirm').hidden||el('panel').hidden)return stopClock();
  const now=performance.now();
  if(offer){
    const left=reviewItem.until-now;
    if(left<=0)return quoteFailure('Offer expired. Get a fresh price to continue. No trade was sent.');
    el('offer-time').textContent=Math.ceil(left/1000)+'s left';
    el('offer-window').setAttribute('data-urgent',String(left<=5000));
    el('offer-fill').style.transform='scaleX('+Math.min(1,left/reviewItem.duration)+')';
    return;
  }
  if(!awaitingOffer)return stopClock();
  if(reviewItem.sentAt!=null){
    if(now-reviewItem.sentAt>=replyLimit)quoteFailure('The price didn’t arrive. Request it again when you’re ready.');
    return;
  }
  if(now-reviewItem.openedAt>=replyLimit)return quoteFailure('The price request timed out. No trade was sent.');
  // Leave room for the server’s 500 ms per-player quote limit.
  if(now-lastLookup<quoteGap)return;
  lastLookup=reviewItem.sentAt=now;
  const request=awaitingOffer,id=session;
  post('quote',{action:reviewItem.action,name:reviewItem.name,request,session:id}).then(reply=>{
    if(!reply?.ok)throw Error('Offer unavailable');
  }).catch(()=>{
    if(session===id&&request===awaitingOffer)quoteFailure('Couldn’t load this price. No trade was sent.');
  });
}
function requestOffer(){
  if(!reviewItem||awaitingOffer||submitting||offer||el('confirm').hidden||el('panel').hidden)return;
  stopClock();
  awaitingOffer=++requestSerial;
  reviewItem.openedAt=performance.now();reviewItem.sentAt=null;
  el('renew').hidden=true;el('review-status').hidden=true;
  el('breakdown').hidden=true;
  el('confirm-title').textContent=reviewItem.name;
  el('confirm-info').textContent='Checking the current price and your garage…';
  el('commit').hidden=false;el('commit').disabled=true;el('commit').textContent='Waiting for offer…';
  el('cancel').focus();
  clockId=setInterval(updateOffer,200);
  updateOffer();
}
el('renew').onclick=()=>{if(!el('renew').hidden)requestOffer();};
el('review-status').onclick=()=>{
  if(!submitting||el('confirm').hidden||el('review-status').hidden)return;
  const current=submittedOffer;
  post('status').then(r=>{if(!r?.ok)throw Error('Status unavailable');}).catch(()=>{
    if(submitting&&current===submittedOffer)el('confirm-info').textContent='Status unavailable. Check again shortly. No second trade was sent.';
  });
};
function hidePanel(){
  clearReview();
  offer=null;submittedOffer=null;awaitingOffer=0;submitting=false;
  pendingKey=null;canType=false;keypadOpen=false;
  window.SixMPad?.dismiss?.(false,false);
  el('panel').hidden=true;el('confirm').hidden=true;
}
function openPanel({query,session:id,canType:enabled}){
  clearReview();
  offer=null;submittedOffer=null;awaitingOffer=0;submitting=false;
  session=id;canType=enabled===true;keypadOpen=false;
  state=null;pendingKey=null;shelves={};el('dealer').textContent='Showroom';
  el('panel').hidden=false;el('confirm').hidden=true;
  el('balance').textContent='—';el('garage').textContent='';
  el('category').value='';
  inventory='buy';affordable=false;sortPrice=false;
  el('matches').textContent='';el('empty').hidden=true;el('location').textContent='Finding the nearest dealer…';syncTools();
  search.value=typeof query==='string'?query.slice(0,80):'';
  el('keyboard').hidden=typeof window.SixMPad?.openKeyboard!=='function';
  render();
  if(search.value)el('buy-tab').focus();
  else {focusSearch();requestTyping(true);}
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
  if(!state||state.error){el('balance').textContent='—';el('garage').textContent='—';if(state?.error)el('location').textContent='Refresh to check the dealer again.';message(state?.error||'Loading catalog…');return;}
  el('dealer').textContent=inventory==='sell'?'My garage':'Showroom';
  el('location').textContent=inventory==='sell'?'Sell anywhere for half the original price, rounded down.':state.nearby?'At the dealer · Purchases available':state.distance!=null?state.dealer+' · '+state.distance+' m away. Visit to buy.':'Visit a dealership to buy.';
  el('balance').textContent=money(state.cash);el('garage').textContent=`${state.owned.length} / 10`;
  const selling=inventory==='sell';
  const rows=[...(selling?state.owned:state.cars)];
  const query=search.value.toLowerCase();
  if(sortPrice)rows.sort((a,b)=>a.price-b.price);
  else if(query)rows.sort((a,b)=>Number(b.name.toLowerCase()===query)-Number(a.name.toLowerCase()===query));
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
    const reason=blocked(car,selling);if(reason)button.textContent=reason;
    button.disabled=!!reason||submitting||state.purchaseEnabled!==true||!!(state.trade&&state.trade.status!=='committed');
    button.onclick=()=>{
      if(button.disabled||el('panel').hidden||!el('confirm').hidden||submitting)return;
      reviewItem={action:selling?'sell':'buy',name:car.name,price:car.price,scroll:el('results').scrollTop};
      el('cancel').textContent=selling?'Back to my garage':'Back to showroom';el('confirm').hidden=false;requestTyping(false);
      requestOffer();
    };
    card.append(title,cat,price,button);list.append(card);
  }
  const total=list.children.length;
  el('matches').textContent=total+' '+(total===1?'vehicle':'vehicles');
  if(!total){
    el('empty').hidden=false;el('empty').textContent=selling&&!rows.length?'Your garage is empty. Browse the showroom to find a car.':selling?'Try a different name or select All vehicles.':'Clear the search, select All vehicles or turn off Within budget.';
    message(selling&&!rows.length?'No cars in My garage yet.':'No vehicles match your filters.');
  }
  else message(selling?'Select an owned vehicle to review its sale price.':state.owned.length>=10?'Garage full. Review a sale in My garage to free a space.':!state.nearby?'Browse here. Visit the dealer to buy.':'Choose a car to check the price before you buy.');
  if(state.trade){
    const t=state.trade;
    const label=t.action==='sell'?'Sale':'Purchase';
    const text=t.status==='committed'?`${label} confirmed and saved: ${t.name}, ${money(t.amount)}.`:
      t.status==='review'?'Your previous trade is not confirmed. Check trade status and /garage; ask the host to review if it stays uncertain. No second trade will be submitted.':
      `${label} for ${t.name} is ${t.status==='preparing'?'being prepared':'waiting to save'}. Check trade status before trying another.`;
    message(text);
    if(!el('confirm').hidden&&!offer&&el('commit').textContent==='Checking trade…'){
      el('confirm-info').textContent=text;el('commit').disabled=true;
      if(t.status==='committed'){
        el('commit').textContent='Saved';el('review-status').hidden=true;
      }
    }
  }
  if(state.notice){
    message(state.notice);
    if(!state.trade&&!el('confirm').hidden&&!offer&&!awaitingOffer&&el('renew').hidden){el('confirm-info').textContent=state.notice;el('commit').disabled=true;}
  }
  if(state.purchaseEnabled!==true)message('Trading is unavailable while your wallet, garage or receipt storage is checked.');
}
function blocked(car,selling){
  if(selling)return '';
  if(state.owned.some(c=>c.name.toLowerCase()===car.name.toLowerCase()))return 'In garage';
  if(state.owned.length>=10)return 'Garage full';
  if(car.price>state.cash)return 'Over budget';
  return state.nearby?'':'Visit dealer';
}
function rememberRow(){
  const row=[...el('cars').children].find(r=>r.children[3]===document.activeElement);
  return {name:row?.children[0].textContent,top:el('results').scrollTop};
}
function restoreRow(saved){
  el('results').scrollTop=saved.top||0;
  if(!saved.name||!el('confirm').hidden)return;
  const row=[...el('cars').children].find(r=>r.children[0].textContent===saved.name);
  const button=row?.children[3];
  if(!button||button.disabled){el('refresh').focus();return;}
  button.focus({preventScroll:true});button.scrollIntoView?.({block:'nearest'});
}
function validateReview(){
  if(!reviewItem||submitting||!state||state.error||state.purchaseEnabled!==true||
     (!offer&&!awaitingOffer&&el('renew').hidden))return;
  const sale=reviewItem.action==='sell';
  const item=(sale?state.owned:state.cars).find(c=>c.name===reviewItem.name);
  if(!item)return quoteFailure(sale?'This car left your garage. Go back to see your cars.':'This car left the catalog. Go back to choose another.',false);
  if(item.price!==reviewItem.price||blocked(item,sale)||(offer&&state.cash!==offer.cash))
    quoteFailure('Your garage, location or price changed. Go back to review the new details.',false);
}
function apply(next){
  const saved=rememberRow();
  state=next;
  if(reviewItem&&(offer||awaitingOffer||!el('renew').hidden)&&(state?.purchaseEnabled!==true||state?.error||(state?.trade&&state.trade.status!=='committed'))){
    quoteFailure('Trading is on hold. Go back and check your last trade before reviewing another price.',false);
  }
  if(state&&!state.error){
    // Empty Luau tables can arrive as objects rather than JSON arrays.
    if(state.owned&&typeof state.owned==='object'&&!Array.isArray(state.owned)&&Object.keys(state.owned).length===0)state.owned=[];
    if(state.cars&&typeof state.cars==='object'&&!Array.isArray(state.cars)&&Object.keys(state.cars).length===0)state.cars=[];
    if(!Array.isArray(state.cars)||!Array.isArray(state.owned)||typeof state.cash!=='number'){
      state={error:'The server returned an invalid catalog. Refresh to retry.'};
      if(offer||awaitingOffer)quoteFailure(state.error,false);
    }
  }
  // A late catalog response may still describe the last saved trade.
  if(submittedOffer&&state?.trade?.status==='committed'){
    const t=state.trade;
    if(t.name!==submittedOffer.name||t.action!==submittedOffer.action||t.amount!==submittedOffer.amount){
      state={...state,trade:null,waiting:!state.notice,notice:state.notice||'No matching receipt yet. Use Check trade.'};
    }
  }
  if(state?.trade?.status==='committed'||(!state?.trade&&state?.notice&&!state.waiting)){
    if(document.activeElement===el('review-status'))el('cancel').focus();
    submitting=false;submittedOffer=null;el('review-status').hidden=true;
  }
  const category=el('category'),old=category.value;category.replaceChildren(new Option('All vehicles',''));
  const rows=state&&!state.error?(inventory==='sell'?state.owned:state.cars):[];
  for(const cat of [...new Set(rows.map(c=>c.category))].sort())category.add(new Option(cat,cat));
  category.value=old;if(category.selectedIndex===-1)category.value='';render();restoreRow(saved);
  validateReview();
}
function close(){hidePanel();post('close').catch(()=>message('Could not release focus. Press Ctrl+Shift+F8.'));}
el('close').onclick=close;
el('cancel').onclick=()=>{
  const last=reviewItem;
  clearReview();el('confirm').hidden=true;
  if(last){
    const rows=[...el('cars').children];
    const item=rows.find(card=>card.children[0].textContent===last.name);
    const button=item?.children[3];
    el('results').scrollTop=last.scroll;
    if(button&&!button.disabled){button.focus({preventScroll:true});button.scrollIntoView?.({block:'nearest'});return;}
    if(submitting){el('check-status').focus();return;}
  }
  focusSearch();requestTyping(true);
};
function switchInventory(tab){
  if(inventory===tab||!el('confirm').hidden)return;
  shelves[inventory]={query:search.value,category:el('category').value,top:el('results').scrollTop,sortPrice};
  const shelf=shelves[tab]||{};
  inventory=tab;search.value=shelf.query||'';sortPrice=!!shelf.sortPrice;
  el('category').value='';syncTools();apply(state);
  if(shelf.category){
    el('category').value=shelf.category;
    if(el('category').selectedIndex===-1)el('category').value='';
    render();
  }
  el('results').scrollTop=shelf.top||0;
}
el('sell-tab').onclick=()=>switchInventory('sell');
el('buy-tab').onclick=()=>switchInventory('buy');
el('budget').onclick=()=>{affordable=!affordable;syncTools();render();};
el('sort').onclick=()=>{sortPrice=!sortPrice;syncTools();render();};
el('check-status').onclick=()=>post('status').catch(()=>message('Status unavailable. Your trade will not be resubmitted. Try again shortly.'));
el('commit').onclick=()=>{
  if(!offer||submitting||el('commit').disabled||el('confirm').hidden)return;
  // Recheck on click even if the browser was in the background.
  updateOffer();
  if(!offer)return;
  stopClock();el('review-status').hidden=false;el('commit').hidden=true;
  el('cancel').focus();
  const quote=offer.id;submittedOffer=offer;offer=null;submitting=true;el('commit').disabled=true;
  // Never use the previous saved receipt to acknowledge this submission.
  state={...state,trade:null,notice:null};
  el('breakdown').hidden=true;el('commit').textContent='Checking trade…';el('confirm-info').textContent='Submitting once. Waiting for a saved receipt…';
  post('confirm',{quote,session}).then(reply=>{if(!reply?.ok)throw Error('Not acknowledged');}).catch(()=>{
    if(!submitting||quote!==submittedOffer?.id)return;
    message('The result is uncertain. Use Check trade. Do not submit another purchase.');
    el('confirm-info').textContent='The result is uncertain. Use Check trade to look for a saved receipt.';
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
el('refresh').onclick=()=>{if(!el('confirm').hidden)return;clearReview();message('Refreshing…');post('refresh').catch(()=>message('Refresh failed. Try again.'));};
window.addEventListener('keydown',e=>{if(e.key==='Escape'&&!el('panel').hidden){e.preventDefault();back();}});
window.addEventListener('message',({data})=>{
  if(data?.type==='dealer-close')hidePanel();
  if(data?.type==='dealer-loading')openPanel(data);
  if(data?.type==='dealer-edit')nativeEdit(data);
  if(data?.type==='dealer-state'&&data.state?.session===session&&!el('panel').hidden)apply(data.state);
  if(data?.type==='dealer-check-needed'&&data.session===session&&submitting&&
      data.quote===submittedOffer?.id&&!el('panel').hidden){
    const hint='Still waiting for a receipt. Use Check trade or reopen the showroom. Don’t buy or sell again.';
    message(hint);
    if(!el('confirm').hidden)el('confirm-info').textContent=hint;
  }
  if(data?.type==='dealer-quote'){
    const reply=data.data;
    if(!awaitingOffer||el('panel').hidden||el('confirm').hidden||reply?.session!==session||reply.request!==awaitingOffer||submitting)return;
    if(!reviewItem||reviewItem.sentAt==null)return;
    if(performance.now()-reviewItem.sentAt>=replyLimit)return updateOffer();
    if(reply.error)return quoteFailure(reply.error,false);
    const q=reply.quote;
    if(!q||typeof q.id!=='string'||!q.id||q.action!==reviewItem.action||!Number.isFinite(q.amount)||q.amount<0||
       q.name!==reviewItem.name||!Number.isFinite(q.cash))return quoteFailure('Couldn’t verify the offer. Check the price again.');
    const seconds=q.seconds??30;
    if(!Number.isFinite(seconds)||seconds<=0)return quoteFailure('This offer is no longer available.');
    // Start at request time so network delay never extends the quoted lifetime.
    reviewItem.duration=Math.min(30,seconds)*1000;
    reviewItem.until=reviewItem.sentAt+reviewItem.duration;
    offer=q;awaitingOffer=0;el('confirm-title').textContent=q.name;
    el('offer-window').hidden=false;
    updateOffer();
    if(!offer)return;
    if(reviewItem.lastPrice!=null&&reviewItem.lastPrice!==q.amount){
      el('changed-price').textContent=(q.action==='sell'?'Sale proceeds':'Price')+' changed from '+money(reviewItem.lastPrice)+' to '+money(q.amount)+'.';
      el('changed-price').hidden=false;
    }
    reviewItem.lastPrice=q.amount;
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

    connect(el('panel'),back,()=>el('buy-tab'),null,(action,active)=>{
      if(action!=='accept'||active!==search)return false;
      el('keyboard').click();return true;
    });
    connect(el('confirm'),back,()=>el('cancel'));
}

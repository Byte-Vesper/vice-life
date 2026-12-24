'use strict';
const el=id=>document.getElementById(id),panel=el('panel'),details=el('details'),actions=el('actions');
const cash=n=>'$'+Number(n).toLocaleString('en-US');
const clock=n=>Math.floor(n/60)+':'+String(n%60).padStart(2,'0');
let session=0,sheet=null,receipt=false,pending=false,request=0,actionKey='',armed=null,lastSeen=0,lastSeq=0;
function put(parent,tag,text='',cls=''){
  const child=document.createElement(tag);child.className=cls;child.textContent=text;parent.append(child);return child;
}
async function post(path,data={}){
  const r=await fetch('https://'+GetParentResourceName()+'/'+path,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({session,...data})});
  if(!r.ok||!(await r.json()).ok)throw Error('Menu unavailable');
}
function notify(text=''){
  el('status').textContent=text;el('status').hidden=!text;
}
function lock(on){for(const b of actions.querySelectorAll('button'))b.disabled=on;}
function refresh(action){
  if(panel.hidden||pending)return;
  pending=true;const id=++request;
  if(action){armed=null;actionKey='';lock(true);notify('Checking with dispatch…');}
  function failed(){
    if(request!==id||!pending||panel.hidden)return;
    pending=false;lock(true);notify('No reply yet. Refresh to check your crew and receipt before trying again.');
  }
  post('desk',action?{action,stamp:sheet.stamp}:{}).catch(failed);
  setTimeout(failed,4200);
}
function resetActions(){
  actionKey='';armed=null;actions.replaceChildren();
}
function close(){
  if(panel.hidden)return;
  const old=session;
  panel.hidden=true;pending=false;resetActions();
  post('close').catch(()=>{if(old===session){panel.hidden=false;notify('Could not release the menu. Press Esc again.');}});
}
function tab(value){
  if(receipt===value)return;
  armed?.undo();
  receipt=value;resetActions();el('sheet').scrollTop=0;
  el('route-tab').setAttribute('aria-pressed',String(!receipt));
  el('receipt-tab').setAttribute('aria-pressed',String(receipt));
  if(sheet)render();
}
function pair(rows,cls='metrics'){
  const group=put(details,'div','',cls);
  for(const [label,value,accent] of rows){
    const cell=put(group,'div');
    put(cell,cls==='crew'?'small':'span',label);put(cell,'strong',value,accent?'accent':'');
  }
}
function line(parent,name,value){
  const row=put(parent,'div','','line');put(row,'p',name);put(row,'strong',value);
}
function renderActions(items){
  const key=JSON.stringify([sheet.stamp,receipt,items]);
  if(actionKey===key){if(!pending)lock(false);return;}
  const focus=document.activeElement?.verb;
  resetActions();actionKey=key;
  for(const [id,label,style,confirm] of items){
    const b=put(actions,'button',label,style);b.verb=id;
    b.disabled=pending;
    b.onclick=()=>{
      if(panel.hidden||pending||actionKey!==key||b.disabled)return;
      if(armed?.button!==b){armed?.undo();if(confirm){
        const undo=()=>{b.textContent=label;b.className=style;armed=null;};
        armed={button:b,undo};b.textContent=confirm;b.className='armed';
        setTimeout(()=>{if(armed?.button===b)undo();},4000);return;
      }}
      refresh(id);
    };
    if(focus===id)b.focus({preventScroll:true});
  }
}
const payment={
  processing:['Saving payment','Wait for the receipt to update. Do not retry.'],
  submitted:['Submitted to Online','Check /money to verify your balance. No repeat claim is needed.'],
  settled:['Settled after review','Your host marked this payment as settled. Check /money.'],
  review:['Host review required','Check /money and ask the host to review this receipt. No automatic retry.'],
  owed:['Unsubmitted','Claim this receipt in Free Roam when your wallet is available.']
};
const hud=el('road-hud');
const range=n=>n==null?'GPS':n>=1000?(n/1000).toFixed(1)+' km':n+' m';
let roadSerial=0;
// Transient road strip. Crew details, pay, recovery and receipts stay in the desk.
function road(m){
  const j=m.data,token=++roadSerial;
  hud.replaceChildren();hud.hidden=!j;hud.className='';
  if(!j)return;
  const result=m.type==='courier-result';
  let context,action,metric='';
  if(result){
    const [status]=payment[j.state]||payment.review;
    const final=j.state==='settled';
    context='Delivery #'+j.id+' · '+cash(j.pay);
    action=status+(final?'':' · My receipt');
    hud.className='pay-slip'+(final?' confirmed':'');
  }else{
    const field=!!j.field,pickup=field?['collect','load'].includes(j.phase):j.stage==='pickup';
    const handling=field && j.atRear!=null && !j.recover && ['load','unload'].includes(j.phase);
    const together=!field && j.arrived===2;
    const holding=handling||together;
    const toStop=(!field||j.phase==='drive')&&!holding&&!j.inside;
    const target=pickup?j.pickup:j.destination;
    hud.className=(pickup?'pickup':'delivery')+(j.left<=45?' urgent':'');
    put(hud,'span','','map-symbol').setAttribute('aria-hidden','true');
    if(field){
      const names={collect:'Collect the bag',load:'Load the car',drive:j.destination,unload:'Unload the car',give:'Meet Ellis'};
      const step=j.recover?'Recover the bag':names[j.phase]||'Parts run';
      context=j.role+' · '+step+(j.phase==='drive'&&j.street?' · '+j.street:'');
      action=j.hint||'Check the job on your phone';
    }else{
      context=(pickup?'Pickup':'Drop-off')+' · '+target;
      action=j.inside?'Waiting for '+j.partner+' · Stay here':
        j.arrived===1?'Join '+j.partner+' within '+j.reach+' m':'Get within '+j.reach+' m together';
    }
    if(holding){
      action=(pickup?'Loading':'Unloading')+' · '+(handling?j.hint:'Stay together');
      metric=Math.max(0,handling?2-j.atRear:j.hold-j.held)+'s';
    }else if(toStop){
      if(j.distance!=null)metric=range(j.distance);
      if(j.nav==='personal')context+=' · Personal pin';
      if(j.nav==='map')context+=' · Map only';
      if(j.nav==='missing')context+=' · No pin';
    }
    if(j.left<=45)context+=' · '+clock(j.left)+' left';
  }
  const body=put(hud,'div','','directions');
  put(body,'span',context,'stop-name');
  put(body,'strong',action,'instruction');
  if(metric)put(hud,'b',metric,'metric');
  setTimeout(()=>{if(token===roadSerial)hud.hidden=true;},result?4000:5500);
}
function render(){
  const s=sheet,j=s.job,r=s.receipt,items=[];
  const top=el('sheet').scrollTop;
  panel.setAttribute('data-section',receipt?'receipt':s.stage);
  panel.setAttribute('data-pay',receipt?(r?.state||'none'):'');
  details.replaceChildren();
  function title(ref,name,hint){
    el('reference').textContent=ref;el('heading').textContent=name;el('subtitle').textContent=hint;
  }
  const note=text=>put(details,'p',text,'notice');
  if(receipt){
    title('Personal ledger','My receipt','Private · Your latest delivery');
    if(!s.ready)note('Receipt storage is unavailable. Ask your host to check before retrying.');
    else if(!r)note('No delivery receipt yet. Complete both stops with your partner to earn a share.');
    else{
      const [state,help]=payment[r.state]||payment.review;
      const paper=put(details,'section','','stub');
      put(paper,'small','Delivery #'+r.job);line(paper,'Your share',cash(r.amount));put(paper,'h2',state);
      if(r.parts)line(paper,'Southside parts runs',String(r.parts));
      note(help);
      if(r.state==='owed'&&!s.canClaim)note(s.free?'Claim is unavailable. Refresh to check the wallet.':'Return to Free Roam to check your claim.');
      if(s.canClaim&&r.state==='owed')items.push(['claim','Claim '+cash(r.amount),'primary','Confirm claim · '+cash(r.amount)]);
    }
  }else if(s.stage==='crew'){
    title('Delivery for two',s.invite?'Join a crew':'Invite a partner','Each person earns the full rate.');
    if(!s.free){
      note('Return to Free Roam, then reopen the delivery board.');
    }else if(s.invite){
      put(details,'h2',s.invite.name+' invited you');
      note(s.invite.left+' seconds left. Close to leave the invite unanswered.');
      items.push(['accept','Join '+s.invite.name,'primary']);
    }else{
      const people=Array.isArray(s.people)?s.people.filter(who=>!who.unavailable):[];
      if(!people.length)note('Waiting for a free partner. Both join Free Roam and leave any other delivery crew.');
      else{
        if(people.some(p=>p.sent))note('Your partner can join from the Vice Life phone app. Invites last 60 seconds.');
        else note('Nearby? On foot, face your friend within 4 m. Use Target'+(s.targetKey?' ('+s.targetKey+' on keyboard)':'')+' to invite them.');
        for(const who of people){
          if(who.sent)line(details,who.name,'Invite sent');
          else items.push(['invite_'+who.id,'Invite '+who.name+' · #'+who.id,items.length?'':'primary']);
        }
      }
    }
  }else{
    title(j?'Delivery #'+j.id:'Two-player jobs',j?(s.stage==='pickup'?'Collect together':'Deliver together'):'Crew ready',
      j?j.arrived===2?'Stay together until dispatch confirms this stop.':j.field?'Both players must reach the marked stop.':j.arrived+'/2 here · Both stay within '+s.reach+' m for '+s.hold+' seconds.':s.leader?'You choose the route.':'Your leader chooses the route.');
    pair([[s.leader?'Leader · You':'Partner · You',s.name],[s.leader?'Partner':'Leader',s.partner]],'crew');
    if(!j&&s.offer){
      const o=s.offer;
      title('Next run · '+range(o.metres)+' apart',o.cargo,cash(o.pay)+' each · Online wallet');
      for(const [n,label,place] of [[1,'Collect',o.pickup],[2,'Deliver',o.destination]]){
        const stop=put(details,'div','','stop');
        put(stop,'span',String(n));put(stop,'small',label);put(stop,'strong',place);
      }
    }
    if(j?.field){
      title('Fuel pump · Delivery #'+j.id,'Southside to Tequesta',j.role+' · '+cash(j.pay)+' each');
      pair([['Time left',clock(j.left)],['Parts run',j.phase.toUpperCase(),true]]);
      note(j.hint);
      put(details,'p','Close the board to interact. Missing prompt? Try /yard use.','directions');
      items.push(['cancel','Cancel delivery','danger','Cancel without pay?']);
    }else if(j){
      const first=s.stage==='pickup';
      pair([['Each earns',cash(j.pay),true],['Time left',clock(j.left)]]);
      for(const [n,label,place,mode] of [[1,'Pickup',j.pickup,first?'':'done'],[2,'Drop-off',j.destination,first?'next':'']]){
        const stop=put(details,'div','','stop '+mode);
        put(stop,'span',mode==='done'?'✓':String(n));put(stop,'small',label+(mode?'':' · Current marker'));put(stop,'strong',place);
      }
      put(details,'div','','rule');
      line(details,j.arrived+'/2 at the stop',j.arrived===2?'Together · '+j.held+' / '+s.hold+' s':'Both needed');
      const gauge=put(details,'div','','gauge');put(gauge,'div').style.width=(100*j.held/s.hold)+'%';
      put(details,'p','Missing marker? Phone → Vice Life → Set work GPS. This replaces your pin.','directions');
      note(j.arrived===2?'Stay together until dispatch confirms this stop.':'Both stay within '+s.reach+' m of the marker for '+s.hold+' seconds.');
      items.push(['cancel','Cancel delivery','danger','Cancel without pay?']);
    }else{
      if(!s.ready)note('Receipt storage is unavailable. Ask the host to check.');
      else if(s.holdPayment)note('Payment pending. Both players should check My receipt.');
      else if(s.wait>0)note('Next delivery available in '+s.wait+' seconds.');
      else if(!s.together)note('Meet '+s.partner+' within '+s.gather+' m in Free Roam. Closing this board keeps your crew.');
      else if(s.canStart){note('Share a car or bring two. Stay together at each stop for '+s.hold+' seconds to load and unload.');items.push(['start',s.offer?'Take delivery · '+cash(s.offer.pay)+' each':'Start delivery','primary']);}
      else if(s.leader)note('No route available. Refresh the board or ask the host to check the stops.');
      else note('Waiting for '+s.partner+' to take the delivery. Close this board and stay nearby.');
      items.push(['leave','Leave crew','danger','Disband this crew?']);
    }
  }
  renderActions(items);el('sheet').scrollTop=top;
  if(panel.contains && !panel.contains(document.activeElement))el(receipt?'receipt-tab':'route-tab').focus({preventScroll:true});
}
// A short screen can place the fixed footer above a scrolled-out action.
// Follow the action order for vertical input, even when its last row is off screen.
window.addEventListener('keydown',e=>{
  if(panel.hidden||e.defaultPrevented||e.altKey||e.ctrlKey||e.metaKey||e.isComposing||
     (e.key!=='ArrowDown'&&e.key!=='ArrowUp'))return;
  const tab=el(receipt?'receipt-tab':'route-tab');
  const order=[el('close'),tab,...actions.querySelectorAll('button:enabled'),el('refresh')];
  const here=document.activeElement;
  const i=here===el('route-tab')||here===el('receipt-tab')?1:order.indexOf(here);
  if(i<0)return;
  e.preventDefault();
  const next=order[(i+order.length+(e.key==='ArrowDown'?1:-1))%order.length];
  next.focus();if(next.verb)next.scrollIntoView({block:'nearest'});
},true);
el('close').onclick=close;el('refresh').onclick=()=>refresh();
el('receipt-tab').onclick=()=>tab(true);el('route-tab').onclick=()=>tab(false);
window.addEventListener('keydown',e=>{
  if(!panel.hidden&&e.key==='Escape'){e.preventDefault();if(armed)armed.undo();else close();}
});
window.addEventListener('message',({data:m})=>{
  if(['courier-hud','courier-result','courier-clear'].includes(m?.type)){road(m);return;}
  if(m?.type==='courier-close'){panel.hidden=true;pending=false;resetActions();}
  if(m?.type==='courier-open'){
    panel.setAttribute('data-section','loading');panel.setAttribute('data-pay','');
    session=m.session;lastSeq=0;pending=false;sheet=null;lastSeen=Date.now();
    panel.hidden=false;details.replaceChildren();resetActions();tab(false);
    el('sheet').scrollTop=0;el('reference').textContent='Delivery for two';
    el('heading').textContent='Delivery board';el('subtitle').textContent='Checking your crew…';
    el('route-tab').focus();notify();
    const opening=session;
    setTimeout(()=>{if(!panel.hidden&&session===opening&&!sheet)notify('Still waiting. Refresh or check Start here · Crew on your Vice Life phone.');},4200);
  }
  if(m?.type==='courier-state'){
    const s=m.data;
    if(panel.hidden||s?.session!==session||!(s.seq>lastSeq))return;
    lastSeq=s.seq;lastSeen=Date.now();pending=false;
    if(s.notice||!sheet||el('status').textContent.startsWith('Checking')||el('status').textContent.startsWith('No reply'))notify(s.notice);
    if(s.stage!==sheet?.stage){armed?.undo();if(!s.notice)notify();el('sheet').scrollTop=0;}
    sheet=s;render();
  }
});
setInterval(()=>{if(!panel.hidden&&!pending&&Date.now()-lastSeen>=900)refresh();},1000);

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

    connect(panel,()=>armed?armed.undo():close(),()=>el(receipt?'receipt-tab':'route-tab'),
      ()=>[el('close'),(document.activeElement===el('receipt-tab')||document.activeElement===el('route-tab'))?document.activeElement:el(receipt?'receipt-tab':'route-tab'),...actions.querySelectorAll('button'),el('refresh')]);
}

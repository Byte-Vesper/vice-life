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
function road(m){
  const j=m.data,token=++roadSerial;
  hud.replaceChildren();hud.hidden=!j;hud.className=j?.field?'parts-run':'';
  if(!j)return;
  if(m.type==='courier-result'){
    const [state,help]=payment[j.state]||payment.review;
    put(hud,'small','Delivery #'+j.id+' · Your share');
    put(hud,'h2',cash(j.pay)+' · '+state);
    put(hud,'p',help);
    if(j.parts)put(hud,'small','Southside · '+j.parts+' parts runs completed');
  }else if(j.field){
    const steps={collect:'Collect the bag',load:'Load the car',drive:j.destination,unload:'Unload the car',give:'Meet Ellis'};
    const title=steps[j.phase]||'Parts run';
    const line=put(hud,'div','','road-line');
    put(line,'small','Southside  /  '+j.role);
    put(line,'span',clock(j.left),'time');
    const stop=put(hud,'div','','road-line');
    const handling=j.atRear!=null&&!j.recover;
    const name=j.recover?'Recover the bag':handling?(j.phase==='load'?'Loading':'Unloading'):title;
    put(stop,'h2',name);
    put(stop,'strong',handling?(2-Math.min(2,j.atRear))+'s':j.phase==='drive'?range(j.distance):cash(j.pay)+' each');
    if(j.phase==='drive'&&j.street)put(hud,'small',j.street);
    put(hud,'p',j.hint);
    if(handling){
      const gauge=put(hud,'div','','gauge');
      put(gauge,'div').style.width=(50*Math.min(2,j.atRear))+'%';
    }
  }else{
    const pickup=j.stage==='pickup',loading=j.arrived===2;
    const head=put(hud,'div','','road-line');
    put(head,'small',(pickup?'01 / 02   Pickup':'02 / 02   Drop-off')+' · '+j.cargo);
    put(head,'span',clock(j.left),'time');
    const stop=put(hud,'div','','road-line');
    put(stop,'h2',pickup?j.pickup:j.destination);
    put(stop,'strong',range(j.distance));
    if(j.street)put(hud,'small',j.street);
    if(loading){
      put(hud,'p',(pickup?'Loading':'Unloading')+' · Stay here for '+Math.max(0,j.hold-j.held)+'s');
      const gauge=put(hud,'div','','gauge');
      put(gauge,'div').style.width=(100*j.held/j.hold)+'%';
    }else{
      const hint=j.inside?'Waiting for '+j.partner:j.arrived===1?j.partner+' is there · Pull in close':'Pull in together within '+j.reach+' m';
      put(hud,'p',hint+' · '+cash(j.pay)+' each');
    }
  }
  setTimeout(()=>{if(token===roadSerial)hud.hidden=true;},m.type==='courier-result'?8500:5500);
}
function render(){
  const s=sheet,j=s.job,r=s.receipt,items=[];
  const top=el('sheet').scrollTop;
  details.replaceChildren();
  function title(ref,name,hint){
    el('reference').textContent=ref;el('heading').textContent=name;el('subtitle').textContent=hint;
  }
  const note=text=>put(details,'p',text,'notice');
  if(receipt){
    title('Personal ledger','My receipt','Latest delivery · Your share only');
    if(!s.ready)note('Receipt storage is unavailable. Ask your host to check before retrying.');
    else if(!r)note('No delivery receipt yet. Complete both stops with your partner to earn a share.');
    else{
      const [state,help]=payment[r.state]||payment.review;
      const paper=put(details,'section','','stub');
      put(paper,'small','Delivery #'+r.job);line(paper,'Your share',cash(r.amount));put(paper,'h2',state);
      if(r.parts)line(paper,'Southside parts runs',String(r.parts));
      note(help);
      if(s.canClaim&&r.state==='owed')items.push(['claim','Claim '+cash(r.amount),'primary','Confirm claim · '+cash(r.amount)]);
    }
  }else if(s.stage==='crew'){
    title('Two-player jobs','Form a crew','Both players earn the full delivery rate.');
    if(s.invite){
      put(details,'h2',s.invite.name+' invited you');
      note('Accept within '+s.invite.left+' seconds to join this crew.');
      items.push(['accept','Join '+s.invite.name,'primary']);
    }else{
      put(details,'h2','Invite a partner');
      const people=Array.isArray(s.people)?s.people:[];
      if(!s.free)note('Return to Free Roam to invite someone.');
      else if(!people.length)note('Waiting for a free partner. Ask your friend to join Free Roam.');
      else{
        put(details,'p','Meet within '+s.gather+' m. Share a vehicle or bring two. Invitations last 60 seconds.');
        for(const who of people){
          if(who.sent)line(details,who.name,'Invite sent');
          else items.push(['invite_'+who.id,'Invite '+who.name+' · #'+who.id,items.length?'':'primary']);
        }
      }
    }
  }else{
    title(j?'Delivery #'+j.id:'Two-player jobs',j?(s.stage==='pickup'?'Collect together':'Deliver together'):'Crew ready',
      j?'Both players must reach the marked stop.':'Your leader can start a route when you meet up.');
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
      note('Close this board to interact. Missing a prompt? Use /yard use at the current stop.');
      items.push(['cancel','Cancel delivery','danger','Cancel without pay?']);
    }else if(j){
      const first=s.stage==='pickup';
      pair([['Each earns',cash(j.pay),true],['Time left',clock(j.left)]]);
      for(const [n,label,place,mode] of [[1,'Pickup',j.pickup,first?'':'done'],[2,'Drop-off',j.destination,first?'next':'']]){
        const stop=put(details,'div','','stop '+mode);
        put(stop,'span',mode==='done'?'✓':String(n));put(stop,'small',label+(mode?'':' · Current marker'));put(stop,'strong',place);
      }
      put(details,'div','','rule');
      line(details,j.arrived+'/2 at the stop','Hold '+j.held+' / '+s.hold+' s');
      const gauge=put(details,'div','','gauge');put(gauge,'div').style.width=(100*j.held/s.hold)+'%';
      note('Use /coop gps to replace your pin.');
      note(j.arrived===2?'Stay together until dispatch confirms this stop.':'Both stay within '+s.reach+' m of the marker for '+s.hold+' seconds.');
      items.push(['cancel','Cancel delivery','danger','Cancel without pay?']);
    }else{
      if(!s.ready)note('Receipt storage is unavailable. Ask the host to check.');
      else if(s.holdPayment)note('Payment pending. Both players should check My receipt.');
      else if(s.wait>0)note('Next delivery available in '+s.wait+' seconds.');
      else if(!s.together)note('Meet within '+s.gather+' m of one another in Free Roam.');
      else if(s.canStart){note('Share a car or bring two. Stay together at each stop for '+s.hold+' seconds to load and unload.');items.push(['start',s.offer?'Take delivery · '+cash(s.offer.pay)+' each':'Start delivery','primary']);}
      else note('Waiting for '+s.partner+' to start a delivery.');
      items.push(['leave','Leave crew','danger','Disband this crew?']);
    }
  }
  if(!j&&!receipt&&s.free)note('Parts run for two · Use /yard for directions to Mari. Bring a shared car.');
  renderActions(items);el('sheet').scrollTop=top;
}
el('close').onclick=close;el('refresh').onclick=()=>refresh();
el('receipt-tab').onclick=()=>tab(true);el('route-tab').onclick=()=>tab(false);
window.addEventListener('keydown',e=>{
  if(!panel.hidden&&e.key==='Escape'){e.preventDefault();if(armed)armed.undo();else close();}
});
window.addEventListener('message',({data:m})=>{
  if(['courier-hud','courier-result','courier-clear'].includes(m?.type)){road(m);return;}
  if(m?.type==='courier-close'){panel.hidden=true;pending=false;resetActions();}
  if(m?.type==='courier-open'){
    session=m.session;lastSeq=0;pending=false;sheet=null;lastSeen=Date.now();
    panel.hidden=false;details.replaceChildren();resetActions();tab(false);notify('Checking dispatch…');
  }
  if(m?.type==='courier-state'){
    const s=m.data;
    if(panel.hidden||s?.session!==session||!(s.seq>lastSeq))return;
    lastSeq=s.seq;lastSeen=Date.now();pending=false;
    if(s.notice||!sheet||el('status').textContent.startsWith('Checking')||el('status').textContent.startsWith('No reply'))notify(s.notice);
    if(s.stage!==sheet?.stage){if(!s.notice)notify();el('sheet').scrollTop=0;}
    sheet=s;render();
  }
});
setInterval(()=>{if(!panel.hidden&&!pending&&Date.now()-lastSeen>=900)refresh();},1000);

'use strict';
const $ = s => document.getElementById(s);
const board=$('board'), hud=$('hud'), controls=$('controls'), details=$('details');
const captions={board:'Open call',invite:'Crew invitation',survey:'Review & dispatch',search:'Find the match',identified:'Pickup inspection',returning:'Return to bay 06',returned:'At the window',clearing:'Stand down',review:'Stop • Review needed',filing:'Filing receipt',complete:'Delivery signed'};
let state, shown=false, menuKey='', noticeTimer, cancelTimer, waiting=false;
const list=v=>Array.isArray(v)?v:[];
const cash=v=>'$'+Number(v).toLocaleString('en-US');
const time=n=>Math.floor(n/60)+':'+String(n%60).padStart(2,'0');
function put(parent,tag,txt='',cls=''){
  const e=document.createElement(tag);
  if (cls) e.className=cls;
  e.textContent=txt; parent.append(e);return e;
}
function block(title){
  const el=put(details,'section','','block');
  if(title) put(el,'div',title,'kicker');
  return el;
}
function line(el,name,value,cls=''){
  const row=put(el,'div','','line '+cls);
  put(row,'span',name);put(row,'b',value);
}
function alertLine(message,ok=false){
  const el=$('notice');el.className=ok?'ok':'';
  el.textContent=message;el.hidden=false;
  clearTimeout(noticeTimer);noticeTimer=setTimeout(()=>el.hidden=true,6000);
}
async function post(route,data={}){
  const result=await fetch('/'+route,{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify(data)});
  if(!result.ok)throw new Error('Request failed');
  return result.json();
}
async function submit(id,stamp){
  if(waiting)return;
  waiting=true;
  try{
    const reply=await post('act',{id,stamp});
    if(!reply.ok)alertLine('Call changed. Check the refreshed board.');
    if(id==='gps' && reply.ok)alertLine('Check your map for the current objective.',true);
  }catch{alertLine('No confirmation. Refresh before trying again.');}
  finally{waiting=false;}
}
function close(){post('close').catch(()=>alertLine('Use F9 and enter nui release to return to the game.'))}
$('exit').onclick=close;
$('refresh').onclick=()=>submit('refresh',state?.stamp);
function crew(s){
  if(!list(s.members).length)return;
  const el=put(details,'div','','crew');
  for(const m of s.members){
    const part=put(el,'div');
    put(part,'em',m.role+(m.me?'  /  You':''));
    put(part,'strong',m.name);
    if(s.phase==='survey')put(part,'em',m.ready?'✓ Ready':'Awaiting approval',m.ready?'ready':'');
  }
}
function slip(r){
  const el=block('Signed slip  /  '+String(r.id).padStart(4,'0')+'  •  Simulated');
  line(el,'Crew fee',cash(r.base));
  line(el,'Rush · '+time(r.seconds),'+'+cash(r.rush));
  line(el,'Crew total',cash(r.total),'total');
  for(const m of list(r.shares)){
    line(el,m.name+'  /  '+m.role,cash(m.amount));
    if(list(m.credits).length)put(el,'p',m.credits.join('  ·  '));
  }
  put(el,'p',r.route+'  ·  Search '+time(r.search)+'  ·  '+r.hints+' hints');
  put(el,'p','Practice only. Wallets and reputation are unchanged.');
}
function clockText(s){
  return time(s.elapsed)+(s.rush?'  /  +$150':'  /  Base fee');
}
function renderDetails(s){
  details.replaceChildren();
  const phase=s.phase;
  $('ticket').classList.toggle('compact',phase!=='board' && phase!=='invite');
  if(phase==='complete' && s.receipt)slip(s.receipt);
  if(phase==='board' || phase==='invite'){
    const b=block('Dispatch  /  Mari');
    put(b,'p','“Two sightings, same model. Check the last two digits before you bring me someone else’s problem.”','strong');
    put(b,'p','Local lot  ·  One shared car  ·  About 5–10 min');
  }
  crew(s);
  if(['board','invite','survey'].includes(phase)){
    const b=block('Terms'+(s.revision?'  /  v'+s.revision:''));
    line(b,'Crew fee', '$1,250');line(b,'Park by 5:00 after pickup','+$150');
    const solo=list(s.members).length===1;
    line(b,solo?'Your simulated share':'Each in a pair',solo?'$1,250 – $1,400':'$625 – $700','total');
    put(b,'p','Equal split. Free cancellation. No damage scoring or real payments.');
    if(phase==='survey'){
      put(b,'p','Pickup '+(s.target?'✓':'—')+'   /   Bay '+(s.bay?'✓':'—')+'   /   Wide turn '+(s.turn?'✓':'optional'));
      put(b,'p','Use a clear lot. Keep 8 m around red open. One person in the car. Stop if it duplicates or someone disconnects.');
    }
  }
  if(phase==='search'||phase==='identified'){
    const b=block('Case file  /  Assigned #'+s.object);
    const pair=put(b,'div','','line');
    put(pair,'span','Order ends in');put(pair,'strong','• 27','plate');
    put(b,'p',s.cleared?'A  /  Painted plane · 72 · Cleared':'A  /  Painted plane · Check the sighting report');
    put(b,'p',phase==='identified'?'B  /  Rear lot · 27 · Confirmed':'B  /  Rear lot · Read the slip beside the car');
    put(b,'p','Use these file digits. The physical paint and plate may differ.');
    if(s.hint)put(b,'p','Mari’s tip · The plane report has the digits reversed.');
    if(phase==='identified')put(b,'p','Left door already dented. Condition unscored. One driver only. Signing starts the five-minute clock.','strong');
  }
  if(s.elapsed!=null){
    const b=block('Unit #'+s.object+'   /   '+(s.route||'Bay 06'));
    line(b,phase==='returned'?'Recorded arrival':'Since pickup',clockText(s));
    if(phase==='returning')put(b,'p','One driver only. Partner can scout on foot. The start of a valid four-second stop counts as arrival.');
  }
  if(s.clear!=null)line(block('Empty & still'),s.together?'Crew nearby':'Everyone on foot within 20 m',s.clear+' / 3 s');
  const call=put(details,'section','',phase==='review'?'warning':'dispatch');
  put(call,'div',captions[phase]||'Dispatch','kicker');
  put(call,'div',s.objective,'strong');
  if(s.last && s.last!==s.objective)put(call,'p',s.last);
  if(phase==='board' && s.receipt)slip(s.receipt);
}
function buttons(s){
  const items=[...list(s.actions)];
  if(s.target||s.bay||s.parked) items.splice(items.findIndex(a=>a.id==='cancel')<0?items.length:items.length-1,0,{id:'gps',label:'Replace my GPS pin'});
  const newKey=JSON.stringify([s.stamp,items]);
  if(menuKey===newKey)return;
  const first=menuKey==='';menuKey=newKey;
  controls.replaceChildren();
  for(const a of items){
    const btn=put(controls,'button',a.label,a.id==='solo'?'solo':a.style);
    btn.type='button';
    btn.onclick=()=>{
      if(a.id==='cancel' && btn.textContent===a.label){
        btn.textContent='Confirm cancellation';clearTimeout(cancelTimer);
        cancelTimer=setTimeout(()=>btn.textContent=a.label,3200);return;
      }
      submit(a.id,s.stamp);
    };
  }
  if(!first && shown && !controls.contains(document.activeElement))$('scroll').scrollTop=0;
}
function render(){
  board.hidden=!shown;
  hud.hidden=shown || !state || ['board','complete'].includes(state.phase);
  if(!state){details.replaceChildren();put(details,'p','Checking the dispatch desk…');return;}
  const s=state;
  if(!hud.hidden){
    hud.replaceChildren();
    const h=put(hud,'div','', 'hudhead');
    put(h,'span','Suncoast  /  001');put(h,'b',s.role||'Crew');
    put(hud,'div',s.objective,'strong');
    if(s.elapsed!=null)put(hud,'p',clockText(s)+(s.route?'  ·  '+s.route:''));
    if(s.hold || s.clear){const bar=put(hud,'progress');bar.max=s.hold?4:3;bar.value=s.hold||s.clear;}
    if(s.last && s.last!==s.objective)put(hud,'p',s.last);
    put(hud,'p','F3  /  Suncoast Recovery');
  }
  if(shown){renderDetails(s);buttons(s);}
}
window.addEventListener('message',({data:m})=>{
  if(!m || typeof m!=='object')return;
  try{
    if(m.type==='close'){shown=false;menuKey='';}
    else if(m.type==='notice'){alertLine(m.line,m.ok);return;}
    else if(m.type==='open'){shown=true;menuKey='';$('scroll').scrollTop=0;$('notice').hidden=true;state=m.data||state;}
    else if(m.type==='state' && m.data)state=m.data;
    else return;
    render();
  }catch{alertLine('Unable to read the board. Close it and use F3 actions.');}
});
function step(d){
  const all=Array.from(controls.querySelectorAll('button')).concat($('refresh'),$('exit'));
  const index=all.indexOf(document.activeElement);
  all[index<0?0:(index+d+all.length)%all.length].focus();
}
window.addEventListener('keydown',e=>{
  if(!shown)return;
  if(e.key==='Escape'){e.preventDefault();close();}
  else if(['ArrowDown','ArrowUp','ArrowLeft','ArrowRight'].includes(e.key)){
    e.preventDefault();step(e.key==='ArrowDown'||e.key==='ArrowRight'?1:-1);
  }
});

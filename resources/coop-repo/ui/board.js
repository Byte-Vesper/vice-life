'use strict';
const $ = s => document.getElementById(s);
const board=$('board'), hud=$('hud'), controls=$('controls'), details=$('details');
const captions={nightdesk:'Street report',address:'Night book',seal:'Release check',approach:'Choose the approach',signal:'Signal post',nightback:'Back to the yard',concierge:'At the concierge desk',roster:'Guest list',exitplan:'Reserve an exit',admitted:'Entry approved',walkback:'On foot only',debrief:'Practice result',radio:'First sighting',relay:'Driver transmission',predict:'Which stop?',watch:'Lookout',parked:'Parking confirmed',board:'Open call',evidence:'Compare both reports',verify:'Dispatch check',standdown:'Leave the car',invite:'Crew invitation',survey:'Review & dispatch',search:'Find the match',favor:'Before the keys change hands',identified:'Pickup inspection',returning:'Return to bay 06',returned:'At the window',clearing:'Stand down',review:'Stop • Review needed',filing:'Filing receipt',complete:'Delivery signed'};
let state, shown=false, menuKey='', noticeTimer, waiting=false;
const orderTitle=n=>n===6?'The Last Key':n===5?'White Glove':n===4?'Last Stop':n===3?'Paid in Full':n===2?'The Lunch Box':'Two of a Kind';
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
  waiting=true;board.classList.toggle('waiting',true);
  try{
    const reply=await post('act',{id,stamp});
    if(!reply.ok)alertLine('Call changed. Check the refreshed board.');
    if(id==='gps' && reply.ok)alertLine('Check your map for the current objective.',true);
  }catch{alertLine('No confirmation. Refresh before trying again.');}
  finally{waiting=false;board.classList.toggle('waiting',false);}
}
function close(){post('close').catch(()=>alertLine('Open the console and enter nui release to return to the game.'))}
$('exit').onclick=close;
$('refresh').onclick=()=>submit(state?.page==='locker'?'desk':'refresh',state?.stamp);
function crew(s){
  if(!list(s.members).length)return;
  const el=put(details,'div','','crew');
  for(const m of s.members){
    const part=put(el,'div');
    put(part,'em',(s.transfer&&m.role==='spotter'?'escort':m.role)+(m.me?'  /  You':''));
    put(part,'strong',m.name);
    if(s.phase==='standdown')put(part,'em',m.ack?'✓ Copied':'Awaiting reply',m.ack?'ready':'');
    if(s.phase==='survey'&&!s.transfer)put(part,'em',m.ready?'✓ Ready':'Awaiting approval',m.ready?'ready':'');
  }
}
function inspection(v){
  const el=block('Ellis’s inspection  /  Driver report');
  const tag=put(el,'div','','fleet-tag');
  put(tag,'span',v.seen?'Plate read':'Assigned plate');put(tag,'strong',v.plate,'plate');
  const pct=n=>Number.isInteger(n)?n+'%':'—';
  line(el,'Body · Pickup → return',pct(v.before)+' → '+pct(v.after));
  if(Number.isInteger(v.windows)&&Number.isInteger(v.doors)){
    line(el,'New damage','Windows '+v.windows+'  ·  Doors '+v.doors);
  }else put(el,'p','Incomplete readings. No damage comparison.');
  if(v.station)line(el,'Company fill',v.station);
  put(el,'p','For reference only. Condition never changes the fee.','fine-print');
}
function slip(r){
  const inquiry=r.order===3;
  const tracking=r.order===4;
  const el=block((r.order===6?'Night return  /  '+r.id:inquiry?'Stand-down  /  '+r.id:r.order===5?'Valet return  /  '+r.id:tracking?'Last Stop  /  '+r.id:'Signed slip  /  '+String(r.id).padStart(4,'0'))+'  •  Simulated');
  put(el,'div',slipTitle(r),'strong');
  if(inquiry){
    put(el,'p','Order '+r.proof.issued+'  ·  Paid '+r.proof.paid+'  ·  '+r.proof.plate);
    put(el,'p','Mari withdrew the order. Vehicle left with the owner.','remember');
  }else{
    if(r.order===6 && r.night){
      put(el,'p',r.night.address+'  ·  Release '+r.night.seal,'remember');
      line(el,'Signal cleared',r.night.via+' → '+r.night.lane);
    }
    if(r.order===5 && r.valet){
      put(el,'p',r.valet.hotel+' · '+r.valet.time+' · '+r.valet.gate+' gate','remember');
      line(el,'Existing scrape · '+r.valet.panel,'$0');
      put(el,'p','Recorded by the valet before pickup. No deduction.');
    }
    if(tracking && r.trail){
      const t=r.trail;
      put(el,'p',t.plate+'  ·  Stop '+t.stop+' / '+t.name+'  ·  '+t.area,'remember');
      put(el,'p',t.rounds===1?'First sighting matched':(t.rounds-1)+' missed or skipped before pickup');
    }
    line(el,'Crew fee',cash(r.base));
    line(el,'Rush · '+time(r.seconds),'+'+cash(r.rush));
  }
  line(el,'Crew total',cash(r.total),'total');
  for(const m of list(r.shares)){
    line(el,m.name+'  /  '+(r.transfer&&m.role==='spotter'?'escort':m.role),cash(m.amount)+(m.rep?'  ·  +'+m.rep+' rep':''));
    if(list(m.credits).length)put(el,'p',m.credits.join('  ·  '));
  }
  if(r.order===5)put(el,'p',(r.route==='Wide'?'Service arch verified':'Courtyard exit')+' · Inspection '+time(r.search));
  else if(!r.transfer && !inquiry && r.order!==6)put(el,'p',r.route+'  ·  Search '+time(r.search)+'  ·  '+r.hints+' hints'+(r.bend?'  ·  Bend stamped':''));
  put(el,'p','Company rep only. No wallet or Online XP changes.');
  if(r.vehicle)inspection(r.vehicle);
}
function keepsake(s){
  if(!s.drawing)return;
  const card=put(details,'section','','memory');
  const illustration=$('drawing').content.cloneNode(true);
  card.append(illustration);
  const note=put(card,'div');
  put(note,'b','“You saved lunch!”');
  put(note,'p','Passed inspection. — Ellis');
  put(note,'small','Filed with slip #'+s.drawing);
}
function standing(s){
  if(!s.badge)return;
  const t=s.badge;
  const box=put(details,'section','','standing');
  line(box,t.rank+'  /  Suncoast',t.points+' rep');
  if(t.goal){
    const bar=put(box,'progress');
    bar.max=t.goal-t.floor;bar.value=t.points-t.floor;
    put(box,'small',(t.goal-t.points)+' to '+t.nextRank+'  ·  '+t.goal+' rep');
  }else put(box,'small','Highest company rank');
}
function witness(s){
  const paper=put(details,'section','','docket');
  put(paper,'div','Mari’s copy  /  Order 003','kicker');
  const row=put(paper,'div','','line');
  put(row,'b','Issued '+s.issued);
  put(row,'strong',s.registration,'plate');
  const stamps=put(details,'div','','checks');
  for(const [title,person,answer] of [['Red · Plate',s.plateBy,s.registration],['Blue · Receipt',s.paymentBy,s.paid]]){
    const check=put(stamps,'div','',person?'done':'');
    put(check,'small',title);
    put(check,'strong',person?'✓ '+answer:'Open');
    if(person)put(check,'small',person);
  }
  if(s.phase==='evidence'){
    const note=block(s.reading==='payment'?'Customer’s envelope':s.reading==='plate'?'Dani’s two sightings':'On foot  /  within 6 m');
    put(note,'p',s.reading==='payment'?'“I paid the rest at the window. The older slip was just a deposit.” Pick the payment after the issue date.':s.reading==='plate'?'“Two cars, same color. Double-check the letters as well as the numbers.” Match the file above.':'Read a report at the matching marker. A pair handles one each. Solo can walk between stops.');
  }
}
function radioCard(parent,s,small=false){
  const t=s.runSheet;
  const box=put(parent,'section','','air'+(small?' mini':''));
  const strip=put(box,'div','','airhead');
  put(strip,'b','DANI  /  '+String(t.round).padStart(2,'0'));
  put(strip,'span',t.area);
  put(strip,'strong',t.plate,'plate');
  if(t.chosen){
    const stop=t.chosen==='A'?t.a:t.b;
    put(box,'div','Stop '+t.chosen+'  /  '+stop,'strong');
    if(s.phase==='watch'){
      line(box,t.distance==null?'Stop on foot':t.distance+' m from red',time(t.remaining));
      const meter=put(box,'progress');meter.max=75;meter.value=t.remaining;
    }else if(s.phase==='parked')put(box,'p','Last report · Occupants out. Waiting for the host.');
    else put(box,'p','Assigned #'+s.object+' · Use the file plate. Leave the car empty until signing.');
    return;
  }
  put(box,'p',t.clue||t.first,'radioQuote');
  if(s.phase==='radio')put(box,'small','Next transmission in '+t.remaining+'s');
  if(t.signA){
    const pair=put(box,'div','','signs');
    for(const [id,name,sign] of [['A',t.a,t.signA],['B',t.b,t.signB]]){
      const stop=put(pair,'div');
      put(stop,'b',id+' / '+name);put(stop,'span',sign);
    }
  }
}
function valetTag(parent,s){
  const panel=put(parent,'div','','souvenir brass');
  panel.append($('valetBadge').content.cloneNode(true));
  const text=put(panel,'div');
  put(text,'div','Ellis’s brass valet tag','kicker');
  put(text,'div','“Every mark accounted for.”','strong');
  put(text,'small','First return '+s.firstValet+' · '+s.valets+' filed');
}
function appointment(parent,s){
  const d=s.valet;
  const card=put(parent,'section','','valetCard');
  const head=put(card,'div','','valetHead');
  put(head,'span',d.hotel);put(head,'b',d.time);
  const part=put(card,'div','','valetLine');
  put(part,'span',d.guest+'  /  Paragon');put(part,'b',d.gate?d.gate+' gate':'Guest copy');
  if(d.extra!=null){
    put(card,'p','Courtyard · Short route with a tight turn.');
    put(card,'p','Service arch · Wider exit, about '+d.extra+' m farther. Pass the arch before returning to blue.');
  }
  if(d.note){
    card.append($('coupePlan').content.cloneNode(true));
    put(card,'div','Valet report  /  Before pickup','kicker');
    put(card,'p',d.note);
  }
  if(d.panel)put(card,'p',d.panel+' · Existing scrape · $0 deduction','waived');
  if(d.route||s.object)put(card,'small',(d.route==='Wide'?'Service arch':'Courtyard')+(s.object?'  /  Assigned #'+s.object:''));
}
function patch(parent,s){
  const panel=put(parent,'div','','souvenir');
  panel.append($('nightPatch').content.cloneNode(true));
  const info=put(panel,'div');
  put(info,'div','Dani’s night shift patch','kicker');
  put(info,'div','“I knew you’d pick up.”','strong');
  put(info,'small','First earned on '+s.firstTrail+' · '+s.trails+' tracked');
}
function keyHook(parent,s){
  const card=put(parent,'section','','hook');
  card.append($('lastKey').content.cloneNode(true));
  const body=put(card,'div');
  put(body,'div','Hook 06  /  '+s.firstKey,'kicker');
  put(body,'strong','“You keep the key.” — Dani');
  put(body,'p','Night jacket · Locker display');
  put(body,'small',s.nights+' night '+(s.nights===1?'return':'returns')+' · Replays unlocked');
}
function nightCard(s){
  const n=s.night;
  const card=put(details,'section','','nightCard');
  const head=put(card,'div','','nightHead');
  const title=put(head,'div');
  put(title,'div','Suncoast   /   06','kicker');
  put(title,'b','Night desk');
  head.append($('nightPier').content.cloneNode(true));
  const timeline=put(card,'div','','nightSteps');
  for(const [i,label] of ['Address','Release','Approach','Signal'].entries()){
    const count=[n.address,n.seal,n.via,n.lane].filter(Boolean).length;
    put(timeline,'span',(i<count?'✓ ':'')+label,i<count?'done':i===count?'current':'');
  }
  if(n.address)line(card,n.address,n.seal?'Seal '+n.seal:'On file');
  if(n.via)line(card,n.via+' approach',n.lane?n.lane+' lane':n.stopped?'At signal':'Leg 1 of 2');
  put(card,'p',n.line);
}
function locker(s){
  const top=block('Crew locker  /  Personal file');
  line(top,'Signed returns',String(s.returns||0),'total');
  line(top,'Confirmed stand-downs',String(s.standdowns||0));
  if(s.firstKey)keyHook(top,s);
  if(s.firstValet)valetTag(top,s);
  if(s.firstTrail)patch(top,s);
  if(s.firstDesk)put(top,'p','Mari’s commendation · Kept the keys with their owner on '+s.firstDesk,'remember');
  if(s.bend)put(top,'p','Dani’s route stamp · Slip #'+s.bend,'remember');
  if(s.bothRoles)put(top,'p','Radio regular · You’ve served as driver and spotter.');
  if(!s.returns)put(top,'p',s.objective);
  standing(s);keepsake(s);
  for(const rec of list(s.history))slip(rec);
}
function checklist(s){
  const b=block('Parent’s note  /  File 46');
  put(b,'p',s.sticker==='rocket'?'“There’s a silver rocket on the lid. She says it gets her to the moon by recess.”':'“Look for a little green turtle. He’s missing a flipper, but he’s still fast.”','strong');
  line(b,'Lunch box',s.box?'✓ Returned':'Waiting');
  if(s.box)put(b,'p','Handed back by '+s.box);
  const sheet=block('Ellis’s original sheet');
  put(sheet,'p','“The left door was dented on Tuesday. The bumper was spotless when I checked it.”','strong');
  line(sheet,'Old damage',s.dent?'✓ Recorded':'Waiting');
  if(s.dent)put(sheet,'p','Logged by '+s.dent);
}
function clockText(s){
  return time(s.elapsed)+(s.rush?'  /  +$150':'  /  Base fee');
}
// Paper balances, approved actions and project state always come from the server.
function caption(parent,title,aside){
  const head=put(parent,'div','','caption');
  put(head,'span',title,'kicker');
  if(aside)put(head,'span',aside,'aside');
  return head;
}
function amount(parent,title,value,accent=''){
  const cell=put(parent,'div','','figure '+accent);
  put(cell,'span',title);put(cell,'b',value);
}
function noteBox(title,text,kind=''){
  const n=put(details,'section','','task-note '+kind);
  if(title)put(n,'strong',title);
  put(n,'span',text);
}
const permitted=(s,id)=>list(s.actions).some(a=>a.id===id);
function ownershipRows(d,voting=false){
  const members=list(d.members);
  const yes=m=>voting?m.voted:m.signed;
  const box=put(details,'section','','signatures');
  caption(box,voting?'Owner votes':d.deed?'Owners':'Proposed owners',members.filter(yes).length+' / '+members.length+(voting?' approved':' signed'));
  for(const m of members){
    const row=put(box,'div','',yes(m)?'person signed':'person');
    const name=put(row,'span',m.name);
    if(m.me)put(name,'small','You');
    put(row,'em',yes(m)?(voting?'✓ Approved':'✓ Signed'):'Pending');
    if(!voting)put(row,'b',cash(m.pledge));
  }
}
function sale(s,d){
  const review=d.step==='offer', members=list(d.members);
  const editing=permitted(s,'yName'),declining=permitted(s,'yVoid');
  const due=d.price-(d.total||0);
  if(review){
    const split=put(details,'section','','funding');
    caption(split,'Purchase price  ·  '+cash(d.price),due===0?'Fully pledged':due>0?cash(due)+' needed':cash(-due)+' over');
    const meter=put(split,'div','','pledges');
    for(const [i,m] of members.entries()){
      if(!m.pledge)continue;
      const segment=put(meter,'span','','segment ink'+i);
      segment.style.width=(100*m.pledge/Math.max(d.price,d.total))+'%';
    }
  }else{
    const title=put(details,'section','','title-sheet');
    caption(title,'Paid in full',cash(d.price));
    put(title,'p','Southside yard, Suncoast name, client list and expansion rights. All existing keys, gear and locker records carry over.');
  }
  ownershipRows(d);
  if(!review){
    line(block('Private account'),'Your paper balance now',cash(d.balance));
    noteBox('Ellis',s.objective.replace(/^Ellis • /,''));
    return;
  }
  if(editing||declining){
    noteBox(editing?'Crew agreement':'Decline for everyone?',s.objective,declining?'caution':'');
    return;
  }
  const wallet=put(details,'section','','private-strip'+(d.after<0?' short':''));
  caption(wallet,'Only you  /  Paper savings','Book '+d.book);
  const math=put(wallet,'div','','figures');
  amount(math,'Available',cash(d.balance));
  amount(math,'Your pledge',cash(d.charge));
  amount(math,d.after<0?'Short by':'Left after signing',cash(Math.abs(d.after)),d.after<0?'deficit':'mint');
  board.classList.toggle('full-crew',members.length>2);
  const me=members.find(m=>m.me);
  const awaiting=members.filter(m=>!m.signed).map(m=>m.name).join(' & ');

  if(d.after<0)noteBox(cash(-d.after)+' short','Lower your pledge or add 24 sample deposits of $250.','caution');
  else if(me?.signed)noteBox('Signed · Waiting for '+awaiting,'You can leave now. Changes clear all signatures.');
  else if(due!==0)noteBox('Set your share',due>0?(members.length===1?'Cover the remaining amount to review the deed.':'Pledge the rest or let a partner cover it.'):'Reduce a pledge to match the purchase price.');
  else noteBox('Review your share','Last signature buys the yard, name, clients and expansion rights. Changes clear signatures.');
  put(details,'p','One vote each, even at $0. Contributions are final. No resale or transfers.','fine-print');
}
function pierOffer(s,q){
  const card=block('Pier Nine   /   '+q.id+'   ·   v'+q.revision);
  line(card,'The Missing Magnet',['New','Known','First call'][q.refs]);
  if(q.stage==='quote'){
    line(card,q.rival+' · Signed delivery',cash(q.rivalFee));
    put(card,'p',q.refs===2?'You win a matching offer.':'White Heron wins a matching offer.');
  }else line(card,'Clerk’s choice',q.winner);
  if(q.fee){
    line(card,q.service,cash(q.fee));
    put(card,'small','Base '+cash(q.base)+(q.fee>q.base?' + $200 delivery':'')+(q.wage?' − $125 wage':''));
    if(q.stage!=='lost')line(card,'Sample share '+cash(q.share)+' each','Yard '+cash(q.margin));
  }else put(card,'p','Stand down · No fees or reference change');
  if(q.stage==='quote'){
    for(const m of list(q.crew))line(card,m.name,m.ready?'Signed':'Review');
  }
  if(q.reader)line(card,'Called the fuel dock',q.reader);
  if(q.slip)put(card,'p','Last signed slip · '+q.slip.id+' · '+q.slip.service+' · '+cash(q.slip.fee)+' · Filed by '+q.slip.by,'remember');
  noteBox(({quote:'Before launch',lost:'Call passed',dock:'Delivery awarded',proof:'Clerk’s copy',filed:'Signed delivery'})[q.stage],s.objective);
  put(details,'p','Paper rehearsal only. No car, pay or till changes.','fine-print');
}
function ownerDesk(s,d){
  const stats=put(details,'section','','account-pair');
  amount(stats,'Yard till · available',cash(d.till-d.held),'mint');
  amount(stats,'Your paper balance',cash(d.balance));
  if(d.held)put(stats,'p',cash(d.held)+' held for Opening Day.','remember');
  if(list(d.built).length)put(details,'p',list(d.built).join('   /   '),'installed');
  if(!d.count){
    noteBox('The keys are yours','Ellis left the bent spoon on hook 01. Take your first order to put money in the till.');
  }else{
    const log=put(details,'section','','statement');
    caption(log,'Recent orders',d.count+' filed');
    for(const r of list(d.slips)){
      const entry=put(log,'div','','entry');
      put(entry,'span',String(r.number).padStart(2,'0'),'serial');
      const desc=put(entry,'div');
      put(desc,'b',r.name);
      put(desc,'small',r.crew+' × '+cash(r.pay)+' pay · '+(r.staff?r.staff+' −'+cash(r.wage):r.service==='crew'?'Crew handoff':'Regular service'));
      const net=put(entry,'div','','net');
      put(net,'strong','+'+cash(r.net));put(net,'small',cash(r.fee)+' fee');
    }
  }
}
function yardProjects(s,d){
  const stats=put(details,'section','','project-stats figures');
  amount(stats,'Yard till',cash(d.till));
  amount(stats,'Reserved',cash(d.held));
  amount(stats,'Available',cash(d.till-d.held),'mint');
  if(d.leg!=null){
    const route=put(details,'section','','supply');
    caption(route,'Opening Day',d.leg+' of 2 complete');
    put(route,'h2',d.project);
    const steps=put(route,'div','','supply-steps');
    put(steps,'div',d.leg?'✓ Sign & keys':'1   Sign & keys',d.leg?'done':'current');
    put(steps,'div','2   Check entrance',d.leg?'current':'');
    put(route,'p',d.detail,'strong');
    const waiting=d.leg===1&&!permitted(s,'yGate1');
    noteBox(waiting?'Waiting for another owner':d.leg?'Choose the safe entrance':'Collect the supplies',
      waiting?'Your delivery is saved. A different owner checks the entrance.':cash(d.cost)+' stays on hold until the entrance is confirmed. Cancel to release it.');
    return;
  }
  if(d.project){
    const info=put(details,'section','','proposal');
    caption(info,'Proposed improvement',cash(d.cost));
    put(info,'h2',d.project);put(info,'p',d.detail);
    line(info,'Available if approved',cash(d.till-d.cost),'total');
    ownershipRows(d,true);
    const voters=list(d.members).filter(m=>!m.voted).map(m=>m.name).join(' & ');
    noteBox(permitted(s,'yVote')?'Your vote is needed':'Waiting for '+voters,'Another proposal clears all votes.');
  }else{
    const box=put(details,'section','','project-list');
    caption(box,'Southside improvements','One vote per owner');
    for(const item of list(d.catalog)){
      const short=item.cost-(d.till-d.held);
      line(box,item.name,item.built?'✓ Open':short>0?cash(short)+' short':cash(item.cost),item.built?'sun-filed':'');
    }
    noteBox('Planning ahead','Select an affordable project to review its benefits and vote. Only the company till pays.');
  }
}
function ownerJob(s,d){
  const report=put(details,'section','','report');
  caption(report,d.client,'Order '+String(d.job).padStart(2,'0'));
  put(report,'h2',d.call);
  put(report,'p',d.request,'strong');
  const check=permitted(s,'yMatch1')||permitted(s,'yProof');
  const pair=d.friend?d.lead+' + '+d.friend:d.lead;
  const inviting=s.actions.some(a=>a.id.startsWith('yHelp_'));
  if(inviting){
    const pay=put(report,'div','','account-pair');
    amount(pay,'Each in a pair',cash(d.pay/2),'mint');amount(pay,'Solo pay',cash(d.pay));
  }else line(report,pair,cash(d.pay/(d.friend?2:1))+(d.friend?' each':' solo'),'total');
  if(d.visitor)put(report,'p','One job only. Your guest pass expires at filing.','remember');
  else if(!d.method)put(report,'p','Yard fee $400 · Extra service +$200 · Helper wage $125.');
  if(d.method){
    const kind=d.method==='hire'?d.staff:d.method==='regular'?'Regular service':'Crew service';
    noteBox(d.checked?'✓ Handoff verified':kind,d.method==='hire'?d.proof:d.method==='regular'?d.regular:'Check the customer’s details against the file.');
  }
  const invite=permitted(s,'yJoin');
  const prompt=invite?'Your invitation':permitted(s,'yPost')?'Ready to file':check?'Your handoff check':permitted(s,'yCrew')?'Choose a service':'Waiting on your crew';
  const text=invite?'Join '+d.lead+' for one job.':d.friend&&!d.joined?'Waiting for '+d.friend+' to accept.':d.checked?'Only '+d.lead+' can file the verified order.':
    d.method?(check?'Read the report and confirm the match.':'Waiting for '+(d.friend||d.lead)+' to check the handoff.'):
    permitted(s,'yCrew')?(d.friend?d.friend+' will verify your choice.':'Invite a partner first, or choose a service to work solo.'):d.lead+' is choosing a service.';
  noteBox(prompt,text);
}
function starlingPanel(s,n){
  const ticket=put(details,'section','','night-ticket');
  put(ticket,'div','Starling Drive-In    /    11:47 PM','kicker');
  put(ticket,'h1','Six Spaces to Midnight');
  if(n.stage!=='choice')put(ticket,'div','01   /   One more space     ·     '+n.id,'night-stub');
  const main=put(details,'section','','block');
  if(n.stage==='ticket'){
    put(main,'p','Pearl Ríos   /   Radio','kicker');
    put(main,'p','“Cream coupe. Row G, space six. Move it to twelve. Three thousand for the pair of you. And leave those nice shirts at home.”','strong');
    put(main,'small','Optional call · Paper only · No vehicle required');
  }else{
    const lot=put(main,'div','','night-lot');
    const place=n.slip?.position||'G11';
    lot.setAttribute('aria-label','Cream coupe at '+place);
    for(let space=6;space<=12;space++){
      const bay=put(lot,'div','G'+space);
      if('G'+space===place){
        const car=put(bay,'i','','night-car');
        car.setAttribute('aria-hidden','true');
      }
    }
    const comparing=n.stage==='choice';
    if(comparing)main.classList.add('night-choice');
    const clues=comparing?put(main,'div','','night-clues'):main;
    if(n.radio){
      const message=put(clues,'div');
      put(message,'small',n.warned?'Radio · Shared':'Radio · Only you','kicker');
      put(message,'p','“'+n.radio+'”','strong');
    }
    if(n.slide){
      const slide=put(clues,'div','','night-slide');
      put(slide,'small',n.pinned?'Booth  /  Shared':'Booth  /  Only you');
      put(slide,'strong',n.slide);
      put(slide,'small','Dated tomorrow');
    }
    if(n.stage==='choice'){
      put(main,'p','G11 · Sol keeps the coupe. Pearl pays $0.');
      put(main,'p','G12 · Auction under Suncoast’s name. $1,500 each.');
    }
  }
  const names={radio:'Radio',booth:'Booth',hold:'Hold',cross:'Move'};
  for(const m of list(n.crew)){
    const role=names[m.role]||'No seat';
    const vote=n.stage==='choice'||n.slip?' · '+(names[m.vote]||'Deciding'):'';
    line(main,m.name+(m.me?' · You':''),role+vote);
  }
  if(n.slip)line(main,'Simulated slip '+n.slip.id,cash(n.slip.each)+' each');
  noteBox(({ticket:'Pink ticket',line:'At the light',choice:'Both owners decide',paused:'Parked for later',filed:'Case filed'})[n.stage],s.objective);
  if(n.stage!=='choice')put(details,'p','Practice only. Wallets, business funds and references stay unchanged.','fine-print');
}

function yardPanel(s){
  const d=s.yard;
  $('ticket').hidden=true;
  $('feeMode').textContent='Paper only';
  $('refresh').textContent='Refresh';
  if(d.starling){starlingPanel(s,d.starling);return;}
  const card=put(details,'div','','yard-sign');
  card.append($('yardKeys').content.cloneNode(true));
  const label=d.visitor?'Guest pass':d.deed?'Deed  /  S–'+d.deed:d.name?'Offer  /  V'+d.terms:'Vega family';
  put(card,'div',label,'kicker');
  put(card,'h1',d.name||'Southside');
  const place={directory:'Family offers',offer:'Purchase agreement',deed:'Signed deed',desk:'Owner’s desk',pier:'Competing offers',projects:'Projects & branches',job:'Service desk',wait:'Office'};
  put(card,'div',(d.name?(d.trial?'Practice':'Chapter')+'  /  ':'')+place[d.step],'sun-sub');
  if(d.step==='directory'){
    const el=block('The family offer  /  '+cash(d.price));
    put(el,'p','“Ellis has the paint ready. Whose name goes on the sign?”','strong');
    if(d.guest){
      line(el,'Guest slip S–'+d.guest.deed+' / '+d.guest.number,cash(d.guest.pay));
      put(el,'p',d.guest.name+' · Personal share only');
    }
    if(s.actions.some(a=>a.id.startsWith('yVisit')||a.id.startsWith('yOpen'))){
      noteBox('Your envelopes','Open a saved offer, pick up a guest call or return to work.');
    }else{
      noteBox('First time here?','Complete Sundays Off in practice at any rank. For the chapter, finish Mari’s Sunday and earn The Last Key as an Elite member.');
    }
    put(details,'p','One to four owners. Practice and chapter books are separate. Your Online wallet stays unchanged.','fine-print');
  }else if(d.step==='offer'||d.step==='deed')sale(s,d);
  else if(d.step==='pier')pierOffer(s,d.pier);
  else if(d.step==='desk')ownerDesk(s,d);
  else if(d.step==='projects')yardProjects(s,d);
  else if(d.step==='job')ownerJob(s,d);
  else noteBox('Southside',s.objective,'caution');
}
function sundayPanel(s){
  const d=s.sunday, step=d.step, members=list(d.crew), entries=list(d.entries);
  const taking=['offer','task','review'].includes(step);
  $('ticket').hidden=true;
  $('feeMode').textContent='Paper only';
  $('refresh').textContent='Refresh';
  const card=put(details,'div','','sunday-mast');
  card.append($('sundayPhone').content.cloneNode(true));
  put(card,'div',d.trial==null?'Southside  /  Counter':d.trial?'Practice  /  Any rank':'Mari’s chapter','kicker');
  put(card,'h1','Sundays Off');
  put(card,'div',taking?'Call 0'+(d.count+1)+'  /  03':'Southside  /  '+(d.closed?'Closed book':step==='project'?'Trial project':'Sunday counter'),'sun-sub');
  if(step==='lobby'){
    const intro=block('A note from Mari');
    put(intro,'p','“Three calls, two seats and a fresh pot of coffee. Can you cover my Sunday?”','strong');
    put(intro,'p','The driving is done. Handle each favor, sign the call and trade seats. Reinvite the same partner to pick up where you left off.');
    put(intro,'p','Practice and chapter books are separate. Neither changes your wallet, rank or ownership.','remember');
  }
  if(members.length){
    const seats=put(details,'div','','crew sun-crew'+(!taking&&step!=='invite'?' compact-seats':''));
    for(const m of members){
      const seat=put(seats,'div');
      if(m.role)put(seat,'em',m.role+(m.me?'  /  You':''));
      put(seat,'strong',m.name+(!m.role&&m.me?' · You':''));
      if(step==='review'||(d.project && step!=='compare'))put(seat,'em',m.signed?'✓ Signed':'Awaiting signature',m.signed?'ready':'');
    }
  }
  if(taking||step==='invite'){
    const call=block(d.result+'  /  '+cash(d.share)+' each');
    put(call,'div',d.client,'strong');
    put(call,'p','“'+d.request+'”');
    if(step==='offer'){
      if(d.count===1 && entries[0]?.choice==='crew')put(call,'p','A bag of warm rolls for '+members.map(m=>m.name).join(' & ')+'. “Thanks for the key!”','remember');
      const help=block(d.job+'  /  '+d.staff);
      put(help,'p',d.promise);
      line(help,'Yard fee '+cash(600)+' less '+cash(125)+' wage','+'+cash(475));
      put(help,'p',d.fallback+'  •  +$400');
      put(help,'p','Handle it together for +$600. Your personal pay stays the same.');
    }
    if(d.method){
      line(call,d.service+(d.wage?'  ·  $600 less $125 wage':''),'+'+cash(d.net)+' yard');
    }
    if(d.note && step!=='offer')put(call,'p',d.note,'sun-note');
    if(d.question && !d.note)put(call,'p','Waiting for the desk note? Ask your partner to radio it.','remember');
    if(step==='review')line(call,'Till after filing',cash(d.till+d.net),'total');
    else line(call,'Filed so far  ·  '+cash(d.each)+' each',cash(d.till)+' yard');
  }else if(step==='compare'){
    const old=entries[d.compare-1];
    const opt=block('What if?  /  '+old.client);
    put(opt,'p','Desk · '+old.desk+'   /   Driver · '+old.driver);
    put(opt,'p',old.service+' · '+cash(old.each)+' each · '+cash(old.gross)+' yard less '+cash(old.wage)+' wage');
    line(opt,'Service  /  Net','Closing till');
    for(const o of list(d.options))line(opt,(o.current?'✓ ':'')+o.name+'  ·  +'+cash(o.net),cash(o.till),o.current?'sun-filed':'');
    put(opt,'p','Your pay stays at '+cash(d.each)+' each. This comparison is read-only.');
  }else if(entries.length){
    const log=block('');
    caption(log,'Call book  /  '+d.count+' of 3',s.actions.some(a=>a.id.startsWith('sunCompare'))?'Select to compare':'');
    for(const [i,e] of entries.entries()){
      const compare=s.actions.find(a=>a.id==='sunCompare'+(i+1));
      if(!compare){line(log,e.client+' · '+e.service,'+'+cash(e.net));continue;}
      const row=pressButton(log,compare,s,'compare-entry','');
      row.setAttribute('aria-label',compare.label+' · '+cash(e.net)+' net');
      put(row,'span',e.client+' · '+e.service);put(row,'b','+'+cash(e.net)+'  ›');
    }
    line(log,'Player pay  ·  '+cash(d.pay)+' crew',cash(d.each)+' each','total');
    line(log,'Net yard fees  ·  '+cash(d.wages)+' wages paid',cash(d.till+(d.closed?d.cost:0)));
    if(d.projectName){
      const project=block(d.closed?'Filed project':'Proposed project');
      line(project,d.projectName,d.cost?'−'+cash(d.cost):'No cost');
      line(project,d.closed?'Closing till':'Till if everyone signs',cash(d.closed?d.till:d.till-d.cost),'total');
      put(project,'p',d.preview||d.detail);
    }else if(step==='project')put(log,'p','Preview a project below. The till changes only after everyone signs.');
  }
  const mine=members.find(m=>m.me);
  const voting=step==='project'&&d.project;
  const message=voting?(mine?.signed?'Waiting for '+members.filter(m=>!m.signed).map(m=>m.name).join(' & ')+'. Changes clear all signatures.':'Review and sign. Changes clear all signatures.'):s.objective;
  put(details,'div',message,step==='reviewStorage'?'warning':'dispatch');
}
function callSheet(s){
  const n=s.order||1,paid=n===3,walk=s.walk;
  const file=put(details,'section','','brief');
  const summaries=[
    'Two identical cars. Compare the last two digits before you take the keys.',
    'Return a child’s lunch box and record the old damage before pickup.',
    'Match the plate and payment date. Ask Mari to withdraw the order.',
    'Relay the sighting, predict the next stop and inspect the parked car.',
    'Match a booking at the hotel. Check the scrape and reserve your exit.',
    'Verify the night address, radio the release code and guide the driver home.'
  ];
  const times=['5–10 min','8–12 min','5–8 min','8–12 min','Hotel desk','10–15 min'];
  caption(file,'Dispatch brief',times[n-1]);
  put(file,'p',summaries[n-1],'strong');
  if(walk){
    put(file,'p','On foot only. No car, fees, slip or rep.','remember');
  }else{
    const pay=put(file,'div','','account-pair');
    amount(pay,'Each in a pair',paid?'$300':'$625 – $700','mint');
    amount(pay,'Crew fee',paid?'$600':'$1,250');
    put(file,'p',paid?'Two stops on foot. No vehicle or rush bonus.':'Park within five minutes for a $150 crew bonus. One driver only.');
  }
  if(s.badge)standing(s);
  if(s.award&&!walk&&!s.locked)put(details,'p','+'+s.award+' rep on completion','award');
  if(s.last)put(details,'p',s.last,'remember');
  if(s.receipt)put(details,'p','Last slip #'+s.receipt.id+' · '+slipTitle(s.receipt)+' · Crew locker','fine-print');
  const partner=s.actions.some(a=>a.id.startsWith('pair_'));
  const title=s.locked?'Host rank required':!s.admin?'Waiting for an invitation':partner?'Choose your crew':'Solo available';
  const next=s.locked||!s.admin||walk?s.objective:partner?'Start on foot.':'Start on foot or refresh when a friend joins.';
  noteBox(title,next);
}
const metresText=n=>n==null?'':n>=1000?(n/1000).toFixed(1)+' km':n+' m';
const slipTitle=r=>r.transfer?'Transfer · '+r.transfer:orderTitle(r.order);
function roadCard(parent,s){
  const d=s.transfer;
  const heading={invite:'Invite',survey:'Pickup',boarding:'Collect',returning:'Deliver',returned:'Handoff',review:'Stop · Review',clearing:'Cancelled',filing:'Filing'};
  const step=s.work?'Roadside help':s.roadside?'Out of fuel':s.fuelStop?'Fuel stop · 1/2':s.phase==='returning'&&d.service?'Deliver · 2/2':heading[s.phase]||'Transfer';
  const h=put(parent,'div','','hudhead');
  put(h,'span','Suncoast  /  '+step);
  put(h,'b',s.role==='spotter'?'Escort':'Driver');
  const target=put(parent,'div','','road-target');
  const pickup=['survey','boarding','invite'].includes(s.phase);
  put(target,'strong',pickup?'Dominator'+(s.object?' #'+s.object:''):s.fuelStop?d.service.name:d.name);
  if(s.distance!=null)put(target,'b',metresText(s.distance));
  if(s.vehicle){
    const tag=put(parent,'div','','fleet-tag');
    put(tag,'strong',s.vehicle.plate,'plate');
    if(s.fuelStop)put(tag,'span','Then '+d.name);
    else if(s.vehicle.before!=null)put(tag,'span','Pickup '+s.vehicle.before+'%'+(s.vehicle.after!=null?'  →  '+s.vehicle.after+'%':''));
    else if(s.phase==='boarding')put(tag,'span','Assigned plate');
    if(Number.isInteger(s.vehicle.tank))put(tag,'b','Fuel '+s.vehicle.tank+'%','gauge');
  }
  put(parent,'p',s.objective,'road-cue');
  if(s.duration){ // Only show progress while all required checks pass.
    const bar=put(parent,'progress');bar.max=s.duration;bar.value=s.hold||0;
    put(parent,'p',(s.work?'Service':s.fuelStop?'At the pump':s.phase==='returned'?'Handoff':'Parking')+' · '+Math.max(0,s.duration-(s.hold||0))+'s');
  }
  if(parent===hud&&s.roadside&&!s.work)put(parent,'p','Face the car for roadside help','remember');
  if(parent===hud&&s.phase==='survey'&&s.lead)put(parent,'p','Face red from 8–10 m  ·  Place Dominator','remember');
  if(parent===hud&&s.phase==='invite'&&!s.lead)put(parent,'p','Face the driver  ·  Join as escort','remember');
  if(s.elapsed!=null){
    put(parent,'p',(s.phase==='returned'?'Parked at '+time(s.elapsed):s.elapsed<=300?'Rush bonus · '+time(300-s.elapsed)+' left':'Base fee · No time limit')+'  ·  #'+s.object,'road-time');
  }
}
function transferSheet(s){
  const d=s.transfer,home=s.phase==='board';
  $('order').textContent=d.roadside?'Roadside call':'Vehicle transfer';
  $('tier').textContent='1–2 crew';
  $('title').textContent=d.name;
  $('vehicle').textContent='Dominator  ·  '+(d.service?metresText(d.service.first+d.service.remaining)+' via fuel stop':metresText(d.metres)+' direct');
  if(!home)crew(s);
  if(home||s.phase==='invite'){
    const brief=put(details,'section','','brief');
    caption(brief,d.service?'Via '+d.service.name:'Door to door','Automatic handoff');
    if(d.roadside)put(brief,'p','Empty tank. Both stand by the hood. The escort supplies fuel before the driver sets off. Solo drivers handle both jobs.','remember');
    if(d.service)put(brief,'p','Start with a quarter tank. Park at the first pin and tap the horn when prompted. Company fuel is included.','remember');
    put(brief,'p',d.service?'At the second pin, park for 4 seconds and get out.':'Drive to the pin, park for 4 seconds and get out.','strong');
    put(brief,'p','One driver in the Dominator. The escort follows in a separate car and meets you at the drop.');
    const pay=put(brief,'div','','account-pair');
    amount(pay,'Each in a pair','$625 – $700','mint');
    amount(pay,'Solo','$1,250 – $1,400');
    put(brief,'p','Park within 5 minutes for the rush bonus. +'+s.award+' Suncoast rep.');
    const note=block(home?'Start in an empty space':'Crew invitation');
    put(note,'p',s.objective,'strong');
    if(home)put(note,'p','Both start on foot. Park the escort’s car clear of the pickup.');
  }else roadCard(block(),s);
}
function renderDetails(s){
  details.replaceChildren();
  if(s.yard){yardPanel(s);return;}
  if(s.sunday){sundayPanel(s);return;}
  const phase=s.phase;
  $('ticket').classList.toggle('compact',phase!=='board' && phase!=='invite');
  const second=s.order===2,third=s.order===3,fourth=s.order===4,fifth=s.order===5,sixth=s.order===6;
  $('feeMode').textContent=(sixth||fifth)&&s.walk&&phase!=='complete'&&s.page!=='locker'?'WALK-THROUGH':'SIMULATED FEES';
  $('tier').textContent=(sixth?'Elite':fifth?'Professional':fourth?'Specialist':third?'Contractor':'Rookie')+'  /  1–2 crew';
  $('vehicle').textContent=sixth?'Night desk · Tempesta':fifth?'Valet · Paragon':fourth?'Radio watch · Two stops':third?'Customer dispute · On foot':'Vapid Dominator';
  const inLocker=s.page==='locker';
  $('refresh').textContent=inLocker?'Back to dispatch':'Refresh';
  $('ticket').hidden=inLocker;
  if(inLocker){locker(s);return;}
  $('order').textContent='Order 00'+(s.order||1);
  $('title').textContent=orderTitle(s.order);
  if(s.transfer){transferSheet(s);return;}
  if(phase==='complete'&&s.receipt?.transfer){
    $('title').textContent=s.receipt.transfer;$('order').textContent='Vehicle delivered';
    standing(s);slip(s.receipt);return;
  }
  if(onDesk(s)){callSheet(s);return;}
  if(phase==='board'||phase==='complete')standing(s);
  if(phase==='complete' && s.receipt){
    slip(s.receipt);
    if(s.receipt.favor)keepsake(s);
    if(s.receipt.order===6 && s.firstKey===s.receipt.id)keyHook(details,s);
    if(s.receipt.order===5 && s.firstValet===s.receipt.id)valetTag(details,s);
    if(s.receipt.order===4&&s.firstTrail===s.receipt.id)patch(details,s);
  }
  if(sixth && (phase==='board'||phase==='invite')){
    const b=block('Dani’s last shift  /  10–15 min');
    put(b,'p','“Two addresses, one signed release. I need someone I can trust on the desk tonight.”','strong');
    put(b,'p',s.walk?'Walk the sequence together. No car, slip, key, fees or rep.':'One Tempesta · One driver · The spotter opens the route in two stages.');
    put(b,'p','Full shift · Elite host at 7,500 rep. Guests can join at any rank.','remember');
  }else if(fifth && (phase==='board'||phase==='invite')){
    const b=block('White Glove  /  Ellis');
    put(b,'p','“They booked two cars under one name. Get the right gate and check the scrape before you sign.”','strong');
    put(b,'p',s.walk?'On-foot walk-through. Practise the booking, route and inspection. No car, slip, fees or rep.':'Staffed gate · Paragon · Ask the spotter to reserve your exit. One driver only.');
    put(b,'p','Full recovery · Professional host at 3,500 rep. Partners can join at any rank.','remember');
  }else if(fourth && (phase==='board'||phase==='invite')){
    const b=block('Night shift  /  Dani');
    put(b,'p','“Lost them at the lights. I can call out what I see. Can you tell me where they’ll stop?”','strong');
    put(b,'p','Two parking spaces and a return bay · About 8–12 min');
    put(b,'p','Timed radio reports. Driver relays the clue, spotter pins a stop. A miss gives a new lead. Only the parked car appears.');
    if(s.locked)put(b,'p','Specialist · 1,500 rep to host. Join a Specialist at any rank.','remember');
  }else if(third && (phase==='board'||phase==='invite')){
    const b=block('Dispatch  /  Mari');
    put(b,'p','“They say they paid it off last week. Check the dates and the plate before anybody takes their keys.”','strong');
    put(b,'p','Local lot  ·  2 stops on foot  ·  About 5–8 min');
    if(s.locked)put(b,'p','Locked · Contractor at 500 rep. You can join a qualified host as a Rookie.','remember');
  }else if(phase==='board' || phase==='invite'){
    const b=block('Dispatch  /  Mari');
    put(b,'p',second?'“A parent’s waiting by the car. Find the right lunch box and check the old damage before you take the keys.”':'“Two sightings, same model. Check the last two digits before you bring me someone else’s problem.”','strong');
    put(b,'p',second?'Local lot  ·  Family favor  ·  About 8–12 min':'Local lot  ·  Plate check  ·  About 5–10 min');
    if(second)put(b,'p','Finish both checks on foot. The five minutes start when you sign.');
    if(s.drawing)put(b,'p','Mari kept the drawing from slip #'+s.drawing+' in your locker.','remember');
  }
  crew(s);
  if(['board','invite','survey'].includes(phase)){
    const b=block('Terms'+(s.revision?'  /  v'+s.revision:''));
    const solo=list(s.members).length===1;
    if((sixth||fifth)&&s.walk){
      put(b,'p','Practice only · Both stay on foot. No records change.');
    }else if(third){
      line(b,'Verified callout','$600');
      line(b,solo?'Solo':'Each in a pair',solo?'$600':'$300','total');
      put(b,'p','Simulated fee. No rush. Cancel for free. No car spawns.');
      if(phase==='survey')put(b,'p','Red report '+(s.target?'✓':'—')+'  /  Blue window '+(s.bay?'✓':'—')+'  ·  15–80 m apart');
    }else{
    line(b,'Crew fee', '$1,250');line(b,'Park by 5:00 after pickup','+$150');
    line(b,solo?'Your simulated share':'Each in a pair',solo?'$1,250 – $1,400':'$625 – $700','total');
    put(b,'p','Equal split. Free cancellation. No damage scoring or real payments.');
    if(phase==='survey'){
      if(sixth){
        put(b,'p','Only the driver enters the Tempesta. The spotter stays at the blue desk.');
      }else if(fifth){
        put(b,'p','Place the Paragon only when the pickup is clear. The driver signs after inspecting the empty car.');
      }else if(fourth){
        put(b,'p','Stop A '+(s.target?'✓':'—')+'  /  Blue bay '+(s.bay?'✓':'—')+'  /  Stop B '+(s.alternate?'✓':'—'));
        put(b,'p','Each stop 15–80 m from blue. Allow 20–90 m between stops. Keep both parking spaces clear.','remember');
      }else put(b,'p','Pickup '+(s.target?'✓':'—')+'   /   Bay '+(s.bay?'✓':'—')+'   /   Wide turn '+(s.turn?'✓':'optional'));
      put(b,'p','Use a clear lot. Keep 8 m around red open. One person in the car. Stop if it duplicates or someone disconnects.');
    }
    }
    if(sixth && phase==='survey'){
      put(b,'p','Red pickup '+(s.target?'✓':'—')+'  /  Blue desk '+(s.bay?'✓':'—')+'  /  Signal post '+(s.turn?'✓':'—'));
      put(b,'p','Red and blue 15–80 m apart. Stand 12–150 m from each for the signal. Add at least 15 m to the route.','remember');
    }
    if(sixth && !s.walk && s.award===0)put(b,'p','Elite commendation · Locker key and jacket on your first return.','remember');
    if(fifth && phase==='survey'){
      put(b,'p','Pickup '+(s.target?'✓':'—')+'  /  Blue desk '+(s.bay?'✓':'—')+'  /  Service arch '+(s.turn?'✓':'—'));
      put(b,'p','Red and blue 15–80 m apart. Mark the arch 12–150 m from both, adding at least 15 m to the direct trip.','remember');
    }
    if(s.award && !s.walk && !s.locked)put(b,'p','Your Suncoast rep on completion  +'+s.award,'remember');
  }
  if(['evidence','verify','standdown'].includes(phase))witness(s);
  if(s.night)nightCard(s);
  if(s.valet)appointment(details,s);
  if(s.runSheet)radioCard(details,s);
  if(phase==='favor')checklist(s);
  if(second && (phase==='search'||phase==='identified')){
    const b=block('Family pickup  /  Assigned #'+s.object);
    line(b,'Assigned plate',s.vehicle?.plate||'• 46');
    put(b,'p',phase==='identified'?'Box returned. Left door dent on file. Sign beside the empty car when you’re ready.':'Look for plate ending 46. Keep the car empty.','strong');
  }
  if(s.sighting){
    const paper=put(details,'section','','docket');
    put(paper,'div','Airport overflow  /  #'+s.object,'kicker');
    const file=put(paper,'div','','line');
    put(file,'b','Mari’s file · Dominator');
    put(file,'strong',s.vehicle?.plate||'Ends in 27','plate');
    const cards=put(details,'div','','checks');
    for(const [place,digits,result] of [['Painted plane','72',s.cleared?'Cleared':''],['Rear lot','27',s.pinned?'Called by '+s.sighting.caller:s.sighting.reported?'Driver on site':'']]){
      const card=put(cards,'div','',result?'done':'');
      put(card,'small',place);
      put(card,'strong','• '+digits);
      if(result)put(card,'small',result);
    }
  }else if(s.order===1 && (phase==='search'||phase==='identified')){
    const b=block('Case file  /  Assigned #'+s.object);
    const pair=put(b,'div','','line');
    put(pair,'span',s.vehicle?'Assigned plate':'Order ends in');put(pair,'strong',s.vehicle?.plate||'• 27','plate');
    if(s.cleared)put(b,'p','A  /  Painted plane · 72 · Cleared');
    else if(phase==='search')put(b,'p',s.sighting&&(s.role==='spotter'||s.sighting.solo)?'A  /  Painted plane · Plate ends 72':'A  /  Painted plane · Check the sighting report');
    put(b,'p',phase==='identified'?'B  /  Rear lot · 27 · Confirmed':'B  /  Rear lot · Read the slip beside the car');
    put(b,'p','Look for 27 on the car. Use the file if the plate is unreadable.');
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
  put(call,'div',sixth && phase==='search'?'Assigned vehicle':fifth && phase==='search'?'Inspect the panel':phase==='complete' && third?'Stand-down filed':captions[phase]||'Dispatch','kicker');
  put(call,'div',s.objective,'strong');
  if(s.last && s.last!==s.objective)put(call,'p',s.last);
  if(phase==='board' && s.receipt)put(call,'p','Last slip #'+s.receipt.id+' · '+slipTitle(s.receipt)+' · See crew locker');
}
const routes=$('routes'),cases=$('cases'),backlinks=$('backlinks');
const actionAreas=[routes,cases,controls,backlinks];
const choices={other:1,second:2,third:3,fourth:4,fifth:5,sixth:6};
const retries={switch:'Change call & clear approvals',propose2:'Change call & clear approvals',propose3:'Change call & clear approvals',
  propose4:'Change call & clear approvals',reroute:'Confirm new sighting',cancel:'Confirm cancellation',
  yCancel:'Cancel job without pay?',yStopPlan:'Confirm project cancellation',sunPause:'Leave and discard unsigned work?'};
const onDesk=s=>s?.phase==='board'&&!s.page&&!s.yard&&!s.sunday&&permitted(s,'yard');
const areaButtons=()=>[routes,cases,details,controls,backlinks].flatMap(area=>area.hidden||(!cases.hidden&&(area===controls||area===details))?[]:Array.from(area.querySelectorAll('button')));
function switchPage(s){
  const v=s.yard||s.sunday;
  return [s.phase,s.page,s.order,s.transfer?.name,s.number,v?.step,v?.book,v?.job,v?.method,v?.client,v?.leg,
    v?.starling?.stage,v?.starling?.id,v?.pier?.stage,v?.pier?.id,permitted(s,'yName'),permitted(s,'yVoid'),v?.project,v?.compare].join('|');
}
function pressButton(area,a,s,style,label){
  const displayed=label??(s.yard||s.sunday?a.label.replace(/\$(\d{4,})(?![\d,])/g,(_,n)=>cash(n)):a.label);
  const btn=put(area,'button',displayed,style||a.style);
  btn.actionKey=a.id;btn.type='button';
  let timer,armed=false;
  btn.onclick=()=>{
    if(!shown||s.stamp!==state?.stamp||waiting)return;
    if(a.id==='keepPin'){close();return;}
    const confirm=s.sunday?.step==='invite'?null:retries[a.id];
    if(confirm&&!armed){
      armed=true;btn.textContent=confirm;btn.classList.toggle('armed',true);
      timer=setTimeout(()=>{btn.textContent=displayed;btn.classList.toggle('armed',false);armed=false;},3800);
      return;
    }
    clearTimeout(timer);armed=false;btn.classList.toggle('armed',false);btn.textContent=displayed;
    submit(a.id,s.stamp);
  };
  return btn;
}
function dispatchMenu(s,items){
  const byId=id=>items.find(a=>a.id===id);
  if(s.transfer){
    if(byId('roadside'))pressButton(routes,byId('roadside'),s,'road-start fuel-choice',byId('roadside').label);
    if(byId('fuel'))pressButton(routes,byId('fuel'),s,'road-start fuel-choice',byId('fuel').label);
    if(byId('story'))pressButton(routes,byId('story'),s,'shortcut','← Story calls');
    pressButton(routes,byId('locker'),s,'shortcut','Locker');
    return items.filter(a=>a.id==='solo'||a.id.startsWith('pair_'));
  }
  if(byId('drive'))pressButton(routes,byId('drive'),s,'road-start','Drive a transfer  →');
  const orders=items.filter(a=>choices[a.id]);
  if(orders.length){
    const picker=put(routes,'button','Calls ▾','picker');
    picker.type='button';picker.actionKey='picker';
    picker.setAttribute('aria-controls','cases');picker.setAttribute('aria-expanded','false');
    picker.onclick=()=>{
      cases.hidden=!cases.hidden;
      board.classList.toggle('choosing',!cases.hidden);
      picker.textContent=cases.hidden?'Calls ▾':'Calls ▴';
      picker.setAttribute('aria-expanded',String(!cases.hidden));
      if(!cases.hidden)cases.querySelector('button')?.focus({preventScroll:true});
      $('scroll').scrollTop=0;
    };
    const number=a=>a.id==='other'&&s.order===1?2:choices[a.id];
    for(const a of orders.sort((a,b)=>number(a)-number(b))){
      const n=number(a),caption=a.label.split(' · ')[1];
      const mode=caption&&caption!==orderTitle(n)?'  ·  '+caption:'';
      pressButton(cases,a,s,'case-choice','00'+n+'   '+orderTitle(n)+mode);
    }
  }
  for(const [id,label] of [['sunday','Sundays Off'],['yard','Southside'],['locker','Locker']]){
    if(byId(id))pressButton(routes,byId(id),s,'shortcut',label);
  }
  return items.filter(a=>!choices[a.id]&&!['drive','sunday','yard','locker'].includes(a.id));
}
function addGroup(title,items,s,kind=''){
  if(!items.length)return;
  const area=put(controls,'div','','action-group '+kind+(items.length%2?' odd':''));
  if(title)put(area,'div',title,'group-title');
  for(const a of items)pressButton(area,a,s,kind==='danger-zone'?'quiet-danger':kind==='utilities'?'quiet':a.style);
}
function officeButtons(s,items){
  const rows=[...items];
  function take(fn){const sel=rows.filter(fn);for(const a of sel)rows.splice(rows.indexOf(a),1);return sel;}
  const exit=take(a=>['yExit','yList','sunExit','sunLobby','sunReturn','yHome'].includes(a.id));
  const leaving=take(a=>['yCancel','yStopPlan','yDecline','yVoid','sunPause'].includes(a.id));
  const aux=take(a=>['yRoster','yRetract','sunSwap','sunBack','sunMode'].includes(a.id));
  if(s.yard?.starling?.stage==='choice'){
    const votes=take(a=>a.id==='yHold'||a.id==='yCross');
    if(votes.length){
      const pair=put(controls,'div','','action-group night-votes');
      for(const id of ['yHold','yCross']){
        const vote=votes.find(a=>a.id===id);
        if(vote)pressButton(pair,vote,s,'normal');
        else put(pair,'span',id==='yHold'?'Your call · Hold':'Your call · Move','night-picked');
      }
    }
  }
  const payOrder=['yLess','yMore','yZero','yHalf','yRest'];
  const edits=take(a=>payOrder.includes(a.id)).sort((a,b)=>payOrder.indexOf(a.id)-payOrder.indexOf(b.id));
  const invites=take(a=>a.id.startsWith('yHelp_'));
  // Each clickable receipt row performs its own server-authorized comparison.
  take(a=>a.id.startsWith('sunCompare')&&list(s.sunday?.entries)[Number(a.id.slice(10))-1]);
  const main=take(a=>a.style==='primary');
  addGroup('',edits,s,'pledge-actions');
  addGroup('',invites,s,'invitations');
  addGroup(s.yard?.step==='desk'?'Take an order':invites.length?'Or work solo':'',main,s,'headline');
  addGroup('',rows,s,'options');
  addGroup('',aux,s,'utilities');
  addGroup('',leaving,s,'danger-zone');
  for(const a of exit)pressButton(backlinks,a,s,'link',a.id==='yExit'||a.id==='sunExit'?'← Dispatch':a.label);
  backlinks.hidden=!exit.length;
}
let lastPage='',resumeSelection;
function buttons(s,prior){
  let items=[...list(s.actions)];
  if(onDesk(s))controls.classList.toggle('pair-actions',items.filter(a=>a.id.startsWith('pair_')).length===1&&permitted(s,'solo'));
  if(s.phase==='board'&&!s.page)items.sort((a,b)=>Number(b.style==='primary')-Number(a.style==='primary'));
  if(s.phase==='survey'&&s.order>=4)items.sort((a,b)=>Number(b.style==='primary')-Number(a.style==='primary'));
  const cancelIndex=items.findIndex(a=>a.id==='cancel');
  if((!s.transfer||s.bay)&&(s.target||s.bay||s.parked||s.turn)&&!['radio','relay','predict'].includes(s.phase))items.splice(cancelIndex<0?items.length:cancelIndex,0,{id:'gps',label:'Use work GPS'},...(s.keptPin?[{id:'keepPin',label:'Keep my pin'}]:[]));
  const page=switchPage(s);
  const newKey=JSON.stringify([s.stamp,page,items]);
  if(menuKey===newKey){
    if(prior.focused&&prior.focused!==document.activeElement?.actionKey)
      areaButtons().find(b=>b.actionKey===prior.focused)?.focus({preventScroll:true});
    $('scroll').scrollTop=prior.top;
    return;
  }
  // A save briefly replaces the whole sheet. Restore only controls that still
  // belong to the same screen, and never carry a confirmation across stamps.
  const transient=s.yard?.step==='wait'||s.sunday?.step==='saving';
  if(transient&&!resumeSelection&&menuKey)resumeSelection=prior;
  if(!transient&&resumeSelection){prior=resumeSelection;resumeSelection=null;}
  const same=menuKey!==''&&page===prior.page,keepOpen=same&&!cases.hidden;
  const {focused,top}=prior;
  menuKey=newKey;lastPage=page;
  const scroll=$('scroll');
  if(s.yard?.starling){
    if(controls.parentElement===scroll)scroll.after(controls);
  }else if(controls.parentElement!==scroll)scroll.append(controls);
  for(const area of actionAreas)area.replaceChildren();
  routes.hidden=!onDesk(s);cases.hidden=backlinks.hidden=true;board.classList.toggle('choosing',false);
  if(onDesk(s))items=dispatchMenu(s,items);
  if(s.sunday||s.yard)officeButtons(s,items);
  else for(const a of items)pressButton(controls,a,s,a.id==='solo'?'solo':a.style);
  if(keepOpen&&onDesk(s))routes.querySelector('button.picker')?.click();
  const next=same&&focused&&areaButtons().find(b=>b.actionKey===focused);
  if(next)next.focus({preventScroll:true});
  $('scroll').scrollTop=same?top:0;
}
const evidence=$('evidence'),suggest=$('suggest'),putAway=$('put-away');
let viewing=null;
const choice=$('directions'),keep=$('keep'),work=$('work'),file=$('file');
let offeredRoute=null;
function directionsFor(s){
  if(!s?.sighting?.caller||s.phase!=='search'||s.role!=='driver'||!s.pinned||!s.keptPin||s.sighting.solo)return false;
  return s.stamp!==offeredRoute;
}
function showDirections(s){
  offeredRoute=s.stamp;viewing={route:true,stamp:s.stamp};
  choice.hidden=false;board.hidden=true;hud.hidden=true;work.disabled=false;keep.focus();
}
keep.onclick=close;
file.onclick=()=>{endView();shown=true;menuKey='';render();$('exit').focus();};
work.onclick=async()=>{
  if(!viewing?.route||work.disabled)return;
  work.disabled=true;
  const ref=viewing;
  try{
    const reply=await post('act',{id:'gps',stamp:ref.stamp});
    if(viewing===ref){if(reply.ok)close();else file.click();}
  }catch{if(viewing===ref)file.click();}
};
function endView(){
  viewing=null;evidence.hidden=true;choice.hidden=true;
}
function showReport(m){
  // The painted-plane report is a file, never a claimed live plate read.
  viewing=m;
  board.hidden=true;hud.hidden=true;evidence.hidden=false;
  $('live-plate').textContent=m.car?(m.reading?'Car beside you · '+m.reading:'Current plate unreadable'):'';
  $('comparison').textContent='Plane sighting ruled out. Try the back row.';
  suggest.disabled=false;putAway.focus();
}
putAway.onclick=close;
suggest.onclick=async()=>{
  if(!viewing||suggest.disabled)return;
  const ref=viewing;
  suggest.disabled=true;
  try{
    const reply=await post('act',{id:'pin',stamp:ref.stamp});
    if(!reply.ok&&viewing===ref)$('comparison').textContent='The call changed. Put this report away.';
  }catch{
    if(viewing===ref)$('comparison').textContent='No confirmation. Check dispatch before retrying.';
  }
};
function reportKey(e){
  if(e.key==='Escape'){e.preventDefault();close();}
  else if(['ArrowDown','ArrowUp','ArrowLeft','ArrowRight','Tab'].includes(e.key)){
    e.preventDefault();
    const options=(viewing.route?[keep,work,file]:[putAway,suggest]).filter(el=>!el.disabled);
    const backward=e.shiftKey||e.key==='ArrowUp'||e.key==='ArrowLeft';
    options[(options.indexOf(document.activeElement)+(backward?-1:1)+options.length)%options.length].focus();
  }
}
// Use the current private snapshot. Opening the file is always a local choice.
// Use the server's per-player instruction. Only the clue needed in this
// phase travels with it. Comparisons and confirmations stay in the file.
function jobCue(s){
  const t=s.runSheet;
  const safe=['review','clearing','filing'].includes(s.phase);
  let task=s.objective?.replace(/^(Driver|Spotter)\s*[•·]\s*/i,'');
  let fact='';
  if(safe)task=task||fieldCue(s);
  else if(s.phase==='favor'){
    fact=s.box?'Box returned':s.dent?'Dent recorded':'Lunch box';
    if(!task)task=s.box?'Log the old damage':s.dent?'Return the box':'Read the two notes beside the car';
  }else if(s.phase==='evidence')fact=[s.registration,s.issued,s.plateBy?'Red checked':'',s.paymentBy?'Blue checked':''].filter(Boolean).join(' · ');
  else if(t&&s.phase==='watch'&&t.chosen)fact=[t.chosen==='A'?t.a:t.b,t.distance!=null?t.distance+' m':'',t.remaining!=null?time(t.remaining):''].filter(Boolean).join(' · ');
  else if(t&&['predict','radio','relay'].includes(s.phase))fact=t.clue||t.first;
  else if(s.valet&&['search','concierge','roster','exitplan'].includes(s.phase)){
    const v=s.valet;fact=[v.hotel,v.time,s.phase==='search'?v.note:v.guest].filter(Boolean).join(' · ');
  }else if(s.night&&['nightdesk','address','seal','approach','signal','nightback'].includes(s.phase))fact=s.night.line;
  else if(s.phase==='returning'&&s.hold>0)fact='Parked · '+Math.max(0,4-s.hold)+'s left';
  else if(s.phase==='returning'&&s.rush&&s.elapsed!=null)fact='Rush · '+time(Math.max(0,300-s.elapsed));
  else if(s.phase==='returned'&&s.together&&s.clear<3)fact='Stay clear · '+Math.max(0,3-s.clear)+'s left';
  if(!task&&!fact)return false;
  hud.classList.toggle('road-trip',false);hud.classList.toggle('single-cue',true);
  const role=s.role==='driver'?'Driver':s.role==='spotter'?'Spotter':s.role;
  const head=['00'+s.order,s.walk?'On foot only':'',role,s.keptPin?'Personal pin':''].filter(Boolean);
  put(hud,'span',head.join(' · '),'cue-name');
  if(task)put(hud,'strong',task,'cue-action');
  if(fact&&fact!==task)put(hud,'span',fact,'clue');
  return true;
}
function fieldCue(s){
  const spot=s.role==='spotter',solo=s.sighting?.solo,reported=s.sighting?.reported;
  const offers=id=>list(s.actions).some(a=>a.id===id);
  const target=(verb,text)=>s.inReach===verb && offers(verb) && s.keyHint?s.keyHint+' · '+text:text;
  if(s.phase==='review'||s.phase==='clearing')return s.objective;
  if(s.phase==='filing')return 'Filing slip · Wait for confirmation';
  if(s.phase==='search'&&s.sighting){
    if(s.pinned)return spot&&!solo?'Back row suggested · Meet at red':target('inspect',s.sighting.caller&&!s.inReach?'Back row suggested · Head to red':'Check the car at red');
    if(reported)return spot?target('pin','Plate received · Confirm at blue'):'Plate sent · Stay beside the car';
    if(s.inReach==='comparePlate')return 'Check plate';
    if(spot&&!solo)return s.cleared?target('pin','Plane cleared · Call the rear lot'):'Check the report at blue';
    if(solo)return target('inspect','Match the car at red');
    return target('radioPlate','Radio the plate at red on foot');
  }
  if(s.phase==='identified')return spot?'Match confirmed · Meet at blue':target('pickup','Check the dent and sign at the car');
  if(s.phase==='returning'){
    if(/wrong car/i.test(s.objective||''))return s.objective;
    if(spot)return offers('intakedesk')?target('intakedesk','Check in on foot at blue'):'Checked in · Wait at blue';
    if(s.hold>0)return 'Stay parked at blue · '+Math.max(0,4-s.hold)+'s';
    return s.turn?'Follow the bend to blue':'Drive alone · Park at blue for 4s';
  }
  if(s.phase==='returned'){
    if(!s.together)return s.nearby?'Wait for your partner by the car':'Step out and stay near the car';
    if(s.clear>=3)return offers('release')?'Release the empty car':'Crew clear · Wait for the host';
    return 'Stay by the empty car · '+Math.max(0,3-(s.clear||0))+'s';
  }
  return s.objective;
}
function compactCue(s){
  // Rich contact sheets, history and further instructions stay in the board.
  const transit=s.transfer;
  let name=transit?'Transfer':s.role==='spotter'?'Spotter':'Driver';
  let action=s.objective;
  if(transit){
    const where=s.fuelStop?transit.service?.name:transit.name;
    if(s.work)name='Roadside help'+(Number.isInteger(s.vehicle?.tank)?' · Fuel '+s.vehicle.tank+'%':'');
    else if(s.phase==='returned')name='Handoff';
    else if(s.phase==='returning')name=(s.fuelStop?'Fuel stop · ':'')+where+(s.distance!=null?' · '+metresText(s.distance):'');
    else if(s.phase==='boarding')name='Pickup'+(s.vehicle?.plate?' · '+s.vehicle.plate:'');
    if(s.duration)action+=' · '+(s.work?'Service · ':'')+Math.max(0,s.duration-(s.hold||0))+'s';
    else if(s.phase==='returning'&&s.elapsed!=null&&s.elapsed<=300)action+=' · Rush '+time(300-s.elapsed);
  }else{
    action=fieldCue(s);
    if(s.phase==='returning'&&s.elapsed!=null&&s.rush)name+=' · Rush '+time(Math.max(0,300-s.elapsed));
  }
  if(s.keptPin)name+=' · Personal pin';
  if(!action){hud.hidden=true;return;}
  const plate=s.inReach==='comparePlate'&&s.sighting&&!s.pinned;
  hud.classList.toggle('by-plate',!!(plate&&s.pinAnchor));
  if(plate&&s.pinAnchor){
    hud.style.left=s.pinAnchor.x*100+'%';
    hud.style.top=s.pinAnchor.y*100+'%';
  }else{hud.style.left='';hud.style.top='';}
  if(plate&&s.keyHint)put(hud,'span',s.keyHint,'hint-key');
  if(!plate&&(transit||name.includes('Rush')||(s.keptPin&&s.phase!=='search')))put(hud,'span',name,'cue-name');
  put(hud,'strong',action,'cue-action');
}
function render(){
  if(viewing)return;
  board.hidden=!shown;
  hud.hidden=shown || !state || state.covered || ['board','complete'].includes(state.phase);
  if(!state){details.replaceChildren();put(details,'p','Checking the dispatch desk…');return;}
  const s=state;
  if(!hud.hidden){
    hud.replaceChildren();
    hud.classList.toggle('by-plate',false);
    hud.style.left='';hud.style.top='';
    if(!s.transfer&&!s.yard&&!s.sunday&&s.order>=2&&s.order<=6&&jobCue(s))return;
    const compact=(s.order===1&&!s.transfer&&!s.yard&&!s.sunday)
      || (s.transfer&&['returning','returned','boarding','filing','review','clearing'].includes(s.phase));
    hud.classList.toggle('single-cue',!!compact);
    hud.classList.toggle('road-trip',!!s.transfer&&!compact);
    if(compact){compactCue(s);return;}
    if(s.transfer){roadCard(hud,s);return;}
    const h=put(hud,'div','', 'hudhead');
    put(h,'span','Suncoast  /  00'+(s.order||1));put(h,'b',s.role||'Crew');
    put(hud,'div',s.objective,'strong');
    if(s.sighting){
      if(s.role==='spotter'||s.sighting.solo)put(hud,'p','File 27   /   Plane 72   /   Rear lot 27','remember');
      if(s.cleared)put(hud,'p','Painted plane · 72 cleared');
    }else if(s.vehicle && !s.runSheet)put(hud,'p',s.vehicle.plate+(s.vehicle.before!=null?'  ·  Pickup '+s.vehicle.before+'%':''),'remember');
    if(s.walk)put(hud,'p','Walk-through · On foot only','remember');
    if(s.night)put(hud,'p',s.night.line,'nightClue');
    if(s.valet)put(hud,'p',s.valet.hotel+' · '+s.valet.time+' · '+(s.valet.note||s.valet.gate||s.valet.guest));
    if(s.runSheet)radioCard(hud,s,true);
    if(s.phase==='evidence')put(hud,'p',s.registration+'  ·  Issued '+s.issued+'  ·  '+(s.plateBy?'✓ Red':'Red')+' / '+(s.paymentBy?'✓ Blue':'Blue'));
    if(s.phase==='favor')put(hud,'p',(s.box?'✓ Box returned':'Box · '+s.sticker)+'  /  '+(s.dent?'✓ Damage logged':'Left door dent'));
    if(s.elapsed!=null)put(hud,'p',clockText(s)+(s.route?'  ·  '+s.route:''));
    if(s.hold || s.clear){const bar=put(hud,'progress');bar.max=s.hold?4:3;bar.value=s.hold||s.clear;}
    if(s.last && s.last!==s.objective)put(hud,'p',s.last);
    // The file and controls stay in the requested board.
  }
  if(shown){
    board.className=s.yard?'office '+s.yard.step:s.sunday?'sunday '+s.sunday.step:onDesk(s)?'home':'field';
    board.classList.toggle('story-desk',!!(onDesk(s)&&!s.transfer));
    board.classList.toggle('coupe',s.order===1||s.order===2);
    if(onDesk(s)&&!cases.hidden)board.classList.toggle('choosing',true);
    const prior={page:lastPage,focused:document.activeElement?.actionKey,top:$('scroll').scrollTop};
    renderDetails(s);buttons(s,prior);
  }
}
window.addEventListener('message',({data:m})=>{
  if(!m || typeof m!=='object')return;
  try{
    if(m.type==='report'){showReport(m);return;}
    if(m.type==='open'||m.type==='close')endView();
    if(m.type==='state'&&viewing?.route&&m.data?.stamp!==viewing.stamp){endView();shown=false;close();}
    if(m.type==='open'&&directionsFor(m.data)){state=m.data;showDirections(state);return;}
    if(m.type==='close'){document.activeElement?.blur?.();shown=false;menuKey='';resumeSelection=null;$('notice').hidden=true;}
    else if(m.type==='notice'){alertLine(m.line,m.ok);return;}
    else if(m.type==='open'){shown=true;menuKey='';resumeSelection=null;$('scroll').scrollTop=0;$('notice').hidden=true;state=m.data||state;}
    else if(m.type==='state' && m.data)state=m.data;
    else return;
    render();
  }catch{alertLine('Close the board and reopen Suncoast from the Vice Life menu.');}
});
function step(key){
  const all=[...areaButtons(),$('refresh'),$('exit')];
  const current=document.activeElement;
  const backward=key==='ArrowUp'||key==='ArrowLeft';
  if(!all.includes(current))return all[0].focus();
  // Follow the visible grid, including full-width buttons and sticky navigation.
  const point=node=>{const r=node.getBoundingClientRect();return [r.left+r.width/2,r.top+r.height/2]};
  const [x,y]=point(current);
  let best,score=Infinity;
  const vertical=key==='ArrowDown'||key==='ArrowUp';
  for(const btn of all){
    const [bx,by]=point(btn);
    const delta=(vertical?by-y:bx-x)*(backward?-1:1);
    const cross=Math.abs(vertical?bx-x:by-y);
    if(delta<2||(!vertical&&cross>20))continue;
    const distance=delta+(vertical ? 0.23 : 2)*cross;
    if(distance<score){best=btn;score=distance;}
  }
  (best||all[(all.indexOf(current)+(backward?-1:1)+all.length)%all.length]).focus();
}
window.addEventListener('keydown',e=>{
  if(viewing){reportKey(e);return;}
  if(!shown)return;
  if(e.key==='Escape'){
    e.preventDefault();
    if(!cases.hidden){const picker=routes.querySelector('button.picker');picker.click();picker.focus();}
    else close();
  }else if(['ArrowDown','ArrowUp','ArrowLeft','ArrowRight'].includes(e.key)){
    e.preventDefault();step(e.key);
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

    connect(board,()=>{
      if(!cases.hidden){
        const picker=routes.querySelector('button.picker');
        if(picker){picker.click();picker.focus();return;}
      }
      close();
    },()=>$('exit'));
    connect(evidence,close,()=>putAway);
    connect(choice,close,()=>keep);
}

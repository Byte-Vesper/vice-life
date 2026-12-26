'use strict'
const $=s=>document.querySelector(s),panel=$('section'),main=$('main'),foot=$('footer'),hud=$('aside'),note=$('#note')
let f=null,slip=null,places=[],route=null,screen='hub',activeView=0,pad=false,stale=false,lastKey='Menu',role='collect',pending=null
const icons={
 work:'M3 7h18v13H3z M8 7V4h8v3 M3 11l9 3 9-3 M12 12v4',
 places:'M12 22S4 14 4 9a8 8 0 1 1 16 0q0 5-8 13z M15 9a3 3 0 1 1-6 0 3 3 0 1 1 6 0z',
 me:'M17 7a5 5 0 1 1-10 0 5 5 0 1 1 10 0z M3 22v-2q1-6 9-6t9 6v2'}
function el(tag,text,parent=main){
 const n=document.createElement(tag);if(text!==null)n.textContent=text;parent.append(n);return n
}
function button(label,fn,cls='row',parent=main){
 const b=el('button',label,parent)
 b.type='button';b.className=cls
 b.onclick=()=>{if(b.isConnected&&!panel.hidden&&!pending&&!b.disabled)fn()}
 return b
}
function row(title,detail,fn,icon,key){
 const b=button(null,fn)
 if(key)b.dataset.focusKey=key
 if(icons[icon])b.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+icons[icon]+'"/></svg>'
 const span=el('span',title,b);if(detail)el('em',detail,span)
 return b
}
function action(label,fn,alt=false){
 const b=button(null,fn,alt?'secondary':'primary')
 const k=el('kbd','',b);k.dataset.keys=alt?'X,R':'A,Enter';el('span',label,b)
 return b
}
function info(k,title,line){el('small',k);el('h1',title);if(line)el('p',line)}
function wait(s){const p=el('p',s);p.className='wait';return p}
function showNote(s){note.textContent=s||'';note.hidden=!s}
function keys(value){
 pad=value
 panel.toggleAttribute('data-pad',pad)
 for(const k of panel.querySelectorAll('[data-keys]'))k.textContent=k.dataset.keys.split(',')[pad?0:1]
}
async function post(kind,params={}){
 const view=activeView
 try{
  const resp=await fetch('https://'+GetParentResourceName()+'/choose',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({view,kind,...params})})
  const answer=await resp.json()
  if(kind==='route')return typeof answer?.ok==='boolean'?answer.ok:null
  if(!answer.ok)throw Error()
  return true
 }catch{
  if(kind==='route')return null
  if(kind!=='list'&&kind!=='pick'&&view===activeView&&!panel.hidden)showNote('That choice changed. Open the current step again.')
  return false
 }
}
const launch=id=>post('command',{id})
const shortcut=(title,detail,id,icon)=>row(title,detail,()=>launch(id),icon,id)
const walk=id=>post('walk',{id,session:f.session,seq:f.seq})
const list=x=>Array.isArray(x)?x:[]
const distance=p=>p.distance>=1000?(p.distance/1000).toFixed(1)+' km':p.distance+' m'
const price=p=>'$'+p.sample.price+' for two'
let returnTo='places',fittingFrom='places',pinFrom='places',shortcutHint=null
// A directory read never owns the guide's action lock. Back remains available
// even if the client callback or the server reply never arrives.
let directory=null,serial=0,readAfter=0
function forgetDirectory(){
 if(directory)clearTimeout(directory.timer)
 directory=null;places=[]
}
function finishRead(read,state,items=[]){
 if(!read||read!==directory||read.state!=='waiting'||screen!==read.page||panel.hidden)return
 clearTimeout(read.timer)
 read.state=state;places=items
 if(state==='ready'){
   // Mirror the client's 90-second window. Places still validates the key,
   // current request and deadline independently on every submission.
   read.expires=performance.now()+90000
   read.timer=setTimeout(()=>{
     if(directory!==read||read.attempt)return
     read.expires=0
     if(screen==='route')drawDirectory()
   },90000)
   if(read.review){
     const match=items.find(p=>'stop:'+p.key===read.stop&&(read.page!=='food'||p.sample))
     read.review=false
     if(match){
       route=match;screen='route';read.reviewed=match.key
       drawDirectory()
       return
     }
     read.missing=true;read.stop=null
   }
 }
 drawDirectory(state==='ready'&&items.length?read.stop:'refresh')
}
function drawDirectory(key){
 const minimize=$('header button')===document.activeElement
 const footerIndex=[...foot.children].indexOf(document.activeElement)
 draw(key)
 if(minimize)$('header button').focus()
 else if(footerIndex>=0)(foot.children[footerIndex]||foot.firstElementChild).focus()
}
function browse(which,review=false){
 const stop=directory?.page===which?directory.stop:null
 forgetDirectory()
 const read=directory={id:++serial,page:which,stop,review,state:'waiting'}
 returnTo=which;nav(which)
 const issue=()=>{
   if(directory!==read)return
   read.sent=true
   // Leave room for the shared 220 ms read cooldown on a quick return.
   readAfter=performance.now()+300
   read.timer=setTimeout(()=>finishRead(read,'timeout'),10000)
   post('list',{request:read.id}).then(ok=>{if(!ok)finishRead(read,'failed')})
 }
 const delay=readAfter-performance.now()
 if(delay>0)read.timer=setTimeout(issue,delay)
 else issue()
}
// A positive callback means the request left the menu. The actual GPS result
// belongs to Places. Never submit twice, even while the callback is missing.
async function requestPin(read,item){
 if(read!==directory||screen!=='route'||item!==route||read.state!=='ready'||
    read.attempt||item.locked||f?.active||panel.hidden)return
 if(performance.now()>=read.expires){drawDirectory();return}
 clearTimeout(read.timer)
 read.attempt='sending';read.attemptKey=item.key
 const finish=state=>{
   if(directory!==read||read.attempt!=='sending')return
   clearTimeout(read.timer)
   read.attempt=state
   if(screen==='route'&&route===item)drawDirectory()
 }
 read.timer=setTimeout(()=>finish('unknown'),4500)
 drawDirectory()
 const ok=await post('route',{key:item.key,request:read.id})
 finish(ok===true?'sent':ok===false?'refused':'unknown')
}
function routeStatus(message){
 const p=wait(message)
 p.setAttribute('role','status');p.tabIndex=-1
}
function routePreview(){
 const read=directory,item=route
 const expired=performance.now()>=read.expires
 const locked=item.locked||f?.active
 const state=read.attempt&&read.attemptKey!==item.key?'other':read.attempt
 const refreshed=!expired&&!state&&!locked&&read.reviewed===item.key
 const title=el('small',expired?'City Guide':(refreshed?'Stop refreshed':'City Guide')+' · '+distance(item))
 if(refreshed){title.setAttribute('role','status');title.tabIndex=-1}
 el('h1',item.name)
 if(state==='sending'||state==='sent'){
   routeStatus(state==='sending'?'Requesting directions…':'Request sent. Check your map.')
   row('Back to stops',null,returnToList)
   return
 }
 if(expired||state){
   const message=state==='other'?'You requested another pin. Refresh before choosing a new one.':
     state==='unknown'?'No confirmation. Check your map before trying again.':
     state==='refused'?'City Guide couldn’t use this list. Refresh to try again.':
     'These directions expired. Refresh to check this stop again.'
   wait(message).setAttribute('role','status')
   row('Refresh this stop',f?.active?'Delivery GPS protected':null,()=>browse(read.page,true),null,'review')
   row(state==='unknown'||state==='other'?'Back to stops':'Keep current route',null,returnToList)
   return
 }
 if(item.sample){
   const bill=el('div',null);bill.className='bill'
   el('span',item.sample.meal,bill);el('strong',price(item),bill)
   el('span','Coffee for two',bill);el('strong','Free',bill)
   el('em','Meal prices are examples. Only coffee is available.',bill)
 }
 if(locked)wait('Finish your delivery to change your route.')
 // Replacement is never the default. A refreshed stop starts at its heading.
 row('Keep current route',null,returnToList)
 if(!locked)button('Replace my GPS pin',()=>requestPin(read,item),'primary')
 else if(!f?.active)row('Refresh this stop',null,()=>browse(read.page,true),null,'review')
 if(item.sample)el('p',item.distance<=30?'On foot, open City Guide on your phone.':'At the counter, open City Guide on your phone.').className='counter-tip'
}
function clearPick(){
 if(pending)clearTimeout(pending.timer)
 pending=null
}
function submit(item,snap,after){
 if(!item||pending||snap!==f||stale)return
 const request=pending={after}
 const fail=message=>{
   if(pending!==request)return
   clearPick()
   if(request.after)showNote(message)
 }
 request.timer=setTimeout(()=>fail('No reply yet. Reopen Vice Life to check your step.'),4500)
 post('pick',{session:snap.session,seq:snap.seq,ticket:item.ticket}).then(ok=>{
   if(!ok)fail('That choice changed. Open the current step again.')
 })
}
function nav(page,focusKey){
 // The menu shortcut can leave an unanswered Save. Keep its duplicate guard,
 // but a later frame must not navigate the player back to the fitting room.
 if(pending)pending.after=null
 if(directory&&page!==directory.page&&page!=='route')forgetDirectory()
 if(page==='fitting'&&['places','plans'].includes(screen))fittingFrom=screen
 if(page==='pin'&&['places','now','fitting'].includes(screen))pinFrom=screen
 if(shortcutHint){
   if(page===shortcutHint.page)focusKey=shortcutHint.id
   shortcutHint=null
 }
 screen=page;stale=false;showNote('');draw(focusKey)
}
function returnToList(){nav(returnTo,'stop:'+route.key)}
function sharedPinRow(){
 return row('Fitting room pin','From '+f.pin.name,()=>nav('pin'),'places','pin')
}
// Places has no ticketed actions. Change just the invitation row so a shop
// under the player's selection keeps its own button, scroll position and focus.
function updatePlaces(prev){
 const a=prev?.pin,b=f.pin
 const fitting=main.querySelector('[data-focus-key="fitting"] em')
 if(!!prev?.saved!==!!f.saved)fitting.textContent=f.saved?'Saved for later':'Free to try on'
 if(a?.name===b?.name&&a?.save?.ticket===b?.save?.ticket&&a?.pass?.ticket===b?.pass?.ticket)return
 const selected=document.activeElement,heading=main.querySelector('h1')
 const old=main.querySelector('[data-focus-key="pin"]')
 const status=main.querySelector('[role="status"]')
 const previousTop=selected.getBoundingClientRect().top
 old?.remove();status?.remove()
 if(b)heading.after(sharedPinRow())
 if(selected===old||selected===status){
   // No other button should inherit a pending press, even for two senders
   // with the same display name. Down explicitly selects the first option.
   const message=wait(b?'The shared pin changed. Select it to review.':'The shared pin has ended.')
   message.setAttribute('role','status');message.tabIndex=-1
   heading.after(message);message.focus({preventScroll:true})
   message.scrollIntoView({block:'nearest'})
 }else if(main.contains(selected)){
   main.scrollTop+=selected.getBoundingClientRect().top-previousTop
   selected.scrollIntoView({block:'nearest'})
 }
}
function back(){
 if(pending){post('close');return}
 if(screen==='hub'||screen==='now')return post('close')
 if(screen==='route')return returnToList()
 if(screen==='confirm')return nav(route.id==='yard'?'work':'activities',route.id)
 const parent={details:'now',partners:'now',fitting:fittingFrom,pin:pinFrom,locations:'places',food:'places',receipt:'now',activities:'work',plans:'now'}
 nav(parent[screen]||'hub',screen)
}
function draw(focusKey){
 const snapshot=f
 const pick=(item,to)=>()=>submit(item,snapshot,to)
 main.replaceChildren();foot.replaceChildren();main.scrollTop=0
 main.classList.toggle('route',screen==='route')
 $('header i').textContent=screen==='now'?'Rosa’s delivery':'Vice Life'
 $('header span').textContent=f?.me||''
 if(stale&&screen==='pin'){
   info('Places','Fitting room pin','Review the current pin from '+f.pin.name+' before choosing.')
   row('Review pin',null,()=>nav('pin'))
 }else if(stale){
   info('Current step','Your next step changed',f?.title)
   action('Show my step',()=>nav('now'))
 }else if(screen==='hub'){
   if(f&&(f.active||f.here||f.history)){
    const b=button(null,()=>nav('now'),'resume'),s=el('span',null,b)
    el('small','Rosa’s delivery · '+(f.active?'Continue':f.phase==='ready'?'Nearby':'Complete'),s)
    el('strong',f.title,s)
   }
   for(const [key,title,detail] of [['work','Work','Paid jobs and co-op shifts'],['places','Places','Shops and nights out'],['me','Me','Clothes, garage and money']])
     row(title,detail,()=>nav(key),key,key)
 }else if(screen==='now'){
   info('Practice · No pay',f?.title||'Checking your shift',f?.detail)
   if(f?.wait)wait(f.wait)
   const invite=f?.phase==='ready'&&f.choices?.length===1
   const primary=invite?f.choices[0][role]:f?.primary
   if(invite&&role==='door')$('main p').textContent='You check the entrance. '+f.choices[0].name+' picks up the tin.'
   if(primary)action(primary.label,pick(primary,'now'))
   if(f?.phase==='ready'&&!f.here&&f.stop)action('Show bakery marker',()=>walk('bakery'))
   if(f?.choices?.length>1)action('Choose a partner',()=>nav('partners'))
   if(f?.secondary)action(f.secondary.label,pick(f.secondary,'now'),true)
   if(f?.history){
    row('My practice slip',slip?.slip,slip?()=>nav('receipt'):pick(f.history,'receipt'),null,'receipt')
    row('After the delivery','Fitting room, directions and supper',()=>nav('plans'),null,'plans')
   }
   if(f?.pin)row('Fitting room pin',f.pin.name+' shared a stop',()=>nav('pin'),'places','pin')
 }else if(screen==='details'||screen==='partners'){
   info('Rosa’s delivery · Practice','The plan','One person collects six lunches. The other checks the entrance. Meet at the door, pass the tin and feed the painters.')
   if(f?.phase==='ready'){
     row('Swap roles',role==='collect'?'You collect the tin':'You check the entrance',()=>{role=role==='collect'?'door':'collect';nav('now')})
     if(screen==='partners')for(const q of list(f.choices))row(q[role].label,role==='collect'?'You collect':'You check the door',pick(q[role],'now'))
   }
   row('Back to my step',null,()=>nav('now'))
 }else if(screen==='receipt'){
   info('Practice · No cash or XP',slip?.slip||'Your slip',slip?slip.duty+' · Six lunches · '+slip.tin:'Checking the signed slip…')
   action('See other plans',()=>nav('plans'))
 }else if(screen==='plans'){
   info('Practice · No pay','After the delivery','The tin still has two rolls. Return to the bakery together for supper.')
   row('Fitting room','Browse or share a pin',()=>nav('fitting'),'places','fitting')
   for(const x of list(f?.extras))row(x.label,null,pick(x,'plans'))
   row('Vice Life',null,()=>nav('hub'))
 }else if(screen==='work'){
   info('Work','Choose a shift')
   row('Lunch for six',f?.active?'Continue with Rosa':'Two people · Practice',()=>nav('now'),'work')
   shortcut('Co-op deliveries','Form a crew or resume your run','deliveries','work')
   shortcut('Suncoast Recovery','Dispatch and current case','recovery','work')
   row('Paid jobs','Delivery and taxi',()=>nav('activities'),'work','activities')
   row('My last delivery receipt',null,()=>launch('receipt'))
   row('Delivery status',null,()=>launch('status'))
   row('Parts run for two','Review the GPS change',()=>{route={title:'Mari’s parts run',id:'yard'};nav('confirm')},null,'yard')
 }else if(screen==='activities'){
   info('Work','Paid jobs','Online sets the pay and assigns the route.')
   for(const [title,id] of [['Delivery','delivery'],['Taxi','taxi']])row(title,'Review before starting',()=>{route={title,id};nav('confirm')},'work',id)
 }else if(screen==='confirm'){
   info('Work',route.title,'Starting this job can replace your current route.')
   row('Keep current route',null,()=>nav('work',route.id==='yard'?'yard':'activities'))
   if(f?.active)wait('Finish Rosa’s delivery first.')
   else action('Start '+route.title,()=>launch(route.id))
 }else if(screen==='places'){
   info('Places','City Guide')
   if(f?.pin)sharedPinRow()
   row('Fitting room',f?.saved?'Saved for later':'Free to try on',()=>nav('fitting'),'places','fitting')
   row('Food & coffee','Compare prices for two',()=>browse('food'),'places','food')
   row('Nearby stops','Compare distances and set GPS',()=>browse('locations'),'places','locations')
   shortcut('Dealership','Browse vehicles and prices','dealer','work')
   shortcut('The Nightjar','Check your booking or invite in person','record','places')
   shortcut('Sunset Doubles','Bowling and evenings out','sunset','places')
 }else if(screen==='locations'||screen==='food'){
   const food=screen==='food'
   const rows=food?places.filter(p=>p.sample):places
   const state=directory?.state
   info('City Guide',food?'Food & coffee':'Nearby stops',food&&rows.length?'Coffee is free at the counter. Meal prices are for browsing only.':'')
   if(directory?.missing&&rows.length)routeStatus('That stop is no longer listed. Choose another.')
   if(!rows.length){
     const msg=state==='waiting'?'Checking locations…':
       state==='timeout'?'City Guide didn’t reply. Try loading the list again.':
       state!=='ready'?'City Guide is unavailable. Try loading the list again.':
       food?'No cafés or markets are listed right now.':'No nearby stops are listed right now.'
     const status=wait(msg)
     status.setAttribute('role','status')
     if(state==='waiting')status.tabIndex=-1
   }
   for(const p of rows){
     const b=row(p.sample?.place||p.name,(p.sample?p.sample.meal+' · ':'')+distance(p)+(p.locked||f?.active?' · GPS protected':''),()=>{
       route=p;directory.stop='stop:'+p.key;directory.missing=false;directory.reviewed=null;nav('route')
     },null,'stop:'+p.key)
     if(p.sample)el('strong',price(p),b).className='price'
   }
   if(state!=='waiting')row(state==='ready'?'Refresh stops':'Try again',null,()=>browse(screen,directory.review),null,'refresh')
 }else if(screen==='route'){
   routePreview()
 }else if(screen==='fitting'){
   info('Places · Free to try on','Fitting room',f?.saved?'Saved in Places. Your current route stays in place.':'Share a pin for later. Your current route stays in place.')
   if(f?.fit)action('Try on clothes',pick(f.fit,'fitting'))
   else if(f?.fitting&&f.history&&!f.active)action('Show walking marker',()=>walk('shop'))
   else if(f?.fitting)wait('Finish the delivery first.')
   else row('Try on clothes','Open the free fitting room',()=>launch('fitting'))
   if(f?.share)row(f.share.label,'They choose whether to save it',pick(f.share,'fitting'),'places')
   if(f?.sent)wait('Waiting for your partner')
   if(f?.pin)row('View shared pin',f.pin.name,()=>nav('pin'),null,'pin')
 }else if(screen==='pin'){
   if(f?.pin){
     info('From '+f.pin.name,'Fitting room','Save this stop in Places. Your current route stays in place.')
     action('Save pin',pick(f.pin.save,'fitting'));action('Dismiss',pick(f.pin.pass,'places'),true)
   }else{
     info('Places','Fitting room pin','This invitation has ended.')
     row('Go back',null,back)
   }
 }else if(screen==='me'){
   info('Me','Your character')
   shortcut('Wardrobe','Character and clothing','wardrobe','me')
   shortcut('Saved looks','Open your private closet','saved','me')
   row('Garage','Check your vehicles',()=>launch('garage'),'work')
   row('Wallet','Check your Online balance',()=>launch('balance'),'work')
   row('Game money','Read your own in-game cash',()=>launch('cash'),'work')
 }
 const home=screen==='now'
 const left=button(null,home?()=>nav('hub'):back,'',foot)
 const k=el('kbd',home?lastKey:'Esc',left);if(!home)k.dataset.keys='B,Esc'
 el('span',home?'Vice Life':'Back',left)
 if(home)button(f?.phase==='ready'?'Roles & details':'Details',()=>nav('details'),'',foot)
 else if(f?.active&&screen!=='hub')button('My step',()=>nav('now'),'',foot)
 keys(pad)
 // Never restore by button index. New invitations and distance sorting move rows.
 const keyed=[...main.querySelectorAll('[data-focus-key]')]
 const target=keyed.find(b=>b.dataset.focusKey===focusKey)
 const missingStop=!target&&focusKey?.startsWith('stop:')
 const first=target||(missingStop&&keyed.find(b=>b.dataset.focusKey==='refresh'))||
   main.querySelector('.primary,.resume,.row,[role=status][tabindex]')||left
 first.focus({preventScroll:true})
 if(target||missingStop){
   first.classList.add('selected')
   first.scrollIntoView({block:'nearest'})
 }
}
function controller(a){
 if(panel.hidden)return false
 if(a==='back'){back();return true}
 if(pending)return true
 const buttons=[...panel.querySelectorAll('main button,footer button,header button')].filter(b=>!b.disabled)
 const i=buttons.indexOf(document.activeElement)
 if(a==='accept'){if(i>=0)buttons[i].click();return true}
 if(a==='secondary'){main.querySelector('.secondary')?.click();return true}
 if(['up','down','left','right'].includes(a)){
  const delta=['up','left'].includes(a)?-1:1
  if(i<0&&main.contains(document.activeElement)){
   (delta>0?(main.querySelector('button')||foot.firstElementChild):$('header button')).focus()
   return true
  }
  buttons[(i+delta+buttons.length)%buttons.length]?.focus()
  return true
 }
 return false
}
window.SixMPad?.bind(panel,{handle:(a,_,input)=>{keys(input!=='keyboard');return controller(a)}})
window.addEventListener('keydown',e=>{
 if(panel.hidden||e.defaultPrevented||e.isComposing||e.metaKey||e.altKey||e.ctrlKey)return
 keys(false)
 const a=({Escape:'back',Backspace:'back',Enter:'accept',r:'secondary',R:'secondary',ArrowUp:'up',ArrowDown:'down',ArrowLeft:'left',ArrowRight:'right'})[e.key]
 if(a){e.preventDefault();if(!e.repeat)controller(a)}
 else if(e.key.toLowerCase()===lastKey.toLowerCase()){e.preventDefault();if(!e.repeat)nav('hub')}
})
$('header button').onclick=()=>post('close')
window.addEventListener('message',({data:d})=>{
 if(!d||typeof d!=='object')return
 if(d.type==='direction'){
   $('aside small').textContent=d.key+' · Vice Life'
   $('aside strong').textContent=d.text;hud.hidden=!d.text||!panel.hidden
 }else if(d.type==='close'){
   forgetDirectory()
   panel.hidden=true;hud.hidden=true;clearPick();shortcutHint=null
 }else if(d.type==='open'){
   forgetDirectory()
   activeView=d.view;lastKey=d.key||'Menu';f=d.frame;slip=d.slip;role='collect'
   screen=d.page||'hub';pinFrom=fittingFrom='places'
   clearPick();panel.hidden=false;hud.hidden=true
   shortcutHint=screen==='hub'?d.highlight:null
   stale=false;showNote('')
   draw(screen==='hub'?shortcutHint?.page:screen===d.highlight?.page?d.highlight.id:null)
 }else if(d.type==='frame'){
   if(f&&d.frame?.session===f.session&&d.frame.seq<=f.seq)return
   const hadFocus=main.contains(document.activeElement)
   const prev=f;f=d.frame;slip=d.slip
   if(panel.hidden)return
   const next=pending?.after;clearPick()
   if(next)nav(next)
   else if(screen==='pin'){
     // Never let a new Save or Dismiss action take a press meant for the old one.
     stale=!!f.pin
     draw()
   }else if(['now','partners','fitting','plans','details'].includes(screen)){
     // Never substitute a different recipient or verb under a held press.
     stale=hadFocus&&!!prev
     draw()
   }else if(screen===directory?.page&&prev?.active!==f.active){
     drawDirectory(document.activeElement?.dataset.focusKey)
   }else if(screen==='route'){
     if(prev?.active!==f.active)drawDirectory()
   }else if(screen==='places'||screen==='hub'||screen==='confirm'){
     if(!!prev?.active!==!!f.active||prev&&prev.session!==f.session){
       stale=hadFocus;draw()
     }else if(screen==='places'&&!stale)updatePlaces(prev)
   }
 }else if(d.type==='slip'){slip=d.slip;if(!panel.hidden&&screen==='receipt')draw()}
 else if(d.type==='note'){showNote(d.text)}
 else if(d.type==='directory'&&directory?.sent&&d.view===activeView&&d.request===directory.id){
   // Empty Luau tables can cross the bridge as {} or [].
   const x=d.locations
   const valid=Array.isArray(x)||(x&&typeof x==='object'&&!Object.keys(x).length)
   finishRead(directory,valid?'ready':'failed',list(x))
 }
})

'use strict'
const $=s=>document.querySelector(s),panel=$('section'),main=$('main'),foot=$('footer'),hud=$('aside'),note=$('#note')
let f=null,slip=null,places=[],route=null,screen='hub',activeView=0,pad=false,busy=false,stale=false,lastKey='Menu',role='collect',pending=null,timeout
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
 b.onclick=()=>{if(b.isConnected&&!panel.hidden&&!busy&&!b.disabled)fn()}
 return b
}
function row(title,detail,fn,icon){
 const b=button(null,fn)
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
function wait(s){el('p',s).className='wait'}
function showNote(s){note.textContent=s||'';note.hidden=!s}
function keys(value){
 pad=value
 for(const k of panel.querySelectorAll('[data-keys]'))k.textContent=k.dataset.keys.split(',')[pad?0:1]
}
async function post(kind,params={}){
 const view=activeView
 try{
  const resp=await fetch('https://'+GetParentResourceName()+'/choose',{method:'POST',headers:{'Content-Type':'application/json'},body:JSON.stringify({view,kind,...params})})
  if(!(await resp.json()).ok)throw Error()
 }catch{
  if(view===activeView&&!panel.hidden){busy=false;showNote('That choice changed. Open the current step again.')}
 }
}
const launch=id=>post('command',{id})
const walk=id=>post('walk',{id,session:f.session,seq:f.seq})
const list=x=>Array.isArray(x)?x:[]
const distance=p=>p.distance>=1000?(p.distance/1000).toFixed(1)+' km':p.distance+' m'
const price=p=>'$'+p.sample.price+' for two'
let returnTo='places'
function browse(which){places=[];returnTo=which;nav(which);post('list')}
function submit(item,snap,after){
 if(!item||busy||snap!==f||stale)return
 busy=true
 pending=after
 clearTimeout(timeout)
 timeout=setTimeout(()=>{if(busy){busy=false;pending=null;showNote('No reply yet. Reopen Vice Life to check your step.')}},4500)
 post('pick',{session:snap.session,seq:snap.seq,ticket:item.ticket})
}
function nav(page){screen=page;stale=false;showNote('');draw()}
function back(){
 if(busy){post('close');return}
 if(screen==='hub'||screen==='now')return post('close')
 nav(({details:'now',partners:'now',fitting:'places',pin:'places',route:returnTo,locations:'places',food:'places',receipt:'now',activities:'work',confirm:'work',plans:'now'})[screen]||'hub')
}
function draw(){
 const snapshot=f
 const pick=(item,to)=>()=>submit(item,snapshot,to)
 main.replaceChildren();foot.replaceChildren();main.scrollTop=0
 $('header i').textContent=screen==='now'?'Rosa’s delivery':'Vice Life'
 $('header span').textContent=f?.me||''
 if(stale){
   info('Current step','Your next step changed',f?.title)
   action('Show my step',()=>nav('now'))
 }else if(screen==='hub'){
   if(f&&(f.active||f.here||f.history)){
    const b=button(null,()=>nav('now'),'resume'),s=el('span',null,b)
    el('small','Rosa’s delivery · '+(f.active?'Continue':f.phase==='ready'?'Nearby':'Complete'),s)
    el('strong',f.title,s)
   }
   row('Work','Paid jobs and co-op shifts',()=>nav('work'),'work')
   row('Places','Shops and nights out',()=>nav('places'),'places')
   row('Me','Clothes, garage and money',()=>nav('me'),'me')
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
    row('My practice slip',slip?.slip,slip?()=>nav('receipt'):pick(f.history,'receipt'))
    row('After the delivery','Fitting room, directions and supper',()=>nav('plans'))
   }
   if(f?.pin)row('Fitting room pin',f.pin.name+' shared a stop',()=>nav('pin'),'places')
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
   row('Fitting room','Browse or share a pin',()=>nav('fitting'),'places')
   for(const x of list(f?.extras))row(x.label,null,pick(x,'plans'))
   row('Vice Life',null,()=>nav('hub'))
 }else if(screen==='work'){
   info('Work','Choose a shift')
   row('Lunch for six',f?.active?'Continue with Rosa':'Two people · Practice',()=>nav('now'),'work')
   row('Co-op deliveries','Form a crew or resume your run',()=>launch('deliveries'),'work')
   row('Suncoast Recovery','Dispatch and current case',()=>launch('recovery'),'work')
   row('Paid jobs','Delivery and taxi',()=>nav('activities'),'work')
   row('My last delivery receipt',null,()=>launch('receipt'))
   row('Delivery status',null,()=>launch('status'))
   row('Parts run for two','Review the GPS change',()=>{route={title:'Mari’s parts run',id:'yard'};nav('confirm')})
 }else if(screen==='activities'){
   info('Work','Paid jobs','Online sets the pay and assigns the route.')
   for(const [title,id] of [['Delivery','delivery'],['Taxi','taxi']])row(title,'Review before starting',()=>{route={title,id};nav('confirm')},'work')
 }else if(screen==='confirm'){
   info('Work',route.title,'Starting this job can replace your current route.')
   row('Keep current route',null,()=>nav('work'))
   if(f?.active)wait('Finish Rosa’s delivery first.')
   else action('Start '+route.title,()=>launch(route.id))
 }else if(screen==='places'){
   info('Places','City Guide')
   if(f?.pin)row('Fitting room pin','From '+f.pin.name,()=>nav('pin'),'places')
   row('Fitting room',f?.saved?'Saved for later':'Free to try on',()=>nav('fitting'),'places')
   row('Food & coffee','Compare prices for two',()=>browse('food'),'places')
   row('Nearby stops','Compare distances and set GPS',()=>browse('locations'),'places')
   row('Dealership','Browse vehicles and prices',()=>launch('dealer'),'work')
   row('The Nightjar','Check your booking or invite in person',()=>launch('record'),'places')
   row('Sunset Doubles','Bowling and evenings out',()=>launch('sunset'),'places')
 }else if(screen==='locations'||screen==='food'){
   const food=screen==='food'
   info('City Guide',food?'Food & coffee':'Nearby stops',food?'Coffee is free at the counter. Meal prices are for browsing only.':'')
   if(!places.length)wait('Checking locations…')
   for(const p of places){
     if(food&&!p.sample)continue
     const b=row(p.sample?.place||p.name,(p.sample?p.sample.meal+' · ':'')+distance(p)+(p.locked?' · GPS protected':''),()=>{route=p;nav('route')})
     if(p.sample)el('strong',price(p),b).className='price'
   }
   row('Refresh stops',null,()=>browse(screen))
 }else if(screen==='route'){
   info('City Guide · '+distance(route),route.name)
   if(route.sample){
     const bill=el('div',null);bill.className='bill'
     el('span',route.sample.meal,bill);el('strong',price(route),bill)
     el('span','Coffee for two',bill);el('strong','Free',bill)
     el('em','Meal prices are examples. Only coffee is available.',bill)
     el('p',route.distance<=30?'On foot, open City Guide on your phone and check the nearby counter.':'At the stop, check the counter in City Guide on your phone.')
   }
   if(route.locked||f?.active)wait('Finish your delivery to change your route.')
   row('Keep current route',null,()=>nav(returnTo))
   if(!route.locked&&!f?.active)button('Replace my GPS pin',()=>{if(!f?.active)post('route',{key:route.key})},'primary')
 }else if(screen==='fitting'){
   info('Places · Free to try on','Fitting room',f?.saved?'Saved in Places. Your current route stays in place.':'Share a pin for later. Your current route stays in place.')
   if(f?.fit)action('Try on clothes',pick(f.fit,'fitting'))
   else if(f?.fitting&&f.history&&!f.active)action('Show walking marker',()=>walk('shop'))
   else if(f?.fitting)wait('Finish the delivery first.')
   else row('Try on clothes','Open the free fitting room',()=>launch('fitting'))
   if(f?.share)row(f.share.label,'They choose whether to save it',pick(f.share,'fitting'),'places')
   if(f?.sent)wait('Waiting for your partner')
   if(f?.pin)row('View shared pin',f.pin.name,()=>nav('pin'))
 }else if(screen==='pin'){
   if(f?.pin){
     info('From '+f.pin.name,'Fitting room','Save this stop in Places. Your current route stays in place.')
     action('Save pin',pick(f.pin.save,'fitting'));action('Dismiss',pick(f.pin.pass,'places'),true)
   }else wait('This invitation has ended.')
 }else if(screen==='me'){
   info('Me','Your character')
   row('Wardrobe','Character and clothing',()=>launch('wardrobe'),'me')
   row('Saved looks','Open your private closet',()=>launch('saved'),'me')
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
 const first=main.querySelector('.primary,.resume,.row')||left
 first.focus({preventScroll:true})
}
function controller(a){
 if(panel.hidden)return false
 if(a==='back'){back();return true}
 if(busy)return true
 const buttons=[...panel.querySelectorAll('main button,footer button,header button')].filter(b=>!b.disabled)
 const i=buttons.indexOf(document.activeElement)
 if(a==='accept'){if(i>=0)buttons[i].click();return true}
 if(a==='secondary'){main.querySelector('.secondary')?.click();return true}
 if(['up','down','left','right'].includes(a)){
  const delta=['up','left'].includes(a)?-1:1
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
   panel.hidden=true;hud.hidden=true;busy=false;pending=null;clearTimeout(timeout)
 }else if(d.type==='open'){
   activeView=d.view;lastKey=d.key||'Menu';f=d.frame;slip=d.slip;role='collect';places=[]
   busy=false;pending=null;panel.hidden=false;hud.hidden=true;nav(d.page||'hub')
 }else if(d.type==='frame'){
   if(f&&d.frame?.session===f.session&&d.frame.seq<=f.seq)return
   const hadFocus=main.contains(document.activeElement)
   const prev=f;f=d.frame;slip=d.slip
   if(panel.hidden)return
   const next=pending;pending=null;busy=false;clearTimeout(timeout)
   if(next)nav(next)
   else if(['now','partners','fitting','pin','plans','details'].includes(screen)){
     // Never substitute a different recipient or verb under a held press.
     stale=hadFocus&&!!prev
     draw()
   }else if(screen==='places'||screen==='hub'||screen==='route'||screen==='confirm'){
     if(prev?.pin?.name!==f.pin?.name||prev?.active!==f.active){stale=hadFocus;draw()}
   }
 }else if(d.type==='slip'){slip=d.slip;if(!panel.hidden&&screen==='receipt')draw()}
 else if(d.type==='note'){showNote(d.text)}
 else if(d.type==='directory'&&['locations','food'].includes(screen)&&!panel.hidden){places=list(d.locations);draw()}
})

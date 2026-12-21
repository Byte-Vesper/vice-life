// Local browser fixtures only. No FasterMP connection or game data.
import http from 'node:http';
import fs from 'node:fs';
const samples={
  bag:'coop-deliveries',enroute:'coop-deliveries',ellis:'coop-deliveries',
  start:'coop-repo',transfer:'coop-repo',pump:'coop-repo',inspection:'coop-repo',placement:'coop-repo',drive:'coop-repo',handoff:'coop-repo',loading:'coop-deliveries',drop:'coop-deliveries',
  showroom:'dealership',garage:'dealership',trade:'dealership',characters:'friends-wardrobe',clothing:'friends-wardrobe',saved:'friends-wardrobe',
  crew:'coop-deliveries',invite:'coop-deliveries',ready:'coop-deliveries',route:'coop-deliveries',receipt:'coop-deliveries'
};
const cars=['Dominator','Banshee','Vigero','Paragon','Blista','Buccaneer','Baller','Comet','Cavalcade','Sentinel','Primo','Stanier'].map((name,i)=>({name,category:['Muscle','Sports','Muscle','Luxury','Compacts','Muscle','SUV','Sports','SUV','Coupe','Sedan','Sedan'][i],price:[6000,15000,5250,10500,2600,4200,9600,8800,6900,7700,3850,5900][i]}));
const catalog={cash:8750,cars,owned:[{name:'Blista',category:'Owned',price:1300},{name:'Stanier',category:'Owned',price:2950}],nearby:true,purchaseEnabled:true};
const looks=[{name:'Boardwalk',outfit:{}},{name:'Club shift',model:'sample'},{name:'Sundays',outfit:{}}];
function load(stage,catalog,looks){
  const send=(type,o={})=>window.dispatchEvent(new MessageEvent('message',{data:{type,...o}}));
  window.GetParentResourceName=()=> 'fixture';
  window.SixMPad={openKeyboard:()=>false};
  let sheet={name:'Morgan',partner:'Riley',leader:true,stage:'delivery',stamp:10,seq:1,session:1,ready:true,free:true,gather:100,hold:4,reach:25,wait:0,
    job:{id:18,pickup:'La Perle',destination:'Belville Alpha',pay:320,left:348,held:0,arrived:1},receipt:{job:17,amount:325,state:'submitted'}};
  if(['crew','invite','ready'].includes(stage)){
    sheet.job=null;sheet.stage=stage==='ready'?'ready':'crew';sheet.together=true;sheet.canStart=stage==='ready';
    if(stage==='ready')sheet.offer={pickup:'La Perle',destination:'Belville Alpha',metres:1705,pay:320,cargo:'Parts delivery'};
    sheet.people=[{id:2,name:'Riley'},{id:3,name:'Frankie'}];
    if(stage==='invite')sheet.invite={name:'Riley',left:46};
  }
  window.fetch=async (url,opts)=>{
    const req=JSON.parse(opts.body);
    if(url.endsWith('/desk'))send('courier-state',{data:{...sheet,seq:++sheet.seq}});
    if(url.endsWith('/quote')){
      const car=(req.action==='buy'?catalog.cars:catalog.owned).find(c=>c.name===req.name);
      send('dealer-quote',{data:{session:req.session,request:req.request,quote:{id:'mock',action:req.action,name:req.name,cash:catalog.cash,amount:car.price}}});
    }
    if(url.endsWith('/list'))send('look-saved',{data:{looks}});
    if(url.endsWith('/clothing'))send('look-clothing',{name:'Community preset',gender:2});
    return {ok:true,json:async()=>({ok:true})};
  };
  if(['start','transfer','placement','drive','handoff','pump','inspection'].includes(stage)){
    const act=(id,label,style)=>({id,label,style});
    const place=stage==='placement',trip=['drive','handoff','pump','inspection'].includes(stage);
    const actions=[act('sunday','Sundays Off'),act('yard','Southside'),act('locker','Crew locker'),act('pair_2_1',stage==='start'?'Invite Riley':'Mark pickup + invite Riley','primary'),act('solo',stage==='start'?'Take call solo':'Mark pickup · Solo')];
    const state={phase:'board',order:1,stamp:'preview',admin:true,badge:{rank:'Rookie',points:250,next:500},award:125,actions,objective:'Stand where you want the car, facing the road. Leave 8 m clear around you.'};
    if(stage==='start')actions.push(act('drive','Drive a transfer','primary'),act('other','View 002 · The Lunch Box'));
    else{
      actions.push(act('story','Back to story calls'),act('fuel','Add a fuel stop'));
      state.transfer={name:'West Vice-Dale 247',metres:2430};
    }
    if(place||trip){
      state.members=[{name:'Morgan',role:'driver',me:true},{name:'Riley',role:'spotter'}];
      Object.assign(state,{role:'driver',lead:true,distance:12,phase:'survey',target:{},actions:[act('place','Place Dominator','primary'),act('cancel','Cancel transfer','danger')],objective:'Step 8–100 m from red. Check the space is clear, then place the car.'});
    }
    if(trip)Object.assign(state,{phase:'returning',elapsed:65,distance:1240,object:42,objective:'Drive to the pin. Park within 25 m.'});
    if(trip)state.vehicle={tank:25,plate:'SC042 27',seen:true,before:97};
    if(stage==='pump'){
      state.transfer.service={name:'Southside Xero',first:1600,remaining:1200};
      Object.assign(state,{fuelStop:true,distance:9,bay:state.transfer.service,actions:[act('refuel','Fill tank · Included','primary')],objective:'Tap the horn to fill up. Company fuel is included.'});
    }
    if(stage==='inspection'){
      const receipt={transfer:state.transfer.name,id:42,order:1,base:1250,rush:150,total:1400,seconds:193,shares:state.members.map(m=>({...m,amount:700})),vehicle:{...state.vehicle,after:93,windows:1,doors:0,station:'Southside Xero'}};
      send('open',{data:{phase:'complete',order:1,stamp:'signed',receipt,actions:[act('drive','Next transfer','primary'),act('locker','Crew locker')]}});return;
    }
    if(stage==='handoff')Object.assign(state,{phase:'returned',distance:8,hold:2,duration:3,objective:'Park, get out and stand within 20 m of the Dominator.'});
    send(trip?'state':'open',{data:state});return;
  }
  if(['bag','enroute','ellis'].includes(stage)){
    const [phase,role,hint]={
      bag:['load','Runner','Stay by the trunk.'],
      enroute:['drive','Driver','Park within 25 m. Leave room behind the car.'],
      ellis:['give','Runner','Walk the bag to Ellis and hand it over.']
    }[stage];
    const data={field:true,phase,role,hint,pay:256,left:248,destination:'Tequesta',distance:723,street:'Bayside Ave',atRear:stage==='bag'?1:null};
    send('courier-hud',{data});setInterval(()=>send('courier-hud',{data}),2000);return;
  }
  if(['loading','drop'].includes(stage)){
    const m={...sheet.job,hold:4,reach:25,distance:stage==='loading'?11:1167,partner:'Riley',stage:stage==='loading'?'pickup':'delivery',cargo:'Parts delivery',arrived:stage==='loading'?2:1,held:2};
    send('courier-hud',{data:m});setInterval(()=>send('courier-hud',{data:m}),2000);return;
  }
  const pick=id=>document.getElementById(id).click();
  if(['showroom','garage','trade'].includes(stage)){
    send('dealer-loading',{query:'',session:1});send('dealer-state',{state:catalog});
    if(stage==='garage')pick('sell-tab');
    if(stage==='trade')document.querySelector('.car button').click();
  }else if(['characters','clothing','saved'].includes(stage)){
    send('look-open');
    if(stage==='saved')pick('saved-tab');
    if(stage==='clothing'){pick('clothing-tab');send('look-preview',{ready:true,clothing:true,message:'Inspect the mannequin. Confirm that the chosen top, trousers and shoes are all visible before applying.'});}
  }else{
    send('courier-open',{session:1});send('courier-state',{data:sheet});
    if(stage==='receipt')pick('receipt-tab');
  }
}
const types={js:'text/javascript',css:'text/css'};
const server=http.createServer((req,res)=>{
  const u=new URL(req.url,'http://localhost');
  const stage=u.pathname.slice(1);
  const file=u.pathname.split('/').pop();
  if(Object.hasOwn(samples,stage)){
    const base=new URL('../resources/'+samples[stage]+'/ui/',import.meta.url);
    let html=fs.readFileSync(new URL('index.html',base),'utf8');
    html=html.replace('<head>','<head><base href="/'+samples[stage]+'/">').replace('</body>','<style>body{background:#14282b}</style><script>window.addEventListener("load",()=>('+load.toString()+')('+[stage,catalog,looks].map(o=>JSON.stringify(o)).join(',')+'))</script></body>');
    res.writeHead(200,{'Content-Type':'text/html;charset=utf-8','Cache-Control':'no-store'});res.end(html);return;
  }
  if(/^\/(dealership|friends-wardrobe|coop-deliveries|coop-repo)\/(menu|keys|models|garments|style|vice|board)\.(js|css)$/.test(u.pathname)){
    const name=new URL('../resources/'+u.pathname.split('/')[1]+'/ui/'+file,import.meta.url);
    if(fs.existsSync(name)){res.writeHead(200,{'Content-Type':types[file.split('.')[1]]+';charset=utf-8','Cache-Control':'no-store'});res.end(fs.readFileSync(name));return;}
  }
  res.writeHead(404);res.end();
});
server.listen(0,'127.0.0.1',()=>console.log('http://127.0.0.1:'+server.address().port+'/showroom'));
setTimeout(()=>server.close(),1200000).unref();

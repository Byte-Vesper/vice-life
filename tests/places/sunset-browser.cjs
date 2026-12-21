// Optional rendering check. Requires Playwright with Chrome. Uses only local sample views.
const {chromium}=require('playwright');
const {pathToFileURL}=require('node:url'),path=require('node:path'),assert=require('node:assert/strict');
const action=(action,choice,label)=>({action,choice,label});
const lobby={phase:'lobby',request_id:'0',title:'The Second Sunset',lines:['Borrowed shoes · No charge'],actions:[action('inviteLane','2','5 min · Bowl with Kit'),action('inviteWalk','2','Evening with Kit'),action('solo','lane','Practice alone · 5 min'),action('solo','diner','Solo evening · 15–20 min')]};
const lines=['left','middle','right'];
const lane={phase:'lane',title:'Sunset Doubles',score:7,revision:2,round:1,session:'sample',request_id:'1',friend:'Kit',frame:1,ball:2,mine:true,pins:[3,6,10],frames:[],role:'spare',
  spare:{left:[2,4,7,8],middle:[1,5,8,9],right:[3,6,9,10]},lines:[],notice:'Frame 1 · 7 down · 7/30',pointer:'left leaves 3 6 10',message:'Your throw · Pick a line',
  actions:[...lines.map(x=>action('roll',x,'Roll '+x)),...lines.map(x=>action('point',x,'Point · '+x)),action('pass','','Hand over this ball'),action('pause','','Pause my seat'),action('leave','','Leave this outing'),action('skip','','Skip to the pier')]};
const pier={phase:'pier',title:'Public pier',revision:8,round:1,score:26,frames:[{points:10},{points:7},{points:9}],friend:'Kit',request_id:'2',sign:true,lines:['Nell · You caught the second one.'],actions:[action('save','','Keep a private view'),action('display','','Offer a shared scorecard'),action('again','','Rematch · Reverse openers'),action('finish','','End my evening')]};
(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true});
 try{
  const page=await browser.newPage({viewport:{width:1280,height:720}});
  const errors=[];page.on('pageerror',e=>errors.push(e.message));
  await page.addInitScript(()=>{window.sent=[];window.fetch=async (url,opt)=>{window.sent.push([url,JSON.parse(opt.body)]);return {ok:true,json:async()=>({ok:true})}}});
  await page.goto(pathToFileURL(path.resolve('resources/vice-places/ui/index.html')).href);
  async function send(type,data){await page.evaluate(([type,data])=>window.dispatchEvent(new MessageEvent('message',{data:{type,data}})),[type,data])}
  async function show(data,name){
   await send('view',data);
   const result=await page.evaluate(()=>{const c=document.querySelector('main'),r=c.getBoundingClientRect(),x=document.querySelector('#inside');return [r.top>=0,r.bottom<=innerHeight,x.scrollWidth<=x.clientWidth,Math.max(0,x.scrollHeight-x.clientHeight)]});
   assert.deepEqual(result.slice(0,3),[true,true,true]);console.log(name,'scroll',result[3]);if(name==='lane')assert.equal(result[3],0);
   if(process.argv.includes('--preview')&&name)await page.locator('main').screenshot({path:'docs/sunset-'+name+'.png'});
  }
  await send('open');await show(lobby,'lobby');await show(lane,'lane');
  assert.equal(await page.locator('.pin:not(.down)').count(),3);
  assert.equal(await page.getByText(/Opening line/).count(),0);
  await page.keyboard.press('ArrowRight');await page.keyboard.press('ArrowRight');await page.keyboard.press('ArrowRight');
  assert.equal(await page.locator(':focus').textContent(),'Roll right');
  await page.setViewportSize({width:360,height:560});
  assert.equal(await page.locator(':focus').textContent(),'Roll right');
  await page.keyboard.press('Enter');await page.keyboard.press('Enter');
  assert.deepEqual(await page.evaluate(()=>window.sent),[['/sunsetAct',{index:3,ticket:'1'}]]);
  await show({...lane,friend:'A long display name on a narrow screen',role:'both',open:{left:[3,6,10],middle:[2,3,10],right:[4,5,7]}});
  await page.keyboard.press('Escape');
  assert.equal(await page.evaluate(()=>window.sent.at(-1)[0]),'/sunsetClose');
  await page.setViewportSize({width:1280,height:720});
  await show(pier,'pier');await show({...pier,shared:true});
  assert.equal(await page.getByText(/Two stars/).count(),1);
  await show(pier);assert.equal(await page.getByText(/Two stars/).count(),0);
  const club={phase:'club',title:'The One Pin Club',panel:'bonus',session:'bonus',revision:1,request_id:'55',lines:['Your friend has the pin number. Ask them to point.'],role:'bowler',message:'One ball · You’re throwing',spare:lane.spare,actions:[...lines.map(l=>action('clubRoll',l,'Roll '+l)),action('clubLater','','Back to regular bowling'),action('clubTrash','tag','Forget this memory…')]};
  await show(club,'club-return');
  assert.equal(await page.locator('.digit').count(),0);
  assert.equal(await page.locator('.clueline').count(),1);
  await page.keyboard.press('ArrowRight');await page.keyboard.press('ArrowRight');
  assert.equal(await page.locator(':focus').textContent(),'Roll middle');
  await page.keyboard.press('Enter');await page.keyboard.press('Enter');
  assert.equal(await page.evaluate(()=>window.sent.filter(x=>x[1].ticket==='55').length),1);
  await show({...club,number:5,role:'caller',message:'You threw last time. Call the pin.',spare:undefined,lines:['One pin is up. Your friend has the return lines.'],actions:[action('clubPoint','','Point to pin 5'),...club.actions.slice(3)]},'club-call');
  assert.equal(await page.locator('.digit').textContent(),'5');assert.equal(await page.locator('.clueline').count(),0);
  assert.equal(await page.locator('.deck .up').count(),1);assert.equal(await page.locator('.deck .up').textContent(),'5');
  const clip={phase:'club',panel:'clip',title:club.title,number:5,result:'hit',original:29,headline:'Local pin retires after two nights on the job',message:'Clean hit! Make a wish.',lines:['Nell · Took you two nights to blow it out.'],actions:[action('clubDown','tag','Take down for both'),action('clubClose','','Back to bowling'),action('clubTrash','tag','Forget this memory…')]};
  await show(clip,'club-chronicle');
  assert(await page.locator('.candle').isVisible());
  await show({...clip,result:'miss',headline:'Diner hires its first employee with no arms',message:'Still standing! Nell hired the pin.',lines:['Nell · I had to give it a job. It’s here more than I am.']},'club-miss');
  assert(await page.locator('.badge').isVisible());
  await page.setViewportSize({width:360,height:560});await show(clip);await show(club);
  assert.equal(await page.locator('.digit,.news,.candle:visible').count(),0);
  await send('hide');assert(await page.locator('body').isHidden());assert.deepEqual(errors,[]);
  console.log('PASS: Sunset scorecard keyboard, focus, resize, privacy, display withdrawal and double input');
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

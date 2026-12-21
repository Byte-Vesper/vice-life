// Optional offline layout test against the shipped board. No player or server data.
const assert=require('node:assert/strict');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const {chromium}=require('playwright');
(async()=>{
  const browser=await chromium.launch({channel:'chrome',headless:true});
  try{
    for(const [width,height] of [[1280,720],[1920,1080],[960,540]]){
      const page=await browser.newPage({viewport:{width,height}});
      const errors=[];
      page.on('pageerror',e=>errors.push(e.message));
      await page.goto(pathToFileURL(path.resolve('resources/coop-repo/ui/index.html')).href);
      const act=(id,label,style)=>({id,label,style});
      const transfer={name:'West Vice-Dale 247',service:{name:'Southside Xero',first:1700,remaining:1200},metres:2400};
      const vehicle={tank:25,plate:'SC042 27',seen:true,before:97};
      const actions=[act('fuel','Go direct · Skip fuel stop'),act('story','Story calls'),act('yard','Southside'),act('locker','Locker'),act('pair_2_1','Mark pickup + invite Riley','primary'),act('solo','Mark pickup · Solo')];
      const plan={phase:'board',stamp:'a',order:1,admin:true,transfer,award:125,actions,objective:'Stand where you want the car, facing the road. Leave 8 m clear around you.'};
      const pump={...plan,phase:'returning',stamp:'b',role:'driver',object:42,bay:transfer.service,vehicle,elapsed:71,fuelStop:true,distance:7,objective:'Tap the horn to fill up. Company fuel is included.',actions:[act('refuel','Fill tank · Included','primary'),act('cancel','Cancel transfer','danger')]};
      const receipt={id:42,order:1,transfer:transfer.name,vehicle:{...vehicle,station:'Southside Xero',after:93,doors:0,windows:1},base:1250,rush:150,total:1400,seconds:193,shares:[{name:'Morgan',role:'driver',amount:700,rep:125},{name:'Riley',role:'spotter',amount:700,rep:125}]};
      const finish={phase:'complete',stamp:'c',order:1,receipt,objective:'Handoff complete. Compare credits or take another call.',actions:[act('drive','Next transfer','primary'),act('locker','Crew locker')]};
      const roadside={...plan,stamp:'rs',transfer:{name:transfer.name,roadside:true,metres:2140},actions:[...actions.slice(1),act('roadside','Switch to regular transfer')]};
      const service={...pump,stamp:'work',transfer:roadside.transfer,phase:'boarding',fuelStop:false,roadside:true,vehicle:{plate:'SC042 27',tank:0},work:{kind:'rescue'},hold:2,duration:4,objective:'Priming the fuel system. Stay still on foot.',actions:[act('cancel','Cancel transfer','danger')]};
      for(const [key,s,pattern] of [['roadside',roadside,/Empty tank/],['work',service,/Service · 2s/],['plan',plan,/Skip fuel stop/],['fill',pump,/Fill tank/],['pump',pump,/SC042 27/],['slip',finish,/97% → 93%/]]){
        await page.evaluate(({data,hide})=>{
          window.dispatchEvent(new MessageEvent('message',{data:{type:'open',data}}));
          if(hide)window.dispatchEvent(new MessageEvent('message',{data:{type:'close'}}));
        },{data:s,hide:key==='pump'||key==='work'});
        const area=page.locator(key==='pump'||key==='work'?'#hud':'#board');
        assert.match(await area.innerText(),pattern);
        assert.doesNotMatch(await area.innerText(),/undefined|NaN|Unable to read/);
        const rect=await area.boundingBox();
        assert(rect.x>=0 && rect.y>=0 && rect.y+rect.height<=height+1 && rect.x+rect.width<=width+1,key);
        assert(await area.evaluate(el=>el.scrollWidth<=el.clientWidth+1 && el.scrollHeight<=el.clientHeight+1),'outer overflow '+key);
        assert(await page.locator('#scroll').evaluate(el=>el.scrollWidth<=el.clientWidth+1),'inner overflow '+key);
        if(width===1920 && process.env.VICE_PREVIEWS)await area.screenshot({path:path.join(process.env.VICE_PREVIEWS,key+'.png')});
      }
      assert.deepEqual(errors,[]);
      await page.close();
      console.log('PASS: Suncoast route, fuel HUD, fallback and inspection at '+width+'x'+height);
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

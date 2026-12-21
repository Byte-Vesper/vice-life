// Optional Chrome test. All catalog data and requests are local fixtures.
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
      await page.clock.install({time:new Date('2026-01-10T12:00:00Z')});
      await page.addInitScript(()=>{
        window.GetParentResourceName=()=>'local-test';
        window.calls=[];
        window.fetch=async(url,opts)=>{
          window.calls.push({route:url.split('/').pop(),...JSON.parse(opts.body)});
          return {ok:true,json:async()=>({ok:true})};
        };
      });
      await page.goto(pathToFileURL(path.resolve('resources/dealership/ui/index.html')).href);
      const send=data=>page.evaluate(data=>window.dispatchEvent(new MessageEvent('message',{data})),data);
      const state={nearby:true,cash:11800,owned:[{name:'Sentinel',category:'Owned',price:3500}],purchaseEnabled:true,
        cars:Array.from({length:34},(_,i)=>({name:i===29?'Dominator':'Car '+i,category:'Muscle',price:6000}))};
      const quote=async(amount,id)=>{
        const last=await page.evaluate(()=>window.calls.filter(x=>x.route==='quote').at(-1));
        await send({type:'dealer-quote',data:{session:last.session,request:last.request,quote:{action:last.action,name:last.name,cash:11800,amount,seconds:30,id}}});
      };
      const click=selector=>page.locator(selector).click({timeout:3000});
      const count=route=>page.evaluate(r=>window.calls.filter(x=>x.route===r).length,route);
      const checkBox=async(stage)=>{
        const modal=page.locator('.trade');
        const box=await modal.boundingBox();
        assert(box&&box.y>=0&&box.y+box.height<=height&&box.x>=0&&box.x+box.width<=width);
        assert(await modal.evaluate(x=>x.scrollWidth<=x.clientWidth));
        if(process.env.VICE_PREVIEWS&&width===1280){
          await page.locator('#panel').screenshot({path:path.join(process.env.VICE_PREVIEWS,'review-'+stage+'.png')});
        }
      };
      await send({type:'dealer-loading',session:1,canType:false});
      await send({type:'dealer-state',state});
      const button=page.locator('.car').filter({hasText:'Dominator'}).locator('button');
      await button.click();
      const y=await page.locator('#results').evaluate(e=>e.scrollTop);
      assert(y>0);
      await page.clock.fastForward(8500);
      assert(await page.locator('#renew').isVisible());
      await click('#renew');await quote(6000,'old');
      await page.clock.fastForward(26100);await checkBox('soon');
      assert(await page.locator('#offer-window').getAttribute('data-urgent')==='true');
      await page.clock.fastForward(4800);await checkBox('expired');
      assert(await page.locator('#renew').isVisible());
      assert.equal(await count('confirm'),0);
      await click('#renew');await quote(6250,'new');
      assert.equal(await page.locator('#after').textContent(),'$5,550');
      assert.equal(await page.locator('#changed-price').textContent(),'Price changed from $6,000 to $6,250.');
      await checkBox('revised');
      await page.keyboard.press('Escape');
      assert(await button.evaluate(e=>document.activeElement===e));
      assert.equal(await page.locator('#results').evaluate(e=>e.scrollTop),y);
      await button.click();await page.clock.fastForward(1000);await quote(6250,'chosen');
      await click('#commit');
      await send({type:'dealer-state',state:{...state,trade:{action:'buy',status:'pending',name:'Dominator',amount:6250}}});
      await checkBox('pending');
      await click('#review-status');
      assert.equal(await count('confirm'),1);assert.equal(await count('status'),1);
      assert.equal(await page.evaluate(()=>window.calls.find(x=>x.route==='confirm').quote),'chosen');
      await send({type:'dealer-state',state:{...state,cash:5550,trade:{action:'buy',status:'committed',name:'Dominator',amount:6250}}});
      assert.equal(await page.locator('#commit').textContent(),'Saved');
      await click('#cancel');
      assert.equal(await page.locator('#results').evaluate(e=>e.scrollTop),y);
      await page.keyboard.press('Escape');
      assert(await page.locator('#panel').isHidden());
      assert.deepEqual(errors,[]);
      console.log('PASS: '+width+'x'+height+' quote recovery, scroll and focus, revised total, one confirmation, status and Escape');
      await page.close();
    }
  }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

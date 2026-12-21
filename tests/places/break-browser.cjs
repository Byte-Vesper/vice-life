// Headless, fixture-only checks, with no game process or network.
const assert = require('node:assert/strict');
const path = require('node:path');
const { pathToFileURL } = require('node:url');
const { chromium } = require('playwright');
(async () => {
  const browser=await chromium.launch({channel:'chrome',headless:true});
  try {
    for(const [width,height] of [[1280,720],[1920,1080],[960,540]]) {
      const page=await browser.newPage({viewport:{width,height}});
      const errors=[];
      page.on('pageerror',e=>errors.push(e.message));
      await page.addInitScript(()=>{
        window.GetParentResourceName=()=>'fixture';
        window.calls=[];
        window.fetch=async(url,opts)=>{
          window.calls.push(url.split('/').pop());
          return {ok:true,json:async()=>({ok:true})};
        };
      });
      const open=mod=>page.goto(pathToFileURL(path.resolve('resources/'+mod+'/ui/index.html')).href);
      const send=data=>page.evaluate(d=>window.dispatchEvent(new MessageEvent('message',{data:d})),data);
      const capture=async file=>{
        const panel=page.locator('#panel');
        const box=await panel.boundingBox();
        assert(box && box.x>=-1 && box.y>=-1 && box.x+box.width<=width+1 && box.y+box.height<=height+1);
        assert(await panel.evaluate(el=>el.scrollWidth<=el.clientWidth+1));
        assert.deepEqual(await page.evaluate(()=>window.calls),[]);
        if(process.env.VICE_PREVIEWS && width===1280)
          await panel.screenshot({path:path.join(process.env.VICE_PREVIEWS,file+'.png')});
      };
      await open('friends-wardrobe');
      await send({type:'look-open',section:'fitting'});
      await send({type:'look-clothing',gender:2,fitting:true});
      await send({type:'look-saved',data:{looks:[],bag:{owned:{}}}});
      assert(await page.locator('#clothing').isVisible());
      assert.equal(await page.locator('#collection').inputValue(),'shop');
      assert.equal(await page.locator('#garment-controls > *').count(),3);
      assert(await page.locator('#checkout').isHidden());
      const preview=page.locator('#preview-outfit');
      assert(await preview.evaluate(el=>el.getBoundingClientRect().bottom<=el.parentElement.getBoundingClientRect().bottom+1),'Preview action clipped at '+height);
      await capture('fitting');
      await send({type:'look-preview',ready:true,clothing:true,message:'Review mannequin',items:[]});
      assert(await page.locator('#fitting').isVisible());
      assert(await page.locator('#outfit-check').isVisible());
      await page.keyboard.press('Escape');
      assert(await page.locator('#panel').isHidden());
      await open('dealership');
      await send({type:'dealer-loading',query:'dominator',session:44,canType:true});
      await send({type:'dealer-state',state:{nearby:false,cash:8750,owned:[],purchaseEnabled:true,
        distance:75,dealer:'Local Autos',cars:[{name:'Dominator9',category:'Muscle',price:6500},
          {name:'Dominator',category:'Muscle',price:6000},{name:'Banshee',category:'Sports',price:9500}]}});
      assert.equal(await page.locator('.car').count(),2);
      assert.equal(await page.locator('.car h2').first().textContent(),'Dominator');
      assert(await page.locator('#confirm').isHidden());
      assert.equal(await page.evaluate(()=>document.activeElement.id),'buy-tab');
      await capture('find-car');
      await page.keyboard.press('Escape');
      assert(await page.locator('#panel').isHidden());
      assert.deepEqual(errors,[]);
      console.log('PASS: '+width+'x'+height+' fitting, car match, no edits or trades, Escape');
      await page.close();
    }
  } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});

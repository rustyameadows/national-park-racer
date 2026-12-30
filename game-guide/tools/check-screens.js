// Run against a local Game Guide tab with Playwright CLI run-code.
// Only this disposable page sees the simulated clipboard.
async page=>{
  const base=new URL(page.url()).origin+'/interface/';
  const go=path=>page.goto(base+path,{waitUntil:'load'});
  const review=key=>'screens/'+key+'/';
  const click=selector=>page.locator(selector).click();
  const check=(ok,message)=>{if(!ok)throw Error(message+' at '+page.url())};
  const errors=[];
  page.setDefaultTimeout(9000);
  page.on('pageerror',error=>errors.push(error.message));
  page.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+r.url())});
  await page.addInitScript(()=>{
    Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async text=>{window.copied=text}}});
  });
  const dimensions=async(width,height)=>{
    await page.setViewportSize({width,height});
    await page.evaluate(()=>document.fonts.ready);
    check(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'Page overflows at '+width);
  };
  const visible=selector=>page.locator(selector+':visible').count();
  await go('');
  await dimensions(1440,900);
  const catalog=await page.evaluate(()=>window.bookIndex.find(p=>p.path==='/interface/').subjects.filter(s=>s.path));
  const count=await visible('.screen-card');
  check(count>1&&catalog.length>count,'Screen index');
  await click('[data-category=split]');
  check(await visible('.screen-set')===1&&await visible('#screen-players')===1,'Group filter');
  await page.reload();
  check(await visible('.screen-set')===1,'Reload filter');
  await dimensions(390,810);
  await page.selectOption('.screen-filters select','freestyle');
  check(await visible('#screen-passport')===1&&await visible('#screen-players')===0,'Compact filter');
  await page.goBack();
  check(await visible('#screen-players')===1,'Filter history');
  await click('#screen-players');
  await click('.review-tabs a[href$="/players-mixed/"]');
  check(page.url()===base+review('players-mixed'),'Mixed controllers');
  await click('.all-screens');
  // Wait for the deferred keyboard handlers on each destination.
  await page.waitForLoadState('load');
  check(await visible('.screen-card')===count,'All screens after filtered browsing');
  await page.keyboard.press('/');
  await page.fill('#finder input','Zero 2 driving');
  await click('#finder a[href$="/controls-compact/"]');
  check(page.url()===base+review('controls-compact'),'Search opens the right state');
  await page.locator('#mark').waitFor({state:'visible'});
  await page.keyboard.press('ArrowRight');
  await page.waitForURL(base+review('tester'));
  await page.keyboard.press('ArrowLeft');
  await page.waitForURL(base+review('controls'));

  await dimensions(1440,920);
  await go(review('desk-zero-2'));
  await page.evaluate(()=>document.fonts.ready);
  const box=page.locator('.screen-canvas');
  const frame=page.locator('.screen-image');
  const mark=page.locator('.selection');
  await click('#mark');
  const rect=await frame.boundingBox();
  const point=(x,y)=>[rect.x+rect.width*x,rect.y+rect.height*y];
  await page.mouse.move(...point(.35,.8));
  await page.mouse.down();
  await page.mouse.move(...point(.46,.93),{steps:6});
  await page.mouse.up();
  check(await mark.isVisible(),'Drag to mark a box');
  const link=page.url();
  const coords=link.split('#pin=').at(-1).split(',').map(Number);
  check(coords.length===4&&[1344,1728,422,281].every((v,i)=>Math.abs(coords[i]-v)<6),'4K coordinates');
  await click('#copy-screen');
  check(await page.evaluate(()=>window.copied)===link,'Marked link');
  await page.fill('#note','Please check this button.');
  await click('#copy-note');
  const note=await page.evaluate(()=>window.copied);
  check(note.includes(link)&&note.includes('Please check this button.')&&note.includes('Zero 2'),'Copy note');
  check(page.url()===link,'Notes stay out of URLs');
  await go(review('camera'));
  await dimensions(390,850);
  await page.goto(link);
  await page.evaluate(()=>document.fonts.ready);
  check(await mark.isVisible()&&await page.inputValue('#note')==='','Mark restores without draft text');
  const r=await frame.boundingBox(),m=await mark.boundingBox();
  check(Math.abs(m.x-r.x-r.width*.35)<1&&Math.abs(m.y-r.y-r.height*.8)<1,'Mark after width change');
  await click('#actual');
  check((await frame.boundingBox()).width===3840,'Native zoom');
  check(Math.abs((await mark.boundingBox()).width-coords[2])<1,'Zoomed box');
  const left=()=>box.evaluate(b=>b.scrollLeft);
  const initial=await left(),viewport=await box.boundingBox();
  await page.mouse.move(viewport.x+80,viewport.y+60);
  await page.mouse.down();
  await page.mouse.move(viewport.x+35,viewport.y+60,{steps:4});
  await page.mouse.up();
  check(Math.abs(await left()-initial-45)<2,'Drag pan');
  await page.keyboard.press('Escape');
  check((await frame.boundingBox()).width<390,'Escape fits the screen');
  await click('#clear-mark');
  check(!page.url().includes('#')&&!await mark.isVisible(),'Clear');
  await click('#mark');
  await page.keyboard.press('ArrowRight');
  await page.keyboard.press('Enter');
  check(page.url().endsWith('#pin=1960,1080'),'Keyboard pin');
  await click('#clear-mark');
  await click('#mark');
  await frame.click({position:{x:40,y:22}});
  check(/#pin=\d+,\d+$/.test(page.url()),'Single click pin');
  await dimensions(320,700);
  await go(review('race')+'#pin=3841,30');
  check(!await mark.isVisible(),'Reject out-of-bounds pin');
  await go(review('race')+'#pin=321,123');
  await dimensions(320,700);
  await page.evaluate(()=>{document.documentElement.dir='rtl'});
  await dimensions(390,820);
  check(await mark.isVisible(),'RTL preserves image coordinates');
  await go('');
  await dimensions(320,660);
  await dimensions(760,900);
  await dimensions(980,700);
  await dimensions(1536,850);
  await page.evaluate(()=>{document.documentElement.style.fontSize='200%'});
  await dimensions(1280,850);
  // Exercise the real files in the reader. A preview in place of a 4K frame
  // or a misplaced mark can still produce a perfectly valid static link.
  const seen=new Set();
  await page.setViewportSize({width:320,height:680});
  for(const {path} of catalog){
    await page.goto(new URL(path+'#pin=1642,1327,300,140',base).href);
    const state=await page.evaluate(async()=>{
      const image=document.querySelector('.screen-image img');
      await Promise.all([document.fonts.ready,image.decode()]);
      const pin=document.querySelector('.selection').getBoundingClientRect();
      const frame=image.getBoundingClientRect();
      return {
        source:image.getAttribute('src'), width:image.naturalWidth, height:image.naturalHeight,
        fits:document.documentElement.scrollWidth<=innerWidth+1,
        offset:Math.abs(pin.x-frame.x-frame.width*1642/3840)+Math.abs(pin.y-frame.y-frame.height*1327/2160),
        visible:pin.width>0&&pin.height>0
      };
    });
    check(state.fits&&state.visible&&state.offset<1,'Marked view in a narrow browser');
    check(state.width===3840&&state.height===2160&&!seen.has(state.source),'Distinct 4K screen');
    seen.add(state.source);
  }
  await page.setViewportSize({width:3840,height:2160});
  for(const key of ['desk','controls-compact','tester-choose','tester-pro-3','tester-match','postcards','freestyle-land','split-race','itinerary','race','players-mixed','race-map','race-pause-pro-3','visit-pause','visit-pause-pro-3','visit-pause-zero-2']){
    await go(review(key));
    await page.evaluate(()=>document.fonts.ready);
    const r=await frame.boundingBox();
    check(r.y+r.height<=2160&&Math.abs(r.width/r.height-16/9)<.01,'Entire image visible at 4K');
  }
  check(!errors.length,errors.join(' / '));
  return {screens:count,views:catalog.length,filters:true,search:true,zoom:true,annotations:true,errors};
}

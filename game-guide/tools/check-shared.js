// Run in an empty Playwright profile against the public Guide or a test export.
async page=>{
  const base=new URL(page.url()).origin,errors=[],seen=[];
  const check=(value,detail)=>{if(!value)throw Error(detail+' at '+page.url())};
  page.setDefaultTimeout(20000);
  page.on('pageerror',e=>errors.push(e.message));
  page.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+r.url())});
  const go=async(path)=>{
    const response=await page.goto(base+path,{waitUntil:'domcontentloaded'});
    check(response?.ok()&&page.url()===base+path,'Route');
    await page.locator('main').first().waitFor();
    await page.evaluate(()=>document.fonts.ready);
    check(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'Width');
    seen.push(await page.title());
  };
  const media=async selector=>{
    await page.locator(selector).first().waitFor({state:'attached'});
    const sizes=await page.locator(selector).evaluateAll(async images=>Promise.all(images.map(async image=>{
      if(image.nodeName==='image'){
        const img=new Image();img.src=image.getAttribute('href');image=img;
      }
      image.loading='eager';
      await image.decode();
      return image.naturalWidth;
    })));
    check(sizes.every(n=>n===3840),'4K image '+sizes);
  };
  await page.setViewportSize({width:1380,height:950});
  await go('/');
  check((await page.title()).includes('Game Guide'),'Guide title');
  await media('main img[width="3840"]:not([loading="lazy"])');
  await go('/interface/icons/#icon-flag.checkered.2.crossed');
  await media('dialog[open] .real-use image');
  const entries=await page.locator('.sample').count();
  check(entries>0,'Icons');
  await page.click('dialog .real-use');
  await page.waitForURL(/\/interface\/screens\/desk\/#pin=/);
  await media('.screen-image img');
  await page.setViewportSize({width:390,height:844});
  await go('/interface/type-study/race-setup/');
  await media('img[data-version]');
  await go('/world/trips/blue-ridge-run/');
  await go('/characters/dash/');
  await page.locator('video').first().evaluate(v=>{v.muted=true;v.preload='auto';v.load()});
  await page.waitForFunction(()=>document.querySelector('video').readyState>=2);
  const clip=await page.locator('video').first().evaluate(async v=>{
    await v.play();
    v.currentTime=v.duration*.66;
    await new Promise(resolve=>v.addEventListener('seeked',resolve,{once:true}));
    v.pause();
    return [v.videoWidth,v.videoHeight,Math.round(v.currentTime*100)/100];
  });
  check(clip[0]===3840&&clip[1]===2160&&clip[2]>0,'4K film seek');
  check(!errors.length,errors.slice(0,3).join(', '));
  return {seen,entries,clip,errors};
}
// Playwright CLI run-code on the local Game Guide. Keep writes in this tab.
async page=>{
  const origin=new URL(page.url()).origin;
  const root='/interface/type-study/';
  const errors=[],files=new Set(),views=new Set();
  const check=(ok,message)=>{if(!ok)throw Error(message+' at '+page.url())};
  page.setDefaultTimeout(8000);
  page.on('pageerror',e=>errors.push(e.message));
  page.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+r.url())});
  await page.addInitScript(()=>{
    Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async t=>{window.copied=t}}});
  });
  const active=()=>page.getAttribute('[aria-pressed=true][data-look]','data-look');
  const ready=()=>page.evaluate(async()=>{
    await Promise.all([document.fonts.ready,...[...document.images].map(i=>i.decode())]);
  });
  const show=async(width,height)=>{
    await page.setViewportSize({width,height});
    await page.evaluate(()=>document.fonts.ready);
    check(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),'Overflow at '+width);
  };
  await page.goto(origin+'/interface/');
  await page.click('#type-study');
  await page.waitForURL(origin+root);
  const paths=await page.locator('#sample option').evaluateAll(opts=>opts.map(o=>o.value));
  check(paths.length===5,'Screen count');
  for(const path of paths){
    await page.goto(origin+path);
    await ready();
    check(await active()==='a'&&await page.inputValue('#sample')===path,'Default selection');
    for(const [width,height] of [[320,700],[482,840],[760,800],[1440,900],[3840,2160]]){
      await show(width,height);
      const image=await page.locator('.screen-canvas').boundingBox();
      check(image.y+image.height<=height&&Math.abs(image.width/image.height-16/9)<.01,'Full frame at '+width);
    }
    await show(482,840);
    for(const k of ['current','a','b']){
      await page.click('[data-look='+k+']');
      const img=await page.evaluate(()=>{
        const displayed=[...document.querySelectorAll('img[data-version]:not([hidden])')];
        const image=displayed[0];
        return {src:image.src,ready:displayed.length===1&&image.naturalWidth===3840&&image.naturalHeight===2160&&
          image.src===document.querySelector('.image-tools a').href&&image.dataset.version===
          document.querySelector('[data-look][aria-pressed=true]').dataset.look};
      });
      check(img.ready&&await active()===k&&!files.has(img.src),'Edition and full-size link for '+k);
      files.add(img.src);
    }
    const details=await page.locator('#detail option').evaluateAll(opts=>opts.map(o=>o.value));
    check(details.length===4,'Detail count');
    for(const id of details){
      await page.selectOption('#detail',id);
      const match=await page.evaluate(()=>{
        const selected=document.querySelector('#detail').selectedOptions[0];
        const crops=[...document.querySelectorAll('[data-crop]')];
        return crops.length===3&&crops.every(crop=>{
          const key=crop.dataset.crop,svg=crop.querySelector('svg');
          return svg.getAttribute('viewBox')===selected.dataset.rect&&svg.getBoundingClientRect().height>20&&
            crop.querySelector('image').getAttribute('href')===document.querySelector('[data-version='+key+']').getAttribute('src')&&
            crop.querySelector('figcaption span').textContent===selected.dataset[key];
        });
      });
      check(match,'Matching close-ups for '+id);
      views.add(page.url());
      await show(320,690);
    }
  }
  check(files.size===15&&views.size===20,'Unique images and detail links');
  await page.goto(origin+root+'race/?look=b&detail=position');
  await show(1250,900);
  await ready();
  check(await active()==='b'&&await page.inputValue('#detail')==='position','Direct edition link');
  await page.click('#mark');
  const rect=await page.locator('.screen-image').boundingBox();
  await page.mouse.move(rect.x+rect.width*.87,rect.y+rect.height*.79);
  await page.mouse.down();
  await page.mouse.move(rect.x+rect.width*.95,rect.y+rect.height*.91,{steps:6});
  await page.mouse.up();
  check(await page.inputValue('#detail')==='mark'&&page.url().includes('#pin='),'Box follows marker');
  const viewBox=()=>page.getAttribute('.close-ups svg','viewBox');
  const windowBefore=await viewBox(),pin=new URL(page.url()).hash;
  await page.click('#actual');
  const viewport=()=>page.locator('.screen-canvas').evaluate(el=>[el.scrollLeft,el.scrollTop].join());
  const previous=await viewport();
  for(const key of ['c','a','b']){
    await page.keyboard.press(key);
    check(await active()===(key==='c'?'current':key)&&await viewport()===previous&&
      await viewBox()===windowBefore&&new URL(page.url()).hash===pin,'Switch at 1:1');
  }
  await page.fill('#note','Compare a, b and c');
  await page.press('#note','Enter');
  const copied=await page.evaluate(()=>window.copied);
  check(copied.includes('B · Travel print')&&copied.includes('Compare a, b and c')&&
    copied.endsWith(page.url())&&!page.url().includes('Compare'),'Copy reference');
  await page.reload();
  await show(390,800);
  check(await active()==='b'&&await page.inputValue('#note')===''&&await viewBox()===windowBefore,'Restore mark at new width');
  await page.selectOption('#detail','timer');
  await page.reload();
  check(await page.inputValue('#detail')==='timer'&&new URL(page.url()).hash===pin,'Preset beside a pin');
  await page.selectOption('#detail','mark');
  await page.reload();
  check(await viewBox()===windowBefore,'Resume custom close-up');
  await page.click('#clear-mark');
  check(!page.url().includes('#pin')&&await page.locator('#detail option').count()===4,'Clear point or box');
  await page.keyboard.press('ArrowRight');
  await page.waitForURL(origin+root+'fieldbook/?look=b');
  await page.selectOption('#sample',root+'itinerary/');
  await page.waitForURL(origin+root+'itinerary/?look=b');
  await page.click('a[rel=prev]');
  await page.waitForURL(origin+root+'race-setup/?look=b');
  await page.goto(origin+root+'?look=none&detail=none#pin=3840,2160');
  check(await active()==='a'&&await page.inputValue('#detail')==='actions'&&
    !await page.locator('.selection').isVisible(),'Unknown choices and invalid mark');
  await page.goto(origin+root+'#pin=3839,2159');
  const [x,y,w,h]=(await viewBox()).split(' ').map(Number);
  check(x+w===3840&&y+h===2160,'Edge point stays inside image');
  check(!errors.length,errors.join(' / '));
  return {screens:paths.length,images:files.size,closeups:views.size,markedLinks:true,zoom:true,errors};
}

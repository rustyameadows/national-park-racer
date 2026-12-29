// Run with @playwright/cli run-code --filename tools/check-atlas.js against
// the local book. Intercept copy in this test tab to preserve the clipboard.
async page=>{
  const base=new URL('/world/',page.url());
  const errors=[],report={};
  const check=(pass,what)=>{if(!pass)errors.push(what)};
  const go=path=>page.goto(new URL(path,base).href,{waitUntil:'domcontentloaded'});
  page.on('pageerror',e=>errors.push('Page error '+e.message));
  page.on('response',r=>{if(r.status()>=400)errors.push([r.url(),r.status()])});
  await page.setViewportSize({width:1440,height:930});
  await go('');
  const target=page.locator('.plate svg a');
  const getMap=()=>page.locator('.map-panel:not([hidden])');
  for(const key of ['trips','courses','areas']){
    await page.locator('[data-map="'+key+'"]').click();
    const panel=getMap();
    check(await panel.getAttribute('id')==='map-'+key,key);
    const n=await panel.locator('.pin-list a').count();
    check(n===await panel.locator('.plate svg a').count(),key+' marker count');
    await panel.locator('.pin-list a').last().hover();
    check(await panel.locator('.plate svg a').last().evaluate(el=>el.classList.contains('focus-pin')),key+' pin highlight');
    report[key]=n;
  }
  await page.locator('[data-map="trips"]').click();
  await getMap().locator('.plate svg a').nth(2).locator('circle').click();
  await page.waitForURL('**/trips/canyon-country/');
  await target.nth(2).locator('rect').click();
  await page.waitForURL('**/courses/moki/');
  await page.locator('.story .forward[href*="real-places"]').click();
  await page.waitForURL('**/real-places/#moki-dugway');
  const roundTrip=async(selector)=>{
    await page.evaluate(()=>{
      window.copied='';
      Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async url=>{window.copied=url}}});
    });
    await page.locator(selector+' .copy-view').click();
    const url=await page.evaluate(()=>window.copied);
    check(url.startsWith(base.href)&&url.includes('#'),selector+' copy');
    await go(url);
    report[selector]=new URL(url).search;
  };
  for(const id of ['face','fork','moki']){
    const selector='#view-'+id;
    const pair=page.locator(selector);
    for(const state of ['slide','game','photo','pair']){
      await pair.locator('[data-layout-choice="'+state+'"]').click();
      check(await pair.getAttribute('data-layout')===state,id+' '+state);
      check(await pair.locator('.frame:visible').count()===(['pair','slide'].includes(state)?2:1),id+' views '+state);
    }
    await pair.locator('.frame').first().click();
    const img=page.locator('#viewer .magnify img');
    check((await img.getAttribute('src')).includes('/references/'),id+' field zoom');
    await page.keyboard.press('ArrowRight');
    check((await img.getAttribute('src')).includes('/field/'+id+'.webp'),id+' game zoom');
    await page.keyboard.press('Escape');
    await pair.locator('[data-layout-choice=slide]').click();
    await pair.locator('input').fill('31');
    await roundTrip(selector);
    check(await pair.locator('input').inputValue()==='31' && await pair.getAttribute('data-layout')==='slide',id+' split link');
  }
  const stone=page.locator('.sculpt');
  await stone.scrollIntoViewIfNeeded();
  await page.locator('.sculpt.ready').waitFor();
  const pixels=()=>stone.locator('canvas').evaluate(c=>{
    const p=c.getContext('2d').getImageData(0,0,c.width,c.height);
    let left=0,right=0,checksum=0;
    for(let k=0;k<p.width*p.height;k+=11){
      const lum=p.data[4*k];
      if(lum<148){if(k%p.width<p.width/2)left++;else right++;}
      checksum+=lum*(k%97);
    }
    return [left,right,checksum];
  });
  const [a,b,first]=await pixels();
  check(a>20 && b>a,'visible surfaces');
  await stone.locator('[data-angle="48"]').click();
  await page.waitForFunction(()=>document.querySelector('.sculpt').dataset.rendered==='48');
  check((await pixels())[2]!==first,'turn both');
  await roundTrip('#sculpture');
  await page.locator('.sculpt.ready').waitFor();
  check(await stone.locator('input').inputValue()==='48','sculpture link');
  for(const key of ['course','survey','none','both']){
    await page.locator('[data-trace="'+key+'"]').click();
    check(await page.locator('.trace').getAttribute('data-line')===key,key);
    for(const what of ['course','survey']){
      check(await page.locator('.trace .ground .'+what).isVisible()===(what===key||key==='both'),key+' layer '+what);
    }
  }
  await page.locator('[data-view]').nth(1).click();
  const view=await page.locator('svg.ground').getAttribute('viewBox');
  await page.locator('[data-view]').nth(2).click();
  check(view!==await page.locator('svg.ground').getAttribute('viewBox'),'wind jump focus');
  await page.locator('[data-trace=course]').click();
  await roundTrip('#hidden-valley');
  check(await page.locator('[data-view]').nth(2).getAttribute('aria-pressed')==='true' && await page.locator('.trace').getAttribute('data-line')==='course','aerial link');
  await go('courses/artd/');
  const cursor=page.locator('.runner');
  const x=()=>cursor.getAttribute('cx');
  const start=await x();
  await page.locator('[data-sample]').nth(5).click();
  const pt=await x();
  check(start!==pt && await page.locator('.station').textContent()==='Artists Palette','stage sector');
  await roundTrip('#profile');
  check(pt===await x(),'restore position');
  const paths=await page.evaluate(()=>window.bookIndex.filter(p=>p.chapter==='The World').map(p=>p.path));
  await go('');
  for(const [term,path] of [['Skull Rock','/world/real-places/#view-face'],['Artists Drive','/world/courses/artd/'],['Canyon Country','/world/trips/canyon-country/'],
      ['Grand Staircase','/world/trips/grand-staircase/'],['Bryce Amphitheater','/world/courses/brca/'],
      ['Slickrock camp','/world/courses/lcyn/#slickrock-camp'],['The Hogback','/world/courses/hogb/'],
      ['Waterpocket Fold','/world/courses/burr/'],['Two turns below','/world/courses/burr/#two-turns-below'],
      ['California Dreamin','/world/trips/california-dreamin/'],['California Dreaming','/world/trips/california-dreamin/'],['Bald Hills','/world/courses/redw/'],
      ['Mendocino Headlands','/world/courses/mend/'],['Bixby Creek Bridge','/world/courses/psur/'],
      ['Sequit Point','/world/courses/leoc/'],['Leo Carrillo State Park','/world/courses/leoc/'],
      ['Grand Canyon Country','/world/trips/grand-canyon-country/'],['Grand Canyon National Park','/world/courses/grca/'],
      ['Walnut Canyon','/world/courses/waca/'],['Lava Flow Trail','/world/courses/sucr/'],
      ['Wupatki','/world/courses/wupa/'],['Lipan Point','/world/courses/grca/'],['Grandview','/sound/music/#grandview'],
      ['Loop Road','/world/trips/grand-canyon-country/#loop-road-in-both-directions'],
      ['Hilo Bay','/world/courses/hilo/'],['Hawaii Volcanoes','/world/courses/havo/'],['Peaks of Otter','/world/courses/abbt/'],
      ['Mojave Trails','/world/courses/ambo/'],['Moki Dugway','/world/courses/moki/'],
      ['San Juan Rim','/world/courses/goos/'],['Valley of the Gods','/world/courses/vall/'],
      ['Bridge View Drive','/world/courses/nabr/'],['Rim camp','/world/courses/goos/#rim-camp']]){
    await page.keyboard.press('/');
    await page.locator('#finder input').fill(term);
    check(await page.locator('#finder .results a').first().getAttribute('href')===path,'search '+term);
    await page.keyboard.press('Escape');
  }
  await page.keyboard.press('/');
  await page.locator('#finder input').fill('Blue Ridge Parkway');
  const results=await page.locator('#finder .results a').evaluateAll(as=>as.slice(0,4).map(a=>a.getAttribute('href')+' '+a.querySelector('.park-line')?.textContent));
  for(const [key,state] of [['courses/abbt/','Virginia'],['courses/linn/','North Carolina'],['areas/#peaks-of-otter','Virginia'],['areas/#linn-cove-viaduct','North Carolina']]){
    check(results.includes('/world/'+key+' Blue Ridge Parkway · '+state),'Parkway search '+key);
  }
  check(await page.locator('#finder .results a[href^="/world/courses/"]').evaluateAll(rows=>
    rows.filter(a=>a.pathname!=='/world/courses/').length)===2,'Parkway search included another park');
  await page.keyboard.press('Escape');
  await go('/playing-together/split-screen/');
  await page.locator('.story a[href="/progression/records/#full-trip-bests"]').click();
  await page.waitForURL('**/progression/records/#full-trip-bests');
  const bests=page.locator('[data-gallery]:has(a[href^="/images/records/"])');
  const visibleBest=bests.locator('.frame:not([hidden])');
  for(const name of ['bests','solo-best','split-best']){
    const expected='/images/records/canyon-country-'+name+'.webp';
    check(await visibleBest.getAttribute('href')===expected,'Record slide '+name);
    await visibleBest.click();
    const image=page.locator('#viewer .magnify img');
    await image.waitFor({state:'visible'});
    check(await image.evaluate(async (el,url)=>{
      await el.decode();
      return el.src.endsWith(url)&&el.naturalWidth===3840&&el.naturalHeight===2160;
    },expected),'Open full 4K record '+name);
    await page.keyboard.press('Escape');
    await page.locator('#viewer').waitFor({state:'hidden'});
    await bests.locator('[data-step="1"]').click();
  }
  check((await visibleBest.getAttribute('href')).endsWith('country-bests.webp'),'Return to both times');
  report.tripBests=3;
  report.layouts=0;
  for(const width of [320,482,1120,1440,3840]){
    await page.setViewportSize({width,height:width===3840?2160:860});
    const tests=width===482||width===1440||width===3840?paths:paths.filter(p=>/\/world\/(|(?:map|areas|courses|real-places|trips\/(?:mojave-madness|canyon-country|grand-canyon-country|grand-staircase)|courses\/(?:waca|sucr|wupa|grca|brca|hogb|lcyn|burr|goos|vall|moki|nabr)|courses\/artd|courses\/jotr)\/)$/.test(p));
    for(const path of [...tests,'/progression/records/']){
      await go(path);
      const result=await page.evaluate(async()=>{
        await document.fonts.ready;
        const over=document.documentElement.scrollWidth-window.innerWidth;
        const figure=document.querySelector('.route-study');
        const issues=[];
        if(over>0)issues.push('overflow '+over);
        if(figure){
          const dots=figure.querySelector('.runner');
          const first=dots.getAttribute('cx');
          const range=figure.querySelector('input');
          range.value='533';range.dispatchEvent(new Event('input'));
          if(first===dots.getAttribute('cx')||!range.getAttribute('aria-valuetext'))issues.push('distance control');
          figure.querySelector('[data-sample]:last-child').click();
          if(range.value!=='1000')issues.push('finish');
        }
        const visible=document.querySelectorAll('.map-pair:not([hidden]) .plate');
        for(const plate of visible){
          if(!plate.clientWidth)continue;
          const links=plate.querySelectorAll('a[data-pin]');
          if(!links.length||!Array.from(links).every(a=>a.getBoundingClientRect().width>0))issues.push('pins');
          for(const a of links){
            const row=plate.parentElement.querySelector('ol [data-pin="'+a.dataset.pin+'"]');
            const where=row?.querySelector('.park-line')?.textContent;
            if(!where||!a.getAttribute('aria-label').includes(where)||row.getAttribute('href')!==a.getAttribute('href'))issues.push('pin and row differ '+a.dataset.pin);
          }
        }
        for(const caption of document.querySelectorAll('.map-caption')){
          if(!caption.getClientRects().length)continue;
          const width=caption.querySelector('rect').getBBox().width;
          const text=Array.from(caption.querySelectorAll('text')).filter(t=>t.getClientRects().length);
          if(text.length!==2)issues.push('expected two lines');
          for(const line of text){
            const box=line.getBBox();
            if(box.x<3||box.x+box.width>width-3)issues.push('map label fit '+line.textContent);
          }
        }
        return issues;
      });
      if(result.length)errors.push([width,path,...result]);
      ++report.layouts;
    }
  }
  if(errors.length)throw Error(JSON.stringify(errors.slice(0,20)));
  return report;
}

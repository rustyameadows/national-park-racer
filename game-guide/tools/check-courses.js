// Playwright CLI run-code from a temporary localhost tab. Keep audio muted
// and intercept Copy in this tab, without changing the system clipboard.
async page=>{
  const host=new URL(page.url()).origin;
  const go=path=>page.goto(host+path,{waitUntil:'domcontentloaded'});
  const errors=[],stats={courses:0,weather:0,gallery:0,guides:0,frames:0,solo:0,trips:0};
  const check=(ok,why)=>{if(!ok)errors.push(page.url()+' '+why)};
  page.setDefaultTimeout(15000);
  page.on('pageerror',e=>errors.push(page.url()+' '+e.message));
  page.on('response',res=>{if(res.status()>=400)errors.push(res.url()+' '+res.status())});
  await page.addInitScript(()=>{
    Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async url=>{window.savedLink=url}}});
    document.addEventListener('play',e=>{e.target.muted=true},true);
  });
  await page.setViewportSize({width:3840,height:2160});
  await go('/world/courses/');
  const paths=await page.evaluate(()=>window.bookIndex.filter(p=>['Circuit','Stage'].includes(p.kind)).map(p=>p.path));
  check(paths.length===46,'course roster');
  const cards=selector=>page.locator(selector).evaluateAll(async entries=>Promise.all(entries.map(async a=>{
    const image=a.querySelector('img');
    image.loading='eager';
    await image.decode();
    if(image.naturalWidth!==3840||image.naturalHeight!==2160||!a.querySelector('.park-line')?.textContent.trim())
      throw Error(a.href+' needs a 4K portrait and a park label');
    return a.pathname;
  })));
  const soloCards=await cards('[aria-labelledby=standalone-courses] a.tile');
  check(soloCards.length===6&&new Set(soloCards).size===6,'standalone index');
  const films=[];
  for(const path of paths){
    await go(path);
    const result=await page.evaluate(async()=>{
      await document.fonts.ready;
      const one=(s,el=document)=>el.querySelector(s);
      const all=(s,el=document)=>[...el.querySelectorAll(s)];
      const expect=(ok,why)=>{if(!ok)throw Error(location.pathname+' '+why)};
      const input=(el,n)=>{el.value=n;el.dispatchEvent(new Event('input'))};
      const race=one('#profile'),layer=one('[data-overhead]',race);
      expect(layer.getAttribute('display')==='inline','overhead map');
      one('[data-course-layer=satellite]',race).click();
      expect(!one('[data-map-note]',race).hidden&&layer.getAttribute('display')==='none','aerial layer');
      const rows=JSON.parse(race.dataset.samples),indices=JSON.parse(one('[data-stations]',race).dataset.stations);
      const slides=all('.race-scenes .frame',race);
      const next=one('.race-scenes [data-step="1"]',race);
      for(let j=1;j<=slides.length;j++){
        next.click();
        const i=j%slides.length;
        const current=one('.race-scenes .frame:not([hidden])',race);
        expect(current===slides[i]&&+race.dataset.at===rows[indices[i]][4],'follow photo '+i);
        expect(one('img',current).alt.endsWith(one('.race-reading span:not([aria-hidden])',race).textContent),'caption '+i);
      }
      for(const b of all('[data-sample]',race)){
        b.click();
        expect(all('[data-sample][aria-pressed=true]',race).length===1,'unique position');
        expect(+race.dataset.at===rows[+b.dataset.sample][4],'button and map');
      }
      input(one('input',race),508);
      expect(+race.dataset.at>0&&one('input',race).getAttribute('aria-valuetext').includes('mi'),'profile slider');
      one('.copy-view',race).click();
      const saved=new URL(window.savedLink);
      expect(+saved.searchParams.get('metres')===+race.dataset.at&&saved.searchParams.get('plan')==='satellite','profile link');
      const fold=one('#grid-weather');
      fold.open=true;
      input(one('input',fold),23);
      expect(one('input',fold).getAttribute('aria-valuetext').startsWith('23%'),'weather swipe');
      const grid=all('img',fold);
      await Promise.all(grid.map(async im=>{im.loading='eager';await im.decode()}));
      expect(grid.length===2&&grid.every(im=>im.naturalWidth===3840&&im.naturalHeight===2160),'native weather images');
      const board=one('#explore-paths'),guides=all('[data-guide-stop]');
      if(board){
        expect(guides.length>0,'guide list');
        for(const b of guides){
          b.click();
          input(one('input',board),+b.dataset.total*.65);
          const m=one('.guide-now',board),before=m.getAttribute('cx');
          one('[data-surface=satellite]',board).click();
          expect(!one('.guide-credit',board).hidden&&before===m.getAttribute('cx'),'guide map registration');
          one('[data-focus=close]',board).click();
          const box=one('svg[viewBox]',one('.guide-canvas',board)).viewBox.baseVal;
          expect(m.cx.baseVal.value>=box.x&&m.cx.baseVal.value<=box.x+box.width&&m.cy.baseVal.value>=box.y&&m.cy.baseVal.value<=box.y+box.height,'camera follows drive');
          expect(board.dataset.guide===b.dataset.guideStop&&Math.abs(+board.dataset.distance - +b.dataset.total*.65)<.02,'guide slider');
          expect(one('.guide-intro a',board).hash==='#'+b.dataset.start&&document.getElementById(b.dataset.start),'arrival');
          one('[data-focus=guide]',board).click();
          one('[data-surface=game]',board).click();
        }
        one('[data-focus=area]',board).click();
        expect(all('.guide-pin',board).every(el=>!el.hidden&&el.style.left&&el.style.top),'position free starts');
        if(board.hasAttribute('data-sheet')&&!board.hasAttribute('data-region')){
          const box=one('.guide-canvas svg',board).viewBox.baseVal;
          for(const b of guides)expect(JSON.parse(b.dataset.samples).every(([x,z])=>x>=box.x&&x<=box.x+box.width&&z>=box.y&&z<=box.y+box.height),'entire guide in area');
        }
      }
      expect(document.documentElement.scrollWidth<=innerWidth,'page width');
      return {frames:slides.length,guides:guides.length,solo:!!one('.lap-film')};
    });
    ++stats.courses;
    ++stats.weather;
    stats.gallery+=result.frames;
    stats.guides+=result.guides;
    check(result.solo===soloCards.includes(path),'standalone destination');
    if(result.solo){
      ++stats.solo;
      films.push({path});
      const pair=page.locator('#park-and-course .frame');
      check(await pair.count()===2,'real photograph and race view');
      await pair.first().click();
      await page.keyboard.press('ArrowRight');
      check(await page.locator('#viewer .magnify img').evaluate(async im=>{await im.decode();return im.naturalWidth===3840&&im.naturalHeight===2160}),'native gameplay view');
      await page.keyboard.press('Escape');
      const a=page.locator('.lap-pair a');
      const m=Number(new URL(await a.getAttribute('href'),page.url()).searchParams.get('metres'));
      await a.click();
      check(Number(await page.locator('#profile').getAttribute('data-at'))===m,'trail detail position');
    }else films.push({path,link:await page.locator('.course-film-link').getAttribute('href')});
  }
  check(stats.solo===6&&films.length===46,'six standalone courses and forty itinerary races');
  const reels=new Set();
  for(const {path,link} of films){
    const trip=!!link;
    const url=new URL(link??path+'?frame=181#on-the-course',host);
    const chosen=+url.searchParams.get('frame');
    await go(url.pathname+url.search+url.hash);
    if(trip&&!reels.has(url.pathname)){
      const strip=await cards('.field-itinerary>a');
      const races=films.filter(f=>f.link&&new URL(f.link,host).pathname===url.pathname);
      check(strip.length===4&&races.length===4&&races.every(f=>strip.includes(f.path)),'four linked stop portraits');
      stats.trips++;
    }
    reels.add(url.pathname);
    const target=page.locator('[data-film-stations]');
    const movie=page.locator('.movie:has([data-film-stations]) video');
    await page.waitForFunction(f=>+document.querySelector('[data-frame]').textContent===f,chosen);
    await movie.evaluate(async v=>{
      if(v.seeking||v.readyState<2)await new Promise(resolve=>v.addEventListener('seeked',resolve,{once:true}));
    });
    const info=await movie.evaluate(v=>[v.videoWidth,v.videoHeight,v.duration,v.paused,v.currentTime]);
    const timeline=await target.evaluate(el=>el.dataset.filmStations.split(',').length);
    check(info[0]===3840&&info[1]===2160&&Math.abs(info[2]-timeline/60)<.04&&info[3],'film size, duration or pause');
    check(Math.floor(info[4]*60)===chosen-1,'opening time');
    check(Math.round(60*Number(await page.locator('.coast-cues [aria-current=step]').getAttribute('data-cue')))===chosen-1,'cut start');
    for(const step of (chosen===1?[1,-1]:[-1,1])){
      await page.locator('.film-frames [data-step="'+step+'"]').click();
      await page.waitForFunction(f=>+document.querySelector('[data-frame]').textContent===f,chosen===1?(step>0?2:1):(step<0?chosen-1:chosen));
      const aim=new URL(await target.getAttribute('href'),host);
      check((aim.pathname===path)===(!trip||chosen===1||step>0),'correct course either side of cut');
      stats.frames++;
    }
    await page.locator('.frame-link').click();
    check(await page.evaluate(()=>window.savedLink===location.href),'copy frame');
    const aim=new URL(await target.getAttribute('href'),host);
    check(aim.pathname===path,'map destination');
    await target.click();
    if(trip)await page.waitForURL(aim.href);
    const at=Number(await page.locator('#profile').getAttribute('data-at'));
    check(at===Number(aim.searchParams.get('metres')),'film to map');
    if(!trip)check(await page.locator('video').evaluate(v=>v.paused&&Math.abs(v.currentTime-3)<.025),'preserve paused frame');
  }
  stats.films=reels.size;
  check(stats.films===16,'all ten itineraries and six standalone films');
  for(const slug of ['mojave-madness','blue-ridge-run']){
    await go('/world/trips/'+slug+'/');
    for(const map of ['satellite','relief']){
      await page.locator('#stops [data-map='+map+']').click();
      const shape=page.locator('#stops .map-panel:not([hidden]) .coast-window');
      check(await shape.count()===4,'four local windows');
      check(await shape.evaluateAll(as=>as.every(a=>a.getAttribute('aria-label').includes(' · ')&&a.querySelector('small').textContent.includes(' · '))),'park labels');
    }
  }
  check(stats.trips===10,'all itinerary strips');
  if(errors.length)throw Error(errors.slice(0,16).join('\n'));
  return stats;
}

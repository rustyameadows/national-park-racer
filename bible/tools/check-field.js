// Playwright CLI run-code. Use an isolated tab at the local game bible.
// No system clipboard writes, external navigation or game state changes.
async page=>{
  page.setDefaultTimeout(6000);
  const world=new URL('/world/',page.url());
  const errors=[],report={profiles:0,moments:0,bookmarks:0,sites:0};
  const check=(ok,note)=>{if(!ok)errors.push(note)};
  const visit=async path=>{
    await page.goto(new URL(path,world).href,{waitUntil:'load'});
    await page.evaluate(()=>document.fonts.ready);
  };
  const widthCheck=async label=>check(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),label+' overflow');
  page.on('pageerror',e=>errors.push(e.message));
  page.on('console',e=>{if(e.type()==='error')errors.push(e.text())});
  page.on('response',r=>{if(r.status()>=400)errors.push(r.url())});
  const copy=async root=>{
    await page.evaluate(()=>{
      window.copied='';
      Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async s=>{window.copied=s}}});
    });
    await root.locator('.copy-view').click();
    const str=await page.evaluate(()=>window.copied);
    check(str.startsWith(world.href)&&str.includes('#'),'local link '+str);
    report.bookmarks++;
    await visit(str);
  };
  for(const width of [3840,390,1040]){
    await page.setViewportSize({width,height:width===3840?2160:850});
    await visit('trips/blue-ridge-run/');
    const stops=await page.locator('.field-itinerary a').evaluateAll(links=>links.map(e=>e.href));
    check(stops.length===4,'four local stops');
    await widthCheck('trip');
    for(const stop of stops){
      await visit(stop+'#local-race-options');
      const fig=page.locator('.survey');
      const buttons=fig.locator('[data-choice]');
      check(await buttons.count()===2,stop+' comparison');
      for(let i=0;i<2;i++){
        await buttons.nth(i).click();
        const active=fig.locator('.survey-option:visible');
        const key=await buttons.nth(i).getAttribute('data-choice');
        const summary=async()=>fig.evaluate(e=>({...e.dataset}));
        check((await summary()).line===key,key+' active');
        await widthCheck(key+' '+width);
        const points=active.locator('[data-at]');
        const n=await points.count();
        check(n>=3,key+' observations');
        const marks=await active.locator('[data-mark] circle').evaluateAll(nodes=>nodes.map(node=>{
          const r=node.getBoundingClientRect();
          return [r.x+r.width/2,r.y+r.height/2,r.width];
        }));
        for(const [j,[x,y,d]] of marks.entries()){
          check(d>0&&marks.slice(j+1).every(([X,Y,D])=>Math.hypot(x-X,y-Y)>=(d+D)/2),[key,width,j,'crowded observation']);
        }
        const errorsHere=await active.evaluate(root=>{
          const errors=[];
          const points=JSON.parse(root.dataset.series),moments=JSON.parse(root.dataset.moments);
          const get=s=>root.querySelector(s);
          for(const mark of moments){
            const sample=points[mark.i];
            get('[data-at="'+mark.i+'"]').click();
            if(get('[data-focus]').textContent!==mark.title||get('[data-observation]').textContent!==mark.note)errors.push('note '+mark.title);
            if(!get('[data-evidence]:not([hidden]) a').href.endsWith(mark.source.split(' ')[0]))errors.push('evidence '+mark.title);
            if(get('input').valueAsNumber!==mark.i || +get('[data-runner]').getAttribute('cx')!==sample[1])errors.push('cursor '+mark.title);
          }
          return errors;
        });
        check(!errorsHere.length,[key,...errorsHere]);
        report.moments+=n;
        const input=active.locator('input');
        await input.focus();
        await input.press('End');
        check(await input.inputValue()===await input.getAttribute('max'),key+' end gesture');
        await active.locator('[data-mark="1"] circle').click();
        check(await points.nth(1).getAttribute('aria-pressed')==='true',key+' map click');
        await active.locator('[data-layer="land"]').click();
        await active.locator('[data-zoom]').click();
        check(await active.locator('[data-back="land"]').getAttribute('display')==='inline',key+' relief');
        const original=active.locator('[data-original]');
        if(await original.count())await original.click();
        const selected=await summary();
        check(selected.layer==='land'&&selected.zoom==='close',key+' zoom');
        check(await active.evaluate(root=>{
          const map=root.querySelector('.survey-map').getBoundingClientRect();
          const dot=root.querySelector('[data-runner]').getBoundingClientRect();
          return dot.x+dot.width/2>=map.left&&dot.x+dot.width/2<=map.right&&dot.y+dot.height/2>=map.top&&dot.y+dot.height/2<=map.bottom;
        }),key+' cursor in detail');
        await copy(active);
        check(JSON.stringify(await summary())===JSON.stringify(selected),[key,selected,await summary()]);
        await active.locator('[data-layer="photo"]').click();
        await active.locator('[data-zoom]').click();
        report.profiles++;
      }
      await visit(stop+'#option-'+await buttons.nth(1).getAttribute('data-choice'));
      check(await buttons.nth(1).getAttribute('aria-pressed')==='true','search link '+stop);
    }
    await visit('field-guide/#deck-study');
    const deck=page.locator('.deck-study');
    await deck.locator('[data-deck-point="12190"]').click();
    check((await deck.locator('[data-bank]').textContent()).includes('right'), 'right bank');
    await deck.locator('[data-deck-point="12325"]').click();
    check((await deck.locator('[data-bank]').textContent()).includes('left'), 'left bank');
    await deck.locator('[data-deck-point="12270"]').click();
    check(await deck.locator('[data-gap]').textContent()==='23.21 m','peak height');
    await copy(deck);
    check(await deck.getAttribute('data-at')==='12270','deck station');
    await widthCheck('bridge');
    await visit('archive/');
    const input=page.locator('#find-record');
    await input.fill('Skull Rock');
    const first=page.locator('[data-entry]:visible').first();
    check(await first.getAttribute('data-entry')==='skull','exact name');
    await first.locator('.archive-files summary').first().click();
    check(await first.locator('.archive-paths a:visible').count()>0,'linked file groups');
    await input.fill('Jumbo Rocks 14');
    check((await page.locator('.archive-sites').textContent()).includes('75.54 m'),'site 14');
    await copy(page.locator('.archive-lookup'));
    check(await input.inputValue()==='Jumbo Rocks 14','search saved');
    await input.fill('Abbott Lake');
    check(await page.locator('[data-entry="peaks-of-otter"]').isVisible(),'study alias');
    await input.fill('5140182P0000000');
    const results=page.locator('.archive-records details');
    await results.first().locator('summary').click();
    check((await results.first().locator('pre').textContent()).includes('5140182P0000000'),'inventory search');
    await widthCheck('source');
    report.sites=await page.evaluate(()=>window.parkRegisters.camps.length);
    await input.fill('no-matching-park-is-expected');
    check((await page.locator('.archive-total').textContent()).includes('No results'),'no result');
    await input.fill('');
    check(await page.locator('.archive-group:visible').count()===3,'clear');
  }
  if(errors.length)throw new Error(JSON.stringify(errors));
  return report;
}

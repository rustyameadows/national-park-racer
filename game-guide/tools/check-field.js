// Playwright CLI run-code. Use an isolated tab at the local Game Guide.
// No system clipboard writes, external navigation or game state changes.
async page=>{
  page.setDefaultTimeout(6000);
  const world=new URL('/world/',page.url());
  const errors=[],report={arrivals:0,profiles:0,moments:0,visits:0,bookmarks:0,sites:0};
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
    const motion=page.locator('section[aria-labelledby="four-races-in-motion"]');
    const video=motion.locator('video');
    check(await video.isVisible(),'race film');
    if(width===3840){
      // Buffer one frame in each chapter, including after the final cut.
      await video.evaluate(v=>v.load());
      await page.waitForFunction(()=>document.querySelector('.movie video').readyState>=1);
      check(await video.evaluate(v=>v.videoWidth===3840&&v.videoHeight===2160&&v.duration===10),'movie format');
      for(const at of [1,3,6,9]){
        await video.evaluate((v,t)=>{v.currentTime=t},at);
        await page.waitForFunction(t=>{
          const v=document.querySelector('.movie video');
          return v.readyState>=2&&!v.seeking&&Math.abs(v.currentTime-t)<0.01;
        },at);
      }
    }
    await motion.locator('a[href$="#blue-ridge-at-4k"]').click();
    const timing=page.locator('section[aria-labelledby="blue-ridge-at-4k"]');
    await timing.waitFor({state:'visible'});
    check(await timing.locator('table').first().locator('tbody tr').count()===8,'race timings');
    await timing.locator('#live-races summary').click();
    check(await timing.locator('#live-races tbody tr').count()===8,'display timings');
    await timing.locator('#guided-timing summary').click();
    const guided=timing.locator('#guided-timing tbody a');
    check(await guided.count()===12,'guide timings');
    await widthCheck('4K timing');
    await guided.last().click();
    await page.locator('#viewer').waitFor({state:'visible'});
    check((await page.locator('#viewer img').getAttribute('src')).includes('/arrivals/SMKY-'),'guide opened its arrival');
    await page.keyboard.press('Escape');
    const mountain=[
      ['skyline-drive','SHEN','SHEN',9],['peaks-of-otter','ABBT','ABBT',8],
      ['linn-cove-viaduct','LINN','LINN',7],['great-smoky-mountains','GRSM','SMKY',14]
    ];
    for(const [index,stop] of stops.entries()){
      const [id,race,code,total]=mountain[index];
      check(stop.endsWith('/courses/'+race.toLowerCase()+'/'),'playable race '+race);
      if(width===3840){
        const target=stop+'?study=1#local-race-options';
        await page.goto(new URL('stops/'+id+'/?study=1#local-race-options',world).href);
        await page.waitForURL(target);
      }
      await visit(stop+'#local-race-options');
      const viewsInGame=page.locator('figure.gallery:has(img[src^="/images/arrivals/'+code+'-"])');
      check(await viewsInGame.locator('.frame').count()===total,code+' arrival gallery');
      check(await page.locator('#starts-'+code.toLowerCase()+' li').count()===total,code+' start descriptions');
      for(let j=0;j<total;j++){
        const visible=viewsInGame.locator('a.frame:not([hidden]) img');
        check((await visible.getAttribute('src')).endsWith('/'+code+'-'+j+'.webp'),code+' image '+j);
        await viewsInGame.locator('[data-step="1"]').click();
      }
      const list=page.locator('#starts-'+code.toLowerCase());
      await list.locator('summary').click();
      const links=list.locator('a[data-arrival]');
      check(await links.count()===total,code+' arrival links');
      const viewer=page.locator('#viewer');
      for(let j=total-1;j>=0;j--){
        const link=links.nth(j);
        const fragment='#image-'+code.toLowerCase()+'-'+j;
        check(await link.getAttribute('href')===fragment,fragment+' link');
        await link.click();
        await viewer.waitFor({state:'visible'});
        check((await viewer.locator('img').getAttribute('src')).endsWith('/'+code+'-'+j+'.webp'),fragment+' target');
        await page.keyboard.press('Escape');
        await viewer.waitFor({state:'hidden'});
        check(await link.evaluate(a=>a===document.activeElement),fragment+' focus');
        report.arrivals++;
      }
      await list.locator('summary').click();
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
      const views=page.locator('.visits');
      check((await views.locator('.copy-view').boundingBox()).width<64,'Explore copy button '+stop);
      const options=views.locator('select option');
      for(let k=0;k<await options.count();k++){
        if(await views.locator('select').isVisible())await views.locator('select').selectOption({index:k});
        else await views.locator('[data-visit]').nth(k).click();
        const point=await options.nth(k).getAttribute('value');
        check(await views.locator('[data-scene]:visible').getAttribute('data-scene')===point,'Explore point '+point);
        await widthCheck(point);
        report.visits++;
      }
      const location=await views.getAttribute('data-point');
      await copy(views);
      check(await views.getAttribute('data-point')===location,'restored visit');
      if(stop.endsWith('/grsm/')){
        const valley=page.locator('.valley-study');
        const angle=valley.locator('[data-margin]');
        check((await angle.textContent()).includes('6.99° above'),'south view');
        await valley.locator('[data-aim]').click();
        check((await angle.textContent()).includes('0.10° below'),'forward view');
        await valley.locator('[data-eye="1"]').click();
        check((await angle.textContent()).includes('0.23° above'),'chase view');
        const menu=valley.locator('select');
        for(let k=0;k<await menu.locator('option').count();k++){
          await menu.selectOption({index:k});
          check((await angle.textContent()).includes('km away'),'valley reading '+k);
          await widthCheck('valley '+k);
        }
        await valley.locator('[data-base="land"]').click();
        await valley.locator('input').fill('181');
        const margin=await angle.textContent();
        await copy(valley);
        check(await angle.textContent()===margin&&await valley.getAttribute('data-base')==='land','restored valley');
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
    const initialGroups=await page.locator('.archive-group:visible > h2').allTextContents();
    const input=page.locator('#find-record');
    await input.fill('Skull Rock');
    const first=page.locator('[data-entry]:visible').first();
    check(await first.getAttribute('data-entry')==='skull','exact name');
    await first.locator('.archive-files summary').first().click();
    check(await first.locator('.archive-paths a:visible').count()>0,'linked file groups');
    await input.fill('Jumbo Rocks 14');
    check((await page.locator('.archive-sites').textContent()).includes('75.54 m'),'site 14');
    const results=page.locator('.archive-records details');
    check(await results.count()===13,'site 14 exact source count');
    check((await results.first().textContent()).includes('first-pass/jumbo.csv'),'site survey');
    check((await results.last().textContent()).includes('rec-photos-all.csv'),'site photo register');
    await copy(page.locator('.archive-lookup'));
    check(await input.inputValue()==='Jumbo Rocks 14','search saved');
    for(const [term,count] of [['Indian Cove 13',7],['Indian Cove G13',10],['Sheep Pass 3',8],['Sheep Pass G3',8]]){
      await input.fill(term);
      check(await page.locator('.archive-sites h3').count()===1&&await results.count()===count,'exact site '+term);
    }
    await input.fill('Abbott Lake');
    check(await page.locator('[data-entry="peaks-of-otter"]').isVisible(),'study alias');
    await input.fill('Blue Ridge Parkway');
    for(const [id,state] of [['peaks-of-otter','Virginia'],['linn-cove-viaduct','North Carolina']]){
      const park=page.locator('[data-entry="'+id+'"] .park-line');
      check(await park.isVisible()&&(await park.textContent()).endsWith(' · '+state),'Parkway '+state);
    }
    await input.fill('Hawaii Volcanoes');
    for(const code of ['HAVO','COCR'])check(await page.locator('[data-entry="'+code+'"]').isVisible(),'volcanoes '+code);
    await input.fill('High Sierra');
    for(const [code,park] of [['SEQU','Sequoia National Park'],['KICA','Kings Canyon National Park'],
      ['YOSE','Yosemite National Park'],['TIOG','Yosemite National Park']]){
      const entry=page.locator('[data-entry="'+code+'"]');
      const label=await entry.locator('.park-line').textContent();
      check(await entry.isVisible()&&label.includes(park)&&label.includes('California'),'High Sierra '+code);
    }
    await input.fill('Canyon Country road trip');
    for(const [code,park] of [['GOOS','Goosenecks State Park'],['VALL','Bears Ears National Monument'],
      ['MOKI','Cedar Mesa · UT 261'],['NABR','Natural Bridges National Monument']]){
      const card=page.locator('[data-entry="'+code+'"]');
      const label=await card.textContent();
      check(await card.isVisible()&&label.includes(park)&&label.includes('Utah'),'Canyon Country '+code);
    }
    await input.fill('The Grand Staircase road trip');
    for(const [code,park] of [['BRCA','Bryce Canyon National Park'],['HOGB','Grand Staircase-Escalante National Monument'],
      ['LCYN','Grand Staircase-Escalante National Monument'],['BURR','Capitol Reef National Park']]){
      const container=page.locator('[data-entry="'+code+'"]');
      const label=await container.textContent();
      check(await container.isVisible()&&label.includes(park)&&label.includes('Utah'),'Staircase '+code);
    }
    for(const [term,code] of [['AMPH','BRCA'],['Lower Calf Creek Falls','HOGB'],['Slickrock camp','LCYN'],['Waterpocket Fold','BURR']]){
      await input.fill(term);
      check(await page.locator('[data-entry="'+code+'"]').isVisible(),term+' in the archive');
    }
    await input.fill('California Dreaming');
    for(const code of ['REDW','MEND','PSUR','LEOC'])check(await page.locator('[data-entry="'+code+'"]').isVisible(),'trip alias '+code);
    await input.fill('California Dreamin’');
    for(const [code,park] of [['REDW','Redwood National and State Parks'],['MEND','Mendocino Headlands State Park'],
      ['PSUR','Point Sur State Historic Park'],['LEOC','Leo Carrillo State Park']]){
      const entry=page.locator('[data-entry="'+code+'"]');
      const label=await entry.textContent();
      check(await entry.isVisible()&&label.includes(park)&&label.includes('California'),'California '+code);
    }
    for(const [term,code] of [['BALD','REDW'],['Heeser Drive','MEND'],['Bixby Creek Bridge','PSUR'],['Sequit Point','LEOC']]){
      await input.fill(term);
      check(await page.locator('[data-entry="'+code+'"]').isVisible(),term+' in the archive');
    }
    await input.fill('Grand Canyon Country');
    for(const [code,name] of [['WACA','Walnut Canyon National Monument'],['SUCR','Sunset Crater Volcano National Monument'],
      ['WUPA','Wupatki National Monument'],['GRCA','Grand Canyon National Park']]){
      const park=page.locator('[data-entry="'+code+'"] .park-line');
      check(await park.isVisible()&&(await park.textContent()).includes(name+' · Arizona'),'Arizona '+code);
    }
    await input.fill('BONI');
    check(await page.locator('[data-entry="SUCR"]').isVisible(),'Bonito Explore and Lava Flow race');
    await input.fill('Big Bend National Park');
    for(const code of ['BOQU','CHIS','ROSS','ELEN']){
      const title=page.locator('[data-entry="'+code+'"] .park-line');
      check(await title.isVisible()&&(await title.textContent()).includes('Big Bend National Park · Texas'),'Texas '+code);
    }
    await input.fill('Sotol Vista');
    check(await page.locator('[data-entry="ROSS"]').isVisible(),'Big Bend landmark');
    await input.fill('5140182P0000000');
    await results.first().locator('summary').click();
    check((await results.first().locator('pre').textContent()).includes('5140182P0000000'),'inventory search');
    await widthCheck('source');
    report.sites=await page.evaluate(()=>window.parkRegisters.camps.length);
    if(width===3840){
      // Exercise every displayed site ID, including group and lettered sites.
      const wrong=await page.evaluate(()=>{
        const input=document.querySelector('#find-record'),sites=document.querySelector('.archive-sites');
        const report=[];
        for(const [key,id,,,rows] of window.parkRegisters.camps){
          const name=document.querySelector('[data-entry="'+key+'"] strong').textContent;
          input.value=name+' '+id;
          input.dispatchEvent(new Event('input'));
          const count=document.querySelectorAll('.archive-records details').length;
          if(sites.querySelectorAll('h3').length!==1||sites.querySelector('h3').textContent!==name+' · Site '+id||
             !rows.length||count!==Math.min(15,rows.length))report.push(input.value);
        }
        return report;
      });
      check(!wrong.length,'campsite lookup '+wrong.length+' '+wrong.slice(0,10).join(', '));
    }
    await input.fill('no-matching-park-is-expected');
    check((await page.locator('.archive-total').textContent()).includes('No results'),'no result');
    await input.fill('');
    const groups=await page.locator('.archive-group:visible > h2').allTextContents();
    check(['High Sierra','Pacific Passage','Canyon Country','The Grand Staircase','California Dreamin’',
      'Grand Canyon Country','Far West Texas','Blue Ridge Run','Island Time','Inside Joshua Tree','Parks & landscapes']
      .every(group=>initialGroups.includes(group)),'archive sections');
    check(JSON.stringify(groups)===JSON.stringify(initialGroups),'restore archive groups after clearing');
  }
  if(errors.length)throw new Error(JSON.stringify(errors));
  return report;
}

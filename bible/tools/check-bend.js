// Playwright CLI run-code on a private local bible tab. The clipboard
// stub keeps bookmark tests inside the page and leaves the system alone.
async page=>{
  page.setDefaultTimeout(12000);
  // Open the local Grand Canyon Country trip to check Arizona. Keep the
  // original Big Bend default for existing review commands and tabs.
  const root=new URL('/world/',page.url());
  const az=new URL(page.url()).pathname==='/world/trips/grand-canyon-country/';
  const series=az?'grand-canyon-country':'far-west-texas';
  const trip='trips/'+series+'/';
  const codes=az?['waca','sucr','wupa','grca']:['boqu','chis','ross','elen'];
  const errors=[],report={series,maps:0,frames:0,starts:0,photographs:0,lines:0,guides:0,reverse:0,bookmarks:0};
  let width,place;
  const check=(ok,what)=>{if(!ok)errors.push([width,place,what])};
  const visit=async path=>{
    await page.goto(new URL(path,root).href,{waitUntil:'load'});
    await page.evaluate(()=>document.fonts.ready);
  };
  const fits=async name=>check(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth),name+' overflow');
  const restore=async(fig,keys)=>{
    const state=()=>fig.evaluate((el,keys)=>keys.map(k=>el.dataset[k]).join('/'),keys);
    const before=await state();
    await page.evaluate(()=>{
      Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async s=>{window.bendBookmark=s}}});
    });
    await fig.locator('.copy-view:visible').click();
    const url=await page.evaluate(()=>window.bendBookmark);
    if(!url||!url.startsWith(root.href)||!url.includes('#'))throw Error('No local position saved in '+place);
    await visit(url);
    check(await state()===before,[url,before,await state()]);
    report.bookmarks++;
  };
  const point=fig=>fig.locator('.guide-now').evaluate(el=>['cx','cy'].map(k=>+el.getAttribute(k)));
  page.on('pageerror',e=>errors.push(e.message));
  page.on('response',r=>{if(r.status()>=400)errors.push([r.url(),r.status()])});
  for(width of [3840,390,1100]){
    await page.setViewportSize({width,height:width===3840?2160:880});
    if(az){
      place='/graphics/light/#cinder-hills';
      await visit(place);
      for(const [site,light] of [['Skull Rock','night'],['Cinder Hills','golden hour']]){
        const slide=page.getByRole('slider',{name:'Compare the day and '+light+' lighting at '+site});
        await slide.scrollIntoViewIfNeeded();
        const wipe=slide.locator('..');
        const dims=await wipe.locator('img').evaluateAll(async imgs=>{
          await Promise.all(imgs.map(im=>im.decode()));
          return imgs.map(im=>im.naturalWidth+'x'+im.naturalHeight);
        });
        check(dims.join()==='3840x2160,3840x2160',site+' comparison size');
        for(const [key,val] of [['End',100],['Home',0],['ArrowRight',1]]){
          await slide.press(key);
          check(await slide.getAttribute('aria-valuetext')===val+'% day, '+(100-val)+'% '+light,site+' '+key);
          check(await wipe.evaluate(el=>el.style.getPropertyValue('--split'))===val+'%',site+' position');
        }
      }
      await fits('lighting');
      place='/graphics/quality/#canyon-live';
      await visit(place);
      const live=page.locator('#canyon-live');
      check(await live.evaluate(el=>el.open),'bookmarked live timing table');
      check(await live.locator('table tbody tr').count()===24,'all races and guided drives');
      check(await live.locator('a[href*="#image-"]').count()===16,'links to measured departures');
      check(await live.locator('.frame-strip').evaluateAll(strips=>strips.length===24 && strips.every(s=>{
        const r=s.getBoundingClientRect();
        return r.width>92&&r.height>=17&&s.getAttribute('aria-label').includes('ms at ')
          &&s.querySelector('path').getAttribute('d').split('M').length===65;
      })),'24 frame timing strips with 64 samples each');
      await fits('live measurements');
    }
    place=trip;
    await visit(trip);
    const positions=await page.locator('.field-itinerary a').evaluateAll(a=>a.map(x=>x.pathname));
    check(positions.join()===codes.map(c=>'/world/courses/'+c+'/').join(),'stage order');
    for(const mode of ['game',az?'satellite':'aerial','relief']){
      await page.locator('[data-map="'+mode+'"]').click();
      const map=page.locator((az?'#canyon-':'#bend-')+mode);
      const pins=map.locator('.plate svg a');
      check(await map.isVisible()&&await pins.count()===4,mode);
      check(await pins.evaluateAll(rows=>rows.map(a=>a.getAttribute('href')).join())===positions.join(),mode+' pins');
      const dots=map.locator('.pin-list a');
      for(let j=0;j<4;j++){
        const row=dots.nth(j);
        const park=az?['Walnut Canyon National Monument','Sunset Crater Volcano National Monument','Wupatki National Monument','Grand Canyon National Park'][j]+' · Arizona':'Big Bend National Park · Texas';
        check((await row.textContent()).includes(park)&&
          (await pins.nth(j).getAttribute('aria-label')).includes(park),mode+' park '+j);
        await row.hover();
        check(await pins.nth(j).evaluate(a=>a.classList.contains('focus-pin')),mode+' focus '+j);
      }
      const plate=map.locator('.plate');
      await plate.locator('img').evaluate(el=>el.decode());
      check(await plate.evaluate(el=>{
        const box=el.getBoundingClientRect();
        const labels=[...el.querySelectorAll('svg text')].map(t=>t.getBoundingClientRect()).filter(r=>r.width>0);
        return labels.every(r=>r.top>=box.top-1&&r.bottom<=box.bottom+1&&r.left>=box.left-1&&r.right<=box.right+1);
      }),mode+' label bounds');
      await restore(page.locator('#stops'),['mapView']);
      check(await map.isVisible(),mode+' bookmark');
      await fits(mode);
      report.maps++;
    }
    if(width===3840){
      const movie=page.locator('video:has(source[src="/movies/'+series+'.mp4"])');
      await movie.scrollIntoViewIfNeeded();
      const frames=await movie.evaluate(async el=>{
        el.muted=true;
        await el.play();el.pause();
        const positions=[];
        for(const t of el.duration>11?[0.35,3.5,5.6,8.5,11.9]:[0.35,3.5,6.4,9.9]){
          const done=new Promise((resolve,reject)=>{
            el.addEventListener('seeked',resolve,{once:true});
            el.addEventListener('error',reject,{once:true});
          });
          el.currentTime=t;
          await done;
          positions.push(el.currentTime);
        }
        return [el.videoWidth,el.videoHeight,el.duration,...positions];
      });
      check(frames.join()===(az?'3840,2160,12,0.35,3.5,5.6,8.5,11.9':'3840,2160,10,0.35,3.5,6.4,9.9'),frames);
      report.movie=frames;
      if(az){
        await visit('/sound/music/#grandview');
        const score=page.locator('section[aria-labelledby="grandview"]');
        const clip=score.locator('audio');
        await page.locator('audio,video').evaluateAll(all=>all.forEach(el=>el.muted=true));
        report.cues=[];
        for(const sec of [0,6,19,22]){
          await score.locator('[data-cue="'+sec+'"]').click();
          await page.waitForFunction(s=>{
            const el=document.querySelector('audio[aria-label="Grandview"]');
            return el&&!el.paused&&!el.seeking&&el.readyState>=2&&el.currentTime>=s;
          },sec);
          const time=await clip.evaluate(el=>{el.pause();return el.currentTime});
          check(time>=sec&&time<sec+.9,'Grandview cue '+sec);
          report.cues.push(sec);
        }
        check(await clip.evaluate(el=>Math.abs(el.duration-27)<.05),'Grandview duration');
        const ride=page.locator('section[aria-labelledby="grandview-in-motion"]');
        const take=ride.locator('video');
        const marks=await ride.locator('[data-cue]').evaluateAll(els=>els.map(el=>Number(el.dataset.cue)));
        check(marks.length===5&&marks[0]>.25&&marks[4]>23,'Grandview marks');
        report.approach=[];
        for(const pos of [0,3,1,2,4]){
          const sec=marks[pos];
          await ride.locator('[data-cue]').nth(pos).click();
          await page.waitForFunction(s=>{
            const v=document.querySelector('section[aria-labelledby="grandview-in-motion"] video');
            return v&&!v.paused&&!v.seeking&&v.readyState>=2&&v.currentTime>=s;
          },sec);
          const [w,h,end,at]=await take.evaluate(el=>{
            el.pause();
            return [el.videoWidth,el.videoHeight,el.duration,el.currentTime];
          });
          check(w===3840&&h===2160&&Math.abs(end-marks[4]-186/60)<.025,'Grandview 4K and finishing hold');
          check(at>=sec&&at<sec+.9,'Grandview approach seek '+sec);
          check(await take.evaluate(el=>{
            const {top,bottom,height}=el.getBoundingClientRect();
            const header=document.querySelector('.compact').getBoundingClientRect().bottom;
            return bottom>header&&top<innerHeight&&Math.min(bottom,innerHeight)-Math.max(top,header)>=Math.min(height,innerHeight-header)-2;
          }),'Grandview cue keeps the film visible');
          report.approach.push(Math.round(sec*60));
        }
      }
    }
    for(place of codes){
      await visit('courses/'+place+'/');
      const race=page.locator('#profile'),camera=race.locator('.race-scenes');
      const total=place==='ross'?13:place==='sucr'?17:15;
      const district=place==='sucr'?'boni':place;
      const stations=await race.evaluate(e=>{
        const rows=JSON.parse(e.dataset.samples);
        return JSON.parse(e.querySelector('[data-stations]').dataset.stations).map(i=>rows[i]);
      });
      check(stations.length===total,'race captures');
      for(let k=1;k<=total;k++){
        await camera.locator('[data-step="1"]').click();
        const [x,z,,,d]=stations[k%total];
        const dot=race.locator('.runner');
        check(await dot.evaluate((el,[x,y])=>+el.getAttribute('cx')===x&&+el.getAttribute('cy')===y,[x,z])&&
          +await race.getAttribute('data-at')===d,'capture '+k);
        report.frames++;
      }
      await race.locator('[data-course-layer="satellite"]').click();
      await race.locator('[data-sample]').last().click();
      check(await race.locator('.station').textContent()===(place==='sucr'?'End of lap':'Finish'),'finish');
      await fits('race');
      await restore(race,['at','plan']);
      const starts=page.locator('#starts-'+district);
      await starts.locator('summary').click();
      const links=starts.locator('a[data-arrival]');
      check(await links.count()===15,'starts');
      for(let j=0;j<15;j++){
        const a=links.nth(j);
        await a.click();
        const v=page.locator('#viewer');
        await v.waitFor({state:'visible'});
        const url=await v.locator('img').getAttribute('src');
        check(url.endsWith('/'+district.toUpperCase()+'-'+j+'.webp'),'arrival '+j);
        await page.keyboard.press('Escape');
        await v.waitFor({state:'hidden'});
        check(await a.evaluate(el=>el===document.activeElement),'return to start '+j);
        report.starts++;
      }
      await starts.locator('summary').click();
      const board=page.locator('#explore-paths');
      for(let j=11;j<=14;j++){
        const button=board.locator('[data-guide-stop="'+j+'"]');
        await button.click();
        const length=Number(await button.getAttribute('data-total'));
        check(await board.locator('[data-travel]').textContent()===await button.locator('strong').textContent(),'guide '+j);
        await board.locator('[data-focus="area"]').click();
        await fits('area '+j);
        const pinInfo=await board.locator('.guide-pin:visible').evaluateAll(xs=>xs.map(x=>{
          const r=x.getBoundingClientRect();return [r.x,r.y,r.width];
        }));
        check(pinInfo.length===11&&pinInfo.every(([x,y,w],i)=>pinInfo.slice(i+1).every(([u,v,d])=>Math.max(Math.abs(x-u),Math.abs(y-v))>=(w+d)*.5)),'visible free starts '+j);
        await board.locator('[data-surface="satellite"]').click();
        await board.locator('[data-focus="close"]').click();
        const input=board.locator('input');
        await input.fill((length*.41).toFixed(2));
        check(Math.abs(Number(await board.getAttribute('data-distance'))-.41*length)<.015,'guide distance '+j);
        await fits('guide '+j);
        report.guides++;
      }
      const keys=['guide','focus','surface','distance'];
      await restore(board,keys);
      if(['boqu','elen','sucr','wupa'].includes(place)){
        const start=await point(board);
        for(let n=0;n<2;n++){
          await board.locator('.guide-back').click();
          const other=place==='sucr'?'wupa':place==='wupa'?'sucr':place==='boqu'?'elen':'boqu';
          await page.waitForURL(u=>u.pathname===positions[codes.indexOf(n?place:other)]&&u.hash==='#explore-paths');
          await board.waitFor({state:'visible'});
          const [x,y]=await point(board);
          check(Math.hypot(start[0]-x,start[1]-y)<.72&&await board.getAttribute('data-focus')==='close'&&
            await board.getAttribute('data-surface')==='satellite','same spot in reverse');
          report.reverse++;
        }
      }
      const pairs=page.locator('#explore-views');
      const count=az?{waca:3,sucr:4,wupa:3,grca:5}[place]:5;
      for(let j=0;j<count;j++){
        if(await pairs.locator('select').isVisible())await pairs.locator('select').selectOption({index:j});
        else await pairs.locator('[data-visit]').nth(j).click();
        const scene=pairs.locator('[data-scene]:visible');
        const cam=scene.locator('.game-camera');
        await cam.locator('summary').click();
        check(await cam.locator('svg').first().isVisible()&&await cam.getAttribute('data-camera')===district.toUpperCase(),'camera '+j);
        const a=cam.locator('a[data-arrival]');
        const href=await a.getAttribute('href');
        await a.click();
        await page.locator('#viewer').waitFor({state:'visible'});
        check((await page.locator('#viewer img').getAttribute('src')).toLowerCase().endsWith('/'+href.slice(7)+'.webp'),'camera target '+j);
        await page.keyboard.press('Escape');
        await fits('photo '+j);
        report.photographs++;
      }
      await restore(pairs,['point']);
      if(place==='sucr'){
        for(const k of ['drive','lap','air','both']){
          await page.locator('[aria-controls="bonito-'+k+'"]').click();
          const layer=page.locator('#bonito-'+k);
          check(await layer.isVisible(),'Lava Flow overlay '+k);
          const labels=await layer.locator('text').allTextContents();
          check(labels.includes('Lava Flow Trail')===['both','lap'].includes(k),'Lava Flow lap');
          check(labels.includes('Loop Road')===['both','drive'].includes(k),'Loop Road');
          await fits('Bonito');
        }
      }
      const study=page.locator('#route-study');
      for(let j=0;j<(place==='grca'?4:3);j++){
        await study.locator('[data-choice]').nth(j).click();
        const selected=study.locator('.survey-option:visible');
        const id=district+'-'+(j+1);
        check(await study.getAttribute('data-line')===id,'study '+j);
        const marks=await selected.locator('[data-mark] circle').evaluateAll(nodes=>nodes.map(node=>{
          const r=node.getBoundingClientRect();return [r.x+r.width/2,r.y+r.height/2,r.width];
        }));
        check(marks.length>=3&&marks.every(([x,y,d],i)=>marks.slice(i+1).every(([X,Y,D])=>Math.hypot(x-X,y-Y)>=(d+D)/2-.3)),id+' observation spacing');
        await selected.locator('[data-mark="1"] circle').click();
        check(await selected.locator('[data-at]').nth(1).getAttribute('aria-pressed')==='true',id+' linked map');
        await selected.locator('[data-layer="land"]').click();
        await selected.locator('[data-zoom]').click();
        await fits(id);
        check(await study.getAttribute('data-layer')==='land'&&await study.getAttribute('data-zoom')==='close',id+' layer');
        await restore(study,['line','metres','layer','zoom']);
        report.lines++;
      }
    }
  }
  if(errors.length)throw Error(JSON.stringify(errors.slice(0,30)));
  return report;
}

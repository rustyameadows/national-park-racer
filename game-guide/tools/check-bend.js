// Playwright CLI run-code on a private local Game Guide tab. The clipboard
// stub keeps bookmark tests inside the page and leaves the system alone.
async page=>{
  page.setDefaultTimeout(12000);
  // Pick the series from the open trip. Keep the Big Bend default for old commands.
  const root=new URL('/world/',page.url());
  const az=new URL(page.url()).pathname==='/world/trips/grand-canyon-country/';
  const coast=new URL(page.url()).pathname==='/world/trips/california-dreamin/';
  const stairs=new URL(page.url()).pathname==='/world/trips/grand-staircase/';
  const mesa=new URL(page.url()).pathname==='/world/trips/canyon-country/';
  const local={
    'high-sierra':{id:'sierra',state:'California',classic:'yose',circuits:['yose'],
      parks:['Sequoia National Park','Kings Canyon National Park','Yosemite National Park','Yosemite National Park'],
      stops:{sequ:[25,4],kica:[27,3],yose:[17,0],tiog:[29,4]}},
    'pacific-passage':{id:'passage',state:'Washington',classic:'olym',circuits:['ebey','olym'],
      parks:['Ross Lake National Recreation Area','Deception Pass State Park','Ebey’s Landing National Historical Reserve','Olympic National Park'],
      stops:{diab:[19,3],decp:[23,4],ebey:[17,4],olym:[17,0]}}
  }[new URL(page.url()).pathname.split('/')[3]];
  const windowsByStop=!!local||coast||stairs||mesa;
  const series=local?new URL(page.url()).pathname.split('/')[3]:mesa?'canyon-country':stairs?'grand-staircase':coast?'california-dreamin':az?'grand-canyon-country':'far-west-texas';
  const trip='trips/'+series+'/';
  const codes=local?Object.keys(local.stops):mesa?['goos','vall','moki','nabr']:stairs?['brca','hogb','lcyn','burr']:coast?['redw','mend','psur','leoc']:az?['waca','sucr','wupa','grca']:['boqu','chis','ross','elen'];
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
    if(local?.id==='sierra'||(!local&&(az||windowsByStop))){
      place='/graphics/light/';
      await visit(place);
      for(const [site,light] of local?.id==='sierra'?[['Moro Rock','night']]:mesa?[['Under Owachomo','night']]:stairs?[['Slickrock camp','night']]:coast?[['Point Sur','night']]:[['Skull Rock','night'],['Cinder Hills','golden hour']]){
        const first=local?.id==='sierra'||stairs||mesa?'golden hour':'day';
        const slide=page.getByRole('slider',{name:'Compare the '+first+' and '+light+' lighting at '+site});
        await slide.scrollIntoViewIfNeeded();
        const wipe=slide.locator('..');
        const dims=await wipe.locator('img').evaluateAll(async imgs=>{
          await Promise.all(imgs.map(im=>im.decode()));
          return imgs.map(im=>im.naturalWidth+'x'+im.naturalHeight);
        });
        check(dims.join()==='3840x2160,3840x2160',site+' comparison size');
        for(const [key,val] of [['End',100],['Home',0],['ArrowRight',1]]){
          await slide.press(key);
          check(await slide.getAttribute('aria-valuetext')===val+'% '+first+', '+(100-val)+'% '+light,site+' '+key);
          check(await wipe.evaluate(el=>el.style.getPropertyValue('--split'))===val+'%',site+' position');
        }
      }
      await fits('lighting');
    }
    if(mesa){
      await visit('/graphics/quality/#mesa-split-motion');
      const motion=page.locator('#mesa-split-motion');
      check(await motion.evaluate(el=>el.open)&&await motion.locator('tbody tr').count()===16,'moving split samples');
      await fits('split screen in motion');
      await visit('/graphics/quality/#mesa-guide-timing');
      const panel=page.locator('#mesa-guide-timing');
      check(await panel.evaluate(el=>el.open)&&await panel.locator('tbody tr').count()===16,'Canyon Country GPU measurements');
    }
    if(az||stairs||mesa&&await page.locator('#mesa-live').count()){
      const table=mesa?'#mesa-live':stairs?'#staircase-live':'#canyon-live';
      place='/graphics/quality/'+table;
      await visit(place);
      const live=page.locator(table);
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
    if(local){
      if(local.id==='sierra'){
        await visit('/graphics/quality/#sierra-solo-motion');
        const solo=page.locator('#sierra-solo-motion');
        check(await solo.evaluate(el=>el.open)&&await solo.locator('tbody tr').count()===4,'solo timing');
        check((await solo.locator('tbody tr').allTextContents()).every(t=>t.includes(' / 840')&&t.includes(' / 7')),'solo repeats');
        await fits('solo timing');
        await visit('/graphics/quality/#sierra-camera-motion');
        const camera=page.locator('#sierra-camera-motion');
        check(await camera.evaluate(el=>el.open)&&await camera.locator('tbody tr').count()===4,'measured scenery motion');
        check((await camera.locator('a[href*="high-sierra/#four-races-in-motion"]').count())===1,'compare motion with film');
        await fits('camera motion');
        // Check which frame the browser actually presented as well as
        // the player time. Seek rounding can move one without the other.
        if(width===3840)await page.addInitScript(()=>{
          document.addEventListener('DOMContentLoaded',()=>{
            const video=document.querySelector('.film-frames')?.closest('figure')?.querySelector('video');
            if(!video?.requestVideoFrameCallback)return;
            function painted(_,info){
              video.dataset.presented=String(1+Math.round(info.mediaTime*60));
              video.requestVideoFrameCallback(painted);
            }
            video.requestVideoFrameCallback(painted);
          });
        });
        const times=page.locator('#sierra-camera-motion tbody a[href*="?frame="]');
        const urls=await times.evaluateAll(links=>links.map(a=>a.href));
        check(urls.length===4,'four frame links');
        const shot=async number=>{
          const i=number-1;
          await page.waitForFunction(i=>{
            const panel=document.querySelector('.film-frames');
            if(!panel)return false;
            const film=panel.closest('figure').querySelector('video');
            return film.paused&&!film.seeking&&film.readyState>=2&&film.videoWidth===3840
              &&(!film.requestVideoFrameCallback||Number(film.dataset.presented)===i+1)
              &&film.videoHeight===2160&&Math.floor(film.currentTime*60)===i
              &&Number(panel.querySelector('[data-frame]').textContent)===i+1
              &&Number(new URL(panel.querySelector('a').href).searchParams.get('frame'))===i+1;
          },i,{timeout:12000});
          const reading=await page.evaluate(()=>{
            const mark=document.querySelector('.coast-station');
            return [document.querySelector('.coast-cues [aria-current="step"]').dataset.cue,
              Number(mark.querySelector('b').textContent.replaceAll(',','')),
              Number(mark.dataset.filmStations.split(',')[Number(document.querySelector('[data-frame]').textContent)-1])];
          });
          check(Number(reading[0])===3*Math.floor(i/180)&&reading[1]===Math.round(reading[2]),'park and station on frame '+number);
          report.inspectedFrames=(report.inspectedFrames||0)+1;
        };
        for(const [i,url] of urls.entries()){
          const n=Number(new URL(url).searchParams.get('frame'));
          check(n>180*i&&n<=180*(i+1),'frame in park '+i);
          if(width===3840||i===2){
            await visit(url);
            await shot(n);
            await fits('film frame '+n);
          }
        }
        const address=n=>'/world/trips/high-sierra/?frame='+n+'#four-races-in-motion';
        const prev=page.getByRole('button',{name:'Previous frame',exact:true});
        const next=page.getByRole('button',{name:'Next frame',exact:true});
        if(width===3840){
          await visit('/world/trips/high-sierra/#four-races-in-motion');
          await next.click();
          await shot(2);
          await page.evaluate(()=>{
            const advance=document.querySelector('.film-frames [data-step="1"]');
            for(let i=0;i<12;i++)advance.click();
          });
          await shot(14);
        }
        await visit(address(360));
        await shot(360);
        await next.click();
        await shot(361);
        await prev.click();
        await shot(360);
        await page.evaluate(()=>{
          Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async s=>{window.bendBookmark=s}}});
        });
        await page.locator('.film-frames .frame-link').click();
        const copied=await page.evaluate(()=>window.bendBookmark);
        check(copied===new URL(address(360),root).href,'frame-specific bookmark');
        await visit(copied);
        await shot(360);
        await visit(address(1));
        await shot(1);
        check(await prev.isDisabled(),'start of film');
        await visit(address(720));
        await shot(720);
        check(await next.isDisabled(),'end of film');
      }
      await visit('/graphics/quality/#'+local.id+'-split-motion');
      const panel=page.locator('#'+local.id+'-split-motion');
      if(!await panel.evaluate(el=>el.open))await panel.locator('summary').click();
      check(await panel.locator('tbody tr').count()===16,'split timing');
      if(local.id==='sierra'){
        check((await panel.locator('tbody tr').allTextContents()).every(t=>t.includes(' / 840')),'split repeats');
        await fits('split timing');
      }
    }
    place=trip;
    await visit(trip);
    const positions=await page.locator('.field-itinerary a').evaluateAll(a=>a.map(x=>x.pathname));
    check(positions.join()===codes.map(c=>'/world/courses/'+c+'/').join(),'stage order');
    for(const mode of ['game',az||windowsByStop?'satellite':'aerial','relief']){
      await page.locator('[data-map="'+mode+'"]').click();
      const map=page.locator((local?'#'+local.id+'-':mesa?'#mesa-':stairs?'#staircase-':coast?'#coast-':az?'#canyon-':'#bend-')+mode);
      const windows=windowsByStop&&mode!=='game';
      const pins=map.locator(windows?'.coast-window':'.plate svg a');
      check(await map.isVisible()&&await pins.count()===4,mode);
      check(await pins.evaluateAll(rows=>rows.map(a=>a.getAttribute('href')).join())===positions.join(),mode+' pins');
      const dots=map.locator('.pin-list a');
      for(let j=0;j<4;j++){
        const row=dots.nth(j);
        const park=local?local.parks[j]:mesa?['Goosenecks State Park','Bears Ears National Monument','Cedar Mesa · UT 261','Natural Bridges National Monument'][j]:stairs?['Bryce Canyon National Park','Grand Staircase-Escalante National Monument','Grand Staircase-Escalante National Monument','Capitol Reef National Park'][j]:coast?['Redwood National and State Parks','Mendocino Headlands State Park','Point Sur State Historic Park','Leo Carrillo State Park'][j]:az?['Walnut Canyon National Monument','Sunset Crater Volcano National Monument','Wupatki National Monument','Grand Canyon National Park'][j]+' · Arizona':'Big Bend National Park · Texas';
        check((await row.textContent()).includes(park)&&(!windowsByStop||(await row.textContent()).includes(local?local.state:stairs||mesa?'Utah':'California'))&&
          (await pins.nth(j).getAttribute('aria-label')).includes(park),mode+' park '+j);
        await row.hover();
        check(await pins.nth(j).evaluate(a=>a.classList.contains('focus-pin')),mode+' focus '+j);
      }
      if(windows){
        check(await pins.evaluateAll(async (els,[mode,circuits,isLap])=>{
          for(const [i,el] of els.entries()){
            const svg=el.querySelector('svg');
            const image=new Image();
            image.src=svg.querySelector('image').getAttribute('href');
            await image.decode();
            if(!image.naturalWidth||svg.querySelectorAll('rect').length!==Number(isLap?!isLap[i]:i>=circuits))return false;
            if(mode==='relief'&&!image.src.endsWith(!isLap&&i<circuits?'-circuit.webp':'-relief.webp'))return false;
            const label=svg.querySelector('text').getBoundingClientRect(),r=svg.getBoundingClientRect();
            if(label.left<r.left||label.bottom>r.bottom||label.right>r.right)return false;
          }
          return true;
        },[mode,mesa?0:stairs?1:2,local?codes.map(c=>local.circuits.includes(c)):null]),mode+' four local course layers');
      }else{
        const plate=map.locator('.plate');
        await plate.locator('img').evaluate(el=>el.decode());
        check(await plate.evaluate(el=>{
          const box=el.getBoundingClientRect();
          const labels=[...el.querySelectorAll('svg text')].map(t=>t.getBoundingClientRect()).filter(r=>r.width>0);
          return labels.every(r=>r.top>=box.top-1&&r.bottom<=box.bottom+1&&r.left>=box.left-1&&r.right<=box.right+1);
        }),mode+' label bounds');
      }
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
      check(frames.join()===(az||windowsByStop?'3840,2160,12,0.35,3.5,5.6,8.5,11.9':'3840,2160,10,0.35,3.5,6.4,9.9'),frames);
      report.movie=frames;
      if(windowsByStop){
        const cues=page.locator('.coast-cues [data-cue]');
        check(await cues.evaluateAll(els=>els.map(e=>e.dataset.cue).join())==='0,3,6,9','park cuts');
        for(const i of [3,0,2,1]){
          await cues.nth(i).click();
          await movie.evaluate((el,at)=>new Promise((resolve,reject)=>{
            const timer=setTimeout(()=>reject(Error('Shot '+at+' failed to play')),4000);
            const frame=()=>{
              if(!el.paused&&!el.seeking&&el.readyState>=2&&el.currentTime>=at){
                el.pause();clearTimeout(timer);resolve();
              }else requestAnimationFrame(frame);
            };
            frame();
          }),3*i);
          check(await movie.evaluate((el,t)=>el.currentTime<t+1.2&&el.getBoundingClientRect().top<innerHeight,3*i),'shot '+i);
          await page.waitForFunction(i=>{
            const mark=document.querySelector('.coast-station'),movie=mark.closest('section').querySelector('video');
            const readout=Number(mark.querySelector('b').textContent.replaceAll(',',''));
            const meters=Number(mark.dataset.filmStations.split(',')[Math.floor(movie.currentTime*60)]);
            return document.querySelector('.coast-cues [aria-current="step"]')?.dataset.cue===String(3*i)&&readout===Math.round(meters);
          },i,{timeout:3000});
        }
        report.shots=4;
      }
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
      if(windowsByStop){
        const panel=page.locator('#grid-weather'),slider=panel.locator('input[type="range"]');
        await panel.locator('summary').click();
        const frames=await panel.locator('img').evaluateAll(imgs=>Promise.all(imgs.map(async img=>{
          img.loading='eager';await img.decode();return [img.naturalWidth,img.naturalHeight].join('x');
        })));
        check(frames.join()==='3840x2160,3840x2160','two native starting grids');
        for(const [key,shown] of [['Home','0%'],['End','100%'],['ArrowLeft','99%']]){
          await slider.press(key);
          check(await slider.evaluate((el,n)=>el.parentElement.style.getPropertyValue('--split')===n &&
            el.getAttribute('aria-valuetext')===n+' fair, '+(100-Number(el.value))+'% '+el.dataset.other,shown),'weather '+key);
        }
        await fits('weather');
        await panel.locator('summary').click();
        report.grids=(report.grids||0)+1;
      }
      const race=page.locator('#profile'),camera=race.locator('.race-scenes');
      const pairs=page.locator('#explore-views');
      const total=local?local.stops[place][0]:mesa?(place==='goos'?17:21):stairs?(place==='brca'?17:19):coast?{redw:17,mend:17,psur:21,leoc:23}[place]:place==='ross'?13:place==='sucr'?17:15;
      const district=place==='brca'?'amph':place==='redw'?'bald':place==='sucr'?'boni':place;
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
      check(await race.locator('.station').textContent()===(local?.circuits.includes(place)||['sucr','redw','mend','brca'].includes(place)?'End of lap':'Finish'),'finish');
      await fits('race');
      await restore(race,['at','plan']);
      if(place==='yose' && series==='high-sierra'){
        for(const [photo,key] of [['yf4','stages-yose-05-middle'],['yf3','yose-view-421'],['yf2','yose-view-1007']]){
          const field='/sierra/plates/'+photo+'.webp',game='/images/sierra/'+key+'.webp';
          const pair=page.locator('figure[data-gallery]').filter({has:page.locator('a[href="'+field+'"]')});
          const active=pair.locator('a.frame:visible');
          check(await active.getAttribute('href')===field,'meadow photograph '+photo);
          await pair.locator('[data-step="1"]').click();
          check(await active.getAttribute('href')===game,'meadow game view '+key);
          await active.click();
          const screen=page.locator('#viewer img');
          await screen.waitFor({state:'visible'});
          check(await screen.evaluate(async (image,url)=>{
            await image.decode();
            return image.src.endsWith(url) && image.naturalWidth===3840 && image.naturalHeight===2160;
          },game),'native meadow capture '+key);
          await page.keyboard.press('Escape');
          await pair.locator('[data-step="-1"]').click();
          check(await active.getAttribute('href')===field,'back to photograph '+photo);
          await fits('meadow '+key);
          report.photographs++;
        }
      }
      if(place!==local?.classic){
        const starts=page.locator('#starts-'+district);
        await starts.locator('summary').click();
        const links=starts.locator('a[data-arrival]');
        const arrivals=local||stairs||mesa?17:['psur','leoc'].includes(place)?18:15;
        check(await links.count()===arrivals,'starts');
        for(let j=0;j<arrivals;j++){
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
        for(let j=arrivals-4;j<arrivals;j++){
          const button=board.locator('[data-guide-stop="'+j+'"]');
          await button.click();
          const length=Number(await button.getAttribute('data-total'));
          check(await board.locator('[data-travel]').textContent()===await button.locator('strong').textContent(),'guide '+j);
          await board.locator('[data-focus="area"]').click();
          await fits('area '+j);
          const pinInfo=await board.locator('.guide-pin:visible').evaluateAll(xs=>xs.map(x=>{
            const r=x.getBoundingClientRect();return [r.x,r.y,r.width];
          }));
          check(pinInfo.length===arrivals-4&&pinInfo.every(([x,y,w],i)=>pinInfo.slice(i+1).every(([u,v,d])=>Math.max(Math.abs(x-u),Math.abs(y-v))>=(w+d)*.5)),'visible free starts '+j);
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
        if(['boqu','elen','sucr','wupa','hogb','burr'].includes(place)){
          const start=await point(board);
          for(let n=0;n<2;n++){
            await board.locator('.guide-back').click();
            const other=place==='hogb'?'burr':place==='burr'?'hogb':place==='sucr'?'wupa':place==='wupa'?'sucr':place==='boqu'?'elen':'boqu';
            await page.waitForURL(u=>u.pathname===positions[codes.indexOf(n?place:other)]&&u.hash==='#explore-paths');
            await board.waitFor({state:'visible'});
            const [x,y]=await point(board);
            check(Math.hypot(start[0]-x,start[1]-y)<.72&&await board.getAttribute('data-focus')==='close'&&
              await board.getAttribute('data-surface')==='satellite','same spot in reverse');
            report.reverse++;
          }
        }
        const count=local?local.stops[place][1]:mesa?{goos:4,vall:4,moki:5,nabr:6}[place]:coast?(place==='psur'?6:5):az?{waca:3,sucr:4,wupa:3,grca:5}[place]:5;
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
      }
      if(place==='redw'){
        for(const mode of ['visit','lap','air','both']){
          await page.locator('[aria-controls="grove-'+mode+'"]').click();
          const overlay=page.locator('#grove-'+mode);
          const labels=await overlay.locator('text').allTextContents();
          check(await overlay.isVisible()&&labels.includes('200 m'),'grove scale '+mode);
          check(labels.includes('Footbridge')===['both','visit'].includes(mode),'grove crossing '+mode);
          check(await overlay.locator('[stroke="#ffd052"]').count()===Number(['lap','both'].includes(mode)),'grove lap '+mode);
          await fits('grove '+mode);
        }
      }
      if(place==='leoc'){
        const crossing=page.locator('section[aria-labelledby="one-crossing-two-levels"]');
        check(await crossing.locator('img').count()===4&&/\d+\.\d+ m apart/.test(await crossing.textContent()),'PCH deck and lower road');
      }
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
      if(place==='brca'){
        for(const key of ['lap','walk','land','both']){
          await page.locator('[aria-controls="rim-'+key+'"]').click();
          const panel=page.locator('#rim-'+key);
          check(await panel.isVisible()&&await panel.locator('a[data-arrival]').count()===(key==='land'?0:5),'Bryce walks '+key);
          check(await panel.locator('[stroke="#ffd052"]').count()===Number(key==='both'||key==='lap'),'Navajo lap '+key);
          check(await panel.locator('svg').evaluate(svg=>{
            const box=svg.getBoundingClientRect();
            return [...svg.querySelectorAll('text')].every(t=>{
              const b=t.getBoundingClientRect();
              return b.left>=box.left&&b.top>=box.top&&b.right<=box.right&&b.bottom<=box.bottom;
            });
          }),'Bryce label bounds '+key);
        }
        for(const id of [0,1,2,3,5]){
          await page.locator('#rim-both [href="#image-amph-'+id+'"] text').click();
          await page.locator('#viewer').waitFor({state:'visible'});
          check((await page.locator('#viewer img').getAttribute('src')).endsWith('AMPH-'+id+'.webp'),'Bryce view '+id);
          await page.keyboard.press('Escape');
          await page.locator('#viewer').waitFor({state:'hidden'});
        }
        await fits('Bryce Canyon relief');
      }
      if(place==='burr'){
        const lens=page.locator('.switch-lens');
        const buttons=lens.locator('button[data-focus-at]');
        check(await buttons.count()===6,'six distant racers');
        for(const button of await buttons.all()){
          await button.click();
          check(await lens.locator('[aria-pressed="true"]').count()===1&&await button.getAttribute('aria-pressed')==='true','selected racer');
          check(await lens.locator('.switch-detail').textContent()===await button.getAttribute('data-racer'),'correct sightline');
          check(await lens.locator('.switch-reticle').getAttribute('transform')==='translate('+await button.getAttribute('data-focus-at')+')','target');
          check(await lens.locator('.switch-reticle').evaluate(g=>{
            const r=g.getBoundingClientRect(),s=g.ownerSVGElement.getBoundingClientRect();
            return r.width>6&&r.left>s.left&&r.right<s.right&&r.top>s.top&&r.bottom<s.bottom;
          }),'visible kart');
          report.rivals=(report.rivals||0)+1;
        }
        await fits('sightlines');
      }
      if(place==='nabr'){
        for(const [index,scene] of ['br152','br11','br128'].entries()){
          await page.locator('.span-profile').nth(index).click();
          await page.waitForURL(u=>u.searchParams.get('point')===scene&&u.hash==='#explore-views');
          check(await pairs.locator('[data-scene="'+scene+'"]').isVisible(),'bridge section '+scene);
          report.spans=(report.spans||0)+1;
        }
        await fits('bridge sections');
      }
      if((place==='lcyn'||place==='goos')&&width===3840){
        const clip=place==='goos'?'rim-sunrise':'slickrock-sunrise';
        const movie=page.locator('video:has(source[src="/movies/'+clip+'.mp4"])');
        await movie.scrollIntoViewIfNeeded();
        const shot=await movie.evaluate(async el=>{
          el.muted=true;await el.play();el.pause();
          for(const t of [.3,8,15.8]){
            const done=new Promise((resolve,reject)=>{
              el.addEventListener('seeked',resolve,{once:true});
              el.addEventListener('error',reject,{once:true});
            });
            el.currentTime=t;
            await done;
          }
          return [el.videoWidth,el.videoHeight,el.duration,el.currentTime];
        });
        check(shot.join()==='3840,2160,16,15.8',clip+' 4K chapter');
        report.sunrise=shot;
      }
      const study=page.locator('#route-study');
      for(let j=0;j<(['grca','psur','lcyn'].includes(place)?4:3);j++){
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

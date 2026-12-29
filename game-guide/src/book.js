'use strict';
(()=>{
  const one=(sel,root=document)=>root.querySelector(sel);
  const all=(sel,root=document)=>Array.from(root.querySelectorAll(sel));
  const phone=matchMedia('(max-width:53rem)');
  const toc=one('aside'),toggle=one('.contents-toggle'),shade=one('.shade');
  const finder=one('#finder'),query=one('input',finder),results=one('.results');
  const viewer=one('#viewer'),large=one('img',viewer),box=one('.magnify'),zoomButton=one('.zoom');
  let active,linkedImage=false,arrivalLink=null;
  const index=window.bookIndex;
  const activePage=one('[aria-current=page]');
  function centerChapter(){
    const current=activePage.getClientRects().length ? activePage : one('.chapter-link',activePage.closest('.chapter'));
    const {top,bottom}=current.getBoundingClientRect();
    if(bottom>toc.clientHeight-36||top<0)toc.scrollTop+=top-toc.clientHeight*.36;
  }
  if(!phone.matches)centerChapter();
  function menu(open,focus=true){
    document.body.classList.toggle('menu-open',open);
    toggle.setAttribute('aria-expanded',String(open));
    shade.hidden=!open;
    one('.compact').inert=open;
    one('main').inert=open;
    if(open){centerChapter();one('.close-menu').focus({preventScroll:true});}
    else if(focus&&phone.matches)toggle.focus({preventScroll:true});
  }
  // A restored article should open on its text, even if we left via the drawer.
  window.addEventListener('pagehide',()=>{if(document.body.classList.contains('menu-open'))menu(false,false)});
  toggle.onclick=()=>menu(true);
  one('.close-menu').onclick=shade.onclick=()=>menu(false);
  phone.addEventListener('change',()=>menu(false,false));
  all('.fold').forEach(el=>{
    el.addEventListener('toggle',()=>{if(el.open) all('img',el).forEach(img=>img.loading='eager');});
  });
  function followHash(){
    let hash;
    try{hash=decodeURIComponent(location.hash.slice(1))}catch{return}
    const target=document.getElementById(hash);
    if(!target)return;
    if(target.matches('.survey-option[hidden]'))one('[aria-controls="'+target.id+'"]').click();
    if(target.matches('details'))target.open=true;
    let node=target.closest('details');
    while(node){node.open=true;node=node.parentElement.closest('details');}
    if(target.matches('.frame')){
      const scene=target.closest('[data-scene][hidden]');
      if(scene)one('[data-visit="'+scene.dataset.scene+'"]',scene.closest('.visits')).click();
      linkedImage=true;
      target.click();
    }
    target.scrollIntoView({block:'start'});
  }
  const foldText = s=>s.normalize('NFD').toLowerCase().replace(/[’'ʻ\u0300-\u036f]/g,'').replace(/[^a-z0-9]+/g,' ').trim();
  const keys=p=>[p.title,...[p.alias??''].flat(),...(p.location?.split(' · ')??[]),
    [p.title,p.alias,p.location].join(' ')].filter(Boolean).map(foldText);
  const pages=index.map(p=>({...p,keys:keys(p),
    all:foldText([p.title,p.alias,p.location,p.chapter,p.content].join(' ')),
    subjects:p.subjects.map(s=>({...s,keys:keys(s)}))}));
  function find(){
    const text=foldText(query.value);
    const tokens=text.split(' ').filter(Boolean);
    const rank=name=>name===text?9:name.startsWith(text)?7:name.includes(text)?5:tokens.every(t=>name.includes(t))?3:0;
    const matches=[];
    for(const p of pages){
      if(!text){matches.push(p);continue}
      let score=Number(text)===p.number?11:Math.max(...p.keys.map(rank)),best=null;
      if(p.overview&&score)score+=0.25;
      let areaMatch=false;
      for(const s of p.subjects){
        const value=Math.max(...s.keys.map(rank));
        // A park can have several independent Explore starts on the same page.
        if((s.location||s.path)&&value){
          areaMatch=true;
          matches.push({...s,path:s.path??p.path+'#'+s.id,score:value-.5,chapter:p.title});
          continue;
        }
        if(value>score){score=value;best=s}
      }
      if(!score&&!areaMatch&&tokens.every(t=>p.all.includes(t)))score=p.all.includes(text)?2:1;
      if(score)matches.push({number:p.number,overview:p.overview&&!best,score:score-(best ? .5 : 0),
        path:p.path+(best?'#'+best.id:''),title:best?.title||p.title,chapter:best?p.title:p.chapter,
        kind:best?null:p.kind,location:p.location});
    }
    if(text)matches.sort((a,b)=>b.score-a.score);
    results.replaceChildren();
    if(!matches.length){
      const none=document.createElement('p');
      none.textContent='No matching pages. Try a driver, course or activity.';
      results.append(none);
    }
    for(const p of matches){
      const a=document.createElement('a');a.href=p.path;
      const category=p.overview?'Chapter overview':p.location&&p.kind?p.kind:p.chapter;
      for(const [tag,label] of [['small',p.number?String(p.number).padStart(2,'0'):''],['span',p.title],['small',category]]){
        const el=document.createElement(tag);
        if(tag==='span'&&p.location){
          const location=document.createElement('small');
          location.className='park-line';location.textContent=p.location;el.append(location);
        }
        el.append(label);a.append(el);
      }
      results.append(a);
    }
    results.scrollTop=0;
  }
  function search(){
    if(viewer.open)return;
    if(phone.matches)menu(false,false);
    query.value='';find();finder.showModal();query.focus();
  }
  all('.open-search').forEach(el=>el.onclick=search);
  query.oninput=find;
  finder.addEventListener('keydown',e=>{
    if(e.key==='Enter'&&e.target===query){e.preventDefault();one('a',results)?.click();}
    if(e.key==='ArrowDown'||e.key==='ArrowUp'){
      e.preventDefault();
      const choices=[query,...all('a',results)];
      const i=choices.indexOf(document.activeElement)+(e.key==='ArrowDown'?1:-1);
      choices[(i+choices.length)%choices.length].focus();
    }
  });
  if(!/Mac|iPad|iPhone/.test(navigator.platform))one('kbd').textContent='Ctrl K';
  all('dialog').forEach(d=>{
    one('.close',d).onclick=()=>d.close();
    d.addEventListener('click',e=>{if(e.target===d)d.close()});
  });
  async function copyLink(href,root=document.body){
    const notice=one(':scope > .notice',root);
    try{
      await navigator.clipboard.writeText(href);
      notice.textContent='Link copied';
      clearTimeout(notice.timer);notice.timer=setTimeout(()=>notice.textContent='',1700);
    }catch{window.prompt('Copy this link',href);}
  }
  one('.copy').onclick=()=>copyLink(location.href);
  for(const button of all('.copy-view'))button.onclick=()=>{
    const fig=button.closest('figure');
    const q=new URLSearchParams();
    if(fig.matches('[data-map-view]'))q.set('map',fig.dataset.mapView);
    else if(fig.matches('.match')){
      q.set('compare',fig.dataset.layout);
      if(fig.dataset.layout==='slide')q.set('split',one('input',fig).value);
    }else if(fig.matches('.trace')){
      q.set('lines',fig.dataset.line);
      q.set('focus',one('[data-view][aria-pressed="true"]',fig).textContent);
    }else if(fig.matches('.sculpt'))q.set('angle',one('input',fig).value);
    else if(fig.matches('.route-study')){
      q.set('metres',fig.dataset.at);
      if(fig.dataset.plan)q.set('plan',fig.dataset.plan);
    }
    else if(fig.matches('.survey')){
      for(const key of ['line','metres','layer','zoom','trail'])if(fig.dataset[key])q.set(key,fig.dataset[key]);
    }else if(fig.matches('.deck-study'))q.set('station',fig.dataset.at);
    else if(fig.matches('.guide-board')){
      for(const key of ['guide','distance','surface','focus'])q.set(key,fig.dataset[key]);
    }else if(fig.matches('.visits'))q.set('point',fig.dataset.point);
    else if(fig.matches('.valley-study')){
      for(const key of ['stand','eye','az','base'])q.set(key,fig.dataset[key]);
    }else if(fig.matches('.archive-lookup'))q.set('find',one('input',fig).value);
    copyLink(location.origin+location.pathname+'?'+q+'#'+fig.id);
  };
  one('.image-link').onclick=()=>copyLink(location.origin+location.pathname+'#'+active.slides[active.i].id,viewer);
  function zoom(on,x=.5,y=.5){
    box.classList.toggle('actual',on);
    zoomButton.setAttribute('aria-pressed',String(on));
    if(on){
      box.scrollLeft=large.clientWidth*x-box.clientWidth/2;
      box.scrollTop=large.clientHeight*y-box.clientHeight/2;
    }
  }
  zoomButton.onclick=()=>zoom(!box.classList.contains('actual'));
  box.onclick=e=>{
    const r=box.getBoundingClientRect(),scale=Math.min(r.width/large.naturalWidth,r.height/large.naturalHeight);
    const x=(e.clientX-r.left-r.width/2)/(large.naturalWidth*scale)+.5;
    const y=(e.clientY-r.top-r.height/2)/(large.naturalHeight*scale)+.5;
    zoom(!box.classList.contains('actual'),x,y);
  };
  function project(){
    const {slides,i}=active,slide=slides[i],img=one('img',slide);
    zoom(false);
    large.src=slide.href;large.alt=img.alt;
    if(linkedImage)history.replaceState(null,'','#'+slide.id);
    const caption=slide.closest('.race-scenes')?img.alt:slide.dataset.caption;
    one('.legend',viewer).textContent=[slide.dataset.location,caption].filter(Boolean).join(' · ');
    one('.counter',viewer).textContent=slides.length>1?`${i+1} / ${slides.length}`:'';
    one('.earlier').hidden=one('.later').hidden=slides.length<2;
  }
  viewer.addEventListener('close',()=>{
    if(linkedImage)history.replaceState(null,'',location.pathname+location.search);
    const slide=active?.slides[active.i];
    linkedImage=false;active=null;large.removeAttribute('src');zoom(false);
    (arrivalLink??slide)?.focus({preventScroll:true});
    arrivalLink=null;
  });
  one('.earlier').onclick=()=>active.step(-1);
  one('.later').onclick=()=>active.step(1);
  for (const figure of all('[data-gallery]')){
    const slides=all('.frame',figure);
    const race=figure.matches('.race-scenes');
    const state={slides,i:0,step(n,follow=true){
      const next=(this.i+n+slides.length)%slides.length;
      const focused=document.activeElement===slides[this.i];
      const paired=figure.matches('.match,.study-pair');
      if(!paired)slides[this.i].hidden=true;
      this.i=next;
      const f=slides[next];
      one('img',f).loading='eager';f.hidden=false;
      if(!paired){
        one('figcaption .description',figure).textContent=f.dataset.caption;
        const place=one('figcaption .park-line',figure);
        if(place){
          place.hidden=!f.dataset.location;
          place.textContent=f.dataset.location||'';
        }
      }
      const count=one('.value',figure);
      if(count)count.textContent=`${String(next+1).padStart(2,'0')} / ${String(slides.length).padStart(2,'0')}`;
      if(focused)f.focus({preventScroll:true});
      if(active===this)project();
      if(race&&follow)figure.dispatchEvent(new CustomEvent('race-photo',{detail:next}));
    }};
    if(race)figure.addEventListener('race-position',e=>{
      if(e.detail!==state.i)state.step(e.detail-state.i,false);
    });
    for(const button of all('button[data-step]',figure))button.onclick=()=>state.step(Number(button.dataset.step));
    for(const slide of slides)slide.onclick=e=>{
      if(e.metaKey||e.ctrlKey||e.shiftKey||e.altKey)return;
      e.preventDefault();
      if(slides[state.i]!==slide)state.step(slides.indexOf(slide)-state.i);
      active=state;project();viewer.showModal();one('.close',viewer).focus();
    };
    figure.addEventListener('keydown',e=>{
      if(figure.matches('.match'))return;
      if(slides.length>1&&['ArrowLeft','ArrowRight'].includes(e.key)){
        e.preventDefault();state.step(e.key==='ArrowLeft'?-1:1);
      }
    });
  }
  // Open a named Explore start without losing the reader’s place in the list.
  // The native link still supports copying the view or opening it in another tab.
  for(const link of all('a[data-arrival]'))link.onclick=e=>{
    if(e.metaKey||e.ctrlKey||e.shiftKey||e.altKey)return;
    const slide=document.getElementById(link.getAttribute('href').slice(1));
    if(!slide?.matches('.frame'))return;
    e.preventDefault();
    arrivalLink=link;
    slide.click();
  };
  if(location.hash)followHash();
  window.addEventListener('hashchange',followHash);
  const media=all('audio,video');
  all('.wipe input').forEach(control=>{
    control.oninput=()=>{
      control.parentElement.style.setProperty('--split',control.value+'%');
      control.setAttribute('aria-valuetext',control.value+'% '+control.dataset.base+', '+(100-control.value)+'% '+control.dataset.other);
    };
    control.oninput();
  });
  media.forEach(m=>m.addEventListener('play',()=>media.forEach(el=>{if(m!==el)el.pause()})));
  all('.switch-lens').forEach(lens=>{
    const buttons=all('button[data-focus-at]',lens);
    for(const button of buttons)button.onclick=()=>{
      for(const item of buttons)item.setAttribute('aria-pressed',String(item===button));
      one('.switch-reticle',lens).setAttribute('transform','translate('+button.dataset.focusAt+')');
      one('.switch-detail',lens).textContent=button.dataset.racer;
    };
  });
  all('.movie [data-film-stations]').forEach(line=>{
    const section=line.closest('section'),movie=one('video',section),metres=one('b',line);
    const stations=line.dataset.filmStations.split(','),cues=all('[data-cue]',section);
    const review=one('.film-frames',section);
    const end=stations.length-1;
    const at=()=>Math.max(0,Math.min(end,Math.floor(movie.currentTime*60)));
    let requested=null;
    const mapCodes=line.dataset.filmed?.split(',');
    const cuts=cues.map(cue=>Math.round(Number(cue.dataset.cue)*60));
    const frameURL=i=>location.pathname+'?frame='+(i+1)+'#'+section.getAttribute('aria-labelledby');
    if(review){
      const address=one('.frame-link',review);
      // The number people share starts at 1. Aim inside its time interval
      // so rounding at the boundary can't select the previous frame.
      function seek(){
        if(requested!==null)movie.currentTime=(requested+0.25)/60;
      }
      function step(i){
        movie.pause();
        requested=Math.max(0,Math.min(i,end));
        if(movie.readyState)seek();
        else if(movie.preload==='none'){
          movie.preload='auto';
          movie.load();
        }
      }
      movie.addEventListener('loadedmetadata',seek);
      movie.addEventListener('seeked',()=>{if(at()===requested)requested=null});
      movie.addEventListener('play',()=>{requested=null});
      for(const button of all('[data-step]',review)){
        button.onclick=()=>step((requested??at())+Number(button.dataset.step));
      }
      address.onclick=event=>{
        if(event.shiftKey||event.ctrlKey||event.metaKey||event.altKey)return;
        event.preventDefault();
        movie.pause();
        copyLink(new URL(frameURL(requested??at()),location.href).href);
      };
      const number=Number(new URLSearchParams(location.search).get('frame'));
      if(Number.isInteger(number)&&number>=1&&number<=stations.length)step(number-1);
    }
    if(mapCodes)line.addEventListener('click',()=>{movie.pause();showPosition()});
    let active,shown;
    function showPosition(time=movie.currentTime){
      const frame=Math.min(end,Math.max(0,Math.floor(time*60+1e-6)));
      if(frame===shown)return;
      shown=frame;
      if(review){
        one('[data-frame]',review).textContent=String(frame+1);
        one('[data-step="-1"]',review).disabled=frame===0;
        one('[data-step="1"]',review).disabled=frame===end;
        one('.frame-link',review).href=frameURL(frame);
      }
      metres.textContent=Math.round(Number(stations[frame])).toLocaleString('en-US');
      const index=cuts.findLastIndex(start=>start<=frame);
      if(mapCodes){
        const stop=mapCodes[index].toLowerCase();
        line.href='/world/courses/'+stop+'/?metres='+stations[frame]+'#profile';
      }
      const current=cues[index];
      if(current!==active){
        active?.removeAttribute('aria-current');
        current?.setAttribute('aria-current','step');
        active=current;
      }
    }
    const sync=()=>showPosition();
    ['seeking','seeked','pause','ended'].forEach(name=>movie.addEventListener(name,sync));
    if(movie.requestVideoFrameCallback){
      let callback;
      const follow=(_,frame)=>{
        if(movie.paused)return;
        showPosition(frame.mediaTime);
        callback=movie.requestVideoFrameCallback(follow);
      };
      movie.addEventListener('playing',()=>{
        if(callback)movie.cancelVideoFrameCallback(callback);
        callback=movie.requestVideoFrameCallback(follow);
      });
    }else movie.addEventListener('timeupdate',sync);
    showPosition();
  });
  all('[data-cue]').forEach(button=>button.onclick=async()=>{
    const track=one('audio,video',button.closest('section'));
    if(track.matches('video'))track.scrollIntoView({block:'nearest'});
    track.currentTime=Number(button.dataset.cue);
    try{await track.play()}catch{track.focus()}
  });
  document.addEventListener('keydown',e=>{
    if(e.defaultPrevented)return;
    if((e.key.toLowerCase()==='k'&&(e.metaKey||e.ctrlKey))||(e.key==='/'&&!finder.open&&!viewer.open&&e.target.tagName!=='INPUT')){
      e.preventDefault();search();return;
    }
    if(e.key==='Escape'&&document.body.classList.contains('menu-open'))menu(false);
    if(viewer.open&&!box.classList.contains('actual')&&['ArrowRight','ArrowLeft'].includes(e.key)){
      e.preventDefault();active.step(e.key==='ArrowRight'?1:-1);
    }
  });
})();

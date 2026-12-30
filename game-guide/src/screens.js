'use strict';
(()=>{
  const one=s=>document.querySelector(s);
  const index=one('.screen-index');
  if(index){
    const links=[...index.querySelectorAll('[data-category]')];
    const groups=[...index.querySelectorAll('[data-set]')];
    const select=one('.screen-filters select'), filters=one('.screen-filters');
    select.parentElement.hidden=false;
    function filter(){
      const name=links.find(a=>a.hash===location.hash)?.dataset.category??'all';
      select.value=name;
      links.forEach(a=>{
        if(a.dataset.category===name)a.setAttribute('aria-current','true');
        else a.removeAttribute('aria-current');
      });
      let count=0,views=0;
      for(const group of groups){
        group.hidden=name!=='all'&&group.dataset.set!==name;
        if(!group.hidden)for(const card of group.querySelectorAll('.screen-card')){
          count++;
          views+=Number(card.dataset.views);
        }
      }
      one('.screen-count').textContent=count+' screens · '+views+' views';
    }
    function choose(hash){
      if(hash!==location.hash)history.pushState(null,'',hash);
      filter();
      if(filters.getBoundingClientRect().top<0)filters.scrollIntoView({block:'start'});
    }
    for(const a of links)a.onclick=e=>{
      if(e.metaKey||e.ctrlKey||e.altKey||e.shiftKey)return;
      e.preventDefault();
      choose(a.hash);
    };
    select.onchange=()=>choose('#mac-'+select.value);
    addEventListener('popstate',filter);
    addEventListener('hashchange',filter);
    filter();
    if(location.hash.startsWith('#mac-'))filters.scrollIntoView({block:'start'});
    if(location.hash.startsWith('#screen-')){
      const card=document.getElementById(location.hash.slice(1));
      card?.scrollIntoView({block:'center'});
      card?.focus({preventScroll:true});
    }
    return;
  }

  const box=one('.screen-canvas'), plate=one('.screen-image'), marker=one('.selection');
  const zoom=one('#actual'), mark=one('#mark'), clear=one('#clear-mark'), help=one('#mark-help');
  const note=one('#note'), copy=one('#copy-screen'), copyNote=one('#copy-note'), notice=one('.notice');
  const width=3840, height=2160;
  const pinLabel='Click a point or drag a box. You can also use the arrow keys and Enter.';
  const normalLabel='4K capture. Press Enter to zoom.';
  let large=false, choosing=false, selection=null, cursor=null, drag=null, timer;
  for(const el of [zoom,mark,copy])el.hidden=false;
  const clamp=(n,max)=>Math.max(0,Math.min(max,n));
  // Coordinates always refer to the native capture, never the browser window.
  function point(e){
    const r=plate.getBoundingClientRect();
    return [clamp(Math.floor((e.clientX-r.left)*width/r.width),width-1),
            clamp(Math.floor((e.clientY-r.top)*height/r.height),height-1)];
  }
  function area(a,b){
    return [Math.min(a[0],b[0]),Math.min(a[1],b[1]),Math.abs(a[0]-b[0])+1,Math.abs(a[1]-b[1])+1];
  }
  function center(s){
    if(!s)return [width/2,height/2];
    const [x,y,w=1,h=1]=s;
    return [Math.floor(x+w/2),Math.floor(y+h/2)];
  }
  function pan([x,y]){
    box.scrollLeft=x-box.clientWidth/2;
    box.scrollTop=y-box.clientHeight/2;
  }
  function scale(target){
    large=!large;
    box.classList.toggle('actual',large);
    zoom.textContent=large?'Fit':'1:1';
    zoom.title=large?'Fit the whole image':'Zoom to original size';
    zoom.setAttribute('aria-pressed',String(large));
    if(large)pan(target??center(selection));
    else box.scrollTo(0,0);
  }
  function paint(s){
    marker.hidden=!s;
    if(!s)return;
    const [x,y,w,h]=s;
    marker.classList.toggle('rectangle',s.length===4);
    marker.style.left=100*x/width+'%';
    marker.style.top=100*y/height+'%';
    marker.style.width=w ? 100*w/width+'%':'';
    marker.style.height=h ? 100*h/height+'%':'';
  }
  function update(){
    box.classList.toggle('marking',choosing);
    box.setAttribute('aria-label',choosing?pinLabel:normalLabel);
    mark.setAttribute('aria-pressed',String(choosing));
    one('.annotation').hidden=!choosing&&!selection;
    one('.note-entry').hidden=!selection||choosing;
    one('#copy-screen span').textContent=selection?'Copy marked link':'Copy link';
    clear.textContent=choosing?'Cancel':'Clear';
    help.textContent=choosing?pinLabel:selection?'Marked at '+selection.slice(0,2).join(', ')+(selection.length===4?' · '+selection.slice(2).join(' × ')+' px':' px'):'';
    paint(selection);
  }
  function notifyMark(){
    document.dispatchEvent(new CustomEvent('screenmark',{detail:selection}));
  }
  function commit(s){
    selection=s;
    choosing=false;
    const url=new URL(location.href);
    url.hash=s?'pin='+s.join(','):'';
    history.replaceState(null,'',url);
    update();
    notifyMark();
    if(s)one('.annotation').scrollIntoView({block:'nearest'});
  }
  function readPin(){
    if(!/^#pin=\d{1,4},\d{1,4}(?:,\d{1,4},\d{1,4})?$/.test(location.hash))return null;
    const s=location.hash.slice(5).split(',').map(Number);
    const [x,y,w=1,h=1]=s;
    return w&&h&&x+w<=width&&y+h<=height?s:null;
  }
  function restore(){
    choosing=false;
    selection=readPin();
    note.value='';
    update();
    notifyMark();
    if(large)pan(center(selection));
  }
  restore();
  addEventListener('hashchange',restore);
  mark.onclick=()=>{
    choosing=!choosing;
    cursor=selection?center(selection):large?[Math.round(box.scrollLeft+box.clientWidth/2),Math.round(box.scrollTop+box.clientHeight/2)]:center(null);
    update();
    if(choosing){
      one('.annotation').scrollIntoView({block:'nearest'});
      box.focus({preventScroll:true});
      if(box.matches(':focus-visible'))paint(cursor);
    }
  };
  clear.onclick=()=>{
    if(choosing){choosing=false;update();}
    else{note.value='';commit(null);}
    mark.focus({preventScroll:true});
  };
  zoom.onclick=()=>{
    scale();
    if(large)box.focus({preventScroll:true});
  };
  plate.onpointerdown=e=>{
    if(!e.isPrimary||e.button!==0)return;
    drag={x:e.clientX,y:e.clientY,point:point(e),left:box.scrollLeft,top:box.scrollTop,id:e.pointerId};
    plate.setPointerCapture(e.pointerId);
  };
  function moved(e){return Math.hypot(e.clientX-drag.x,e.clientY-drag.y)>5}
  plate.onpointermove=e=>{
    if(!drag||e.pointerId!==drag.id)return;
    if(choosing)paint(moved(e)?area(drag.point,point(e)):point(e));
    else if(large){
      box.scrollTo(drag.left+drag.x-e.clientX,drag.top+drag.y-e.clientY);
    }
  };
  plate.onpointerup=e=>{
    if(!drag||e.pointerId!==drag.id)return;
    if(choosing)commit(moved(e)?area(drag.point,point(e)):point(e));
    else if(!moved(e))scale(point(e));
    drag=null;
  };
  plate.onlostpointercapture=()=>{drag=null;paint(selection)};
  document.addEventListener('keydown',e=>{
    if(e.metaKey||e.ctrlKey||e.altKey||e.isComposing||e.defaultPrevented||e.target.matches('input,textarea,select'))return;
    if(e.key==='Escape'){
      if(choosing)clear.click();
      else if(large)scale();
      else one('.all-screens').click();
      return;
    }
    if(e.target===box&&e.key==='Enter'){
      e.preventDefault();
      if(choosing)commit(cursor);else scale();
      return;
    }
    if(!['ArrowUp','ArrowDown','ArrowLeft','ArrowRight'].includes(e.key))return;
    if(choosing){
      e.preventDefault();
      const step=e.shiftKey?1:large?8:40;
      const dx=Number(e.key==='ArrowRight')-Number(e.key==='ArrowLeft');
      const dy=Number(e.key==='ArrowDown')-Number(e.key==='ArrowUp');
      cursor=[clamp(cursor[0]+dx*step,width-1),clamp(cursor[1]+dy*step,height-1)];
      paint(cursor);
      if(large)pan(cursor);
      help.textContent=cursor.join(', ')+' px · Enter to mark';
    }else if(!large&&(e.key==='ArrowLeft'||e.key==='ArrowRight')){
      e.preventDefault();
      one(e.key==='ArrowLeft'?'a[rel=prev]':'a[rel=next]').click();
    }
  });
  async function copyText(text,message){
    try{
      await navigator.clipboard.writeText(text);
      notice.textContent=message;
      clearTimeout(timer);
      timer=setTimeout(()=>{notice.textContent=''},1900);
    }catch{window.prompt('Copy for chat',text)}
  }
  copy.onclick=()=>copyText(location.href,selection?'Marked link copied':'Screen link copied');
  copyNote.onclick=()=>{
    const detail=note.value.trim();
    const message=[document.title.split(' · Interface')[0],detail,location.href].filter(Boolean).join('\n');
    copyText(message,'Note and marked link copied');
  };
  note.onkeydown=e=>{if(e.key==='Enter'&&!e.isComposing)copyNote.click()};
})();

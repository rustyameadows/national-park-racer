'use strict';
(()=>{
  const all=(sel,root=document)=>[...root.querySelectorAll(sel)];
  const one=(sel,root=document)=>root.querySelector(sel);
  const options=new URLSearchParams(location.search);
  const linked=el=>location.hash==='#'+el.id;
  for(const f of all('.match')){
    const choices=all('[data-layout-choice]',f),range=one('input',f);
    const pair=one('.matched-views',f),frames=all('.frame',f);
    const slide=()=>{
      pair.style.setProperty('--split',range.value+'%');
      range.setAttribute('aria-valuetext',range.value+'% photograph, '+(100-range.value)+'% game');
    };
    range.oninput=slide;
    slide();
    for(const choice of choices)choice.onclick=()=>{
      const layout=choice.dataset.layoutChoice;
      f.dataset.layout=layout;
      choices.forEach(c=>c.setAttribute('aria-pressed',String(c===choice)));
      frames.forEach(frame=>frame.tabIndex=layout==='slide'?-1:0);
      one('.match-tip',f).textContent=layout==='slide'?'Drag to compare':'Select a view to enlarge';
    };
    if(linked(f)){
      if(options.has('split'))range.value=options.get('split');
      slide();
      choices.find(c=>c.dataset.layoutChoice===options.get('compare'))?.click();
    }
  }
  for(const trace of all('.trace')){
    const buttons=all('[data-view]',trace),lines=all('[data-trace]',trace);
    const strokes=all('use',trace).map(el=>[el,Number(el.getAttribute('stroke-width'))]);
    for(const b of lines)b.onclick=()=>{
      trace.dataset.line=b.dataset.trace;
      lines.forEach(other=>other.setAttribute('aria-pressed',String(other===b)));
    };
    for(const b of buttons)b.onclick=()=>{
      buttons.forEach(a=>a.setAttribute('aria-pressed',String(a===b)));
      one('.ground',trace).setAttribute('viewBox',b.dataset.view);
      one('figcaption',trace).textContent=b.dataset.caption;
      const scale=one('.scale-mark',trace);
      const full=b===buttons[0];
      for(const [line,width] of strokes)line.setAttribute('stroke-width',width*(full?1:.38));
      one('.ground .survey',trace).setAttribute('stroke-dasharray',full?'5 4':'2 1.6');
      one('span',scale).textContent=full?'100 m':'30 m';
    };
    if(linked(trace)){
      lines.find(l=>l.dataset.trace===options.get('lines'))?.click();
      buttons.find(b=>b.textContent===options.get('focus'))?.click();
    }
  }
  for(const chooser of all('.atlas-tabs')){
    const tabs=all('[data-map]',chooser);
    const map=chooser.closest('figure[data-map-view]');
    for(const tab of tabs){
      tab.onclick=()=>{
        if(map)map.dataset.mapView=tab.dataset.map;
        for(const item of tabs){
          item.setAttribute('aria-pressed',String(item===tab));
          const panel=document.getElementById(item.getAttribute('aria-controls'));
          panel.hidden=item!==tab;
        }
      };
    }
    if(map&&linked(map))tabs.find(t=>t.dataset.map===options.get('map'))?.click();
  }
  // A directory can load ten relief sheets at once. Reveal the overlay with
  // its image, so labels never float in empty space as the reader scrolls.
  for(const img of all('.plate>img')){
    if(img.complete)continue;
    const plate=img.parentElement;
    plate.classList.add('loading-sheet');
    const ready=()=>plate.classList.remove('loading-sheet');
    img.addEventListener('load',ready,{once:true});
    img.addEventListener('error',ready,{once:true});
  }
  for(const map of all('.map-pair')){
    const pins=all('[data-pin]',map);
    const light=target=>pins.forEach(p=>p.classList.toggle('focus-pin',p.dataset.pin===target?.dataset.pin));
    for(const p of pins){
      p.onpointerenter=()=>light(p);
      p.onpointerleave=()=>light();
      p.onfocus=()=>light(p);
      p.onblur=()=>light();
    }
  }
  for(const fig of all('.route-study')){
    const rows=JSON.parse(fig.dataset.samples),sectors=JSON.parse(fig.dataset.sectors);
    const range=one('input',fig),dot=one('.runner',fig),needle=one('.needle',fig);
    const last=rows.length-1;
    const gallery=one('.race-scenes',fig);
    const shots=gallery?JSON.parse(one('[data-stations]',fig).dataset.stations):[];
    const readings=all('.race-reading span',fig);
    let visible=0;
    if(gallery)gallery.addEventListener('race-photo',e=>jump(shots[e.detail]));
    function show(i,row=rows[i]){
      const [x,z,px,,d,ft]=row;
      const sector=sectors.findLast(([k])=>k<=i);
      const selected=one('[data-sample="'+i+'"]',fig);
      const name=!i?(sector?.[1]??'Start'):i===last?(sectors.length?'Finish':'End of lap'):(sector?.[1]??selected?.textContent??Math.round(px/8)+'% of lap');
      const height=ft===0?'Level with start':Math.abs(ft).toLocaleString('en-US')+' ft '+(ft>0?'above':'below')+' start';
      const distance=(d/1609.344).toFixed(2)+' mi';
      fig.dataset.at=String(d);
      if(gallery){
        const j=shots.reduce((best,k,j)=>Math.abs(d-rows[k][4])<Math.abs(d-rows[shots[best]][4])?j:best,0);
        if(j!==visible){
          readings[visible].setAttribute('aria-hidden','true');
          readings[j].removeAttribute('aria-hidden');
          visible=j;
        }
        gallery.dispatchEvent(new CustomEvent('race-position',{detail:j}));
      }
      dot.setAttribute('cx',x);dot.setAttribute('cy',z);
      needle.setAttribute('transform','translate('+px+' 0)');
      one('.station',fig).textContent=name;
      one('[data-rise]',fig).textContent=height;
      one('[data-distance]',fig).textContent=distance;
      range.setAttribute('aria-valuetext',name+', '+distance+', '+height);
      for(const b of all('[data-sample]',fig))b.setAttribute('aria-pressed',String(+b.dataset.sample===i));
    }
    function jump(i,row=rows[i]){
      range.value=String(Math.round(row[2]*1.25));
      show(i,row);
    }
    range.oninput=()=>{
      const x=range.valueAsNumber*.8;
      let i=rows.findIndex(r=>r[2]>=x);
      if(i<0)i=last;
      if(i>0 && x-rows[i-1][2]<rows[i][2]-x)i--;
      show(i);
    };
    all('[data-sample]',fig).forEach(b=>b.onclick=()=>jump(+b.dataset.sample));
    const map=one('.course-plan',fig);
    const layers=all('[data-course-layer]',fig);
    if(layers.length){
      const setLayer=layer=>{
        fig.dataset.plan=layer;
        const game=layer==='game';
        one('[data-overhead]',fig).setAttribute('display',game?'inline':'none');
        one('[data-game-note]',fig).hidden=!game;
        one('[data-map-note]',fig).hidden=game;
        for(const b of layers)b.setAttribute('aria-pressed',String(b.dataset.courseLayer===layer));
      };
      for(const b of layers)b.onclick=()=>setLayer(b.dataset.courseLayer);
      setLayer(linked(fig)&&options.get('plan')==='satellite'?'satellite':'game');
    }
    map.onclick=e=>{
      const p=new DOMPoint(e.clientX,e.clientY).matrixTransform(map.getScreenCTM().inverse());
      let best=Infinity,k=0;
      rows.forEach(([x,y],i)=>{
        const dist=Math.hypot(p.x-x,p.y-y);
        if(dist<best){best=dist;k=i;}
      });
      jump(k);
    };
    // A shared position can land between samples, especially on a long
    // stage. Follow the same line segments as the map and profile.
    function atMetres(at){
      if(!Number.isFinite(at)||at<=0)return jump(0);
      const i=rows.findIndex(row=>row[4]>=at);
      if(i<0)return jump(last);
      if(rows[i][4]===at)return jump(i);
      const a=rows[i-1],b=rows[i],t=(at-a[4])/(b[4]-a[4]);
      const pos=a.map((x,k)=>x+(b[k]-x)*t);
      pos[4]=at;
      pos[5]=Math.round(pos[5]);
      jump(t<.5?i-1:i,pos);
    }
    // Keep a paused film ready when jumping to its position on this page.
    // Ordinary URLs still work in a new tab or when shared.
    for(const a of all('.film-position,.lap-pair a')){
      a.addEventListener('click',e=>{
        if(e.metaKey||e.ctrlKey||e.shiftKey||e.altKey||a.pathname!==location.pathname)return;
        e.preventDefault();
        atMetres(Number(new URL(a.href).searchParams.get('metres')));
        fig.scrollIntoView({block:'start'});
        range.focus({preventScroll:true});
      });
    }
    const frame=gallery?all('.frame',gallery).findIndex(linked):-1;
    if(frame>=0)jump(shots[frame]);
    else atMetres(linked(fig)?Number(options.get('metres')):0);
  }
})();

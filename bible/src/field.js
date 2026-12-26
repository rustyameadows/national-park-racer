'use strict';
(()=>{
  const one=(selector,root)=>root.querySelector(selector);
  const all=(selector,root)=>[...root.querySelectorAll(selector)];
  const query=new URLSearchParams(location.search);
  const pressed=(button,on)=>button.setAttribute('aria-pressed',String(on));
  const nearest=(rows,error)=>rows.reduce((best,row,i)=>error(row)<error(rows[best])?i:best,0);
  const clamp=(x,low,high)=>Math.max(low,Math.min(x,high));
  const number=m=>Math.round(m).toLocaleString('en-US');
  const toView=(svg,rect)=>svg.setAttribute('viewBox',rect.join(' '));

  function prepare(panel,fig,opening){
    const get=sel=>one(sel,panel);
    const key=panel.dataset.option;
    const station=JSON.parse(panel.dataset.series),moments=JSON.parse(panel.dataset.moments);
    const sections=new Map(JSON.parse(panel.dataset.sections).map(([s,h])=>[s,h]));
    const chart=get('input'),map=get('.survey-map'),dot=get('[data-runner]'),credit=get('[data-map-credit]');
    const aerial=credit.textContent;
    const [left,top,w,h]=map.getAttribute('viewBox').split(' ').map(Number);
    const backgrounds=all('[data-back]',map);
    const photos=get('[data-back="photo"]'),land=get('[data-back="land"]');
    const ruler=get('.survey-ruler'),lens=get('[data-zoom]'),trail=get('[data-original]');
    const unit=+map.dataset.unit;
    const ends=all('g:not([data-mark]) > .map-stamp',map);
    const labels=all('[data-mark]',map);
    // Keep each observation on its surveyed point, moving only the label.
    // Two photo positions along Fighting Creek are just 20 m apart.
    function placeLabels([l,t,width,height]){
      if(!map.clientWidth)return;
      const px=width/map.clientWidth;
      const size=clamp(map.clientWidth/38,10,15)*px/12;
      const xy=moments.map(m=>station[m.i].slice(1,3));
      const packed=[];
      ends.forEach(g=>g.setAttribute('transform','scale('+size+')'));
      labels.forEach((group,i)=>{
        const [x,y]=xy[i];
        const visible=x>=l&&x<=l+width&&y>=t&&y<=t+height;
        group.setAttribute('display',visible?'inline':'none');
        if(!visible)return;
        let dx=0,dy=0;
        for(const r of [0,34,50,68,86]){
          const attempts=r?12:1;
          let free=false;
          for(let j=0;j<attempts;j++){
            const a=j*Math.PI/6;
            dx=r*Math.cos(a)*size;dy=r*Math.sin(a)*size;
            const X=x+dx,Y=y+dy;
            if(X<l+14*size||X>l+width-14*size||Y<t+14*size||Y>t+height-14*size)continue;
            if(packed.some(([u,v])=>Math.hypot(X-u,Y-v)<30*size))continue;
            if(xy.some(([u,v],k)=>i!==k&&Math.hypot(X-u,Y-v)<22*size))continue;
            free=true;break;
          }
          if(free)break;
        }
        packed.push([x+dx,y+dy]);
        one('.map-stamp',group).setAttribute('transform','translate('+dx+' '+dy+') scale('+size+')');
        for(const line of all('[data-leader]',group))line.setAttribute('d','M0 0L'+dx+' '+dy);
      });
      return size;
    }
    const distance=station.at(-1)[0];
    const restored=opening===key && location.hash==='#route-study';
    let layer=restored&&query.get('layer')==='land'?'land':'photo';
    let close=restored&&query.get('zoom')==='close';
    let showTrail=!restored||query.get('trail')!=='off';
    // Work in the orthophoto's projected metres. A detail tile overlays its
    // own footprint. It must never be stretched to fill a different window.
    function display(){
      const i=chart.valueAsNumber;
      const [d,x,y,ground,separate,s,flag]=station[i];
      const target=moments.find(m=>m.i===i);
      const nearby=moments[nearest(moments,m=>Math.abs(d-station[m.i][0]))];
      const name=target?.title||(i===0?'Start':i===station.length-1?'Finish':'Near '+nearby.title);
      const measures=[number(d)+' m from start',(d/1609.344).toFixed(2)+' mi',`Ground ${ground.toFixed(1)} m`];
      if(separate!==null)measures.push((key==='fighting'?'Game ':'Estimate ')+separate.toFixed(1)+' m');
      else if(sections.has(s))measures.push('Pavement '+sections.get(s).toFixed(1)+' m');
      else if(flag)measures.push(flag);
      get('[data-focus]').textContent=name;
      get('[data-readout]').textContent=measures.join(' · ');
      const note=get('[data-observation]');
      if(note.textContent!==nearby.note)note.textContent=nearby.note;
      for(const item of all('[data-evidence]',panel))item.hidden=+item.dataset.evidence!==nearby.i;
      chart.setAttribute('aria-valuetext',name+', '+measures.join(', '));
      get('[data-axis]').setAttribute('d','M'+(800*d/distance)+' 0V130');
      all('[data-at]',panel).forEach(b=>pressed(b,+b.dataset.at===i));
      all('[data-mark]',map).forEach(g=>g.classList.toggle('selected',moments[+g.dataset.mark].i===i));
      const factor=close?4:1;
      const image=layer==='photo'?photos:land;
      const minX=image.x.baseVal.value,minY=image.y.baseVal.value;
      const window=close?[clamp(x-w/8,minX,minX+image.width.baseVal.value-w/4),
        clamp(y-h/8,minY,minY+image.height.baseVal.value-h/4),w/4,h/4]:[left,top,w,h];
      toView(map,window);
      const size=placeLabels(window)??unit/factor;
      dot.setAttribute('r',size*(target?17:9));
      dot.setAttribute('cx',x);dot.setAttribute('cy',y);
      ruler.style.width=(100*+map.dataset.scale/w)+'%';
      ruler.textContent=(+map.dataset.scale/factor)+' m';
      for(const b of backgrounds){
        const visible=layer==='land'?b===land:(b===photos||close&&b!==land);
        b.setAttribute('display',visible?'inline':'none');
      }
      credit.textContent=layer==='land'?'USGS 3DEP · Shaded bare earth':aerial;
      for(const button of all('[data-layer]',panel))pressed(button,button.dataset.layer===layer);
      pressed(lens,close);one('span',lens).textContent=close?'Full line':'Closer';
      if(trail){
        get('[data-trail]').setAttribute('display',showTrail?'inline':'none');
        pressed(trail,showTrail);
        trail.textContent=showTrail?'Hide original trail':'Show original trail';
      }
      Object.assign(fig.dataset,{line:key,metres:String(d),layer,zoom:close?'close':'full',trail:trail?(showTrail?'on':'off'):''});
    }
    function jump(index){chart.value=String(index);display();}
    chart.oninput=display;
    for(const button of all('[data-at]',panel))button.onclick=()=>jump(+button.dataset.at);
    for(const button of all('[data-layer]',panel))button.onclick=()=>{layer=button.dataset.layer;display();};
    lens.onclick=()=>{close=!close;display();};
    if(trail)trail.onclick=()=>{showTrail=!showTrail;display();};
    map.onclick=event=>{
      const mark=event.target.closest('[data-mark]');
      if(mark){jump(moments[+mark.dataset.mark].i);return;}
      const p=new DOMPoint(event.clientX,event.clientY).matrixTransform(map.getScreenCTM().inverse());
      jump(nearest(station,([,x,y])=>(x-p.x)**2+(y-p.y)**2));
    };
    const metre=Number(query.get('metres'));
    chart.value=String(restored&&query.has('metres')&&Number.isFinite(metre)
      ?nearest(station,([d])=>Math.abs(d-metre)):moments[0].i);
    new ResizeObserver(()=>{if(!panel.hidden)display();}).observe(map);
    return display;
  }
  for(const fig of document.querySelectorAll('.survey')){
    const buttons=all('[data-choice]',fig),panels=all('[data-option]',fig);
    const opening=location.hash.startsWith('#option-')?location.hash.slice(8):query.get('line');
    const views=panels.map(p=>prepare(p,fig,opening));
    function select(index){
      panels.forEach((p,i)=>{p.hidden=i!==index;pressed(buttons[i],i===index);});
      views[index]();
    }
    buttons.forEach((b,i)=>b.onclick=()=>select(i));
    select(Math.max(0,panels.findIndex(p=>p.dataset.option===opening)));
  }

  for(const fig of document.querySelectorAll('.visits')){
    const scenes=all('[data-scene]',fig),buttons=all('[data-visit]',fig);
    const menu=one('select',fig);
    function select(index){
      menu.selectedIndex=index;
      scenes.forEach((panel,i)=>{
        panel.hidden=i!==index;
        pressed(buttons[i],i===index);
      });
      fig.dataset.point=scenes[index].dataset.scene;
    }
    menu.onchange=()=>select(menu.selectedIndex);
    buttons.forEach((button,index)=>button.onclick=()=>select(index));
    select(Math.max(0,buttons.findIndex(b=>b.dataset.visit===query.get('point'))));
  }

  for(const fig of document.querySelectorAll('.valley-study')){
    const stations=JSON.parse(fig.dataset.valley);
    const get=sel=>one(sel,fig);
    const control=get('select'),slider=get('input');
    let eye=query.get('eye')==='1'?1:0;
    let base=query.get('base')==='land'?'land':'photo';
    const compass=['N','NE','E','SE','S','SW','W','NW'];
    const station=()=>stations.find(row=>row.s===Number(control.value));
    if(stations.some(row=>row.s===Number(query.get('stand'))))control.value=String(+query.get('stand'));
    if(query.has('az')&&Number.isInteger(+query.get('az')))slider.value=query.get('az');
    const pitchMax=Math.ceil(Math.max(...stations.flatMap(s=>s.scans.flat(2).filter((_,i)=>i%3!==2))));
    function draw(){
      const {s,x,y,scans}=station();
      const az=slider.valueAsNumber,rows=scans[eye];
      const [foreground,ridge,range]=rows[az];
      const delta=ridge-foreground;
      const view=Array.from({length:91},(_,i)=>rows[(az-45+i+360)%360]);
      // Keep a common vertical scale, including when the selected eye changes.
      const points=k=>'M'+view.map((r,i)=>(600*i/90).toFixed(1)+','+(165-157*r[k]/pitchMax).toFixed(2)).join(' ');
      get('[data-far]').setAttribute('d',points(1));
      get('[data-near]').setAttribute('d',points(0)+'V195H0Z');
      get('[data-camera]').setAttribute('transform',`translate(${x} ${y}) rotate(${az})`);
      get('[data-angle]').textContent=az+'° '+compass[Math.round(az/45)%8];
      const comparison=Math.abs(delta)<.005?'level with':Math.abs(delta).toFixed(2)+'° '+(delta>0?'above':'below');
      const value=`${(range/1000).toFixed(2)} km away, the ridge sits ${comparison} the foreground.`;
      get('[data-margin]').textContent=value;
      slider.setAttribute('aria-valuetext',az+' degrees. '+value);
      all('[data-eye]',fig).forEach(b=>pressed(b,+b.dataset.eye===eye));
      all('[data-base]',fig).forEach(b=>pressed(b,b.dataset.base===base));
      all('[data-back]',fig).forEach(b=>b.setAttribute('display',b.dataset.back===base?'inline':'none'));
      Object.assign(fig.dataset,{stand:String(s),az:String(az),eye:String(eye),base});
    }
    slider.oninput=draw;
    control.onchange=()=>{slider.value=station().heading;draw();};
    get('[data-aim]').onclick=control.onchange;
    for(const b of all('[data-eye]',fig))b.onclick=()=>{eye=+b.dataset.eye;draw();};
    for(const b of all('[data-base]',fig))b.onclick=()=>{base=b.dataset.base;draw();};
    draw();
  }

  for(const fig of document.querySelectorAll('.deck-study')){
    const samples=JSON.parse(fig.dataset.deck);
    const get=sel=>one(sel,fig);
    const slider=get('input'),shortcuts=all('[data-deck-point]',fig);
    function show(index){
      const [s,rise,gap,x,pavement,ground]=samples[index];
      fig.dataset.at=String(s);
      const side=rise>0?'right':'left';
      const bank=Math.abs(rise).toFixed(2)+'% '+side+' up';
      slider.value=String(index);
      slider.setAttribute('aria-valuetext',`${s-samples[0][0]} metres in, ${bank}, ${gap.toFixed(2)} metres above ground`);
      get('[data-location]').textContent=(s-samples[0][0])+' m into the study';
      get('[data-bank]').textContent=bank;
      get('[data-gap]').textContent=gap.toFixed(2)+' m';
      get('[data-tilt]').setAttribute('transform',`rotate(${-Math.atan(rise/100)*180/Math.PI} 170 50)`);
      get('[data-vertical]').setAttribute('d',`M${x} 0V180`);
      get('[data-gauge]').setAttribute('d',`M${x} ${pavement}V${ground}`);
      shortcuts.forEach(b=>pressed(b,+b.dataset.deckPoint===s));
    }
    slider.oninput=()=>show(slider.valueAsNumber);
    shortcuts.forEach(b=>b.onclick=()=>show(samples.findIndex(r=>r[0]===+b.dataset.deckPoint)));
    const bookmark=samples.findIndex(r=>r[0]===Number(query.get('station')));
    show(bookmark>=0?bookmark:slider.valueAsNumber);
  }
})();

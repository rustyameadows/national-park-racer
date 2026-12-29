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
      if(separate!==null)measures.push((panel.dataset.surface||(key==='fighting'?'Game':'Estimate'))+' '+separate.toFixed(1)+' m');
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
        const visible=layer==='land'?b===land:(b===photos||b.dataset.back==='tile'||close&&b!==land);
        b.setAttribute('display',visible?'inline':'none');
      }
      credit.textContent=layer==='land'?credit.dataset.groundCredit:aerial;
      for(const button of all('[data-layer]',panel))pressed(button,button.dataset.layer===layer);
      pressed(lens,close);one('span',lens).textContent=close?'Full line':'Closer';
      if(trail){
        get('[data-trail]').setAttribute('display',showTrail?'inline':'none');
        pressed(trail,showTrail);
        trail.textContent=(showTrail?'Hide ':'Show ')+trail.dataset.label;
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

  for(const fig of all('.guide-board',document)){
    const get=selector=>one(selector,fig);
    const buttons=all('[data-guide-stop]',fig);
    const plates=all('[data-plate]',fig);
    const map=get('.guide-canvas svg'),frame=get('.guide-canvas');
    const pinLinks=all('.guide-pin',fig),slider=get('input');
    const here=get('.guide-now'),end=get('.guide-end'),scale=get('.guide-scale');
    const region=fig.dataset.area.split(' ').map(Number);
    const sheet=fig.dataset.sheet?.split(' ').map(Number);
    if(sheet&&!fig.dataset.region)frame.style.setProperty('--paper-ratio',String(Math.max(1,sheet[2]/sheet[3])));
    const state=fig.dataset;
    const miles=d=>(d/1609.344).toFixed(2);
    let path,extent,length,previous;
    const leaders=document.createElementNS('http://www.w3.org/2000/svg','path');
    leaders.setAttribute('class','guide-leaders');
    map.insertBefore(leaders,end);

    function selectView(key,value,fallback){
      const choices=all('[data-'+key+']',fig);
      state[key]=choices.some(b=>b.dataset[key]===value)?value:fallback;
      for(const b of choices){
        pressed(b,b.dataset[key]===state[key]);
        b.onclick=()=>{ selectView(key,b.dataset[key],fallback); draw(); };
      }
      if(key==='surface'){
        plates.forEach(el=>el.setAttribute('display',el.dataset.plate===state.surface?'inline':'none'));
        get('.guide-credit').hidden=state.surface!=='satellite';
      }
    }
    function position(d){
      let l=0,r=path.length-1;
      while(r-l>1){
        const i=(l+r)>>1;
        if(path[i][2]>d)r=i;else l=i;
      }
      const [x,z,a]=path[l],[u,v,b]=path[r];
      const t=clamp((d-a)/(b-a),0,1);
      return [x+(u-x)*t,z+(v-z)*t];
    }
    // Labels may move. Keep their leaders fixed to the actual free starts.
    function layout([left,top],width,height,unit){
      const used=[],strokes=[];
      // The type and the full link target grow on wide displays. Measure
      // the target once, including its padding, before laying out the group.
      const sample=pinLinks[0];
      if(!sample)return;
      sample.hidden=false;
      const diameter=Math.ceil(sample.getBoundingClientRect().width);
      const gap=diameter+1,edge=gap/2+1,radius=edge+6,step=gap/4;
      // Keep photo pins clear of the moving marker and both endpoints.
      const guard=[];
      for(let i=1;i<path.length;i++){
        const dx=(path[i][0]-path[i-1][0])/unit,dy=(path[i][1]-path[i-1][1])/unit;
        const a=(path[i-1][0]-left)/unit,b=(path[i-1][1]-top)/unit;
        if(Math.max(a,a+dx)<-radius||Math.min(a,a+dx)>width+radius||
           Math.max(b,b+dy)<-radius||Math.min(b,b+dy)>height+radius)continue;
        const count=Math.max(1,Math.ceil(Math.hypot(dx,dy)/8));
        for(let j=0;j<=count;j++)guard.push([a+dx*j/count,b+dy*j/count]);
      }
      for(const pin of pinLinks){
        const x=(+pin.dataset.x-left)/unit,y=(+pin.dataset.z-top)/unit;
        pin.hidden=x<0||y<0||x>width||y>height;
        if(pin.hidden)continue;
        let a=x,b=y;
        for(let i=0;i<640;i++){
          const r=Math.sqrt(i)*step;
          a=clamp(x+Math.cos(i*2.4)*r,edge,width-edge);
          b=clamp(y+Math.sin(i*2.4)*r,edge,height-edge);
          if((a<width-1.7*gap||b>1.4*gap)&&(a>78+gap||b<height-1.54*gap)&&
             used.every(([u,v])=>Math.max(Math.abs(a-u),Math.abs(b-v))>=gap)&&
             guard.every(([u,v])=>(a-u)**2+(b-v)**2>radius**2))break;
        }
        used.push([a,b]);
        pin.style.left=a+'px';pin.style.top=b+'px';
        if(Math.hypot(a-x,b-y)>3)strokes.push('M'+pin.dataset.x+' '+pin.dataset.z+'L'+(a*unit+left)+' '+(b*unit+top));
      }
      leaders.setAttribute('d',strokes.join(''));
    }
    function draw(){
      const width=frame.clientWidth,height=frame.clientHeight;
      if(!width||!height)return;
      const d=clamp(+slider.value,0,length);
      const [x,z]=position(d);
      state.distance=d.toFixed(2);
      const reverse=get('.guide-back');
      if(reverse){
        reverse.hidden=reverse.dataset.from!==state.guide;
        if(!reverse.hidden){
          const options=new URLSearchParams({guide:reverse.dataset.to,distance:(length-d).toFixed(2),
            surface:state.surface,focus:state.focus});
          reverse.search=options.toString();
        }
      }
      get('[data-span]').textContent=miles(d)+' / '+miles(length)+' mi';
      slider.setAttribute('aria-valuetext',miles(d)+' of '+miles(length)+' miles');
      let [x1,z1,x2,z2]=extent;
      if(state.focus==='area'){
        const [l,t,w,h]=region;
        x1=Math.min(l,x1);z1=Math.min(t,z1);x2=Math.max(l+w,x2);z2=Math.max(t+h,z2);
      }
      const detail=state.focus==='close';
      const pad=state.focus==='area'?Math.min(66,width*.115):66;
      let unit=Math.max((x2-x1)/(width-pad),(z2-z1)/(height-pad),.32);
      if(detail)unit=Math.max(.22,Math.min(unit*.349,1690/width));
      // Keep the complete drive in frame when the route runs near a
      // paper-map edge. Use the identical extent on both layers so a
      // switch from the game to photography never shifts the road.
      if(sheet)unit=Math.min(unit,sheet[2]/width,sheet[3]/height);
      let l=(detail?x:(x1+x2)/2)-width*unit/2;
      let t=(detail?z:(z1+z2)/2)-height*unit/2;
      if(sheet){
        const [west,top,w,h]=sheet;
        l=clamp(l,west,west+w-width*unit);
        t=clamp(t,top,top+h-height*unit);
      }
      const box=[l,t,width*unit,height*unit];
      if(previous!==box.join()){
        previous=box.join();
        toView(map,box);
        const target=unit*Math.min(width*.23,78);
        const factor=10**Math.floor(Math.log10(target));
        const m=factor*(target>=5*factor?5:target>=2*factor?2:1);
        scale.textContent=m>=1000?m/1000+' km':m+' m';
        scale.style.width=(m/unit)+'px';
        layout(box,width,height,unit);
      }
      here.setAttribute('cx',x);here.setAttribute('cy',z);here.setAttribute('r',7.5*unit);
      const [a,b]=path.at(-1);
      end.setAttribute('x',a-5*unit);end.setAttribute('y',b-5*unit);
      end.setAttribute('width',10*unit);end.setAttribute('height',10*unit);
      end.setAttribute('display',Math.hypot(a-path[0][0],b-path[0][1])<4?'none':'inline');
    }
    function select(b,at=0){
      buttons.forEach(button=>pressed(button,button===b));
      const {guideStop,total,samples,start,intro}=b.dataset;
      path=JSON.parse(samples);
      length=+total;
      const x=path.map(v=>v[0]),z=path.map(v=>v[1]);
      extent=[Math.min(...x),Math.min(...z),Math.max(...x),Math.max(...z)];
      const line='M'+path.map(([u,v])=>u+' '+v).join(' ');
      get('.guide-ink').setAttribute('d',line);
      get('.guide-outline').setAttribute('d',line);
      get('.guide-intro p').textContent=intro;
      get('.guide-intro a').hash=start;
      const label=one('strong',b).textContent;
      get('[data-travel]').textContent=label;
      slider.setAttribute('aria-label','Explore distance along '+label);
      state.guide=guideStop;
      slider.max=total;
      slider.value=Number.isFinite(at)?clamp(at,0,length):0;
      previous='';
      draw();
    }
    // Long straight stretches have few vertices. Project onto each
    // segment to make every point selectable, including on a return leg.
    map.onclick=e=>{
      const matrix=map.getScreenCTM();
      if(!matrix)return;
      const p=new DOMPoint(e.clientX,e.clientY).matrixTransform(matrix.inverse());
      let best=Infinity,d=0;
      for(let i=1;i<path.length;i++){
        const [x,z,a]=path[i-1],[u,v,b]=path[i],dx=u-x,dz=v-z;
        const t=clamp(((p.x-x)*dx+(p.y-z)*dz)/(dx*dx+dz*dz||1),0,1);
        const error=(x+t*dx-p.x)**2+(z+t*dz-p.y)**2;
        const station=a+t*(b-a);
        if(error<best-1e-6||(Math.abs(error-best)<1e-6&&
           Math.abs(station-slider.value)<Math.abs(d-slider.value))){
          best=error;d=station;
        }
      }
      slider.value=d;
      draw();
    };
    slider.oninput=draw;
    buttons.forEach(b=>b.onclick=()=>select(b));
    selectView('surface',query.get('surface'),'game');
    selectView('focus',query.get('focus'),'guide');
    select(buttons.find(b=>b.dataset.guideStop===query.get('guide'))??buttons[+state.first],+query.get('distance'));
    new ResizeObserver(draw).observe(frame);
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
    const hashScene=document.getElementById(location.hash.slice(1))?.closest('[data-scene]');
    const initial=hashScene?.dataset.scene??query.get('point');
    select(Math.max(0,buttons.findIndex(b=>b.dataset.visit===initial)));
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

import {Relief} from './relief.js';
import {campSites,laneFor} from './camp-index.js';
import {Letters,furniture,gateway} from './atlas-ink.js';
import {gateGlyph,stopDistance,closestStop,prettyDistance} from './itineraries.js';
import {clamp} from './land.js';
import {landmarks} from './itineraries.js';
const glyph=path=>'<svg aria-hidden="true" viewBox="0 0 24 24"><path d="'+path+'"/></svg>';
const compass=glyph('M12 2v4m-10 6h4m6 10v-4m10-6h-4M4 12a8 8 0 1 0 16 0a8 8 0 1 0-16 0m8-2a2 2 0 1 0 0 4a2 2 0 1 0 0-4');
const drop=glyph('M12 22c2-3 7-7 7-13a7 7 0 1 0-14 0c0 6 5 10 7 13zM9.5 9a2.5 2.5 0 1 0 5 0a2.5 2.5 0 1 0-5 0');
const fit=glyph('M9 4H4v5m11-5h5v5M4 15v5h5m6 0h5v-5M8 12h8');
const go=glyph('M3 12h18m-7-7 7 7-7 7');
const fmt=n=>('0'+(n+1)).slice(-2);
const pi=Math.PI;

export class Atlas{
 constructor(r,dialog,root){
  this.r=r;this.dialog=dialog;this.root=root;
  this.image=r.relief||=new Relief(r);
  this.abort=new AbortController();this.halt=this.abort.signal;
  this.fetching=new Set();this.bad=new Set();this.queue=[];
  this.zoom=1;this.cx=this.image.midX;this.cz=this.image.midZ;
  this.wait=false;this.points=r.waypoints;
  this.frame=0;this.contacts=new Map();this.dots=[];
  this.self=r.at;
  this.sites=campSites(r.meta);this.numbers=[];
  root.innerHTML='<div class="fieldAtlas">'+
   '<div class="atlasPage"><div class="chart"><canvas aria-label="Terrain, roads, trails and your drive. Pan the map or choose a stop."></canvas>'+
    '<div class="atTools"><button data-tool="you" aria-label="Find my position" title="Find me (R)">'+compass+'</button>'+
    '<button data-tool="fit" aria-label="Fit park" title="Whole park (Home)">'+fit+'</button><button data-tool="out" aria-label="Zoom out">−</button><button data-tool="in" aria-label="Zoom in">+</button></div>'+
    '<div class="atWait" hidden role="status"><b></b><progress></progress><span>Close the map to cancel</span></div>'+
    '<div class="atMileage" hidden><i></i><span></span></div>'+
   '</div><div class="atFoot"></div></div>'+
   '<div class="atPlaces"><div class="atTag"><span>Places</span><button data-tool="local">Trail guide '+go+'</button></div><div class="atRows"></div>'+
    '<div class="atSelection"><div class="atDesc"><strong></strong><small></small></div>'+
    '<div class="atAction"><button data-tool="pin" title="Pin this destination" aria-label="Pin this destination">'+drop+'</button>'+
    '<button data-tool="tour">Guided drive</button><button class="primary" data-tool="start">Go here '+go+'</button></div>'+
   '</div></div></div>';
  const get=t=>root.querySelector(t);
  this.tool=t=>get('[data-tool="'+t+'"]');
  this.waiting=get('.atWait');this.tag=get('.atTag');this.canvas=get('canvas');this.ctx=this.canvas.getContext('2d');
  this.closeKey=document.createElement('span');this.closeKey.className='atBackKey';
  dialog.querySelector('#dismiss').append(this.closeKey);
  if(r.journey.metres>1){
   get('.atMileage').hidden=false;
   get('.atMileage span').textContent='Your trail  ·  '+prettyDistance(r.journey.metres);
  }
  this.name=get('.atDesc strong');this.label=get('.atDesc small');
  this.label.setAttribute('aria-live','polite');
  this.buttons=this.points.map(p=>{
   const el=document.createElement('button');
   const gate=gateGlyph(p);
   el.innerHTML='<span class="atN'+(p.camp?' atCamp':gate?' atGate':'')+'">'+(gate||fmt(p.i))+'</span><span class="atLoc">'+p.name+'</span><small>'+prettyDistance(stopDistance(p,this.self))+'</small>';
   if(this.hasDrive(p)){
    const flag=document.createElement('span');
    flag.className='atGuided';
    flag.title='Guided drive available';
    flag.innerHTML='<span>Guided drive available</span>'+glyph('M6 4v16l13-8z');
    el.querySelector('.atLoc').appendChild(flag);
   }
   el.onclick=()=>this.select(p);
   get('.atRows').append(el);
   return el;
  });
  const closest=closestStop(this.self,this.points);
  const suggested=this.points.find(p=>this.hasDrive(p));
  // In a standalone district the first stop is often an overlook
  // kilometres from the road. Keep the map beside the actual kart.
  this.select(!r.meta.regionOnly&&closest.i===0&&suggested?suggested:closest);
  this.focus='you';this.follow=true;this.cx=this.self.x;this.cz=this.self.z;
  this.tool('local').hidden=!!r.meta.regionOnly;
  this.tool('local').onclick=()=>{
   if(this.wait)return;
   this.dialog.close();
   window.parkControl('trail_map');
  };
  this.tool('start').onclick=()=>this.cursor||this.keys&&this.focus==='you'?this.command('ok'):this.load(false);
  this.tool('tour').onclick=()=>this.load(true);
  this.tool('fit').onclick=()=>this.fit();
  this.tool('you').onclick=()=>this.findMe();
  this.tool('out').onclick=()=>this.scaleAt(.48);
  this.tool('in').onclick=()=>this.scaleAt(2.1);
  this.tool('pin').onclick=()=>{
   if(this.cursor)this.pick();
   if(!this.chosen||this.wait)return;
   const p=this.chosen;
   this.r.destination=p;
   this.dialog.close();
   window.parkControl('destination',p.x,p.z);
  };
  this.setup();
  this.buttons[this.chosen.i].focus({preventScroll:true});
  this.buttons[this.chosen.i].scrollIntoView({block:'nearest'});
 }
 hasDrive(p){
  return p?.mode==='skull'||this.r.drives.has(p?.i);
 }
 hints(key,touch){
  this.keys=key;this.touch=touch;
  const k=(...ids)=>key?ids.map(key).join(''):'';
  const footer=this.root.querySelector('.atFoot');
  // Navigation stays with the map. Commands for a place sit beside it.
  const hint=(glyph,label)=>'<span>'+glyph+label+'</span>';
  footer.innerHTML=key?
   hint(k(16),'Pan')+hint(k(17),'Zoom')+hint(k(10),'Find me')+hint(k(11),'Whole park'):
   touch?'':hint('<kbd>Drag</kbd>','Pan')+hint('<kbd>Scroll</kbd>','Zoom')+hint('<kbd>R</kbd>','Find me')+hint('<kbd>M</kbd>','Back');
  footer.hidden=!!touch;
  this.tag.querySelector('span').innerHTML=k(13)+'Places';
  this.tool('local').innerHTML=k(9)+'Trail guide'+(key?'':go);
  this.tool('pin').innerHTML=k(2)+drop;
  this.tool('tour').innerHTML=k(3)+'Guided drive';
  this.closeKey.innerHTML=key?k(1)+'Back':'';
  this.dialog.toggleAttribute('data-atlas-pad',!!key);
  this.help();
 }
 help(){
  const key=this.keys;
  const pick=!!this.cursor;
  this.root.querySelector('.atPlaces').dataset.focus=this.focus;
  const select=this.focus==='you'&&key;
  this.root.querySelector('.atSelection').classList.toggle('atPicking',pick);
  const start=this.tool('start');
  start.innerHTML=(key?key(0):'')+(pick?'Select point':select?'Show':'Go here')+(key?'':go);
  if(pick){
   this.aimedSite=null;
   this.name.textContent='Map point';
   this.label.textContent='Center the crosshair on a destination.';
   this.label.classList.remove('issue');
   start.disabled=this.tool('pin').disabled=false;
  }
 }
 step(by,tour=false){
  if(this.wait)return;
  const list=this.points;
  let i=this.chosen?.i??(by>0?-1:0);
  for(let n=0;n<list.length;n++){
   i=(i+by+list.length)%list.length;
   if(!tour||this.hasDrive(list[i]))break;
  }
  const b=this.buttons[i];
  this.select(list[i]);b.focus({preventScroll:true});b.scrollIntoView({block:'nearest'});
 }
 findMe(){
  if(this.wait)return;
  if(this.cursor||!this.chosen||this.chosen.i==null)this.select(closestStop(this.self,this.points));
  this.cx=this.self.x;this.cz=this.self.z;this.cursor=null;
  this.zoom=Math.max(1,clamp(this.r.mapScale||.44,.21,4)/this.base);
  this.focus='you';this.follow=true;this.redraw();this.help();
 }
 fit(){
  if(this.wait)return;
  if(this.cursor||!this.chosen)this.select(closestStop(this.self,this.points));
  this.cx=this.image.midX;this.cz=this.image.midZ;this.zoom=1;this.cursor=null;
  this.focus='park';this.follow=true;this.redraw();this.help();
 }
 command(action){
  if(this.wait)return;
  if(action==='up'||action==='down'){this.step(action==='up'?-1:1);return}
  if(action==='left'||action==='right'){this.step(action==='left'?-1:1,true);return}
  if(action==='fit'){this.fit();return}
  if(action==='you'){this.findMe();return}
  if(this.cursor&&(action==='ok'||action==='options')){
   this.pick();
   if(action==='ok'||!this.chosen)return;
  }
  if(action==='driver'&&!this.hasDrive(this.chosen)){this.step(1,true);return}
  if(action==='ok'&&this.focus==='you'){
   if(this.chosen)this.select(this.chosen);
   else this.step(1);
   return;
  }
  const tool={driver:'tour',ok:'start',options:'pin',local:'local'}[action];
  const button=tool&&this.tool(tool);
  if(button&&!button.hidden&&!button.disabled)button.click();
 }
 move(x,y,stick,trigger,dt){
  if(!dt||this.wait||!this.scale)return;
  // Left stick pans the paper beneath a fixed centre target. Easing
  // happens in pixels, so fine control stays the same at any zoom.
  const v=Math.hypot(x,y);
  if(v>.22){
   const pace=clamp(Math.min(this.w,this.h)*.92,320,940);
   const m=Math.pow(clamp((v-.22)/.78,0,1),1.64)*dt*.001*pace/(v*this.scale);
   this.follow=false;
   this.cx+=x*m;this.cz+=y*m;
   if(!this.cursor){this.cursor=[this.w/2,this.h/2];this.focus='aim';this.help()}
   this.redraw();
  }
  const z=-Math.sign(stick)*Math.pow(clamp((Math.abs(stick)-.23)/.77,0,1),1.34);
  const level=clamp(z+trigger,-1,1);
  if(level)this.scaleAt(Math.exp(dt*level*.00243));
 }
 pick(){
  const pos=this.cursor;this.cursor=null;
  if(pos)this.choose(...pos);
  this.redraw();
 }
 select(p){
  if(this.wait)return;
  this.chosen=p;this.cursor=null;this.follow=this.zoom===1&&p.i!=null;this.focus=p.i==null?'ground':'stop';this.help();
  this.buttons.forEach((b,i)=>b.setAttribute('aria-pressed',String(i===p.i)));
  const focused=document.activeElement;
  if(focused?.closest('.atRows')&&this.buttons[p.i]!==focused){
   if(this.buttons[p.i])this.buttons[p.i].focus({preventScroll:true});
   else focused.blur();
  }
  if(p.i!=null&&this.zoom>1){this.cx=p.x;this.cz=p.z}
  const trip=this.r.drives.get(p.i);
  this.tool('tour').hidden=p.mode!=='skull'&&!trip;
  this.tool('tour').title=trip?trip.title:'Skull Rock Trail';
  this.tool('start').disabled=this.tool('pin').disabled=false;
  this.name.textContent=p.name;
  this.label.classList.remove('issue');
  if(p.minutes){
   const distance=trip&&!/\d (?:km|m)$/.test(p.sub)?' · '+prettyDistance(trip.span):'';
   this.label.textContent=p.sub+distance+' · ~'+p.minutes+' min';
  }else{
   const r=this.r,t=r.patch;
   const local=r.meta.regionOnly&&t&&Math.max(Math.abs(t.x-p.x),Math.abs(t.z-p.z))<116;
   const height=p.elevation??(local?r.elevation(p.x,p.z)+r.datum:r.baseY(p.x,p.z));
   const approx=p.elevation==null&&!local?'~':'';
   this.label.textContent=p.sub+' · Elev. '+approx+Math.round(height).toLocaleString('en-US')+' m';
  }
  this.redraw();
 }
 error(s){this.label.textContent=s;this.label.classList.add('issue')}
 async load(tour){
  if(this.wait||!this.chosen)return;
  const p=this.chosen;
  this.wait=true;this.waiting.hidden=false;
  this.root.setAttribute('aria-busy','true');
  const progress=this.waiting.querySelector('progress');
  this.waiting.querySelector('b').textContent='Traveling to '+p.name;
  const update=()=>{
   if(this.halt.aborted||!this.wait)return;
   const site=this.r.formation;
   if(site?.total&&!site.ready){progress.max=site.total;progress.value=site.read}
   requestAnimationFrame(update);
  };
  update();
  try{
   const ok=await this.r.travel(p.x,p.z,p.heading,tour,this.halt);
   if(this.halt.aborted)return;
   if(ok)this.dialog.close();
   else this.error('No safe landing here. Try flatter, dry ground.');
  }catch(e){
   console.warn('Could not reach this stop.',e);
   if(!this.halt.aborted)this.error('This area could not load. Check your connection and try again.');
  }finally{
   this.wait=false;this.waiting.hidden=true;this.root.removeAttribute('aria-busy');
  }
 }
 siteAt(u,v){
  return this.numbers.find(t=>Math.abs(t.u-u)<t.w/2+1&&Math.abs(t.v-v)<11);
 }
 choose(u,v){
  if(this.wait)return;
  this.focus='ground';this.cursor=null;
  const near=this.dots.reduce((a,b)=>Math.hypot(b.u-u,b.v-v)<Math.hypot(a.u-u,a.v-v)?b:a,{u:1e8,v:1e8});
  if(Math.hypot(near.u-u,near.v-v)<17){
   this.select(near.p);this.buttons[near.p.i]?.scrollIntoView({block:'nearest'});return;
  }
  const number=this.siteAt(u,v);
  if(number){
   const landing=laneFor(this.r,number.site);
   if(landing){this.select(landing);return}
  }
  let x=this.cx+(u-this.w*.5)/this.scale,z=this.cz+(v-this.h*.5)/this.scale;
  const road=this.r.nearest(x,z,clamp(3/this.scale,2,55));
  if(road&&this.r.inside(road.x,road.z)){x=road.x;z=road.z}
  if(!this.r.inside(x,z)){
   this.error('Pick a point inside the park boundary.');
   this.tool('start').disabled=this.tool('pin').disabled=true;
   this.tool('tour').hidden=true;this.chosen=null;this.name.textContent='Outside the park';
   for(const b of this.buttons)b.setAttribute('aria-pressed','false');
   this.help();this.redraw();return;
  }
  const a=road?.way;
  this.select({x,z,heading:a?Math.atan2(a.dx,-a.dz):this.self.heading,
   name:a&&this.r.meta.names[a.name]||'Map point',sub:prettyDistance(stopDistance({x,z},this.self))+' away'});
 }
 scaleAt(k,x=this.w/2,z=this.h/2){
  if(!this.base||!Number.isFinite(k)||this.wait)return;
  const prev=this.zoom;
  this.zoom=clamp(this.zoom*k,1,Math.max(1,4/this.base));
  if(this.zoom===prev)return;
  this.r.mapScale=Math.max(.054,this.zoom*this.base);
  if(arguments.length>1)this.follow=false;
  this.cx+=(x-this.w*.5)*(1/prev-1/this.zoom)/this.base;
  this.cz+=(z-this.h*.5)*(1/prev-1/this.zoom)/this.base;
  if(this.zoom===1){this.cx=this.image.midX;this.cz=this.image.midZ;this.follow=true}
  else if(this.follow){
   // Whole park starts at the driver. A place explicitly chosen while
   // fitted becomes the next zoom target. Panning still releases it.
   const target=this.focus==='stop'&&this.chosen?this.chosen:this.self;
   const a=clamp((this.zoom-1)/1.8,0,1);
   this.cx=this.image.midX+(target.x-this.image.midX)*a;
   this.cz=this.image.midZ+(target.z-this.image.midZ)*a;
  }
  this.redraw();
 }
 setup(){
  this.ro=new ResizeObserver(()=>this.redraw());this.ro.observe(this.canvas);
  const on=(el,key,f)=>el.addEventListener(key,f,{signal:this.halt,passive:false});
  const c=this.canvas;
  on(c,'wheel',e=>{e.preventDefault();this.scaleAt(Math.exp(-clamp(e.deltaY,-320,320)*.004),e.offsetX,e.offsetY)});
  on(c,'pointerdown',e=>{
   if(e.button!==0||this.wait)return;
   if(this.cursor){
    const x=this.cx,z=this.cz;
    this.select(this.chosen||closestStop(this.self,this.points));
    this.cx=x;this.cz=z;
   }
   this.cursor=null;
   c.setPointerCapture(e.pointerId);
   this.contacts.set(e.pointerId,{x:e.clientX,y:e.clientY});
   this.shift=this.contacts.size>1?100:0;
  });
  on(c,'pointermove',e=>{
   const prev=this.contacts.get(e.pointerId);if(!prev)return;
   const x=e.clientX,y=e.clientY,dx=x-prev.x,dz=y-prev.y;
   if(this.contacts.size===2){
    const other=[...this.contacts.values()].find(v=>v!==prev);
    const start=Math.hypot(other.x-prev.x,other.y-prev.y);
    if(start>8)this.scaleAt(Math.hypot(other.x-x,other.y-y)/start,e.offsetX,e.offsetY);
   }else{
    this.shift+=Math.hypot(dx,dz);this.follow=false;
    this.cx-=dx/this.scale;this.cz-=dz/this.scale;this.redraw();
   }
   this.contacts.set(e.pointerId,{x,y});
  });
  on(c,'pointerup',e=>{
   if(!this.contacts.delete(e.pointerId))return;
   if(this.shift<6)this.choose(e.offsetX,e.offsetY);
  });
  on(c,'lostpointercapture',e=>this.contacts.delete(e.pointerId));
  on(this.dialog,'keydown',e=>{
   if(e.metaKey||e.ctrlKey||e.altKey)return;
   const key=e.key.toLowerCase();
   if(key==='m'){e.preventDefault();if(!e.repeat)this.dialog.close();return}
   if('wasd'.includes(key)&&key.length===1){
    e.preventDefault();this.move(+(key==='d')-+(key==='a'),+(key==='s')-+(key==='w'),0,0,48);return;
   }
   const step={arrowup:'up',arrowdown:'down',arrowleft:'left',arrowright:'right'}[key];
   const action=step||({g:'driver',p:'options',t:'local',home:'fit',r:'you'})[key]||
    (key==='enter'&&(this.cursor||e.target.closest('.atRows'))?'ok':null);
   if(action){e.preventDefault();if(step||!e.repeat)this.command(action);return}
   if(e.key==='+'||e.key==='='){e.preventDefault();this.scaleAt(1.7)}
   if(e.key==='-'){e.preventDefault();this.scaleAt(.6)}
  });
  on(this.dialog,'close',()=>this.dispose());
  this.redraw();
 }
 dispose(){
  this.abort.abort();this.ro.disconnect();cancelAnimationFrame(this.frame);
  this.closeKey.remove();this.dialog.removeAttribute('data-atlas-pad');
  clearTimeout(this.later);this.queue=[];
 }
 redraw(){
  if(this.frame||this.halt.aborted)return;
  this.frame=requestAnimationFrame(()=>{this.frame=0;this.paint()});
 }
 more(){
  if(this.halt.aborted||this.wait)return;
  while(this.fetching.size<2&&this.queue.length){
   const key=this.queue.shift();
   if(this.image.tiles.has(key)||this.fetching.has(key)||this.bad.has(key))continue;
   this.fetching.add(key);
   this.image.detail(key).then(()=>this.redraw()).catch(()=>this.bad.add(key))
    .finally(()=>{this.fetching.delete(key);this.more()});
  }
 }
 paint(){
  const c=this.canvas,ctx=this.ctx,img=this.image,r=this.r;
  const w=this.w=c.clientWidth,h=this.h=c.clientHeight,dpr=clamp(devicePixelRatio,1,2);
  if(!w||!h)return;
  if(c.width!==Math.round(w*dpr)||c.height!==Math.round(h*dpr)){c.width=Math.round(w*dpr);c.height=Math.round(h*dpr)}
  ctx.setTransform(dpr,0,0,dpr,0,0);
  this.base=Math.min((w-68)/(img.x1-img.x0),(h-64)/(img.z1-img.z0));
  if(!this.scale)this.zoom=Math.max(1,(r.mapScale||.44)/this.base);
  if(this.cursor)this.cursor=[w/2,h/2];
  const s=this.scale=this.base*this.zoom;
  this.cx=clamp(this.cx,img.x0,img.x1);this.cz=clamp(this.cz,img.z0,img.z1);
  const x=this.cx,z=this.cz;
  const px=t=>(t-x)*s+w*.5,pz=t=>(t-z)*s+h*.5;
  this.queue=[];clearTimeout(this.later);
  img.paint(ctx,w,h,x,z,s,keys=>{this.queue=keys;this.later=setTimeout(()=>this.more(),135)});
  const route=this.focus==='you'||this.cursor?null:this.r.drives.get(this.chosen?.i);
  if(route){
   ctx.save();
   ctx.beginPath();
   for(const q of route.display)ctx.lineTo(px(q.x),pz(q.z));
   ctx.lineJoin='round';ctx.lineCap='round';
   ctx.strokeStyle='#fff8df';ctx.lineWidth=6;ctx.stroke();
   ctx.strokeStyle='#bd3b13';ctx.lineWidth=3;ctx.stroke();
   ctx.beginPath();ctx.arc(px(route.last.x),pz(route.last.z),4,0,pi*2);
   ctx.fillStyle='#bd3b13';ctx.fill();ctx.strokeStyle='#fff8df';ctx.lineWidth=1.5;ctx.stroke();
   ctx.restore();
  }
  r.journey.paint(ctx,x,z,w,h,s);
  // Numbered pins stay separated on small displays. Leader lines always
  // end at the true projected point even if labels have been nudged.
  this.dots=[];
  const ink=new Letters(ctx,w,h,px(this.self.x),pz(this.self.z),r.journey.metres>1);
  if(r.destination)ink.pin(px(r.destination.x),pz(r.destination.z));
  // Let the selected number keep its true location when the larger
  // roadside pin and its name need to move out of the way.
  const site=this.chosen?.site;
  this.numbers=site?ink.sites([site],px,pz,s,site):[];
  const dot=(p,selected)=>{
   let u=px(p.x),v=pz(p.z);const a=u,b=v;
   if(u< -10||u>w+10||v< -10||v>h+10)return;
   let n=0;
   while(n<96&&(Math.hypot(px(this.self.x)-u,pz(this.self.z)-v)<49||this.dots.some(q=>Math.hypot(q.u-u,q.v-v)<34)||u<15||v<15||u>w-15||v>h-15||ink.busy.some(t=>u>t[0]-14&&u<t[2]+14&&v>t[1]-14&&v<t[3]+14))){
    const ang=n*2.4-.84,dist=36+Math.floor(n/11)*15;
    u=clamp(a+Math.sin(ang)*dist,16,w-16);v=clamp(b+Math.cos(ang)*dist,16,h-16);
    n++;
   }
   this.dots.push({u,v,p,hot:selected});
   const line=selected?'#9c3417':'#22443d';
   ctx.strokeStyle=line;ctx.lineWidth=2;
   if(n){ctx.beginPath();ctx.moveTo(a,b);ctx.lineTo(u,v);ctx.lineWidth=4;ctx.strokeStyle='#fff4dc';ctx.stroke();ctx.lineWidth=1.6;ctx.strokeStyle=line;ctx.stroke()}
   if(gateway(ctx,p,u,v,selected))return;
   ctx.beginPath();ctx.arc(u,v,selected?15:12,0,pi*2);
   ctx.fillStyle=selected?'#c94824':'#22443d';ctx.fill();ctx.strokeStyle='#fffae5';ctx.stroke();
   ctx.textAlign='center';ctx.fillStyle='#fffade';ctx.font='bold 12px Camp, sans-serif';
   ctx.fillText(p.i!=null?fmt(p.i):'◆',u,v+4);
  };
  // At whole-park scale the valley and campground are a few pixels
  // apart. Show all ten camp arrivals at the first useful zoom level.
  for(const p of this.points)if(p!==this.chosen&&(!p.camp||s>=.018||p.camp==='black'||p.camp==='indian'))dot(p,false);
  if(this.chosen)dot(this.chosen,this.focus!=='you'&&!this.cursor);
  ink.mark(this.dots,s);
  this.numbers.push(...ink.sites(this.sites,px,pz,s,site,this.cursor));
  if(this.cursor)ink.busy.push([w/2-21,h/2-21,w/2+21,h/2+21]);
  ink.relief(landmarks[r.meta.code],px,pz,s,this.dots);
  ink.roads(r,x,z,s);
  furniture(ctx,w,h,s);
  ink.driver(this.self.heading,this.cursor);
  if(this.cursor){
   const [u,v]=this.cursor;
   // The crosshair can cover the digits at maximum zoom. Echo the
   // label in the selection panel before the driver commits.
   const site=this.siteAt(u,v)?.site||null;
   if(this.aimedSite!==site){
    this.aimedSite=site;
    const stop=site&&laneFor(this.r,site);
    this.name.textContent=stop?.name||'Map point';
    this.label.textContent=stop?'Select the approach to this site.':'Center the crosshair on a destination.';
   }
   ctx.save();ctx.translate(u,v);ctx.beginPath();ctx.arc(0,0,9,0,pi*2);
   for(let i=0;i<4;i++){ctx.moveTo(0,6);ctx.lineTo(0,15);ctx.rotate(pi*.5)}
   ctx.strokeStyle='#072625';ctx.lineWidth=5;ctx.stroke();
   ctx.strokeStyle='#fff9dc';ctx.lineWidth=2.5;ctx.stroke();ctx.restore();
  }

 }
}

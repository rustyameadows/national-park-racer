// The two sides are samples of skin() and shape() in the game's skull.cpp.
// Draw only on a change of view. The static photographs remain independent.
'use strict';
(()=>{
  const root=document.querySelector('[data-carving]');
  if(!root)return;
  const canvas=root.querySelector('canvas'),slider=root.querySelector('input');
  const presets=[...root.querySelectorAll('[data-angle]')];
  const label=root.querySelector('output');
  const context=canvas.getContext('2d',{alpha:false});
  const opts=new URLSearchParams(location.search);
  if(location.hash==='#sculpture'&&opts.has('angle'))slider.value=opts.get('angle');
  let meshes,frame,depth,pointer,queued,settle;
  function unpack(data){
    const sizes=new DataView(data);
    if(sizes.getUint32(0)!==0x50423031)throw Error('Unknown study format');
    let offset=4;
    return [0,1].map(()=>{
      const n=sizes.getUint32(offset,true),faces=sizes.getUint32(offset+4,true);
      offset+=8;
      const vertices=new Float32Array(n*7);
      for(let i=0;i<n;i++,offset+=10){
        const base=i*7;
        vertices[base]=sizes.getInt16(offset,true)/1000;
        vertices[base+1]=sizes.getInt16(offset+2,true)/1000-5.28;
        vertices[base+2]=sizes.getInt16(offset+4,true)/1000;
        for(let k=0;k<3;k++)vertices[base+3+k]=sizes.getInt8(offset+6+k)/127;
        vertices[base+6]=sizes.getUint8(offset+9)/255;
      }
      offset=(offset+3)&~3;
      const indices=new Uint32Array(data,offset,faces);
      offset+=faces*4;
      return {vertices,indices,screen:new Float32Array(n*4)};
    });
  }
  // Orthographic projection and a shared light for an honest comparison.
  // A depth buffer keeps the recesses visible even without WebGL.
  function draw({vertices:v,indices,screen:s},center,angle){
    const {width:w,height:h}=frame;
    const sn=Math.sin(angle),cs=Math.cos(angle),scale=h/15.4;
    const pixels=frame.data;
    for(let i=0,j=0;i<v.length;i+=7,j+=4){
      const x=v[i],y=v[i+1],z=v[i+2],nx=v[i+3],ny=v[i+4],nz=v[i+5];
      const dx=x*cs-z*sn,dz=x*sn+z*cs;
      s[j]=center+dx*scale;
      s[j+1]=h*.5-(y*.994+dz*.109)*scale;
      s[j+2]=dz*.994-y*.109;
      const sx=nx*cs-nz*sn,sz=nx*sn+nz*cs;
      const light=Math.max(0,-.46*sx+.74*ny-.49*sz);
      const fill=Math.max(0,.82*sx+.52*ny+.24*sz);
      s[j+3]=Math.min(238,22+(74+light*122+fill*58+ny*19)*(v[i+6]*.84+.16));
    }
    for(let i=0;i<indices.length;i+=3){
      const a=indices[i]*4,b=indices[i+1]*4,c=indices[i+2]*4;
      const ax=s[a],ay=s[a+1],bx=s[b],by=s[b+1],cx=s[c],cy=s[c+1];
      const ux=bx-ax,uy=by-ay,vx=cx-ax,vy=cy-ay;
      const det=ux*vy-uy*vx;
      if(Math.abs(det)<.00001)continue;
      const left=Math.max(0,Math.ceil(Math.min(ax,bx,cx))),right=Math.min(w-1,Math.floor(Math.max(ax,bx,cx)));
      const top=Math.max(0,Math.ceil(Math.min(ay,by,cy))),bottom=Math.min(h-1,Math.floor(Math.max(ay,by,cy)));
      const du=vy/det,dv=-uy/det;
      for(let y=top;y<=bottom;y++){
        let u=((left-ax)*vy-(y-ay)*vx)/det,v=((y-ay)*ux-(left-ax)*uy)/det;
        for(let x=left,k=left+w*y;x<=right;x++,k++,u+=du,v+=dv){
          const r=1-u-v;
          if(u<-.00001||v<-.00001||r<-.00001)continue;
          const z=r*s[a+2]+u*s[b+2]+v*s[c+2];
          if(z>=depth[k])continue;
          depth[k]=z;
          const tone=r*s[a+3]+u*s[b+3]+v*s[c+3];
          const off=k*4;
          pixels[off]=tone*1.045;pixels[off+1]=tone;pixels[off+2]=tone*.943;pixels[off+3]=255;
        }
      }
    }
  }
  function render(quick){
    if(!meshes||!canvas.clientWidth)return;
    const target=quick?1050:4096;
    const w=Math.min(target,Math.round(canvas.clientWidth*Math.max(2,devicePixelRatio)));
    const h=Math.round(w*.575);
    if(!frame||frame.width!==w){
      canvas.width=w;canvas.height=h;
      frame=context.createImageData(w,h);
      depth=new Float32Array(w*h);
    }
    const angle=slider.valueAsNumber*Math.PI/180;
    new Uint32Array(frame.data.buffer).fill(0xfff3f4f5);
    depth.fill(Infinity);
    draw(meshes[0],w*.25,angle);
    draw(meshes[1],w*.75,angle);
    context.putImageData(frame,0,0);
    root.dataset.rendered=slider.value;
    root.classList.add('ready');
  }
  function update(quick=false){
    const value=slider.valueAsNumber;
    label.value=value+'°';
    slider.setAttribute('aria-valuetext',value===0?'Front':Math.abs(value)+' degrees '+(value>0?'right':'left'));
    for(const b of presets)b.setAttribute('aria-pressed',String(+b.dataset.angle===value));
    cancelAnimationFrame(queued);
    clearTimeout(settle);
    queued=requestAnimationFrame(()=>render(quick));
    if(quick)settle=setTimeout(()=>render(false),140);
  }
  presets.forEach(b=>b.onclick=()=>{slider.value=b.dataset.angle;update()});
  slider.oninput=()=>update(true);
  canvas.onpointerdown=e=>{
    if(!e.isPrimary||e.button!==0)return;
    canvas.setPointerCapture(e.pointerId);
    pointer={x:e.clientX,angle:slider.valueAsNumber};
  };
  canvas.onpointermove=e=>{
    if(pointer&&canvas.hasPointerCapture(e.pointerId)){
      slider.value=String(Math.round(pointer.angle+(e.clientX-pointer.x)*310/canvas.clientWidth));
      update(true);
    }
  };
  canvas.onlostpointercapture=()=>{pointer=null;update()};
  async function load(){
    try{
      const res=await fetch(root.dataset.carving);
      if(!res.ok||!context)throw Error('Study unavailable');
      meshes=unpack(await res.arrayBuffer());
      root.querySelector('fieldset').disabled=false;
      new ResizeObserver(()=>update()).observe(canvas);
      update();
    }catch{
      root.querySelector('.loading').textContent='The shape study could not load. Reload this page to try again.';
    }
  }
  const watcher=new IntersectionObserver(([entry])=>{
    if(entry.isIntersecting){watcher.disconnect();load();}
  },{rootMargin:'700px'});
  watcher.observe(root);
})();

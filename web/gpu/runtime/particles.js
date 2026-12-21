import {groundIndex} from './rolling.js';
import {shader,add,minus,norm,cross,dot,origin,column,point} from './io.js';
const sat=x=>Math.max(0,Math.min(1,x)),frac=x=>x-Math.floor(x),rand=x=>frac(Math.sin(71.03479*x+51.071)*13917.716);
const scale=(p,k)=>[p[0]*k,p[1]*k,p[2]*k];
const sum=(x,y)=>[x[0]+y[0],x[1]+y[1],x[2]+y[2]];
const up=[0,1,0],chalk=[1.04,1.18,1.41],haze=[.632,.735,.816];
const sigils=[[.37,2.2,.962],[1.91,1.05,2.71],[.18,1.37,2.87],[3.56,.89,.16],[1.94,.891,.256],[1.37,1.37,3.41],[3.32,1.42,.149]];
const smooth=t=>sat(t)*sat(t)*(3.-2.*sat(t));
const colors=[[.22,1.74,3.86],[3.84,1.64,.197],[3.16,.23,.091]];
// Emit from live tire contacts instead of the two screen-space directions.
// Continuous lifetimes and fixed emission seeds keep scrubbing deterministic.
export class EffectBatch {
 async init(d,code,format,count,commonLayout,depth){
  const attenuation=d.createBindGroupLayout({entries:[{binding:0,visibility:GPUShaderStage.FRAGMENT,texture:{sampleType:'depth',multisampled:count>1}}]});
  this.setDepth=texture=>{this.fade=d.createBindGroup({layout:attenuation,entries:[{binding:0,resource:texture.createView()}]})};
  this.setDepth(depth);
  const layout=d.createPipelineLayout({bindGroupLayouts:[commonLayout,attenuation]});
  code=code.replace('DEPTH_KIND',count===4?'multisampled_2d':'2d');
  this.values=new Float32Array(20*9360);
  this.buffer=d.createBuffer({size:this.values.byteLength,usage:GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_DST});
  const module=await shader(d,'particles',code);
  this.pipe=await d.createRenderPipelineAsync({
   layout,label:'tyre spray, drift, packs and desert dust',
   vertex:{module,entryPoint:'billboard',buffers:[{arrayStride:80,stepMode:'instance',attributes:Array.from({length:5},(_,k)=>({shaderLocation:k,format:'float32x4',offset:k*16}))}]},
   fragment:{module,entryPoint:'weather',targets:[{format,blend:{color:{srcFactor:'one',dstFactor:'one-minus-src-alpha'},alpha:{srcFactor:'one',dstFactor:'one-minus-src-alpha'}}}]},
   multisample:{count:1}
  })
 }
 stamp(pos,type,r,t,color,opacity,a=0,b=0,angle=0){
  if(opacity<=.0005||this.n>=9360)return;
  const i=this.n++*20, f=this.values;
  f[i]=pos[0];f[i+1]=pos[1];f[i+2]=pos[2];f[i+3]=type;
  f[i+4]=r[0];f[i+5]=r[1];f[i+6]=r[2];f[i+7]=angle;
  f[i+8]=t[0];f[i+9]=t[1];f[i+10]=t[2];f[i+11]=0;
  f[i+12]=color[0];f[i+13]=color[1];f[i+14]=color[2];f[i+15]=opacity;
  f[i+16]=a;f[i+17]=b;f[i+18]=0;f[i+19]=0
 }
 spot(pos,type,r,color,alpha,a=0,b=0,angle=0){
  this.stamp(pos,type,scale(this.right,r),scale(this.up,r),color,alpha,a,b,angle)
 }
 line(start,end,type,width,rgb,alpha,seed=0,b=0){
  const dy=minus(end,start),orig=add(start,dy,.5);
  this.stamp(orig,type,scale(norm(cross(this.back,dy)),width),scale(dy,.5),rgb,alpha,seed,b)
 }
 supply(ctx,t){
  const f=ctx.frame,time=f[2];
  for(const event of ctx.events){
   const [type,id,born,i,key]=event;
   const age=time-born,origin=event.slice(5,8),ink=sigils[id];
   if(age<-.00001||dot(minus(this.eye,origin),this.back)< -7.)continue;
   if(type===0){
    if(age>=.52||!f[28+16*i])continue;
    const start=add(origin,up,1.14),target=point(f.subarray(32+16*i,44+16*i),[0,1.59,.05]);
    const u=sat(age/.30),s=Math.sin(Math.PI*u),flip=smooth(u/.48);
    const p=add(add(start,minus(target,start),1.-(1.-u)**2.6),up,.89*s);
    const size=.724*(.78+.14*s)*(1.-smooth((u-.61)/.39));
    const v=age/.52;
    if(u<1.){
     this.spot(p,4,1.78*size,ink,.43);
     this.stamp(p,7,scale(this.right,size*Math.max(.125,Math.abs(Math.cos(Math.PI*flip)))),scale(this.up,size),[1.,1.,1.],.99,flip<.5?7:id,v,.18*s)
    }
    for(let k=0;k<(i===0?14:8);k++){
     const a=k*2.399+id*1.3,r=(.69+.32*Math.sin(k*32.1))*(1.-(1.-v)**4.);
     const center=add(add(add(target,this.right,Math.cos(a)*r),this.up,Math.sin(a)*r+.39*Math.sin(v*Math.PI)-v*v),this.back,v*.78);
     this.spot(center,3,.071+.072*Math.sin(v*Math.PI),ink,sat((1.-v)*1.89),a,v,a+v*3.1)
    }
   }else if(type===1){
    const v=sat(age/.51);
    this.spot(origin,4,.733+v*1.923,ink,.707*(1.-v)**3);
    for(let k=0;k<18;k++){
     const a=k*2.3999+id,r=(.69+.87*rand(a))*v**.534;
     const p=add(add(add(origin,this.right,Math.sin(a)*r),up,.22+Math.cos(a)*r+.44*v-v*v),this.back,r*(rand(k)-.5));
     this.spot(p,k%2===0?3:1,.093+.077*rand(k),ink,(1.-v)**1.38,a,v,a+v*9.)
    }
   }else if(type===2){
    const dir=event.slice(8),size=id===3?.244:.493;
    const p=add(origin,up,size*.45);
    this.spot(p,4,1.28,ink,.523);
    this.spot(p,8,size,ink,.99,id,age);
    for(let k=1;k<=4;k++){
     const h=add(p,dir,-k*.51);
     this.line(h,add(h,dir,-.52),2,.213,ink,.62-.118*k,key,age*7.)
    }
   }else if(age<.63&&key%4===0){
    const pos=add(origin,up,.042+.12*age);
    this.spot(pos,0,.098+age*.829,[.632,.554,.434],.087*(1.-age/.63),born*.7,age)
   }
  }
 }
 seasonal(ctx,seconds,ease){
  const s=ctx.weather;
  if(s<4)return;
  const eye=this.eye, snow=s===6,leaves=s===7,drift=s===4||s===5||s===12;
  if(snow||leaves){
   const size=23,amount=leaves?34:304,ox=Math.floor(eye[0]/size),oz=Math.floor(eye[2]/size);
   for(let a=ox-1;a<=ox+1;a++)for(let b=oz-1;b<=oz+1;b++)for(let j=0;j<amount;j++){
    const seed=a*93.27+b*76.323+j*.739;
    let r=rand(seed+31.69),phase=seconds*(1.3+r*1.07)+seed;
    let y=rand(seed)*18-seconds*(leaves?.66+r*.54:1.43+r*1.36);
    y+=18*Math.floor((eye[1]+9-y)/18);
    const pos=[(a+rand(seed+2.37))*size+.42*Math.sin(phase),y,(b+rand(seed+6.51))*size+.73*Math.cos(.54*phase)];
    const dist=dot(minus(eye,pos),this.back);
    if(dist<.68||dist>38)continue;
    const weight=ease*sat((dist-.68)/1.79)*sat((38-dist)*.142)*(1-sat((Math.abs(y-eye[1])-6)*.34));
    if(leaves){
     const tone=[[1.12,.412,.036],[1.14,.716,.169],[.747,.143,.025],[.765,.396,.164]][Math.floor(4*r)];
     this.stamp(pos,12,scale(this.right,.057+.054*Math.cos(phase)),scale(this.up,.092+.043*r),tone,.91*weight,r,phase,phase);
    }else{
     this.spot(pos,11,.011+.014*r+.0012*dist,[1.38,1.56,1.89],(.43+.45*r)*weight,r,phase);
    }
   }
  }
  if(!snow&&!leaves){
   const color=drift?(s===5?[.98,.921,.876]:s===12?[.327,.215,.193]:[.934,.586,.249]):s===8?[.851,.91,.926]:[.59,.776,.88];
   const span=45, ox=Math.floor(eye[0]/span),oz=Math.floor(eye[2]/span);
   for(let a=ox-1;a<=ox+1;a++)for(let b=oz-1;b<=oz+1;b++)for(let j=0;j<10;j++){
    const seed=a*73.336+b*71.674+j*.6347;
    const r=rand(seed),phase=rand(seed+33.49)+(drift?.106:.046)*seconds;
    const life=frac(phase);
    const base=[(a+rand(seed+3.4))*span,eye[1]-2.62+1.97*r,(b+rand(seed+8.23))*span];
    base[0]+=(drift?39:4)*(life-.5);
    base[1]+=life*(drift?1.82:s===8?13.:3.55);
    base[2]+=life*4;
    const dist=dot(minus(eye,base),this.back);
    if(dist<3||dist>53)continue;
    const weight=ease*sat((dist-3)*.086)*sat((53-dist)*.086)*Math.sin(life*3.14159);
    this.stamp(base,0,scale(this.right,drift?5.36+r*6:6+r*5),scale(this.up,drift?.731+r*1.48:3+r*3),color,weight*(drift?.316:.242),r,life*2,.077*Math.sin(seed));
   }
  }
 }
 update(ctx,t,view){
  this.n=0;
  const f=ctx.frame,seconds=f[2],rain=f[12]>.5;
  [this.right,this.up,this.back,this.eye]=ctx.cam;
  const time=seconds;
  const ease=view===0?1:view===6||view===7||view===14?.24:view===8||view===3?.46:.88;
  const white=ctx.weather===6||ctx.data.name==='WHSA';
  const plume=white?(ctx.weather===6?[.81,.908,1.134]:[.952,.873,.731]):ctx.data.name==='SUCR'?[.15,.102,.095]:ctx.data.name.startsWith('OLYM')?[.31,.253,.167]:[.887,.583,.351];
  this.seasonal(ctx,seconds,ease);
  if(rain){
   // Wind-blown rain in fixed world columns. Short lengths read as near droplets.
   const eye=this.eye;
   const length=29;
   const ox=Math.floor(eye[0]/length),oz=Math.floor(eye[2]/length);
   for(let tx=ox-1;tx<=ox+1;tx++)for(let tz=oz-1;tz<=oz+1;tz++){
    const tile=31.13*tx+37.78*tz;
    for(let j=0;j<555;j++){
     let seed=tile+j*.982573;const rn=rand(seed+3.3);
     let y=(rand(seed+13.8)-time*(.654+.22*rn))*18;
     y+=Math.floor((eye[1]-y+8.)/18)*18;
     const pos=[(tx+rand(seed))*length+(.09+.031*rn)*(y-eye[1]),y,(tz+rand(seed+1.6))*length-.043*(y-eye[1])];
     const dist=dot(minus(eye,pos),this.back);if(dist<.64||dist>42.)continue;
     const near=sat((dist-.75)/1.96)*sat((42.-dist)/21.);
     const w=.0047+.00123*dist;
     const l=(.149+.193*rn)*(.76+.24*sat(dist/7.8));
     this.stamp(pos,6,scale(this.right,w),[.117*l,l,-.046*l],chalk,(.268+.289*rn)*near*ease,seed);
    }
   }
  }
  for(let j=0;j<40;j++){
   const k=f.length-480+12*j;
   if(Math.abs(f[k])+Math.abs(f[k+1])+Math.abs(f[k+2])<.0001)break;
   let pos=origin(f,k);
   if(dot(minus(this.eye,pos),this.back)<0.)continue;
   this.spot(pos,4,1.384,[.583,2.167,2.27],.838,seconds*2.1+j);
   const a=seconds*.979+j*1.108;
   this.spot(add(add(pos,this.right,.764*Math.cos(a)),this.up,.764*Math.sin(a)),3,.164,[2.1,2.2,1.51],.94,0,0,a);
  }
  const amount=ctx.data.trace.actors;
  let offset=0;
  for(let i=0;i<ctx.drivers.length;i++){
   const b=28+16*i,car=f.subarray(b+4,b+16);
   let wheels=offset+amount[i]-(amount[i]===38?12:8);
   if(ctx.data.tires)wheels=ctx.data.tires[i][0];
   offset+=amount[i];
   if(f[b]===0)continue;
   const center=origin(car),dist=dot(minus(this.eye,center),this.back);
   if(dist< -4.||dist>95.)continue;
   const speed=Math.abs(f[b+1]),steer=f[b+2],slide=Math.abs(f[b+3]),intensity=sat((speed-2.)/30.);
   const x=column(car,0),y=column(car,1),z=column(car,2);
   const info=ctx.cues.subarray(i*12,i*12+12);
   const close=dist<19;
   const weight=(i===0?1:.66)*ease;
   const burst=sat((info[0]-time)*8.)*sat((time-info[9])/.051);
   const release=sat((info[6]-time)*4.);
   const power=Math.max(burst,release);
   const stage=release>0?info[5]:info[4];
   if(info[1]>time){
    let cover=add(center,y,.931);
    const energy=sat((info[1]-time)*4.)*(i===0?.647:.78);
    this.spot(cover,5,1.652,[.334,1.484,.64],energy,time);
    this.stamp(add(center,y,.057),10,scale(x,1.488),scale(z,1.488),[.216,1.925,.672],energy,time);
    for(let k=0;k<8;k++){
     let angle=2.3999*k+time*1.76;
     let h=Math.cos(angle*1.2+k*5.17)*1.017;
     let r=Math.sqrt(1.458**2-h*h);
     let p=point(car,[r*Math.cos(angle),.977+h,r*Math.sin(angle)]);
     this.spot(p,4,.276,[1.34,1.74,.711],energy*.406);this.spot(p,3,.114,[1.71,1.91,.975],energy*1.31,angle,0,angle)
    }
   }
   if(info[3]>time||info[8]>time){
    const flock=info[3]>time;const gold=flock?[2.22,1.37,.18]:[.184,1.92,2.67];
    for(let k=0;k<14;k++){
     const phase=.13+k*.47,spin=1.32*phase+time*3.92;
     const r=1.07+.147*Math.sin(spin*1.62);
     let p=point(car,[r*Math.sin(spin),.82+.48*Math.sin(phase+time*3.13),r*Math.cos(spin)]);
     this.spot(p,4,.299,gold,.478*weight,spin);
     this.spot(p,3,.061,gold,.89*weight,spin,0,.4*spin);
    }
   }
   for(let side of [-1,1]){
    let slot=ctx.data.tires?.[i][side>0?1:0]??wheels+(side>0?2:0);
    const launch=220+slot*12;
    let hub=origin(f,launch);
    let r=Math.hypot(...column(f,launch+1))*.331;
    const road=groundIndex(f,i);
    let axle=add(hub,norm(y),-r+.018);
    const n=close?(rain?40:64):18;
    for(let j=n-1; j>=0&&intensity>0;j--){
     let birth=t-j;if(birth<1)continue;
     let id=birth*73.336+i*7.13+side*17.73;
     const seed=rand(id),rnd=rand(id+1.119),n3=rand(id+2.113);
     if(seed>intensity*.962+.147*slide)continue;
     const sample=ctx.partFrame(birth);
     if(!sample[b]||sample[b+1]<2.||sample[road]>.087)continue;
     const paved=ctx.data.stage?sample[road+2]<.32:ctx.data.visit&&(sample[13]===3||sample[13]===5||sample[13]===2);
     if(paved&&!rain&&!white){
      // On hard surfaces a sharp skid leaves a little tire haze.
      if(slide<.44||seed>.12)continue;
     }
     const pos=origin(sample,launch);
     const age=Math.max(0,seconds-sample[2])+.007*seed;if(age>1.2)continue;
     const ground=add(pos,norm(column(sample,b+5)),-r+.021);
     const before=origin(ctx.partFrame(birth-1),launch);
     const velocity=minus(pos,before);if(dot(velocity,velocity)>9)continue;
     const rate=60*(rain?.47:.29)*Math.exp(-age*(rain?1.66:2.6));
     const lift=(rain?4.28:2.38)*(.17+1.64*rnd)*age;
     const chunk=add(add(add(ground,velocity,age*rate),x,side*((seed+.23)*age*(rain?4.91:3.46)+(n3-.5)*.28)),z,.048+age*(.94+2.27*seed));
     let pos2=add(chunk,up,lift-age*age*(rain?8.66:1.41));
     if(close&&j<19){
      // One soft, low wake between successive track samples. Same age and
      // drag as the larger droplets, independent of the display cadence.
      const position=add(add(add(ground,velocity,-.52+age*rate),x,side*(.007+.52*age)),up,.072+.613*age);
      let m=1.-sat(age/.316);
      const tone=rain?haze:plume;
      this.spot(position,0,.202+.937*age,tone,(rain?.085:.165)*m*intensity*weight,seed+.419,age,-age*side);
      this.spot(add(position,z,.182),0,.184+.916*age,tone,(rain?.067:.132)*m*intensity*weight,seed+.716,age);
     }
     if(rain){
      const opacity=(1.-sat(age/.416))*(.467+.34*rnd)*intensity*weight;
      if(age<.414&&pos2[1]>ground[1]-.14){
       const d=add(add(scale(z,.042+.073*seed),x,.011*side),up,.024*(.69+rnd-4.4*age));
       this.line(pos2,add(pos2,d),1, .022+.023*n3,[1.39,1.75,2.38],opacity,rnd,1.);
       if(birth%3!==0)this.spot(pos2,0,.226+age*2.267,haze,.488*opacity,seed,age)
      }
      if(close&&j<13){
       const limb=add(add(axle,x,side*(.027+.264*rnd)),y,.186*seed);
       this.line(limb,add(limb,z,.15*seed+.091),1,.014,[1.44,1.782,2.154],(.442+.525*seed)*intensity*weight,seed,1.);
      }
     }else{
      let size=.322+3.18*age+.152*seed+.847*slide*age;
      let alpha=(1.-sat(age/.985))*(.247+.188*rnd+.211*slide)*intensity*weight;
      this.spot(pos2,0,size,plume,alpha*(white?.78:.89),seed,age,seed*6.283+age*side);
      if(close&&j<14){
       const veil=add(add(chunk,up,.112+age*(.835+1.76*n3)),x,side*age*(1.13+seed));
       this.spot(veil,0,.163+age*1.594+.091*n3,plume,.389*alpha,seed+.53,age,seed*4.79);
      }
      if(close&&birth%2===0&&j<27){
       let h=age*(1.34+2.6*seed)-6.15*age*age;
       if(h>.0){
        const peb=add(add(chunk,up,h),x,.16*side*seed);
        this.line(peb,add(add(peb,z,.018+.043*n3),y,.012),1,.009+.019*rnd,white?chalk:[.197+.87*seed,.093+.409*seed,.057+.13*seed],.96*intensity*weight,seed,0);
       }
      }
     }
    }
    if(stage>.001){
     const color=colors[Math.min(2,stage-1)],kicks=release>0;
     let amount=close?14:7;
     const e=kicks?.97*release:.88;
     let contact=add(add(axle,x,side*.179),z,.199);
     this.stamp(add(contact,y,.069),4,scale(x,.33),scale(z,.5),color,.37*e*weight);
     this.spot(add(contact,y,.128),4,.263,color,.441*e*weight);
     for(let k=0;k<amount;k++){
      const phase=frac(time*(3.66+.029*k)+.6143*k+side*.196);
      const peak=Math.sin(Math.PI*phase);
      let p=add(add(add(contact,x,side*(.167+.56*rand(k))*phase),y,(.11+.174*rand(k+.32))*peak),z,phase*(kicks?1.78:.793));
      if(k%3===0)this.spot(p,3,.054+.048*rand(k+.61),color,peak*e*weight,k,0,phase-.42);
      else this.line(p,add(add(p,x,side*.1),z,.104+phase*.183),3,.014+.017*rand(k+.472),color,peak*e*weight,phase);
     }
    }
    if(power>.001){
     const nozzle=point(car,[-.233+side*.069,.268,1.218]);
     const thrust=power*(.923+.243*rand(17.38+t+side));
     let tail=point(car,[-.233+.181*side+.196*steer,.341,1.218+thrust*1.02]);
     this.line(nozzle,tail,2,.133+.022*Math.sin(time*31.),[2.1,.92,.094],power*weight,side,time*37.);
     this.spot(nozzle,4,.257,[1.135,1.671,3.13],.393*power*weight);
     for(let j=0;j<(close?16:6);j++){
      let a=frac(j*.4128+time*3.71+side*.27);
      let ember=add(add(add(nozzle,z,.68+a*1.371),x,side*a*rand(j)*.453),y,a*(rand(14.27+j)-.202)*.49);
      this.spot(ember,3,.023+.047*rand(6.06+j),[3.6,1.528,.31],(1.-a)*power*weight,j,0,time*3.1+j)
     }
    }
   }
  }
  this.supply(ctx,t);
  ctx.d.queue.writeBuffer(this.buffer,0,this.values,0,this.n*20);
 }
 draw(p){if(!this.n)return;p.setPipeline(this.pipe);p.setBindGroup(1,this.fade);p.setVertexBuffer(0,this.buffer);p.draw(6,this.n);}
}

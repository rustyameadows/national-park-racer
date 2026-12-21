@group(0) @binding(1) var<storage,read> poses:array<ObjectPose>;
@group(0) @binding(2) var repeatSampler:sampler;
@group(0) @binding(3) var linearSampler:sampler;
@group(0) @binding(4) var mineral:texture_2d<f32>;
@group(0) @binding(5) var fibers:texture_2d<f32>;
@group(0) @binding(6) var loom:texture_2d<f32>;
@group(0) @binding(7) var needles:texture_2d<f32>;
@group(0) @binding(8) var field:texture_2d<f32>;
@group(0) @binding(9) var dawn:texture_2d<f32>;
@group(0) @binding(10) var badge:texture_2d<f32>;
@group(0) @binding(13) var slopeMap:texture_2d<f32>;
@group(0) @binding(14) var<storage,read> exposure:array<u32>;
@group(0) @binding(15) var cedar:texture_2d<f32>;
@group(0) @binding(16) var fieldWay:texture_2d<f32>;
@group(0) @binding(17) var footway:texture_2d<f32>;
@group(0) @binding(18) var regionalWay:texture_2d<f32>;
@group(0) @binding(19) var rootBed:texture_2d<f32>;

// Same two triangles per square metre as the tires. The roots grow along
// the hill. Trunks and leaders stay upright. Also used in the light pass.
fn onGrid(offset:vec2f,row:i32)->f32{
 let a=clamp(offset+128.,vec2f(0.),vec2f(255.9999));
 let c=vec2i(a)+vec2i(0,row);
 let t=fract(a);
 let h0=textureLoad(rootBed,c,0).r;
 let h1=textureLoad(rootBed,c+vec2i(1,0),0).r;
 let h2=textureLoad(rootBed,c+vec2i(0,1),0).r;
 let h3=textureLoad(rootBed,c+vec2i(1,1),0).r;
 return select(h3*(t.x+t.y-1.)+h2*(1.-t.x)+h1*(1.-t.y),
  h0*(1.-t.x-t.y)+h1*t.x+h2*t.y,t.x+t.y<=1.);
}
fn floorAt(v:vec2f)->f32{
 let r=v-u.region.xy;
 return onGrid(r,0);
}
fn campAltitude(v:vec2f)->f32{
 let r=v-u.region.xy;
 let edge=max(abs(r.x),abs(r.y));
 if(edge<=109.){return onGrid(r,0);}
 let far=onGrid(.25*r,257);
 if(edge>=127.){return far;}
 return mix(onGrid(r,0),far,smoothstep(109.,127.,edge));
}
struct Adjustment { pos:vec4f, normal:vec4f }
@group(0) @binding(11) var<storage,read> morph:array<Adjustment>;
@group(0) @binding(12) var<storage,read> weights:array<f32>;
struct Vertex {
 @location(0) pos:vec3f, @location(1) n:vec4f, @location(2) ink:vec4f, @location(3) uv:vec2f,
 @location(4) tagA:vec2u, @builtin(instance_index) instance:u32,@builtin(vertex_index) uid:u32
}
struct Out {
 @builtin(position) position:vec4f,
 @location(0) world:vec3f,@location(1) n:vec3f,@location(2) ink:vec4f,@location(3) uv:vec2f,@location(4) local:vec3f,
 @location(5) @interpolate(flat) kind:u32,@location(6) extra:vec4f,@location(7) init:vec3f,@location(8) open:vec2f
}
fn tail(z:f32,phase:f32,wind:f32,turn:f32,shorter:f32)->vec3f{
 let a=phase-z*8.9+shorter*1.85;
 let w=.17+.83*wind;
 let curl=sin(a+.94)+.24*sin(a*1.83-.76);
 let billow=cos(a-.27)+.23*sin(a*2.1+.53);
 let p=vec3f(.245,.54,.195);
 return p+z*vec3f(.56+.174*wind-.118*turn-shorter*.092+.046*curl*w,
  .163-.355*(1.-wind)-shorter*(.135+.086*wind)+.082*billow*w,
  .49+.165*wind-shorter*.12+.038*w*sin(a+.87))+vec3f(0.,.024*w*sin(4.5*z),0.);
}
fn world(v:Vertex)->Out {
 var p=v.pos;var n=v.n.xyz;
 let k=v.tagA.x;let key=v.instance+v.tagA.y;
 if(k==33u){
  // A recessed lip underneath each independent mesh closes subpixel
  // holes where half-metre and metre triangles meet. The rim itself
  // remains part of the original driving surface.
  let q=p.xz/u.weather.w;
  if(u.trail.z==0.&&v.ink.a>.24&&v.ink.a<.26){
   let delta=q-u.region.xy;
   let radius=max(abs(delta.x),abs(delta.y));
   let border=select(32768.-max(abs(q.x+4096.),abs(q.y-12288.)),
                     40960.-max(abs(q.x),abs(q.y)),u.site.x>=14.);
   let cut=1.-smoothstep(671.,1450.,radius)*smoothstep(291.,2779.,border);
   let curve=dot(delta,delta)/12742000.;
   p.y-=u.weather.w*(635.*cut*cut+curve+.72);
  }
  let a=q-u.trail.xy;
  let rim=min(min(a.x,a.y),u.trail.z-max(a.x,a.y));
  let rock=min(min(q.x-9264.,10608.-q.x),min(q.y-1480.,2696.-q.y));
  let inset=max(rim,select(-1.,rock,u.art.w>.5));
  p.y-=u.weather.w*clamp(inset,.0,2.)*.143;
  let coast=f32(v.tagA.y)*.0625-2048.;
  if(u.site.x==1.&&v.ink.b>.99&&coast<.5&&p.y/u.weather.w+u.region.z<7.){
   let d=length(p-u.art.xyz-u.eye.xyz);
   let wave=sin((coast+.83*sin(q.y*.105))*.319-u.track.x*1.256+.487*sin(.049*q.y));
   let near=(1.-smoothstep(92.,214.,d))*smoothstep(1.5,16.,-coast);
   p.y+=near*u.weather.w*(.233*wave+.18*pow(max(.0,wave),3.));
  }
  var m:Out;m.world=p-u.art.xyz;m.position=toScreen(m.world);m.local=p;m.n=n;m.init=n;m.ink=v.ink;
  m.kind=k;m.uv=v.uv;m.open=vec2f(v.n.w,coast);return m;
 }
 let a=poses[key];
 if(k>=34u&&k<64u){
  var o:Out;
  if((k==35u||k==37u||k==36u)&&v.ink.a>.223){
   let phase=dot(vec2f(a.a.w,a.c.w),vec2f(.31,-.105))+u.track.x*1.93;
   let amount=(sin(phase)+.429*sin(phase*1.74+p.z*1.28))*.024;
   p+=vec3f(.57,.037,.46)*amount*min(7.,max(0.,p.y));
  }
  // Pennants are modelled cloth with the loose edge parameter baked
  // into the UVs. Only fabric moves. Poles, loops and cords stay pinned.
  if(k==59u&&u.site.x>=14.&&v.ink.a>.635&&v.ink.a<.659){
   let q=v.uv;
   let phase=dot(a.a.ww+vec2f(a.c.w,p.x),vec2f(.232,.737));
   let wave=u.track.x*3.642+phase+q.x*3.371+q.y*4.587;
   let arc=sin(wave)+.393*sin(1.83*wave-.51);
   let loose=q.y*q.y*(.729+.271*q.y);
   p+=vec3f(.043*arc,.071*abs(arc),.197*arc+.061*sin(phase-u.track.x*2.31))*loose;
   n=safeUnit(n+vec3f(-.147,.431,.08)*cos(wave)*loose);
  }
  if(k==56u&&v.ink.a>.62&&v.ink.a<.65){
   // Waves travel from halyard to free edge. Use the same displacement
   // for the shadow caster and the colour pass. The hoist stays pinned.
   let t=v.uv;
   let wave=t.x*9.43-u.track.x*3.19+t.y*1.23;
   let roll=wave*1.74+1.149*t.y+u.track.x*.494;
   let swell=.196*sin(wave)+.054*sin(roll);
   let gust=.615+.213*sin(u.track.x*1.69)+.172*cos(.713*u.track.x);
   let tilt=.293*(1.-gust)+.13;
   p.z+=t.x*swell;
   p.y+=t.x*(.067*cos(wave+.47)-tilt-.147*(1.-t.x));
   p.x+=t.x*.099*gust;
   let ux=swell+t.x*(1.848*cos(wave)+.886*cos(roll));
   let uy=.067*cos(wave+.47)-tilt-.147+t.x*(.294-.632*sin(wave+.47));
   let vz=t.x*(.241*cos(wave)+.178*cos(roll));
   n=normalize(cross(vec3f(0.,-1.524-.082*t.x*sin(wave+.47),vz),vec3f(2.746+.099*gust,uy,ux)));
  }
  if(k==57u){
   let phase=u.track.x*1.77+dot(vec2f(a.a.w,a.c.w),vec2f(.243,-.117));
   let wind=sin(phase)*.57+.28*sin(phase*1.883+p.x*1.46)+.15*sin(phase*3.02+1.307*p.z);
   let leaf=max(p.y,0.);
   p+=vec3f(.751,-.045,.329)*wind*leaf*(.026+.009*leaf);
  }
  if(k==53u){
   let age=v.ink.g;
   let splash=sin(23.*age+v.uv.x*11.+u.track.x*5.41);
   p+=vec3f(.18*splash,.021*splash,.167*cos(v.uv.y*14.-u.track.x*4.03))*age*age;
  }
  if(k==54u){
   let rate=u.track.x*1.48+p.z*.59;
   p+=vec3f(.57*sin(rate),.46*cos(rate),.21*sin(rate*.87))*v.uv.y;
  }
  // Shift the anchor before adding the mesh offset. At Cottonwood the
  // world coordinate is ~60 km. Rounding every vertex there used to turn
  // the thin cuts in signs, hinges and brackets into millimetre steps.
  let anchor=vec3f(a.a.w,a.b.w,a.c.w);
  var deltaP=vec3f(dot(a.a.xyz,p),dot(a.b.xyz,p),dot(a.c.xyz,p));
  let pos=anchor+deltaP;
  if((k==36u||k==37u||k==35u||k==41u)&&p.y<1.98){
   let root=vec2f(a.a.w,a.c.w);
   let delta=abs(pos.xz-u.region.xy);
   let strength=(1.-smoothstep(97.,124.,max(delta.x,delta.y)))*
    (1.-smoothstep(.33,select(.67,1.98,k==36u),p.y));
   if(strength>.001){
    deltaP.y+=strength*clamp(floorAt(pos.xz)-floorAt(root),-2.6,2.6);
   }
  }
  if(k==45u){
   let t=v.uv.y;
   let mist=v.ink.a>.7;
   let wind=sin(u.track.x*.73+v.ink.a*5.4-3.2*t);
   let sweep=select(t*t,1.,mist);
   // Draw the spray clear of the coarser distant cliff triangles.
   let range=length(u.eye.xyz-(pos*u.weather.w-u.art.xyz))/u.weather.w;
   let spread=smoothstep(860.,2490.,range);
   let blown=(1.71+6.46*v.ink.a)*sweep*wind;
   deltaP.x-=spread*(13.+t*30.)+.74*blown;
   deltaP.z-=spread*(4.+t*9.)-.66*blown;
  }
  o.world=(anchor*u.weather.w-u.art.xyz)+deltaP*u.weather.w;
  let x=a.a.xyz;let y=a.b.xyz;let z=a.c.xyz;
  o.n=safeUnit(vec3f(dot(cross(y,z),n),dot(cross(z,x),n),dot(cross(x,y),n)));
  o.position=toScreen(o.world);o.ink=v.ink;o.extra=a.ink;o.local=p;o.init=n;o.uv=v.uv;o.kind=k;o.open=vec2f(1.);
  if(k==55u||k==56u){o.open=normalize(vec2f(a.a.x,a.c.x));}
  return o;
 }
 if(k>=16u&&v.uv.y>0.){
  let packed=u32(v.uv.y);
  let slot=packed/16u;let count=packed%16u;
  for(var b=0u;b<count;b++){
   let w=weights[slot+b];
   if(w>0.00001){
    let d=morph[u32(v.uv.x)+b];
    p+=d.pos.xyz*w;n+=d.normal.xyz*w;
   }
  }
 }
 var o:Out;
 o.ink=v.ink;o.extra=a.ink;o.local=p;o.init=n;o.uv=v.uv;o.kind=k;
 if(k==0u&&u.site.x!=0.&&u.site.x!=3.){
  let east=safeUnit(vec3f(u.right.x,0.,u.right.z));
  let rnd=a.ink;
  if(u.site.z>.5){p*=smoothstep(295.,461.,length(u.eye.xz-vec2f(a.a.w,a.c.w)));}
  let across=p.x*(.77+.57*rnd.z)+.09*(rnd.x-.5)*p.y;
  p=vec3f(east.x*across,p.y,east.z*across);
 }
 if(k==15u){
  let r=a.ink.w;
  let beat=a.ink.x;
  if(v.ink.r<.4){
   p=vec3f(p.x*r,0.,p.z*r)*(1.+.034*sin(beat*3.2));
  }else{
   let burst=a.ink.z>.5;
   let step=select(fract(.68*beat+v.uv.y),beat/.86,burst);
   let dist=select(r*(.56+.17*step),(1.-sq(1.-step))*(.61+v.uv.y*.66),burst);
   let centre=vec3f(cos(v.uv.x)*dist,select(step*1.08+.05,sin(step*2.82)*(1.1+.63*v.uv.y)-.32*step,burst),sin(v.uv.x)*dist);
   let axes=mat3x3f(a.a.xyz,a.b.xyz,a.c.xyz);
   p=centre+axes*(u.right.xyz*v.pos.x+u.up.xyz*v.pos.y)*sin(step*3.14159265)/max(.001,length(a.a.xyz));
   o.ink.a=sin(step*3.14159265);
  }
 }
 if(k==8u){
  let c=a.ink;
  if(c.z>.0){
   let ratio=length(p.xz)/c.z;
   if(ratio>.68){
    let excess=ratio-.68;let limit=.68+.32*excess/(excess+.32);
    let bend=mix(limit/ratio,1.,smoothstep(0.,4.,p.y-c.w));
    p.x*=bend;p.z*=bend;
   }
  }
 }
 if((k==7u||k==9u)&&v.n.w>.9){
  let radius=distance(vec2f(a.a.w,a.c.w),u.eye.xz)/u.weather.w;
  p*=1.-smoothstep(29.,40.,radius);
 }
 if(k==9u&&o.ink.a<.18){p*=.32+.70*smoothstep(.37,.93,a.ink.a);}
 if(u.art.w>.5&&k==4u&&o.ink.a>.44){
  let phase=dot(vec2f(a.a.w,a.c.w),vec2f(.32,-.082))+.93*u.track.x;
  let sway=(sin(phase)+.43*sin(phase*1.71+p.z*1.53))*.0161;
  p+=vec3f(.63,.031,.452)*sway*max(.0,p.y);
 }
 if(k==6u){
  let phase=u.track.x*5.5+1.8*p.x-1.7*p.z+.33*a.a.w;
  p+=vec3f(.117*cos(phase),.046*sin(phase*.86),.157*sin(phase)-.098)*v.uv.y;
 }
 if(k==20u){
  let rider=u.riders[u32(a.ink.y)];
  let wind=.37+.63*smoothstep(.32,19.,abs(rider.state.y));
  let turn=rider.state.z*.85;
  let shorter=v.uv.x;
  let phase=u.track.x*5.24;
  let leading=tail(p.z+.006,phase,wind,turn,shorter);
  let trailing=tail(p.z-.006,phase,wind,turn,shorter);
  let dir=normalize(leading-trailing);
  let v1=normalize(cross(vec3f(0,1,0),dir));
  let spin=(.15+.47*wind)*sin(phase-p.z*6.8+shorter*1.68)*p.z;
  let x=v1*cos(spin)+cross(dir,v1)*sin(spin);
  let b=mat3x3f(x,cross(dir,x),dir);
  p=tail(p.z,phase,wind,turn,shorter)+b*vec3f(p.xy,0.);n=b*n;
 }
 if(k==23u){
  let g=vec3f(.0,normalize(a.b.yz));let bottom=-dot(g,p);let contact=smoothstep(.266,.333,bottom)*(1.-smoothstep(.032,.243,u.coating[u32(a.ink.y)].w));
  p.x*=1.+.054*contact;
  p+=g*contact*max(.0,bottom-.33);
 }
 let loc=vec4f(p,1.);
 o.world=vec3f(dot(a.a,loc),dot(a.b,loc),dot(a.c,loc));
 let xa=a.a.xyz;let xb=a.b.xyz;let xc=a.c.xyz;
 let det=sign(dot(xa,cross(xb,xc)));
 o.n=safeUnit(vec3f(dot(cross(xb,xc),n),dot(cross(xc,xa),n),dot(cross(xa,xb),n))*det);
 // Locally regrade the resident terrain without drawing two floors.
 // The close page also works alongside the eastern regional mesh.
 var replace=0.;
 if(k==1u&&valleyPage()){
  let q=o.world.xz/u.weather.w;
  replace=1.-smoothstep(-2.,16.,valleyGap(q));
  if(replace>0.){
   let dx=vec2f(1.,0.);
   let slope=vec3f(campAltitude(q-dx)-campAltitude(q+dx),2.,campAltitude(q-dx.yx)-campAltitude(q+dx.yx));
   o.n=safeUnit(mix(o.n,safeUnit(slope),replace));
   o.world.y=mix(o.world.y,campAltitude(q)*u.weather.w,replace);
  }
 }
 o.position=toScreen(o.world);
 if((k==2u||k==4u)&&valleyPage()){
  let root=vec2f(a.a.w,a.c.w)/u.weather.w;
  // Granite is replaced as a complete stack. Only the floor and
  // small plants follow the edge of the moving contact texture.
  if(select(valleyGap(root),valleyOutline(root),k==2u)<0.){o.position=vec4f(0.,0.,-1.,1.);}
 }
 o.open=vec2f(1.);
 if(u.art.w>.5&&k<12u){
  if(k==5u){o.open=vec2f(v.n.w,1.);}
  if(k==1u||k==2u){o.open=vec2f(v.ink.a,smoothstep(.11,.95,v.ink.a));}
 }
 else if(k==1u&&u.sy.w>.5){o.open=v.uv;}
 else if(k<12u&&u.sy.w>.5){
  let address=exposure[key];let head=u32(u.sx.w);
  if(address!=0u){
   var ix=address+v.uid-1u;
   // A moving grove swaps meshes at the same root. Each of the two
   // alternate topologies refers back to this root's own baked light.
   if((address&0xc0000000u)==0x40000000u){
    let pair=head+(address&0x3fffffffu);
    let table=head+exposure[pair+1u];
    var mapped=v.uid-exposure[table];
    for(var m=table+1u;m<table+7u;m+=3u){
     let i=v.uid-exposure[m];
     if(i<exposure[m+1u]){
      let source=exposure[head+exposure[m+2u]+(i>>1u)];
      mapped=(source>>((i&1u)*16u))&65535u;
      break;
     }
    }
    ix=exposure[pair]+mapped;
   }
   let data=exposure[head+(ix>>2u)]>>((ix&3u)*8u);
   o.open=vec2f(f32(data&15u),f32((data>>4u)&15u))/15.;
  }
 }
 if(replace>0.){o.open=mix(o.open,vec2f(1.),replace);}
 if(k>=12u&&dot(abs(a.a),vec4f(1))==0.){o.position=vec4f(0.,0.,-1.,1.);}
 return o;
}
// Integral of the projected disks of neighbouring blocks on the visible
// hemisphere. Use a rounded box in each block's own frame to keep shade
// in the contact seam where two broad faces meet.
fn graniteSky(p:vec3f,n:vec3f,key:u32)->f32{
 var loss=.0;
 let total=key&15u;
 for(var j=0u;j<total;j++){
  let b=morph[(key>>4u)+j];
  let r=b.pos.xyz-p;
  let c=b.pos.w;let s=b.normal.w;
  let t=vec3f(c*r.x+s*r.z,r.y,c*r.z-s*r.x)*b.normal.xyz;
  let d2=t*t;
  let e2=sqrt(dot(d2,d2));
  let range=mix(e2,dot(t,t),.38);
  let facing=dot(r,n)*inverseSqrt(max(.00001,dot(r,r)));
  let area=1./max(1.,range);
  let seam=1.-smoothstep(.74,1.6,range);
  loss+=area*max(.0,.22+.78*facing)*.884+seam*(.28+.37*max(.0,facing));
 }
 return max(.117,exp(-loss*1.12));
}
@vertex fn draw(v:Vertex)->Out{
 var o=world(v);
 if(o.kind==34u&&o.extra.a>=1.){
  let q=(o.world+u.art.xyz)/u.weather.w;
  let distanceToTile=max(abs(q.x-u.region.x),abs(q.z-u.region.y));
  o.open.x=mix(graniteSky(q,o.n,u32(o.extra.a)),1.,smoothstep(168.,260.,distanceToTile));
 }
 return o;
}
struct Cutout {
 @builtin(position) position:vec4f, @location(0) uv:vec2f,@location(1) @interpolate(flat) k:u32,@location(2) a:f32, @location(3) xz:vec2f
}
fn sunVertex(v:Vertex,box:vec4f)->Cutout{
 let x=world(v);var o:Cutout;
 o.uv=x.uv;o.a=x.ink.a;o.k=x.kind;o.position=vec4f(solar(x.world,box),1.);
 if(x.position.z<0.){o.position=vec4f(0,0,-1,1);}
 o.xz=x.world.xz/u.weather.w;
 return o;
}
@vertex fn shadowNear(v:Vertex)->Cutout{return sunVertex(v,u.fine);}
@vertex fn shadowFar(v:Vertex)->Cutout{return sunVertex(v,u.coarse);}
fn isLeaf(k:u32,a:f32)->bool{return ((k==35u||(u.art.w>.5&&k==4u))&&a>.89)||(k==36u&&a>.8)||(k==8u&&a>.8)||(k==10u&&a>.88&&a<.96);}
@fragment fn shadow(x:Cutout){
 // Clip by the interpolated position. Throwing individual vertices behind
 // the near plane stretches boundary triangles across the shadow map.
 if(x.k==33u&&u.trail.z>0.){
  let local=(x.xz+u.art.xz/u.weather.w-u.trail.xy)/u.trail.z;
  let core=(x.xz+vec2f(1056.,320.))/vec2f(1344.,1216.);
  if(all(local>vec2f(0.))&&all(local<vec2f(1.))){discard;}
  if(u.art.w>.5&&all(core>vec2f(0.))&&all(core<vec2f(1.))){discard;}
 }
 if(isLeaf(x.k,x.a)&&textureSample(needles,linearSampler,x.uv).a<.32){discard;}
}
@vertex fn heaven(@builtin(vertex_index)i:u32)->@builtin(position)vec4f{
 var p=array(vec2f(-1,-1),vec2f(3,-1),vec2f(-1,3));return vec4f(p[i],0,1);
}
@vertex fn through(v:Vertex)->Out{
 var o=world(v);
 if(o.position.z>0.){
  let mirrored=o.world-2.*u.spare.xyz*(dot(u.spare.xyz,o.world)-u.spare.w);
  o.position=toScreen(mirrored);
 }
 return o;
}
@fragment fn reflected(i:Out)->@location(0)vec4f{
 let p=i.world;
 if(dot(u.spare.xyz,p)<u.spare.w-.003){discard;}
 if(isLeaf(i.kind,i.ink.a)&&textureSample(needles,linearSampler,i.uv).a<.21){discard;}
 let ink=pow(max(i.ink.rgb,vec3f(.002)),vec3f(2.21));
 var base=ink*vec3f(.326,.378,.406)*(.94+.34*i.n.y);
 if(i.kind>=33u&&i.kind<64u){
  if(i.kind==33u){
   if(i.ink.b>.41){discard;}
   let lush=vec3f(.047,.103,.053);
   let stone=vec3f(.43,.396,.361);
   let cold=smoothstep(u.rock.w,u.rock.w+360.,p.y/u.weather.w);
   let granite=mix(stone,lush,i.ink.r*sat(i.n.y+.41));
   base=mix(granite,vec3f(.743,.797,.87),max(i.ink.a,cold));
  }else if(i.kind==34u||i.kind==40u||i.kind==42u){base=vec3f(.27,.243,.201);}
  else{base=ink*(.34+.27*i.n.y);}
  let nc=dot(i.n,u.sun.xyz);
  let pathLength=length(p-u.eye.xyz);
  let back=mix(vec3f(.129,.238,.44),vec3f(.21,.389,.462),u.track.y);
  let sun=base*(vec3f(.37,.465,.622)+vec3f(1.39,1.14,.891)*sat(nc));
  return vec4f(mix(sun,back,1.-exp(-pathLength*.000132)),1.);
 }
 if(i.kind==5u&&abs(i.ink.a-.61)<.024){base=vec3f(3.9,1.723,.35);}
 if(i.kind==24u){base=vec3f(3.6,.186,.027);}
 if(i.kind==12u){base=vec3f(.034,.619,.477);}
 let f=smoothstep(6.,78.,length(p-u.eye.xyz));
 return vec4f(mix(base,vec3f(.273,.381,.41),f*.594),1.);
}

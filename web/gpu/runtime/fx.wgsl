@group(0) @binding(2) var repeatSampler:sampler;
@group(0) @binding(3) var clampSampler:sampler;
@group(0) @binding(4) var grit:texture_2d<f32>;
@group(0) @binding(8) var solarField:texture_2d<f32>;
@group(0) @binding(10) var pins:texture_2d<f32>;
@group(1) @binding(0) var discontinuity:texture_depth_DEPTH_KIND;
struct Drop {
 @builtin(position) p:vec4f,
 @location(0) q:vec2f,@location(1) ink:vec4f,@location(2) event:vec3f,@location(3) world:vec3f,@location(4) hub:vec4f
}
@vertex fn billboard(@builtin(vertex_index) index:u32,@location(0) center:vec4f,@location(1) dx:vec4f,@location(2) dy:vec4f,@location(3) ink:vec4f,@location(4) info:vec4f)->Drop {
 var box=array(vec2f(-1,-1),vec2f(1,-1),vec2f(1,1),vec2f(1,1),vec2f(-1,1),vec2f(-1,-1));
 let q=box[index];
 let angle=dx.w;
 var o:Drop;
 o.q=vec2f(cos(angle)*q.x+sin(angle)*q.y,cos(angle)*q.y-sin(angle)*q.x);
 o.world=center.xyz+q.x*dx.xyz+q.y*dy.xyz;
 o.hub=vec4f(center.xyz,length(dx.xyz));o.p=toScreen(o.world);o.event=vec3f(center.w,info.x,info.y);o.ink=ink;
 return o;
}
@fragment fn weather(i:Drop)->@location(0)vec4f{
 let k=u32(i.event.x);let q=i.q;let t=i.event.z;let r=length(q);let seed=i.event.y;
 let z=distance(i.world,u.eye.xyz);
 let behind=textureLoad(discontinuity,vec2i(i.p.xy),0);
 var delta=u.back.w/max(.0000001,behind)-1./i.p.w;
 if(k==5u){delta+=sqrt(sat(1.-r*r))*1.466;}
 if(z<.28||delta<=.0){discard;}
 var c=i.ink.rgb;var a=i.ink.a;
 var emission=1.;
 if(k==0u){
  let coords=vec2f(seed,seed*.41)+q*.049+vec2f(t*.026,t*.113);
  let coarse=textureSample(grit,repeatSampler,coords).r;
  let fine=textureSample(grit,repeatSampler,coords*3.31+vec2f(.089,.332)).g;
  let flame=coarse*.73+fine*.27-.497;
  let amount=1.-smoothstep(.062,.97,r+flame*1.367);
  // Follow the floating origin. Far from a local light bake, use
  // the same rolling sky and terrain visibility as the driver's coat.
  let home=i.world.xz+select(u.art.xz,vec2f(0.),u.art.w>.5);
  let local=(home-u.rect.xy)/u.rect.z;
  let uv=clamp(local,vec2f(.004),vec2f(.996))*.5;
  let baked=textureSampleLevel(solarField,clampSampler,uv+vec2f(0.,.5),0.).a;
  let blend=smoothstep(.46,.5,max(abs(local.x-.5),abs(local.y-.5)));
  let illumination=mix(baked,mix(.68,u.daylight.y*u.bounce.w,u.daylight.z),blend);
  let phase=sat(dot(u.sun.xyz,normalize(i.world-u.eye.xyz)));
  let rim_light=pow(phase,4.)*.7+.34;
  let rim=smoothstep(.21,.834,r);
  c*=max(.22,.834+.219*q.y+1.42*flame);
  c*=mix(mix(vec3f(.234,.312,.535),vec3f(1.056,1.074,1.01),illumination),vec3f(1.),u.track.y);
  c+=mix(vec3f(1.,.67,.204),vec3f(.713,.883,1.),u.weather.y)*(1.-u.track.y)*rim_light*rim*(.142+.89*illumination);
  a*=sat(amount*(.871+3.47*flame));
  c=mix(c*vec3f(1.12,1.006,.858),c,max(u.track.y,u.weather.y));emission=.0;
 }else if(k==1u){
  a*=1.-smoothstep(.244,.986,r+.137*q.y);
  c*=.837+.363*q.y;
  if(t>.2){c+=pow(sat(1.-length(q-vec2f(.191,-.142))),5.)*2.57;}
  emission=.23*t;
 }else if(k==2u){
  let s=.5+.5*q.y;
  let wobble=sin(6.63*s-t+seed)*.054;
  let taper=max(.003,.193+.352*sin(3.14159*s)-.093*s);
  let x=abs((q.x+wobble)/taper);
  let jet=pow(sat(1.-x),.754)*smoothstep(.0,.09,s)*(1.-smoothstep(.4,1.,s));
  let warm=smoothstep(.066,.66,s);
  c=mix(vec3f(.691,1.94,4.1),vec3f(4.68,.811,.069),warm);
  c+=mix(vec3f(1.44,1.91,2.341),vec3f(4.71,2.141,.587),warm)*max(.0,1.-x*2.16);
  a*=jet+.063*(1.-smoothstep(.0,1.,r));emission=.774;
 }else if(k==3u){
  let p=abs(q);
  let core=1.-smoothstep(.13,.839,p.x+p.y+10.*p.x*p.y);
  let halo=pow(sat(1.-r),4.);
  c+=vec3f(1.296,1.135,.73)*core;
  a*=.918*core+.572*halo;
 }else if(k==4u){
  a*=pow(sat(1.-r*r),5.)*.67;
 }else if(k==5u){
  if(r>=1.){discard;}
  let normal=u.right.xyz*q.x+u.up.xyz*q.y+u.back.xyz*sqrt(sat(1.-dot(q,q)));
  let equator=atan2(normal.x,normal.z)+seed*.638;
  let lat=asin(clamp(normal.y,-.999,.999));
  let knots=cos(7.*equator)*.51;
  let seams=abs(sin(8.*equator+4.64*lat)*sin(8.*equator-4.64*lat));
  let dome=smoothstep(-.72,-.39,normal.y)*mix(.14,1.,smoothstep(.34,.858,r));
  let leaf=1.-smoothstep(.013,.09,seams);
  let altitude=.5+.5*normal.y;
  let sheen=pow(sat(r),17.);
  let face=smoothstep(.79,1.,sat(dot(normal,normalize(vec3f(-.33,.904,.27)))));
  let outline=1.-smoothstep(.0,.012,abs(r-.99));
  let vault=1.-smoothstep(.016,.062,abs(normal.y-.83-.06*knots));
  c=mix(vec3f(.183,1.32,.686),vec3f(1.32,1.715,.365),altitude);
  c+=vec3f(.671,.677,.371)*(leaf+vault+face);
  a*=.029+.29*sheen+.284*leaf*dome*(.44+.56*altitude)+.43*outline+.096*vault+.19*face;
  emission=.576;
 }else if(k==11u){
  a*=1.-smoothstep(.12,.97,r);
  emission=.18;
 }else if(k==12u){
  let angle=atan2(q.y,q.x);
  let width=.66+.14*sin(5.*angle+.12)+.159*cos(3.*angle)-.076*q.y;
  let stem=1.-smoothstep(.012,.08,abs(q.x+.07*sin(4.*q.y)));
  a*=1.-smoothstep(width-.089,width,r);
  c*=.68+.31*cos(t)+.26*stem;
 }else if(k==10u){
  let hoop=abs(r-.835);
  let ground=1.-smoothstep(.002,.023,hoop);
  let insideGlow=.21*exp(-hoop*4.2);
  a*=(ground*1.17+insideGlow+.52*exp(-hoop*41.))*(1.-smoothstep(.878,.996,r));
  c+=vec3f(.33,.34,.472)*ground;
  emission=.84;
 }else if(k==7u){
  let tex=textureSampleLevel(pins,clampSampler,(vec2f(q.x,-q.y)*.5+.5+vec2f(seed,0.))*vec2f(.125,1.),0.);
  let gold=vec3f(1.63,1.01,.306);
  let sheen=1.-smoothstep(.02,.21,abs(q.x+q.y*.44-t*3.35+1.));
  c=mix(1.15*tex.rgb,gold*(.68+.25*q.y),smoothstep(.936,.947,r));
  c+=sheen*.412;
  a*=1.-smoothstep(.982,1.,r);
  emission=.137;
 }else if(k==8u){
  let spin=atan2(q.x,q.y)+t*5.82;
  let husk=.83+.076*sin(spin*13.)+.064*cos(spin*19.);
  let weave=.5+.5*sin(46.*q.y+sin(63.*q.x)+t*4.);
  let tumble=seed>3.5;
  c*=select(.64,.238+weave*.59,tumble)*(.817+.392*q.y);
  a*=1.-smoothstep(.0,.072,r-select(.916,husk,tumble));
  emission=.156;
 }else{
  a*=sat(1.-abs(q.x))*(1.-smoothstep(.21,.96,abs(q.y)));
  c*=.74+.48*pow(1.-abs(q.y),2.);
  emission=.32;
 }
  let falloff=select(.069,select(.31,.143,k==4u),k==0u||k==4u);
 a=clamp(a*smoothstep(.0,falloff,delta)*smoothstep(.25,.73,z),.0,1.);
 return vec4f(max(c,vec3f(0.))*a,a*(1.-emission));
}

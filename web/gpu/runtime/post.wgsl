@group(0) @binding(1) var cl:sampler;
@group(0) @binding(2) var hdr:texture_2d<f32>;
@group(0) @binding(3) var depth:texture_depth_DEPTH_KIND;
@group(0) @binding(4) var sunMap:texture_depth_2d;
const mode=QUALITY_FLAG;
fn color(p:vec2f)->vec3f{return textureSampleLevel(hdr,cl,p,0.).rgb;}
fn zpos(q:vec2i)->f32{let f=textureLoad(depth,clamp(q,vec2i(0),vec2i(u.range.yz)-1),0);return select(u.back.w/max(.00000001,f),(1.-f)*80.,u.driver.z>.5);}
fn airVisibility(p:vec3f)->f32{
 let sunClip=solar(p,u.coarse);
 let coord=vec2i((sunClip.xy*vec2f(.5,-.5)+.5)*vec2f(textureDimensions(sunMap)));
 return select(0.,1.,sunClip.z-.000048<textureLoad(sunMap,coord,0));
}
fn approxNormal(px:vec2i,z:f32,r:vec3f)->vec3f{
 let dzR=zpos(px+vec2i(1,0))-z;let dzL=z-zpos(px-vec2i(1,0));
 let dzU=z-zpos(px-vec2i(0,1));let dzD=zpos(px+vec2i(0,1))-z;
 let dx=select(dzR,dzL,abs(dzL)<abs(dzR));let dy=select(dzU,dzD,abs(dzD)<abs(dzU));
 let w=2.*z/(u.up.w*u.range.z);
 let n=safeUnit(cross(r*dy-w*u.up.xyz,r*dx+w*u.right.xyz));
 return select(n,-n,dot(n,r)>.0);
}
// Short, perspective-scaled visibility probes. Attenuation at the far end
// keeps a foreground driver from casting an unrelated halo into the hills.
fn contact(px:vec2i,r:vec3f,z:f32,rand:f32)->f32{
 if(z>134.||mode==0){return 1.;}
 let unit=2./(u.range.z*u.up.w);
 let radius=clamp(z*.055,.24,1.72);
 let radiusPix=clamp(radius/(unit*z),5.,73.);
 let count=select(12,22,mode==2);
 let angle=rand*.59;
 var dir=vec2f(cos(angle),sin(angle));
 let n=approxNormal(px,z,r);
 let v=safeUnit(-r);
 var occ=0.;
 for(var k=0;k<count;k++){
  let ratio=(f32(k)+.46)/f32(count);
  let off=round(dir*(1.75+radiusPix*ratio*ratio));
  let depth2=zpos(px+vec2i(off));
  let delta=r*(depth2-z)+unit*(off.x*u.right.xyz-off.y*u.up.xyz)*depth2;
  let length2=dot(delta,delta);
  let bias=max(.00076,z*unit*.23);
  let d=max(0.,dot(delta,n)-bias);
  let t=d*inverseSqrt(.00000001+length2);
  let range=sat(1.-length2/sq(radius));
  occ+=range*range*max(0.,t-.033);
  dir=vec2f(-.73736888*dir.x-.67549029*dir.y,.67549029*dir.x-.73736888*dir.y);
 }
 let amount=occ/f32(count);
 return max(.31,1.-amount*2.16*(1.-smoothstep(69.,134.,z)));
}
fn shafts(z:f32,r:vec3f,phase:f32)->vec3f{
 if(mode==0){return vec3f(0.);}
 let d=min(z,select(180.,98.,u.track.y>.5));
 let count=select(9,18,mode==2);var light=0.;
 let cosSun=sat(dot(u.sun.xyz,safeUnit(r)));
 for(var k=0;k<count;k++){
  let t=(f32(k)+phase)/f32(count);let pos=u.eye.xyz+r*d*t;
  light+=airVisibility(pos)*(.46+.76*t);
 }
 let desert=vec3f(1.,.52,.26)*(.0024+.083*pow(cosSun,14.))*min(d/82.,1.);
 let rain=vec3f(.849,1.087,.988)*(.037+.182*pow(cosSun,5.))*min(d/39.,1.5);
 return mix(desert,rain,u.track.y)*light/f32(count);
}
fn cameraTilt(uv:vec2f,z:f32,here:vec3f,rand:f32)->vec3f{
 if(mode==0){return here;}
 let view=u.pulse.w;
 if(view>.5){
  let a=u.riders[0];let center=vec3f(a.a.w,a.b.w+.96,a.c.w);
  var focus=distance(center,u.eye.xyz);
  if(view==2.){focus=1.654;}
  if(view==3.){focus=1.624;}
  if(view==6.){focus=1.396;}
  if(view==7.){focus=1.876;}
  if(view==8.){focus=2.226;}
  if(view==9.){focus=4.08;}
  if(view==10.||view==11.||view==12.){return here;}
  if(view==13.){focus=2.156;}
  if(view==14.){focus=2.102;}
  let blur=min(11.,abs(1.-focus/z)*max(3.,17.2/focus)*u.range.z/1080.);
  if(blur<.461){return here;}
  let count=select(7,18,mode==2);
  var result=here;var sum=1.;
  var dir=vec2f(cos(rand),sin(rand));
  for(var j=0;j<count;j++){
   let q=uv+dir*sqrt((f32(j)+.5)/f32(count))*blur/u.range.yz;
   let test=zpos(vec2i(q*u.range.yz));
   let w=select(1.,smoothstep(.85,1.,test/z),z>focus&&test<focus);
   result+=color(q)*w;sum+=w;
   dir=vec2f(-.73736888*dir.x-.67549029*dir.y,.67549029*dir.x-.73736888*dir.y);
  }
  return mix(here,result/sum,smoothstep(.46,1.72,blur));
 }
 let axis=uv-vec2f(.5,.462);
 let fast=smoothstep(18.,55.,u.pulse.x);
 let blur=(.019*fast+.013*sat(u.track.z))*(smoothstep(.177,.748,length(axis)))*(1.-smoothstep(19.,46.,z));
 if(blur<.00115){return here;}
 var total=here;
 for(var i=1;i<7;i++){total+=color(uv-axis*blur*(f32(i)/6.-.5));}
 return total/7.;
}
fn luminance(x:vec3f)->f32{return dot(x,vec3f(.2126,.7152,.0722));}
fn glow(uv:vec2f,phase:f32)->vec3f{
 if(mode==0){return vec3f(0.);}
 // Fixed offsets leave a second legible copy of bright signs on the wood.
 // Rotate the filter per pixel. Keep it still across consecutive frames.
 var b=vec3f(0.);var dir=vec2f(cos(6.283*phase),sin(6.283*phase));let loops=select(7,13,mode==2);
 for(var i=0;i<loops;i++){
  let r=(f32(i)+.35)/f32(loops);
  let x=color(uv+dir*(1.+r*r*19.)/u.range.yz);
  b+=min(vec3f(6.),x)*smoothstep(.65,1.766,luminance(x));
  dir=vec2f(-.73736888*dir.x-.67549029*dir.y,.67549029*dir.x-.73736888*dir.y);
 }
 return b*(mix(.092,.124,u.track.y)/f32(loops));
}
fn grade(c:vec3f)->vec3f{
 let y=luminance(c);
 let saturated=mix(vec3f(y),c,select(mix(1.094,1.058,u.track.y),.996,u.site.y>.5));
 let hue=mix(vec3f(.936,.982,1.156),vec3f(1.055,1.023,.926),smoothstep(.028,.543,y));
 let x=max(vec3f(.0),saturated*hue*(1.+u.track.y*.102)-(.0048+u.track.y*.008));
 let c1=mix(x*mix(vec3f(.965,.964,.995),vec3f(1.042,1.021,1.023),smoothstep(.032,.48,y)),x,u.track.y);
 let toned=(c1*(2.21*c1+.285))/(c1*(2.12*c1+.83)+.244);
 return min(mix(toned,1.-exp(-x),.247),vec3f(.997));
}
@fragment fn printImage(@builtin(position)p:vec4f)->@location(0)vec4f{
 let uv=p.xy/u.range.yz;
 let px=vec2i(p.xy);let z=zpos(px);let r=filmRay(uv);
 let noise=fract(52.982*fract(dot(p.xy,vec2f(.06711056,.00583715))));
 let ambient=contact(px,r,z,noise);
 let beam=select(shafts(z,r,noise),vec3f(0.),u.site.y>.5||u.site.w>.5);
 var x=select(cameraTilt(uv,z,color(uv),noise),color(uv),u.site.y>.5);
 x*=vec3f(ambient,ambient*.94+.06,ambient*.84+.16);
 x+=beam+glow(uv,noise);
 x*=mix(.848,1.015,u.track.y);
 let radial=uv-.5;
 x*=1.012-.831*sq(dot(radial,radial))-.189*dot(radial,radial);
 let linear=grade(x);
 let srgb=select(12.92*linear,1.055*pow(linear,vec3f(1./2.4))-.055,linear>vec3f(.0031308));
 return vec4f(clamp(srgb+.0037*(noise-.5),vec3f(0.),vec3f(1.)),1.);
}

@group(1) @binding(0) var closeShadow:texture_depth_2d;
@group(1) @binding(1) var parkShadow:texture_depth_2d;
@group(1) @binding(2) var sunSampler:sampler_comparison;
@group(1) @binding(3) var waterView:texture_2d<f32>;
@group(1) @binding(4) var wheelPrint:texture_2d<f32>;
const PI=3.14159265;
fn sunrise(d:vec3f)->vec3f{
 let sol=u.sun.xyz;
 if(u.site.w>.5){
  let gradient=smoothstep(.0,.51,d.y);
  let blue=mix(vec3f(.065,.113,.216),vec3f(.006,.015,.057),gradient);
  let st=d.xz/(.47+max(0.,d.y))*174.;
  let seed=hash(floor(st));
  let planet=length(fract(st)-.5+.52*(vec2f(fract(seed*117.),fract(seed*364.))-.5));
  let star=pow(seed,63.)*(1.-smoothstep(.012,.222,planet))*smoothstep(.05,.34,d.y);
  let moon=distance(sol,d);
  let pearl=vec3f(.684,.826,1.);
  let glow=exp(-moon*15.)*.358+(1.-smoothstep(.024,.026,moon))*4.81;
  let cloud=textureSampleLevel(mineral,repeatSampler,.031*d.xz/max(.03,d.y)+.091,1.).g;
  let shine=1.-sat(.89*u.weather.x+.52*u.weather.y+.67*u.track.y);
  return blue+pearl*(glow+3.21*star)*shine+.024*cloud;
 }
 let theta=atan2(d.x,-d.z)-atan2(sol.x,-sol.z);
 let az=atan2(sin(theta),cos(theta));
 let west=exp(-abs(az)*1.43);
 let e=d.y-.051*west;
 let a=.329+az/1.92+.081*smoothstep(.048,.688,-az)-.136*smoothstep(.642,1.492,az);
 let v=.278+(.114-e)/.617;
 let side=(fract((az-.712)/6.283185)*6.283185-.46)/4.39;
 let weight=smoothstep(.002,.087,a)*(1.-smoothstep(.88,.997,a));
 let l=textureSampleLevel(dawn,linearSampler,vec2f(side,clamp(.38-e*1.53,.0,.222)),0.).rgb;
 let r=textureSampleLevel(dawn,linearSampler,vec2f(a,clamp(v,.0,.216)),0.).rgb;
 var clouds=mix(l,r,weight);
 let blue=mix(vec3f(.099,.261,.578),vec3f(.058,.156,.432),smoothstep(.195,.83,e));
 let hot=mix(vec3f(1.212,.694,.502),vec3f(1.94,.763,.255),west);
 var sky=mix(hot,blue,smoothstep(.008,.226,d.y)*(.998-.344*west));
 let lift=sat(.5+clouds.r-.28*clouds.b);
 let mixin=smoothstep(.137,.242,e)*(1.-smoothstep(.247,.336,e));
 let h=max(.028,d.y+.113);let uv=d.xz*vec2f(.069,.122)/h;
 let air=textureSampleLevel(mineral,repeatSampler,uv*.566,2.).r;
 let lace=textureSampleLevel(mineral,repeatSampler,uv*1.27+.241*air,1.).g;
 let trace=textureSampleLevel(mineral,repeatSampler,uv*2.41+.011*lace,1.).r;
 let clouds2=smoothstep(.557,.679,.566*air+.251*lace+.137*trace);
 let sunlit=mix(vec3f(.868,.693,.611),vec3f(1.69,1.214,.814),west+.26*trace);
 sky=mix(sky,clouds*vec3f(1.2,1.09,1.1),mixin*(.145+.998*lift)*smoothstep(.01,.058,mix(.38-e*1.53,v,weight)));
 sky=mix(sky,sunlit,smoothstep(.061,.283,e)*clouds2*.016);
 let dist=length(d-sol);
 sky+=vec3f(2.8,1.12,.33)*exp(-dist*6.3)+vec3f(6.8,3.27,1.3)*exp(-dist*37.)+vec3f(28.,19.,11.)*(1.-smoothstep(.013,.015,dist));
 let warm=mix(sky,vec3f(.47,.671,.83)+vec3f(.41,.443,.49)*sat(d.y)+vec3f(.48,.46,.399)*exp(-dist*2.),u.track.y);
 let thick=select(.0,.58,u.weather.z>=9.&&u.weather.z<=11.);
 let cover=max(thick,max(u.weather.x*.77,u.weather.y*.88));
 let mist=mix(vec3f(.554,.677,.81),vec3f(1.08,1.267,1.41),sat(d.y+.42*clouds2));
 return mix(warm,mist,cover);
}
fn sweep(uv:vec2f)->vec3f{
 let h=smoothstep(.13,.86,uv.y);
 let d=length((uv-vec2f(.535,.53))*vec2f(1.17,.88));
 return mix(vec3f(.402,.371,.314),vec3f(.917,.837,.718),h)*(.71+.53*exp(-d*d*3.7));
}
@fragment fn clouds(@builtin(position) pos:vec4f)->@location(0) vec4f{
 if(u.site.y>.5){return vec4f(sweep(pos.xy/u.range.yz),1.);}
 let d=normalize(filmRay(pos.xy/u.range.yz));return vec4f(sunrise(d),1.);
}
fn triplanar(map:texture_2d<f32>,p:vec3f,n:vec3f)->vec4f{
 let w=n*n;let axis=w*w/max(.001,dot(w,w));
 return textureSample(map,repeatSampler,p.zy+vec2f(.131,.4))*axis.x+textureSample(map,repeatSampler,p.xz+vec2f(.424,.03))*axis.y+textureSample(map,repeatSampler,p.xy)*axis.z;
}
fn relief(p:vec3f,n:vec3f,h:f32,s:f32)->vec3f{
 let a=dpdx(p);let b=dpdy(p);
 let x=cross(b,n);let y=cross(n,a);let area=dot(a,x);
 let slope=(dpdx(h)*x+dpdy(h)*y)*sign(area)/max(.000000001,abs(area));
 return safeUnit(n-s*slope*inverseSqrt(1.+dot(slope,slope)*1.37));
}
fn mineralSlope(p:vec3f,n:vec3f)->vec3f {
 let w=n*n;let axis=w*w/max(.001,dot(w,w));
 let a=textureSample(slopeMap,repeatSampler,p.zy+vec2f(.131,.4)).rg-.501961;
 let b=textureSample(slopeMap,repeatSampler,p.xz+vec2f(.424,.03)).rg-.501961;
 let c=textureSample(slopeMap,repeatSampler,p.xy).rg-.501961;
 return vec3f(.0,a.y,a.x)*axis.x+vec3f(b.x,.0,b.y)*axis.y+vec3f(c,.0)*axis.z;
}
fn inclined(n:vec3f,s:vec3f)->vec3f{
 let slope=s-n*dot(n,s);
 return normalize(n-slope*inverseSqrt(1.+dot(slope,slope)));
}
fn outward(i:Out,v:vec3f,m:f32)->vec3f{
 var n=safeUnit(i.n);
 var face=safeUnit(cross(dpdy(i.world),dpdx(i.world)));
 face*=sign(dot(face,v));
 if(dot(n,face)<0.){n=-n;}
 return safeUnit(mix(n,face,m));
}
struct Light {bounce:vec3f,sky:f32,ao:f32,direct:f32};
fn probe(p:vec3f)->Light{
 // The baked probe belongs to the original loop or the Skull Rock inset.
 // Undo the driver's floating origin for the former. The latter is local.
 let home=p.xz+select(u.art.xz,vec2f(0.),u.art.w>.5);
 let uv=(home-u.rect.xy)/u.rect.z;
 let fade=smoothstep(.0,.04,min(min(uv.x,uv.y),min(1.-uv.x,1.-uv.y)));
 let q=clamp(uv,vec2f(.004),vec2f(.996))*.5;
 let lod=clamp(log2(max(.9,length(fwidth(p))*1.34)),0.,5.);
 let floorLayer=textureSampleLevel(field,linearSampler,q,lod);
 let cap=textureSampleLevel(field,linearSampler,q+vec2f(.5,0.),lod);
 let extra=textureSampleLevel(field,linearSampler,q+vec2f(0.,.5),lod);
 let bottom=extra.x*u.range.x+u.rect.w;let top=extra.y*u.range.x+u.rect.w;
 let factor=smoothstep(.08,.92,(p.y-bottom+.17)/max(.70,top-bottom));
 let light=mix(floorLayer,cap,factor);
 var a:Light;
 a.bounce=light.rgb*light.rgb*vec3f(.757576,.571429,.454545)*fade;
 a.sky=mix(1.,light.a,fade);
 a.ao=mix(1.,extra.b,fade*(1.-smoothstep(.81,5.,p.y-bottom)));
 a.direct=mix(.68,extra.a,fade);
 if(u.site.y>.5){a.bounce=vec3f(.136,.127,.114);a.sky=1.;a.ao=1.;a.direct=1.;}
 return a;
}
fn filterSun(t:texture_depth_2d,p:vec3f,scale:f32,rot:vec2f)->f32{
 let a=p.xy*vec2f(.5,-.5)+.5;let b=rot*scale;let c=vec2f(-b.y,b.x);
 let d=p.z;
 var k=textureSampleCompareLevel(t,sunSampler,a,d);
 if(u.budget.z<.5){return k;}
 k+=textureSampleCompareLevel(t,sunSampler,a+b,d)+textureSampleCompareLevel(t,sunSampler,a-b,d);
 k+=textureSampleCompareLevel(t,sunSampler,a+c,d)+textureSampleCompareLevel(t,sunSampler,a-c,d);
 if(u.budget.z>1.5){
  k+=textureSampleCompareLevel(t,sunSampler,a+b+c,d)+textureSampleCompareLevel(t,sunSampler,a-b-c,d);
  k+=textureSampleCompareLevel(t,sunSampler,a+c-b,d)+textureSampleCompareLevel(t,sunSampler,a-c+b,d);
  return k/9.;
 }
 return k*.2;
}
fn seeSun(pos:vec3f,n:vec3f)->f32{
 let side=sat(dot(n,u.sun.xyz));let slope=.238+(1.-side)*.98;
 let close=solar(pos+(n*slope+u.sun.xyz*.66)*u.fine.w*u.budget.x*2.,u.fine);
 let f=max(abs(close.x),abs(close.y));
 let r=vec2f(.861,.436);
 var vis=1.;
 if(f<1.){vis=filterSun(closeShadow,close,u.budget.x*.838,r);}
 if(f>.82){
  let farMap=solar(pos+(n*slope+u.sun.xyz*.63)*u.coarse.w*u.budget.y*2.,u.coarse);
  var val=1.;
  if(max(abs(farMap.x),abs(farMap.y))<.998){val=filterSun(parkShadow,farMap,u.budget.y*.662,r);}
  vis=mix(vis,val,smoothstep(.82,1.,f));
 }
 return vis;
}
fn spec(n:vec3f,v:vec3f,l:vec3f,rough:f32,f0:vec3f)->vec3f{
 let h=safeUnit(l+v);
 let nl=sat(dot(n,l));let nv=max(.055,dot(n,v));
 let vh=max(.001,sat(dot(v,h)));let nh=sat(dot(n,h));
 let a=sq(max(.14,rough));let a2=a*a;
 let d=a2/(PI*sq(1.+nh*nh*(a2-1.)));
 let v1=nl*sqrt(nv*nv*(1.-a2)+a2);
 let v2=nv*sqrt(nl*nl*(1.-a2)+a2);
 let masking=.5/max(.001,v1+v2);
 return min(vec3f(11.),(f0+(1.-f0)*pow(1.-vh,5.))*d*masking*nl);
}
fn irradiance(p:vec3f,n:vec3f,mat:vec3f,vis:f32,light:Light,occlusion:f32)->vec3f{
 let hemi=.14+.86*sat(n.y*.5+.5);
 let ox=mix(.55,1.,light.ao);
 let fill=mix(vec3f(.237,.281,.452),vec3f(.536,.672,.76),u.track.y);
 let direct=mix(vec3f(2.816,1.896,1.188),vec3f(.337,.391,.406),u.track.y)*sat(dot(u.sun.xyz,n))*vis;
 let back=light.bounce*(1.05-.49*n.y)*mix(vec3f(.929,.937,.977),vec3f(1.),u.track.y);
 let ambient=hemi*fill*mix(.29,1.,light.sky)+back+mix(vec3f(.057,.033,.021),vec3f(.049,.095,.106),u.track.y);
 if(u.site.y>.5){
  let left=normalize(vec3f(-.71,.51,.56));
  let sky=vec3f(.515,.572,.648)*(.45+.55*hemi);
  let key=vec3f(1.63,1.472,1.29)*vis*sat(dot(u.sun.xyz,n));
  let rim=vec3f(1.13,.92,.756)*sat(dot(n,left));
  return mat*(sky+key+rim+vec3f(.169,.154,.141))*occlusion;
 }
 return mat*(ambient*ox+direct)*occlusion;
}
fn pigment(rgb:vec3f)->vec3f{return pow(max(rgb,vec3f(0.)),vec3f(2.18));}
fn env(n:vec3f,v:vec3f,bounce:vec3f)->vec3f{
 let r=reflect(-v,n);let sky=smoothstep(-.081,.14,r.y);
 let over=mix(vec3f(.53,.66,.98),vec3f(.893,1.22,1.32),u.track.y);
 let card=vec3f(.774,.66,.463)*smoothstep(.78,.978,dot(r,vec3f(-.51,.72,.47)));
 return mix(bounce+vec3f(.124,.089,.072),over+card,sky);
}
@fragment fn ridge(i:Out)->@location(0) vec4f {
 if(u.site.x!=0.&&u.site.x!=3.){
  let sn=i.extra.x;let x=i.local.x;let y=i.local.y;
  let detail=1.-smoothstep(.048,.118,fwidth(y));
  let crown=fract(y*6.78+sn+.49*x);
  let width=abs(x+.011*detail*sin(y*44.+sn*6.28));
  let border=(.86+.42*(.5-crown)*detail)*.239*(1.015-y);
  if(width>border){discard;}
  let pine=mix(vec3f(.009,.034,.041),vec3f(.094,.188,.068),sn);
  let edge=sat(.68*y+2.6*x*dot(u.right.xyz,u.sun.xyz));
  let snowy=mix(pine,vec3f(.65,.78,.96),.86*u.weather.y*smoothstep(-.14,1.13,y));
  let blade=snowy*(.40+.99*edge)*(.37+.91*i.extra.g)*(1.-.22*u.weather.x);
  return vec4f(haze(i.world,blade*(1.+detail*(.41*(crown-.5)+.18*sin(74.*x+sn*5.2)))),1.);
 }
 let d=distance(i.world,u.eye.xyz)/u.weather.w;
 let p=i.world/u.weather.w;let m=textureSample(mineral,repeatSampler,p.xz*.0019).r;
 let reliefMix=smoothstep(.34,.74,i.uv.y);
 let terrain=mix(vec3f(.19,.105,.113),vec3f(.84,.487,.252),i.uv.x)*(.684+.46*i.uv.y+.19*m);
 let air=horizonColor(normalize(i.world-u.eye.xyz));
 var distant=mix(vec3f(.116,.093,.192),vec3f(.532,.272,.219),sat(.1+.521*i.uv.x+.292*reliefMix+.118*m));
 distant=mix(distant,vec3f(.349,.254,.489),.239+.44*smoothstep(3200.,31200.,d));
 let local=mix(terrain,air*.903,min(.82,1.-exp(-.00116*d)));
 return vec4f(mix(local,distant,smoothstep(1110.,4275.,d)),1.);
}
fn rock(i:Out,view:vec3f,n0:vec3f,light:Light)->vec3f{
 let p=i.world/u.weather.w;let tag=i.extra;
 let m=triplanar(mineral,p*.013,n0);
 let a=triplanar(mineral,p*.099+.043*m.r,n0);
 let b=triplanar(mineral,p*.457+vec3f(.017,.37,.12),n0);
 let c=triplanar(mineral,p*1.128+.052*b.r,n0);
 let washed=textureSample(mineral,repeatSampler,vec2f(p.x*.94+p.z*.7,p.y)*vec2f(.17,.024)+b.r*.014);
 let panel=triplanar(mineral,p*.219+vec3f(.763,.11,.75),n0);
 let f=vec3f(cos(tag.y*6.28),select(2.85,.18,tag.z>.5),sin(tag.y*6.28));
 let cut=dot(i.local,normalize(f))-tag.z+.43+.113*(m.r-.5)+.046*(a.r-.5)+.041*(b.g-.5);
 let joint=(1.-smoothstep(.003,.013,abs(cut)))*smoothstep(.14,.43,tag.y)*(1.-smoothstep(.4,.83,i.local.y+.18*(a.g-.5)));
 let edge=(1.-smoothstep(.006,.051,abs(cut+.025)))*smoothstep(.36,.61,tag.y);
 let varnish=(1.-smoothstep(.28,.535,washed.g))*(1.-smoothstep(.07,.68,abs(n0.y)));
 let cleft=1.-smoothstep(.18,.41,a.r);
 var tint=mix(vec3f(.459,.313,.237),vec3f(.959,.856,.714),sat(tag.r));
 tint=mix(tint,vec3f(.933,.788,.606),.26*smoothstep(.06,.75,n0.y));
 tint=mix(tint,tint*vec3f(.625,.482,.44),varnish*.377+.197*cleft);
 let weather=.194*(m.r-.5)+.694*(a.g-.49)+.507*(b.g-.49)+.318*(c.g-.49)+.494*(panel.g-.491)+.063*(washed.r-.50);
 let mineralVein=smoothstep(.609,.828,c.g+.063*a.r);
 let seams=smoothstep(.0,.95,i.uv.x);
 let patina=smoothstep(.25,.77,.669*m.g+.331*a.r)*sat(.72-n0.y);
 tint=mix(tint,tint*vec3f(.757,.59,.533),patina*.52);
 let mat=pigment(tint)*max(.16,.994+weather*2.26-.734*joint+.221*edge-.329*cleft)*(1.-.438*seams);
 let crevice=smoothstep(-.97,.48,i.local.y+.23*n0.y+.16*(m.r-.5));
 let height=.125*a.r+.025*b.r+.005*c.g+.012*washed.r-.033*joint+.008*edge+.047*panel.r;
 let slope=1.46*mineralSlope(p*.099+.043*m.r,n0)+1.52*mineralSlope(p*.457+vec3f(.017,.37,.12),n0);
 let n=inclined(relief(p,n0,height,.379),slope);
 let vis=seeSun(i.world,n0);
 let shelter=mix(.257,1.056,smoothstep(.09,.849,.716*i.open.x+.284*i.open.y));
 let ao=mix(.64,1.04,crevice)*mix(.77,1.,light.ao)*shelter;
 var col=irradiance(i.world,n,mat,vis,light,ao);
 col*=mix(vec3f(.981,.973,1.043),vec3f(.967,.926,.927),smoothstep(.0,.44,vis*dot(n,u.sun.xyz)));
 col+=.041*mat*vec3f(.65,.943,1.57)*(1.-vis)*shelter;
 col+=mat*vec3f(.248,.102,.041)*sat(i.open.x-i.open.y);
 col+=spec(n,view,u.sun.xyz,.81-.33*mineralVein,vec3f(.029))*vis*vec3f(3.2,2.44,1.55);
 return col;
}
fn hillside(i:Out,view:vec3f,n0:vec3f,light:Light)->vec3f{
 let p=i.world/u.weather.w;
 let wash=textureSample(mineral,repeatSampler,p.xz*.0068);
 let bank=triplanar(mineral,p*vec3f(.113,.083,.113)+.064*wash.r,n0);
 let fines=triplanar(mineral,p*.447,n0);
 let cut=smoothstep(.34,.82,n0.y+.19*(bank.r-.5));
 let r=i.ink;
 let green=smoothstep(.085,.681,r.g+.182*(bank.g-.5))*r.a;
 let groundColor=mix(vec3f(.68,.455,.329),vec3f(.993,.827,.673),sat(.15+.83*smoothstep(.13,.78,r.r)+.76*(wash.r-.5)));
 let stone=mix(vec3f(.513,.387,.331),vec3f(.943,.732,.557),sat(.69+wash.g-.5));
 let mat=mix(stone,mix(groundColor,vec3f(.362,.313,.119),green*.86),cut);
 let vegetation=smoothstep(.18,.49,r.r+.33*(wash.r-.5)+.218*(bank.g-.5));
 let duff=mix(vec3f(.338,.235,.142),vec3f(.346,.427,.137),vegetation);
 let rainforest=mix(vec3f(.272,.288,.256),duff,cut);
 var color=pigment(mix(mat*vec3f(.994,.954,.954),rainforest,u.track.y))*max(.29,.971+mix(1.91,.85,u.track.y)*(bank.g-.49)+mix(1.36,.53,u.track.y)*(fines.g-.49)+mix(.68,.35,u.track.y)*(fines.a-.425));
 if(u.site.x!=0.&&u.site.x!=3.){
  let fieldValue=sat(.38*wash.r+.49*bank.g+.2*fines.r);
  color=landscape(p,n0,r,fieldValue,wash.r,bank.g,fines.a);
 }
 var road=0.;var water=0.;var occlusion=1.;
 let wet=u.weather.x;
 color*=1.-.248*wet;
 if(u.site.z>.5){
  let uv=(p.xz-u.trail.xy)/u.trail.z;
  let fieldValue=textureSample(fieldWay,linearSampler,uv)*select(.0,1.,all(uv>=vec2f(0.))&&all(uv<=vec2f(1.)));
  let path=pathColor(color,p,fieldValue,wet);
  road=path.a;water=fieldValue.b;
  let uvMark=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
  let seen=1.-smoothstep(.387,.496,max(abs(uvMark.x-.5),abs(uvMark.y-.5)));
  let print=textureSampleLevel(wheelPrint,linearSampler,uvMark,0.).rgb*seen;
  color=path.rgb*(1.-select(.189,.414,u.site.z>.5)*print.r-.239*print.b+.094*print.g);
  occlusion=wheelShadows(i.world).x;
 }
 let ice=u.weather.y*smoothstep(.24,.87,n0.y+.33*(bank.g-.48));
 color=mix(color,vec3f(.82,.897,.972)*(.89+.26*fines.g),ice*(.94-.24*road));
 let chisel=triplanar(mineral,p*vec3f(.037,.096,.037)+wash.r*.035,n0);
 let exfoliation=1.-smoothstep(.48,.833,n0.y);
 let h=mix(.149*bank.r+.031*fines.r+.206*chisel.g,.032*fines.b+.066*bank.r,cut);
 let n=inclined(relief(p,n0,h,.315),1.45*mineralSlope(p*vec3f(.113,.083,.113)+.064*wash.r,n0)+1.14*mineralSlope(p*.447,n0));
 let sun=seeSun(i.world,n0);
 let local=.57*i.open.x+.43*i.open.y;
 let shade=mix(.55+.45*r.b,.823+.36*r.g,u.track.y)*(.468+.602*local);
 // Broad erosion channels follow gravity. Avoid chalky orange faces on near-vertical granite.
 let flute=triplanar(mineral,p*vec3f(.067,.031,.067)+.014*bank.r,n0);
 let crust=sat(.482+1.491*(chisel.g-.5)+.673*(bank.r-.479)+2.071*(flute.r-.515));
 let scab=smoothstep(.46,.728,flute.r+.495*(fines.g-.5));
 let escarpment=exfoliation*(1.-u.track.y)*select(.52,1.,u.site.x==0.||u.site.x==3.);
 let fluted=relief(p,n0,.893*flute.r+.397*chisel.r,.862);
 let eroded=normalize(mix(mix(n,fluted,escarpment*.69),n0,.85*road));
 let paint=mix(vec3f(1.),mix(vec3f(.423,.543,.627),vec3f(1.558,1.782,2.18),crust),escarpment*.814);
 var c=irradiance(i.world,eroded,color*paint,sun,light,shade*(1.+escarpment*(.162*scab-.052)));
 c+=u.track.y*(.124*color+.014*pow(1.-sat(dot(view,n)),3.));
 if(wet>.0){
  let damp=smoothstep(.41,.64,.29*wash.g+.74*bank.r+.29*road-.062)*wet;
  let ripple=puddleRain(p.xz);
  let specN=normalize(mix(eroded,n0,damp*.74)+vec3f(ripple.x,0.,ripple.y)*.062);
  let glance=pow(1.-sat(dot(view,specN)),3.);
  c+=damp*(.052+.27*glance)*mix(vec3f(.038,.073,.064),vec3f(.449,.714,.821),light.sky);
  c+=spec(specN,view,u.sun.xyz,.39-.16*damp,vec3f(.033))*sun*1.97*wet;
 }
 if(water>.015){
  let band=smoothstep(.035,.53,water+.12*(fines.g-.5));
  let river=waterways(p,n0,view,water,sun,light.sky,false);
  c=mix(c*(1.-.31*band),river,smoothstep(.886,.999,n0.y)*band);
 }
 return c*occlusion;
}
fn wheelShadows(p:vec3f)->vec3f{
 var shade=1.;var wake=0.;var glow=0.;
 for(var j=0u;j<12u;j++){
  let rider=u.riders[j];
  let local=p-vec3f(rider.a.w,rider.b.w,rider.c.w);
  if(rider.state.x<.5||dot(local,local)>54.){continue;}
  let x=vec3f(rider.a.x,rider.b.x,rider.c.x);let z=vec3f(rider.a.z,rider.b.z,rider.c.z);
  let inv=1./max(.000001,dot(x,x));
  let q=vec2f(dot(local,x),dot(local,z))*inv;
  // Rear left, rear right, front left, front right. The contact travels
  // with the hub. The chassis still casts broad, soft ambient occlusion.
  let pick=j*4u+select(0u,1u,q.x>.0)+select(2u,0u,q.y>.0);
  let wheel=u.support[pick];
  let d=q-wheel.xz;
  let dx=dot(local,vec3f(rider.a.y,rider.b.y,rider.c.y))*inv;
  let altitude=abs(dx-wheel.y);
  let free=1.-smoothstep(.129,.684,altitude);
  let breadth=max(.042,wheel.w);
  let contact=exp(-sq(d.x/(.034+1.09*breadth))-sq(d.y/(.084+.26*breadth)));
  let rim=exp(-sq(d.x/(.174+1.15*breadth))-sq(d.y/.249));
  let footprint=sq(q.x/.847)+sq(q.y/1.29);
  let rooted=1.-smoothstep(.158,.899,abs(dx));
  shade*=1.-rooted*(.699*exp(-footprint*1.16)+.149*exp(-footprint*.57));
  shade*=1.-free*(.531*rim+.422*contact*(1.-smoothstep(.034,.194,altitude)));
  let plume=1.-smoothstep(.47*breadth,breadth+.074+.046*max(0.,q.y),abs(d.x));
  wake=max(wake,plume*free*smoothstep(.26,.88,q.y)*(1.-smoothstep(1.,7.,q.y)));
  // Reflect the two stop lights on this patch of ground. Keep the
  // footprint centered on the axle, even in reverse and split screen.
  let stop=smoothstep(.04,.89,u.stop[j>>2u][j&3u]);
  if((stop>.002||u.site.w>.5)&&q.y>.984){
   // Mirror the lamp across the local ground plane, then intersect the
   // segment to this camera with the plane. Turning to look across a
   // wet road moves the reflection away from the tail of the kart.
   let eye=u.eye.xyz-p;
   let high=max(.001,dot(eye,vec3f(rider.a.y,rider.b.y,rider.c.y))*inv);
   let shift=(.417-dx)/high;
   let reflected=q-vec2f(dot(eye,x),dot(eye,z))*inv*shift;
   let spread=.126+.047*max(.0,q.y-1.);
   let glint=sq((abs(reflected.x)-.33)/spread)+sq((reflected.y-1.158)/.52);
   let pool=sq((abs(q.x)-.33)/.394)+sq((q.y-1.33)/.624);
   let glowMask=rooted*smoothstep(.99,1.34,q.y)*(1.-smoothstep(.25,.677,abs(dx)));
   glow+=glowMask*(.19*exp(-pool)+1.16*exp(-glint))*(.032*u.site.w+.86*stop);
  }
 }
 return vec3f(shade,wake,glow);
}
fn returnLight(strength:f32,wet:f32)->vec3f{
 return vec3f(1.,.063,.028)*strength*(.043+.141*u.site.w+.694*wet);
}
fn puddleRain(p:vec2f)->vec2f{
 let x=p*1.683;
 let offset=fract(x)-.5;let r=hash(floor(x));let s=fract(r*18.78+u.track.x*1.74);
 let d=offset+.34*(vec2f(r,fract(r*63.414))-.5);
 let l=length(d);
 return d*sin(l*67.-s*13.)*(1.-smoothstep(.02,.157,abs(l-s*.293)))*(1.-s);
}
fn dirt(i:Out,v:vec3f,normal:vec3f,light:Light)->vec3f{
 let p=i.world;let q=i.uv;let m=textureSample(mineral,repeatSampler,p.xz*.037);
 let dust=textureSample(mineral,repeatSampler,p.xz*.238+.033*m.r);
 let chip=textureSample(mineral,repeatSampler,p.xz*.947);
 let rut=textureSample(mineral,repeatSampler,q*vec2f(.256,.0371));
 let grains=textureSample(mineral,repeatSampler,q*vec2f(1.11,.046));
 let d=abs(q.x);let angle=q.y*6.283185/u.budget.w;
 let drift=q.x+.21*sin(17.*angle)+.13*sin(33.*angle)+.049*(m.r-.5);
 let wheel=abs(abs(abs(drift)-1.84)-.74)+.069*(dust.r-.5);
 let t=1.-smoothstep(.041,.381,wheel);
 let rim=1.-smoothstep(.0,.079,abs(wheel-.221));
 let border=d+.64*(dust.g-.5)+.86*(m.g-.5);
 let shoulder=smoothstep(3.93,6.21,border);
 let polish=t*.75+.25*(1.-shoulder);
 let contact=wheelShadows(p);
 let uvMark=(p.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let seen=1.-smoothstep(.388,.496,max(abs(uvMark.x-.5),abs(uvMark.y-.5)));
 let print=textureSampleLevel(wheelPrint,linearSampler,uvMark,0.).rgb*seen;
 let crush=print.r*(.87+.31*dust.g);
 let surface=1.04+.643*(m.g-.5)+1.068*(dust.a-.444)+.432*(chip.a-.421)+.42*(rut.r-.49)+.29*(grains.g-.52);
 let sun=seeSun(p,normal);
 var albedo=mix(vec3f(.457,.284,.174),vec3f(.601,.415,.27),shoulder);
 albedo=mix(albedo,vec3f(.211,.146,.092),u.track.y);
 albedo*=max(.22,surface*(1.-.236*t+.099*rim-.078*shoulder));
 // Wind-scoured shoulder, patches of pressed ochre and two pale traveled lanes.
 let chalk=textureSample(mineral,repeatSampler,q*vec2f(.032,.021));
 let wash=textureSample(mineral,repeatSampler,p.xz*.116+vec2f(.513,.02)+.077*chalk.g);
 let powder=textureSample(mineral,repeatSampler,q*vec2f(.17,.108)+.027*dust.r);
 let flake=textureSample(mineral,repeatSampler,q*vec2f(.493,.283)+vec2f(.741,.175));
 let dune=.749*(wash.g-.488)+.867*(powder.g-.487)+.429*(chalk.r-.527)+.437*(flake.a-.441);
 let pressed=.237*(1.-smoothstep(.0,.92,abs(wheel-.026)))+.157*t;
 let scree=smoothstep(.05,.57,.036+.472*shoulder+.83*(wash.a-.474)+.64*(powder.a-.46));
 let pavement=vec3f(.635,.406,.272)+.153*vec3f(1.1,.964,.768)*scree;
 let wind=pavement*clamp(1.078+1.26*dune+.468*(dust.a-.421)+.398*(grains.g-.477)-pressed+.062*rim-.16*shoulder,.287,1.67);
 albedo=mix(wind,albedo,u.track.y);
 let bevel=.17*smoothstep(4.4,5.989,border);
 albedo*=(1.-bevel)*(1.-(select(.078,.257,u.site.z>.5)+.071*u.track.y)*crush-.244*print.b+.036*print.g);
 if(u.site.x==5.){albedo=mix(albedo,vec3f(.819,.732,.647)*surface,.93);}
 if(u.site.x==12.){albedo=mix(albedo,vec3f(.132,.105,.09)*surface,.89);}
 albedo=mix(albedo,vec3f(.751,.802,.858)*(.97+.11*surface-.245*t-.306*crush-.197*print.b+.131*print.g),u.weather.y*.94);
 let gate=select(q.y,q.y-u.budget.w,q.y>.5*u.budget.w);
 let mark=abs(gate);
 if(mark<.887&&d<5.18){
  let tile=smoothstep(-.08,.08,sin(q.x*7.36)*sin(gate*7.36));
  if(mark<.651){albedo=mix(albedo,mix(vec3f(.017,.023,.027),vec3f(.968,.872,.683),tile),.87);}
  if(abs(mark-.74)<.063){albedo=mix(albedo,vec3f(.937,.453,.073),.873);}
 }
 let box=vec2f(abs(d-1.9),fract((gate+4.2+1.7)/3.4)*3.4-1.7);
 if(gate< -2.86&&gate> -22.6&&abs(box.y)<=1.33&&box.x<1.19&&box.y> -1.26&&min(abs(box.x-1.154),abs(box.y-1.3))<.053){
  albedo=mix(albedo,vec3f(.89,.811,.651),.884);
 }
 let pool=smoothstep(.36,.59,.486+.055*t+.06*shoulder+1.087*(m.r-.5)+.513*(rut.r-.5)+.46*(dust.r-.51)-.38*(dust.b-.34));
 let wet=u.weather.x*(.078+.871*pool)*max(.11,1.-.31*contact.y-.442*crush+.132*print.g);
 let h=(.00074*print.g-.00047*crush+dust.b*.017+chip.g*.00196+rut.r*.0047+rim*.0023)*(1.25-.61*polish)*(1.-.978*wet);
 let grit=textureSample(slopeMap,repeatSampler,p.xz*.238+.033*m.r).ba-.501961;
 let sand=textureSample(slopeMap,repeatSampler,p.xz*.947).rg-.501961;
 let gritSlope=(grit*.83+.79*sand)*mix(1.37,1.,u.track.y)*(1.19-.61*polish)*(1.-.94*wet);
 var n=inclined(relief(p,normal,h,.133),vec3f(gritSlope.x,.0,gritSlope.y));
 let occlusion=mix(.84,1.,light.ao);
 var color=irradiance(p,n,albedo*(1.-wet*.57),sun,light,occlusion);
 color+=spec(n,v,u.sun.xyz,.734-.431*wet,vec3f(.023))*sun*(1.-.79*u.track.y)*vec3f(3.5,2.75,2.25);
 if(u.weather.x>.1){
  let ripple=puddleRain(p.xz)+.11*vec2f(grit)*print.g;
  let r=reflect(-v,normalize(mix(n,normal,.83*wet)+vec3f(ripple.x,.0,ripple.y)*.23));
  let opening=probe(p+r*11.).sky;
  let cover=cloudNoise(r.xz*9.+p.xz*.19);
  var forest=mix(vec3f(.046,.068,.037),vec3f(.532,.827,.921),sat(.097+.75*opening+.83*cover*cover));
  if(u.spare.y>.1){
   let flat=p-u.spare.xyz*(dot(p,u.spare.xyz)-u.spare.w);
   let xy=toScreen(flat);
   let duv=vec2f(chip.r-.5,dust.r-.52)*(.012-.008*wet)+ripple*.123+vec2f(rut.r-.5,dust.g-.5)*(.047-.024*wet);
   let uv=xy.xy/xy.w*vec2f(.5,-.5)+.5+duv;
   let radius=(.545+3.887*(1.-wet))/u.range.yz;
   var mirror=textureSampleLevel(waterView,linearSampler,uv,.0).rgb*3.;
   mirror+=textureSampleLevel(waterView,linearSampler,uv+radius,.0).rgb+textureSampleLevel(waterView,linearSampler,uv-radius,.0).rgb;
   mirror+=textureSampleLevel(waterView,linearSampler,uv+vec2f(radius.x,-radius.y),.0).rgb+textureSampleLevel(waterView,linearSampler,uv+vec2f(-radius.x,radius.y),.0).rgb;
   forest=mix(forest,mirror/7.,.943-.379*contact.y);
  }
  let fresnel=.128+.72*pow(1.-sat(dot(v,normal)),3.);
  color+=forest*fresnel*(.114+.936*wet)+vec3f(.621,.743,.793)*dot(ripple,ripple)*2.37;
 }
 let shadow=mix(vec3f(1.048,1.02,1.012),vec3f(1.05,1.036,.996),sun);
 return color*contact.x*mix(shadow,vec3f(1.),u.track.y)+returnLight(contact.z,wet*clamp(.73+2.637*(chip.g-.428)+.98*(dust.g-.515),.17,1.38));
}
fn studioFloor(i:Out)->vec3f{
 let xy=i.world.xz;
 let d=length(xy);
 let backdrop=sweep(i.position.xy/u.range.yz);
 if(d>5.){return backdrop;}
 let sh=solar(i.world+vec3f(0,.003,0),u.fine);
 let uv=sh.xy*vec2f(.5,-.5)+.5;
 var shadow=0.;
 for(var j=0;j<24;j++){
  let t=f32(j)+.5;
  let dir=vec2f(sin(2.39996*t),cos(2.39996*t))*sqrt(t/24.);
  let r=(.004+.016*smoothstep(.35,1.75,d));
  shadow+=textureSampleCompareLevel(closeShadow,sunSampler,uv+dir*r,sh.z-.000006);
 }
 let body=wheelShadows(i.world).x;
 let contact=exp(-sq(xy.x/1.21)-sq(xy.y/1.67));
 let ground=backdrop*(1.066-.18*contact);
 let ink=ground*mix(vec3f(.56,.55,.59),vec3f(1.),shadow/24.)*(.22+.78*body);
 return mix(ink,backdrop,smoothstep(1.68,4.33,d));
}
@fragment fn ground(i:Out)->@location(0) vec4f {
 if(u.site.y>.5){return vec4f(studioFloor(i),1.);}
 if(u.region.w>.5&&i.kind==1u){
  let home=(i.world.xz/u.weather.w-u.trail.xy)/u.trail.z;
  if(any(home<vec2f(0.))||any(home>vec2f(1.))){discard;}
 }
 let v=normalize(u.eye.xyz-i.world);let n=outward(i,v,select(.181,.05,i.kind==3u));let light=probe(i.world);
 var l=vec3f(.0);
 if(i.kind==1u){l=hillside(i,v,n,light);}
 else if(i.kind==2u){
  l=rock(i,v,n,light);
  if(u.site.x!=0.&&u.site.x!=3.){
   let lean=select(vec3f(.783,.78,.733),i.ink.rgb,dot(i.ink.rgb,vec3f(.333))<.95);
   l*=mix(vec3f(1.),vec3f(.688,.937,1.21)*(.56+.62*lean),.883);
  }
  l=mix(l,vec3f(.662,.735,.847)*(.274+.926*seeSun(i.world,n)),u.weather.y*smoothstep(.46,.89,n.y));
 }
 else if(i.kind==11u){l=waterways(i.world,n,v,.82,seeSun(i.world,n),light.sky,u.site.x==8.);}
 else{l=dirt(i,v,n,light);}
 return vec4f(haze(i.world,l),1.);
}
@fragment fn grove(i:Out)->@location(0) vec4f{
 let k=i.kind;let p=i.world;let v=safeUnit(u.eye.xyz-p);let distanceToEye=length(u.eye.xyz-p);
 let a=i.ink.a;var base=i.ink.rgb;var leaves=0.;var wood=0.;
 var n=outward(i,v,.221);let orig=n;let close=1.-smoothstep(23.,98.,distanceToEye);
 var h=0.;let grain=textureSample(mineral,repeatSampler,(i.local.xz+i.local.y*vec2f(.17,.089))*.397);
 let moss=textureSample(mineral,repeatSampler,i.local.xz*.116+vec2f(.287,.023)*p.y);
 let leaf=isLeaf(k,a);
 if(leaf){
  let spray=textureSample(needles,linearSampler,i.uv);
  if(spray.a<.218+close*.148){discard;}
  base*=.524+spray.g*.835;leaves=1.;
  n=safeUnit(n+v*.19+vec3f(0.,.08,0.));
 }else if(k==8u||k==10u){
  if(k==10u&&a>.96){
   return vec4f(haze(p,vec3f(.593,.753,.811)),1.);
  }
  let bark=(k==8u&&a<.2)||(k==10u&&a<.2);
  if(bark){
   let vertical=textureSample(mineral,repeatSampler,i.uv*vec2f(.725,.107)+grain.r*.036);
   let streak=smoothstep(.38,.61,vertical.g+.51*(grain.r-.5));
   let green=smoothstep(.425,.731,moss.r+.11*n.y+.237*(grain.g-.45));
   wood=1.;
   base*=.724+.429*streak+.167*grain.g;
   base=mix(base,vec3f(.251,.392,.087)*(.63+.84*moss.r),green*.79);
   h=.037*vertical.r+.011*grain.r;
  }else{
   leaves=.912;
   if(k==8u&&a>.2&&a<.48&&grain.r+.51*moss.g+.123*i.uv.y<.412+.112*close){discard;}
   base*=.933+.326*(grain.g-.42)+.281*(moss.r-.5);
  }
 }else if(k==4u){
  leaves=smoothstep(.305,.407,a);
  let stem=textureSample(mineral,repeatSampler,vec2f(i.local.x+i.local.z*.791,i.local.y*.128)*1.17+grain.r*.053);
  base*=i.extra.rgb;
  base*=.956+.593*(stem.g-.476)+.122*(grain.g-.41);
  base*=mix(vec3f(.98,.883,.762),vec3f(1.074,1.066,.934),leaves);
  let vein=1.-smoothstep(.0,.081,abs(fract(i.uv.x)-.5));
  base+=vec3f(.07,.062,.018)*leaves*vein;
  wood=1.-leaves;h=stem.r*mix(.023,.003,leaves);
 }else{
  if(k==9u){base*=i.extra.rgb;}
  leaves=select(.34,.883,a>.185&&a<.805);
  base*=.98+.372*(grain.g-.447);
  h=grain.r*.004;
 }
 n=relief(p,n,h,close*.863);
 let light=probe(p);
 let sky=mix(light.sky,.94,smoothstep(.5,14.,i.local.y))*(.516+.484*i.open.y);
 let albedo=mix(pigment(base),vec3f(.698,.789,.921),u.weather.y*smoothstep(.26,.83,n.y+.34*(grain.r-.5)+.24*leaves));
 let vis=seeSun(p,orig);
 let wrap=sat(.22+.64*dot(n,u.sun.xyz));
 let facing=sat(.25+.75*dot(-v,u.sun.xyz));
 let sun=mix(vec3f(2.192,1.623,.914),vec3f(.734,.766,.589),u.track.y);
 let ambient=mix(vec3f(.247,.33,.48),vec3f(.51,.761,.795),u.track.y);
 let gloss=smoothstep(.34,.94,grain.g)*close;
 var radiance=albedo*(ambient*(.37+.63*sky)*(.744+.286*max(.0,n.y))+light.bounce+.057+sun*vis*wrap);
 radiance+=albedo*sun*leaves*(facing*.55+.158)*vis*(1.-.68*wrap);
 radiance+=leaves*albedo*mix(vec3f(.134,.131,.067),vec3f(.106,.139,.072),u.track.y);
 radiance+=vis*spec(n,v,u.sun.xyz,.623-.191*gloss-.11*u.track.y,vec3f(.024))*sun;
 radiance+=u.track.y*gloss*env(n,v,light.bounce)*(.019+.067*pow(1.-sat(dot(v,n)),3.));
 let rainTint=mix(vec3f(1.),vec3f(.962,.967,1.019),leaves);
 let vigor=smoothstep(.16,.79,moss.r+.591*(grain.r-.51));
 radiance*=mix(vec3f(1.),rainTint*(.793+.319*vigor)*(.908+.147*sky),u.track.y);
 radiance*=mix(.352,1.119,smoothstep(.0,.844,.591*i.open.x+.409*i.open.y));
 radiance+=leaves*albedo*vec3f(.126,.117,.038)*pow(sat(.29+.441*sky+.32*i.open.y),3.);
 let wax=vec3f(.336,.485,.643)+vec3f(.158,.128,.091)*gloss;
 let dry=mix(vec3f(.732,.723,.791),wax,sat(.28+leaves))+.13*smoothstep(.48,.89,min(min(base.r,base.g),base.b));
 let dark=mix(vec3f(.68,.776,.982),vec3f(1.018,.962,.963),vis);
 return vec4f(haze(p,radiance*mix(.661,1.,light.ao)*mix(dry*dark,vec3f(1.),u.track.y)),1.);
}
@fragment fn marker(i:Out)->@location(0) vec4f{
 let bonus=i.extra.y>.5;
 let gold=select(vec3f(1.,.385,.029),vec3f(.031,1.,.76),bonus);
 let white=select(vec3f(1.,.941,.596),vec3f(.811,1.,.98),bonus);
 if(i.ink.r<.4){
  let r=i.uv.y;
  let core=smoothstep(.871,.919,r)*(1.-smoothstep(.946,.983,r));
  let dots=step(.24,fract(i.uv.x*9.55))*smoothstep(.767,.807,r)*(1.-smoothstep(.815,.854,r));
  let glow=.06+.36*pow(r,3.)+.34*dots+.68*core;
  return vec4f(mix(gold,white,sat(core+dots*.4))*1.91,sat(glow)*(1.-smoothstep(.975,1.,r)));
 }
 return vec4f(mix(gold,white,i.ink.g)*2.8,sat(i.ink.a));
}
@fragment fn built(i:Out)->@location(0) vec4f{
 let p=i.world;let v=normalize(u.eye.xyz-p);let n0=outward(i,v,.074);let a=i.ink.a;let m=probe(p);
 var mat=i.ink.rgb;var h=0.;var metal=0.;var rough=.623;var light=vec3f(.0);
 let timber=textureSample(cedar,repeatSampler,i.uv/vec2f(1.28,3.2));
 let grain=triplanar(loom,p*1.61,n0);
 let board=textureSample(mineral,repeatSampler,vec2f(p.x+p.z*.81,p.y*.316)*.95);
 if(i.kind==12u){
  let label=textureSample(badge,linearSampler,vec2f((clamp(i.uv.x,.003,.997)+7.)*.125,i.uv.y)).rgb;
  let base=mix(mix(vec3f(.475,.146,.032),vec3f(.989,.669,.228),i.ink.g),label,i.ink.r);
  let shine=1.-smoothstep(.0,.089,abs(i.uv.x+i.uv.y*.42+1.-3.82*fract(u.track.x*.292)));
  return vec4f(haze(p,base*(1.29+.53*i.ink.r)+vec3f(.64,.502,.34)*shine),1.);
 }
 if(i.kind==6u){
  let fibre=textureSample(cedar,repeatSampler,i.uv*vec2f(1.34,1.51)).g-.5;
  mat*=1.+.71*fibre;
  h=.002*fibre;rough=.814;
 }else if(a>.93||a<.35){
  let curve=108.*(p.x+.359*p.z)+9.*board.r+1.79*sin(p.y*5.11)+12.*board.g;
  let lines=.63*sin(curve)+.271*cos(2.78*curve);
  let rad=length(i.uv)+.025*(board.r-.5)+.004*(timber.r-.5);
  let ring=cos(557.*rad+2.44*board.g)*(1.-smoothstep(.001,.011,fwidth(rad)));
  let fleck=smoothstep(.11,.83,timber.a);
  let worn=select(.0,fleck,a>.921&&a<.963);
  let sawEnd=select(.0,1.,a>.962&&a<.988);
  let lightness=mix(.991+1.056*(timber.r-.5),.8+.319*timber.r+.14*ring-.129*max(0.,-ring),sawEnd);
  mat=mix(mat,vec3f(.736,.513,.328),.778*worn);
  mat*=lightness*(.957+.044*lines+.338*(board.g-.444))*vec3f(.961,1.,1.043);
  h=.00031*lines+.0037*board.r+.0051*timber.b-.00129*worn+.00052*ring*sawEnd;
  rough=.589+.162*(timber.b-.5)+.172*worn;
 }else if(abs(a-.65)<.026){
  mat*=.94+.102*timber.r;
  metal=.159;rough=.34+.11*grain.b;
 }else if(abs(a-.61)<.024){
  light=vec3f(3.68,1.42,.253)*(.43+.696*max(.0,dot(n0,v)));
  rough=.15;
 }else if(abs(a-.88)<.03||abs(a-.74)<.034){
  metal=.68;rough=.29+.19*(grain.b-.5);
 }else if(abs(a-.8)<.028){
  h=grain.r*.003;mat*=.82+.43*grain.r;
 }
 let n=relief(p,n0,h,.86);let vis=seeSun(p,n0);let color=pigment(mat);
 let ray=env(n,v,m.bounce);
 var lit=irradiance(p,n,color,vis,m,1.-.49*metal);
 lit+=metal*ray*color*.681;
 lit+=spec(n,v,u.sun.xyz,rough,mix(vec3f(.033),color,metal))*vec3f(4.62,3.16,1.93)*vis*(1.-u.track.y*.763);
 return vec4f(haze(p,lit*(.484+.565*i.open.x)+light)+light*.64*u.site.w,1.);
}
@fragment fn crew(i:Out)->@location(0)vec4f{
 let s=i.kind-select(16u,47u,i.kind>=64u);
 let p=i.world;let local=i.local;
 let v=normalize(u.eye.xyz-p);
 // Flat guard hairs carry the outward normal of the animal's skin.
 // Turning the ribbon over does not put that strand in the shade.
 let n0=select(outward(i,v,.057),safeUnit(i.n),s==5u);
 let wet=u.weather.x;
 var m=probe(p);
 let regionWeight=u.daylight.z;
 m.bounce=mix(m.bounce,u.bounce.xyz,regionWeight);
 m.sky=mix(m.sky,u.bounce.w,regionWeight);
 m.ao=mix(m.ao,u.daylight.x,regionWeight);
 let visible=seeSun(p,n0)*mix(1.,u.daylight.y,regionWeight);
 let edge=1.-sat(dot(n0,v));
 let axle=i.extra.w>.5;
 let who=min(11u,u32(i.extra.y+.5));
 let rider=u.riders[who];
 let stain=u.coating[who];
 let up=vec3f(rider.a.y,rider.b.y,rider.c.y);
 let above=dot(up,p-vec3f(rider.a.w,rider.b.w,rider.c.w))/max(.001,dot(up,up));
 let span=length(fwidth(local));
 let vaneFootprint=fwidth(i.uv);
 let close=1.-smoothstep(.0016,.013,span);
 let field=1.-smoothstep(.018,.062,span);
 let detail=1.-smoothstep(.0035,.025,span);
 let broad=triplanar(mineral,local*1.14,i.init);
 let species=u32(i.extra.x+.5);
 let hair=s==5u;
 let face=i.extra.w==-1.;
 let heavy=species==2u||species==9u;
 // Bend the undercoat around the cheeks. Use the same field for the
 // articulated pad and skull, independent of the direction of the camera.
 let flow=smoothstep(.108,.369,-local.z);
 let auricle=smoothstep(.014,.288,abs(local.x));
 let wave=sin(19.*local.y+6.*local.z)*sin(36.*local.x+7.*local.y);
 let radial=sqrt(sq(local.x)+.000627);
 let sweep=vec3f(radial*(1.-.484*flow)+local.y*flow*.72+.213*local.z,
                   local.y-.373*radial*flow,local.z+.553*local.y*auricle);
 let chin=1.-smoothstep(.04,.238,-local.y);
 let laid=mix(local,sweep,mix(.072,1.,chin));
 let combed=select(local,laid,face&&hair)+select(.0,.0031*wave,hair);
 let napped=triplanar(fibers,combed*vec3f(2.83,1.74,2.83),i.init);
 let canvas=triplanar(loom,local*2.15,i.init);
 let coat=triplanar(fibers,combed*vec3f(.926,.697,.816),i.init);
 var raw=i.ink.rgb;var mat=raw;
 var metal=.0;var rough=.557;var h=.0;var light=vec3f(0.);var gloss=.033;
 var layer=0.;var sheen=.0;
 if(s==5u){
  let clump=coat.r-.5;let strand=napped.r-.5;
  let splay=.496+.54*clump+.73*strand;
  let comb=wave*.77+clump*.62;
  mat*=1.+detail*(.369*clump+.537*strand+.04*comb)+.124*(broad.g-.47);
  mat+=vec3f(.019,.017,.017)*(1.-mat.g)*(.636+.639*splay);
  h=detail*(.00106*strand+.00147*clump+.00042*comb)*select(1.,1.39,heavy);
  rough=.81-.14*wet-.123*strand;
  sheen=.362+.471*splay;
  gloss=.019;
 }else if(s==17u){
  // The two sides of each vane grow in opposite directions from its
  // midrib. Fade tiny barbs with their footprint to avoid shimmer.
  let x=abs(i.uv.x);let t=-i.uv.y;
  let phase=t-.184*x-.032*x*x+.004*(napped.g-.5);
  let visibleBarb=1.-smoothstep(.011,.031,vaneFootprint.y+.216*vaneFootprint.x);
  let barb=(.64*sin(phase*205.)+.36*sin(phase*361.))*visibleBarb;
  let quill=1.-smoothstep(.009,.049+min(.126,vaneFootprint.x*.44),x);
  let hollow=smoothstep(.74,1.,x);
  let rim=smoothstep(.22,.86,t)*(1.-smoothstep(.71,.94,t));
  let glossy=1.-.57*hollow-.27*quill;
  let tint=select(vec3f(.064,.025,.012),vec3f(.004,.019,.029),species==4u);
  mat*=1.+.069*barb+.099*(napped.g-.5)+.15*quill*rim+.133*hollow;
  mat+=tint*sq(edge)*glossy;
  h=(.0011*quill*rim+.000193*barb+.000071*(coat.g-.5))*detail;
  layer=.122*glossy;rough=.526-.072*wet+.063*barb;
  gloss=.021;sheen=.228+.193*hollow;
 }else if(s==7u){
  let d=length(local.yz);let x=abs(local.x);let wall=smoothstep(.109,.166,x);
  let tread=smoothstep(.295,.334,d)*(1.-wall);
  let fleck=napped.b-.5;let groove=1.-smoothstep(.001,.005,abs(d-.275));
  let abrasion=1.-smoothstep(.0,.005,abs(d-.247));
  let crown=smoothstep(.302,.333,d)*(1.-smoothstep(.131,.161,x));
  let channel=1.-smoothstep(.004,.012,abs(x-.0595));
  let cuts=abs(fract(atan2(-local.y,local.z)*4.13803-.38*x/.15+.08*step(.0,local.x))-.5);
  let rib=(1.-smoothstep(.042,.093,cuts))*smoothstep(.021,.062,x);
  let track=sat(rib+.977*channel)*crown;
  let dry=(.36+.64*max(.0,1.-i.init.y))*(1.-.74*wet);
  mat*=1.+detail*(.77*fleck+.133*(broad.g-.483)-groove*.21+.16*abrasion);
  mat=mix(mat,vec3f(.612,.392,.221),dry*(.11+.076*tread)*(.462+broad.r));
  mat*=(1.-.161*wet)*(1.-track*.531*detail);
  mat+=vec3f(.038,.042,.046)*crown*(1.-track);
  gloss=.061+.027*wet+.05*crown*(1.-track);rough=.634-.173*tread-.263*wet+fleck*.27+.18*track;
  layer=.24*wet;
  h=(.00184*fleck-.0017*groove+.00129*abrasion-.0086*track)*detail;
 }else if(s==14u){
  // Tongue, teeth and lining share the facial pose. Avoid the leather
  // pores used on straps, especially where the lip curls into shadow.
  let enamel=smoothstep(.52,.88,raw.g);
  let tongue=smoothstep(.39,.779,raw.r)*(1.-enamel);
  let stipple=napped.b-.5;
  mat*=.964+.089*enamel+detail*(.095*stipple+.075*(broad.g-.5))*tongue;
  rough=.575-.177*tongue-.261*enamel+.046*stipple;
  gloss=.018+.019*tongue+.039*enamel;
  layer=.194*tongue+.14*enamel;
  h=detail*.00018*tongue*stipple;
 }else if(s==16u){
  let nose=species!=8u;
  let pores=napped.b-.493;
  let dimple=canvas.b-.5;
  let roughness=select(.58,.38,nose);
  mat*=.983+detail*(.174*pores+.096*dimple+.129*(broad.r-.48));
  mat+=vec3f(.009,.003,.002)*sat(.34-raw.b);
  layer=select(.03,.194,nose);
  rough=roughness+.072*dimple-.117*wet;
  gloss=select(.031,.052,nose);
  h=detail*(.000527*pores+.00029*dimple);
 }else if(s==15u){
  let growth=dot(local,vec3f(.32,1.,.3));
  let horn=sin(select(442.*(local.z+.36*abs(local.x)),316.*growth,species!=4u&&species!=11u)+
        .53*sin(149.*local.y)+5.*broad.r);
  let polish=.612*(broad.r-.5)+.22*(canvas.b-.5)+.093*horn;
  mat*=1.+detail*.32*polish;
  rough=.424+polish*.104-.094*wet;gloss=.046;
  h=detail*(.00032*polish+.00021*(napped.b-.5));
  layer=.168+wet*.214;
 }else if(s==3u||s==4u||s==1u){
  let weave=select(select(canvas.g,canvas.r,s==4u),napped.a,s==1u)-.5;
  let twill=sin(259.*(local.y+.326*local.x)+3.4*broad.g);
  let lint=.357*(broad.g-.491)+1.16*weave+.066*twill;
  let crossing=sin(98.*local.y-18.*local.x+1.7*broad.g)*sin(111.*local.x+18.*local.y+2.6*broad.b);
  let tuft=(.416*(broad.g-.491)+.403*weave+.067*crossing)*field;
  let grain=select(1.,.584,s==1u);
  mat*=1.+grain*(close*lint+(1.-close)*tuft);
  h=grain*(.00286*weave+.00038*twill*detail+.00039*crossing*field);
  rough=select(.843,.522,s==1u)-.119*wet;
  layer=select(0.,.136,s==1u);
  sheen=select(.236,.084,s==1u);
 }else if(s==10u||s==11u){
  let timber=select(local,local.zyx,s==11u);
  let position=timber.xy+vec2f(.341+.015*sin(timber.z*7.),.194+.009*cos(timber.z*9.));
  let arc=length(position*vec2f(1.,1.387))*163.+broad.r*9.4+1.73*coat.g;
  let rings=sin(arc)+.35*sin(arc*2.09)+.17*sin(arc*4.018);
  let lines=pow(.5+.5*sin(arc),6.);
  let across=length(position*vec2f(1.,1.344))*61.5+broad.r*6.+.71*coat.b;
  let fiber=.082*sin(across)+.049*sin(1.62*across+.58);
  let plane=select(0.,1.,axle);
  let depth=field*(1.-.68*detail);
  mat*=1.+depth*fiber*(1.+.49*plane);
  let cut=select(abs(i.init.z),abs(i.init.x),s==11u);
  mat*=1.026+detail*(.078*rings+.31*(canvas.b-.48))+.29*(broad.g-.514)-.093*cut;
  mat*=mix(vec3f(1.),vec3f(.783,.714,.628),lines*detail);
  h=(.000672*rings+.00038*lines+.0017*broad.r)*detail+.0073*fiber*depth;
  rough=.554-.145*wet+.088*cut;layer=.127;
 }else if(s==2u){
  rough=.271+.146*(canvas.b-.463)+.17*(broad.g-.427)-.063*wet;
  metal=.723;gloss=.062;
  h=.00037*canvas.b*detail;
  mat*=1.+.15*(broad.g-.43);
 }else if(s==9u||s==13u){
  rough=.16;gloss=.051;layer=.386;
  let r=reflect(-v,n0);
  let shine=smoothstep(.936,.998,dot(r,normalize(vec3f(.52,.31,.69))));
  light+=vec3f(.021,.024,.027)*smoothstep(.16,.66,r.y)+vec3f(.39,.41,.449)*shine;
  light+=vec3f(.465,.408,.322)*smoothstep(.873,.931,raw.b);
 }else if(s==8u||s==6u){
  rough=.207;gloss=.068;layer=.51;
  let lens=.241+1.221*sat(dot(v,n0));
  if(s==8u&&raw.g<=.37){
   let brake=smoothstep(.02,.76,u.stop[who>>2u][who&3u]);
   let rib=smoothstep(.49,.997,dot(v,n0));
   light=vec3f(1.,.041,.012)*lens*(.149+.091*u.site.w+brake*(1.78+1.73*rib));
  }else{
   light=select(vec3f(.44,.027,.011),vec3f(1.,.575,.136),raw.g>.37)*lens;
  }
 }else{
  let wear=smoothstep(.682,.84,canvas.a*.62+.38*broad.g);
  mat=mix(mat,vec3f(.666,.411,.254),wear*.741*detail);
  rough=.325-.086*wet+.372*wear;layer=.54+.341*wet;h=.0005*canvas.b-.0014*wear;
 }
 // Wear follows the rotating hubs. More soil gathers on the shoulders
 // and in the grooves. Rubber, carved wood and painted hubs reflect a
 // different amount of the same water film.
 if(axle){
  let rim=smoothstep(.217,.324,length(local.yz));
  let mask=sat(.26+.73*broad.r+.54*(canvas.b-.39)+.38*(coat.r-.5));
  let dust=stain.x*mask*(.057+.266*rim);
  let sand=mix(sqrt(u.soil.rgb),vec3f(.673,.521,.333),.319);
  mat=mix(mat,sand,dust);
  let film=stain.y*rim;
  mat*=1.-.263*film;
  rough=mix(rough,.197+.13*broad.b,.91*film);
  layer=max(layer,.69*film);
  let frost=stain.z*rim*smoothstep(.367,.849,mask);
  mat=mix(mat,vec3f(.946,.976,.991),.872*frost);
  rough=mix(rough,.687,frost);
 }
 if(!axle&&s==2u&&local.z>.97){
  let delta=vec3f(abs(local.x)-.323,local.y-.419,local.z-1.15);
  let pool=exp(-dot(delta*vec3f(193.,148.,89.),delta));
  light+=vec3f(.424,.046,.012)*pool*sat(u.stop[who>>2u][who&3u]);
 }
 let n=relief(p,n0,h,.95);
 let color=pigment(mat);
 let sun=mix(vec3f(3.78,2.511,1.46),vec3f(.692,.784,.876),wet);
 let fresnel=pow(edge,3.);
 let sky=env(n,v,m.bounce);
 let lower=.71+.29*smoothstep(.04,.766,above);
 let occlusion=(.832+.21*max(.0,i.init.y))*mix(1.,lower,1.-smoothstep(5.,9.,distance(p,u.eye.xyz)));
 var lit=irradiance(p,n,color,visible,m,occlusion*(1.-.69*metal));
 let block=i.ink.a;
 let penumbra=smoothstep(.08,.93,block);
 let topLight=normalize(mix(vec3f(-.783,.595,.283),vec3f(.21,.8,-.525),wet));
 let glow=pow(sat(.83*dot(n,topLight)+.15),2.);
 let lo=pow(sat(dot(reflect(-v,n),topLight)),mix(118.,4.5,rough));
 let skylight=mix(vec3f(.517,.642,.881),vec3f(.491,.894,1.05),wet);
 let warm=mix(vec3f(1.,.59,.261),vec3f(.631,.821,.99),wet);
 lit+=color*(.031+.57*skylight*glow+.076*n.y+.14*sat(n.y));
 lit+=skylight*lo*(.024+.921*metal+.181*layer)*(.961-rough);
 lit+=spec(n,v,u.sun.xyz,rough,mix(vec3f(gloss),color,metal))*sun*visible;
 lit+=sky*mix(vec3f(gloss),color,metal)*(metal*.79+.086+.286*fresnel)*(1.14-rough*.74);
 if(sheen>.0){
  let fiberGlow=mix(vec3f(.873,.891,1.),vec3f(1.,.724,.436),visible*(1.-wet));
  let back=pow(sat(dot(-v,u.sun.xyz)),3.)*visible;
  let halo=pow(edge,2.12)*(.061+.476*back+.613*sat(dot(n,u.sun.xyz))*visible+.321*glow);
  lit+=fiberGlow*(.62+sqrt(color))*sheen*(halo+vec3f(.019,.018,.016)*(.68+.33*n.y));
  lit+=pow(color,vec3f(.671))*(.071+.127*back+.182*glow)*sheen;
 }
 lit+=layer*(sky*(.015+.136*fresnel)+vec3f(.044,.039,.037)*spec(n,v,u.sun.xyz,.165,vec3f(.21))*visible);
 let velvet=pow(sat(dot(n,normalize(vec3f(.717,.313,-.717)))),4.);
 let shine=pow(sat(dot(reflect(-v,n),normalize(vec3f(-.519,.786,-.337)))),mix(72.,8.,rough));
 let illumination=warm*velvet*(.19*color+vec3f(.031*sheen));
 lit+=illumination+shine*warm*(.033+.13*layer+.27*metal);
 let softKey=normalize(mix(v,normalize(vec3f(-.693,.461,.493)),.405));
 let fillLight=(.661+.339*penumbra)*(1.-.64*visible*(1.-wet))*sq(sat(dot(softKey,n)));
 lit+=mix(vec3f(.68,.484,.293),vec3f(.389,.419,.447),wet)*fillLight*(color*(1.-metal*.73)+.029*sheen);
 lit+=spec(n,v,softKey,rough,color*.15+gloss)*fillLight*mix(vec3f(.82,.684,.552),vec3f(.593,.71,.787),wet)*.711;
 lit*=mix(select(.382,.671,s==5u||s==9u||s==13u),1.04,penumbra);
 if(axle){
  let floor=1.-smoothstep(.002,.164,above);
  lit*=1.-.549*floor*(1.-smoothstep(.023,.17,stain.w));
 }
 if(s==13u){
  // Keep the recessed pupil dark. The amber fibres and the outer wet cap
  // catch different parts of the key, including under a broad hat brim.
  let radial=smoothstep(.126,.364,raw.r);
  let pupil=vec3f(.0031,.00167,.0013)+vec3f(.0038,.0031,.0027)*sat(n.y+.1);
  let amber=pigment(raw*vec3f(1.141,1.104,.934)+vec3f(.048,.021,.012));
  let milk=vec3f(.63,.57,.41)*smoothstep(.62,.951,raw.b);
  let iris=mix(pupil,amber*(.366+.632*sat(.39-.928*i.init.y)),radial);
  let ink=lit*vec3f(.262,.185,.126)+iris;
  let skyStripe=smoothstep(.032,.18,i.init.y)*(1.-smoothstep(.163,.43,i.init.y));
  lit=ink+milk+vec3f(.008,.008,.009)*skyStripe;
  light*=.103+.732*smoothstep(.861,.988,raw.g);
 }else if(s==9u){
  let orbit=smoothstep(.049,.089,length(local.xy));
  lit*=1.-.183*orbit-.156*smoothstep(.029,.086,local.y);
  light*=.32;
 }
 return vec4f(haze(p,lit+light)+light*.677*u.site.w,1.);
}
@fragment fn crystal(i:Out)->@location(0)vec4f{
 let v=safeUnit(u.eye.xyz-i.world);
 let nv=dot(i.n,v);if(nv<0.){discard;}
 let rim=pow(1.-sat(nv),4.);
 let ray=reflect(-v,i.n);
 let glint=pow(sat(dot(ray,normalize(vec3f(.61,.43,.343)))),152.);
 let catchlight=pow(sat(dot(ray,normalize(vec3f(-.5,.633,.41)))),59.);
 let tint=select(vec3f(.75,.682,.557),vec3f(.154,.132,.126),i.kind==28u);
 let shade=mix(tint,vec3f(.834,.907,.958),.62*rim+.27*glint)+vec3f(1.8,1.764,1.7)*catchlight;
 let alpha=select(.238,.022,i.kind==28u)+.179*rim+.74*glint+.68*catchlight;
 return vec4f(haze(i.world,shade),sat(alpha));
}

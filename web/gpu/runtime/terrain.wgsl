// The same field coordinates and signed paint distances used by Explore physics.
// Distances are metres. The scene's enlarged karting scale is undone only once.
fn waterways(p:vec3f,n:vec3f,view:vec3f,d:f32,vis:f32,sky:f32,salt:bool)->vec3f{
 let q=p.xz;let t=u.track.x;
 let a=textureSample(mineral,repeatSampler,q*vec2f(.019,.045)+t*vec2f(.012,.003)).r;
 let b=textureSample(mineral,repeatSampler,q*vec2f(.18,.54)+t*vec2f(-.037,.116)+.021*a).g;
 let c=textureSample(mineral,repeatSampler,q.yx*vec2f(.45,.17)-t*vec2f(.071,.032)).r;
 let undulation=sin(q.y*1.3+8.*a-t*1.6);
 let ripple=puddleRain(p.xz)*.34*u.weather.x;
 let N=normalize(vec3f(.127*(a-.5)+.092*(b-.5)+ripple.x,1.,.145*(c-.5)+.024*undulation+ripple.y));
 let r=reflect(-view,N);let f=pow(1.-sat(dot(view,N)),4.);
 let shade=smoothstep(.39,.77,sky+.73*(a-.5)+.27*(b-.5));
 var distanceColor=mix(vec3f(.027,.098,.074),sunrise(r)*.77,shade);
 if(u.region.w>.5&&u.art.w<.5){
  let shore=mix(vec3f(.183,.4,.674),vec3f(.321,.511,.674),shade);
  distanceColor=mix(shore,distanceColor,.24+.6*u.site.w);
  if(u.spare.y>.95){
   // Sample the actual reflected shore and canopy. A ripple moves both
   // coordinates without moving the bank, the waterline or the physics.
   let flat=vec3f(p.x*u.weather.w-u.art.x,u.spare.w,p.z*u.weather.w-u.art.z);
   let projected=toScreen(flat);
   let uv=projected.xy/max(.0001,projected.w)*vec2f(.5,-.5)+.5+N.xz*vec2f(.155,.273);
   let reflected=textureSampleLevel(waterView,linearSampler,uv,0.);
   let fade=(1.-smoothstep(.445,.498,max(abs(uv.x-.5),abs(uv.y-.5))))*(1.-smoothstep(.62,3.3,abs(p.y*u.weather.w-u.spare.w)));
   distanceColor=mix(distanceColor,reflected.rgb,reflected.a*fade*(1.-u.site.w*.96));
  }
 }
 var pool=mix(vec3f(.135,.315,.242),vec3f(.012,.096,.098),d);
 if(salt){pool=mix(vec3f(.029,.193,.277),vec3f(.019,.087,.219),d);}
 if(u.site.x==7.){pool=mix(vec3f(.749,.318,.065),vec3f(.025,.535,.581),d);}
 if(u.region.w>.5&&u.art.w<.5){pool=mix(vec3f(.085,.374,.383),vec3f(.004,.092,.157),d);}
 let water=pool*(.37+.63*sky+.18*vis)*(.79+.39*a+.13*undulation);
 let gleam=spec(N,view,u.sun.xyz,.175,vec3f(.037))*vis*vec3f(4.,3.,2.);
 let cusp=smoothstep(.38,.65,b*c*1.37)*smoothstep(.67,.99,abs(undulation));
 return mix(water,distanceColor,.18+.54*f)+gleam+cusp*(.18+.26*sky);
}
// Road paint is one signed sample per metre, copied into 2x2 blocks of
// the half-metre path texture. Interpolate the original samples. Sampling
// the doubled pixels directly turns every diagonal stripe into stair steps.
fn centreline(metres:vec2f)->f32{
 let p=metres-vec2f(.5);
 let q=vec2i(floor(p));
 let hi=vec2i(textureDimensions(fieldWay))/2-1;
 let f=fract(p);
 let a=textureLoad(fieldWay,2*clamp(q,vec2i(0),hi),0).a;
 let b=textureLoad(fieldWay,2*clamp(q+vec2i(1,0),vec2i(0),hi),0).a;
 let c=textureLoad(fieldWay,2*clamp(q+vec2i(0,1),vec2i(0),hi),0).a;
 let d=textureLoad(fieldWay,2*clamp(q+vec2i(1),vec2i(0),hi),0).a;
 return (mix(mix(a,b,f.x),mix(c,d,f.x),f.y)*255.-128.)/16.;
}
fn pathColor(earth:vec3f,p:vec3f,fieldValue:vec4f,wet:f32)->vec4f{
 let y=u.site.x==2.;let forest=u.site.x==1.;
 let xz=p.xz;
 let uv=xz/u.trail.w+.5;
 let dist=textureSample(footway,linearSampler,uv).r*2.55;
 let inRange=max(abs(uv.x-.5),abs(uv.y-.5))<=.5;
 let d=select(3.,dist,inRange);
 let broad=textureSample(mineral,repeatSampler,xz*.064).r;
 let fleck=textureSample(mineral,repeatSampler,xz*.66).g;
 let grit=textureSample(mineral,repeatSampler,xz*1.91).a;
 let width=select(select(.415,.66,forest),1.085,y);
 let fringe=select(.122,.043,y);
 let edge=d+fringe*(2.*broad+fleck+grit-1.93);
 var strength=1.-smoothstep(width-fringe,width+fringe,edge);
 let foot=select(select(vec3f(.565,.326,.173),vec3f(.23,.132,.078),forest),vec3f(.118,.121,.127),y);
 let sand=max(.41,.99+.46*(broad-.5)+.79*(fleck-.49)+.57*(grit-.44));
 let surface=foot*sand*(.81+.42*smoothstep(.09,.63,edge))*(1.-.26*wet);
 let path=fieldValue.xy;let kind=path.y*255.;
 var coverage=smoothstep(.10,.90,path.x+(grit-.48)*.19)*.91;
 var lay=select(vec3f(.47,.284,.137),vec3f(.22,.147,.087),forest||y);
 if(path.y>.63){lay=vec3f(.128,.129,.135);}
 else if(path.y>.38){lay=vec3f(.31,.18,.093);}
 let native=centreline(p.xz-u.trail.xy);
 // Blend the two independently surveyed road alignments only at the
 // edge. The tangent can run in opposite directions in the two files.
 let local=p.xz-u.trail.xy;
 let margin=min(min(local.x,local.y),u.trail.z-max(local.x,local.y));
 var signedGap=native;
 var blend=0.;
 if(u.region.w>.5){
  let cell=(p.xz-u.region.xy)*2.+512.;
  let paint=textureSampleLevel(regionalWay,linearSampler,(cell+.5)/1024.,0.)*255.;
  let k=f32(u32(round(255.*textureLoad(regionalWay,clamp(vec2i(cell+.5),vec2i(0),vec2i(1023)),0).g))&7u);
  let extension=(32.*(paint.r-128.)+(paint.g-k)*.125)/384.;
  let orient=dot(vec2f(dpdx(extension),dpdy(extension)),vec2f(dpdx(native),dpdy(native)));
  blend=(1.-smoothstep(2.,34.,margin))*smoothstep(4.5,5.,k)*
   (1.-smoothstep(316.,484.,max(abs(cell.x-512.),abs(cell.y-512.))));
  signedGap=mix(native,select(-extension,extension,orient>=0.),blend);
 }
 let gap=abs(signedGap);
 let aa=max(.013,.54*fwidth(gap));
 if(kind>200.){
  let aggregate=.77+broad*.15+fleck*.17+(grit-.46)*.29;
  lay=select(vec3f(.105,.091,.089),vec3f(.086,.091,.099),y||forest)*aggregate;
  if(kind<216.){lay=mix(vec3f(.33,.202,.099),vec3f(.48,.32,.19),grit)*(.69+.57*fleck);}
  if(kind>242.){
   let yellow=select(1.-smoothstep(.045-aa,.061+aa,abs(gap-.137)),0.,y);
   let white=1.-smoothstep(.045-aa,.06+aa,abs(gap-3.26));
   let wear=(.27+.61*fleck+.12*grit)*(1.-smoothstep(.04,.44,aa));
   lay=mix(lay,vec3f(.83,.476,.075),yellow*wear);
   lay=mix(lay,vec3f(.757,.734,.678),white*wear);
  }
  coverage=smoothstep(.08,.96,path.x+(grit-.48)*.23);
  if(kind>242.){
   let fringe=1.-smoothstep(3.57-aa,3.778+aa,gap+.13*(grit-.47));
   coverage=mix(coverage,fringe,blend);
  }
 }else{lay*=sand;}
 if(valleyPage()){
  let cell=(p.xz-u.region.xy)*2.+512.;
  let paint=textureSampleLevel(regionalWay,linearSampler,(cell+.5)/1024.,0.)*255.;
  let k=f32(u32(round(255.*textureLoad(regionalWay,clamp(vec2i(cell+.5),vec2i(0),vec2i(1023)),0).g))&7u);
  let offset=(32.*(paint.r-128.)+(paint.g-k)*.125)/384.;
  let fill=1.-smoothstep(2.17,2.51,offset+(grit-.5)*.21);
  let insert=1.-smoothstep(-2.,16.,valleyGap(p.xz));
  let gravel=k==4.;
  let asphalt=k==5.||k==6.;
  let area=1.-smoothstep(-10.,5.,min(max(abs(p.x-833.)-262.,abs(p.z+344.)-202.),
                                      max(abs(p.x-918.)-61.,abs(p.z+96.)-112.)));
  if(area>0.&&k!=6.){
   let width0=select(2.85,2.35,gravel);
   let atRoad=(1.-smoothstep(width0-.19,width0+.22,abs(offset)+(grit-.5)*.46))*select(0.,1.,asphalt||gravel);
   let loose=vec3f(.579,.405,.244)*(.58+.498*fleck+.39*broad+.33*(grit-.5));
   let edge=smoothstep(1.29,2.98,abs(offset)+.42*(broad-.5)+.22*(grit-.5));
   let wear=1.-smoothstep(.1,.67,abs(abs(offset)-.88)+.26*(grit-.5));
   let blacktop=mix(vec3f(.165,.151,.135),loose,.057+.35*edge+.156*fleck)*
      (.68+.34*broad+.31*fleck+.22*(grit-.44)-.057*wear);
   let alpha=insert*area;
   lay=mix(lay,select(blacktop,loose,gravel),alpha*atRoad);
   coverage=mix(coverage,atRoad,alpha);
   strength*=1.-alpha;
  }
  // Short angled bays in the middle of the loop. Distances in metres.
  let delta=p.xz-vec2f(794.1,-108.35);
  let lane=dot(delta,vec2f(.865,-.502));
  let bay=abs(fract(dot(delta,vec2f(.502,.865))/3.19+.5)-.5)*3.19;
  let width=max(.017,.48*fwidth(bay));
  let strip=(1.-smoothstep(.043-width,.06+width,bay))*(1.-smoothstep(5.12,5.38,abs(lane)));
  if(k==3.&&abs(delta.x)<58.&&abs(delta.y)<35.){
   let asphalt=vec3f(.134,.126,.127)*(.64+.33*broad+.21*fleck+.24*(grit-.44));
   let white=vec3f(.811,.737,.602);
   let lot=mix(asphalt,white,strip*(1.-smoothstep(.06,.38,width))*(.29+.233*grit+.418*fleck));
   lay=mix(lay,lot,insert*fill);
   coverage=max(coverage,insert*fill);
  }
 }
 let paved=mix(earth,lay*(1.-.32*wet),coverage);
 return vec4f(mix(paved,surface,strength*select(.85,.97,y)),max(coverage,strength));
}
fn landscape(p:vec3f,n:vec3f,r:vec4f,fieldValue:f32,wash:f32,b:f32,chip:f32)->vec3f{
 let park=u32(u.site.x);
 let cliff=1.-smoothstep(.47,.91,n.y);
 let frost=u.rock.w;
 var greens=smoothstep(.42,.77,r.r+.16*(fieldValue-.46));
 if(park==2u){greens=sat(smoothstep(.2,.79,fieldValue)*.66+.63*greens);}
 let turf=u.turf.xyz*vec3f(.78,.84,.93);
 var loam=mix(u.soil.xyz,turf,greens);
 if(park==9u||park==1u||park==6u){loam=mix(loam*.72,u.soil.xyz*.85,1.-smoothstep(.19,.51,r.g))*(.59+.79*fieldValue);}
 if(park==4u||park==2u||park==8u||park==10u){loam=mix(loam,u.rock.xyz*.82,.4*smoothstep(.41,.76,r.g)*smoothstep(.18,.46,fieldValue));}
 if(park==12u){loam=mix(u.soil.xyz,u.rock.xyz,.41+.44*fieldValue);}
 if(park==5u){
  let waves=sin(dot(p.xz,vec2f(4.1,12.1))+.93*sin(p.z*1.96)+12.*b);
  loam=u.soil.xyz*(.91+.087*waves*(1.-smoothstep(20.,81.,distance(u.eye.xyz,p*u.weather.w))));
 }
 let color=mix(vec3f(.689,.779,1.047),vec3f(1.123,.981,.827),smoothstep(.29,.67,wash));
 var granite=u.rock.xyz*color*(.18+.76*wash+.66*fieldValue+.13*b);
 granite*=.64+.42*smoothstep(.32,.63,b);
 let d=distance(p*u.weather.w,u.eye.xyz);
 let granitePark=park==2u||park==4u||park==10u||park==11u;
 var bare=sat(cliff+.42*(fieldValue-.47));
 if(granitePark){
  let f=smoothstep(105.,408.,d);
  let conifer=(1.-smoothstep(.38,.72,cliff+.18*(wash-.5)))*(1.-smoothstep(frost-165.,frost+15.,p.y));
  let grove=conifer*select(.8,smoothstep(25.,112.,p.y),park==2u);
  let needles=mix(vec3f(.024,.067,.052),vec3f(.137,.232,.071),smoothstep(.32,.69,fieldValue+.44*(wash-.5)));
  loam=mix(loam,needles,f*grove);
  let streak=triplanar(mineral,p*vec3f(.012,.0014,.012)+.017*wash,n);
  let seam=triplanar(mineral,p*vec3f(.003,.009,.003)+.023*streak.g,n);
  let cracks=1.-smoothstep(.16,.48,streak.g+.39*(seam.r-.48));
  granite*=mix(vec3f(.592,.697,.887),vec3f(1.18,1.058,.917),smoothstep(.31,.67,streak.r+.21*(seam.g-.5)));
  granite*=1.11-.476*cracks+.76*(seam.r-.5);
  bare=max(bare,f*(1.-grove)*smoothstep(29.,181.,p.y));
 }
 var pigmentValue=mix(loam,granite,bare);
 let shelter=(1.-r.a)*(1.-u.site.w)*(.99-.61*u.weather.x);
 pigmentValue*=mix(vec3f(1.),vec3f(.17,.29,.55),shelter);
 let ice=smoothstep(frost-78.,frost+125.,p.y+185.*(fieldValue-.46));
 pigmentValue=mix(pigmentValue,vec3f(.79,.87,.99),ice*smoothstep(.3,.83,n.y+.28*(b-.46)));
 return pigmentValue*(.63+.48*fieldValue+.38*r.g)*(.9+.1*r.b)*(.96+.98*(chip-.488)+.35*(wash-.48));
}
@fragment fn spray(i:Out)->@location(0) vec4f{
 let t=u.track.x;
 if(i.kind==13u){
  let plunge=sqrt(max(.001,i.uv.y+.001));let speed=plunge-t*.087;
  let mist=textureSample(mineral,repeatSampler,vec2f(i.uv.x*.32,plunge*.92-t*.041)).r;
  let spread=smoothstep(.14,.79,i.uv.y);
  let x=i.uv.x+spread*(.21*(mist-.5)+.045*sin(plunge*17.-1.52*t));
  let ribbon=textureSample(mineral,repeatSampler,vec2f(x*.74,speed*.41)).r;
  let thread=textureSample(mineral,repeatSampler,vec2f(x*1.83+mist*.05,speed*.49)).g;
  let side=abs(x*2.-1.);
  let ragged=side-.28*mist-.33*ribbon-.13*thread;
  let foam=smoothstep(.43,.95,i.uv.y);
  let cloud=(1.-smoothstep(.19,.92,side-.13*mist))*spread*(.41+.39*mist);
  let opacity=(1.-smoothstep(.045,.23+.39*foam,ragged))*(.96-.27*foam);
  let alpha=max(cloud,opacity)*(1.-smoothstep(.87,1.,i.uv.y))*(1.-smoothstep(.88,1.,abs(i.uv.x*2.-1.)));
  let water=mix(vec3f(.53,.78,1.12),vec3f(1.39,1.29,1.22),smoothstep(.22,.73,x+.41*(mist-.5)));
  return vec4f(haze(i.world,water*(.48+.34*mist+.36*ribbon+.23*thread)),alpha);
 }
 let at=i.uv-vec2f(.5);
 let wisp=textureSample(mineral,repeatSampler,i.uv*vec2f(.32,.51)+vec2f(.018*t,-.054*t)).r;
 let alpha=(1.-smoothstep(.01,.272,dot(at,at)))*smoothstep(.253,.732,wisp)*.37;
 return vec4f(haze(i.world,vec3f(.77,.84,.9)),alpha);
}

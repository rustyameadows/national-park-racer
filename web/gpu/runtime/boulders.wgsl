// Dedicated materials for the sculpt, joined washes and campground.
fn paintedSky(d:vec3f)->vec3f{
 let sol=u.sun.xyz;
 let az=atan2(d.x,-d.z);
 let cosAngle=sat(dot(sol,d));
 let west=pow(cosAngle,5.4);
 let air=smoothstep(-.084,.196,d.y);
 let zenith=smoothstep(-.04,.722,d.y);
 let blue=mix(vec3f(.146,.371,.673),vec3f(.041,.162,.462),zenith);
 let hot=mix(vec3f(.736,.592,.591),vec3f(2.52,1.007,.358),west);
 var sky=mix(hot,blue,air*(.999-.217*west));
 let h=max(.051,d.y);
 let high=d.xz/h*vec2f(.196,.347);
 let curl=textureSampleLevel(mineral,repeatSampler,high*.47,2.).r;
 let trace=textureSampleLevel(mineral,repeatSampler,high*1.55+.284*curl,1.).g;
 let cirrus=smoothstep(.432,.675,.514*curl+.486*trace);
 sky+=cirrus*vec3f(.027,.03,.036)*smoothstep(.096,.39,d.y);
 let dist=length(d-sol);
 sky+=vec3f(2.88,1.16,.355)*exp(-dist*6.04);
 let fieldRay=textureSampleLevel(dawn,repeatSampler,vec2f(.5+az/6.283185,clamp(d.y,.002,.998)),.01).rgb;
 let shade=mix(vec3f(.373,.286,.367),vec3f(.337,.389,.604),smoothstep(.08,.53,d.y));
 let lower=mix(vec3f(.872,.612,.483),vec3f(.634,.408,.446),west);
 let color=fieldRay.b*shade+fieldRay.g*lower*.541+
  fieldRay.r*vec3f(1.84,.807,.327)*(.992+1.03*west+1.1*exp(-dist*9.));
 sky=mix(sky,sky*(1.-fieldRay.b)+color,smoothstep(.01,.249,d.y)*.62+.304);
 sky+=vec3f(6.8,3.57,1.36)*exp(-dist*37.)+vec3f(28.,19.,11.)*(1.-smoothstep(.013,.015,dist));
 return mix(sky,vec3f(.47,.671,.83)+vec3f(.41,.443,.49)*sat(d.y)+vec3f(.48,.46,.399)*exp(-dist*2.),u.track.y);
}
@fragment fn rockSky(@builtin(position) pos:vec4f)->@location(0) vec4f{
 let d=normalize(filmRay(pos.xy/u.range.yz));if(u.site.w>.5||u.weather.x>.5||u.weather.y>.5){return vec4f(sunrise(d),1.);}
 return vec4f(paintedSky(d),1.);
}
fn quartzFace(i:Out,view:vec3f,n0:vec3f,light:Light)->vec3f{
 let p=i.world/1.62;let tag=vec4f(i.ink.r,i.ink.b,.42+i.ink.b*.53,1.);
 let m=triplanar(mineral,p*.013,n0);
 let a=triplanar(mineral,p*.099+.043*m.r,n0);
 let b=triplanar(mineral,p*.457+vec3f(.017,.37,.12),n0);
 let c=triplanar(mineral,p*1.128+.052*b.r,n0);
 let washed=textureSample(mineral,repeatSampler,vec2f(p.x*.94+p.z*.7,p.y)*vec2f(.17,.024)+b.r*.014);
 let panel=triplanar(mineral,p*.219+vec3f(.763,.11,.75),n0);
 let f=vec3f(cos(tag.y*6.28),select(2.85,.18,tag.z>.5),sin(tag.y*6.28));
 let cut=dot(p,normalize(f))*.61-tag.z+.43+.113*(m.r-.5)+.046*(a.r-.5)+.041*(b.g-.5);
 let joint=(1.-smoothstep(.003,.013,abs(cut)))*smoothstep(.14,.43,tag.y)*(1.-smoothstep(.4,.83,i.uv.x+.18*(a.g-.5)));
 let edge=(1.-smoothstep(.006,.051,abs(cut+.025)))*smoothstep(.36,.61,tag.y);
 let varnish=(1.-smoothstep(.28,.535,washed.g))*(1.-smoothstep(.07,.68,abs(n0.y)));
 let cleft=1.-smoothstep(.18,.41,a.r);
 var tint=mix(vec3f(.407,.285,.232),vec3f(.884,.754,.659),sat(tag.r));
 tint=mix(tint,vec3f(.859,.73,.607),.19*smoothstep(.06,.75,n0.y));
 tint=mix(tint,tint*vec3f(.625,.482,.44),varnish*.377+.197*cleft);
 let weather=.231*(m.r-.5)+.521*(a.g-.49)+.507*(b.g-.49)+.318*(c.g-.49)+.494*(panel.g-.491)+.063*(washed.r-.50);
 let mineralVein=smoothstep(.609,.828,c.g+.063*a.r);
 let seams=smoothstep(.0,.948,i.ink.g);
 let patina=smoothstep(.25,.77,.669*m.g+.331*a.r)*sat(.72-n0.y);
 tint=mix(tint,tint*vec3f(.757,.59,.533),patina*.52);
 // Dark micro-joints across the harder quartz and irregular ochre chips at its contact.
 let faultMix=fract((p.x*.75+p.z*.86+p.y*.24)*1.82+.48*(b.r-.5)+.55*(c.g-.5));
 let crack=(1.-smoothstep(.007,.063,abs(faultMix-.5)))*i.uv.y;
 let quartz=smoothstep(.08,.86,i.uv.y+.24*(c.g-.5)+.298*(b.r-.4))*smoothstep(.0,.14,i.uv.y);
 tint=mix(tint,vec3f(.973,.897,.812),.74*quartz)*(1.-.69*crack);
 let crystal=triplanar(mineral,p*4.95,n0);
 let stratum=textureSample(mineral,repeatSampler,vec2f(p.x*.85+p.z*.49,p.y-.246*p.z-.19*p.x)*vec2f(.019,.132)+.047*a.r);
 let drift=.6*smoothstep(.28,.69,stratum.r)+.4*smoothstep(.213,.76,m.g);
 let grain=.77*(crystal.g-.498)+.439*(crystal.a-.475);
 tint=mix(tint,tint*vec3f(.773,.804,.89),.16+.63*drift);
 let mat=pigment(tint)*max(.16,.931+weather*1.686+grain-.734*joint+.221*edge-.329*cleft)*(1.-.438*seams);
 let crevice=smoothstep(-.22,.574,i.uv.x+.112*n0.y+.138*(m.r-.5));
 let height=.125*a.r+.025*b.r+.005*c.g+.012*washed.r-.033*joint+.008*edge+.047*panel.r-.027*crack+.015*quartz*c.g;
 let slope=1.13*mineralSlope(p*.099+.043*m.r,n0)+1.49*mineralSlope(p*.457+vec3f(.017,.37,.12),n0);
 let n=inclined(relief(p,n0,height,.379),slope);
 let vis=seeSun(i.world,n0);
 let shelter=mix(.309,1.034,smoothstep(.09,.849,.716*i.open.x+.284*i.open.y));
 let ao=mix(.64,1.04,crevice)*mix(.77,1.,light.ao)*shelter;
 var col=irradiance(i.world,n,mat,vis,light,ao);
 col*=mix(vec3f(.981,.973,1.043),vec3f(.967,.926,.927),smoothstep(.0,.44,vis*dot(n,u.sun.xyz)));
 col+=.041*mat*vec3f(.65,.943,1.57)*(1.-vis)*shelter;
 col+=mat*vec3f(.248,.102,.041)*sat(i.open.x-i.open.y);
 col+=spec(n,view,u.sun.xyz,.81-.33*mineralVein,vec3f(.029))*vis*vec3f(3.2,2.44,1.55);
 return col;
}
@fragment fn rockGround(i:Out)->@location(0) vec4f {
 let v=normalize(u.eye.xyz-i.world);let n=outward(i,v,select(.117,.045,i.kind==1u));let light=probe(i.world);
 var l=vec3f(.0);
 if(i.kind==1u){l=sandWash(i,v,n,light);}
 else if(i.kind==2u){l=quartzFace(i,v,n,light);}
 let ice=u.weather.y*smoothstep(.391,.81,n.y);
 l=mix(l*(1.-.135*u.weather.x),vec3f(.786,.85,.927)*(.38+.75*seeSun(i.world,n)),ice);
 return vec4f(haze(i.world,l),1.);
}
@fragment fn rockGrove(i:Out)->@location(0) vec4f{
 let k=i.kind;let p=i.world;let v=safeUnit(u.eye.xyz-p);let distanceToEye=length(u.eye.xyz-p);
 let a=i.ink.a;var base=i.ink.rgb;var leaves=0.;var wood=0.;
 var n=outward(i,v,.221);let orig=n;let close=1.-smoothstep(23.,98.,distanceToEye);
 var alpha=1.;var h=0.;let grain=textureSample(mineral,repeatSampler,(i.local.xz+i.local.y*vec2f(.17,.089))*.397);
 let moss=textureSample(mineral,repeatSampler,i.local.xz*.116+vec2f(.287,.023)*p.y);
 let leaf=isLeaf(k,a);
 // A plant should never fill the camera or flicker across the driver's face.
 // Keep the plant in the shadow pass. Fade its blades along the camera boom
 // with MSAA coverage. Walking and cockpit views keep their low foreground.
 var coverage=1.;
 if(k==4u||(leaf&&k==8u)){
  let rider=u.riders[0];
  if(rider.state.x>.5){
   let aim=vec3f(rider.a.w,rider.b.w+.96,rider.c.w);
   let d=aim-u.eye.xyz;
   let segment=sat(dot(p-u.eye.xyz,d)/max(.1,dot(d,d)));
   let side=distance(p,u.eye.xyz+segment*d);
   let clear=smoothstep(.86,1.48,side);
   coverage=smoothstep(2.05,3.37,distanceToEye)*mix(clear,1.,smoothstep(.91,1.,segment));
  }else{coverage=smoothstep(.57,1.43,distanceToEye);}
  if(coverage<select(.51,.036,u.spare.w>1.5)){discard;}
 }
 if(leaf){
  let spray=textureSample(needles,linearSampler,i.uv);
  alpha=smoothstep(.067+.084*close,.41+.477*close,spray.a);if(alpha<select(.443,.009,u.spare.w>.5)){discard;}
  base*=i.extra.rgb*(.421+.97*spray.g);leaves=1.;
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
  if(a>.617&&a<.73){base*=.825+.253*abs(2.*i.uv.x-1.)+.112*sin(62.2*i.uv.x);}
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
 let albedo=pigment(base);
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
 let dry=mix(vec3f(.761,.757,.748),wax,sat(.28+leaves))+.13*smoothstep(.48,.89,min(min(base.r,base.g),base.b));
 let dark=mix(vec3f(.68,.776,.982),vec3f(1.018,.962,.963),vis);
 var flora=radiance*mix(.661,1.,light.ao)*mix(dry*dark,vec3f(1.),u.track.y);
 if(k==4u){
  let neutral=dot(flora,vec3f(.288,.58,.132));
  let root=smoothstep(.0,.876,i.local.y);
  flora=mix(vec3f(neutral)*vec3f(1.055,.977,.867),flora,.727)*(.61+.593*root);
  flora+=vec3f(.013,.005,.004)*close;
  if(a<.18){flora*=.669+1.8*(grain.g-.09);}
 }else if(k==7u){
  // Coarse fragments on the shoulder. Give the embedded foot a deep
  // ochre root, with a lighter exposed top and chipped warm edges.
  let grit=triplanar(mineral,p*1.583,n);
  let scale=.98+1.26*(grit.g-.487)+.797*(grain.a-.477);
  let quartz=relief(p,n,.008*grit.r+.012*grain.g,.418);
  let dryStone=pigment(i.ink.rgb*i.extra.rgb)*clamp(scale,.41,1.43);
  let foot=smoothstep(-.011,.36,i.local.y);
  flora=irradiance(p,quartz,dryStone,vis,light,.87)*(.358+.651*foot);
  flora+=.071*dryStone*max(.0,n.y);
 }
 return vec4f(haze(p,flora),alpha*coverage);
}
@fragment fn rockBuilt(i:Out)->@location(0) vec4f{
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
 }else if(abs(a-.466)<.012){
  let label=textureSampleBias(badge,linearSampler,i.uv,-.53).rgb;
  mat=sqrt(max(vec3f(.003),label))*(.961+.077*grain.r);
  h=.00062*grain.r;rough=.49;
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
  let oxide=smoothstep(.59,.817,.65*board.g+.37*grain.r);
  mat*=.83+.12*timber.r+.164*board.r;
  mat=mix(mat,mat*vec3f(.864,.676,.563),.65*oxide);
  h=.0012*grain.r-.0007*oxide;
  metal=.159;rough=.34+.11*grain.b+.18*oxide;
 }else if(abs(a-.575)<.013){
  let glimmer=.13*pow(sat(dot(n0,v)),8.);
  mat*=.915+.19*grain.r;
  rough=.156;metal=.35;
  h=.00068*grain.r;
  light=pigment(mat)*(.047+glimmer);
 }else if(abs(a-.61)<.024){
  light=vec3f(3.68,1.42,.253)*(.43+.696*max(.0,dot(n0,v)));
  rough=.15;
 }else if(abs(a-.88)<.03||abs(a-.74)<.034){
  metal=.68;rough=.29+.19*(grain.b-.5);
 }else if(abs(a-.855)<.012){
  // Roughcast stucco over a concrete base. Fine aggregate and faint vertical
  // desert wash under the edge of the roof.
  let cement=triplanar(mineral,p*vec3f(.67,.118,.67),n0);
  let spat=triplanar(mineral,p*1.87,n0);
  let pit=1.-smoothstep(.169,.316,spat.g+.159*(grain.r-.433));
  let dry=.828+.24*spat.g+.126*cement.r-.305*pit;
  mat*=mix(vec3f(.791,.713,.619),vec3f(1.022,1.041,1.021),sat(.36+cement.r))*dry;
  rough=.907;
  h=.004*spat.r+.003*grain.r+.008*cement.g-.0015*pit;
 }else if(abs(a-.8)<.028){
  let grit=triplanar(mineral,p*1.777,n0);
  let coarse=triplanar(mineral,p*.539,n0);
  let mottled=(grit.g-.47)*.842+(coarse.r-.51)*.38+(grain.b-.42)*.276;
  let bleached=smoothstep(.31,.79,board.r+.213*(coarse.g-.4));
  mat=mix(mat,mat*vec3f(1.117,1.041,.989),bleached*.77);
  let pock=1.-smoothstep(.225,.353,.7*grit.g+.3*grain.b);
  mat*=clamp(.899+1.27*mottled-.473*pock,.31,1.37);
  h=grain.r*.0011+.0027*grit.r+.0067*coarse.r;rough=.816;
 }else if(abs(a-.537)<.016){
  let tint=textureSample(loom,repeatSampler,i.uv*vec2f(7.91,9.48));
  let stitch=abs(fract(i.uv.y*3.)-.5);
  let nearby=1.-smoothstep(.03,.24,fwidth(i.uv.y)*103.);
  let thread=sin(842.2*i.uv.x)*cos(1631.15*i.uv.y);
  mat*=.716+.52*tint.g+.136*grain.g+.094*thread*nearby;
  h=tint.r*.00232+.00065*thread*nearby;
  rough=.831;
  light=.077*pigment(mat)*(.356+.644*sat(1.-dot(n0,v)));
 }else if(abs(a-.417)<.026){
  let spice=triplanar(mineral,p*.725,n0);
  mat*=.846+.179*grain.r+.135*spice.g;
  let wear=smoothstep(.64,.781,.46*grain.r+.43*spice.r+.16*board.r);
  mat=mix(mat,vec3f(.59,.413,.303),.68*wear);
  h=grain.g*.00064+spice.r*.0017-wear*.001;
  rough=.28+.37*wear;metal=.16;
 }else if(abs(a-.377)<.012){
  mat=mix(mat,vec3f(.195,.252,.271),.49);
  rough=.156;metal=.438;
 }
 let n=relief(p,n0,h,.86);let vis=seeSun(p,n0);let color=pigment(mat);
 let ray=env(n,v,m.bounce);
 var lit=irradiance(p,n,color,vis,m,1.-.49*metal);
 lit+=metal*ray*color*.681;
 lit+=spec(n,v,u.sun.xyz,rough,mix(vec3f(.033),color,metal))*vec3f(4.62,3.16,1.93)*vis*(1.-u.track.y*.763);
 if(abs(a-.417)<.026){
  let grazing=pow(1.-sat(dot(n,v)),3.);
  let enamel=pow(sat(dot(n,safeUnit(v+u.sun.xyz))),85.)*.51*vis;
  lit+=ray*(.019+.28*grazing)+enamel*vec3f(1.,.777,.599);
 }
 if(abs(a-.377)<.012){lit=mix(lit,ray*(.551+.619*pow(1.-sat(dot(n,v)),3.)),.63);}
 return vec4f(haze(p,lit*(.427+.606*i.open.x)+light),1.);
}
@fragment fn campGlass(i:Out)->@location(0)vec4f{
 let v=safeUnit(u.eye.xyz-i.world);
 let nv=dot(i.n,v);if(nv<0.){discard;}
 let rim=pow(1.-sat(nv),4.);
 let ray=reflect(-v,i.n);
 if(i.kind==11u){
  // Reflect the actual cut of the skyline. The light atlas stores the height of the
  // first surface seen from overhead as well as the sky occlusion at that surface.
  let nz=normalize(i.n);
  var hit=vec3f(.0);
  var touched=.0;
  var t=5.1;
  for(var j=0u;j<23u;j++){
   let q=i.world+ray*t;
   let uv=(q.xz-u.rect.xy)/u.rect.z*.5;
   let info=textureSampleLevel(field,linearSampler,uv+vec2f(.0,.5),0.);
   let top=info.y*u.range.x+u.rect.w;
   if(top>q.y-.13){
    let cap=textureSampleLevel(field,linearSampler,uv+vec2f(.5,.0),0.);
    let rock=smoothstep(.66,3.41,(info.y-info.x)*u.range.x);
    hit=mix(vec3f(.113,.081,.054),vec3f(.31,.149,.066),rock)*(.312+.754*info.a)+.26*cap.rgb*cap.rgb;
    touched=1.-smoothstep(85.,180.,t);
    break;
   }
   t+=1.1+.162*t;
  }
  let sky=sunrise(ray);
  let light=smoothstep(-.32,.21,ray.y);
  let base=mix(vec3f(.091,.067,.045),sky,light);
  let gleam=mix(base,hit,touched);
  let dim=clamp(.02+.445*length(i.uv.y-.5),.0,.31);
  let shade=vec3f(.014,.024,.022)+gleam*vec3f(.403,.454,.472)*(.344+rim+.28*dim);
  return vec4f(haze(i.world,shade),.76+.192*rim);
 }
 let glint=pow(sat(dot(ray,normalize(vec3f(.61,.43,.343)))),152.);
 let catchlight=pow(sat(dot(ray,normalize(vec3f(-.5,.633,.41)))),59.);
 let tint=select(vec3f(.75,.682,.557),vec3f(.126,.262,.469),i.kind==28u);
 let shade=mix(tint,vec3f(.834,.907,.958),.62*rim+.27*glint)+vec3f(1.8,1.764,1.7)*catchlight;
 let alpha=select(.238,.022,i.kind==28u)+.179*rim+.74*glint+.68*catchlight;
 return vec4f(haze(i.world,shade),sat(alpha));
}

// Design language of the trail. Sun-bleached grus and shelly quartz take on different
// amounts of shadow at the lip, in a compacted tire groove, and on the hardpan.
fn sandWash(i:Out,v:vec3f,normal:vec3f,light:Light)->vec3f{
 let p=i.world/1.62;
 let uv=p.xz;
 let m=textureSample(mineral,repeatSampler,uv*.031);
 let wash=textureSample(mineral,repeatSampler,uv*.112+vec2f(.513,.02)+.082*m.r);
 let dust=textureSample(mineral,repeatSampler,uv*.221+.041*m.r);
 let chip=textureSample(mineral,repeatSampler,uv*.827+vec2f(.794,.101));
 let crumb=textureSample(mineral,repeatSampler,uv*2.534+.025*chip.r);
 let grain=textureSample(mineral,repeatSampler,uv*5.924);
 let fold=textureSample(mineral,repeatSampler,(vec2f(uv.x*.745+uv.y*.65,uv.y*.745-uv.x*.65)*vec2f(.334,.108))+.058*m.r);
 let dune=.651*(wash.g-.488)+.742*(dust.g-.487)+.329*(m.r-.527)+.392*(chip.a-.441);
 let scatter=.37*(crumb.a-.452)+.295*(grain.a-.451)+.374*(dust.a-.437)+.51*(fold.g-.49);
 let end=i.ink.x*7.-3.5;
 let path=1.-smoothstep(-.5,.467,end+1.619*(dust.r-.501)+.829*(chip.r-.48)+.606*(m.r-.52));
 let shoulder=1.-smoothstep(-.78,1.971,i.uv.x+1.6*(m.r-.53)+.45*(chip.g-.49));
 let sealed=1.-smoothstep(-.057,.188,i.uv.x+(.416*dust.r+.321*chip.g+.117*grain.g-.435));
 let broken=1.-smoothstep(.014,.161,abs(end+.5*(wash.r-.53)+.376*(chip.r-.5)));
 let gravel=smoothstep(.037,.468,.2*(1.-path)+.412*i.ink.g+.622*(wash.a-.392)+.794*(chip.a-.474)+.25*(m.r-.52));
 let tint=mix(vec3f(.384,.229,.147),vec3f(.539,.342,.207),path);
 var base=mix(tint,vec3f(.615,.468,.343),.52*gravel+.41*shoulder);
 base=mix(base,vec3f(.265,.158,.124),.54*i.ink.g*(1.-path));
 let wind=base*clamp(1.038+1.29*dune+1.178*scatter*(.68+.406*gravel)-.076*broken-.066*path,.26,1.69);
 let q=abs(i.uv.y);
 let rub=(1.-smoothstep(.024,.282,abs(abs(q-1.779)-.727)))*i.ink.b;
 let line=1.-smoothstep(.044,.079+min(.49,fwidth(q)*.5),abs(q-.114));
 let edge=1.-smoothstep(.045,.073+min(.49,fwidth(q)*.5),abs(q-3.396));
 var asphalt=vec3f(.074,.068,.071)*max(.352,.993+scatter*1.78+1.387*dune-.193*rub+.389*gravel+.189*(grain.r-.51));
 let along=dot(uv-vec2f(-4.084,-23.325),vec2f(-.7936,.6084));
 let zebra=(1.-smoothstep(1.48,1.56,abs(along)))*(1.-smoothstep(3.63,3.69,q))*(1.-smoothstep(.175,.209+min(.42,fwidth(q)*.5),abs(fract(.5+q/.814)-.5)*.814));
 let paint=1.-smoothstep(.093,.198,abs(.489-crumb.g)+.264*abs(.47-dust.g));
 let main=i.ink.b*smoothstep(4.,6.2,length(uv-vec2f(-773.24,625.31)));
 asphalt=mix(asphalt,vec3f(.981,.602,.095),main*line*(.769+.173*paint)*smoothstep(1.64,1.735,abs(along)));
 asphalt=mix(asphalt,vec3f(.784,.748,.654),main*max(zebra,edge)*(.677+.244*paint));
 var mat=mix(wind,asphalt,sealed);
 let dirty=mix(.0,.36,sealed);
 let close=1.-smoothstep(13.,62.,length(i.world-u.eye.xyz));
 let uvMark=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let seen=1.-smoothstep(.388,.496,max(abs(uvMark.x-.5),abs(uvMark.y-.5)));
 let print=textureSampleLevel(wheelPrint,linearSampler,uvMark,0.).rgb*seen;
 mat*=1.-(.18+.084*sealed)*print.r-.261*print.b+.074*print.g;
 let detail=.029*dust.r+.0093*chip.r+.0027*crumb.r+.0009*grain.g+.017*fold.r+.011*gravel-.0036*print.r;
 let slope=1.271*(textureSample(slopeMap,repeatSampler,uv*.221+.041*m.r).rg-.501961)+1.376*(textureSample(slopeMap,repeatSampler,uv*.827+vec2f(.794,.101)).rg-.501961)+.83*(textureSample(slopeMap,repeatSampler,uv*2.534+.025*chip.r).rg-.501961);
 let n=inclined(relief(p,normal,detail,.47*(1.-.626*sealed)),vec3f(slope.x,.0,slope.y)*(.92-.593*sealed));
 let vis=seeSun(i.world,normal);
 let shade=mix(.224,1.,smoothstep(.036,.961,i.ink.a));
 let contact=wheelShadows(i.world);
 var rgb=irradiance(i.world,n,mat,vis,light,shade);
 rgb+=spec(n,v,u.sun.xyz,.914-.14*chip.g-.152*sealed,vec3f(.034))*vis*vec3f(2.84,1.89,1.31);
 rgb+=mat*vec3f(.017,.032,.084)*(1.-vis);
 return rgb*contact.x;
}

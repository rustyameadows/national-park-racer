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
 let skyUV=vec2f(.5+az/6.283185,clamp(d.y,.002,.998));
 let fieldRay=select(textureSampleLevel(field,repeatSampler,skyUV,.01).rgb,
  textureSampleLevel(dawn,repeatSampler,skyUV,.01).rgb,u.art.w>.5);
 let shade=mix(vec3f(.373,.286,.367),vec3f(.337,.389,.604),smoothstep(.08,.53,d.y));
 let lower=mix(vec3f(.872,.612,.483),vec3f(.634,.408,.446),west);
 let color=fieldRay.b*shade+fieldRay.g*lower*.541+
  fieldRay.r*vec3f(1.84,.807,.327)*(.992+1.03*west+1.1*exp(-dist*9.));
 sky=mix(sky,sky*(1.-fieldRay.b)+color,smoothstep(.01,.249,d.y)*.62+.304);
 sky+=vec3f(6.8,3.57,1.36)*exp(-dist*37.)+vec3f(28.,19.,11.)*(1.-smoothstep(.013,.015,dist));
 if(u.site.x!=0.){
  let vapor=mix(vec3f(.144,.351,.709),vec3f(.061,.149,.423),zenith);
  let snowLight=fieldRay.r*vec3f(2.13,1.94,1.62)+fieldRay.g*vec3f(.62,.612,.608)+fieldRay.b*vec3f(.33,.42,.59);
  sky=mix(mix(vec3f(.64,.799,.94),vapor,air),vapor*(1.-fieldRay.b)+snowLight,smoothstep(.00,.16,d.y)*.8);
  sky+=vec3f(1.65,1.36,1.12)*exp(-dist*7.)+vec3f(20.,16.,12.)*exp(-dist*76.);
 }
 return mix(sky,vec3f(.47,.671,.83)+vec3f(.41,.443,.49)*sat(d.y)+vec3f(.48,.46,.399)*exp(-dist*2.),u.track.y*.69);
}
@fragment fn rockSky(@builtin(position) pos:vec4f)->@location(0) vec4f{
 let d=normalize(filmRay(pos.xy/u.range.yz));if(u.site.w>.5||u.weather.x>.5||u.weather.y>.5){return vec4f(sunrise(d),1.);}
 return vec4f(mix(sunrise(d),paintedSky(d),u.soil.w),1.);
}

// Each ring carries the class of the projected ESA/NHD texel. Use slope and
// exposure to separate granite faces from vegetation, preserving map scale.
// The close study and open park have separate atlases and sun probes.
// Use a continuous stripe and aggregate across both Park Boulevard joins.
// Position is always in the survey grid, even while using local coordinates.
fn boulevard(i:Out,p:vec3f,v:vec3f,way:texture_2d<f32>,lit:vec3f)->vec3f{
 if(u.art.w<.5){return lit;}
 let east=p.x>9936.;
 let offset=abs(p.xz-select(vec2f(9264.,2546.35),vec2f(10608.,1545.78),east));
 let span=max(offset.x,offset.y*.8);
 if(span>32.){return lit;}
 let uv=(p.xz-u.region.xy)/512.+.50048828125;
 let band=1.-smoothstep(.365,.48,max(abs(uv.x-.5),abs(uv.y-.5)));
 let a=textureSampleLevel(way,linearSampler,uv,0.)*255.;
 let gap=abs(32.*(a.r-128.)+(a.g-6.)*.125)/384.;
 let aa=clamp(.65*fwidth(gap),.019,.42);
 let transition=band*(1.-smoothstep(4.,32.,span));
 let tar=1.-smoothstep(3.69-aa,3.89+aa,gap);
 if(transition*tar<.001){return lit;}
 let chip=textureSample(mineral,repeatSampler,p.xz*.302);
 let sand=textureSample(mineral,repeatSampler,p.xz*1.91);
 let pepper=textureSample(mineral,repeatSampler,p.xz*4.14);
 let stripe=1.-smoothstep(.047-aa,.078+aa,abs(gap-.114));
 let edge=1.-smoothstep(.045-aa,.073+aa,abs(gap-3.396));
 let rubber=1.-smoothstep(.046,.38,abs(abs(gap-1.779)-.727));
 var color=vec3f(.083,.078,.081)*max(.35,1.02+.71*(chip.a-.455)+.89*(sand.r-.492)+.66*(pepper.g-.498)-.086*rubber);
 color=mix(color,vec3f(.981,.602,.095),stripe*(.811+.16*pepper.g));
 color=mix(color,vec3f(.784,.748,.654),edge*(.76+.195*pepper.g));
 let mark=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let prints=textureSampleLevel(wheelPrint,linearSampler,mark,0.).rgb;
 color*=1.+(-.24*prints.r+.067*prints.g-.22*prints.b)*(1.-smoothstep(.37,.488,max(abs(mark.x-.5),abs(mark.y-.5))));
 let n=relief(p,normalize(i.n),.016*chip.r+.005*chip.b+.003*sand.b,.426);
 let sun=seeSun(i.world,n);
 var light:Light;
 light.bounce=vec3f(.168,.096,.047);light.sky=1.;light.ao=.95;light.direct=sun;
 var l=irradiance(i.world,n,color,sun,light,.928);
 l+=vec3f(.052,.047,.043)*pow(1.-sat(dot(n,v)),4.)*sun*(.25+.28*chip.a);
 let signal=wheelShadows(i.world);
 return mix(lit,l*signal.x+returnLight(signal.z,.57*u.weather.x),transition*tar);
}

// Animated shorebreak follows the measured outer coast. The crest and
// retreating lace travel at different rates. Lake and river surfaces keep
// their local reflection and never receive the ocean treatment.
fn breakers(p:vec3f,v:vec3f,sea:f32,pond:vec3f,vis:f32,sky:f32)->vec3f{
 let t=u.track.x;
 let range=length(u.eye.xyz-(p*u.weather.w-u.art.xyz));
 let tint=textureSample(mineral,repeatSampler,p.xz*vec2f(.022,.0081)+t*vec2f(-.021,.001)).g;
 let swell=textureSample(mineral,repeatSampler,p.xz*vec2f(.056,.033)+t*vec2f(-.059,.011)).r;
 let frill=textureSample(mineral,repeatSampler,p.xz*vec2f(.16,.097)+t*vec2f(-.097,.0073)+.088*swell);
 let mist=textureSample(mineral,repeatSampler,p.zx*.876+t*vec2f(.023,-.087)).g;
 let depth=clamp(-sea,0.,360.);
 let storm=textureSample(mineral,repeatSampler,p.xz*vec2f(.012,.019)+t*vec2f(-.023,.011));
 let gust=textureSample(mineral,repeatSampler,p.zx*.127+t*vec2f(.017,-.023)).r;
 let phase=sea+2.73*sin(p.z*.039+2.7*tint)+.67*sin(p.z*.28)+9.41*(tint-.49)+1.713*(swell-.51)
            +3.24*sin(.077*sea-.19*t+.035*p.z)+1.66*frill.a;
 let crest=sin(phase*.319-t*1.256+.487*sin(.049*p.z));
 let wash=sin(phase*.566-t*1.19+1.714*frill.g);
 let a=smoothstep(.51,1.21,crest+.83*(swell-.5)+.97*(frill.r-.456)+1.11*(gust-.49));
 let b=smoothstep(.384,1.17,wash+.55*(frill.g-.51)+.39*(mist-.514));
 let wet=1.-smoothstep(.13,6.4,depth+3.8*frill.a+3.17*(swell-.289));
 let gusts=smoothstep(.21,.694,.79*storm.g+.75*storm.r+.61*swell-.57);
 let band=smoothstep(.32,.74,sin(depth*.082-1.8*storm.r-.49*t)*.41+.38)+.21;
 let envelope=(1.-smoothstep(15.,107.,depth))*.43+smoothstep(53.,103.,depth)*(1.-smoothstep(98.,166.,depth))*.94;
 let peel=1.-smoothstep(240.,815.,range);
 let body=(1.-smoothstep(15.,205.,depth))*.48;
 let water=mix(vec3f(.033,.099,.14),vec3f(.062,.214,.217),tint+.17*wash+.18*storm.r);
 let washColor=water*(.55+.45*sky+.22*vis)*(.968+.147*crest+.316*(frill.g-.541));
 let surf=mix(pond,washColor,peel*(.47+body*.67)*smoothstep(-.26,5.4,depth));
 let froth=sat((.92*a+.78*b+.16)*envelope*(.53+band*.74)*(.14+1.05*gusts)+.77*wet+.27*(mist-.472)+.079*(sin(p.x*.67+t*.73)+1.));
 let lace=smoothstep(.083,.837,froth+.497*(swell-.5)+.43*(frill.g-.48)+.34*(gust-.51));
 let foam=vec3f(.852,.916,.849)*(.573+.328*sky+.156*vis)*(.758+.558*frill.g);
 let scale=select(1.,.27,u.site.w>.5);
 return mix(surf,foam*scale,lace*.955*peel);
}

// Slate shingle at Rialto. At kart height the large dark cobbles, pale
// chips and wet interstices can all occupy one ordinary detail texel.
// Work near the local origin with a 512-unit repeating seed, so a rebase
// never moves a pebble. Filter the relief out beyond the contact area.
fn beachStones(groundPos:vec2f,dist:f32)->vec2f{
 let warp=vec2f(sin(groundPos.y*5.+sin(groundPos.x*3.)),cos(groundPos.x*6.+.53*groundPos.y));
 let q=(groundPos+.051*warp)*vec2f(10.,14.);
 let cell=floor(q);
 var best=1.;var tone=.5;var tangent=vec2f(0.);
 for(var j=-1;j<=1;j++){for(var k=-1;k<=1;k++){
  let d=vec2f(f32(k),f32(j));
  let site=fract((cell+d)/512.)*512.;
  let point=.03+.94*vec2f(hash(site),hash(site+31.76));
  let diff=fract(q)-d-point;
  let seed=hash(site+vec2f(11.,37.));
  let size=.57+1.23*seed;
  let r=(sq(diff.x)*size+sq(diff.y)/size)*(.61+.78*hash(site+105.37));
  if(r<best){best=r;tone=seed;tangent=diff;}
 }}
 let cover=1.-smoothstep(.054,.209,best);
 let rim=1.-smoothstep(.18,.335,best);
 let flat=1.-smoothstep(.11,.21,best);
 let shape=cover-.36*dot(tangent,vec2f(1.51,-.44))*rim;
 let stone=sat(.24+.758*(tone-.27)+.43*(shape-.44));
 let energy=mix(.761,1.134,smoothstep(.08,.68,tone))+.41*flat-.82*best;
 return mix(vec2f(.45,1.),vec2f(stone,energy),.657*(1.-smoothstep(3.4,15.,dist)));
}

// A local exterior light at each portal falls away to a string of warm
// luminaires. All fans, stone cuts, bays, curbs and lamps are geometry.
fn underground(i:Out,q:vec3f,v:vec3f,normal:vec3f)->vec3f{
 let b=bore(q);
 let dist=length(i.world-u.eye.xyz)/u.weather.w;
 let a=i.ink.a;
 let g=triplanar(mineral,q*.173,normal);
 let mottled=triplanar(mineral,q*vec3f(.043,.113,.081)+g.g*.017,normal);
 let grain=triplanar(mineral,q*.997,normal);
 var color=pigment(i.ink.rgb);
 var n=normal;
 let salts=triplanar(mineral,q*vec3f(.67,.058,.73),normal);
 let worn=.36*(g.g-.46)+.57*(mottled.r-.45)+.31*(grain.r-.52);
 var sheen=.12;
 if(a<.048){
  let z=abs(b.z);
  let aa=clamp(.62*fwidth(z),.011,.41);
  let yellow=1.-smoothstep(.055-aa,.059+aa,abs(z-.142));
  let white=1.-smoothstep(.058-aa,.06+aa,abs(z-3.26));
  let tires=exp(-sq((abs(z-1.73)-.686)*4.1));
  color=vec3f(.106,.099,.096)*max(.47,1.+worn+.55*(grain.g-.47)-.148*tires);
  color=mix(color,vec3f(.936,.621,.096),yellow*min(.84,.081/aa)*(.76+.23*grain.g));
  color=mix(color,vec3f(.884,.873,.81),white*min(.89,.084/aa));
  color*=.72+.28*smoothstep(.0,.65,3.667-z);
  n=inclined(n,mineralSlope(q*1.061,n)*.29);
  sheen=.173+.124*tires;
 }else if(a<.245){
  color*=.84+.202*grain.g+.217*(g.g-.5);
  sheen=.419;
 }else if(a<.41){
  let joints=abs(fract(b.x/3.0671)-.5);
  let board=abs(fract(atan2(b.y-1.52,-.29-b.z)*11.2)-.5);
  let seamline=abs(fract(b.z*1.93)-.5);
  let barrel=(1.-smoothstep(.009,.024,joints))+.76*(1.-smoothstep(.023,.097,board));
  let seams=select(.69*(1.-smoothstep(.015,.047,seamline)),barrel,b.w>.01);
  let damp=smoothstep(.54,.77,mottled.g+.314*grain.r-.12)*.48;
  color*=max(.23,.82-damp+worn+.234*g.r-.346*seams*(1.-smoothstep(13.,59.,dist)));
  if(b.w<.5){
   let wash=smoothstep(.32,.76,salts.g+.31*(grain.r-.41)+.4*(mottled.r-.56));
   let drain=.79*smoothstep(1.43,8.18,b.y)+.16;
   let lines=1.-smoothstep(.008,.022,abs(fract(b.y*1.53)-.5));
   let foot=1.-smoothstep(-.12,.582,b.y+.23*grain.r);
   color*=clamp(.924-.43*wash*drain*drain-.56*foot+.4*(grain.r-.46)-lines*.126,.227,1.142);
   color*=mix(vec3f(1.),vec3f(.765,.817,.673),wash*drain);
  }
  n=inclined(n,mineralSlope(q*.819,n)*.125);
 }else if(a<.72){
  let chisel=.842*g.g+.294*mottled.r+.183*grain.g;
  color*=max(.24,.933+.39*(grain.g-.43)+1.36*(chisel-.635));
  n=inclined(n,mineralSlope(q*.46,n)*.51);
  n=relief(q,n,chisel,.124);
  if(b.w<6.21){
   let speck=smoothstep(.36,.79,1.45*g.r+.34*grain.g+.62*salts.g-.674);
   let runoff=smoothstep(.217,.832,salts.r+.351*(mottled.r-.47));
   let trace=sin(2.3*b.y+b.z*.512+15.*mottled.r+4.29*g.r+.963*grain.r);
   let joint=(1.-smoothstep(.0,.083,.99-trace))*smoothstep(.58,.84,g.r+.28*grain.r);
   color*=clamp(.772-.267*runoff+.46*speck+.307*(grain.r-.451)-.334*joint,.121,1.34);
   color=mix(color,color*vec3f(.79,.866,.696),smoothstep(.45,.91,salts.g-.34*(speck-.42)));
  }
  color*=mix(vec3f(.714,.779,.832),vec3f(1.11,1.04,.953),smoothstep(.23,.71,mottled.r));
 }else{
  return vec3f(6.24,4.18,1.92);
 }
 let bulb=fixture(b);
 let delta=vec3f(-bulb*.9976+.069*(b.z+.29),5.365-b.y+.05*bulb,-b.z-.29-.069*bulb);
 let bulbDir=safeUnit(delta);
 let lambert=sat(dot(n,bulbDir));
 let ramp=1.-smoothstep(4.93,9.21,abs(bulb));
 let lamp=22.61*lambert/max(4.,4.+dot(delta,delta))*smoothstep(.0,1.3,b.y+.68)*ramp;
 let bounce=.7+.3*n.y;
 let pools=exp(-sq(bulb*.235));
 let toe=1.-smoothstep(.01,.61,b.y);
 let ao=1.-.55*toe*smoothstep(3.16,4.5,abs(b.z+.29));
 var l=color*(vec3f(.163,.157,.201)*bounce+vec3f(.146,.101,.052)*pools+lamp*vec3f(1.56,1.052,.521))*ao;
 l+=pow(sat(dot(reflect(-v,n),bulbDir)),14.)*sheen*vec3f(1.39,.91,.531)*lambert*ramp;
 let portal=1.-smoothstep(-1.61,14.8,b.w);
 if(portal>.0){
  let axis=select(1.,-1.,b.x<643.);
  let east=vec3f(.9976,.0,.06917)*axis;
  let light=.246+.36*(1.+n.y)+.643*sat(dot(n,east));
  let sky=mix(vec3f(.435,.526,.778),vec3f(.122,.177,.36),u.site.w);
  let sun=sat(dot(n,u.sun.xyz))*(1.-u.track.y)*(1.-u.site.w)*seeSun(i.world,n);
  let open=color*(light*sky+vec3f(1.836,1.347,.858)*sun);
  let tunnelShade=smoothstep(-.32,.81,b.w)*smoothstep(.17,1.6,5.89-b.y+1.6);
  let away=1.-smoothstep(-8.,7.4,bore((u.eye.xyz+u.art.xyz)/u.weather.w).w);
  l=mix(l,open,portal*portal)*(1.-.764*away*tunnelShade);
 }
 if(a<.07){
  let poolLight=wheelShadows(i.world);
  l=l*poolLight.x+returnLight(poolLight.z,.131);
 }
 let air=1.-exp(-.00217*max(.0,dist-11.));
 return mix(l,vec3f(.168,.163,.181),air);
}
// Faded dividers. Segment ends are surveyed in the same local metres as
// the pavement. The extent across each bay is signed toward the lane.
fn bays(p:vec2f,start:vec2f,end:vec2f,count:f32,depth:f32,slant:f32,grad:vec4f)->f32{
 let axis=end-start;
 let l=length(axis);
 let unit=axis/l;
 let offset=p-start;
 let side=dot(offset,vec2f(-unit.y,unit.x))*sign(depth);
 if(side<0.||side>abs(depth)){return 0.;}
 let dir=unit-slant*sign(depth)*vec2f(-unit.y,unit.x);
 let pixel=clamp((abs(dot(grad.xy,dir))+abs(dot(grad.zw,dir)))*.54,.009,.45);
 let u=dot(offset,unit)-side*slant;
 let gap=l/count;
 let d=abs(u-gap*clamp(round(u/gap),0.,count));
 return (1.-smoothstep(.043-pixel,.058+pixel,d))*min(1.,.112/pixel);
}
// Approach paint follows the curve out of the existing centreline.
// The low concrete aprons extend a little beyond the shade decks.
fn thinLine(d:f32,r:f32,pixel:f32)->f32{
 return (1.-smoothstep(r-pixel,r+pixel,abs(d)))*min(1.,r*1.53/pixel);
}
fn plazaMark(xz:vec2f,t:vec2f,grad:vec4f,base:vec3f,age:f32,grit:f32)->vec3f{
 let axis=vec2f(t.y,-t.x);
 let q=vec2f(dot(xz,t),dot(xz,axis));
 let e=vec4f(dot(grad.xy,t),dot(grad.xy,axis),dot(grad.zw,t),dot(grad.zw,axis));
 let dx=clamp(.56*(abs(e.x)+abs(e.z)),.008,.46);
 let dz=clamp(.56*(abs(e.y)+abs(e.w)),.008,.56);
 let a=q.x;let b=q.y;
 let curb=smoothstep(-79.,-38.,b)*(1.-smoothstep(21.,68.,b));
 let seam=thinLine(abs(fract((b+.418)/3.76)-.5)*3.76,.012,dz);
 let scored=thinLine(abs(fract((a+1.)/3.755)-.5)*3.755,.011,dx);
 let apron=max(max(-1.-a,a-12.85),max(-15.59-b,b-14.58));
 let carport=1.-smoothstep(-.06,.08,apron);
 let concrete=vec3f(.408,.373,.332)*(.68+.42*grit+.774*base.r)*(1.-.375*max(seam,scored));
 var asphalt=mix(base*1.138,concrete,carport);
 let yellow=mix(.945,-1.,smoothstep(-65.,-46.,b))+
  1.904*smoothstep(24.,46.,b);
 let leftStripe=thinLine(abs(a-yellow)-.132,.06,dx);
 let white=vec3f(.749,.732,.659);
 let ochre=vec3f(.893,.487,.039);
 let split=(1.-smoothstep(-62.27,-62.14,b))+smoothstep(40.,40.14,b);
 asphalt=mix(asphalt,ochre,leftStripe*age*split);
 let opening=sat((b+62.24)/15.62);
 let stripes=thinLine(abs(a-yellow)-(.227+1.415*opening),.083,dx);
 let inside=step(abs(a-yellow),.227+1.415*opening);
 let hatch=thinLine((fract((b-abs(a-yellow)*.48)/1.9)-.5)*1.9,.097,dz);
 var paint=max(stripes,inside*hatch)*step(-62.23,b)*step(b,-45.51);
 let sep=5.085+1.419*opening;
 let entrance=thinLine(a-sep,.074,dx)*step(-61.,b)*step(b,-46.);
 paint=max(paint,entrance);
 let edge=thinLine(a+6.988,.064,dx)*step(-32.,b)*step(b,27.);
 paint=max(paint,edge);
 let staff=bays(q,vec2f(-20.9,-24.1),vec2f(-20.9,5.77),9.,-4.878,.539,e);
 let entryMark=thinLine(a+11.48,.053,dx)*step(-24.87,b)*step(b,5.77);
 let crosswalk=thinLine((fract((a-.064)/.826)-.5)*.826,.224,dx)*
  step(-20.61,a)*step(a,.01)*step(abs(b-1.1),1.191);
 paint=max(paint,max(staff,max(crosswalk,entryMark)));
 // Return to the highway edge markings as the bypass diverges.
 let outer=abs(a-.94-1.981*curb)-3.26-11.003*curb;
 paint=max(paint,thinLine(outer,.059,dx)*smoothstep(24.,49.,abs(b+8.)));
 return mix(asphalt,white,clamp((.453+.853*age)*paint,0.,1.));
}
// Long, narrow road stencil as seen from the incoming lane. Draw from
// distances to the skeleton of each stroke so it can wear with the tar.
fn paintedSegment(p:vec2f,a:vec2f,b:vec2f)->f32{
 let dir=b-a;
 return length(p-a-dir*sat(dot(p-a,dir)/dot(dir,dir)));
}
// Angled stalls flank a break in the row at the Bajada trailhead.
// Preserve a clear aisle beside the two blue wheelchair markings.
fn bajadaPaint(p:vec2f,grad:vec4f,base:vec3f,age:f32)->vec3f{
 let px=clamp(.61*(length(grad.xy)+length(grad.zw)),.012,.516);
 let q=vec2f(p.x-.035*p.y,p.y);
 let white=max(bays(q,vec2f(-.28,-26.7),vec2f(-.28,-13.5),4.,5.12,.66,grad),
               bays(q,vec2f(-.28,10.36),vec2f(-.28,26.86),5.,5.12,.66,grad));
 let slope=q.y+.66*(q.x+.28);
 let rim=thinLine(q.x+.356,.056,px)*max(step(10.36,slope)*step(slope,26.86),step(-26.7,slope)*step(slope,-13.5));
 var out=mix(base,vec3f(.887,.854,.748),max(white,rim)*age);
 let blue=vec3f(.019,.09,.487);
 let line=min(abs(slope+13.5),abs(slope-10.36));
 let side=abs(q.x+2.73);
 if(line<3.7&&side<2.53){
  let border=max(thinLine(side-2.3,.087,px),thinLine(line-3.285,.09,px));
  let aisle=max(abs(line-1.615)-1.62,side-2.316);
  let inside=select(0.,1.,(slope< -9.7&&slope> -13.5)||(slope>7.05&&slope<10.36));
  let hatching=thinLine(fract(.967*(q.y-.43*q.x))-.5,.066,px)*step(aisle,.0);
  out=mix(out,blue,max(border,hatching)*inside*age);
 }
 let d=select(q-vec2f(-3.19,-13.23),q-vec2f(-3.19,13.94),q.y>0.);
 let st=vec2f(.554*d.x+.832*d.y,-.832*d.x+.554*d.y);
 let tile=max(abs(st.x),abs(st.y));
 if(tile<1.38){
  let shape=1.-smoothstep(.921-px,.921+px,tile);
  let hoist=st-vec2f(-.212,.216);
  let rimRing=select(9.,abs(length(hoist)-.464),hoist.x< -.113||hoist.y>.067);
  let back=paintedSegment(st,vec2f(-.171,-.357),vec2f(-.073,.064));
  let seat=paintedSegment(st,vec2f(-.083,.064),vec2f(.346,.064));
  let foot=paintedSegment(st,vec2f(.346,.064),vec2f(.554,.514));
  let tip=paintedSegment(st,vec2f(.554,.514),vec2f(.686,.448));
  let elbow=paintedSegment(st,vec2f(-.149,-.223),vec2f(.251,-.223));
  let stripes=thinLine(min(min(foot,back),min(tip,min(elbow,min(seat,rimRing)))),.069,px);
  let head=1.-smoothstep(.163-px,.163+px,length(st-vec2f(-.224,-.584)));
  out=mix(out,mix(blue,vec3f(.976,.938,.803),max(head,stripes)),shape*age);
 }
 return out;
}

fn stopMark(st:vec2f,pixel:f32)->f32{
 let t=st*vec2f(2.,.849);
 let dx=t.x-1.51;
 let arc=abs(length(vec2f(max(0.,abs(t.x-.486)-.083),max(0.,abs(t.y)-.567)))-.257);
 let r=abs(abs(t.y-.433)-.387);
 let p=min(max(abs(dx+.269),abs(t.y)-.812),
        max(-dx+.047,abs(length(vec2f(dx-.041,t.y-.433))-.377)));
 let end=max(abs(dx+.114)-.171,r);
 let bar=min(max(abs(t.y-.803),abs(t.x+.532)-.375),max(abs(t.x+.532),abs(t.y)-.819));
 let sx=t.x+1.481;
 let left=abs(length(vec2f(max(abs(sx)-.063,0.),max(abs(t.y-.403)-.187,0.)))-.212);
 let right=abs(length(vec2f(max(abs(sx)-.063,0.),max(abs(t.y+.403)-.187,0.)))-.212);
 let a=max(left,min(sx+.045,.619-t.y));
 let b=max(right,min(-sx+.045,t.y+.619));
 let d=min(min(bar,arc),min(min(a,b),min(p,end)));
 return thinLine(d,.084,pixel);
}
fn northMark(xz:vec2f,grad:vec4f,base:vec3f,age:f32)->vec3f{
 let right=vec2f(-0.999559860,0.029666244);
 let up=vec2f(right.y,-right.x);
 let q=vec2f(dot(xz,right),dot(xz,up));
 let aa=vec4f(dot(grad.xy,right),dot(grad.xy,up),dot(grad.zw,right),dot(grad.zw,up));
 let dx=clamp(.55*(abs(aa.x)+abs(aa.z)),.008,.46);
 let dy=clamp(.55*(abs(aa.y)+abs(aa.w)),.008,.46);
 let y=q.y;let x=q.x;
 let fork=smoothstep(-39.1,-12.21,y)*(1.-smoothstep(13.33,40.7,y));
 let offset=clamp(-.231-.005*y,-.43,.044)*(1.-fork);
 let join=abs(x-offset);
 let side=sign(x-offset);
 let split=1.989*fork;
 let double=thinLine(abs(join-split)-.151,.052,dx);
 let shoulder=thinLine(join-split-3.293,.056,dx);
 let white=vec3f(.883,.83,.745);
 let ochre=vec3f(.939,.535,.04);
 var t=mix(base,ochre,double*age);
 var mark=shoulder;
 let end=y*side;
 if(join>2.031&&join<5.251){
  let across=thinLine(end+2.247,.181,dy);
  mark=max(mark,across);
  if(abs(end+4.315)<1.34){
   let label=stopMark(vec2f((join-3.65)*.814,end+4.315),max(dx*1.6,dy));
   mark=max(mark,label);
  }
 }
 if(join>split+.195&&join<split+3.25){
  let gap=min(abs(end+23.39),abs(end+33.47));
  let strips=step(gap,1.32)*thinLine(fract(gap/.48+.5)*.48-.24,.07,dy);
  t=mix(t,vec3f(.249,.224,.201),strips*age);
 }
 let west=bays(q,vec2f(12.58,4.914),vec2f(10.55,16.234),4.,4.443,.082,aa);
 mark=max(mark,west);
 return mix(t,white,mark*min(1.,.14+age));
}
// Parking stripes at Hurricane Ridge follow the arc of the turnout.
// Work from the same two aerial origins as the bounds in pullouts.js.
fn ridgePaint(p:vec2f,aa:vec4f)->f32{
 if(p.x<31200.){
  let q=p-vec2f(31055.,-12337.);
  let a=bays(q,vec2f(62.,51.),vec2f(61.,74.),8.,5.11,-.16,aa);
  let b=bays(q,vec2f(75.,26.),vec2f(64.,44.),7.,5.16,-.05,aa);
  let c=bays(q,vec2f(82.,42.),vec2f(77.,62.),7.,5.03,.08,aa);
  return max(a,max(b,c));
 }
 let q=p-vec2f(32406.,-11643.);
 var ink=0.;
 if(q.x<190.){
  ink=bays(q,vec2f(74.,133.),vec2f(127.,138.),4.,5.21,.0,aa);
  ink=max(ink,bays(q,vec2f(128.,138.),vec2f(153.,131.),9.,5.32,.0,aa));
  ink=max(ink,bays(q,vec2f(154.,131.),vec2f(181.,116.),11.,5.15,.0,aa));
  ink=max(ink,bays(q,vec2f(63.,153.),vec2f(111.,160.),16.,-5.57,.03,aa));
  ink=max(ink,bays(q,vec2f(158.,151.),vec2f(195.,126.),15.,-5.79,.02,aa));
 }
 if(q.x>177.&&q.x<321.){
  ink=max(ink,bays(q,vec2f(181.,116.),vec2f(213.,90.),14.,5.23,.0,aa));
  ink=max(ink,bays(q,vec2f(213.,90.),vec2f(236.,78.),9.,5.34,.0,aa));
  ink=max(ink,bays(q,vec2f(236.,78.),vec2f(268.,65.),12.,5.45,.0,aa));
  ink=max(ink,bays(q,vec2f(268.,65.),vec2f(300.,57.),11.,5.25,.0,aa));
  ink=max(ink,bays(q,vec2f(195.,126.),vec2f(230.,102.),15.,-5.16,.0,aa));
  ink=max(ink,bays(q,vec2f(230.,102.),vec2f(257.,90.),11.,-5.3,.0,aa));
  ink=max(ink,bays(q,vec2f(257.,90.),vec2f(309.,78.),19.,-5.41,.03,aa));
 }
 if(q.x>295.){
  ink=max(ink,bays(q,vec2f(300.,57.),vec2f(341.,56.),14.,5.28,.0,aa));
  ink=max(ink,bays(q,vec2f(341.,56.),vec2f(369.,62.),10.,5.41,.0,aa));
  ink=max(ink,bays(q,vec2f(369.,62.),vec2f(396.,72.),10.,5.31,.0,aa));
  ink=max(ink,bays(q,vec2f(396.,72.),vec2f(454.,105.),23.,5.32,.0,aa));
  ink=max(ink,bays(q,vec2f(394.,94.),vec2f(447.,123.),21.,-5.38,.0,aa));
 }
 return ink;
}
fn pulloutPaint(p:vec2f,aa:vec4f)->f32{
 if(abs(p.x-729.)<11.&&abs(p.y-2208.)<19.){
  return bays(p,vec2f(730.47,2193.),vec2f(725.54,2222.),11.,5.47,.0,aa);
 }
 if(abs(p.x-731.)<31.&&abs(p.y-2830.)<46.){
  let a=bays(p,vec2f(714.,2803.5),vec2f(732.5,2799.),7.,5.27,.0,aa);
  let b=bays(p,vec2f(713.5,2852.5),vec2f(710.5,2834.),7.,5.31,.0,aa);
  let c=bays(p,vec2f(751.,2825.),vec2f(753.,2846.),8.,5.2,.0,aa);
  let d=bays(p,vec2f(753.,2846.),vec2f(752.,2860.),5.,5.35,.0,aa);
  let e=bays(p,vec2f(726.,2818.),vec2f(729.4,2846.),6.,-10.44,.46,aa);
  return max(max(a,b),max(max(c,d),e));
 }
 if(abs(p.x-2473.)<48.&&abs(p.y-1758.)<48.){
  return bays(p,vec2f(2444.,1782.),vec2f(2486.,1731.5),22.,5.2,.04,aa);
 }
 if(abs(p.x-3254.)<72.&&abs(p.y-1311.)<18.){
  let a=bays(p,vec2f(3191.5,1300.),vec2f(3218.,1312.),11.,-5.4,.0,aa);
  let b=bays(p,vec2f(3218.,1312.),vec2f(3241.5,1321.),9.,-5.4,.0,aa);
  let c=bays(p,vec2f(3241.5,1321.),vec2f(3264.,1325.),8.,-5.4,.0,aa);
  let d=bays(p,vec2f(3264.,1325.),vec2f(3281.,1325.),6.,-5.4,.0,aa);
  let e=bays(p,vec2f(3281.,1325.),vec2f(3313.,1316.5),11.,-5.4,.0,aa);
  return max(max(a,b),max(max(c,d),e));
 }
 return 0.;
}
fn parking(q:vec3f,soil:vec3f,chips:f32)->vec3f{
 let p=q.xz-vec2f(-7707.3,3091.1);
 let upper=dot(p,vec2f(.214,-1.))-36.07;
 let edge=max(max(5.-p.x,upper),max(.83*(p.x-64.)-.555*(p.y+23.),p.y-3.-.00195*sq(p.x)));
 let v=vec2f(.68,.73);let w=vec2f(-.68,.73);
 let south=max(max(dot(p-vec2f(100.,53.),v),dot(vec2f(79.,20.)-p,v)),
  max(dot(p-vec2f(79.,20.),w)-15.,dot(vec2f(79.,20.)-p,w)-3.));
 let amount=1.-smoothstep(-.29,.03,min(edge,south)+.18*(chips-.46));
 let x=dot(p,vec2f(.977,.212));
 let row=max(max(-upper-9.4,upper+3.5),max(9.-x,x-45.5));
 let low=max(max(-upper-29.4,upper+24.1),max(16.-x,x-43.1));
 let z=min(row,low);
 let line=1.-smoothstep(.037,.079,abs(fract(x/2.81)-.5)*2.81);
 let box=max(abs(x-29.4)-12.,abs(upper+16.)-3.35);
 let cap=1.-smoothstep(-.29,.046,box);
 let base=textureSample(mineral,repeatSampler,q.xz*.228);
 let sand=textureSample(mineral,repeatSampler,q.xz*1.293);
 let variation=.669+.237*base.a+.671*(chips-.435)+.33*sand.r;
 let tar=vec3f(.119,.109,.104)*variation;
 let apron=mix(tar,vec3f(.31,.32,.31)*variation,cap);
 // Course the terrace in staggered stone flags.
 let u0=dot(p,vec2f(.943,.332));
 let paving=smoothstep(47.8,48.03,u0)+1.-smoothstep(-3.8,-3.45,upper);
 var tile=vec2f(.832*u0,1.516*dot(p,vec2f(-.332,.943)))+.014*(sand.r-.5);
 tile.x+=.49*(floor(tile.y)-floor(.5*tile.y)*2.);
 let joint=abs(fract(tile)-.5);
 let seam=max(joint.x,joint.y);
 let aa=clamp(fwidth(seam)*.69,.002,.296);
 let grout=(1.-smoothstep(.486-aa,.496+aa,seam));
 let dye=mix(vec3f(.216,.195,.173),vec3f(.314,.285,.257),hash(floor(tile)));
 let promenade=dye*max(.36,variation+.31*(sand.g-.48))*(.716+.28*grout);
 let shelf=mix(apron,promenade,sat(paving));
 let paint=(1.-smoothstep(-.07,.0,z))*line;
 return mix(soil,mix(shelf,vec3f(.632,.574,.482)*(.83+.49*chips),paint),amount);
}

@fragment fn country(i:Out)->@location(0) vec4f{
 let p=(i.world+u.art.xyz)/u.weather.w;
 if(u.art.w>.5){
  let core=i.world.xz/u.weather.w+vec2f(1056.,320.);
  if(all(core>vec2f(2.))&&all(core<vec2f(1342.,1214.))){discard;}
 }
 if(u.site.x==2.&&p.z>2978.&&p.z<3114.){
  let b=bore(p);
  if(b.w> -.21&&b.w<18.&&sq(b.z+.29)+sq(max(0.,b.y-1.52))<sq(4.72)){discard;}
 }
 let local=p.xz-u.trail.xy;
 if(all(local>vec2f(2.))&&all(local<vec2f(u.trail.z-2.))){discard;}
 let v=safeUnit(u.eye.xyz-i.world);
 let normal=normalize(i.n);
 let dist=length(u.eye.xyz-i.world);
 let close=1.-smoothstep(33.,248.,dist);
 let desert=u.site.x==0.;let coast=u.site.x==1.;
 let m=textureSample(mineral,repeatSampler,p.xz*.0037);
 let veins=triplanar(mineral,p*vec3f(.038,.017,.038)+.079*m.g,normal);
 let rock=triplanar(mineral,p*vec3f(.158,.095,.158)+.029*veins.r,normal);
 let fines=textureSample(mineral,repeatSampler,p.xz*.519);
 let grit=textureSample(mineral,repeatSampler,p.xz*2.017);
 let variation=sat(.54+1.32*(m.g-.5)+.84*(veins.r-.448)+.43*(rock.g-.49));
 let shelf=smoothstep(.43,.92,normal.y+.36*(veins.g-.49)+.103*(rock.g-.5));
 let farCover=smoothstep(124.,656.,dist);
 let window=p.xz-u.panorama.xy;
 let position=max(abs(window.x),abs(window.y));
 // The two shadow cascades share an atlas with road markings, and
 // their own projections in metres. Blue is the local relief signal.
 let cell=vec2f(256.5);
 let span=u.panorama.z;
 let lightUV=clamp(cell+window*.125,vec2f(.5),vec2f(511.5))/span;
 let hillUV=(vec2f(0.,512.)+clamp(cell+window*.03125,vec2f(.5),vec2f(511.5)))/span;
 let closeUV=(vec2f(512.,0.)+clamp(cell+window*.5,vec2f(.5),vec2f(511.5)))/span;
 let localLight=textureSampleLevel(regionalWay,linearSampler,lightUV,0.).ba;
 let highLight=textureSampleLevel(regionalWay,linearSampler,hillUV,0.).ba;
 let valleyLight=mix(localLight,highLight,smoothstep(1536.,1992.,position));
 let clarity=1.-smoothstep(6412.,8100.,position);
 let silhouette=2.*(valleyLight.x-.5)*clarity;
 let eclipse=(1.-valleyLight.y)*clarity*(1.-u.site.w)*smoothstep(16.,117.,dist);
 let atGround=(textureSampleLevel(regionalWay,linearSampler,closeUV,0.).ba-vec2f(.502))*
  (1.-smoothstep(412.,509.,position))*smoothstep(14.,66.,dist);
 let blotch=triplanar(mineral,p*.0127,normal);
 let canopy=clamp(.52*i.ink.r+.48*i.uv.y+.731*(blotch.r-.45)+.41*(m.g-.499),0.,1.);
 let forest=smoothstep(.19,.81,mix(i.ink.r,canopy,farCover*.747)+.482*(veins.g-.5)+.26*(rock.g-.451));
 let meadow=smoothstep(.11,.81,i.ink.g+.21*(veins.r-.51));
 let riparian=.56*forest+.44*meadow;
 let earth=mix(vec3f(.146,.092,.047),vec3f(.45,.243,.106),variation);
 let low=mix(vec3f(.143,.145,.092),vec3f(.36,.372,.097),variation);
 let duff=mix(vec3f(.052,.053,.017),vec3f(.147,.201,.061),variation);
 var flora=mix(mix(earth,low,meadow),duff,forest);
 let granite=mix(vec3f(.114,.109,.122),vec3f(.579,.508,.432),variation);
 let line=triplanar(mineral,p*vec3f(.195,.026,.195),normal);
 var exposed=granite*(.48+line.g);
 if(desert){
  let sand=mix(vec3f(.343,.172,.087),vec3f(.733,.469,.287),variation);
  flora=mix(sand,vec3f(.228,.221,.071),.444*riparian+.196*i.uv.y);
  exposed=mix(vec3f(.347,.231,.17),vec3f(.83,.579,.386),variation);
 }else if(coast){
  flora=mix(flora,mix(vec3f(.037,.056,.029),vec3f(.102,.162,.077),variation),.772*forest);
  exposed*=vec3f(.54,.62,.636);
 }else{
  let golden=mix(vec3f(.285,.145,.063),vec3f(.552,.336,.169),variation);
  flora=mix(flora,golden,.417*meadow);
  // Brown needle litter on the landing and in the mixed conifer stands.
  let groveDist=max(abs(p.x+2030.)-496.,abs(p.z-26834.)-168.);
  let grove=1.-smoothstep(-4.,176.,groveDist);
  let leafBed=mix(vec3f(.062,.033,.019),vec3f(.324,.185,.087),sat(variation+.51*(rock.g-.47)));
  flora=mix(flora,mix(leafBed,duff,.26*smoothstep(.45,.69,blotch.g)),grove*.952);
  exposed*=vec3f(.957,1.013,1.14);
 }
 let rockField=mix(.13,.78,smoothstep(.33,.79,i.uv.x))*select(1.,.11,desert);
 var color=mix(exposed,flora,shelf*(1.-rockField));
 // Outside individual tree range, keep the measured canopy texture and
 // granite clearings. Break the light with outcrop bands in ground metres.
 let highPass=textureSample(mineral,repeatSampler,(p.xz+.35*p.y)*.00198);
 let gullies=sat(.49+1.22*(blotch.g-.49)+.73*(highPass.g-.46)+.91*(veins.r-.474));
 let canopyTint=mix(vec3f(.011,.046,.028),vec3f(.179,.247,.067),gullies);
 let stoneHue=mix(vec3f(.157,.134,.133),vec3f(.751,.732,.654),gullies);
 let fieldColor=mix(stoneHue,canopyTint,sat(canopy*.97+forest*.56));
 let distantMix=mix(fieldColor,flora,sat(meadow*.78));
 let canyon=mix(mix(vec3f(.226,.102,.051),vec3f(.781,.51,.292),gullies),flora,.463);
 color=mix(color,select(distantMix,canyon,desert),farCover*.843);
 // Long faults and water stains follow the exposed walls. Cool shadows in
 // the bare Sierra use a different scale from the dry granite near the tire.
 let walls=triplanar(mineral,p*vec3f(.0089,.0038,.0137)+vec3f(.27,.68,.17)+.031*blotch.r,normal);
 let lean=triplanar(mineral,p*vec3f(.071,.029,.067)+walls.r*.082,normal);
 let fault=smoothstep(.163,.558,walls.r*.64+.36*lean.g);
 let slab=sat(.57+.98*(highPass.g-.49)+1.12*(walls.g-.505)+1.57*(blotch.g-.47)+.75*(veins.g-.47));
 let wallTone=mix(vec3f(.116,.112,.113),vec3f(.589,.529,.452),slab);
 let escarpment=smoothstep(.04,.52,1.-normal.y+.52*i.uv.x+.22*(lean.g-.51));
 let alpine=smoothstep(826.,1600.,p.y+98.*(highPass.r-.57));
 let cliff=select(.0,sat(.19*alpine+escarpment),u.site.x==2.)*(1.-sat(.86*forest+.813*meadow));
 color=mix(color,wallTone*(.643+.39*fault),cliff);
 // The upper four bits in each aerial sample carry exposed mineral
 // brightness. The lower four carry the measured crown density. Preserve
 // both, even when land-cover class changes at a coarser ring.
 let mid=smoothstep(82.,316.,dist)*(1.-smoothstep(3560.,7710.,dist));
 let bare=sat(1.62*i.open.x+.71*i.uv.x+.073*alpine+.313*(slab-.47));
 let forestEdge=sat(1.06*i.uv.y+.27*i.ink.r+.475*(blotch.g-.53)-.2*i.open.x);
 let stony=sat(.16+bare*.86+.11*escarpment+.42*(walls.r-.47));
 let slopeInk=mix(vec3f(.098,.094,.092),vec3f(.514,.465,.402),stony);
 let canopyShade=vec3f(.041,.074,.038)*(.723+.609*gullies);
 let bark=mix(slopeInk,slopeInk*vec3f(.72,.79,.81),.47);
 let breakUp=smoothstep(.16,.78,forestEdge+.18*(lean.g-.503)+.186*(veins.g-.47));
 let forestColor=mix(bark,canopyShade,breakUp);
 let broad=mix(forestColor,mix(vec3f(.192,.172,.049),canopyShade,breakUp),meadow*(1.-bare)*.67);
 let moguls=mix(wallTone*(.51+.49*fault),broad,sat(.34+1.26*forestEdge+.23*meadow));
 let sierra=mix(moguls,forestColor,sat(.73+slab*.46))*(.59+.729*slab+.386*(walls.g-.47));
 let ridge=mix(mix(vec3f(.156,.16,.124),vec3f(.319,.264,.147),gullies),canopyShade,breakUp);
 let cove=mix(mix(vec3f(.266,.163,.122),vec3f(.603,.396,.221),gullies),canyon,.55);
 color=mix(color,select(select(sierra,ridge,coast),cove,desert),mid*select(.878,.293,desert));
 color*=max(.284,1.+1.07*(rock.g-.49)+1.07*(fines.r-.5)+.413*(grit.a-.435));
 color*=1.+smoothstep(63.,312.,dist)*(.68*(lean.g-.462)+.37*(walls.r-.48)-.15*(1.-fault));

 // Low shrubs follow the two-metre observations. They give way to
 // broken rock and sparse dry gullies on the sloping sides of the wash.
 let reserve=clamp(1.-1.52*atGround.x+.559*atGround.y,.43,1.34);
 let islands=smoothstep(.394,.69,atGround.x+.61*(veins.r-.45)+.31*lean.g+.28*rock.r);
 let strata=clamp(.46+1.61*(highPass.g-.47)+.943*(walls.r-.47)+.462*silhouette,.0,1.);
 let ribs=abs(fract(.042*p.y+.392*walls.g+.23*blotch.r+.842*highPass.g+.116*lean.g)-.5);
 let lip=1.-smoothstep(.038,.132,ribs);
 let ledge=smoothstep(.026,.14,1.-normal.y+.059*silhouette)*farCover;
 let wearBand=mix(.547,1.197,strata)*(1.-.193*lip);
 let hue=select(vec3f(.172,.211,.097),vec3f(.212,.187,.062),desert);
 let bySlope=max(.33,.84+1.05*(walls.g-.425)+.828*(blotch.r-.457)+.754*(lean.r-.391));
 let mineralField=mix(vec3f(.194,.099,.076),vec3f(.556,.375,.211),strata);
 if(desert){
  let cuts=clamp(.57+.093*silhouette+.913*(veins.g-.481)+.617*(walls.g-.528)+.839*(blotch.g-.44),.08,1.);
  let band=mix(mineralField*wearBand,color*.983,cuts);
  color=mix(color,band,ledge);
  let divot=smoothstep(.567,.759,lean.r+.51*(blotch.g-.48)+.39*(veins.r-.47)+.27*(highPass.g-.53));
  let cluster=smoothstep(44.,235.,dist)*(1.-smoothstep(2010.,3716.,dist));
  color*=1.-.577*divot*cluster;
 }else{
  color*=mix(1.,.55+.384*wearBand+.206*bySlope,ledge);
 }
 color=mix(color*reserve,hue*(.35+.5*variation),islands*.62*smoothstep(22.,84.,dist));
 // Resolve the Sierra's very distant domes separately from the apron of
 // conifers. At this range the original 32 m cover samples must not show
 // as square blotches in a postcard. The fissures stay in surface metres.
 if(coast&&dist>440.&&p.x> -32000.){
  // Hurricane Hill looks across a succession of forested valleys, then
  // scree, lingering snow and the glaciated crest of the Olympic range.
  let source=(u.eye.xz+u.art.xz)/u.weather.w;
  let alpineWindow=1.-smoothstep(2310.,4470.,length(source-vec2f(31660.,-12555.)));
  let absolute=p.y+u.region.z;
  let strength=.918*alpineWindow*smoothstep(470.,2191.,dist)*smoothstep(112.,410.,absolute);
  let faultAxis=vec2f(.68*p.x+.46*p.z,-.11*p.x+.27*p.z+.76*absolute);
  let relief=cloudNoise(faultAxis*.0087+.52*blotch.r);
  let ledges=cloudNoise(faultAxis*vec2f(.026,.097)+.532*relief);
  let rough=cloudNoise(p.xz*.136+veins.r);
  let weathering=.527*(relief-.491)+.333*(ledges-.489)+.121*(rough-.492);
  let woods=mix(vec3f(.014,.032,.035),vec3f(.055,.117,.067),sat(.451+2.1*weathering+.14*normal.y));
  let tundra=mix(vec3f(.093,.147,.036),vec3f(.34,.345,.124),sat(.424+.721*weathering+.39*gullies));
  let line=smoothstep(1130.,1680.,absolute+354.*weathering-194.*normal.z);
  let wall=smoothstep(.089,.42,1.-normal.y+.123*weathering+.149*i.uv.x);
  let split=.42+.628*relief+.44*ledges+.21*(rough-.5);
  let shale=mix(vec3f(.077,.073,.082),vec3f(.262,.209,.168),sat(.617+.719*weathering));
  let crown=sat(.46*i.ink.r+.716*i.uv.y+.66*(1.-line)-.213*i.ink.g+.358*weathering);
  let hills=mix(tundra,woods,crown)*(1.+.38*weathering);
  let summit=mix(hills,shale*split,sat(wall+.61*line+.44*i.uv.x));
  let aspect=204.*normal.z+240.*(1.-normal.y);
  let ice=smoothstep(1760.,1943.,absolute-aspect+416.*weathering+179.*i.ink.a);
  let snowfield=vec3f(.875,.913,.974)*(.982+.218*weathering);
  color=mix(color,mix(summit,snowfield,ice),strength);
 }
 if(!coast&&!desert&&dist>700.){
  let mountainFace=smoothstep(700.,2080.,dist);
  let grain=p.xz+vec2f(.37,-.91)*p.y;
  let haze=cloudNoise(grain*.0091+blotch.r*.356);
  let seams=cloudNoise(grain*.0312+haze*.614);
  let streaks=cloudNoise((p.xz+vec2f(-.08,.039)*p.y)*.051+.24*seams);
  let terraces=cloudNoise(grain*.064+vec2f(.0,p.y*.079));
  let rockSignal=.31*i.open.x+.36*i.uv.x+.23*(1.-normal.y);
  let crown=sat(i.uv.y*.63+.36*i.ink.r+.14*(1.-i.uv.x));
  let ledgeMask=smoothstep(.32,.91,normal.y+.42*(seams-.49)-.19*rockSignal);
  let taper=smoothstep(1520.,2180.,p.y-135.*haze);
  let small=cloudNoise(grain*.144+.52*terraces);
  let soft=smoothstep(6400.,17100.,dist);
  let edge=mix(small,.5,soft);
  let gaps=(haze-.48)*.324+(seams-.51)*.47+(edge-.50)*.71;
  let live=smoothstep(.288,.653,(crown-.168*rockSignal)*.763+.15+gaps);
  let timber=live*ledgeMask*(1.-taper*.85);
  let body=vec3f(.434,.392,.357)+vec3f(.117,.142,.162)*(slab-.494);
  let stripe=mix(vec3f(.236,.208,.19),body,smoothstep(.159,.724,streaks+.191*(haze-.51)));
  let glint=smoothstep(.47,.86,seams+.146*(terraces-.53));
  let crack=1.-smoothstep(.022,.074+.061*soft,abs(streaks-.413));
  let blocks=.71+.39*terraces+.86*(edge-.48)+.46*glint-.25*crack;
  let woods=mix(vec3f(.014,.027,.024),vec3f(.092,.123,.061),smoothstep(.31,.706,edge+.21*seams));
  let cliffs=mix(stripe*blocks,woods*(.619+.832*haze),timber);
  color=mix(color,cliffs,.83*mountainFace);
 }
 color*=clamp(1.+.55*silhouette,.47,1.37);
 // In the Colorado Desert the slopes are darker than the sand in the
 // intervening washes. Break up the band with the underlying relief, and
 // keep the same bands on the far slope when a clipmap page changes.
 let lowerDesert=select(.0,smoothstep(12000.,22900.,p.x)*(1.-smoothstep(900.,1170.,p.y+u.region.z)),desert);
 var bed=.0;
 if(desert){
  let slant=length(normal.xz);
  let hematite=smoothstep(.114,.471,slant+.23*(walls.g-.48)+.27*(lean.g-.46)+.16*(blotch.r-.488));
  bed=hematite*lowerDesert;
  let fans=sat(.46+1.42*(lean.g-.453)+1.39*(blotch.g-.53)+1.71*(veins.g-.49));
  let patina=mix(vec3f(.057,.034,.027),vec3f(.287,.173,.107),fans);
  let facets=max(.43,.74+1.76*(rock.g-.453)+1.17*(walls.r-.5)+1.34*(lean.r-.49));
  let cracks=1.-smoothstep(.013,.11,abs(.622*lean.g+.378*blotch.r-.48+.162*(rock.r-.47)));
  color=mix(color,patina*facets*(1.24-.474*cracks),.939*bed);
  let brush=smoothstep(.57,.716,blotch.g+.76*(rock.r-.45)+.51*(veins.r-.42));
  color*=1.-brush*lowerDesert*.39*smoothstep(64.,249.,dist);
 }
 // Broken faces, using an orthographic material study of the same
 // fourteen split rocks we drive over. The normal is in the frame of
 // the exposed slope. Blue stores the fraction of unoccluded light.
 var shatter=vec3f(0.);
 var shelter=0.;
 var darker=0.;
 if(desert&&dist>47.){
  let rise=smoothstep(.086,.341,length(normal.xz)+.114*(walls.r-.494));
  let shoulder=1.-smoothstep(.51,.738,normal.y+.33*(veins.r-.5));
  let rim=sat(1.374*i.open.x+.634*rise+.166*i.uv.x);
  let mineralBed=smoothstep(.186,.678,rise*.64+rim*.438+.266*(veins.g-.51)+.518*(blotch.r-.462));
  let range=smoothstep(47.,216.,dist)*(1.-smoothstep(13624.,21173.,dist));
  let shelfStrength=sat(.586+.977*(highPass.g-.42)+1.831*(walls.r-.46)+1.325*(blotch.g-.512));
  let cut=range*min(1.,mineralBed+.47*shoulder)*(.123+.528*shelfStrength);
  let uvRock=p.xz+p.y*vec2f(.173,.344)+vec2f(5.56*walls.r,4.77*walls.b);
  let brown=sat(.721*lowerDesert+.261*rise+.173*(veins.r-.427));
  let fine=textureSample(badge,repeatSampler,uvRock*.0561);
  let pieces=textureSample(badge,repeatSampler,vec2f(.0211*uvRock.x+.0158*uvRock.y,.0211*uvRock.y-.0158*uvRock.x)+vec2f(.116,.083));
  let broad=textureSample(badge,repeatSampler,vec2f(.00612*uvRock.x-.00814*uvRock.y,.00814*uvRock.x+.00612*uvRock.y)+vec2f(.037,.686));
  let plate=mix(mix(fine,pieces,smoothstep(594.,1770.,dist)),broad,smoothstep(2590.,6851.,dist));
  let nib=pieces.rg+fine.rg-vec2f(.988);
  let surf=2.024*plate.rg-vec2f(.995);
  let teeth=.56*surf+.418*nib+.293*(broad.rg-vec2f(.5));
  let dark=sat(.47*plate.b+.19*fine.b+.34*pieces.b);
  let ao=smoothstep(.174,.933,dark);
  let vein=.676+.39*sat(.41+.819*(walls.g-.48)+1.33*(lean.b-.506)+.534*(m.r-.433));
  let field=mix(vec3f(.41,.287,.215),vec3f(.178,.111,.089),brown*.793);
  let pink=mix(field,vec3f(.622,.483,.367),sat(.218*rim+.425*gullies+.29*pieces.b+.21*(lean.g-.61))*(1.-.741*brown));
  let lightness=vein*(.558+.617*ao)*(.628+.576*sat(.631+1.44*(rock.g-.499)+.956*(veins.g-.47)));
  let sheet=mix(color,pink*lightness,cut*.98);
  let basin=smoothstep(.25,.67,1.-rise)*smoothstep(.0,.471,1.-rim);
  let brush=smoothstep(.437,.692,lean.g+.286*(veins.g-.493)+.198*(blotch.r-.49));
  let needles=smoothstep(.58,.816,fine.r+.178*pieces.b+.066*(m.g-.458));
  color=sheet*(1.-range*basin*(.21*brush+.293*needles));
  // Folds of the Cottonwood Mountains are visible from the South sign
  // across three kilometres of level wash. Preserve the light low saddle.
  let pinto=lowerDesert*smoothstep(32000.,34250.,p.z)*smoothstep(34800.,35950.,p.x)*
     (1.-smoothstep(35100.,36800.,p.z))*(1.-smoothstep(37700.,39700.,p.x));
  if(pinto>.0){
   let faceFade=pinto*range*smoothstep(.096,.354,length(normal.xz)+.16*(blotch.r-.5));
   let folded=vec2f(dot(p.xz,vec2f(.727,.663))+.218*p.y,dot(p.xz,vec2f(.783,-.877))+.566*p.y)+vec2f(3.69,3.36)*blotch.g;
   let rills=textureSample(mineral,repeatSampler,folded*vec2f(.0074,.0048)+vec2f(.078,.053)*walls.g);
   let second=textureSample(mineral,repeatSampler,folded*vec2f(.026,.021)+rills.r*.088);
   let nick=abs(rills.g+.29*(second.r-.418)-.455);
   let tuft=1.-smoothstep(.022,.139,nick);
   let ochre=sat(.51+.887*(highPass.g-.451)+.868*(walls.r-.5)+1.42*(rills.g-.49));
   let stripes=mix(vec3f(.218,.114,.081),vec3f(.615,.354,.239),ochre);
   let crinkle=max(.193,1.114+1.77*(rills.g-.455)+1.543*(second.g-.473)-.794*tuft);
   color=mix(color,color*.424+stripes*crinkle*.372,faceFade*(.143+.445*sat(.351+1.88*(blotch.g-.413)+.89*(walls.g-.45))));
   shelter+=.162*faceFade*tuft;
  }
  shelter+=.633*cut*(.98-ao);
  darker=cut;
  shatter=vec3f(teeth.x,.173*teeth.x+.344*teeth.y,teeth.y)*cut;
 }
 // Distance is stored across RG in 1/384 m ticks. Recover the integer
 // road type from the nearest texel to avoid interpolation between types.
 // B is the near-water collision mask. A is the nearest trail distance.
 let uv=(p.xz-u.region.xy)/512.+.50048828125;
 let d=max(abs(uv.x-.5),abs(uv.y-.5));
 let a=textureSampleLevel(fieldWay,linearSampler,uv,0.)*255.;
 let exists=(1.-smoothstep(.365,.48,d));
 let center=round(255.*textureLoad(fieldWay,clamp(vec2i(uv*1024.),vec2i(0),vec2i(1023)),0).rg);
 var kind=f32(u32(center.g)&7u);
 let artEdge=max(abs(p.x-9936.)-672.,abs(p.z-2088.)-608.);
 let east=select(.0,1.-smoothstep(0.,148.,artEdge),desert&&kind>5.49);
 let width=select(select(select(2.35,1.2192,kind==2.),2.85,kind>4.49),3.64+.17*east,kind>5.49);
 // The empty texel outside a road stores a positive sentinel. A blend
 // with the negative edge must not become a second painted centreline.
 let raw=abs(32.*(a.r-128.)+(a.g-kind)*.125)/384.;
 let nearest=abs(32.*(center.r-128.)+(center.g-kind)*.125)/384.;
 var gap=select(raw,nearest,abs(raw-nearest)>.46);
 let entrance=u.site.x==2.&&p.x> -9050.&&p.x< -8992.&&p.z>2981.&&p.z<3011.;
 let bay=bore(p);
 var outside=width-gap;
 if(entrance&&bay.z< -1.54&&bay.x<0.){
  // Offsets from the two surveyed centreline segments in tunnel axes.
  // Keep the edge stripe continuous even where the bay shares its paving.
  let axis=max(.024523*bay.x,-.8643-.046535*(bay.x+35.244));
  gap=abs(bay.z-axis);
  outside=max(3.64-gap,bay.z+3.58+6.9*smoothstep(3.,15.,-bay.x)*smoothstep(-61.,-37.,bay.x));
  kind=6.;
 }
 // Level one stores distance to each independent road class. Its origin
 // is the same survey point at a different texel centre. Blend dirt into
 // asphalt at the actual verge and keep the centreline unbroken.
 let roads=(1.-textureSampleLevel(fieldWay,linearSampler,uv+vec2f(.00048828125),1.).rgb)*(255./32.);
 let band=vec3f(3.64+.17*east,2.85,2.35)-roads;
 let outerLane=max(band.y,band.z);
 let envelope=max(band.x,outerLane);
 let overlap=max(min(band.y,band.z),min(band.x,outerLane));
 let joint=select(0.,smoothstep(-2.4,-.85,overlap),kind>3.5&&!entrance);
 let pavedBed=max(band.x,band.y);
 let marked=kind>5.49;
 if(marked){gap=mix(gap,roads.x,joint*smoothstep(1.3,2.42,roads.x));}
 outside=mix(outside,envelope,joint);
 let aa=clamp(.65*fwidth(gap),.019,.467);
 let rimAA=clamp(.59*fwidth(outside),.022,.39);
 let apronAA=clamp(.63*fwidth(pavedBed),.061,.37);
 let margin=(1.-smoothstep(.054-aa,.064+aa,abs(gap-(3.26+.136*east))))*
    (1.-joint*smoothstep(-1.08,-.18,outerLane));
 let wayside=desert&&abs(p.x+1381.)<59.&&abs(p.z-9785.)<51.;
 let program=desert&&p.x>1186.&&p.x<1218.&&p.z> -9042.&&p.z< -8874.;
 let walk=desert&&p.x>33403.&&p.x<33471.&&p.z>29610.&&p.z<29693.59;
 let groupWalk=desert&&p.x>33296.&&p.x<33421.&&p.z>29693.4&&p.z<29826.;
 let shaded=desert&&p.x>33281.&&p.x<33303.&&p.z>29717.7&&p.z<29767.49;
 let scalePath=select(select(1.,1.-.542*smoothstep(29694.,29713.,p.z),groupWalk),.498,program);
 let path=exists*(1.-smoothstep(.63,.97,a.a*.125*scalePath+.237*(grit.g-.5)));
 let deck=max(max(length(p.xz-vec2f(-1398.8,9801.05))-6.16,9799.1-p.z),p.x+1395.28);
 let terrace=1.-smoothstep(-.059,.039,deck);
 let concrete=select(.0,exists*max(terrace,1.-smoothstep(.933,1.042,a.a*.125+.027*(grit.g-.5))),wayside);
 let nearRoad=exists*smoothstep(1.72,2.,kind)*(1.-smoothstep(-.071-rimAA,.138+rimAA,-outside+(grit.r-.47)*.13));
 let stripe=(1.-smoothstep(.046-aa,.058+aa+.021*east,abs(gap-(.142-.028*east))))*min(1.,(.074+east*.097)/aa);
 let shoulder=exists*smoothstep(3.72,4.,kind)*(1.-smoothstep(.318,1.87,-outside+(fines.r-.49)*.87+(grit.r-.5)*.28));
 let gravel=mix(vec3f(.184,.114,.069),vec3f(.542,.347,.195),.52*variation+.48*grit.g);
 color=mix(color,gravel*(.678+.67*grit.g)*select(vec3f(.476,.621,.759),vec3f(1.),desert),shoulder*.75);
 let paved=kind>4.49||kind==3.||kind==2.;
 let transition=smoothstep(-.18-apronAA,.159+apronAA,pavedBed+(grit.g-.48)*.265);
 // At Belle and White Tank a soft gravel edge follows the subpixel contours of the
 // bitumen even where the turnout crosses the half-metre road texels.
 let belle=desert&&abs(p.x-13911.)<57.&&abs(p.z-1289.)<50.&&kind>3.5;
 let tankEntry=desert&&abs(p.x-14305.)<58.&&abs(p.z-3262.)<44.&&kind>3.5;
 let edgeBlend=select(joint,1.,belle||tankEntry);
 var asphalt=mix(gravel,vec3f(.084,.079,.083),mix(select(.0,1.,paved),transition,edgeBlend));
 asphalt*=max(.51,.578+.339*veins.g+.365*fines.g+.247*grit.a+.113*(grit.r-.51));
 let wear=.42*smoothstep(.45,.89,fines.r+.34*(grit.g-.411));
 let chip=textureSample(mineral,repeatSampler,p.xz*.302+.004*grit.r);
 let scatter=sat(.52+1.516*(chip.a-.449)+.937*(fines.g-.47));
 let fade=smoothstep(.17,.65,chip.g+.066*(rock.r-.503));
 let age=mix(sat(.482+.448*(grit.r-.51)+.344*fines.g-wear)*(.48+.57*fade),.82+.12*scatter,east);
 let tireLane=exp(-sq((abs(gap-width*.5)-.712)*3.1));
 let sealing=.084*(1.-smoothstep(.087,.287,chip.r+.084*(fines.r-.557)));
 let stain=.617+.53*scatter+.22*(grit.b-.32)+.342*(fines.a-.421)+.46*(rock.g-.426);
 let ragged=1.-smoothstep(.0,1.11,outside+.14*(rock.g-.47));
 asphalt*=max(.28,stain-.094*tireLane+.24*(m.g-.39)+.38*(grit.b-.33)-sealing);
 asphalt=mix(asphalt,gravel,ragged*(.034+.223*(1.-scatter)));
 let groundPixel=vec4f(dpdx(p.xz),dpdy(p.xz));
 // Windblown grit creeps over the oil seal on both Cottonwood loops.
 // Short, irregular repair lines use the park grid so they stay put
 // across an atlas jump, a change in detail or a new terrain page.
 if(desert&&(kind==3.||kind==5.)&&abs(p.x-33489.)<150.&&abs(p.z-29550.)<136.){
  let span=max(abs(p.x-33489.)*.886,abs(p.z-29550.));
  let focus=1.-smoothstep(117.,135.,span);
  let pt=p.xz-vec2f(33505.,29500.);
  let granular=.63*(chip.r-.508)+.741*(grit.g-.49)+.502*(rock.b-.468)+.17*(fines.a-.54);
  let edge=outside+.56*granular-.604*sq(fines.r)-.213*(grit.b-.41);
  let gritFan=smoothstep(.268,.688,.49*rock.g+.14*scatter+.31*grit.b);
  let scuff=1.-smoothstep(-.244,1.11+gritFan*.931,edge);
  let dust=vec3f(.537,.39,.264)*clamp(.957+.835*granular+.21*(chip.a-.58),.491,1.26);
  let q=pt+1.03*(veins.rg-.5)+.228*(grit.ga-.5)+.035*(chip.rg-.5);
  let seam=abs(fract((q.y+.207*q.x+sin(q.x*.992)*.191+.71*sin(q.x*.326))*.1561)-.5)*6.41;
  let split=abs(fract((q.x-.517*q.y+.411*sin(q.y*.552)+.14*sin(q.y*1.976))*.1128)-.5)*8.86;
  let distToRepair=min(seam,split+.515*smoothstep(.45,.71,veins.g));
  let pixel=clamp(.51*(length(groundPixel.xy)+length(groundPixel.zw)),.005,.34);
  let seamInk=thinLine(distToRepair,.016+.028*grit.r,pixel)*smoothstep(.357,.65,rock.g+.104*fines.b);
  let tarmac=asphalt*vec3f(1.49,1.582,1.67)*(.946+.352*(veins.r-.47)+.33*(fines.r-.5));
  let salt=tarmac*(1.-.56*seamInk)+.023*sq(scatter);
  asphalt=mix(asphalt,mix(salt,dust,sat(scuff*(.779+.386*(grit.g-.382))+.154*gritFan)),focus);
 }
 // Black Rock's two sun-bleached lanes. Decomposed shoulders sit
 // on the asphalt. Leave the full road width in the tyre solver.
 if(desert&&kind==5.&&abs(p.x+20032.)<56.&&abs(p.z+6608.)<73.){
  let mask=(1.-smoothstep(19.,53.,abs(p.x+20032.)))*(1.-smoothstep(55.,73.,abs(p.z+6608.)));
  let verge=1.-smoothstep(.31,.889,outside+.23*(grit.g-.468)+.354*(chip.r-.526));
  let seam=sat((fines.g-.398)*2.1+.63*rock.g);
  let ridge=exp(-sq((gap-.92+.132*(veins.r-.361))*4.1));
  let tread=exp(-sq((gap-.852+.214*(chip.g-.471))*1.23));
  let ochre=mix(vec3f(.231,.164,.111),vec3f(.61,.407,.229),.483*grit.g+.41*variation);
  let pebbles=ochre*(.681+.421*grit.g+.492*(chip.r-.409));
  let sunburn=asphalt*vec3f(1.469,1.519,1.473)*(.94+.61*(fines.r-.483)+.54*(chip.r-.469));
  let worn=mix(sunburn,pebbles,sat(.066+.123*seam+.237*ridge*seam+.141*tread));
  asphalt=mix(asphalt,mix(worn,pebbles,verge),mask);
 }
 // Black Rock Horse Camp. Pale granitic sand. The paired tracks
 // spread from the open entrance then disappear at the hitching rails.
 if(desert&&kind==4.&&abs(p.x+20237.)<60.&&abs(p.z+6604.)<58.){
  let q=p.xz-vec2f(-20236.6,-6656.);
  let approach=q.x+.051*q.y+.041*(chip.g-.5);
  let left=abs(approach+.0073*sq(q.y))-1.012;
  let right=abs(approach-.00891*sq(q.y))-1.052;
  let line=abs(approach-.159*q.y)-.978;
  let arc=abs(length(q*vec2f(1.,.896)-vec2f(1.72,52.41))-38.83)-.989;
  let wheel=max(max(exp(-sq(4.21*line)),exp(-sq(3.35*right))),
   max(exp(-sq(3.75*left)),.88*exp(-sq(3.19*arc))));
  let scuffed=wheel*sat(.758+.863*(grit.g-.541)+.792*(fines.g-.499));
  let grain=sat(.517+.48*(chip.r-.5)+.62*(fines.g-.492)+.514*(variation-.489));
  let sand=mix(vec3f(.264,.178,.111),vec3f(.732,.554,.359),grain);
  let skin=sand*(.87+.315*scatter+.418*(grit.b-.49)+.384*(fines.r-.471)-.321*scuffed);
  let edge=1.-smoothstep(47.,57.5,abs(q.y-52.)+.89*(grit.r-.533));
  asphalt=mix(asphalt,skin,(1.-joint*transition)*(.969*edge));
 }
 // Fine, pale wash gravel at Sheep Pass and on Geology Tour Road.
 // The darker compacted ruts follow the measured lane. Fade the pair
 // at intersections and across the wider stopping apron.
 if(desert&&kind==4.&&p.x>4650.&&p.x<11000.&&p.z>879.&&p.z<12680.){
  let gully=sat(1.-abs(band.z-outside)*1.6);
  let ridge=exp(-sq((gap-.836+.053*(grit.g-.5))*4.12));
  let verge=exp(-sq((outside-.24+.15*(chip.g-.5))*2.76));
  let gritBed=mix(vec3f(.321,.212,.132),vec3f(.646,.509,.344),
   sat(.274+.362*grit.g+.164*chip.r+.513*(fines.r-.5)+.273*(variation-.5)));
  let tracks=1.-.225*ridge*gully-.31*verge-.106*(1.-smoothstep(.1,1.,gap))*gully;
  let worn=gritBed*tracks*(.86+.263*scatter+.33*(grit.b-.441)+.217*(chip.g-.532));
  asphalt=mix(asphalt,worn,(1.-joint*transition)*.871);
 }
 if(kind>5.49){
  let valley=u.site.x==2.&&abs(p.z)<3370.&&abs(p.x)<6200.;
  let turnout=coast&&p.x>7349.&&p.x<7438.&&p.z> -10158.&&p.z< -10079.;
  asphalt=mix(asphalt,mix(vec3f(.76,.449,.052),vec3f(.981,.602,.095),east),select(stripe*age,0.,valley||turnout));
  asphalt=mix(asphalt,vec3f(.757,.743,.663),select(margin*age,0.,turnout));
 }
 if(desert&&abs(p.x-34569.6)<5.33&&abs(p.z-36630.)<31.72){
  asphalt=bajadaPaint(p.xz-vec2f(34572.41,36630.),groundPixel,asphalt,age);
 }
 if(desert&&kind==3.&&abs(p.x-12391.49)<21.&&abs(p.z+7024.88)<47.){
  asphalt=northMark(p.xz-vec2f(12391.49,-7024.88),groundPixel,asphalt,age);
 }
 if(desert&&kind==3.&&abs(p.x+8132.9)<85.&&abs(p.z+8261.4)<111.){
  asphalt=plazaMark(p.xz-vec2f(-8132.9,-8261.4),vec2f(-0.941470545,0.337095258),groundPixel,asphalt,age,grit.g);
 }
 if(coast&&kind==3.&&p.x>31074.&&p.x<32885.&&dist<235.){
  let ink=ridgePaint(p.xz,groundPixel);
  let fadeOut=1.-smoothstep(79.,233.,dist);
  asphalt=mix(asphalt*(1.+.094*fadeOut),vec3f(.632,.603,.494),ink*age*fadeOut);
 }
 if(desert&&kind==3.&&abs(p.x+20256.)<47.&&abs(p.z+6362.)<19.){
  // Diagonal north parking slots and the south-facing row near the
  // concrete curb, interrupted at the two Joshua islands.
  let north=bays(p.xz,vec2f(-20278.,-6376.7),vec2f(-20261.85,-6377.41),5.,5.22,.447,groundPixel);
  let east=bays(p.xz,vec2f(-20254.3,-6348.52),vec2f(-20231.82,-6347.8),8.,-5.57,-.072,groundPixel);
  let paint=max(north,east);
  asphalt=mix(asphalt*1.12,vec3f(.762,.701,.598),paint*min(.923,.147+age));
 }
 if(desert&&kind==3.&&dist<143.){
  // Narrow paint remains visible at the two tiled comfort stations.
  var stall=0.;
  if(abs(p.x-33476.)<10.&&abs(p.z-29612.)<6.){
   stall=bays(p.xz,vec2f(33472.18,29612.4),vec2f(33478.67,29615.63),2.,-5.654,.549,groundPixel);
  }
  if(abs(p.x-33515.)<11.&&abs(p.z-29517.)<7.){
   stall=bays(p.xz,vec2f(33510.91,29516.07),vec2f(33517.71,29519.63),2.,-4.507,.568,groundPixel);
  }
  asphalt=mix(asphalt,vec3f(.69,.674,.626),stall*(1.-smoothstep(94.,142.,dist))*min(.873,.118+age));
 }
 if(desert&&kind==3.&&abs(p.x-33314.)<31.&&abs(p.z-29760.)<61.){
  // The three groups share the same parking strip.
  let west=bays(p.xz,vec2f(33330.8,29704.),vec2f(33322.,29734.6),11.,-5.04,.0,groundPixel);
  let south=bays(p.xz,vec2f(33322.,29734.6),vec2f(33306.2,29789.),19.,-5.09,.0,groundPixel);
  let bend=bays(p.xz,vec2f(33306.2,29789.),vec2f(33297.45,29811.4),8.,-5.04,.0,groundPixel);
  asphalt=mix(asphalt*1.16,vec3f(.757,.712,.607),max(max(west,south),bend)*min(.87,.16+age));
 }
 if(desert&&kind==3.&&dist<275.&&p.x>680.&&p.x<3380.){
  let mark=pulloutPaint(p.xz,groundPixel);
  let clarity=1.-smoothstep(100.,274.,dist);
  asphalt=mix(asphalt*(1.+clarity*(.12+.18*grit.r)),vec3f(.51,.479,.396),mark*age*clarity);
 }
 if(desert&&p.x< -1268.&&p.x> -1410.&&p.z>9702.&&p.z<9761.){
  let bay=p.xz-vec2f(-1384.,9754.);
  let edge=bay.y+.084*bay.x;
  let theta=atan2(p.z-9729.,p.x+1381.);
  let arc=length(p.xz-vec2f(-1381.,9729.));
  let radial=abs(fract(8.9*theta)-.5);
  let border=abs(fract((bay.x-.084*bay.y)*.373)-.5);
  let stroke=1.-smoothstep(.014-aa*.19,.032+aa*.19,border);
  let line=select(.0,stroke,bay.x>0.&&bay.x<56.&&((edge< -.86&&edge> -6.)||(edge< -10.78&&edge> -16.)));
  let roundel=select(.0,1.-smoothstep(.012-aa*.17,.033+aa*.17,radial),p.x< -1384.&&arc>18.23&&arc<23.87);
  asphalt=mix(asphalt,vec3f(.542,.49,.432),max(line,roundel)*age*(1.-smoothstep(36.,111.,dist)));
 }
 if(desert&&abs(p.x-22450.)<104.&&abs(p.z-9770.)<99.){
  let zone=(1.-smoothstep(80.,99.,max(abs(p.x-22450.),abs(p.z-9770.))));
  let gritBank=zone*(1.-smoothstep(.87,1.49,a.a*.125+.74*(grit.g-.5)));
  let fan=zone*sat(.7+1.9*(fines.r-.527)+1.32*(rock.g-.48));
  let mineralWash=vec3f(.231,.179,.141)*(.78+.641*grit.b);
  color=mix(color,mineralWash,fan*.64);
  let dust=mix(vec3f(.409,.304,.212),vec3f(.682,.567,.41),sat(variation*.59+fines.g*.612));
  color=mix(color,dust*(.68+.489*grit.g+.3*(fines.g-.45)),gritBank*exists);
 }
 color=mix(color,gravel*(.626+.74*fines.r),path);
 if(program){
  let compact=sat(.312+.416*grit.g+.262*fines.r+.128*(rock.g-.452));
  let sand=mix(vec3f(.397,.284,.193),vec3f(.654,.516,.371),compact);
  let edge=a.a*.125*scalePath+.297*(grit.g-.5)+.214*(chip.g-.488);
  let verge=1.-smoothstep(.696,1.222,edge);
  let core=1.-smoothstep(.617,.839,edge);
  let scuff=mix(1.,.847,exp(-sq((edge-.776)*9.)));
  let walkSand=sand*max(.46,.983+.46*(grit.r-.494)+.38*(fines.b-.451)-.061*wear)*scuff;
  color=mix(color,walkSand,(verge*.52+core*.469)*exists);
 }
 let outer=(p.xz-u.panorama.xy)/(u.panorama.z*2.)+.5;
 let alignment=textureSampleLevel(regionalWay,linearSampler,outer+.5/u.panorama.z,0.).rg;
 let reach=(1.-exists)*(1.-smoothstep(.327,.479,max(abs(outer.x-.5),abs(outer.y-.5))));
 let farRoad=max(alignment.x,alignment.y)*reach;
 let road=min(1.,nearRoad+farRoad);
 let tar=mix(vec3f(.104,.106,.11)*(.77+.51*variation),gravel,alignment.y);
 // The Big Trees Loop uses packed fines and duff. The wider road ends
 // at the shuttle stop. Keep the trail warm in the shade of the grove.
 if(!desert&&!coast&&p.z>26632.&&p.z<27015.&&p.x> -2490.&&p.x< -1490.&&kind==2.){
  let tread=1.-.24*smoothstep(.694,1.263,gap+.19*(grit.r-.47));
  asphalt=mix(vec3f(.204,.125,.067),vec3f(.574,.409,.261),.44*variation+.56*grit.g)*
   (.64+.54*fines.g+.22*chip.g)*tread;
 }
 // The gray entry lane at White Tank fades under a pale fan of sand
 // in front of the pay station. Preserve the road contour where a
 // parking apron touches either side. The inner lanes are light grit.
 let tank=desert&&abs(p.x-14335.)<172.&&abs(p.z-3177.)<149.&&kind>3.5&&kind<5.5;
 if(tank){
  let local=p.xz-vec2f(14308.,3264.);
  let limit=1.-smoothstep(-9.,33.,local.x+1.38*(chip.g-.46)+.67*(grit.g-.468));
  let sweep=1.-smoothstep(2.21,3.06,roads.y+.19*(grit.g-.49)+.42*(chip.a-.462));
  let track=min(roads.y,roads.z)+.113*(grit.r-.447)+.29*(chip.g-.476);
  let wheel=exp(-sq((track-.924)*4.05))+.43*exp(-sq((track-1.481)*6.24));
  let pebble=smoothstep(.516,.735,chip.a*.24+fines.g*.643+grit.b*.24);
  let tooth=clamp(.95+.533*(grit.g-.475)+.31*(fines.r-.45)+.63*(grit.r-.51)
      +.15*(chip.r-.48)-.143*pebble-.148*wheel,.42,1.35);
  let granite=mix(vec3f(.372,.273,.196),vec3f(.677,.539,.405),.46*variation+.54*chip.r);
  let drive=granite*tooth;
  let paving=vec3f(.171,.166,.164)*(.54+.49*scatter+.32*grit.b-.14*wheel+.254*(fines.r-.446));
  let skin=mix(drive,paving,sweep*limit);
  let inside=(1.-smoothstep(128.,161.,abs(local.x)))*(1.-smoothstep(116.,146.,abs(p.z-3177.)));
  asphalt=mix(asphalt,skin,inside);
 }
 // Pale decomposed granite in the gravel forks at Ryan. Project the
 // compressed wheel paths from the actual lane, not parking polygon edges.
 let ryanBed=desert&&abs(p.x-1571.)<158.&&abs(p.z-3491.)<203.&&kind==4.;
 let ryanMask=select(.0,1.-smoothstep(158.,199.,abs(p.z-3491.)),ryanBed);
 if(ryanBed){
  let rim=1.-smoothstep(1.638,2.641,gap+.416*(grit.g-.46)+.639*(chip.b-.538));
  let tracks=roads.z+.185*(fines.r-.416)+.095*(grit.r-.479);
  let wheel=exp(-sq((tracks-.892)*4.33))+.27*exp(-sq((tracks-1.37)*5.43));
  let compaction=smoothstep(.386,.606,chip.r*.58+rock.g*.42)*.21+.088;
  let tooth=clamp(.954+.736*(grit.g-.49)+.417*(chip.a-.425)+.477*(fines.g-.491)-
    .088*sealing+1.66*(grit.r-.479)*smoothstep(.43,.69,grit.a)-compaction*wheel,.382,1.38);
  let warm=mix(vec3f(.41,.309,.218),vec3f(.561,.501,.443),.414+.433*variation);
  let pebble=sat((grit.a-.443)*2.62+.31*(chip.b-.48));
  let flint=smoothstep(.507,.67,grit.g*.53+.47*grit.b-.28*(grit.r-.5));
  let dust=warm*tooth*(1.+(.21*pebble-.31*flint)*(1.-smoothstep(9.,48.,dist)));
  asphalt=mix(asphalt,dust,ryanMask*(.52+.48*rim));
 }
 let grade=mix(asphalt,tar,farRoad/max(.001,road));
 let beach=i.open.y;
 let shore=select(.0,(1.-smoothstep(14.,37.,beach+(veins.r-.485)*11.))*(1.-smoothstep(7.,13.,p.y+u.region.z)),coast);
 let landing=select(0.,1.-smoothstep(167.,381.,length(p.xz-vec2f(-52640.,-7234.))),coast);
 let rialto=max(landing,select(0.,1.-smoothstep(440.,1900.,length(p.xz-vec2f(-53440.,-9430.))),coast));
 let swash=(1.-smoothstep(1.55,8.54+9.3*rialto,beach+1.24*(fines.g-.53)))*shore;
 let shingle=mix(vec3f(.173,.146,.13),vec3f(.597,.513,.427),sat(.79*variation+.39*fines.r+.357*(chip.g-.43)));
 let wetSand=mix(shingle,vec3f(.12,.094,.079),swash*.82);
 color=mix(color,wetSand*(.727+grit.r*.32+rock.g*.356+chip.g*.269),shore);
 if(rialto>.001&&beach<83.){
  var bedrock=vec2f(.45,1.);
  if(dist<27.){bedrock=beachStones(i.world.xz,dist);}
  let pebbles=mix(vec3f(.061,.05,.047),vec3f(.243,.226,.205),bedrock.x);
  let drape=.067*sin(.663*p.z+.41*p.x+6.11*veins.g)+.119*(blotch.g-.528);
  let gray=pebbles*clamp(bedrock.y+.418*variation+.763*(chip.r-.463)+.51*(grit.g-.484)+drape,.432,1.49);
  let strip=(1.-smoothstep(4.1,6.13,p.y+u.region.z-2.3*landing))*(1.-smoothstep(35.,78.,beach));
  let silver=vec3f(.049,.053,.062)*(.327+.82*bedrock.y+.47*variation);
  color=mix(color,mix(gray,silver,swash),strip*rialto);
 }
 if(u.site.x==2.&&abs(p.x+7646.)<66.&&abs(p.z-3100.)<70.){
  color=parking(p,color,grit.g);
 }
 color=mix(color,grade,road);
 // The NPS centreline ends at the boundary. In the rear view,
 // continue Black Rock Canyon Rd over the aerial trace outside
 // the park. This is scenery only and does not extend navigation.
 if(desert&&p.x> -20034.&&p.x< -20018.&&p.z< -6671.9&&p.z> -6786.){
  let t=-6671.9-p.z;
  let eastward=3.19*(1.-sq(1.-min(t/31.,1.)))-.68*smoothstep(48.,109.,t);
  let width=abs(p.x+20027.6-eastward)+.27*(grit.g-.49);
  let edge=1.-smoothstep(2.55,3.02,width);
  let dirt=mix(gravel,vec3f(.123,.114,.113),.943*edge);
  color=mix(color,dirt*(.64+.832*fines.g),smoothstep(.03,2.,t)*(1.-smoothstep(68.,113.,t))*(1.-smoothstep(3.1,4.37,width)));
 }
 if(landing>.01){
  // Gravel parking apron. A chipped edge crosses the asphalt at a
  // diagonal. Keep the cut continuous at subpixel and half-metre scales.
  let w=p.xz-vec2f(-52583.,-7250.);
  let r=length(w-vec2f(-7.1,-2.61));
  let cut=.484*w.x+1.92-w.y;
  let cobble=vec3f(.28,.237,.204)*max(.474,.55*variation+.71*grit.r+.44*chip.g+.277*fines.r);
  let rough=smoothstep(.38,.72,rock.r+.41*chip.g);
  let grime=mix(vec3f(.084,.087,.081),cobble,.21+.249*rough);
  let g=vec2f(w.x-2.,w.y-3.);
  let q=max(w.x+w.y-5.,-w.x-1.33*w.y-10.6);
  let gravelEdge=select(max(cut,q),w.x-(.21*w.y-39.55),w.y>31.);
  let lane=1.-smoothstep(-2.7,1.98,gravelEdge+.64*grit.r+.81*(chip.g-.48));
  let edge=1.-smoothstep(.15,2.28,abs(cut));
  let tarmac=mix(grime,vec3f(.064,.066,.072)*(.633+.81*chip.r),smoothstep(.065,.96,cut));
  let wedge=1.-smoothstep(6.02,7.7,length(g*vec2f(.77,1.21)));
  let tarEdge=1.-smoothstep(.3,1.68,abs(q)+.63*(fines.r-.56));
  let zone=(1.-smoothstep(93.,116.,w.y))*smoothstep(-5.,-2.5,w.y)*smoothstep(-62.,-57.,w.x);
  let shoulder=max(lane,tarEdge*.91)*zone*(1.-wedge*edge);
  color=mix(color,cobble,shoulder);
  color=mix(color,mix(cobble,tarmac,smoothstep(-.18,.19,cut+.43*(grit.r-.479))),sat(edge*wedge+edge*(1.-smoothstep(7.,9.,r))));
 }
 if(shaded){
  let d=a.a*.125+.027*(grit.g-.48);
  let deck=1.-smoothstep(.73,.835,d);
  let edge=smoothstep(.66,.752,d);
  let run=p.xz-vec2f(33286.,29762.);
  let north=dot(run,vec2f(.48,.877));
  let south=select(dot(run,vec2f(.92,-.38)),dot(run,vec2f(.28,1.)),run.x<.72);
  let joint=abs(fract(select(south,north,p.z<29752.)*.635)-.5);
  let face=vec3f(.495,.447,.371)*(.694+.532*grit.g+.129*fines.r);
  let cement=face*(1.-edge*.078)*mix(.629,1.,smoothstep(.004,.018,joint));
  color=mix(color,cement,exists*deck*(1.-road));
 }
 if(walk){
  let deck=1.-smoothstep(.708,.832,a.a*.125+.045*(grit.g-.48));
  let edge=smoothstep(.6,.735,a.a*.125);
  let south=p.z>29678.&&p.x<33412.;
  let joint=abs(fract(select((p.x-p.z*.81)*.525,p.z*.604,south))-.5);
  let face=mix(vec3f(.207,.171,.142),vec3f(.388,.339,.281),smoothstep(29673.,29676.,p.z));
  let bill=face*(.568+.657*grit.g+.222*fines.r)*(1.-edge*.112)*mix(.638,1.,smoothstep(.004,.023,joint));
  color=mix(color,bill,exists*deck*(1.-road));
 }
 if(wayside){
  let seam=abs(fract((p.x+.127*p.z)/3.19)-.5);
  let lightPath=vec3f(.419,.318,.239)*(.666+.483*grit.g+.195*fines.r);
  color=mix(color,lightPath*mix(.763,1.,smoothstep(.002,.008,seam)),concrete*(1.-road));
 }
 let icy=max(u.weather.y,i.ink.a*smoothstep(.35,.81,normal.y+.23*(veins.r-.5)));
 let snowLine=u.rock.w+select(.0,390.,u.site.x==2.);
 let shelfSnow=smoothstep(.38,.86,normal.y+.33*(blotch.r-.46));
 let high=smoothstep(snowLine,snowLine+357.,p.y+129.*(veins.r-.44)+241.*(walls.g-.46))*shelfSnow;
 if(coast&&p.x> -53930.&&p.x< -53012.&&p.z> -6480.&&p.z< -5350.){
  let ledges=sat(.449+1.06*(gullies-.502)+.88*(rock.g-.5)+.84*(walls.r-.46));
  let headland=mix(vec3f(.039,.052,.065),vec3f(.242,.228,.196),ledges);
  let grove=smoothstep(.59,.94,normal.y+.21*(veins.r-.5))*(1.-smoothstep(-6200.,-6124.,p.z))*.57;
  let timber=select(grove,smoothstep(.33,.91,normal.y+.4*(veins.r-.5)),p.z> -5950.);
  let canopy=vec3f(.038,.074,.042)*(.71+.71*ledges);
  color=mix(color,mix(headland,canopy,timber),smoothstep(2.71,8.6,p.y+u.region.z));
 }
 // The pink granite bed shows through in the scramble and on the
 // exposed crown beneath Heart Rock. Its dark skin collects in low seams.
 if(desert&&p.x>14409.&&p.x<14635.&&p.z>2804.&&p.z<3055.){
  let foot=(p.xz-vec2f(14430.3,3037.1))/vec2f(11.,7.1);
  let table=(p.xz-vec2f(14623.18,2818.88))/vec2f(6.6,4.79);
  let bed=sat(1.-smoothstep(.67,1.22,min(length(foot),length(table))+.381*(rock.r-.483)+.24*(fines.g-.41)));
  let under=(p.xz-vec2f(14431.2,3037.36))/vec2f(5.6,3.84);
  let recess=1.-smoothstep(.414,1.181,length(under));
  let joint=abs(sin(.611*(p.x-14432.)+1.418*p.z+.67*fines.r+3.94*rock.g));
  let seam=(1.-smoothstep(.014,.061+aa*.37,joint))*smoothstep(.382,.539,veins.g)*.421;
  let wear=smoothstep(.338,.673,rock.g+.39*(grit.g-.5)+.68*(veins.g-.5));
  let varnish=mix(vec3f(.69,.454,.331),vec3f(.284,.162,.098),wear);
  let base=varnish*(.72+.38*fines.g+.37*grit.r)*(1.-seam);
  color=mix(color,base,bed*.913)*(1.-.262*recess);
 }
 let snow=max(icy,select(high,.0,desert));
 color=mix(color,vec3f(.813,.877,.942)*(.826+.33*fines.g),snow*(1.-.674*road));
 let wet=max(u.weather.x,.88*swash*(1.-road));
 color*=1.-.263*wet;
 let camUV=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let prints=textureSampleLevel(wheelPrint,linearSampler,camUV,0.).rgb*(1.-smoothstep(.389,.495,max(abs(camUV.x-.5),abs(camUV.y-.5))));
 color*=1.-(.43+.08*snow-.20*road)*prints.r-.21*prints.b+.113*prints.g;
 let bump=relief(p,normal,.048*rock.g+.012*fines.r+.0016*grit.g,.31);
 let chisel=inclined(bump,1.08*mineralSlope(p*.158,normal)+.69*mineralSlope(p*.474,normal));
 let crag=inclined(chisel,(1.773+3.6*bed)*mineralSlope(p*.014,normal));
 let street=relief(p,normal,.017*chip.r+.005*chip.b+.0026*fines.b+.0042*ryanMask*grit.r,.42+.14*ryanMask);
 let fractured=relief(p,crag,bed*(1.26*lean.g+2.85*walls.r+.614*veins.g),.73);
 let cliffs=inclined(fractured,shatter*.893);
 let n=normalize(mix(mix(chisel,cliffs,sat(.24+farCover*.81+cliff*.34+bed)),street,road));
 let shade=textureSampleLevel(footway,linearSampler,uv+vec2f(.000489),0.)*exists;
 let remote=(p.xz-u.region.xy)/1024.+.5009765625;
 let imprint=textureSampleLevel(footway,linearSampler,remote,0.).a*
   smoothstep(123.,223.,dist/u.weather.w)*(1.-smoothstep(.403,.486,max(abs(remote.x-.5),abs(remote.y-.5))));
 let castDistance=1.-smoothstep(.59,1.,max(abs(solar(i.world,u.fine).x),abs(solar(i.world,u.fine).y)));
 let sun=seeSun(i.world,normal)*(1.-.61*shade.g*(1.-castDistance))*(1.-.805*eclipse)*(1.-.72*imprint);
 var light:Light;
 light.bounce=mix(vec3f(.071,.099,.037),vec3f(.168,.096,.047),select(.35,1.,desert));
 light.sky=(1.-.385*forest)*(1.-.48*shade.b);light.ao=(.88+.12*variation)*(1.-.57*shade.r);light.direct=sun;
 var l=irradiance(i.world,n,color,sun,light,mix(.937,.45,forest*(1.-close)));
 l*=(1.-.43*shade.r)*(1.-.588*imprint);
 l*=1.-.286*shelter*(1.-road);
 l=mix(l,l*vec3f(.77,.842,.954),darker*.356);
 l*=mix(vec3f(1.),vec3f(.731,.832,1.094),eclipse);
 let direction=sat(.23+.963*dot(normal,u.sun.xyz));
 l*=mix(1.,(.446+.841*direction)*(.646+.56*gullies),farCover);
 l+=vec3f(.052,.047,.043)*road*pow(1.-sat(dot(n,v)),4.)*sun*(.15+.47*scatter);
 let angle=pow(1.-sat(dot(v,n)),3.);
 l+=wet*(.06+.217*angle)*vec3f(.34,.512,.523)*(.42+road*.46);
 l+=spec(normal,v,u.sun.xyz,.421-wet*.213,vec3f(.03))*sun*wet*.788;
 // The wet cells describe tire contact. Render the wash as a smooth
 // moving front along the continuous beach coordinate, stopping below
 // the gravel shelf so the foam cannot climb the banks or a nearby road.
 let ebb=.286+.617*sin(.247*p.z-1.16*u.track.x+.61*veins.g)
          +.527*sin(.097*p.z-1.426*u.track.x)+.93*(grit.r-.5)+.877*(fines.g-.51);
 let veil=1.-smoothstep(-.31,.48,beach-ebb);
 let waveEdge=rialto*(1.-smoothstep(2.4,4.2,p.y+u.region.z))*(1.-smoothstep(1.7,6.,abs(beach)));
 let yoke=u.site.x==2.&&p.x> -5621.&&p.x< -4965.&&p.z>2810.&&p.z<3022.&&beach> -20.;
 let edgeLine=beach+.92*(chip.r-.437)+1.22*(veins.r-.52)+.49*(rock.g-.528);
 let current=select(.0,(1.-smoothstep(4.,12.,abs(beach)))*(1.-smoothstep(463.,931.,dist)),yoke);
 let foreground=mix(smoothstep(.26,.714,i.ink.b),1.-smoothstep(-.47,.31,edgeLine),current);
 let island=coast&&p.x> -53930.&&p.x< -53012.&&p.z> -6480.&&p.z< -5350.;
 let level=select(1.,1.-smoothstep(1.86,3.85,p.y+u.region.z),island);
 let water=mix(foreground,veil,waveEdge)*(1.-road)*(1.-path*current)*level;
 if(current>.01){l*=1.-.441*current*(1.-smoothstep(-.3,1.94,edgeLine));}
 if(water>.015){
  let salt=coast&&beach<17.&&p.y+u.region.z<7.;
  var pool=waterways(p,normal,v,i.ink.b,sun,light.sky,salt);
  if(current>.01){
   let foam=textureSample(mineral,repeatSampler,p.xz*vec2f(.213,.541)+vec2f(.132,.047)*u.track.x);
   let boil=smoothstep(.493,.849,foam.g+.393*(chip.g-.415)+.356*(1.-normal.y));
   let torrents=mix(vec3f(.026,.096,.113),vec3f(.794,.931,1.069),boil);
   pool=mix(pool,torrents*(.671+.43*sun),current*.83);
  }
  if(salt){pool=breakers(p,v,beach,pool,sun,light.sky);}
  l=mix(l,pool,water);
 }
 let poolLight=wheelShadows(i.world);
 l=l*poolLight.x+returnLight(poolLight.z,.266*u.weather.x);
 if(rialto>.01&&u.spare.y>.95&&swash>.01){
  let screen=toScreen(i.world);
  let uvWet=screen.xy/max(.0001,screen.w)*vec2f(.5,-.5)+.5;
  let skyWet=textureSampleLevel(waterView,linearSampler,uvWet+vec2f(.009,.018)*(grit.rg-.49),0.);
  let silver=mix(vec3f(.27,.394,.53),skyWet.rgb,skyWet.a);
  let film=(1.-water)*swash*swash*smoothstep(.15,.88,1.-dot(v,normal))*rialto;
  l=mix(l,silver*mix(1.,.092,u.site.w),.629*film);
 }
 if(desert){l=boulevard(i,p,v,fieldWay,l);}
 return vec4f(openAir(i.world,v,l),1.);
}

fn openAir(p:vec3f,v:vec3f,lit:vec3f)->vec3f{
 let dist=length(p-u.eye.xyz);
 let mountain=u.site.x==2.;
 let coastal=u.site.x==1.;
 let air=mix(horizonColor(-v),vec3f(.161,.294,.469),select(.0,.556,mountain||coastal)*(1.-u.site.w));
 let depth=dist/u.weather.w;
 let damp=(.45+.55*u.track.y);
 let canopy=select( .024,.183*damp,coastal)*(1.-exp(-max(0.,depth-5.)*.014));
 let clear=1.-exp(-max(0.,depth-47.)*select(select(.000123,.000071,mountain),.000169,coastal));
 let aureole=select(0.,.079,mountain)*(1.-exp(-max(0.,depth-39.)*.0025));
 let f=mix(canopy+aureole,1.,clear);
 var long=mix(nightFall(p,lit)*vec3f(.924,.973,1.),air,f);
 if(u.site.x==0.&&depth>124.){
  let here=(u.eye.xz+u.art.xz)/u.weather.w;
  let window=1.-smoothstep(1730.,4280.,length(here-vec2f(-1400.,9800.)));
  if(window>0.){
   let still=smoothstep(124.,1481.,depth)*window;
   let nearAir=mix(vec3f(.236,.34,.491),air,.14);
   let farAir=mix(vec3f(.263,.401,.617),air,.32);
   let veil=mix(nearAir,farAir,smoothstep(6000.,49000.,depth));
   let farHaze=mix(veil,air,smoothstep(64500.,88900.,depth));
   let absolute=(p+u.art.xyz)/u.weather.w;
   let covered=(absolute.xz-vec2f(-45056.,7168.))/128.;
   let extent=max(abs(covered.x-256.),abs(covered.y-256.));
   let mask=(1.-smoothstep(231.,255.,extent))*(1.-smoothstep(104.,364.,absolute.y+u.region.z));
   let irrigated=textureSampleLevel(regionalWay,linearSampler,(vec2f(512.)+clamp(covered,vec2f(.5),vec2f(511.5)))/u.panorama.z,0.).ba*mask;
   let developed=smoothstep(.033,.841,irrigated.x);
   let harvest=smoothstep(.047,.832,irrigated.y);
   let tile=floor(covered);
   let nightTown=vec3f(1.03,.59,.23)*smoothstep(.11,.71,irrigated.x)*(.037+.569*pow(hash(tile),4.));
   let meadow=mix(lit,vec3f(.108,.169,.057),.862*harvest);
   let rooftops=mix(meadow,vec3f(.364,.387,.406)*(.41+1.08*hash(tile)),developed*.83);
   let field=nightFall(p,rooftops)*vec3f(.926,.968,1.);
   long+=nightTown*window*u.site.w;
   let density=.44*(1.-exp(-depth*.00018))+.52*(1.-exp(-depth*.000018));
   let day=mix(field,farHaze,density);
   long=mix(long,day,still*(1.-u.site.w));
  }
 }
 if(coastal&&depth>122.){
  let source=(u.eye.xz+u.art.xz)/u.weather.w;
  let clearWindow=1.-smoothstep(2300.,4518.,length(source-vec2f(31660.,-12555.)));
  if(clearWindow>0.){
   let mile=smoothstep(112.,1547.,depth);
   let basin=mix(vec3f(.125,.228,.389),vec3f(.35,.525,.727),smoothstep(4516.,44652.,depth));
   let veil=mix(basin,mix(air,horizonColor(-v),.68),smoothstep(44000.,76500.,depth));
   let fog=.31*(1.-exp(-depth*.000213))+.57*(1.-exp(-depth*.000027))+.12*smoothstep(44321.,79000.,depth);
   let surface=(p.y+u.art.y)/u.weather.w+u.region.z;
   let waterline=smoothstep(12517.,21000.,depth)*(1.-smoothstep(1.,11.,surface+depth*depth/12742000.));
   let channel=vec3f(.191,.373,.476)+vec3f(.118,.143,.161)*smoothstep(.977,1.,dot(reflect(v,vec3f(0.,1.,0.)),u.sun.xyz));
   let solid=mix(lit,channel,waterline);
   long=mix(long,mix(solid,veil,fog),mile*clearWindow*(1.-u.site.w));
  }
 }
 let marine=select(.0,.883,u.weather.z>=9.);
 let overcast=max(marine,.856*max(u.weather.x,u.weather.y));
 return mix(long,haze(p,lit),max(overcast,1.-smoothstep(6.,45.,depth)));
}
@fragment fn foliage(i:Out)->@location(0) vec4f{
 let k=i.kind;
 let p=i.world;
 let v=safeUnit(u.eye.xyz-p);let dist=length(u.eye.xyz-p);
 let desert=u.site.x==0.;
 let coastal=u.site.x==1.;
 let close=1.-smoothstep(25.,103.,dist);
 let a=i.ink.a;let normal=outward(i,v,.231);
 let q=(p+u.art.xyz)/u.weather.w;
 if(k==43u){return vec4f(underground(i,q,v,normal),1.);}
 // Sol Duc. Runoff, the four sheets, the peeling cedar rails and the
 // damp rock use separate grain directions and reflection roughness.
 if(k==50u||k==53u){
  let sheet=k==53u;
  let speed=select(1.25+2.*a,1.,sheet);
  let along=select(i.uv.y*.313,i.uv.y*1.983,sheet);
  let flow=vec2f(i.uv.x*.41,along-u.track.x*speed);
  let ripple=textureSample(mineral,repeatSampler,flow*vec2f(1.44,.484));
  let ribbon=textureSample(mineral,repeatSampler,flow*vec2f(3.58,.617)+ripple.g*.147);
  let bubble=textureSample(mineral,repeatSampler,flow*vec2f(5.37,1.37)+.079*ribbon.r);
  let pulse=.52*(ripple.g-.48)+.73*(ribbon.r-.51)+.46*(bubble.g-.48);
  let turbulence=select(.084+.19*i.ink.r,.391+.19*i.ink.r,a>.14&&a<.48);
  let broken=select(.0,smoothstep(.927,.996,i.ink.g)*.463,a<.15||a>.48);
  let spray=select(turbulence+broken,.695+.17*i.ink.g-.281*i.ink.r,sheet);
  let run=smoothstep(.38,.821,pulse+spray);
  let wave=relief(p,normal,.036*pulse,.694);
  let lit=seeSun(p,normal);
  let fresnel=pow(1.-sat(abs(dot(wave,v))),3.9);
  let inside=smoothstep(-14.,-.8,i.local.y);
  let tint=mix(vec3f(.012,.038,.04),vec3f(.016,.085,.071),inside);
  let blue=tint+vec3f(.32,.492,.557)*fresnel;
  let lace=vec3f(.818,.96,.971)*(.944+.587*pulse);
  let c=mix(blue,lace,run)*(.39+.54*inside+.39*lit);
  let wet=spec(wave,v,u.sun.xyz,.347,vec3f(.056))*lit;
  let twilight=vec3f(1.)-u.site.w*vec3f(.82,.72,.55);
  return vec4f(openAir(p,v,(c+wet)*twilight),1.);
 }
 if(k==49u||k==51u||k==52u){
  let wood=k==52u;
  let rock=k==49u;
  let scale=select(vec3f(.17,.39,.17),vec3f(.249,.65,.263),rock);
  let base=triplanar(mineral,i.local*scale,normal);
  let small=triplanar(mineral,i.local*1.48,normal);
  let flecks=textureSample(mineral,repeatSampler,i.uv*vec2f(4.06,.192));
  let noise=.73*(base.g-.49)+.519*(small.r-.442);
  var bump=.026*small.r+.035*base.g;
  var color=pigment(i.ink.rgb)*max(.23,1.+noise);
  var shininess=.51;
  if(rock){
   let wet=smoothstep(-10.7,-.34,i.local.y);
   let slope=normal.y+.56*base.r+.31*small.g;
   let seam=i.local.y*1.093+i.local.x*.323-i.local.z*.08+base.r*.77+small.g*.126;
   let ledge=abs(fract(seam)-.51);
   let crack=1.-smoothstep(.018,.119,ledge);
   let growth=wet*smoothstep(.59,.99,slope+noise*.91-.18*crack);
   let green=mix(vec3f(.017,.037,.004),vec3f(.164,.204,.039),sat(.52+noise*3.31));
   let mineralTint=vec3f(.839,.878,.964)*(.424+.573*wet);
   color=mix(color*mineralTint,green*(.57+small.g),growth);
   color*=1.-.34*crack;
   bump+=.093*noise-.024*crack;
   shininess=.279+.59*growth;
  }else if(wood){
   let grain=textureSample(mineral,repeatSampler,i.uv*vec2f(12.72,.831)+.14*flecks.g);
   let pores=.414*flecks.g+.586*grain.r;
   bump=.014*flecks.r+.007*grain.g;
   let age=1.-smoothstep(-.48,1.17,i.local.y);
   let bark=mix(vec3f(.106,.089,.054),vec3f(.212,.29,.061),smoothstep(.46,.65,base.r));
   let moss=smoothstep(.5,.82,base.r*.58+.42*small.g+.32*normal.y);
   color=mix(color*max(.39,.93+1.38*(pores-.485)),bark,age*.624*moss);
   if(a>.56&&a<.72){shininess=.21;color*=.53;}
   if(a>.33&&a<.42){color=bark;}
  }else{
   bump*=.28;
   color+=vec3f(.041,.06,.012)*base.g;
   shininess=.76;
  }
  let n=relief(p,normal,bump,close*.97);
  let vis=seeSun(p,n);
  let ambient=vec3f(.37,.468,.563)*(.63+.34*n.y)*(.47+.53*smoothstep(-11.,-.31,i.local.y));
  let sun=vec3f(1.54,1.258,.971)*(1.-.82*u.track.y);
  let diffuse=sat(dot(n,u.sun.xyz))+.087;
  let sparkle=spec(n,v,u.sun.xyz,shininess,vec3f(.04));
  let shadow=select(1.,wheelShadows(p).x,wood);
  let light=(color*ambient+vis*sun*(color*diffuse+sparkle*.609))*shadow;
  return vec4f(openAir(p,v,light*(1.-.808*u.site.w)),1.);
 }
 if(k==48u){
  // The road and rail have different roughness. Paint follows the arch
  // in local metres so it lines up from either bank at all tide levels.
  let concrete=triplanar(mineral,q*.488,normal);
  let gravel=triplanar(mineral,q*3.281,normal);
  let salt=triplanar(mineral,q*.173,normal);
  let steel=a>.48;
  let deck=a<.1&&normal.y>.7;
  let s=abs(i.local.z);
  let width=clamp(fwidth(s),.008,.91);
  let stripe=1.-smoothstep(.043-width,.078+width,abs(s-.113));
  let edge=1.-smoothstep(.039-width,.08+width,abs(s-3.39));
  let pigmentNoise=.87+.171*concrete.g+.096*gravel.r;
  var dye=pigment(i.ink.rgb)*max(.33,pigmentNoise+.315*(salt.r-.52));
  if(deck){
   let wheel=exp(-8.*pow(abs(abs(s-1.647)-.579),2.));
   dye*=vec3f(.605,.652,.701)*(.94-.16*wheel+.24*(concrete.g-.5)+.421*(gravel.r-.48));
   let age=.952-.31*smoothstep(.614,.95,concrete.b+.087*gravel.r);
   dye=mix(dye,vec3f(.842,.518,.074),stripe*age);
   dye=mix(dye,vec3f(.847,.821,.739),edge*age);
   dye*=1.-.42*smoothstep(3.66,4.28,s);
  }
  if(steel&&a<.8){
   let rust=smoothstep(.623,.886,salt.g+.198*concrete.g);
   dye=mix(dye,vec3f(.184,.057,.016),rust*.427);
  }
  let n=relief(p,normal,.012*concrete.r+.008*gravel.b,close*select(.71,.296,steel));
  let light=seeSun(p,normal);
  let fill=vec3f(.419,.483,.57)*(1.-.88*u.site.w);
  let sun=vec3f(1.604,1.316,.933)*sat(dot(n,u.sun.xyz))*light*(1.-u.track.y);
  let occlusion=mix(.451,1.,smoothstep(-.735,.21,normal.y));
  let gloss=select(.81,.365,steel);
  var lit=dye*(fill*occlusion+sun)*wheelShadows(p).x+spec(n,v,u.sun.xyz,gloss,vec3f(.045))*light*.62;
  if(a>.82){lit+=dye*(.128+.78*u.site.w);}
  return vec4f(openAir(p,v,lit),1.);
 }
 // Individually cut Joshua Tree monuments. The face stencil and actual
 // cuts use the same millimetre space. Each plank continues underneath the
 // pigment. The tree, bison and small script are carved into the wood.
 if(k==56u){
  // The fabrication changes at the booth. Thin coated metal, sand-float
  // plaster, load-bearing masonry, concrete and the folded steel deck.
  let t=i.local;
  let pane=a<.09;
  let stucco=a>.141&&a<.173;
  let earthen=a>.481&&a<.503;
  let rubble=a>.507&&a<.533;
  let metal=a>.191&&a<.379;
  let cement=a>.4&&a<.437;
  let bond=a>.544&&a<.569;
  let timber=a>.80&&a<.83;
  let notice=a>.731&&a<.768;
  let enamel=a>.668&&a<.717;
  let albedo=pigment(i.ink.rgb);
  let letters=textureSample(badge,linearSampler,i.uv).rgb;
  let patches=triplanar(mineral,t*.613,i.init);
  let grit=triplanar(mineral,t*2.81+vec3f(.36,.182,.481),i.init);
  let fleck=triplanar(mineral,t*6.15,i.init);
  let wood=textureSample(mineral,repeatSampler,vec2f(select(t.z,t.x,abs(i.init.z)>.61)*.419,t.y*6.351+patches.g*.18));
  let tooth=.507*grit.r+.291*fleck.g+.202*patches.b;
  let sand=.511*fleck.r+.27*grit.b+.219*patches.r;
  let line=i.uv/vec2f(.4064,.1016);
  let units=line+vec2f(floor(line.y)*.5,0.);
  let cut=.5-abs(fract(units)-.5);
  let pixel=max(fwidth(line.x)*4.,fwidth(line.y));
  let resolve=1.-smoothstep(.24,1.16,pixel);
  let joint=resolve*(1.-smoothstep(.017,.062+.34*pixel,min(cut.y,cut.x*4.)));
  let cell=fract(dot(floor(units),vec2f(.741632,.43021)));
  let shift=1.+.181*resolve*(cell-.5)-.243*joint;
  var shade=1.+.096*(tooth-.5);
  if(stucco){shade=.68+.606*sand;}
  if(cement){shade=.399+1.146*tooth;}
  if(bond){shade=(.387+.787*tooth+.409*sand)*shift;}
  if(timber){shade=.388+1.05*wood.r+.168*grit.g;}
  var base=albedo*shade;
  if(stucco&&a>.160){
   let worn=smoothstep(.55,.733,.34*patches.r+.47*grit.g+.19*fleck.b);
   let band=1.-smoothstep(.012,.53,t.y-.33*(patches.r-.446));
   let trowel=.952+.67*(sand-.48)+.613*(patches.g-.511)+.164*(grit.a-.5);
   base=albedo*max(.436,trowel)*mix(vec3f(1.),vec3f(.472,.374,.276),.612*worn+.623*band);
  }
  if(a>.243&&a<.258){
   let seep=1.-smoothstep(.021,.527,t.y+.22*(grit.b-.48));
   let smudge=smoothstep(.561,.69,patches.r*.433+grit.r*.359+fleck.g*.208);
   let rim=1.-smoothstep(.038,.463,t.y);
   let finish=1.+.381*(patches.b-.46)+.356*(tooth-.472)-.097*rim;
   base=albedo*finish*mix(vec3f(1.),vec3f(.36,.332,.265),.44*seep+.41*smudge);
  }
  let plank=a>.781&&a<.797;
  // The end grain stays on the cap. Each four-board top and its wider
  // seat have different scratches, stains and wear along the long sides.
  let seat=t.y<.565;
  let uvBoard=vec2f(t.x,select(t.y+1.47,t.z,abs(i.init.y)>.54));
  let slot=select(floor(t.z/.181),select(-3.,3.,t.z>0.),seat);
  let uvSlat=uvBoard*vec2f(.531,8.79)+slot*vec2f(.5927,.217);
  let fiber=textureSample(mineral,repeatSampler,uvSlat+vec2f(grit.r*.042,patches.b*.129));
  let gap=select(.0905-abs(t.z-(slot+.5)*.181),.1245-abs(abs(t.z)-.589),seat);
  let wear=min(gap,select(1.0545,1.007,seat)-abs(t.x));
  let lips=1.-smoothstep(.002,.018+fwidth(t.z),wear);
  let age=.341*fiber.g+.351*fiber.r+.218*grit.r+.09*patches.r;
  let pores=smoothstep(.589,.727,age+.157*(sand-.449));
  let streak=age*.508+.337*patches.r+.155*wood.g;
  if(plank){
   let grainTone=1.+1.32*(age-.492)+.596*(streak-.5)+.397*(sand-.5);
   let stain=mix(vec3f(1.),vec3f(.64,.504,.417),pores*.797);
   let endCut=1.-.13*smoothstep(.924,1.061,abs(t.x));
   let light=mix(albedo*stain,vec3f(.891,.724,.579),lips*close*.272);
   base=light*max(.32,grainTone)*endCut;
  }
  if(a>.349&&a<.357){
   // Rust through the mid band where the rim stays wet longest. Soot
   // darkens the top edge. Deep brown steel shows between the patches.
   let noise=.433*grit.r+.267*patches.r+.3*fleck.g;
   let band=1.-smoothstep(.047,.233,abs(t.y-.184+.24*(grit.g-.483)));
   let rust=smoothstep(.48,.683,noise+.173*band-.096);
   let heat=smoothstep(.172,.387,t.y+.304*(tooth-.5));
   let patina=mix(vec3f(.085,.073,.072),vec3f(.294,.116,.051),rust);
   let ash=smoothstep(.507,.694,sand+.041*grit.g)*band;
   base=mix(patina,vec3f(.021,.019,.023),heat)*(.684+1.12*(fleck.g-.27))+.292*ash;
  }
  let aggregate=a>.45&&a<.48;
  let cotton=a>.62&&a<.65;
  let grid=i.uv*vec2f(1.9,1.);
  let fadeStars=1.-smoothstep(.014,.075,fwidth(grid.x)+fwidth(grid.y));
  if(cotton){
   let stripe=floor(grid.y*13.)%2.;
   let white=vec3f(.921,.858,.759);
   let red=vec3f(.534,.012,.033);
   let navy=vec3f(.013,.035,.148);
   base=mix(red,white,stripe);
   if(grid.x<.76&&grid.y<7./13.){
    let row=clamp(round(grid.y*130./7.),1.,9.);
    let head=1.+(1.-row%2.);
    let col=head+2.*clamp(round((grid.x*12./.76-head)*.5),0.,6.-head);
    let point=grid-vec2f(col*.76/12.,row*7./130.);
    let angle=atan2(point.x,-point.y);
    let fold=abs(fract(angle/1.25663706+.5)-.5)*1.25663706;
    let label=1.-smoothstep(.95,1.094,length(point)*cos(1.25663706-fold)/.009508);
    base=mix(navy,white,mix(.092,label,fadeStars));
   }
   base*=.67+.623*fleck.g;
  }
  if(earthen){
   // A thin earthen skim over the adobe. Wind scour reveals the redder
   // aggregate at the foot and along the exposed upper edges.
   let exposure=min(i.uv.y,1.-i.uv.y);
   let worn=1.-smoothstep(.005,.059,exposure-.31*(sand-.49)-.12*(patches.b-.47));
   let spots=smoothstep(.581,.679,.5*patches.r+.37*grit.r+.13*fleck.g);
   let chips=vec3f(.741,.522,.418)*(.526+.944*tooth);
   let gaps=1.-.482*smoothstep(.653,.771,fleck.b+.126*grit.g);
   base=albedo*mix(vec3f(1.),chips,.632*worn+.358*spots)*
    max(.336,1.+1.68*(sand-.503)+.939*(patches.r-.48)+.598*(grit.r-.465))*gaps;
  }
  if(rubble){base=albedo*max(.291,.994+1.8*(tooth-.491)+.98*(grit.g-.493));}
  if(aggregate){
   let uneven=.277*patches.r+.372*grit.g+.351*fleck.r;
   let dust=vec3f(1.091,.927,.633)*smoothstep(.48,.644,uneven);
   let pitting=smoothstep(.56,.861,fleck.g+.231*patches.r);
   base=albedo*max(.156,.791+2.34*(uneven-.5)-.44*pitting+.33*(grit.r-.371))+.144*dust;
  }
  if(enamel){
   // Fine sand borne against the front of a printed panel. Keep the
   // irregular highlights underneath the lettering so it holds at speed.
   let oxidized=smoothstep(.39,.596,.43*patches.g+.31*fleck.r+.26*grit.a);
   base=base*(.88+.177*oxidized+.281*(grit.g-.48))+.009*sq(oxidized);
   base=mix(base,select(vec3f(.009,.006,.004),vec3f(.99,.956,.907),a>.697),letters.r);
  }
  // Historic trail exhibits have photographic print under a powder
  // coated frame. The sheet takes the same light and shadows as the stand.
  if(a>.84&&a<.862){
   let print=textureSample(fibers,linearSampler,i.uv).rgb;
   base=print*(.972+.083*tooth);
  }
  // Notice panels have their own type plate. No mutable fees are baked in.
  let page=i.uv*2048.-vec2f(1466.,1500.);
  let dp=max(1.,fwidth(page.y));
  if(notice){
   let edge=min(abs(page.y-59.),min(abs(page.y-234.),abs(page.y-362.)));
   let band=1.-smoothstep(9.5-dp*.5,9.5+dp*.5,min(edge,page.y-30.));
   let darkBoard=i.ink.g<.56;
   let white=select(vec3f(.865,.793,.692),vec3f(.147,.031,.018),darkBoard);
   let ink=select(vec3f(.074,.036,.024),vec3f(.885,.831,.739),darkBoard);
   let rule=(1.-smoothstep(.12,.78+dp*.55,abs(page.x-279.)))*step(page.y,346.)*step(65.,page.y);
   let wash=.032*floor((page.y-78.)/31.%2.)*step(77.,page.y)*step(page.y,188.);
   let color=mix(white,ink,clamp(max(band,rule*.46)+wash,0.,1.));
   base=mix(color,mix(ink,white,band),letters.b);
   let card=vec2f(page.x-98.,page.y-412.);
   if(abs(card.y)<16.&&card.x>0.&&card.x<358.){
    let id=floor(card.x/62.);
    let left=card.x-id*62.;
    let stripe=select(vec3f(.038,.129,.104),vec3f(.237,.117,.071),id%2.>.5);
    if(left<47.){base=mix(white,stripe,.64+smoothstep(-4.,2.,card.y)*.31);}
   }
   base*=.936+.105*tooth;
  }
  let gn=mineralSlope(t*1.42,i.init);
  let slope=vec3f(gn.x*i.open.x-gn.z*i.open.y,gn.y,gn.z*i.open.x+gn.x*i.open.y);
  let carved=aggregate||stucco||cement||bond||timber||earthen||rubble;
  let grain=inclined(normal,slope*close*select(.029,select(1.06,1.68,bond||aggregate||earthen||rubble),carved));
  let grooves=select(0.,-.0035*joint,bond);
  let n=relief(p,grain,select(grooves,.0023*age-.0014*pores,plank),.87*close);
  let vis=seeSun(p,normal);
  let sunlit=(1.-u.track.y)*vis;
  let floorAO=select(mix(.53,1.,smoothstep(-.004,.852,t.y)),.979,cement);
  let gridUV=(q.xz-u.region.xy)/512.+.500976563;
  let footprint=textureSampleLevel(footway,linearSampler,gridUV,0.);
  let footLight=select(1.,1.-.88*footprint.r,aggregate||cement);
  let ao=floorAO*wheelShadows(p).x*footLight;
  let sky=(vec3f(.392,.494,.613)+vec3f(.167,.107,.061)*(.633-.364*n.y))*ao*(1.-.893*u.site.w);
  let sun=vec3f(1.641,1.317,.81)*sat(dot(n,u.sun.xyz))*sunlit*ao;
  let rough=select(select(.774,.459,metal),.32,enamel);
  var lit=base*(sky+sun)+spec(n,v,u.sun.xyz,rough,vec3f(.038))*sunlit*.529;
  if(pane){
   // Two depths behind the sliding glass. Reflected light and the far
   // mullion move in opposite directions when passing a service window.
   let ray=vec3f(dot(v.xz,i.open),v.y,dot(v.xz,vec2f(-i.open.y,i.open.x)));
   let cosine=max(.128,dot(n,v));
   let interior=t-ray*min(3.576,1.976/cosine);
   let near=t-ray*(.374/cosine);
   let across=select(interior.x,interior.z-.366,abs(i.init.x)>.7);
   let opening=(1.-smoothstep(.674,.712,abs(across)))*(1.-smoothstep(.501,.522,abs(interior.y-1.542)));
   let mullion=smoothstep(.014,.046,abs(across));
   let desk=1.-smoothstep(.891,.919,near.y);
   var inside=mix(vec3f(.025,.027,.03),vec3f(.098,.175,.196),opening*mullion);
   inside=mix(inside,vec3f(.073,.046,.031),desk);
   let r=reflect(-v,n);
   let peak=.149+.052*sin(r.x*16.311+r.z*7.61)+.017*sin(79.*r.z+32.*r.x)+.009*cos(r.x*132.);
   let ridge=mix(vec3f(.263,.198,.145),vec3f(.175,.203,.25),smoothstep(.015,.119,r.y));
   let skyColor=mix(vec3f(.537,.739,.892),vec3f(.085,.231,.427),sat(r.y+.075));
   let panorama=mix(ridge,skyColor,smoothstep(peak-.008,peak+.018,r.y));
   let fresnel=.192+.484*pow(1.-min(cosine,1.),4.);
   lit=(inside+panorama*fresnel*vec3f(.376,.804,.976))*(1.-.908*u.site.w);
   if(a>.028&&a<.041){
    // The sunlit trees in front of Black Rock are reflected at two
    // different depths. Use the same roll and scale as the real trunks.
    let reflected=vec3f(dot(r.xz,i.open),r.y,dot(r.xz,vec2f(-i.open.y,i.open.x)));
    let dir=reflected.xy/max(.16,reflected.z);
    let closeRay=t.xy+(8.51-t.z)*dir;
    let farRay=t.xy+(17.29-t.z)*dir;
    let nearUV=vec2f(264.,1746.33)+clamp(closeRay*vec2f(10.,-8.),vec2f(-252.,-56.),vec2f(252.,14.));
    let farUV=vec2f(784.,1746.33)+clamp(farRay*vec2f(10.,-8.),vec2f(-252.,-56.),vec2f(252.,14.));
    let level=clamp(log2(max(.6,dist*.024)),0.,2.3);
    let tree=textureSampleLevel(badge,linearSampler,nearUV/2048.,level).r;
    let path=textureSampleLevel(badge,linearSampler,farUV/2048.,level+.41).r;
    let dark=vec3f(.089,.071,.056);
    let uphill=vec3f(.356,.299,.221)+.086*r.y;
    let farColor=mix(uphill,skyColor,smoothstep(peak*.39-.016,peak*.39+.021,r.y));
    let bushes=max(tree*.919,path*.787);
    let outside=mix(farColor,dark,bushes*(1.-smoothstep(6.11,6.66,closeRay.y)));
    let closed=smoothstep(2.13,2.38,t.y+dir.y*.87);
    let parallel=fract(abs(interior.x+interior.z)*.812);
    let blinds=smoothstep(.01,.04,min(parallel,1.-parallel));
    let wall=vec3f(.064,.048,.037)*(.421+.579*blinds);
    let inLight=wall+.046*vec3f(.56,.71,.66)*smoothstep(.69,1.35,interior.y);
    let glass=inLight+mix(outside,vec3f(.085,.057,.039),closed)*(.176+.641*fresnel);
    lit=glass*mix(vec3f(.768,.944,.866),vec3f(.32,.24,.19),.19+.777*u.site.w);
   }
   lit+=spec(n,v,u.sun.xyz,.108,vec3f(.045))*sunlit;
  }
  if(a>.875&&a<.905){lit+=vec3f(1.,.719,.388)*(.068+u.site.w*2.41);}
  if(a>.929&&a<.955){lit+=vec3f(.223,.221,.206);}
  return vec4f(openAir(p,v,lit),1.);
 }
 if(k==55u){
  let plank=a<.18;
  let carving=a>.39&&a<.505;
  let board=plank||carving;
  let fastener=a>.19&&a<.31;
  let label=textureSample(badge,linearSampler,i.uv).rgb;
  let text=select(.0,label.r,a>.11&&a<.132);
  let isFace=a>.432&&a<.463;
  let green=select(.0,label.b,isFace);
  let cream=select(.0,label.g,isFace);
  let paint=max(text,max(green,cream));
  let surface=i.local;
  let clay=triplanar(mineral,surface*2.136+vec3f(.47,.29,.96),i.init);
  let sand=triplanar(mineral,surface*5.64,i.init);
  let layer=triplanar(mineral,surface*.658+vec3f(.04,.3,.14),i.init);
  let aggregate=.392*clay.r+.31*sand.g+.298*clay.b;
  let boardSpace=select(surface.xy,surface.yx,carving);
  let knot=.128*layer.b+.029*clay.g+.006*sand.b;
  let curl=boardSpace.y-.056*smoothstep(.2,.53,layer.r)*layer.r+knot*.34;
  let splinter=textureSample(mineral,repeatSampler,vec2f(boardSpace.x*.281,curl*6.42));
  let thin=textureSample(mineral,repeatSampler,vec2f(boardSpace.x*.9,curl*17.21+splinter.g*.171));
  let wood=.486*splinter.r+.31*thin.g+.204*splinter.b;
  let checks=smoothstep(.67,.931,thin.a*.61+splinter.r*.49);
  let split=smoothstep(.51,.87,layer.g+.093*thin.r)*checks;
  let masonry=a>.686&&a<.714;
  let units=i.uv/vec2f(.4064,.1016);
  let brick=units+vec2f(floor(units.y)*.5,0.);
  let halfCell=abs(fract(brick)-.5);
  let pixel=max(fwidth(units.x)*4.,fwidth(units.y));
  let resolve=1.-smoothstep(.25,1.08,pixel);
  let joint=resolve*(1.-smoothstep(.018,.057+pixel*.34,min(.5-halfCell.y,(.5-halfCell.x)*4.)));
  let brickTint=1.+.139*resolve*(fract(dot(floor(brick),vec2f(.7325,.372)))-.5)-.267*joint;
  // Booted blocks and curved returns share a 42 cm tile of fine grain.
  // Derivatives are taken before wrapping into the spare green/blue area.
  let axisZ=abs(i.init.z)>abs(i.init.x);
  let cap=abs(i.init.y)>.728;
  let course=select(select(surface.zy,surface.xy,axisZ),surface.xz,cap);
  let block=course*2.38+layer.rr*.048+clay.gg*.011;
  let dx=dpdx(block)*.25;let dy=dpdy(block)*.25;
  let mill=fract(block)*.25;
  let detail=1.-smoothstep(.014,.073,max(length(dx),length(dy)));
  let chip=textureSampleGrad(badge,linearSampler,mill+vec2f(1488.,904.)/2048.,dx,dy).gb;
  let pores=textureSampleGrad(badge,linearSampler,mill+vec2f(1488.,1496.)/2048.,dx,dy).g;
  let sandCast=(pores-.467)*detail;
  let marbled=clamp(.934+.654*(aggregate-.48)+.497*(layer.g-.5)+1.28*sandCast,.22,1.52);
  let boardTone=max(.424,.959+1.81*(wood-.5)+.617*(layer.g-.5)-.55*split);
  var base=pigment(i.ink.rgb)*select(marbled,boardTone,board);
  base*=select(1.,brickTint,masonry);
  let ink=clamp(.839+.221*wood-.09*checks,.535,1.);
  let teal=select(vec3f(.004,.044,.055),vec3f(.013,.008,.007),surface.y<1.166);
  base=mix(base,teal*boardTone,green);
  base=mix(base,vec3f(.954,.876,.74)*ink,cream);
  base=mix(base,vec3f(.903,.877,.827)*ink,text);
  // Darken only the shoulders of the grooves. Grain is much finer than
  // the chiseled profile, with a different highlight width on the paint.
  let shelf=1.-1.47*paint*(1.-paint)*(1.-smoothstep(4.,21.,dist));
  let gouge=(.0037-.0011*green)*paint;
  let grainDepth=wood*.0018-.0038*split-gouge;
  // Pre-filtered surface gradients in local coordinates give aggregate
  // and wood continuous highlights in a slow, close pass.
  let stoneGrain=(vec3f(chip,.5)-vec3f(.5))*detail;
  let casts=select(select(stoneGrain.zyx,stoneGrain,axisZ),stoneGrain.xzy,cap);
  let grit=mineralSlope(surface*.811,i.init)*.487+1.473*casts;
  let scratch=mineralSlope(surface*select(vec3f(.81,2.74,.56),vec3f(2.6,.74,.56),carving),i.init)*.213;
  let gn=select(grit,scratch,board);
  let slope=vec3f(gn.x*i.open.x-gn.z*i.open.y,gn.y,gn.z*i.open.x+gn.x*i.open.y);
  let roughN=inclined(normal,slope*close*select(1.,.17,fastener));
  let n=relief(p,roughN,select(-.0034*joint,grainDepth,board),.73*close);
  let vis=seeSun(p,normal);
  let atm=1.-u.track.y;
  let mount=(surface.xy-vec2f(1.663,1.527))/vec2f(.001862,-.001812)+vec2f(1742.,419.);
  let contact=textureSample(badge,linearSampler,clamp(mount,vec2f(1459.,5.),vec2f(2018.,836.))/2048.).gb;
  let shadow=dot(contact,vec2f(.427,.372))*select(0.,1.,a>.61&&a<.623&&surface.z>.53);
  let ao=mix(.48,1.,smoothstep(-.06,.75,surface.y))*(1.-shadow);
  let sky=(vec3f(.393,.513,.682)+vec3f(.144,.095,.045)*(.64-.4*n.y))*ao*(1.-.88*u.site.w);
  let sun=vec3f(1.473,1.142,.808)*sat(dot(n,u.sun.xyz))*vis*atm*(1.-.37*shadow);
  let rough=select(select(.82,.641,board),.405,fastener);
  let shine=spec(n,v,u.sun.xyz,rough,vec3f(.032))*vis*.41;
  var lit=base*(sky+sun)*wheelShadows(p).x*shelf+shine;
  lit+=text*vec3f(.136,.111,.085)*atm;
  return vec4f(openAir(p,v,lit),1.);
 }
 if(k==47u){
  // Bleached granite masonry, straight grain on the booth and a reflection
  // in each pane. Quarter-turn the grain at sill and lintel height.
  let axis=select(i.local.x,i.local.z,abs(normal.x)>.661);
  let along=select(i.local.y,axis,i.local.y>2.32||abs(normal.y)>.6);
  let across=select(axis,i.local.y,i.local.y>2.32||abs(normal.y)>.6);
  let bands=textureSample(mineral,repeatSampler,vec2f(along*.391,across*4.926));
  let streaks=textureSample(mineral,repeatSampler,vec2f(along*.637,across*9.1)+.134*bands.r);
  let fleck=triplanar(mineral,q*.764,normal);
  let grit=triplanar(mineral,q*4.43,normal);
  let rock=a>.52&&a<.68;
  let timber=a<.18;
  let pane=a>.34&&a<.48;
  let metal=a>.18&&a<.34;
  let grain=.496*bands.g+.357*streaks.g+.147*streaks.r;
  let tooth=.536*fleck.g+.464*grit.r;
  let rough=select(select(.676,.331,metal),.824,rock);
  let albedo=select(select(1.,.28+1.557*grain,timber),.147+1.872*tooth,rock);
  let dye=pigment(i.ink.rgb)*albedo;
  let atm=1.-u.track.y;
  let n=relief(p,normal,select(select(0.,grain*.006,timber),tooth*.029,rock),.93*close);
  let vis=seeSun(p,normal);
  let ao=mix(.473,1.,smoothstep(.0,1.21,i.local.y));
  let sky=vec3f(.485,.579,.707)*ao*(1.-.88*u.site.w);
  let sun=vec3f(1.637,1.338,.86)*sat(dot(n,u.sun.xyz))*vis*atm;
  var lit=dye*(sky+sun)*wheelShadows(p).x+spec(n,v,u.sun.xyz,rough,vec3f(.036))*vis*.47;
  if(pane){
   // A recess behind each pane. The desk and frame have different
   // parallax from the reflected ridge and pine silhouettes outdoors.
   let tilt=normalize(n+vec3f(.003,grain*.036-.016,.001));
   let r=reflect(-v,tilt);
   let visSide=sat(dot(n,v));
   let see=i.local-v*.645/max(.26,visSide);
   let crossbar=abs(see.y-1.145);
   let alongWall=select(see.x,see.z,abs(n.x)>.65);
   let mullion=abs(fract(.934*alongWall+.48)-.5);
   let entry=vec3f(.081,.041,.014)*(.74+grain);
   let shade=smoothstep(.04,.06,mullion)*smoothstep(.032,.042,crossbar);
   let gold=smoothstep(.444,1.5,see.y)*(1.-smoothstep(1.75,2.23,see.y));
   let room=entry+shade*(vec3f(.217,.138,.078)*gold+vec3f(.035,.071,.062));
   let h=atan2(r.x,r.z)*8.3+.026*axis;
   let w=abs(fract(h)-.5);
   let profile=.46+.334*sin(floor(h)*9.24)-w*1.625+.068*sin(r.y*64.);
   let trees=1.-smoothstep(-.057,.026,r.y-profile);
   let hillside=max(.0,.124+.063*sin(2.38*h)+.027*cos(.84*h));
   let ridge=smoothstep(hillside-.019,hillside+.012,r.y);
   let forest=mix(vec3f(.169,.149,.098),vec3f(.051,.084,.059),smoothstep(-.133,.12,r.y));
   let sky=mix(vec3f(.526,.421,.295),vec3f(.868,1.,1.238),ridge);
   let reflected=mix(sky,forest,trees)*(1.-.76*u.site.w);
   let sheen=.137+.61*pow(1.-visSide,3.2);
   lit=mix(room*(.967+u.site.w*1.426),reflected,sheen)+reflected*(.16+.158*tooth);
   lit+=vec3f(.973,.716,.396)*smoothstep(.965,1.,dot(r,u.sun.xyz))*atm*(1.-trees);
  }
  if(a>.72&&a<.82){lit+=vec3f(.51,.351,.21);}
  if(a>.84&&a<.93){lit=vec3f(3.16,1.879,.77);}
  return vec4f(openAir(p,v,lit),1.);
 }
 if(k==46u){
  // Growth rings and hairline checks run along each cross plank. Edge
  // rails carry the opposite grain and a darker iron oxide colour.
  let rail=abs(i.local.z)>1.026||i.local.y< -.054;
  let uv=select(i.local.zx,i.local.xz,rail);
  let stripe=textureSample(mineral,repeatSampler,uv*vec2f(.19,4.2));
  let split=textureSample(mineral,repeatSampler,uv*vec2f(.59,7.3)+stripe.g*.067);
  let check=smoothstep(.62,.88,split.g*.72+stripe.r*.51);
  let timber=max(.44,.978+.48*(stripe.g-.489)+.38*(split.g-.49)-.23*check);
  let color=pigment(i.ink.rgb)*timber*mix(vec3f(1.),vec3f(.72,.767,.746),select(.0,.48,rail));
  let n=relief(p,normal,stripe.g*.004+split.r*.0013,.67*close);
  let light=seeSun(p,normal);
  let contact=wheelShadows(p).x;
  let recess=smoothstep(-.29,.04,i.local.y);
  let shade=(.28+.72*recess)*(.813+.187*(1.-smoothstep(.89,1.04,abs(i.local.z))));
  let lit=(vec3f(.383,.413,.466)*(1.-.81*u.site.w)+vec3f(1.48,1.166,.857)*sat(dot(n,u.sun.xyz))*light*(1.-u.track.y));
  let l=color*lit*contact*shade+spec(n,v,u.sun.xyz,.668,vec3f(.041))*light*.48;
  return vec4f(openAir(p,v,l),1.);
 }
 if(k==44u){
  let grain=triplanar(mineral,q*.316,normal);
  let fleck=triplanar(mineral,q*1.86,normal);
  let stain=triplanar(mineral,q*.077,normal);
  let n=inclined(normal,mineralSlope(q*.73,normal)*.48);
  let stone=pigment(i.ink.rgb)*max(.24,.914+1.33*(grain.g-.48)+.87*(fleck.r-.43)+.52*(stain.r-.51));
  let light=seeSun(p,normal)*sat(dot(n,u.sun.xyz));
  let ao=mix(.41,1.,smoothstep(-.06,.433,i.local.y));
  let wall=stone*(vec3f(.348,.414,.542)+vec3f(1.75,1.34,.934)*light*(1.-u.track.y))*ao;
  return vec4f(openAir(p,v,wall),1.);
 }
 let uv=(q.xz-u.region.xy)/512.+.50097656;
 let ext=max(abs(uv.x-.5),abs(uv.y-.5));
 let shade=textureSampleLevel(footway,linearSampler,uv,0.).rgb*(1.-smoothstep(.35,.49,ext));
 var n=normal;
 var albedo=vec3f(.0);
 var wood=.0;var leaf=.0;var alpha=1.;var bounce=.0;
 var ao=1.;
 let isStone=k==34u||k==40u||k==42u;
 if(isStone){
  let g=triplanar(mineral,.43*q,n);
  let veins=triplanar(mineral,q*vec3f(.126,.305,.126)+g.r*.027,n);
  let small=triplanar(mineral,1.86*q+veins.r*.04,n);
  let quartz=triplanar(mineral,q*6.38,n);
  let t=sat(i.ink.r+.335*(veins.g-.5)+.408*(g.g-.43)+.47*(small.r-.51));
  let floorColor=select(vec3f(.197,.22,.202),vec3f(.32,.171,.092),desert);
  let cap=select(vec3f(.677,.681,.654),vec3f(.896,.618,.382),desert);
  albedo=mix(floorColor,cap,t);
  let intertidal=coastal&&q.x< -52619.&&q.y+u.region.z<9.;
  let damp=smoothstep(.44,.794,.607*g.g+.55*veins.g+.18*n.y);
  if(intertidal){
   let coal=vec3f(.049,.054,.063)+vec3f(.23,.197,.162)*t*t;
   albedo=mix(albedo*vec3f(.382,.41,.456),coal,select(.0,.94,k==40u));
  }
  if(coastal&&!intertidal){albedo=mix(albedo*.614,vec3f(.074,.132,.038)*(1.06+.479*quartz.g),damp);}
  let stain=.738+.264*i.uv.x;
  let crack=1.-.69*smoothstep(.053,.771,i.ink.g+.073*(small.g-.5));
  albedo*=stain*crack*max(.246,.78+.491*(g.g-.463)+.448*(small.g-.49)+.483*quartz.a);
  albedo*=i.extra.rgb;
  // Broad exfoliation changes the silhouette, quartz gives a much
  // smaller rake to the normals. Clamp screen derivatives at a grazing
  // light so a near-horizontal patch doesn't flash black in one pixel.
  let mineralN=select(1.12,.854,desert)*mineralSlope(q*.153,normal)+select(1.48,.762,desert)*mineralSlope(q*.719,normal);
  let micro=relief(p,normal,.053*small.g+.013*quartz.a,select(.53,.176,desert));
  n=normalize(mix(n,inclined(micro,mineralN),.53+.441*close));
  ao=(.56+.44*smoothstep(.062,.55,i.uv.x))*i.open.x;
  if(k==42u){
   // Slate faces. Salt and lichens catch on dry ledges, dark tidal
   // varnish wraps the submerged base. Strata lean up the same beds
   // and cross the broken shelves of the authored meshes.
   let lift=q.y+u.region.z;
   let strata=triplanar(mineral,vec3f(q.x*.041,q.y*.113-q.z*.088,q.z*.042),normal);
   let band=smoothstep(.255,.76,strata.g+.416*(strata.r-.416)+.35*(veins.g-.55));
   let high=smoothstep(10.,35.,lift);
   let blotch=mix(vec3f(.619,.739,.806),vec3f(1.18,1.061,.921),band);
   let wet=smoothstep(1.8,6.,lift+1.7*(veins.r-.5));
   let dryStone=mix(vec3f(.119,.137,.15),vec3f(.588,.602,.578),sat(.49*t+band*.51));
   let scale=1.+1.56*(strata.g-.49)+.739*(g.r-.512)+.691*(small.g-.485);
   albedo=blotch*dryStone*mix(.26,1.,wet)*crack*clamp(scale,.36,1.6);
   let green=smoothstep(.53,.75,.42*normal.y+.657*veins.g+.38*g.r+.14*(band-.6));
   albedo=mix(albedo,vec3f(.135,.204,.046)*(.39+1.27*quartz.g),green*wet*high);
   let flake=inclined(n,mineralSlope(q*.077,normal)*2.731);
   n=normalize(mix(n,flake,.768));
   ao*=.81+.19*wet;
  }
  if(desert){
   let run=triplanar(mineral,q*vec3f(.148,.051,.136)+veins.g*.029,normal);
   let stainLine=smoothstep(.369,.629,run.g+.24*(small.g-.5)+.26*(veins.g-.46));
   let oxide=i.ink.b*.39+.65*stainLine-.21*n.y;
   let worn=vec3f(.387,.282,.222)+.55*vec3f(.845,.736,.666)*(.44+small.g);
   albedo*=mix(worn+vec3f(.279,.314,.346),vec3f(.68,.552,.5),sat(oxide));
   albedo*=max(.3,1.+.77*(small.r-.51)+.58*(veins.g-.502)+.62*(quartz.g-.5));
   albedo=mix(albedo,vec3f(.782,.675,.553)*(.51+.86*small.g),i.uv.y*.647);
   let patina=relief(p,normal,.077*run.g+.039*g.r+.013*veins.g,.195+.163*close);
   n=normalize(n+(patina-normal)*.756);
   let varnish=.45+.68*stainLine;
   albedo*=mix(vec3f(1.),vec3f(.795,.739,.715),varnish*.634);
   // Long joints on the crags beside Quail Springs Road and Utah Trail.
   // The beds dip into the hill. Use the same field on abutting rocks so
   // the close detail survives when the skyline switches to a coarser mesh.
   let westFace=q.x< -6500.&&q.z< -6080.;
   let northFace=q.x>11100.&&q.x<13224.&&q.z< -5950.;
   let ranch=q.x>1390.&&q.x<2195.&&q.z>2776.&&q.z<3450.;
   let crossing=abs(q.x-758.)<92.&&abs(q.z+43.)<86.;
   // Pale freshly exposed rock amid iron-stained blocks. Local geometry
   // supplies the large seams. Only occasional thin veins cross the face.
   let cove=k==34u&&q.x> -27.&&q.x<3450.&&q.z> -9370.&&q.z< -7170.;
   if(cove){
    let bark=q-vec3f(1000.,-300.,-9000.);
    let sheet=dot(bark,vec3f(.044,-.118,-.037))+.173*(run.g-.5)+.056*(g.r-.45)+.013*(small.r-.45);
    let w=abs(fract(sheet+.55)-.5);
    let finger=smoothstep(.55,.736,.683*veins.r+.44*run.g+.193*(g.r-.46));
    let trough=(1.-smoothstep(.003,.016+min(.126,fwidth(w)),w))*finger;
    let split=sat(.884*trough+.668*i.ink.g+.412*(g.g-.431));
    let dike=(1.-smoothstep(.006,.014+fwidth(w)*.51,abs(w-.191)))*(1.-finger);
    let bleach=sat(2.62*veins.r+2.38*run.g+1.432*g.r+.614*small.g-2.96);
    let lightFace=sat(.513*bleach+.492*t+.342*dike+.177*normal.y);
    let veinTone=mix(vec3f(.294,.205,.164),vec3f(.769,.69,.629),lightFace);
    let speckle=clamp(.821+.653*(veins.g-.491)+1.04*(g.r-.474)+.831*(small.r-.49)+.561*(quartz.g-.5)+.301*quartz.a,.326,1.623);
    let faceColor=veinTone*speckle*mix(.742,1.,sat(i.uv.x+.144))*(1.-.641*split);
    let edges=relief(p,n,.416*veins.r+.078*g.g+.197*run.g-.062*split+.022*dike,.214);
    n=normalize(mix(n,edges,.418));
    // Loose pale blocks sit below streaks of varnish in the upper
    // cracks. Break the rock streaks at changes of plane. The channels
    // fall down the wall, including across abutting geometry.
    let seep=triplanar(mineral,bark*vec3f(.509,.155,.564)+.106*veins.g+.048*g.r,normal);
    let drip=triplanar(mineral,bark*vec3f(2.78,.787,2.64)+.128*run.g+.043*g.r,normal);
    let ledge=sat(1.35-1.36*abs(normal.y));
    let cup=sat(.31+.42*ledge+.29*run.g+.429*(seep.r-.511));
    let mark=.407*seep.g+.186*drip.g+.187*g.g+.211*run.r+.161*(small.r-.517);
    let fresh=1.-smoothstep(.14,.567,t);
    let lips=smoothstep(.538,.64,mark+.022*i.ink.g);
    let reach=smoothstep(-300.23,-291.4,q.y+2.54*(veins.r-.487));
    let stainDark=sat(1.37*lips*cup+.069*fresh+.158*seep.g+.066*i.ink.b);
    let peel=(1.-smoothstep(.394,.476,mark))*(1.-.75*normal.y*normal.y);
    let crust=mix(vec3f(.772,.588,.473),vec3f(.576,.338,.223),reach);
    let high=mix(vec3f(.864,.839,.805),vec3f(.884,.831,.803),lightFace);
    let exposed=mix(faceColor,high*speckle*(1.-split*.527),peel*.6);
    let pink=mix(exposed,crust*speckle*(.352+.534*lightFace),stainDark*.941);
    let oxide=mix(vec3f(1.15,1.036,.969),vec3f(1.219,.937,.814),reach);
    let raised=relief(p,n,.074*drip.r+.224*seep.g-.093*lips-.049*split+.046*quartz.a,.174);
    n=normalize(mix(n,raised,.65*ledge));
    // Very light sand-scoured feet sit under more ochre-stained faces.
    // In dark joints the shadow belongs to the neighbouring slab.
    let warmBay=sat(1.-smoothstep(62.,126.,length(q.xz-vec2f(1398.,-8744.))));
    let foot=warmBay*(1.-smoothstep(-300.18,-294.6,q.y+3.51*(g.g-.419)+3.56*(run.r-.51)));
    albedo=mix(albedo,pink*i.extra.rgb*oxide,.791);
    let flow=smoothstep(.485,.591,.637*seep.g+.179*drip.r+.187*veins.g);
    let weathered=mix(vec3f(1.13,.992,.918),vec3f(.564,.479,.418),
                      flow*(.53+.47*ledge)*(.31+.69*reach));
    albedo*=mix(vec3f(1.),weathered,warmBay);
    albedo=mix(albedo,vec3f(.884,.803,.691)*i.extra.rgb*speckle*(1.-.574*split),foot*.426);
    // The pair above 21 and the blade at 15 retain a band of
    // dark varnish along the slant and the two eroded recesses.
    let hinge=1.-smoothstep(6.2,9.2,length(q.xz-vec2f(1398.,-8626.)));
    let blade=1.-smoothstep(3.1,5.4,length(q.xz-vec2f(1716.,-8564.)));
    let film=sat(.817*flow+.47*i.ink.g+.43*stainDark+.104*stainLine-.063);
    let show=smoothstep(.1,.52,i.uv.x);
    albedo*=mix(vec3f(1.),vec3f(.391,.363,.354),
                sat(film*(.92*hinge+1.14*blade)*(.54+.46*show)+i.ink.g*.37*hinge));
    // The shadowed north face in the western group wash is light
    // pink, broken by thin, distinctly brown flakes at the rims.
    let groupFoot=1.-smoothstep(56.,92.,length(q.xz-vec2f(491.,-9140.)));
    albedo*=mix(vec3f(1.),mix(vec3f(1.292,1.379,1.33),vec3f(.831,.76,.711),film*.812),
                groupFoot*(.497+.503*ledge));
    ao*=.932+.068*smoothstep(.03,.64,i.uv.x);
   }
   // Ryan. Fine fretting on the east face of the bicycle monolith
   // gives way to deeper weathering on the cleft above camps 9 and 10.
   // Keep the small loose blocks set along the gravel distinctly pale.
   let ranchFoot=min(vec2f(1691.,3656.)-q.xz,q.xz-vec2f(1454.,3335.));
   let ranchWeather=smoothstep(.0,26.,min(ranchFoot.x,ranchFoot.y));
   if(k==34u&&ranchWeather>.0){
    let monolith=1.-smoothstep(4.4,5.18,length(q.xz-vec2f(1527.46,3502.54)));
    let nearFace=q-vec3f(1596.,48.,3560.);
    let silt=triplanar(mineral,nearFace*vec3f(.833,.949,.771)+.094*run.g+.011*quartz.r,normal);
    let crack=triplanar(mineral,nearFace*vec3f(.336,.142,.291)+.028*veins.b,normal);
    let paper=.34*run.g+.29*veins.r+.39*crack.g+.15*(g.r-.467)+.113*(silt.r-.485);
    let lip=1.-smoothstep(.346,.457,paper);
    let quarry=smoothstep(.521,.636,paper);
    let rough=sat(1.81*(silt.g-.491)+.24*(veins.r-.43)+.69*(silt.r-.44)-.276*(g.r-.51)+.07);
    let pocks=.577*silt.g+.437*crack.r+.224*(quartz.b-.5)+.111*(small.b-.48);
    let chipped=smoothstep(.469,.609,pocks)*smoothstep(.331,.71,t+.13);
    let pits=smoothstep(.374,.641,.59*g.b+.48*veins.g);
    let pit=sat(smoothstep(.21,.539,rough)*(.534+.47*monolith)+chipped*(.261+.62*monolith)*pits);
    let shine=smoothstep(.531,.736,.211*quartz.g+.457*g.g+.348*silt.b);
    let joint=sat(.414*i.ink.g+.789*quarry*(.48+.6*stainLine)+.38*pit);
    let grain=clamp(.96+.694*(g.g-.424)+.773*(small.g-.53)+.586*(quartz.r-.46)+.811*(silt.r-.51)+.652*shine-.317*pit,.311,1.73);
    let tilt=sat(.304+.483*t+.47*normal.y-.187*stainLine+.168*i.uv.x);
    let outcrop=mix(vec3f(.323,.188,.106),vec3f(.827,.681,.547),tilt);
    let granite=mix(outcrop,vec3f(.572,.472,.394)*(.573+.73*tilt),monolith);
    let oxides=mix(vec3f(.581,.341,.187),vec3f(.265,.148,.081),stainLine);
    let bleach=mix(granite,vec3f(.908,.856,.771),lip*.643);
    let rock=mix(bleach,oxides,sat(.47*joint+.094*stainLine));
    let bright=smoothstep(1.105,1.26,i.extra.r);
    let boulder=mix(rock,vec3f(.795,.733,.651),bright*.85)*grain*(1.-joint*.54);
    albedo=mix(albedo,boulder*i.extra.rgb,ranchWeather*.868);
    let lift=.116*silt.r+.246*crack.g+.301*veins.r+.066*lip-.165*pit-.097*quarry-.076*chipped;
    n=normalize(mix(n,relief(p,n,lift,.364),.737*ranchWeather));
    ao*=1.-.13*pit;
   }
   // Around Belle and White Tank the upper faces bleach warm white. A
   // weathering front runs down older joints. Keep the sandy undercut
   // darker than the wind-polished crown rather than tinting the sky.
   let eastWash=q.z>2200.;
   let flank=smoothstep(3142.,3198.,q.z);
   let apron=select(vec2f(13714.,1100.),vec2f(14119.,2982.),eastWash);
   let end=select(vec2f(14420.,1516.),vec2f(14392.+106.*flank,3420.),eastWash);
   let lip=min(q.xz-apron,end-q.xz);
   let basin=smoothstep(0.,42.,min(lip.x,lip.y)+6.52*(run.g-.5));
   if(k==34u&&basin>0.){
    let local=q-select(vec3f(13900.,-99.,1320.),vec3f(14365.,-107.,3220.),eastWash);
    let film=triplanar(mineral,local*vec3f(.619,.192,.57)+.123*run.g+.065*veins.r,normal);
    let w=dot(q-vec3f(14000.,-99.,1320.),vec3f(.059,.217,.039))+.084*(run.g-.46)+.028*(g.r-.452)+.011*(small.g-.4);
    let bank=abs(fract(w+.393)-.5);
    let mineralJoint=(1.-smoothstep(.003,.018+fwidth(w)*.532,bank))*smoothstep(.376,.616,veins.r);
    let weather=sat(.46*stainLine+.289*veins.r+.245*run.g+.082*(quartz.g-.49));
    let sand=sat(.188+.717*t+.396*normal.y-.267*weather+.336*i.uv.x);
    let crust=mix(vec3f(.271,.176,.101),vec3f(.908,.816,.733),sand);
    let grain=clamp(.981+.913*(veins.g-.512)+1.071*(g.r-.477)+.71*(quartz.g-.496)+.527*(small.g-.5),.383,1.585);
    let rake=.45*film.g+.24*run.r+.173*veins.g+.121*g.r+.146*(small.r-.41)+.088*i.ink.g;
    let peel=1.-smoothstep(.365,.435,rake);
    let lipShade=sat(.515-normal.y*.561+.239*(film.r-.47));
    let seep=smoothstep(.54,.638,rake)*(.445+.748*lipShade);
    let patina=sat(.64*mineralJoint+.472*i.ink.g+.551*(weather-.51)+.174*seep);
    let rind=mix(crust,vec3f(.884,.811,.773),peel*.492);
    let stain=mix(vec3f(.716,.464,.328),vec3f(.207,.142,.109),sat(.953*lipShade+.637*(run.g-.51)));
    let coat=mix(rind,stain,sat(.67*seep+.219*lipShade*patina));
    let bleached=coat*i.extra.rgb*grain*mix(.771,1.,sat(i.uv.x+.04))*(1.-.715*patina);
    albedo=mix(albedo,bleached,basin*select(.772,.748,eastWash));
    let lift=.341*veins.r+.146*g.g+.157*run.g-.161*mineralJoint+.116*film.r+.055*peel-.057*seep;
    let split=relief(p,n,lift,.329);
    n=normalize(mix(n,split,.54*basin));
   }
   // Pale feldspar, weathered vertical streaks and intermittent
   // cross-joints on the exposed slabs around Hidden Valley. Anchor
   // to the terrain so a LOD transition cannot shift a seam.
   let hollow=min(q.xz-vec2f(529.,-666.),vec2f(1180.,-82.)-q.xz);
   let walls=smoothstep(7.,62.,min(hollow.x,hollow.y));
   if(k==34u&&walls>0.){
    let pos=q-vec3f(900.,22.,-300.);
    let dust=triplanar(mineral,pos*vec3f(.663,.128,.541)+.116*veins.g+.057*run.g,normal);
    let d=length(q.xz-vec2f(930.,-226.));
    let fork=1.-smoothstep(36.,75.,d);
    let lay=dot(pos,vec3f(-.035,.187,.042))+.422*i.ink.b+.23*normal.y+.062*(run.g-.51)+.051*(veins.g-.49)+.021*(g.g-.43);
    let upright=dot(pos,vec3f(.11,-.027,.182))+.614*i.ink.b+.069*(dust.r-.48)+.039*(g.g-.411);
    let line=abs(fract(lay+.651)-.5);
    let strike=abs(fract(upright-.216)-.5);
    let rockSheet=(1.-smoothstep(.002,.013+.53*fwidth(lay),line))*smoothstep(.436,.676,run.g+.312*(dust.g-.45));
    let seam=(1.-smoothstep(.003,.014+.53*fwidth(upright),strike))*smoothstep(.45,.74,veins.r+.263*(g.r-.41));
    let shadow=smoothstep(.274,.733,i.ink.g+.21*(dust.g-.49));
    let fissure=sat(max(.72*rockSheet,.874*seam)+.886*shadow+.353*i.ink.g);
    let stain=.367*veins.g+.36*dust.r+.268*run.r+.153*(g.g-.447);
    let patina=smoothstep(.549,.68,stain)*sat(.86-.71*normal.y+.518*i.ink.g);
    let grit=clamp(.945+.86*(g.r-.474)+.65*(small.r-.45)+.64*(dust.g-.46)+.456*(quartz.g-.5)+.29*quartz.a,.46,1.67);
    let light=sat(.13+.614*t+.12*fork+.344*normal.y+.339*i.uv.x-.31*patina);
    let rind=mix(vec3f(.353,.238,.177),vec3f(.981,.907,.814),light);
    let exposed=mix(rind,vec3f(.329,.192,.108),.64*patina);
    let face=exposed*i.extra.rgb*grit*(.718+.282*i.uv.x)*(1.-.78*fissure);
    let lip=relief(p,normal,.151*veins.r+.234*dust.g+.171*run.g-.17*fissure-.07*patina,.417);
    n=normalize(n+walls*(lip-normal)*.67);
    albedo=mix(albedo,face,.806*walls);
   }
   if(crossing&&k==34u){
    // Concentrate iron staining on the main fissures cut into this
    // particular crag. Preserve the unbroken granite between the joints.
    let sheet=smoothstep(.21,.896,.62*veins.g+.462*run.g+.443*(small.g-.5)+.688*(g.r-.494));
    let rind=mix(vec3f(.566,.403,.314),vec3f(.952,.757,.609),sat(1.37*sheet));
    let scar=sat((i.ink.g-.176)*1.87+(veins.g-.5)*1.416);
    let grain=clamp(.95+1.43*(veins.g-.496)+1.076*(g.g-.436)+.71*(run.r-.516),.22,1.66);
    let warm=rind*i.extra.rgb*grain*(.642+.346*i.uv.x)*(.35+.65*crack);
    albedo=mix(albedo,warm,.687)*(1.-.431*scar);
    let facet=relief(p,n,.78*veins.g+.46*run.g+.24*g.r-.42*scar,.74);
    n=normalize(mix(n,facet,.78));
   }
   if((westFace||northFace||ranch)&&k==34u){
    let start=select(smoothstep(63.,108.,dist/u.weather.w),.944,ranch);
    let first=select(vec3f(-.249,.941,-.172),vec3f(.417,.853,-.312),westFace);
    let upright=select(vec3f(.877,.334,.371),vec3f(.938,-.136,.319),westFace);
    let line=abs(fract(.294*dot(q,first)+.22*(run.g-.45)+.059*(g.r-.49))-.5);
    let groove=abs(fract(.218*dot(q,upright)-.187*(veins.r-.454)+.064*(g.r-.501))-.5);
    let gap=1.-smoothstep(.012,.058+min(.22,fwidth(line)),line);
    let flute=1.-smoothstep(.012,.054+min(.226,fwidth(groove)),groove);
    let scale=min(1.,max(.2,1.4-2.61*fwidth(line)));
    let slot=scale*max(gap*sat(.41+1.78*(veins.g-.441)),flute*sat(.644+2.15*(run.r-.439)));
    let strips=sat(.57+2.71*(veins.r-.455)+1.87*(run.g-.407)+1.187*(g.r-.474));
    let calc=mix(vec3f(.561,.415,.343),vec3f(.911,.771,.629),strips);
    let mica=calc*(.713+.512*g.g+.63*(g.r-.477)+1.085*(veins.g-.52))*(1.-.695*slot);
    let tint=select(vec3f(1.),vec3f(1.01,1.134,1.233),ranch);
    albedo=mix(albedo,mica*i.extra.rgb*tint*(.397+.443*i.uv.x),start*.618);
    let tuck=relief(p,n,.45*veins.g+.32*run.g+.18*g.r-.166*slot,.671);
    n=normalize(mix(n,tuck,start*.82));
   }
   if(q.x>14353.&&q.x<14668.&&q.z>2770.&&q.z<3064.){
    let edge=min(min(q.x-14353.,14668.-q.x),min(q.z-2770.,3064.-q.z));
    let cluster=smoothstep(.0,22.,edge);
    let iron=smoothstep(.50,.714,.61*veins.g+.34*run.g+.23*(small.g-.42)+.23*(g.g-.45)-normal.y*.071);
    let feature=select(.0,1.,k==34u&&i.ink.b<.001);
    let quartzite=mix(vec3f(.861,.809,.913),vec3f(.483,.348,.314),iron);
    let lichen=smoothstep(.419,.68,.37*run.r+.44*small.g+.351*(g.r-.391));
    let sheltered=1.-smoothstep(-.698,.428,normal.y);
    let pale=mix(vec3f(1.),vec3f(.548,.477,.439),lichen*sheltered*.74);
    albedo*=mix(vec3f(1.),quartzite*pale,cluster);
    albedo*=1.-feature*.384*(1.-smoothstep(.01,.326,i.ink.r+.21*(small.r-.501)));
   }
  }
 }else{
  let noise=textureSample(mineral,repeatSampler,(i.local.xz+i.local.y*vec2f(.133,.11))*.527);
  var dye=i.ink.rgb*i.extra.rgb;
  if(isLeaf(k,a)){
   let spray=textureSample(needles,linearSampler,i.uv);
   alpha=smoothstep(.059+.1*close,.451+.421*close,spray.a);
   if(alpha<select(.351,.013,u.region.w>=1.5)){discard;}
   dye*=.518+.956*spray.g;
   n=safeUnit(n+v*.21+vec3f(.0,.07,.0));leaf=1.;
  }else if(k==35u&&a>.032&&a<.047){
   // Joshua bark uses arc length and a transported radial coordinate,
   // including under the crooked arms. Keep the grain wrapped at the seam.
   let bark=textureSample(mineral,repeatSampler,i.uv*vec2f(1.,.316));
   let ridges=textureSample(mineral,repeatSampler,i.uv*vec2f(2.,.683)+bark.g*.091);
   let strand=textureSample(mineral,repeatSampler,i.uv*vec2f(6.,1.77)+ridges.g*.13);
   let plate=smoothstep(.327,.576,.48*bark.r+.52*ridges.g+.39*(strand.r-.483));
   let gap=1.-smoothstep(.411,.494,ridges.r+.366*(bark.r-.509));
   let grey=smoothstep(.361,.647,bark.g+.304*(ridges.r-.468)-.074*gap);
   let fibre=vec3f(.938,.984,1.036)*(.503+.492*plate+.221*strand.g-.133*gap);
   dye=mix(dye,vec3f(.536,.505,.462),grey*.572)*fibre;
   n=relief(p,n,.025*plate-.011*gap+.007*strand.r,.81*close);
   wood=1.;
  }else if(k==36u||k==38u||k==39u){
   if(a<.2){
    let grain=textureSample(mineral,repeatSampler,vec2f(i.local.x+i.local.z*.625,i.local.y*.082)*.82+noise.r*.023);
    let bark=textureSample(mineral,repeatSampler,vec2f(i.local.x-i.local.z*.875,i.local.y*.163)*1.56+grain.r*.042);
    let split=smoothstep(.261,.526,grain.r+.49*(bark.r-.54));
    wood=1.;dye*=(.26+.46*split+.527*grain.g+.312*noise.g+.286*(bark.g-.48))*(.86+.14*close);
    n=relief(p,n,.047*grain.g+.031*bark.r+.018*noise.r,.81*close);
    let moss=smoothstep(.483,.817,.61*noise.g+.41*grain.g+.19*n.y);
    if(k==38u&&a>.13){
     let grainUV=vec2f(i.local.x*.109,(i.local.y+i.local.z*.469)*2.12);
     let splitWood=textureSample(mineral,repeatSampler,grainUV+.037*grain.g);
     dye=mix(i.ink.rgb*i.extra.rgb,dye,.41)*(.515+.57*splitWood.r+.417*splitWood.g);
     n=relief(p,n,.012*splitWood.r+.004*noise.g,.71*close);
    }else if(k==36u&&a<.068){
     // Long cinnamon fibres, dark lightning fissures and the lifted
     // splinters on old growth. Bend the fibres with each buttress.
     let axis=vec2f(i.local.x*.92-i.local.z*.782,i.local.y*.064);
     let fibre=textureSample(mineral,repeatSampler,axis*3.98+.061*bark.r);
     let slit=smoothstep(.64,.89,.54*grain.r+.78*bark.g-.061+.13*(fibre.r-.5));
     dye=dye*mix(vec3f(1.11,1.084,.998),vec3f(.389,.296,.283),slit)*(.62+.68*fibre.g);
     dye=mix(dye*vec3f(.736,.759,.798),dye,smoothstep(.12,3.63,i.local.y));
     n=relief(p,n,.045*slit+.017*fibre.r,.72*close);
    }else if(coastal){dye=mix(dye,vec3f(.319,.472,.114)*(.61+.794*noise.r),moss*.84);}
   }else{leaf=.927;dye*=.907+.342*(noise.g-.51);}
  }else{
   leaf=smoothstep(.18,.4,a);
   let stem=textureSample(mineral,repeatSampler,vec2f(i.local.x+i.local.z*.753,i.local.y*.113)*1.62+noise.r*.061);
   dye*=.762+.451*stem.g+.148*(noise.g-.5);
   n=relief(p,n,stem.r*mix(.021,.002,leaf),close*.829);wood=1.-leaf;
  }
  if(k>=35u&&k!=40u){
   var factor=smoothstep(.351,1.07,dist);
   if(u.riders[0].state.x>.5){
    let rider=u.riders[0];
    let center=vec3f(rider.a.w,rider.b.w+.88,rider.c.w);
    let boom=center-u.eye.xyz;
    let l=dot(p-u.eye.xyz,boom)/max(.073,dot(boom,boom));
    let ring=smoothstep(.84,1.48,distance(p,u.eye.xyz+sat(l)*boom));
    let space=mix(ring,1.,smoothstep(.88,1.01,l));
    let closeUp=smoothstep(1.23,2.94,dist);
    factor=min(factor,mix(1.,space*closeUp,smoothstep(1.1,3.,length(boom))));
   }
   alpha*=factor;
   if(alpha<select(.451,.019,u.region.w>1.5)){discard;}
  }
  let trunk=k==36u;
  let reach=smoothstep(.0,15.,i.local.y);
  if(trunk){
   let heart=1.-smoothstep(.124,2.36,length(i.local.xz));
   dye*=(1.-leaf*.21*heart)*(1.06+.124*leaf);
   dye=mix(dye,dye*vec3f(.824,.924,1.147),smoothstep(57.,276.,dist));
  }
  albedo=pigment(dye);
  ao=.66+.34*smoothstep(-.07,select(.67,5.,trunk),i.local.y);
  if(trunk){ao*=.72+.28*reach;}
 }
 let wet=u.weather.x;
 let snowLine=u.rock.w+select(.0,390.,u.site.x==2.);
 let snow=max(u.weather.y,select(smoothstep(snowLine,snowLine+372.,q.y),0.,desert));
 albedo=mix(albedo*(1.-.26*wet),vec3f(.757,.844,.954),snow*smoothstep(.274,.782,n.y+.26*leaf));
 let sun=seeSun(p,normal);
 let distant=smoothstep(.61,1.,max(abs(solar(p,u.fine).x),abs(solar(p,u.fine).y)));
 let crown=select(0.,smoothstep(1.,14.,i.local.y),k==36u||k==39u);
 let inland=select(1.,1.-distant*(.39-.36*crown),k==36u);
 let range=smoothstep(54.,241.,dist/u.weather.w);
 let reliefUV=(clamp(vec2f(256.5)+(q.xz-u.panorama.xy)*.125,vec2f(.5),vec2f(511.5)))/u.panorama.z;
 let reliefData=textureSampleLevel(regionalWay,linearSampler,reliefUV,0.).ba;
 let shadowReach=range*(1.-smoothstep(1310.,1842.,length(q.xz-u.panorama.xy)));
 let hidden=(1.-reliefData.y)*shadowReach;
 let vis=sun*(1.-.66*distant*shade.g*(1.-crown))*inland*(1.-.882*hidden);
 var light:Light;
 light.sky=(1.-.571*shade.b*(1.-crown))*(.814+.186*ao);
 light.direct=vis;light.ao=ao;
 light.bounce=select(vec3f(.077,.093,.032),vec3f(.182,.097,.044),desert);
 let facing=sat(.19+.81*dot(-v,u.sun.xyz));
 let rim=pow(1.-sat(dot(n,v)),3.);
 let warm=mix(vec3f(1.16,.854,.45),vec3f(.44,.66,1.),u.track.y);
 var l=irradiance(p,n,albedo,vis,light,ao);
 l+=leaf*albedo*warm*(.182+.479*facing+.249*rim)*vis;
 if(isStone){l*=mix(vec3f(.269,.336,.437),vec3f(1.),pow(ao,.79));}
 if(k==41u){
  let spine=smoothstep(.68,.81,a);
  let living=smoothstep(.22,.57,a);
  let gold=vec3f(1.,.713,.264);
  let radiance=(.167+.41*rim+.55*facing+.78*spine)*(.26+.77*max(.0,n.y));
  l+=gold*living*vis*(radiance+rim*facing*1.46);
  l+=albedo*spine*(.098+.077*rim)*(1.-u.site.w);
 }
 if(k==57u&&a>.66){
  // Thin petals catch transmitted light even when the camera looks
  // into a backlit spray. Keep this on the florets, off the canes.
  l+=albedo*(vec3f(.31,.285,.274)+vec3f(.47,.374,.266)*(rim+.57*facing)*vis)*(1.-.92*u.site.w);
 }
 if(isStone||wood>.2){l+=spec(n,v,u.sun.xyz,.59-.27*wet,vec3f(.027))*vis*(.38+.53*wet);}
 if(k==34u){
  let rift=clamp(.56+.61*reliefData.x-.249*hidden,.27,1.);
  let shaded=rift*mix(.33,.863,smoothstep(.34,.891,i.uv.x));
  let cove=desert&&q.x> -27.&&q.x<3450.&&q.z> -9370.&&q.z< -7170.;
  l*=mix(1.,select(shaded,mix(.984,shaded,.682),cove),range);
 }
 l*=mix(vec3f(1.),vec3f(.753,.813,1.),hidden);
 return vec4f(openAir(p,v,l),alpha);
}

// Beyond individually placed trees, read the very same terrain vertices
// again as instances. No second height map or forest downloads. A pair of
// tapered crowns per sample breaks the ridgeline and fills the valley floor.
struct Pine {
 @builtin(position) position:vec4f,
 @location(0) world:vec3f,
 @location(1) leaf:vec2f,
 @location(2) light:vec3f,
 @location(3) key:f32
}
@vertex fn peaks(v:Vertex)->Pine{
 var out:Pine;
 let base=v.pos/u.weather.w;
 let g=base.xz-u.region.xy;
 let edge=max(abs(g.x),abs(g.y));
 let cell=select(16.,32.,edge>2048.);
 let km=select(.0,1.,cell>24.);
 let tier=f32(v.uid/3u);
 let seed=base.xz+vec2f(9.61,3.16)*tier;
 let ground=hash(seed*.0517);
 let noise=hash(seed.yx*.0194+17.);
 let thinning=.796+.329*sin(base.x*.046+.116*sin(base.z*.017))*sin(base.z*.031+base.x*.013);
 let density=clamp((.684*v.ink.r+.69*v.uv.y-.546*v.n.w-.352*v.uv.x)*thinning,.0,1.);
 let crag=smoothstep(.599,.922,v.n.y);
 let treeline=1.-smoothstep(2960.,4080.,edge);
 let amount=density*(.28+.72*crag)*treeline;
 out.position=vec4f(.0,.0,-2.,1.);
 if(amount<.87*ground+.027||v.ink.b>.01||v.n.y<.563||v.ink.a>.0||
    edge>=128.*cell||v.instance%33u==32u||(v.instance/33u)%33u==32u){return out;}
 let corner=v.uid%3u;
 let apex=select(0.,1.,corner==2u);
 let side=select(-1.,1.,corner==1u)*(1.-apex);
 let horizontal=safeUnit(vec3f(u.right.x,.0,u.right.z));
 let jitter=(vec2f(hash(seed*.01763),hash(seed.yx*.06918+37.47))-.5)*cell*1.153;
 let foot=vec3f(base.x+jitter.x,base.y-dot(v.n.xz,jitter)/v.n.y,base.z+jitter.y);
 let tall=(10.2+16.23*hash(seed*.0134))*(.921+.226*crag)*(1.+km*.173);
 let spread=tall*(.246+.081*noise+.051*km);
 let p=foot+horizontal*spread*side+vec3f(.0,tall*(apex*1.27-.267),.0);
 out.world=p*u.weather.w-u.art.xyz;
 out.position=toScreen(out.world);
 out.leaf=vec2f(side,apex);
 out.key=ground;
 let sun=.247+.75*sat(dot(v.n.xyz,u.sun.xyz));
 let dye=mix(vec3f(.019,.043,.039),vec3f(.119,.157,.068),noise);
 out.light=dye*(.467+sun*.81)*(.646+.563*apex)*(.68+ground*.517);
 return out;
}
@fragment fn spires(i:Pine)->@location(0)vec4f{
 let t=i.leaf.y;
 let taper=1.-t;
 let branch=sin(t*74.+i.key*91.)*.073+sin(119.*t+i.key*67.)*.061;
 let hull=taper*(.648+branch);
 let opening=abs(i.leaf.x)-hull;
 let aa=max(.003,.61*fwidth(opening));
 let alpha=1.-smoothstep(-aa,aa,opening);
 if(alpha<select(.463,.04,u.region.w>1.5)){discard;}
 let ring=(.774+.21*(1.+2.34*i.leaf.x)+.941*branch);
 let color=openAir(i.world,safeUnit(u.eye.xyz-i.world),i.light*ring);
 return vec4f(color,alpha);
}

@fragment fn falls(i:Out)->@location(0)vec4f{
 let a=i.ink.a;
 let p=i.world;
 let v=safeUnit(u.eye.xyz-p);
 let d=length(p-u.eye.xyz)/u.weather.w;
 let t=i.uv.y;
 let u0=i.uv.x;
 let phase=u.track.x*select(.156,select(.036,.121,i.kind==54u),a>.7);
 let m=textureSample(mineral,repeatSampler,vec2f(.4*u0+a,.81*(t-phase)));
 let w=textureSample(mineral,repeatSampler,vec2f(.97*u0+.347*m.r,.88*(t-phase*.869)));
 let jets=textureSample(mineral,repeatSampler,vec2f(.38*u0+.12*m.r,3.1*(t-phase*1.07)));
 let puff=sat(.51+1.56*(m.r-.431)+1.14*(w.g-.52)+.762*(jets.r-.478));
 var fog=.0;
 let runoff=smoothstep(.096,.697,puff);
 if(a>.7){
  let fade=(1.-smoothstep(.04,.963,t))*(1.-smoothstep(.342,.893,abs(u0)+.26*(jets.g-.51)));
  fog=fade*(.149+.416*runoff);
 }else{
  let line=1.-smoothstep(.39,.997,abs(u0)+.24*(m.g-.51)+.17*(w.r-.463));
  let wisp=sat(.343+1.7*(jets.g-.421)+.71*(w.g-.451));
  let body=mix(.793,.359,t)*(.48+.52*runoff);
  fog=line*(body+.31*wisp)*(1.16-a)*smoothstep(.001,.06,t)*(1.-smoothstep(.817,1.07,t));
  fog+=line*.53*(1.-a)*smoothstep(460.,1760.,d);
 }
 if(fog<.01){discard;}
 let snow=mix(vec3f(.416,.625,.775),vec3f(2.113,2.34,2.32),sat(.473+.56*puff+.187*runoff-.49*a));
 let color=openAir(p,v,snow*(1.-.33*u.track.y));
 return vec4f(color,sat(fog));
}

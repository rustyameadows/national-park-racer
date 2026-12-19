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
 return mix(lit,l*wheelShadows(i.world).x,transition*tar);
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

@fragment fn country(i:Out)->@location(0) vec4f{
 let p=(i.world+u.art.xyz)/u.weather.w;
 if(u.art.w>.5){
  let core=i.world.xz/u.weather.w+vec2f(1056.,320.);
  if(all(core>vec2f(2.))&&all(core<vec2f(1342.,1214.))){discard;}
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
 // Distance is stored across RG in 1/384 m ticks. Recover the integer
 // road type from the nearest texel to avoid interpolation between types.
 // B is the near-water collision mask. A is the nearest trail distance.
 let uv=(p.xz-u.region.xy)/512.+.50048828125;
 let d=max(abs(uv.x-.5),abs(uv.y-.5));
 let a=textureSampleLevel(fieldWay,linearSampler,uv,0.)*255.;
 let exists=(1.-smoothstep(.365,.48,d));
 let kind=f32(u32(round(255.*textureLoad(fieldWay,clamp(vec2i(uv*1024.),vec2i(0),vec2i(1023)),0).g))&7u);
 let artEdge=max(abs(p.x-9936.)-672.,abs(p.z-2088.)-608.);
 let east=select(.0,1.-smoothstep(0.,148.,artEdge),desert&&kind>5.49);
 let width=select(select(2.35,2.85,kind>4.49),3.64+.17*east,kind>5.49);
 let gap=abs(32.*(a.r-128.)+(a.g-kind)*.125)/384.;
 let aa=max(.019,.65*fwidth(gap));

 let margin=1.-smoothstep(.054-aa,.064+aa,abs(gap-(3.26+.136*east)));
 let path=exists*(1.-smoothstep(.63,.97,a.a*.125+.237*(grit.g-.5)));
 let nearRoad=exists*smoothstep(3.72,4.,kind)*(1.-smoothstep(width-.071-aa,width+.138+aa,gap+(grit.r-.47)*.13));
 let stripe=(1.-smoothstep(.046-aa,.058+aa+.021*east,abs(gap-(.142-.028*east))))*min(1.,(.074+east*.097)/aa);
 let shoulder=exists*smoothstep(3.72,4.,kind)*(1.-smoothstep(width+.318,width+1.87,gap+(fines.r-.49)*.87+(grit.r-.5)*.28));
 let gravel=mix(vec3f(.184,.114,.069),vec3f(.542,.347,.195),.52*variation+.48*grit.g);
 color=mix(color,gravel*(.678+.67*grit.g)*select(vec3f(.476,.621,.759),vec3f(1.),desert),shoulder*.75);
 let paved=kind>4.49;
 var asphalt=select(gravel,vec3f(.084,.079,.083),paved);
 asphalt*=max(.51,.578+.339*veins.g+.365*fines.g+.247*grit.a+.113*(grit.r-.51));
 let wear=.42*smoothstep(.45,.89,fines.r+.34*(grit.g-.411));
 let chip=textureSample(mineral,repeatSampler,p.xz*.302+.004*grit.r);
 let scatter=sat(.52+1.516*(chip.a-.449)+.937*(fines.g-.47));
 let fade=smoothstep(.17,.65,chip.g+.066*(rock.r-.503));
 let age=mix(sat(.482+.448*(grit.r-.51)+.344*fines.g-wear)*(.48+.57*fade),.82+.12*scatter,east);
 let tireLane=exp(-sq((abs(gap-width*.5)-.712)*3.1));
 let sealing=.084*(1.-smoothstep(.087,.287,chip.r+.084*(fines.r-.557)));
 let stain=.617+.53*scatter+.22*(grit.b-.32)+.342*(fines.a-.421)+.46*(rock.g-.426);
 let ragged=1.-smoothstep(.0,1.11,width-gap+.14*(rock.g-.47));
 asphalt*=max(.28,stain-.094*tireLane+.24*(m.g-.39)+.38*(grit.b-.33)-sealing);
 asphalt=mix(asphalt,gravel,ragged*(.034+.223*(1.-scatter)));
 if(kind>5.49){
  let valley=u.site.x==2.&&abs(p.z)<3370.&&abs(p.x)<6200.;
  asphalt=mix(asphalt,mix(vec3f(.76,.449,.052),vec3f(.981,.602,.095),east),select(stripe*age,0.,valley));
  asphalt=mix(asphalt,vec3f(.757,.743,.663),margin*age);
 }
 color=mix(color,gravel*(.626+.74*fines.r),path);
 let outer=(p.xz-u.panorama.xy)/(u.panorama.z*2.)+.5;
 let alignment=textureSampleLevel(regionalWay,linearSampler,outer+.5/u.panorama.z,0.).rg;
 let reach=(1.-exists)*(1.-smoothstep(.327,.479,max(abs(outer.x-.5),abs(outer.y-.5))));
 let farRoad=max(alignment.x,alignment.y)*reach;
 let road=min(1.,nearRoad+farRoad);
 let tar=mix(vec3f(.104,.106,.11)*(.77+.51*variation),gravel,alignment.y);
 let grade=mix(asphalt,tar,farRoad/max(.001,road));
 let beach=i.open.y;
 let shore=select(.0,(1.-smoothstep(14.,37.,beach+(veins.r-.485)*11.))*(1.-smoothstep(7.,13.,p.y+u.region.z)),coast);
 let rialto=select(0.,1.-smoothstep(440.,1900.,length(p.xz-vec2f(-53440.,-9430.))),coast);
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
  let strip=(1.-smoothstep(4.1,6.13,p.y+u.region.z))*(1.-smoothstep(35.,78.,beach));
  let silver=vec3f(.049,.053,.062)*(.327+.82*bedrock.y+.47*variation);
  color=mix(color,mix(gray,silver,swash),strip*rialto);
 }
 color=mix(color,grade,road);
 let icy=max(u.weather.y,i.ink.a*smoothstep(.35,.81,normal.y+.23*(veins.r-.5)));
 let snowLine=u.rock.w+select(.0,390.,u.site.x==2.);
 let shelfSnow=smoothstep(.38,.86,normal.y+.33*(blotch.r-.46));
 let high=smoothstep(snowLine,snowLine+357.,p.y+129.*(veins.r-.44)+241.*(walls.g-.46))*shelfSnow;
 let snow=max(icy,select(high,.0,desert));
 color=mix(color,vec3f(.813,.877,.942)*(.826+.33*fines.g),snow*(1.-.674*road));
 let wet=max(u.weather.x,.88*swash*(1.-road));
 color*=1.-.263*wet;
 let camUV=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let prints=textureSampleLevel(wheelPrint,linearSampler,camUV,0.).rgb*(1.-smoothstep(.389,.495,max(abs(camUV.x-.5),abs(camUV.y-.5))));
 color*=1.-.265*prints.r-.21*prints.b+.083*prints.g;
 let bump=relief(p,normal,.048*rock.g+.012*fines.r+.0016*grit.g,.31);
 let chisel=inclined(bump,1.08*mineralSlope(p*.158,normal)+.69*mineralSlope(p*.474,normal));
 let crag=inclined(chisel,(1.773+3.6*bed)*mineralSlope(p*.014,normal));
 let street=relief(p,normal,.017*chip.r+.005*chip.b+.0026*fines.b,.42);
 let fractured=relief(p,crag,bed*(1.26*lean.g+2.85*walls.r+.614*veins.g),.73);
 let n=normalize(mix(mix(chisel,fractured,sat(.24+farCover*.81+cliff*.34+bed)),street,road));
 let shade=textureSampleLevel(footway,linearSampler,uv+vec2f(.000489),0.)*exists;
 let castDistance=1.-smoothstep(.59,1.,max(abs(solar(i.world,u.fine).x),abs(solar(i.world,u.fine).y)));
 let sun=seeSun(i.world,normal)*(1.-.61*shade.g*(1.-castDistance));
 var light:Light;
 light.bounce=mix(vec3f(.071,.099,.037),vec3f(.168,.096,.047),select(.35,1.,desert));
 light.sky=(1.-.385*forest)*(1.-.48*shade.b);light.ao=(.88+.12*variation)*(1.-.57*shade.r);light.direct=sun;
 var l=irradiance(i.world,n,color,sun,light,mix(.937,.45,forest*(1.-close)));
 l*=1.-.43*shade.r;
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
 let water=mix(smoothstep(.26,.714,i.ink.b),veil,waveEdge)*(1.-road);
 if(water>.015){
  let salt=coast&&beach<17.&&p.y+u.region.z<7.;
  var pool=waterways(p,normal,v,i.ink.b,sun,light.sky,salt);
  if(salt){pool=breakers(p,v,beach,pool,sun,light.sky);}
  l=mix(l,pool,water);
 }
 l*=wheelShadows(i.world).x;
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
 let clear=1.-exp(-max(0.,depth-47.)*select(.000123,.000169,coastal));
 let aureole=select(0.,.124,mountain)*(1.-exp(-max(0.,depth-39.)*.0025));
 let f=mix(canopy+aureole,1.,clear);
 let long=mix(nightFall(p,lit)*vec3f(.924,.973,1.),air,f);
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
  let intertidal=coastal&&q.x< -53000.&&q.y+u.region.z<6.;
  let damp=smoothstep(.44,.794,.607*g.g+.55*veins.g+.18*n.y);
  if(intertidal){albedo*=vec3f(.382,.41,.456);}
  if(coastal&&!intertidal){albedo=mix(albedo*.614,vec3f(.074,.132,.038)*(1.06+.479*quartz.g),damp);}
  let stain=.738+.264*i.uv.x;
  let crack=1.-.69*smoothstep(.053,.771,i.ink.g+.073*(small.g-.5));
  albedo*=stain*crack*max(.246,.78+.491*(g.g-.463)+.448*(small.g-.49)+.483*quartz.a);
  albedo*=i.extra.rgb;
  let mineralN=1.12*mineralSlope(q*.153,normal)+1.48*mineralSlope(q*.719,normal);
  let micro=relief(p,normal,.053*small.g+.013*quartz.a,.53);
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
   let run=triplanar(mineral,q*vec3f(.148,.051,.136)+veins.g*.054,n);
   let stainLine=smoothstep(.369,.629,run.g+.24*(small.g-.5)+.26*(veins.g-.46));
   let oxide=i.ink.b*.39+.65*stainLine-.21*n.y;
   let worn=vec3f(.387,.282,.222)+.55*vec3f(.845,.736,.666)*(.44+small.g);
   albedo*=mix(worn+vec3f(.279,.314,.346),vec3f(.68,.552,.5),sat(oxide));
   albedo*=max(.3,1.+.77*(small.r-.51)+.58*(veins.g-.502)+.62*(quartz.g-.5));
   albedo=mix(albedo,vec3f(.782,.675,.553)*(.51+.86*small.g),i.uv.y*.647);
   n=relief(p,n,.154*run.g+.093*g.r+.043*veins.g,.46+.32*close);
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
 let vis=sun*(1.-.66*distant*shade.g*(1.-crown))*inland;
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
 if(k==41u){l+=vec3f(.49,.302,.093)*rim*(.23+.8*facing)*vis;}
 if(isStone||wood>.2){l+=spec(n,v,u.sun.xyz,.59-.27*wet,vec3f(.027))*vis*(.38+.53*wet);}
 return vec4f(openAir(p,v,l),alpha);
}

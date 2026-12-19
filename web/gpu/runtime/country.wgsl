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
@fragment fn country(i:Out)->@location(0) vec4f{
 let p=(i.world+u.art.xyz)/u.weather.w;
 if(u.art.w>.5){
  let core=(i.world.xz/u.weather.w+vec2f(1056.,320.))/vec2f(1344.,1216.);
  if(all(core>=vec2f(0.))&&all(core<=vec2f(1.))){discard;}
 }
 let local=(p.xz-u.trail.xy)/u.trail.z;
 if(all(local>=vec2f(0.))&&all(local<=vec2f(1.))){discard;}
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
 let granite=mix(vec3f(.119,.105,.112),vec3f(.671,.551,.416),variation);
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
 let rockField=mix(.13,.68,smoothstep(.38,.86,i.uv.x))*select(1.,.11,desert);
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
 color*=max(.284,1.+1.07*(rock.g-.49)+1.07*(fines.r-.5)+.413*(grit.a-.435));
 // Distance is stored across RG in 1/384 m ticks. Recover the integer
 // road type from the nearest texel to avoid interpolation between types.
 // B is the near-water collision mask. A is the nearest trail distance.
 let uv=(p.xz-u.region.xy)/512.+.50048828125;
 let d=max(abs(uv.x-.5),abs(uv.y-.5));
 let a=textureSampleLevel(fieldWay,linearSampler,uv,0.)*255.;
 let exists=(1.-smoothstep(.365,.48,d));
 let kind=f32(u32(round(255.*textureLoad(fieldWay,clamp(vec2i(uv*1024.),vec2i(0),vec2i(1023)),0).g))&7u);
 let width=select(select(2.35,2.85,kind>4.49),3.64,kind>5.49);
 let gap=abs(32.*(a.r-128.)+(a.g-kind)*.125)/384.;
 let aa=max(.019,.65*fwidth(gap));

 let margin=1.-smoothstep(.054-aa,.064+aa,abs(gap-3.26));
 let path=exists*(1.-smoothstep(.63,.97,a.a*.125+.237*(grit.g-.5)));
 let nearRoad=exists*smoothstep(3.72,4.,kind)*(1.-smoothstep(width-.071-aa,width+.138+aa,gap+(grit.r-.47)*.13));
 let stripe=(1.-smoothstep(.046-aa,.058+aa,abs(gap-.142)))*min(1.,.074/aa);
 let shoulder=exists*smoothstep(3.72,4.,kind)*(1.-smoothstep(width+.318,width+1.87,gap+(fines.r-.49)*.87+(grit.r-.5)*.28));
 let gravel=mix(vec3f(.184,.114,.069),vec3f(.542,.347,.195),.52*variation+.48*grit.g);
 color=mix(color,gravel*(.678+.67*grit.g)*select(vec3f(.476,.621,.759),vec3f(1.),desert),shoulder*.75);
 let paved=kind>4.49;
 var asphalt=select(gravel,vec3f(.084,.079,.083),paved);
 asphalt*=max(.51,.578+.339*veins.g+.365*fines.g+.247*grit.a+.113*(grit.r-.51));
 let wear=.42*smoothstep(.45,.89,fines.r+.34*(grit.g-.411));
 let age=sat(.496+.448*(grit.r-.51)+.344*fines.g-wear);
 let tireLane=exp(-sq((abs(gap-width*.5)-.712)*3.1));
 asphalt*=1.-.052*tireLane+.08*(m.g-.39)+.31*(grit.b-.41);
 if(kind>5.49){
  let valley=u.site.x==2.&&abs(p.z)<3370.&&abs(p.x)<6200.;
  asphalt=mix(asphalt,vec3f(.76,.449,.052),select(stripe*age,0.,valley));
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
 color=mix(color,grade,road);
 let icy=max(u.weather.y,i.ink.a*smoothstep(.35,.81,normal.y+.23*(veins.r-.5)));
 let high=smoothstep(u.rock.w,u.rock.w+343.,p.y+127.*(veins.r-.44))*shelf;
 let snow=max(icy,select(high,.0,desert));
 color=mix(color,vec3f(.813,.877,.942)*(.826+.33*fines.g),snow*(1.-.674*road));
 let wet=u.weather.x;
 color*=1.-.263*wet;
 let camUV=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let prints=textureSampleLevel(wheelPrint,linearSampler,camUV,0.).rgb*(1.-smoothstep(.389,.495,max(abs(camUV.x-.5),abs(camUV.y-.5))));
 color*=1.-.265*prints.r-.21*prints.b+.083*prints.g;
 let bump=relief(p,normal,.079*rock.g+.019*fines.r+.002*grit.g,.37);
 let chisel=inclined(bump,1.38*mineralSlope(p*.158,normal)+1.12*mineralSlope(p*.474,normal));
 let n=normalize(mix(chisel,normal,.832*road));
 let shade=textureSampleLevel(footway,linearSampler,uv+vec2f(.000489),0.)*exists;
 let castDistance=1.-smoothstep(.59,1.,max(abs(solar(i.world,u.fine).x),abs(solar(i.world,u.fine).y)));
 let sun=seeSun(i.world,normal)*(1.-.61*shade.g*(1.-castDistance));
 var light:Light;
 light.bounce=mix(vec3f(.071,.099,.037),vec3f(.168,.096,.047),select(.35,1.,desert));
 light.sky=(1.-.385*forest)*(1.-.48*shade.b);light.ao=(.88+.12*variation)*(1.-.57*shade.r);light.direct=sun;
 var l=irradiance(i.world,n,color,sun,light,mix(.937,.45,forest*(1.-close)));
 l*=1.-.43*shade.r;
 let direction=sat(.23+.963*dot(normal,u.sun.xyz));
 l*=mix(1.,(.518+.893*direction)*(.693+.562*gullies),farCover);
 let angle=pow(1.-sat(dot(v,n)),3.);
 l+=wet*(.06+.217*angle)*vec3f(.34,.512,.523)*(.42+road*.46);
 l+=spec(normal,v,u.sun.xyz,.421-wet*.213,vec3f(.03))*sun*wet*.788;
 let water=smoothstep(.26,.714,i.ink.b)*(1.-road);
 if(water>.015){l=mix(l,waterways(p,normal,v,i.ink.b,sun,light.sky,false),water);}
 l*=wheelShadows(i.world).x;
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
 let clear=1.-exp(-max(0.,depth-47.)*select(.000103,.000143,coastal));
 let f=mix(canopy,1.,clear);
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
 let isStone=k==34u||k==40u;
 if(isStone){
  let g=triplanar(mineral,.43*q,n);
  let veins=triplanar(mineral,q*vec3f(.126,.305,.126)+g.r*.027,n);
  let small=triplanar(mineral,1.86*q+veins.r*.04,n);
  let quartz=triplanar(mineral,q*6.38,n);
  let t=sat(i.ink.r+.335*(veins.g-.5)+.408*(g.g-.43)+.47*(small.r-.51));
  let floorColor=select(vec3f(.197,.22,.202),vec3f(.32,.171,.092),desert);
  let cap=select(vec3f(.677,.681,.654),vec3f(.896,.618,.382),desert);
  albedo=mix(floorColor,cap,t);
  let damp=smoothstep(.44,.794,.607*g.g+.55*veins.g+.18*n.y);
  if(coastal){albedo=mix(albedo*.614,vec3f(.074,.132,.038)*(1.06+.479*quartz.g),damp);}
  let stain=.738+.264*i.uv.x;
  let crack=1.-.69*smoothstep(.053,.771,i.ink.g+.073*(small.g-.5));
  albedo*=stain*crack*max(.246,.78+.491*(g.g-.463)+.448*(small.g-.49)+.483*quartz.a);
  albedo*=i.extra.rgb;
  let mineralN=1.12*mineralSlope(q*.153,normal)+1.48*mineralSlope(q*.719,normal);
  let micro=relief(p,normal,.053*small.g+.013*quartz.a,.53);
  n=normalize(mix(n,inclined(micro,mineralN),.53+.441*close));
  ao=.594+.40*smoothstep(.032,.491,i.uv.x);
 }else{
  let noise=textureSample(mineral,repeatSampler,(i.local.xz+i.local.y*vec2f(.133,.11))*.527);
  var dye=i.ink.rgb*i.extra.rgb;
  if(isLeaf(k,a)){
   let spray=textureSample(needles,linearSampler,i.uv);
   alpha=smoothstep(.037+.1*close,.39+.477*close,spray.a);
   if(alpha<select(.351,.013,u.region.w>=1.5)){discard;}
   dye*=.518+.956*spray.g;
   n=safeUnit(n+v*.21+vec3f(.0,.07,.0));leaf=1.;
  }else if(k==36u||k==38u||k==39u){
   if(a<.2){
    let grain=textureSample(mineral,repeatSampler,vec2f(i.local.x+i.local.z*.625,i.local.y*.082)*.82+noise.r*.023);
    wood=1.;dye*=.511+.76*grain.g+.225*noise.g;
    n=relief(p,n,.059*grain.g+.024*noise.r,.718*close);
    let moss=smoothstep(.483,.817,.61*noise.g+.41*grain.g+.19*n.y);
    if(coastal){dye=mix(dye,vec3f(.319,.472,.114)*(.61+.794*noise.r),moss*.84);}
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
  albedo=pigment(dye);
  ao=.71+.29*smoothstep(-.07,select(.67,4.,k==36u),i.local.y);
 }
 let wet=u.weather.x;
 let snow=max(u.weather.y,select(smoothstep(u.rock.w,u.rock.w+372.,q.y),0.,desert));
 albedo=mix(albedo*(1.-.26*wet),vec3f(.757,.844,.954),snow*smoothstep(.274,.782,n.y+.26*leaf));
 let sun=seeSun(p,normal);
 let distant=smoothstep(.61,1.,max(abs(solar(p,u.fine).x),abs(solar(p,u.fine).y)));
 let crown=select(0.,smoothstep(1.,14.,i.local.y),k==36u||k==39u);
 let vis=sun*(1.-.66*distant*shade.g*(1.-crown));
 var light:Light;
 light.sky=(1.-.571*shade.b*(1.-crown))*(.814+.186*ao);
 light.direct=vis;light.ao=ao;
 light.bounce=select(vec3f(.077,.093,.032),vec3f(.182,.097,.044),desert);
 let facing=sat(.19+.81*dot(-v,u.sun.xyz));
 let rim=pow(1.-sat(dot(n,v)),3.);
 let warm=mix(vec3f(1.16,.854,.45),vec3f(.44,.66,1.),u.track.y);
 var l=irradiance(p,n,albedo,vis,light,ao);
 l+=leaf*albedo*warm*(.182+.479*facing+.249*rim)*vis;
 if(k==41u){l+=vec3f(.49,.302,.093)*rim*(.23+.8*facing)*vis;}
 if(isStone||wood>.2){l+=spec(n,v,u.sun.xyz,.59-.27*wet,vec3f(.027))*vis*(.38+.53*wet);}
 return vec4f(openAir(p,v,l),alpha);
}

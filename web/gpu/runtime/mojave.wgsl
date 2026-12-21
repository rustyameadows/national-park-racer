// Three material studies on the same survey as the driving surface.
// R is distant light and relief, GB have an independent interpretation
// at each location. Keep the registration in sync with desert_dye.py.
fn surveyMix(x:vec2f, size:vec2f, origin:vec2f)->vec4f{
 let t=clamp(x,vec2f(1.),size-2.);
 let border=min(x,size-x);
 let coverage=smoothstep(4.,89.,min(border.x,border.y));
 let m=textureSample(badge,linearSampler,(origin+t+.5)/4096.);
 return vec4f(m.rgb,coverage);
}
fn desertSurvey(p:vec2f)->vec3f{
 var region=vec3f(-420.,-2256.,1.);
 var close=vec4f(-292.,-493.,217.,-1186.);
 if(u.site.x==15.){
  region=vec3f(-1264.,-2992.,2.);
  close=vec4f(-90.,600.,792.,1260.);
 }
 if(u.site.x==16.){
  region=vec3f(-3520.,-4608.,3.);
  close=vec4f(1576.,-630.,-723.,-1380.);
 }
 let local=surveyMix((p-region.xy)/region.z,vec2f(2048.,3072.),vec2f(0.));
 let one=surveyMix((p-close.xy)*2.,vec2f(1024.),vec2f(0.,3072.));
 let two=surveyMix((p-close.zw)*2.,vec2f(1024.),vec2f(1024.,3072.));
 let outer=surveyMix(p/12.+1024.,vec2f(2048.),vec2f(2048.,0.));
 let basin=surveyMix(p/40.+1024.,vec2f(2048.),vec2f(2048.));
 let rim=mix(vec3f(.46,.31,.577),basin.rgb,basin.a);
 let material=mix(mix(rim,outer.rgb,outer.a),local.rgb,local.a);
 return mix(mix(material,one.rgb,one.a),two.rgb,two.a);
}

struct Skin{albedo:vec3f,normal:vec3f,cavity:f32,sand:f32}

// Angular, often porous lapilli on the upper face, slabs of older
// broken basalt interrupted by the windswept sand of the apron.
fn amboyStone(p:vec3f,n:vec3f,dist:f32,mat:vec3f,coarse:vec4f,fine:vec4f,chips:vec4f)->Skin{
 let radial=length(p.xz+vec2f(41.,231.));
 let cone=1.-smoothstep(175.,292.,radial);
 let lens=1.-smoothstep(113.,143.,radial);
 let wall=smoothstep(.002,.107,1.-n.y);
 let fan=triplanar(fibers,p*.037+coarse.grb*.057,n);
 let flags=triplanar(fibers,p*.352+fan.rbg*.063,n);
 let fragments=triplanar(fibers,p*1.82,n);
 let aggregate=.41*(chips.r-.47)+.59*(fine.g-.5)+.37*(flags.b-.419);
 let swale=.244*(fan.g-.54)+.56*(coarse.g-.49)+.69*(flags.r-.471);
 let strata=mat.g+.243*swale+.31*aggregate+.063*wall;
 let black=smoothstep(.204,.761,strata);
 let tide=mix(vec3f(.424,.302,.204),vec3f(.586,.462,.319),smoothstep(.348,.59,mat.b+swale*.346));
 let chalk=vec3f(.638,.537,.418)*(.869+.313*fine.g);
 let intrusion=smoothstep(.596,.814,.54*flags.r+.57*chips.b+.37*aggregate);
 let white=mix(tide,mix(chalk,vec3f(.089,.061,.052),intrusion*.822),lens*smoothstep(.381,.79,1.-mat.g));
 let rusty=smoothstep(.43,.774,mat.b+.226*swale+.119*aggregate);
 let oldRock=mix(vec3f(.039,.035,.032),vec3f(.119,.062,.038),rusty);
 let ash=mix(oldRock,vec3f(.071,.059,.054),.54*lens);
 let clinker=mix(ash,vec3f(.036,.031,.029),.732*(1.-cone));
 let style=swale*.621+aggregate*.615+.31*(fragments.b-.492);
 let hollow=smoothstep(.258,.472,.93-flags.g+aggregate*.23)*.41+
   .38*smoothstep(.618,.739,1.-fragments.g+.125*fine.b);
 let vesicles=smoothstep(.591,.701,fine.b+.286*(chips.r-.5));
 let ambient=1.-black*(.47*hollow+.226*vesicles);
 let dark=clinker*max(.37,1.+1.47*style+1.2*(flags.g-.43));
 let dust=white*max(.47,.904+.503*style+.641*(fragments.b-.397));
 let lumps=black*((.137*fan.r+.169*flags.r+.101*flags.b)*(1.-.65*cone)+.062*fragments.b-.019*vesicles);
 let height=.007*chips.r+.012*fine.b+.021*fragments.b+lumps;
 let normal=relief(p,n,height,.89*(1.-smoothstep(174.,1297.,dist)));
 return Skin(mix(dust,dark,black),normal,ambient,0.);
}

// Ripples fold, fork and disappear at the slip face. Attenuate both
// wave bands before they become a subpixel line in the distance.
fn eolian(p:vec3f,n:vec3f,dist:f32,mat:vec3f,coarse:vec4f,fine:vec4f,chips:vec4f)->Skin{
 let slope=smoothstep(.018,.119,1.-n.y);
 let mobileSand=smoothstep(.168,.936,mat.g+.223*(coarse.b-.48)+.054*slope);
 let fieldWind=textureSample(mineral,repeatSampler,p.xz*.00657).gr;
 let tangent=vec2f(.8142,-.58058);
 let q=vec2f(dot(tangent,p.xz),dot(vec2f(.58058,.8142),p.xz));
 let warp=textureSample(mineral,repeatSampler,q*vec2f(.019,.014));
 let f=warp.b-.49;
 let changes=.389*sin(q.y*1.12+.63*q.x)+.481*sin(q.y*.665-q.x*.44);
 let flow=q.x+.214*q.y+.184*p.y+.085*changes+.083*f+.291*(fieldWind.y-.447);
 let angle=flow*23.69+1.344*sin(q.y*1.137+f);
 let freq=fwidth(angle);
 let tip=sin(angle+f*.32)-.31*cos(angle*2.+.21);
 let overlap=sin(flow*25.61+q.y*.812+1.49*cos(q.y*.937+q.x*.213));
 let wave=mix(tip,overlap,smoothstep(.416,.617,warp.g+changes*.12));
 let moving=(1.-smoothstep(1.54,4.77,freq))*(1.-.832*slope);
 // Wide calm pockets interrupt the scallops. Windward crests retain
 // small, closely spaced wavelets while the steep lee stays smooth.
 let quiet=smoothstep(.291,.629,fieldWind.x+.366*(warp.b-.52)-.347*(fieldWind.y-.47));
 let train=wave*moving*(.193+.623*quiet);
 let halo=sin(11.13*flow+q.y*.754+fieldWind.y)*(1.-smoothstep(31.,87.,dist));
 let bright=sat(.693+.306*(coarse.b-.529)+.227*(warp.r-.527)-.654*(mat.b-.467)+.106*slope);
 let dune=mix(vec3f(.456,.23,.111),vec3f(.921,.716,.481),bright);
 let mortar=textureSample(fibers,repeatSampler,p.xz*.756+.26).b;
 let gravel=vec3f(.383,.263,.186);
 let fineSand=vec3f(.617,.459,.327);
 let sweep=smoothstep(.272,.673,fieldWind.x+.43*(warp.g-.49)+.351*(coarse.r-.516));
 let strip=smoothstep(721.,807.,p.y+700.);
 let edge=mix(gravel,fineSand,sweep*.612+strip*.223)*(.771+.459*mortar+.412*(chips.g-.481));
 let grain=(fine.r-.46)+.46*(chips.g-.482);
 let dunes=dune*(.91+.069*grain+.098*(fieldWind.x-.481)+.112*train+.021*halo);
 let height=mix(.033*mortar,.0087*train+.0027*halo,mobileSand)+.00073*grain;
 return Skin(mix(edge,dunes,mobileSand),relief(p,n,height,.623),1.+.069*train,mobileSand);
}

// The colour is carried by measured folds in the survey. Reserve the
// strongest celadon and mauve for the gullies above the parking spur.
// The pale narrows lie in a different wash from Artists Palette.
// Feather the transition outside the constrictions and below the pass.
fn narrows(q:vec2f)->f32{
 let fall=length((q+vec2f(206.,3027.))/vec2f(479.,315.));
 let lower=length((q+vec2f(584.,3329.))/vec2f(312.,263.));
 return 1.-smoothstep(.542,1.16,min(fall,lower));
}
fn badlands(p:vec3f,n:vec3f,dist:f32,mat:vec3f,coarse:vec4f,fine:vec4f,chips:vec4f)->Skin{
 let absolute=p.y+u.region.z;
 let spill=triplanar(fibers,p*.019+.089*coarse.bgr,n);
 let scarp=triplanar(fibers,p*vec3f(.124,.217,.139)+.029*spill.rgr,n);
 let plates=triplanar(fibers,p*.838,n);
 let hard=smoothstep(.011,.138,1.-n.y);
 let seam=p.y+.487*p.x-.29*p.z+13.48*coarse.g+2.74*spill.b+.421*scarp.g;
 let rib=sin(seam*.814)+.559*sin(seam*2.272+.414);
 let chip=(scarp.r-.44)+.57*(coarse.g-.48)+.31*(plates.b-.37)+.174*(fine.b-.476);
 let ledge=smoothstep(.368,.685,1.-scarp.g+.34*chip);
 let stain=sat(.654*mat.g+.336*spill.r+.38*chip+.053*hard+.038*rib);
 let oxide=mat.b+.131*chip+.077*(spill.r-.45)+.042*rib;
 let base=mix(vec3f(.052,.036,.027),vec3f(.472,.281,.147),smoothstep(.213,.824,stain));
 let wash=mix(base,vec3f(.285,.197,.121),.44*(1.-hard));
 let clay=mix(vec3f(.068,.047,.045),vec3f(.544,.385,.278),smoothstep(.244,.791,stain));
 let rose=mix(vec3f(.182,.067,.061),vec3f(.624,.441,.387),stain);
 let mint=mix(vec3f(.058,.112,.099),vec3f(.273,.411,.355),smoothstep(.238,.831,stain));
 let lilac=mix(vec3f(.063,.028,.037),vec3f(.298,.149,.158),smoothstep(.173,.703,stain));
 let bowl=1.-smoothstep(.593,1.37,length((p.xz-vec2f(1902.,-413.))/vec2f(305.,163.)));
 let verde=(1.-smoothstep(.205,.339,oxide))*bowl*smoothstep(.238,.468,stain);
 let pink=(1.-smoothstep(.019,.079,abs(oxide-.457)))*bowl*smoothstep(.29,.62,stain);
 let cool=(1.-smoothstep(.346,.568,oxide))*(.164+.836*bowl)*(.654+.29*hard);
 let cold=mix(clay,lilac,(1.-smoothstep(.34,.572,stain))*.813);
 let neutral=mix(vec3f(.029,.022,.019),vec3f(.204,.163,.125),stain);
 let cap=(1.-smoothstep(.195,.547,mat.g+chip*.2))*(.49+.29*hard);
 let canyon=narrows(p.xz);
 let desert=mix(mix(mix(mix(wash,neutral,cap),cold,cool),rose,pink*.88),mint,verde*.942);
 let bands=sin(.67*seam+.648*scarp.r+spill.g)+.284*rib+.961*chip;
 let rusty=mix(vec3f(.169,.105,.082),vec3f(.531,.351,.207),sat(.378+.707*stain+.317*bands));
 let pale=mix(vec3f(.201,.154,.142),vec3f(.657,.523,.417),sat(.142+.712*stain+.886*chip+.164*bands));
 let split=smoothstep(-.56,.417,.419*bands-.533*n.x+.986*(oxide-.488));
 let wall=mix(pale,rusty,split*.71);
 let inlay=mix(vec3f(.167,.114,.086),vec3f(.364,.253,.163),sat(.53+.383*bands+chip));
 let stone=mix(desert,mix(inlay,wall,hard),canyon*.895);
 let salt=1.-smoothstep(-78.,-64.,absolute+chip*7.);
 let playa=mix(vec3f(.473,.369,.284),vec3f(.792,.729,.621),smoothstep(.33,.72,mat.g+.334*chip));
 let fissure=1.-smoothstep(.227,.509,spill.g+.138*chip);
 let fold=mix(.62,1.075,smoothstep(.207,.71,mat.r+.634*chip+.31*spill.g-.16));
 let albedo=mix(stone*fold,playa,salt)*max(.346,.82+.779*chip+.464*plates.g+.043*rib-.212*ledge-.131*fissure);
 let height=hard*(.217*spill.r+.161*scarp.r-.026*ledge+.129*scarp.g)+.044*plates.b+.004*chips.g+.009*fine.b;
 let normal=relief(p,n,height,.88*(1.-smoothstep(157.,1096.,dist)));
 return Skin(albedo,normal,1.-.152*ledge-.143*fissure,0.);
}

// A few survey-scale overlays travel with each park. Manually pass
// derivatives so that a partial edge quad still filters like the pavement.
fn courtPaint(p:vec2f)->vec3f{
 let dx=dpdx(p);let dy=dpdy(p);
 var a=vec3f(0.);
 for(var k=0u;k<8u;k+=2u){
  let tile=u.apron[k];
  if(tile.z==0.){break;}
  let box=(p-tile.xy)/tile.zw;
  let near=min(box,1.-box);
  if(min(near.x,near.y)<=0.){continue;}
  let page=u.apron[k+1u];
  let tap=.77*page.zw/tile.zw;
  let c=textureSampleGrad(needles,linearSampler,page.xy+page.zw*box,tap*dx,tap*dy);
  let m=1.-smoothstep(.478,.498,max(abs(box.x-.5),abs(box.y-.5)));
  a+=vec3f(2.*c.r-1.00392157,c.gb)*m;
 }
 return a;
}

// Every layer uses the datum in the field catalogue, including split
// races whose camera is following a different piece of the same road.
@fragment fn desertFloor(i:Out)->@location(0) vec4f{return districtGround(i,false);}
fn districtGround(i:Out,deck:bool)->vec4f{
 let p=(i.world+u.art.xyz)/u.weather.w;
 let face=normalize(i.n);
 let dist=length(u.eye.xyz-i.world)/u.weather.w;
 let ink=select(desertSurvey(p.xz),vec3f(.463,0.,0.),deck);
 let grit=textureSample(mineral,repeatSampler,p.xz*1.921);
 let gravel=textureSample(mineral,repeatSampler,p.xz*.408);
 let dust=textureSample(mineral,repeatSampler,p.xz*.0896);
 let rock=textureSample(fibers,repeatSampler,p.xz*.916).b;
 let cone=u.site.x==14.;let dunes=u.site.x==15.;
 var skin:Skin;
 if(cone){skin=amboyStone(p,face,dist,ink,dust,gravel,grit);}
 else if(dunes){skin=eolian(p,face,dist,ink,dust,gravel,grit);}
 else{skin=badlands(p,face,dist,ink,dust,gravel,grit);}
 let uv=(p.xz-u.region.xy)/512.+.50048828125;
 let area=max(abs(uv.x-.5),abs(uv.y-.5));
 let here=1.-smoothstep(.359,.482,area);
 let roadMap=textureSampleLevel(fieldWay,linearSampler,uv,0.)*255.;
 let point=round(255.*textureLoad(fieldWay,clamp(vec2i(uv*1024.),vec2i(0),vec2i(1023)),0).rgb);
 let kind=f32(u32(point.g)&7u);
 let raw=(32.*(roadMap.r-128.)+(roadMap.g-kind)*.125)/384.;
 let closest=(32.*(point.r-128.)+(point.g-kind)*.125)/384.;
 let lateral=select(raw,closest,abs(raw-closest)>.46);
 let halfWidth=select(select(2.35,2.85,kind>4.5),3.64,kind>5.5)+point.b/24.;
 let walk=cone&&kind==2.;
 let width=select(halfWidth,.74,walk);
 let gap=abs(lateral);
 let chips=grit.r-.47+.73*(gravel.r-.468);
 let pebble=(rock-.42)*.596+.148*(dust.r-.46)+.19*chips;
 let pixel=clamp(.642*(abs(dpdx(gap))+abs(dpdy(gap))),.001,.737);
 let stamp=select(courtPaint(p.xz),vec3f(0.),deck)*(1.-smoothstep(163.,248.,dist));
 let hard=sat(stamp.r*1.005);
 let junction=dunes&&p.x>6347.&&p.x<6442.&&abs(p.z-1091.)<32.;
 let axis=(p.x-6425.16)*.99849+(p.z-1091.)*.0548;
 let paved=select(max(step(4.5,kind),hard),0.,dunes&&(kind<5.||(junction&&axis< -3.421)));
 let verge=select(width-gap,3.42-abs(axis),junction&&kind==6.)+pebble*mix(.54,.093,paved);
 let traffic=here*step(1.5,kind)*smoothstep(-.16+.088*paved-pixel,.19-.153*paved+pixel,verge);
 // Asphalt on the optical deck, exposed alluvium beneath the girders.
 let bed=cone&&!deck&&((abs(p.x-1656.45)<8.5&&abs(p.z+1896.745)<6.6&&p.y<.958)||
    (abs(p.x-1037.49)<19.6&&abs(p.z+2087.93)<10.7&&p.y<5.929-(p.x-1037.49)*.01));
 let road=select(max(traffic,hard),0.,bed)*(1.+min(0.,stamp.r)*select(.14,1.,u.site.z>0.));
 // The two walking traces follow washes. Lose the tread completely
 // over a dryfall. The ground colour should continue across the step.
 let tread=select(1.,.287*smoothstep(.812,.993,face.y),!cone&&!dunes);
 let footwayMark=here*tread*(1.-smoothstep(.451,.981,roadMap.a/8.+pebble*.644));
 let apron=1.-smoothstep(.16,.794,verge);
 let lane=abs(gap-1.124+.256*(dust.g-.48)+.087*(gravel.r-.47));
 let rut=1.-smoothstep(.08,.681,lane);
 let lip=exp(-sq(7.5*(lane-.36)));
 let chip=smoothstep(.572,.769,grit.r+.346*(gravel.g-.5));
 let blendRock=sat(apron+.71*(1.-rut));
 let gritLight=max(.473,.93+.451*chips+.42*(dust.g-.47)+.471*(grit.g-.497)+blendRock*(chip*.177+pebble*.736));
 let fire=1.-smoothstep(245.,457.,length(p.xz+vec2f(41.,231.)));
 let cinders=select(0.,max(.661*fire+.204,smoothstep(.34,.76,ink.g)*.914),cone);
 let trackSoil=mix(vec3f(.421,.301,.196),vec3f(.154,.084,.057)+.41*skin.albedo,cinders);
 let dirt=select(trackSoil,vec3f(.625,.469,.305),dunes);
 let twist=.814+(.251*rut+.064*lip-.12*apron+.37*cinders*pebble)*(1.-hard);
 let sand=skin.sand;
 // A tail of overlaid narrow tyre traces breaks the wind comb on the
 // slalom. Keep the slip faces uninterrupted when visiting in Explore.
 let grainLine=gap+.128*(dust.g-.475)+.031*(gravel.g-.442);
 let twins=abs(abs(grainLine-1.52)-.633);
 let print=1.-smoothstep(.065-pixel,.163+pixel,twins);
 let bead=exp(-sq(9.8*(twins-.238)));
 let sweep=smoothstep(-.73,.62,width-.246-grainLine+.76*pebble);
 let packedSand=skin.albedo*(.953+.063*rut+sweep*(-.129-.127*print+.080*bead-.04*rut+.118*pebble));
 let sandLane=select(skin.albedo*(.947+.079*rut),packedSand,dunes&&u.site.z<.5&&kind==4.);
 let woven=mix(dirt*twist*gritLight,sandLane,sand*.917);
 let yellow=vec3f(.839,.504,.049);
 let chalk=vec3f(.883,.827,.69);
 let centerStripe=thinLine(gap-.129,.063,pixel);
 let curb=thinLine(gap-max(1.04,width-.312),.069,pixel);
 var paint=(yellow*centerStripe+chalk*curb)*step(5.5,kind);
 if(dunes&&kind==6.){
  // XK01 in the 2024 study. The broken axis is registered to a dash
  // just south of the gravel entrance, then continued along Kelbaker.
  let along=dot(p.xz-vec2f(6424.94,1094.61),vec2f(-.0548,.998493));
  let dash=(1.-smoothstep(1.02-pixel,1.28+pixel,abs(fract(along/7.242+.5)-.5)*7.242));
  paint=chalk*thinLine(gap-3.07,.061,pixel)+yellow*thinLine(gap,.072,pixel)*dash;
 }
 if(kind==5.&&u.site.x==16.){
  // The spur and its irregular parking bulb have no edge stripe.
  let spur=p.x>1402.&&p.x<1725.&&p.z> -358.&&p.z< -221.;
  let delta=p.xz-vec2f(1425.03,-327.77);
  let side=dot(delta,vec2f(.8119,-.5838));
  let station=dot(delta,vec2f(.5838,.8119));
  if(!spur||side< -7.||((station>86.||station< -18.)&&abs(side)<7.3)){
   paint+=select(chalk,yellow,lateral>0.)*curb;
  }else if(side<6.25){
   // Solve against the through line. The nearest axis switches to
   // the return lane inside the fork and would stripe the spur twice.
   let bw=select(4.138,2.538,u.site.z>.5);
   let stripe=thinLine(side+bw,.069,pixel);
   let open=smoothstep(-12.,-8.,station)*(1.-smoothstep(20.,24.,station));
   paint+=stripe*yellow+(1.-open)*chalk*thinLine(side-bw,.069,pixel);
  }
 }
 // Keep the painted edges worn but legible at speed. Feather gravel
 // toward the shoulder of the tarmac. Trail markings respond to wind.
 let paintPatch=cone&&(distance(p.xz,vec2f(1410.,-1973.))<15.||distance(p.xz,vec2f(3530.,-1521.))<18.);
 let oldMarks=paint*(1.-max(f32(paintPatch)*hard,1.-traffic));
 // A stamp contains full stripes. Do not draw a second axis alongside it.
 let crossing=cone&&abs(p.x-3530.)<20.&&abs(p.z+1520.)<21.;
 let offset=p.xz-vec2f(3530.78,-1520.51);
 let station=dot(offset,vec2f(.624,-.782));
 let join=1.-smoothstep(16.2,19.,abs(station));
 let cover=select(1.,join,crossing);
 paint=mix(paint,oldMarks+chalk*stamp.g+yellow*stamp.b,cover);
 let tar=textureSample(mineral,repeatSampler,p.xz*.1183).rb;
 let band=exp(-sq((gap-1.93)*2.74))+exp(-sq((gap-.64)*2.97));
 let drift=smoothstep(.514,.737,dust.g+.211*(tar.g-.492));
 let coal=mix(vec3f(.054,.055,.058),vec3f(.145,.131,.117),.31*drift+.16*tar.r)
  *(1.-.107*band*(1.-hard));
 let shoulder=sat(1.-verge*4.73)*(1.-hard);
 let drive=coal*(.985+.178*chips+.366*(grit.g-.5)+.32*pebble+.35*(dust.b-.468))+
   .737*paint*sat(.932+chips-.423*chip)+shoulder*.109*dirt;
 var material=mix(skin.albedo,dirt*(.78+.284*gritLight),footwayMark*.69*(1.-.72*sand));
 let sealant=select(drive,vec3f(.49,.453,.381)*(.939+.153*gritLight),walk);
 material=mix(material,select(mix(woven,sealant,paved),sealant,walk),road);
 let outer=(p.xz-u.panorama.xy)/(u.panorama.z*2.)+.5;
 let align=textureSampleLevel(regionalWay,linearSampler,outer+.5/u.panorama.z,0.).rg;
 let reach=(1.-here)*(1.-smoothstep(.337,.476,max(abs(outer.x-.5),abs(outer.y-.5))));
 let distant=max(align.x,align.y)*reach;
 material=mix(material,mix(mix(dirt,.931*skin.albedo,sand),coal*1.44,align.r),distant);
 if(cone&&p.x>4090.&&p.z< -1611.){
  // Broad apron of bleached gravel behind the Route 66 shoulder.
  let lotP=p.xz-vec2f(4268.,-1811.);
  let box=abs(vec2f(lotP.x-.038*lotP.y,lotP.y+.038*lotP.x))-vec2f(77.,25.3);
  let plaza=(1.-smoothstep(-2.8,5.67,max(box.x,box.y)+pebble*4.6))*(1.-road);
  let marl=vec3f(.308,.265,.224)*max(.31,.873+.44*pebble+.34*gritLight+.27*(tar.x-.47));
  material=mix(material,marl,plaza);
 }
 // Numbered pennants never paint lines onto an Explore arrival.
 if(u.site.z<.5&&!deck){
  for(var k=0u;k<2u;k++){
   let post=u.gates[k];
   let local=p.xz-post.xy;
   let across=dot(vec2f(-post.w,post.z),local);
   let along=dot(post.zw,local);
   let xy=vec2f(across,along);
   let aa=clamp(fwidth(xy)*.58,vec2f(.003),vec2f(1.03));
   let strip=(1.-smoothstep(.735-aa.y,.735+aa.y,abs(along)))*
     (1.-smoothstep(4.512-aa.x,4.512+aa.x,abs(across)))*step(.81,dot(post.zw,post.zw));
   let pair=cos(6.981317*along)*sin(6.981317*across);
   let line=1.-smoothstep(.612-aa.y,.612+aa.y,abs(along));
   let black=mix(vec3f(.942,.857,.637),vec3f(.032,.027,.023),smoothstep(-aa.y*3.,aa.y*3.,pair)*line);
   let patina=sat(.924+chips*.37-.519*chip-.096*drift);
   material=mix(material,black*gritLight,strip*patina);
  }
 }
 let camUV=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let prints=textureSampleLevel(wheelPrint,linearSampler,camUV,0.).rgb*(1.-smoothstep(.389,.495,max(abs(camUV.x-.5),abs(camUV.y-.5))));
 material*=1.-.394*prints.r-.267*prints.b+.18*prints.g;
 let fine=relief(p,face,.0045*grit.g+.0095*gravel.r+.002*chip+(1.-paved)*(.023*pebble-.016*rut+.009*lip),.564);
 let trace=relief(p,face,.021*prints.g-.032*prints.r,.9);
 let n=safeUnit(mix(skin.normal,fine,road*(1.-.83*sand))+sand*(trace-face));
 let shade=textureSampleLevel(footway,linearSampler,uv+vec2f(.000489),0.)*here;
 let shadow=mesaLight(p);
 let eclipse=(1.-shadow.y)*smoothstep(36.,139.,dist);
 let lightRamp=smoothstep(56.,660.,dist);
 let terrain=1.+(ink.r-.466)*lightRamp*1.27;
 let slope=mix(1.,.837+.316*shadow.x,smoothstep(38.,240.,dist))*max(.239,terrain);
 let occlusion=(1.-.587*shade.r)*(1.-.46*shade.b)*mix(skin.cavity,1.,road);
 let key=seeSun(i.world,face)*(1.-.856*eclipse)*(1.-.57*shade.g*smoothstep(17.,81.,dist));
 let wet=u.weather.x;
 let view=safeUnit(u.eye.xyz-i.world);
 let surface=material*mix(vec3f(1.),vec3f(.649,.59,.543),wet);
 let cloud=textureSample(mineral,repeatSampler,p.xz*.000331).gr;
 let veil=1.-.217*smoothstep(.527,.602,cloud.x+.335*(cloud.y-.502))*(.33+.67*lightRamp);
 var light=redIrradiance(i.world,n,face,surface,occlusion,key)*slope*(1.-.46*shade.r)*veil;
 if(!cone&&!dunes){
  // Return warm diffuse light from the facing wall where the floor
  // cannot see the sun. Preserve contact in the shadow of a ledge.
  light+=narrows(p.xz)*vec3f(.171,.121,.093)*surface*(1.-key)*occlusion*mix(.501,1.,slope);
 }
 let glints=smoothstep(.684,.756,grit.b+.382*(gravel.g-.538));
 light+=(.045+.192*sand)*glints*key*(1.-smoothstep(4.,42.,dist))*(1.-paved*road);
 light+=wet*spec(n,view,u.sun.xyz,.287,vec3f(.034))*key*.49;
 light+=wet*pow(1.-sat(dot(view,n)),3.)*vec3f(.124,.279,.41)*(.31+.617*road);
 return vec4f(mesaAir(i.world,light),1.);
}

fn builtObject(i:Out,p:vec3f,depth:f32,normal:vec3f,near:f32,visibility:f32,m:vec4f,faded:f32)->vec4f{
 let look=safeUnit(u.eye.xyz-i.world);
 if(i.kind==59u){
  let label=textureSampleBias(badge,linearSampler,i.uv,-.327).rgb;
  let grain=textureSample(mineral,repeatSampler,vec2f(i.uv.x*6.77,i.uv.y*.493)).b;
  let a=i.ink.a;
  if(a>.757&&a<.778&&normal.y>.8){return districtGround(i,true);}
  let ink=a>.784&&a<.871;
  let neon=a>.898&&a<.95;
  let wood=a<.23;
  let metal=a>.25&&a<.465;
  let glass=a>.543&&a<.626;
  let gnarl=.717+.443*grain+.15*m.r;
  let rust=.823+.217*m.b+.12*m.r;
  let dust=.946+.084*m.g-.082*smoothstep(.621,.71,m.r);
  let coating=select(i.ink.rgb*select(rust,gnarl,wood),label*dust,ink);
  let packed=a>.708&&a<.756;
  let clast=triplanar(fibers,p*1.821,normal);
  let sawdust=textureSample(mineral,repeatSampler,i.uv*vec2f(12.13,.682)).r;
  let height=select(select(.0017*m.r,.011*grain+.0032*sawdust,wood),.045*clast.r+.033*clast.b,packed);
  let n=relief(p,normal,height,select(.335,.817,packed)*near);
  let felt=a>.635&&a<.659;
  let fiber=textureSample(mineral,repeatSampler,i.uv*vec2f(1.87,2.7)).g;
  let lint=.908+.243*fiber+.111*(grain-.52);
  let flat=pigment(coating)*select(1.,lint,felt);
  let rough=mix(vec3f(.046,.038,.032),flat,.57)*(.391+.869*clast.g+.87*clast.r+.461*(m.b-.466));
  let base=select(flat,rough,packed);
  let lit=redIrradiance(i.world,n,normal,base,.96,visibility);
  let shine=pow(sat(dot(n,safeUnit(look+u.sun.xyz))),57.)*visibility*select(.039,.215,metal);
  let fill=base*select(select(.023,.237,ink),.336+.29*abs(dot(n,look)),felt)+vec3f(shine);
  var result=mesaAir(i.world,lit+fill);
  if(glass){
   let v=reflect(-look,n);
   let gold=vec3f(.35,.173,.058);
   let tint=mix(mesaSkyColor(vec3f(v.x,max(.0,v.y),v.z))*.438,gold,1.-smoothstep(-.077,.074,v.y));
   let fres=pow(1.-sat(dot(n,look)),3.1);
   result+=tint*(.26+.57*fres)*(1.-.82*u.site.w)+gold*.64*u.site.w;
   if(a>.609){
    // Recess behind the glazed prow. Track the back wall and the
    // horizontal shelf as the driver passes the separate window bays.
    let d=look/max(.157,dot(look,normal));
    let inside=i.local-1.96*d;
    let s=inside.x-.72*inside.z;
    let y=inside.y;
    let mullion=step(abs(fract(s*.477)-.5),.023);
    let shells=smoothstep(.41,.51,y)*(1.-smoothstep(1.76,1.85,y))*step(.77,fract(s*.395));
    let timber=vec3f(.174,.052,.026);
    let frame=vec3f(.037,.031,.038);
    let counter=select(timber,vec3f(.36,.16,.055),s>-.63);
    let wall=mix(vec3f(.248,.192,.113),frame,.64*step(.498,fract(s*.146)));
    let piece=mix(mix(wall,counter,1.-smoothstep(.97,1.029,y)),frame,max(shells,mullion));
    let spill=.4+.6*sat(cos(1.59*s));
    let patio=tint*(.14+.655*fres);
    result=mix(result,mesaAir(i.world,piece*(.446+.37*spill))+patio,.744);
    result+=piece*spill*vec3f(1.84,1.29,.964)*u.site.w;
   }
  }
  if(neon){
   let tube=select(select(select(vec3f(2.37,.061,.017),vec3f(.202,2.16,.339),a>.9078),
           vec3f(2.59,1.433,.347),a>.925),vec3f(2.114,1.891,1.276),a>.941);
   result+=mix(base*.177,tube,u.site.w)*(1.-smoothstep(453.,1693.,depth));
  }
  return vec4f(result,1.);
 }
 let fragment=triplanar(fibers,p*.773,normal);
 let pebbles=triplanar(fibers,p*2.14,normal);
 let source=pigment(i.ink.rgb*i.extra.rgb);
 let body=select(source,mix(source,vec3f(.063,.058,.045),.372),u.site.x==14.);
 let holes=smoothstep(.547,.758,1.-pebbles.g+.31*(m.r-.51));
 let cavity=sat(.783+.173*i.local.y-.269*holes+.258*(fragment.g-.42));
 let height=.117*fragment.r+.039*pebbles.r+.019*pebbles.b-.014*holes;
 let n=relief(p,normal,height,.886);
 let old=body*max(.433,.392+.995*fragment.g+.64*(pebbles.g-.437)+.177*m.b-.366*u.weather.x);
 let lit=redIrradiance(i.world,n,normal,old,cavity,visibility);
 return vec4f(mesaAir(i.world,lit*cavity),1.);
}

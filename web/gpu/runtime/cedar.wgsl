// Cedar Mesa and the Valley of the Gods. The relief, loose blocks and
// buttresses all use a common world-space bedding datum. The top of the
// mesa is pale sandstone. The valley has its own red rock and road dust.
fn mesaSkyColor(d:vec3f)->vec3f{
 let height=max(.0,d.y);
 let toward=sat(dot(d,u.sun.xyz));
 let rim=mix(vec3f(.552,.685,.833),vec3f(1.14,.863,.698),toward*toward*toward);
 let cobalt=mix(vec3f(.049,.313,.716),vec3f(.011,.093,.349),smoothstep(.071,.74,height));
 var sky=mix(rim,cobalt,1.-exp(-height*7.39));
 let proj=d.xz/(.081+height);
 let high=proj*vec2f(.204,.37);
 let streaks=textureSampleLevel(mineral,repeatSampler,high*.44,2.).g;
 let sweep=textureSampleLevel(mineral,repeatSampler,high*1.75+.177*streaks,1.).r;
 sky+=.044*vec3f(.66,.74,.93)*smoothstep(.45,.62,.58*sweep+.42*streaks)*smoothstep(.06,.34,height);
 // The cloud bank is the optical integral of a volume, not a sky
 // colour. Direct and diffuse light are separate so the pale blue at
 // the base and the white crest can respond to the lighting independently.
 if(textureDimensions(field).x>4096u){
  let horizon=atan2(d.x,-d.z)/6.283185307;
  let elev=asin(clamp(d.y,-1.,1.))*.636619772;
  let cl=textureSampleLevel(field,repeatSampler,vec2f(horizon,clamp(elev,.001,.999)),.0).rgb;
  let op=cl.r*smoothstep(.018,.133,height);
  let day=vec3f(.216,.258,.373)*cl.r+vec3f(.351,.463,.575)*cl.b;
  let sun=vec3f(2.417,2.143,1.87)*cl.g*(.789+.766*toward*toward);
  let veil=(1.-smoothstep(.0,.191,height))*.63;
  let cloud=mix(day+sun,rim*cl.r,veil)*smoothstep(.018,.133,height);
  sky=sky*(1.-op)+cloud;
 }
 let angle=length(d-u.sun.xyz);
 let glare=exp(-angle*4.32);
 sky+=vec3f(1.64,1.13,.592)*glare+vec3f(1.,.764,.352)*(4.57*exp(-angle*21.3)+14.*(1.-smoothstep(.019,.024,angle)));
 return mix(sky,vec3f(.34,.465,.561)+.217*height+.443*glare,u.track.y*.77);
}
@fragment fn highDesert(@builtin(position) pos:vec4f)->@location(0) vec4f{
 let d=normalize(filmRay(pos.xy/u.range.yz));
 if(u.site.w>.5){return vec4f(sunrise(d),1.);}
 return vec4f(mesaSkyColor(d),1.);
}
fn mesaAir(p:vec3f,lit:vec3f)->vec3f{
 let ray=p-u.eye.xyz;
 let depth=length(ray)/u.weather.w;
 let d=safeUnit(ray);
 let sun=pow(sat(dot(d,u.sun.xyz)),6.);
 let rose=vec3f(.393,.273,.265);
 let blue=mix(vec3f(.159,.246,.418),rose,.55*sun);
 let rim=mix(vec3f(.552,.685,.833),vec3f(1.14,.863,.698),pow(sat(dot(d,u.sun.xyz)),3.));
 let layer=mix(blue,rim,smoothstep(5840.,73500.,depth));
 let haze=mix(layer,vec3f(.37,.51,.58),u.track.y);
 let d0=max(.0,depth-40.);
 // Separate a low dust layer from clean high-altitude air. Distant ridges
 // stay quite legible from the rim on the north side of the basin.
 let f=1.-exp(-(d0*(.000036+.000106*u.track.y+.000027*sun)+.102*(1.-exp(-d0*.00104))));
 let dark=mix(nightFall(p,lit),vec3f(.044,.065,.133),1.-exp(-d0*.000149));
 return mix(mix(lit,haze,f),dark,u.site.w);
}
fn mesaLight(p:vec3f)->vec2f{
 let delta=p.xz-u.panorama.xy;
 let reach=max(abs(delta.x),abs(delta.y));
 let uv=vec2f(256.5);
 let local=clamp(uv+delta*.125,vec2f(.5),vec2f(511.5));
 let far=clamp(uv+delta*.03125,vec2f(.5),vec2f(511.5))+vec2f(0.,512.);
 let a=textureSampleLevel(regionalWay,linearSampler,local/u.panorama.z,0.).ba;
 let b=textureSampleLevel(regionalWay,linearSampler,far/u.panorama.z,0.).ba;
 return mix(mix(a,b,smoothstep(1487.,2012.,reach)),vec2f(.5,1.),smoothstep(6310.,8090.,reach));
}
struct Sandstone{ base:vec3f, n:vec3f, hollow:f32, dust:f32 }
fn mesaRock(p:vec3f,normal:vec3f,depth:f32,hard:f32,habitat:f32)->Sandstone{
 let close=1.-smoothstep(43.,255.,depth);
 // Keep the small crystalline fractures in rock space. Let a much
 // slower displacement disturb the broad wash, so no repeated square
 // of iron stain is visible looking down from the switchbacks.
 let turn=vec2f(.862*p.x+.507*p.z,.862*p.z-.507*p.x);
 let washline=textureSample(mineral,repeatSampler,turn*.00139);
 let stain=textureSample(mineral,repeatSampler,p.xz*.00351+.213*washline.gr);
 let warp=(washline.rgb-.48)*85.+(stain.brg-.46)*17.;
 let broad=triplanar(mineral,(p+.32*warp)*vec3f(.016,.0077,.016),normal);
 let blot=triplanar(mineral,p*.049+.037*broad.b,normal);
 let middle=triplanar(mineral,p*vec3f(.157,.11,.157)+.013*blot.g,normal);
 // Details in the same three-dimensional frame at both scales. The
 // narrow dimension crosses the horizontal course. A second, coarser
 // set of cracks runs down the cliff, transversely to those courses.
 let chink=triplanar(fibers,(p+1.17*blot.grb+.233*middle.bgr)*vec3f(.018,.074,.021),normal);
 let splinter=triplanar(fibers,(p+.102*middle.ggb)*vec3f(.117,.185,.107)+.54,normal);
 let warpSlope=textureSample(fibers,repeatSampler,p.xz*vec2f(.027,.032)+.027*blot.rg);
 let impact=textureSample(fibers,repeatSampler,turn*.134+.077*middle.bb);
 let rough=triplanar(mineral,p*.568,normal);
 let grain=triplanar(mineral,p*1.977,normal);
 let wall=smoothstep(.05,.48,1.-normal.y+.124*(blot.g-.5)+.041*(middle.g-.5));
 let bluff=sat(hard*.55+wall*.9);
 let cracks=triplanar(mineral,p*vec3f(.044,.0076,.044)+.007*middle.r,normal).r;
 let layer=p.y+u.region.z+.0132*p.x-.0067*p.z;
 let bedding=layer+2.75*(broad.g-.491)+.56*(blot.b-.46)+.11*(middle.b-.47)+.025*(rough.g-.5);
 let course=floor(bedding/6.4);
 let seam=fract(bedding/6.4);
 let bench=hash(vec2f(course,131.31));
 let thin=fract(bedding*1.16);
 let crossBand=fract((bedding+.32*blot.g+.019*p.x-.015*p.z)*4.719);
 let line=pow(sat(1.-abs(seam-.16)*13.),1.43)*(1.-smoothstep(.42,2.,fwidth(bedding)));
 let trace=exp(-75.*thin*thin)*(1.-smoothstep(.11,.83,fwidth(bedding)));
 let lamina=exp(-90.*crossBand*crossBand)*(1.-smoothstep(.031,.244,fwidth(bedding)));
 let wash=sat(.442+1.22*(broad.r-.486)+.72*(blot.g-.48)+.7*(middle.r-.5)+.831*(stain.g-.478));
 // The layer varies between hematite red and light oxide at a fractured
 // edge. Dark vertical stains cross it. Glints on the floor stay sparse.
 let bleach=smoothstep(1750.,1980.,layer-77.*(blot.r-.46));
 let iron=mix(vec3f(.163,.028,.015),vec3f(.399,.088,.037),wash);
 let pale=mix(vec3f(.294,.147,.082),vec3f(.533,.311,.178),wash);
 var stone=mix(iron,pale,bleach);
 let patina=smoothstep(.51,.713,cracks+.23*(broad.r-.43)+.17*(middle.b-.5));
 let ledge=1.-smoothstep(.0,.12,abs(seam-.245));
 let layers=.854+bench*.256+.196*ledge;
 let chips=.427*(chink.r-.46)+.166*(splinter.r-.48)+.48*(chink.g-.508);
 let hollows=max(-chips,0.);
 let chasm=wall*(.428*line+.216*trace+.175*lamina+.198*patina+.627*hollows);
 stone*=mix(vec3f(1.),vec3f(.53,.472,.521),patina*.781);
 stone*=max(.168,layers-chasm+.617*(blot.r-.468)+.294*(rough.r-.481)+.589*(middle.g-.494)+1.1*chips+.546*(splinter.g-.512));
 var sand=mix(vec3f(.189,.042,.019),vec3f(.456,.114,.055),wash);
 sand=mix(sand,pale,.883*bleach);
 let flecks=smoothstep(.608,.727,grain.r+.265*(rough.g-.482));
 let fine=max(.341,1.+.846*(middle.r-.471)+.532*(rough.g-.51)+close*(.871*(grain.g-.488)+.23*flecks));
 let colonies=cloudNoise(p.xz*.192+.69*middle.r);
 let scrub=smoothstep(.37,.749,colonies*.572+habitat*.571+.346*(rough.r-.48))*
    (1.-wall)*smoothstep(74.,237.,depth);
 sand=mix(sand,mix(vec3f(.131,.09,.036),vec3f(.107,.122,.062),bleach),scrub*.687);
 // Sloping fans catch falling pieces. The old flat washes between them
 // collect fine windblown silt and only occasional river pebbles.
 let washFloor=smoothstep(.012,.174,1.-normal.y);
 let debris=sat(.262+washFloor*.877+.874*(blot.r-.491)+.833*(middle.g-.51));
 let grit=.639*(impact.b-.454)+.714*(warpSlope.b-.465);
 let toe=debris*1.26*grit;
 let color=mix(sand*fine*max(.53,1.+toe),stone,bluff);
 let signal=.212*blot.g+.117*middle.r-.26*patina+.431*chink.r+.051*splinter.r;
 let spill=debris*(.23*warpSlope.b+.041*impact.b);
 let bump=relief(p,normal,mix(spill,signal,bluff)+.012*rough.r+.0017*grain.g,.533);
 let n=inclined(bump,(.714+.45*wall)*mineralSlope(p*.161,normal)+.831*mineralSlope(p*.68,normal));
 return Sandstone(color,n,chasm,bleach);
}
fn redIrradiance(world:vec3f,n:vec3f,face:vec3f,base:vec3f,ao:f32,visibility:f32)->vec3f{
 let up=.52+.48*sat(n.y);
 let sun=sat(dot(u.sun.xyz,n));
 let warm=vec3f(2.308,1.934,1.567);
 let key=mix(warm,vec3f(.44,.523,.56),u.track.y);
 let side=sat(.074+1.08*dot(face,u.sun.xyz));
 let beam=key*mix(sun,side,.1)*visibility;
 let sky=mix(vec3f(.235,.325,.512),vec3f(.532,.63,.681),u.track.y)*up;
 let bounce=vec3f(.219,.077,.035)*(1.-.78*n.y);
 return (beam+(sky+bounce)*ao)*base;
}
// An 8 m atlas extends past the playable district. A second panel
// continues the same exposure past the San Juan River to the south.
fn panoramaWeights(p:vec2f)->vec3f{
 let uv=(p+10240.)*.125+.5;
 let ext=(p+vec2f(32768.,49152.))*(1./64.)+.5;
 let size=vec2f(4096.,3072.);
 let inset=smoothstep(1392.,1529.,max(abs(uv.x-1536.),abs(uv.y-1536.)));
 let outboard=max(abs(ext.x-512.)/512.,abs(ext.y-1024.)/1024.);
 let near=textureSample(badge,linearSampler,clamp(uv,vec2f(1.),vec2f(3071.))/size).rgb;
 let far=textureSample(badge,linearSampler,(vec2f(3072.,0.)+clamp(ext,vec2f(1.),vec2f(1023.,2047.)))/size).rgb;
 return mix(mix(near,far,inset),vec3f(.508,.198,.471),smoothstep(.868,.996,outboard));
}
@fragment fn redBeds(i:Out)->@location(0) vec4f{
 let p=(i.world+u.art.xyz)/u.weather.w;
 let normal=normalize(i.n);
 let depth=length(u.eye.xyz-i.world)/u.weather.w;
 let stone=mesaRock(p,normal,depth,i.open.x,i.uv.y);
 if(i.ink.a>.9){
  let solarField=mesaLight(p);
  let cavity=1.159*i.ink.r;
  let n=stone.n;
  let shadow=seeSun(i.world,normal)*mix(1.,i.ink.g,smoothstep(23.,106.,depth));
  let under=mix(1.,.74+.28*solarField.y,smoothstep(260.,750.,depth));
  let dry=mix(stone.base,stone.base*vec3f(.71,.69,.68),u.weather.x);
  let lit=redIrradiance(i.world,n,normal,dry,cavity,shadow)*cavity*under;
  return vec4f(mesaAir(i.world,lit),1.);
 }
 let grit=textureSample(mineral,repeatSampler,p.xz*1.873);
 let gravel=textureSample(mineral,repeatSampler,p.xz*.441);
 let dust=textureSample(mineral,repeatSampler,p.xz*.096);
 let stoneWear=.82*(gravel.g-.511)+.44*(dust.r-.44);
 let chips=(grit.r-.459)+.79*(gravel.r-.47);
 let dry=sat(.31+.638*stone.dust+.42*stoneWear);
 let color=mix(vec3f(.292,.091,.046),vec3f(.513,.306,.173),dry);
 let uv=(p.xz-u.region.xy)/512.+.50048828125;
 let area=max(abs(uv.x-.5),abs(uv.y-.5));
 let here=1.-smoothstep(.359,.482,area);
 let a=textureSampleLevel(fieldWay,linearSampler,uv,0.)*255.;
 let center=round(255.*textureLoad(fieldWay,clamp(vec2i(uv*1024.),vec2i(0),vec2i(1023)),0).rg);
 let kind=f32(u32(center.g)&7u);
 let raw=(32.*(a.r-128.)+(a.g-kind)*.125)/384.;
 let closest=(32.*(center.r-128.)+(center.g-kind)*.125)/384.;
 let lateral=select(raw,closest,abs(raw-closest)>.46);
 let width=select(2.35+a.b/24.,3.64,kind>5.5);
 let gap=abs(lateral);
 let verge=width-gap+chips*.19;
 let pixel=clamp(.69*(abs(dpdx(gap))+abs(dpdy(gap))),.003,.581);
 let road=here*step(3.5,kind)*smoothstep(-.36-pixel,.158+pixel,verge);
 let apron=1.-smoothstep(.08,.79,verge);
 let lane=abs(gap-.928+.177*(dust.g-.48)+.057*(gravel.r-.47));
 let rut=(1.-smoothstep(.1,.424,lane))*.83+.17*(1.-smoothstep(.0,.841,lane));
 let lip=exp(-sq(7.5*(lane-.36)));
 let pit=smoothstep(.576,.698,grit.r+.27*(gravel.g-.5));
 let pebbles=1.-smoothstep(39.,128.,depth);
 let heap=sat(apron+.81*(1.-rut));
 let scatter=heap*(pit*.27+chips*.36)*pebbles;
 let gritLight=max(.464,1.+.793*stoneWear+scatter+.621*(grit.g-.51));
 let gravelRoad=color*gritLight*(.854+.247*rut+.037*lip-.196*apron);
 let paved=sat(kind-5.);
 let centerStripe=thinLine(abs(gap-.127),.061,pixel);
 let curb=thinLine(gap-3.29,.075,pixel);
 let paint=vec3f(.843,.556,.087)*centerStripe+vec3f(.687,.671,.619)*curb;
 let asphalt=vec3f(.081,.083,.091)*gritLight+paint*sat(.727+.871*stoneWear);
 let outer=(p.xz-u.panorama.xy)/(u.panorama.z*2.)+.5;
 let align=textureSampleLevel(regionalWay,linearSampler,outer+.5/u.panorama.z,0.).rg;
 let reach=(1.-here)*(1.-smoothstep(.337,.476,max(abs(outer.x-.5),abs(outer.y-.5))));
 let distant=max(align.x,align.y)*reach;
 let habitat=panoramaWeights(p.xz);
 let land=smoothstep(35.,230.,depth);
 let valley=smoothstep(290.,2401.,depth);
 let cloudEdge=textureSample(mineral,repeatSampler,p.xz*.000274).gr;
 let bank=smoothstep(.519,.621,cloudEdge.x+.287*(cloudEdge.y-.502));
 let weatherShade=1.-.215*bank*(.32+.68*valley);
 let distantLight=1.+(habitat.r-.508)*1.354*land;
 let cover=sat(habitat.g*1.083)*land;
 let strat=mix(vec3f(.33,.138,.075),vec3f(.31,.051,.023),sat(habitat.b*1.238));
 let climate=mix(strat,vec3f(.397,.23,.139),stone.dust*.89);
 let ridges=smoothstep(.007,.22,1.-normal.y);
 let varnish=mix(stone.base,climate,(.487-.321*ridges)*smoothstep(176.,1596.,depth));
 let brush=mix(vec3f(.148,.099,.047),vec3f(.06,.089,.043),sat(cover+stone.dust));
 var mat=mix(mix(varnish,brush,cover),mix(gravelRoad,asphalt,paved),road);
 mat=mix(mat,mix(color*.956,vec3f(.115,.114,.126),align.r),distant);
 let camUV=(i.world.xz-floor(u.eye.xz*16.)/16.)/64.+.5;
 let prints=textureSampleLevel(wheelPrint,linearSampler,camUV,0.).rgb*(1.-smoothstep(.389,.495,max(abs(camUV.x-.5),abs(camUV.y-.5))));
 mat*=1.-.365*prints.r-.23*prints.b+.166*prints.g;
 let fine=relief(p,normal,.0056*grit.g+.013*gravel.r+.0027*pit-.016*rut+.008*lip,.55);
 let n=safeUnit(mix(mix(stone.n,normal,smoothstep(189.,2260.,depth)),fine,road));
 let shade=textureSampleLevel(footway,linearSampler,uv+vec2f(.000489),0.)*here;
 let shadow=mesaLight(p);
 let eclipse=(1.-shadow.y)*smoothstep(35.,151.,depth);
 let slope=mix(1.,.827+.31*shadow.x,smoothstep(51.,290.,depth))*max(.284,distantLight);
 let reliefWeight=step(.47,i.ink.a);
 let carved=mix(1.,i.ink.r*1.159,reliefWeight);
 let occlusion=carved*(1.-.56*shade.r)*(1.-.51*shade.b)*(1.-.36*stone.hollow);
 let key=seeSun(i.world,normal)*mix(1.-.847*eclipse,i.ink.g,reliefWeight*smoothstep(52.,167.,depth))*(1.-.6*shade.g*smoothstep(17.,78.,depth));
 let wet=u.weather.x;
 let view=safeUnit(u.eye.xyz-i.world);
 let surface=mix(mat,mat*vec3f(.61,.572,.561),wet);
 var light=redIrradiance(i.world,n,normal,surface,occlusion,key)*slope*(1.-.51*shade.r)*carved*weatherShade;
 light+=wet*spec(n,view,u.sun.xyz,.267,vec3f(.034))*key*.48;
 light+=wet*pow(1.-sat(dot(view,n)),3.)*vec3f(.124,.279,.41)*(.35+.626*road);
 return vec4f(mesaAir(i.world,light),1.);
}

@fragment fn mesaPlants(i:Out)->@location(0) vec4f{
 let p=(i.world+u.art.xyz)/u.weather.w;
 let depth=length(u.eye.xyz-i.world)/u.weather.w;
 let normal=outward(i,safeUnit(u.eye.xyz-i.world),.225);
 let near=1.-smoothstep(26.,127.,depth);
 let faded=smoothstep(253.,471.,p.y);
 let sun=seeSun(i.world,normal);
 let shade=mesaLight(p);
 let visibility=sun*(1.-(1.-shade.y)*smoothstep(48.,159.,depth));
 let m=textureSample(mineral,repeatSampler,(i.local.xz+vec2f(.281,.487)*i.local.y)*.931);
 if(i.kind==59u){
  // Lettering on the shallow folded return is an opaque pigment layer.
  // The perforated channel below it and wood posts age differently.
  let label=textureSampleBias(badge,linearSampler,i.uv,-.42).rgb;
  let vein=textureSample(mineral,repeatSampler,vec2f(i.uv.x*6.77,i.uv.y*.493)).b;
  let ink=i.ink.a>.78&&i.ink.a<.87;
  let wood=i.ink.a<.32;
  let gnarl=.745+.411*vein+.182*m.r;
  let corrosion=.787+.293*m.b+.117*m.r;
  let sunburn=.942+.107*m.g-.089*smoothstep(.561,.72,m.r);
  let coat=select(i.ink.rgb*select(corrosion,gnarl,wood),label*sunburn,ink);
  let n=relief(p,normal,select(.0011*m.r,.017*vein,wood),.33*near);
  let dust=1.-smoothstep(.024,.37,i.local.y);
  let enamel=mix(pigment(coat),vec3f(.253,.129,.077),.69*dust);
  let base=redIrradiance(i.world,n,normal,enamel,.96,visibility);
  let halfway=safeUnit(u.sun.xyz+safeUnit(u.eye.xyz-i.world));
  let shine=pow(sat(dot(n,halfway)),54.)*visibility*select(.166,.018,wood||ink);
  let retrolight=select(.0,.279,ink);
  let fill=enamel*retrolight+vec3f(shine);
  return vec4f(mesaAir(i.world,base+fill),1.);
 }
 if(i.kind==58u){
  let stone=mesaRock(p,normal,depth,1.,0.);
  let c=pigment(i.ink.rgb*i.extra.rgb);
  let base=mix(stone.base*(.893+.656*c.r),c,.33-.273*faded);
  let dry=mix(base,base*vec3f(.614,.577,.562),u.weather.x);
  let hollow=sat(.853+.206*i.local.y-.225*stone.hollow);
  let lit=redIrradiance(i.world,stone.n,normal,dry,hollow,visibility);
  return vec4f(mesaAir(i.world,lit*hollow),1.);
 }
 var dye=i.ink.rgb*i.extra.rgb*(.864+.291*m.g);
 if(i.kind==41u){
  dye=mix(dye,dye*vec3f(.93,1.21,1.25),faded);
  let albedo=pigment(dye)*(1.-.44*u.weather.x);
  let lit=redIrradiance(i.world,normal,normal,albedo,.893,visibility);
  return vec4f(mesaAir(i.world,lit),1.);
 }
 var n=normal;
 var through=.058;
 var coverage=1.;
 if(isLeaf(i.kind,i.ink.a)){
  let spray=textureSample(needles,linearSampler,i.uv);
  coverage=smoothstep(.042+.123*near,.386+.484*near,spray.a);
  if(coverage<select(.348,.016,u.region.w>=1.5)){discard;}
  dye*=.587+.821*spray.g;
  n=safeUnit(n+vec3f(.0,.37,.0));
  through=.51;
 }else if(i.ink.a<.16){
  let fibers=textureSample(mineral,repeatSampler,vec2f(.832*i.local.x-.317*i.local.z,.146*i.local.y)*3.1);
  dye*=.714+.56*fibers.g+.11*m.r;
  n=relief(p,n,.02*fibers.g+.007*m.r,.37*near);
  through=.011;
 }else{
  through=.263;
 }
 let shelter=sat(.491+.58*i.local.y);
 let base=pigment(dye)*(1.-.166*u.weather.x);
 let softness=through*(.246+.754*sat(dot(-n,u.sun.xyz)));
 let light=redIrradiance(i.world,n,normal,base,shelter,visibility);
 let scatter=vec3f(1.726,1.48,.708)*softness*visibility;
 let leaves=light+base*(scatter+vec3f(.051,.079,.018));
 return vec4f(mesaAir(i.world,leaves*(.56+.44*shelter)),coverage);
}

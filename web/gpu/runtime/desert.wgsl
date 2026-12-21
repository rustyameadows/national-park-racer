// Shared dry-country sky, atmospheric layers and vegetation.
fn mesaSkyColor(d:vec3f)->vec3f{
 let height=max(.0,d.y);
 let toward=sat(dot(d,u.sun.xyz));
 let rim=mix(vec3f(.552,.685,.833),vec3f(1.14,.863,.698),toward*toward*toward);
 let cobalt=mix(vec3f(.049,.313,.716),vec3f(.011,.093,.349),smoothstep(.071,.74,height));
 var sky=mix(rim,cobalt,1.-exp(-height*select(7.39,10.7,u.site.x==15.)));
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
fn redIrradiance(world:vec3f,n:vec3f,face:vec3f,base:vec3f,ao:f32,visibility:f32)->vec3f{
 let up=.52+.48*sat(n.y);
 let sun=sat(dot(u.sun.xyz,n));
 let warm=vec3f(2.308,1.934,1.567);
 let key=mix(warm,vec3f(.44,.523,.56),u.track.y);
 let side=sat(.074+1.08*dot(face,u.sun.xyz));
 let beam=key*mix(sun,side,.1)*visibility;
 let skylight=select(vec3f(.235,.325,.512),vec3f(.188,.251,.386),u.site.x==15.);
 let sky=mix(skylight,vec3f(.532,.63,.681),u.track.y)*up;
 var ground=vec3f(.219,.077,.035);
 if(u.site.x==14.){ground=vec3f(.157,.116,.091);}
 if(u.site.x==15.){ground=vec3f(.294,.233,.156);}
 if(u.site.x==16.){ground=vec3f(.212,.151,.114);}
 let bounce=ground*(1.-.78*n.y);
 return (beam+(sky+bounce)*ao)*base;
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
 if(i.kind==59u||i.kind==58u){return builtObject(i,p,depth,normal,near,visibility,m,faded);}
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

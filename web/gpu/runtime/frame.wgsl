// Row-major transforms are kept as the game emitted them, including wheel travel.
struct ObjectPose { a:vec4f, b:vec4f, c:vec4f, ink:vec4f }
struct Kart { state:vec4f, a:vec4f, b:vec4f, c:vec4f }
struct Global {
 right:vec4f, up:vec4f, back:vec4f, eye:vec4f,
 track:vec4f, sun:vec4f, rect:vec4f, range:vec4f,
 sx:vec4f, sy:vec4f, sz:vec4f, fine:vec4f, coarse:vec4f, budget:vec4f,
 pulse:vec4f, spare:vec4f, riders:array<Kart,12>,
 site:vec4f, weather:vec4f, trail:vec4f, driver:vec4f,
 soil:vec4f, turf:vec4f, rock:vec4f, region:vec4f, art:vec4f, panorama:vec4f,
 bounce:vec4f, daylight:vec4f, support:array<vec4f,48>, coating:array<vec4f,12>, stop:array<vec4f,3>, apron:array<vec4f,8>, gates:array<vec4f,2>
}
@group(0) @binding(0) var<uniform> u:Global;
// Bounds match valley.js. Restrict the replacement to the region where
// the contact texture contains metre samples, including a soft overlap.
fn valleyPage()->bool {
 let a=u.region.xy;
 return u.site.x==0.&&abs(u.region.w)>.5&&a.x>=384.&&a.x<=1088.&&a.y>= -704.&&a.y<=192.&&(a.x<1088.||a.y<= -128.);
}
fn valleyOutline(p:vec2f)->f32{
 let lot=abs(p-vec2f(768.,-64.))-100.;
 let camp=abs(p-vec2f(833.,-344.))-vec2f(262.,202.);
 let spur=abs(p-vec2f(918.,-96.))-vec2f(65.,112.);
 let fin=abs(p-vec2f(749.,-560.))-vec2f(32.,36.);
 return min(min(max(lot.x,lot.y),max(fin.x,fin.y)),min(max(camp.x,camp.y),max(spur.x,spur.y)));
}
fn valleyGap(p:vec2f)->f32{
 let gap=valleyOutline(p);
 let d=abs(p-u.region.xy)-234.;
 return max(gap,max(d.x,d.y));
}
fn sat(x:f32)->f32 {return clamp(x,0.,1.);}
fn sq(x:f32)->f32 {return x*x;}
fn safeUnit(x:vec3f)->vec3f {return x*inverseSqrt(max(.000000000001,dot(x,x)));}
fn filmRay(uv:vec2f)->vec3f {
 let p=(uv*2.-1.)*vec2f(1.,-1.);
 return p.x/u.right.w*u.right.xyz+p.y/u.up.w*u.up.xyz-u.back.xyz;
}
fn toScreen(p:vec3f)->vec4f {
 let q=p-u.eye.xyz;
 if(u.driver.z>.5){return vec4f(dot(q,u.right.xyz)*u.right.w,dot(q,u.up.xyz)*u.up.w,1.+dot(q,u.back.xyz)/80.,1.);}
 return vec4f(dot(q,u.right.xyz)*u.right.w,dot(q,u.up.xyz)*u.up.w,u.back.w,-dot(q,u.back.xyz));
}
fn solar(p:vec3f,location:vec4f)->vec3f {
 let s=p-location.xyz;
 return vec3f(dot(s,u.sx.xyz)/location.w,dot(s,u.sy.xyz)/location.w,.5-dot(s,u.sz.xyz)/2400.);
}
fn hash(p:vec2f)->f32 {
 var h=fract(vec3f(p.xyx)*vec3f(.1031,.1030,.0973)); h+=dot(h,h.yzx+33.33);
 return fract((h.x+h.y)*h.z);
}
fn cloudNoise(p:vec2f)->f32 {
 let i=floor(p);let f=fract(p);let t=f*f*(3.-2.*f);
 return mix(mix(hash(i),hash(i+vec2f(1,0)),t.x),mix(hash(i+vec2f(0,1)),hash(i+1.),t.x),t.y);
}
fn nightFall(p:vec3f,l:vec3f)->vec3f{
 if(u.site.w<.5||u.site.y>.5){return l;}
 let cart=u.riders[u32(u.driver.y)];
 let origin=vec3f(cart.a.w,cart.b.w,cart.c.w);
 let radius=length(cart.a.xyz);
 let delta=(p-origin)/max(.01,radius);
 let forward=-safeUnit(vec3f(cart.a.z,cart.b.z,cart.c.z));
 let across=safeUnit(vec3f(cart.a.x,cart.b.x,cart.c.x));
 let up=safeUnit(vec3f(cart.a.y,cart.b.y,cart.c.y));
 let z=dot(delta,forward);
 let x=abs(dot(delta,across));
 let y=dot(delta,up)-.66;
 let aperture=max(1.,z);
 let cone=length(vec2f((x-.51)/(.51+.426*aperture),(y+.081*z)/(.65+.19*aperture)));
 let falloff=(1.-smoothstep(5.,29.,z))*smoothstep(.24,1.53,z);
 let lamp=falloff*(.51*(1.-smoothstep(.48,1.22,cone))+.44*exp(-1.47*cone*cone));
 let lantern=exp(-.154*dot(delta,delta))*select(.0,1.,cart.state.x>.5);
 let hue=vec3f(.106,.175,.353);
 let base=sqrt(max(vec3f(.0),l));
 return (.72*l+.31*base)*hue+lamp*vec3f(1.21,.979,.681)*(.74*l+.32*base)+lantern*(.628*l+.21*base)*vec3f(.86,.754,.714);
}
fn horizonColor(d:vec3f)->vec3f {
 let w=sat(dot(d,u.sun.xyz));
 // Desert skylight at grazing incidence. Preserve blue in the shade even at sunset.
 let air=mix(vec3f(.193,.196,.327),vec3f(.634,.383,.304),w*w*w*w*w*w*w);
 return mix(mix(air,vec3f(.32,.459,.514),u.track.y),vec3f(.037,.079,.17),u.site.w);
}
// Wawona coordinates in metres along the public road, height above
// the deck, and across the centreline. w is distance under cover.
fn bore(q:vec3f)->vec4f{
 let x=q.xz+vec2f(8992.4,-3002.);
 let t=dot(x,vec2f(.99760509,.06916708));
 let v=dot(x,vec2f(-.06916708,.99760509));
 return vec4f(t,q.y-201.53+t*.05-.00694*v,v,min(t,1288.18509-t));
}
fn fixture(b:vec4f)->f32{
 let interval=select(18.4026441,6.1342147,b.w<36.80529);
 return interval*(fract(b.x/interval)-.5);
}
fn haze(p:vec3f,l:vec3f)->vec3f {
 if(u.site.y>.5){return l;}
 if(u.site.x==2.&&u.region.w>.5){
  let b=bore((p+u.art.xyz)/u.weather.w);
  if(abs(b.z)<4.94&&b.w> -2.&&b.y<5.93&&b.y>-.8){
   let lamp=exp(-sq(fixture(b)*.248)-sq((b.z+.29)*.176));
   let tint=vec3f(.45,.431,.493)+vec3f(.941,.671,.321)*lamp;
   return mix(nightFall(p,l),l*tint+.012*vec3f(.41,.49,.82),smoothstep(-2.,7.,b.w));
  }
 }
 let v=p-u.eye.xyz;let d=length(v);
 let direction=v/max(.001,d);
 let s=u.weather.z;
 let marine=(s==9.||s==10.||s==11.);
 let moisture=select(.0,.005,marine)+u.weather.x*.001+u.weather.y*.0016;
 let mixAmount=u.track.y;
 let sharp=select(mix(.001075,.00682,mixAmount),.00031,u.site.x==2.||u.site.x==4.||u.site.x==10.);
 let f=1.-exp(-max(0.,d-5.)*(sharp+moisture));
 let y=sat(.36-direction.y*.59);
 let air=mix(horizonColor(direction),vec3f(.088,.192,.201),u.track.y*.762*(1.-u.site.w));
 let cool=smoothstep(14.,215.,d)*(1.-u.track.y);
 let transmitted=nightFall(p,l)*mix(vec3f(1.),vec3f(.871,.877,1.02),cool);
 return mix(transmitted,air,min(.91,f*(.63+.41*y+.03*u.track.y)));
}

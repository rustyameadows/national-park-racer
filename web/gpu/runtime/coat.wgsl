// Fibre guides are barycentric samples of the original rig. Each tuft inherits
// the part's rotation and its local baked visibility. Width is world-space.
struct Strand {
 @builtin(position) clip:vec4f,
 @location(0) p:vec3f,@location(1) n:vec3f,@location(2) dir:vec3f,
 @location(3) pigment:vec4f,@location(4) flags:vec3f
}
@vertex fn comb(@builtin(vertex_index) id:u32,@builtin(instance_index) i:u32,
 @location(0) at:vec4i,@location(1) axis:vec4f,@location(2) tint:vec4f)->Strand {
 let a=poses[at.w];
 let rot=transpose(mat3x3f(a.a.xyz,a.b.xyz,a.c.xyz));
 let root=vec3f(at.xyz)/16384.;
 let n=safeUnit(axis.xyz);
 let local=rot*root+vec3f(a.a.w,a.b.w,a.c.w);
 let nv=safeUnit(rot*n);
 let view=safeUnit(u.eye.xyz-local);
 let studio=u.site.y>.5;
 let species=u32(a.ink.x+.5);
 let wool=species==2u||species==9u;
 let plume=species==4u||species==11u;
 let sleek=species==3u||species==5u;
 let face=a.ink.w==-1.;
 let unit=length(a.a.xyz);
 let size=axis.w*1.91*unit;
 let iBits=(i^((i<<11u)|(i>>21u)))*0x9e3779b9u;
 let f=vec3f(f32(iBits&1023u),f32((iBits>>10u)&1023u),f32(iBits>>20u)*.25)/1024.;
 let tuft=root*select(64.,38.,wool);
 let waves=vec3f(sin(tuft.x+tuft.y*.634),cos(tuft.y+tuft.z),sin(tuft.z+tuft.x*.831));
 let sweep=smoothstep(-.24,.02,-root.z)*select(.0,1.,face);
 let flare=clamp(root.x*5.,-1.,1.);
 let roll=select(.047,.307,wool);
 var part=vec3f(.21*root.x,-.868,.54+.484*root.z);
 if(face){
  // The part runs up from the bridge, over the crown and on to the
  // nape. Below the cheekbone, comb the short coat towards the ear.
  let brow=smoothstep(-.095,.159,root.y);
  part=vec3f(flare*(.584+.213*sweep),mix(-.663,.53,brow),.719);
  if(plume){part=vec3f(flare*.197,-.24+.219*waves.x,1.);}
  if(wool){part=vec3f(flare*.453,-.9+.293*brow,.432);}
 }
 let scatter=.161*waves+vec3f(.392,.277,.476)*(f-.5);
 var strand=part+scatter+roll*waves.yzx;
 let wind=sat(abs(a.ink.z)/46.);
 let breeze=.039*sin(15.*u.track.x+dot(root,vec3f(9.,4.,3.)))+.217*wind;
 let slot=u32(a.ink.y+.5);
 let car=u.riders[slot];
 let drag=safeUnit(vec3f(car.a.z,car.b.z,car.c.z));
 let release=select(.339,.204,sleek||plume)+.19*f.y;
 let flow=safeUnit(rot*(strand-n*dot(strand,n)+n*release)+drag*breeze);
 let edge=1.-abs(dot(nv,view));
 let lengthScale=select(select(1.09,.83,sleek),1.36,wool);
 let len=(.012+.014*f.x)*size*mix(1.,.768,u.weather.x)*lengthScale;
 let fuse=safeUnit(cross(nv,flow));
 // A bent, tapering ribbon takes the same nine vertices as the three
 // straight triangles formerly drawn in a close-up. Across the track,
 // use one tapered triangle per sample, with the same root and tip.
 var t=select(0.,1.,id==2u);
 var signX=select(-1.,1.,id==1u);
 if(studio){
  let knot=array<u32,9>(0,1,2,1,3,2,2,3,4)[id];
  t=select(.477*f32(knot>>1u),1.,knot==4u);
  signX=select(-1.,1.,(knot&1u)!=0u);
 }
 let curl=select(.031,.139,wool);
 let bend=nv*(.119+.09*f.y)+fuse*(curl*(waves.x+.641*waves.y+.533*(f.z-.5)));
 let tangent=safeUnit(flow+4.*(1.-2.*t)*bend);
 let side=safeUnit(cross(tangent,view));
 let rootWidth=select(.00116,.00104,studio)*size*(1.02+.392*(f.y-.5));
 let width=max(.000487,rootWidth)*(1.-t*(.559+.441*t));
 let sweepBack=flow*t+4.*t*(1.-t)*bend;
 let pos=local+side*width*signX+len*sweepBack-nv*(.0021-.0017*t)*size;
 var o:Strand;
 o.p=pos;o.n=safeUnit(nv+.11*t*(tangent-nv)+.066*waves.z*rot[0]);
 o.dir=tangent;
 o.clip=toScreen(pos);o.flags=vec3f(t,edge,.271*waves.z+.74*f.z+.13);
 if(dot(view,nv)<-.23){o.clip=vec4f(.0,.0,-1.,1.);}
 o.pigment=tint;
 return o;
}
@fragment fn hair(i:Strand)->@location(0) vec4f {
 let p=i.p;let n=normalize(i.n);let rootLight=i.pigment.a;
 let coatColor=pigment(i.pigment.rgb);
 let v=normalize(u.eye.xyz-p);let l=u.sun.xyz;let wet=u.track.y;
 let visible=seeSun(p+n*.006,n)*mix(1.,u.daylight.y,u.daylight.z);let edge=i.flags.y;let tip=i.flags.x;
 let h=normalize(v+l);let tangent=i.dir+n*.111;
 let axial=dot(h,normalize(tangent));
 let sheen=pow(sat(1.-axial*axial),8.);
 let back=pow(sat(dot(l,-v)),4.);
 let exposed=sat(dot(n,l)*.813+.238);
 let overhead=sat(.32+.69*n.y);
 let sky=mix(vec3f(.314,.391,.642),vec3f(.518,.751,.875),wet);
 let sun=mix(vec3f(2.52,1.83,.963),vec3f(.461,.586,.532),wet);
 let fill=vec3f(.367,.243,.153)*(1.-.5*wet);
 let soft=sat(dot(n,normalize(v+vec3f(-.34,.28,.29))));
 let local=fill*.53+u.bounce.xyz*1.14;
 let key=sky*(.21+overhead)*mix(1.,.21+.79*u.bounce.w,u.daylight.z)
    +mix(fill,local,u.daylight.z)+sun*visible*exposed;
 let body=coatColor*(key+soft*.51+.147)+pow(coatColor,vec3f(.575))*(.072+.163*overhead);
 let brightness=.766+.384*i.flags.z+.171*tip;
 let scatter=mix(vec3f(.818,.877,1.),vec3f(1.,.741,.448),visible*(1.-wet));
 let rim=visible*(.073*exposed+.087*back)*sheen+.307*edge*edge*(.13+.32*overhead+.31*visible+back*visible);
 let glint=.006+.009*overhead+.009*soft+.024*sheen*soft;
 let col=(body*brightness+scatter*(glint+rim)*(.558+.481*tip+sqrt(coatColor)))*(.629+.397*rootLight);
 return vec4f(haze(p,col),1.);
}

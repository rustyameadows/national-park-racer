// Fibre guides are barycentric samples of the original rig. Each tuft inherits
// the part's rotation and its local baked visibility. Width is world-space.
struct Strand {
 @builtin(position) clip:vec4f,
 @location(0) p:vec3f,@location(1) n:vec3f,@location(2) dir:vec3f,
 @location(3) pigment:vec4f,@location(4) flags:vec3f
}
@vertex fn comb(@builtin(vertex_index) id:u32,@builtin(instance_index) i:u32,
 @location(0) at:vec4i,@location(1) axis:vec4f,@location(2) tint:vec4f)->Strand {
 let group=i;
 let j=f32(id/3u);
 let seq=id%3u;
 let tip=select(.0,1.,seq==2u);
 let left=f32(seq)*2.-1.;
 let a=poses[at.w];
 let rot=transpose(mat3x3f(a.a.xyz,a.b.xyz,a.c.xyz));
 let root=vec3f(at.xyz)/16384.;
 let n=safeUnit(axis.xyz);
 let local=rot*root+vec3f(a.a.w,a.b.w,a.c.w);
 let nv=safeUnit(rot*n);
 let view=safeUnit(u.eye.xyz-local);
 let f=fract(vec3f(f32(group)*.6180339,f32(group)*.3267391,f32(group)*.787777)+j*vec3f(.233,.594,.671));
 let unit=length(a.a.xyz);
 let size=axis.w*1.91*unit;
 let branch=vec3f(.47*root.x,-.82,.48+.42*root.z);
 let direction=branch+vec3f(.119*sin(38.*root.y+root.z*14.),.174*cos(47.*root.x),.17*sin(39.*root.y+31.*root.x))+.272*(f-.5);
 let breeze=.044*sin(15.*u.track.x+dot(root,vec3f(9.,4.,3.)))+.104*sat(u.pulse.x/49.);
 var flow=normalize(rot*(direction-n*dot(direction,n)+n*(.49+.23*f.y))+vec3f(.0,breeze*.07,breeze));
 let edge=1.-abs(dot(nv,view));
 let len=(.011+.013*f.x)*size*mix(1.,.77,u.weather.x);
 let side=safeUnit(cross(flow,view));
 let w=max(.00051,.000967*size)*(1.+.45*(f.y-.5));
 let amp=select(1.183,1.,u.pulse.w>.5);
 let scatter=(.0032*(f.y-.5)*side+.0024*(f.x-.5)*flow)*unit;
 let pos=local+scatter+side*w*left*(1.-tip)*amp+len*flow*tip-nv*(.0032-tip*.0026)*size;
 var o:Strand;
 o.p=pos;o.n=nv;o.dir=flow;
 o.clip=toScreen(pos);o.flags=vec3f(tip,edge,f.z);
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
 let brightness=.767+.316*i.flags.z+.149*tip;
 let scatter=mix(vec3f(.818,.877,1.),vec3f(1.,.741,.448),visible*(1.-wet));
 let rim=visible*(.073*exposed+.087*back)*sheen+.307*edge*edge*(.13+.32*overhead+.31*visible+back*visible);
 let glint=.018+.011*overhead+.012*soft;
 let col=(body*brightness+scatter*(glint+rim)*(.593+.463*tip+sqrt(coatColor)))*(.629+.397*rootLight);
 return vec4f(haze(p,col),1.);
}

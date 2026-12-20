// Expand a sparse table of surface assignments into the same 16-byte
// instanced buffer consumed by coat.wgsl. This dispatch runs once per
// new rig and device. No readback and no simulation-thread sampling.
struct Point {
 p:vec3f, normal:u32, color:u32, uv0:u32, uv1:u32, kindAndPose:u32
}
@group(0) @binding(0) var<storage,read> vertices:array<Point>;
@group(0) @binding(1) var<storage,read> faces:array<u32>;
@group(0) @binding(2) var<storage,read> runs:array<u32>;
@group(0) @binding(3) var<storage,read_write> coat:array<vec4u>;

fn scramble(v:u32)->u32{
 let a=(v^(v>>16u))*0x7feb352du;
 let b=(a^(a>>15u))*0x846ca68bu;
 return b^(b>>16u);
}
fn rootLength(p:vec3f,pose:u32,seed:u32)->f32{
 let driver=runs[2];
 var amount=.72;
 if(pose==runs[1]){
  let front=saturate((-p.z-.209)*7.3);
  let near=saturate((.361-abs(p.x))*11.);
  amount=1.-.683*front*near;
  if(driver==2u||driver==9u){amount+=.441*saturate((-p.y-.141)*9.)*front*near;}
  if(driver==1u||driver==6u||driver==7u||driver==10u){
   amount*=1.+.56*saturate((abs(p.x)-.27)*5.);
  }
  if(driver==2u||driver==9u){
   amount*=1.+.15*cos(61.*p.z+23.*p.x)*sin(108.*p.y);
  }
 }
 let jitter=f32(scramble(seed^0xaa264c11u)>>8u)/16777216.;
 return amount*(f32(runs[4])*.000001)*(.53+.73*jitter);
}

@compute @workgroup_size(64)
fn grow(@builtin(global_invocation_id) id:vec3u){
 if(id.x>=runs[0]){return;}
 // A coprime stride spreads a partial draw over every eligible body part.
 let k=(id.x*runs[3])%runs[0];
 var low=2u;var high=arrayLength(&runs)/3u;
 while(low+1u<high){
  let j=(low+high)>>1u;
  if(runs[3u*j]>k){high=j;}else{low=j;}
 }
 let offset=3u*low;
 let triangle=runs[offset+1u];
 let seed=runs[offset+2u]+k-runs[offset];
 let bits=scramble(seed);
 var q=(vec2f(vec2u(bits&65535u,bits>>16u))+.5)/65536.;
 if(q.x+q.y>1.){q=1.-q;}
 let t=1.-(q.x+q.y);
 let a=vertices[faces[triangle]];
 let b=vertices[faces[triangle+1u]];
 let c=vertices[faces[triangle+2u]];
 let pos=a.p*q.x+b.p*q.y+c.p*t;
 let normal=unpack4x8snorm(a.normal).xyz*q.x+unpack4x8snorm(b.normal).xyz*q.y+unpack4x8snorm(c.normal).xyz*t;
 let tint=unpack4x8unorm(a.color)*q.x+unpack4x8unorm(b.color)*q.y+unpack4x8unorm(c.color)*t;
 let pose=a.kindAndPose>>16u;
 let lengthByte=floor(67.*rootLength(pos,pose,seed))/127.;
 let coord=vec3u(vec3i(round(pos*16384.)))&vec3u(65535u);
 let axis=normal*inverseSqrt(max(.000001,dot(normal,normal)));
 coat[id.x]=vec4u(coord.x|(coord.y<<16u),coord.z|(pose<<16u),
   pack4x8snorm(vec4f(axis,lengthByte)),pack4x8unorm(tint));
}

// A much smaller changing layer for cheeks and fingers. Its barycentric
// samples use the same weights and deltas as the production vertex pass.
// The schedule is shared with the near-coat draw. No CPU readback.
struct Motion { pos:vec4f, normal:vec4f }
@group(0) @binding(4) var<storage,read> shapeData:array<Motion>;
@group(0) @binding(5) var<storage,read> amounts:array<f32>;

struct Bent {p:vec3f,n:vec3f}
fn skin(v:Point)->Bent{
 let offset=u32(bitcast<f32>(v.uv0));
 let packed=u32(bitcast<f32>(v.uv1));
 let slot=packed/16u;
 var p=v.p;
 var n=unpack4x8snorm(v.normal).xyz;
 for(var j=0u;j<packed%16u;j++){
  let w=amounts[slot+j];
  if(w>.00001){
   let delta=shapeData[offset+j];
   p+=delta.pos.xyz*w;
   n+=delta.normal.xyz*w;
  }
 }
 return Bent(p,n);
}
@compute @workgroup_size(64)
fn follow(@builtin(global_invocation_id) id:vec3u){
 let j=id.x;
 if(j>=arrayLength(&coat)){return;}
 let triangle=runs[2u*j];
 let info=runs[2u*j+1u];
 let bits=scramble(info&0xffffffu);
 var q=(vec2f(vec2u(bits&65535u,bits>>16u))+.5)/65536.;
 if(q.x+q.y>1.){q=1.-q;}
 let t=1.-(q.x+q.y);
 let a=vertices[faces[triangle]];
 let b=vertices[faces[triangle+1u]];
 let c=vertices[faces[triangle+2u]];
 let A=skin(a);
 let B=skin(b);
 let C=skin(c);
 let p=A.p*q.x+B.p*q.y+C.p*t;
 let n=A.n*q.x+B.n*q.y+C.n*t;
 let tint=unpack4x8unorm(a.color)*q.x+unpack4x8unorm(b.color)*q.y+unpack4x8unorm(c.color)*t;
 let coord=vec3u(vec3i(round(p*16384.)))&vec3u(65535u);
 let axis=n*inverseSqrt(max(.000001,dot(n,n)));
 coat[j]=vec4u(coord.x|(coord.y<<16u),coord.z|(a.kindAndPose&0xffff0000u),
   pack4x8snorm(vec4f(axis,f32(info>>24u)/127.)),pack4x8unorm(tint));
}

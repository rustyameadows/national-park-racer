export async function get(path) {
 const r=await fetch(new URL(path,import.meta.url));if(!r.ok)throw Error('Not available '+path);return r;
}
export async function gz(path) {
 const r=await get(path);
 if(!r.headers.get('Content-Encoding'))return new Uint8Array(await new Response(r.body.pipeThrough(new DecompressionStream('gzip'))).arrayBuffer());
 return new Uint8Array(await r.arrayBuffer());
}
// Reuse the same bounded, content-verified loader as the Godot packages.
let sectors;
export function provider(read){sectors=read}
export async function loadBlock(d,params,flags,name,into) {
 let buffer=flags?d.createBuffer({label:name,size:params.size,usage:flags,mappedAtCreation:true}):null;
 const full=into?null:buffer?new Uint8Array(buffer.getMappedRange()):new Uint8Array(params.size);
 let index=0;
 const worker=async()=>{
  while(index<params.chunks.length){
   let [url,off,n,w,size,digest]=params.chunks[index++];
   const bytes=await sectors([new URL(url,import.meta.url).href,size,digest]);
   const data=new Uint8Array(await new Response(new Blob([bytes]).stream().pipeThrough(new DecompressionStream("gzip"))).arrayBuffer());
   // Optional late uploads write a single decoded slice into a bound buffer.
   // The next slice can start without retaining the full unpacked exposure map.
   const dest=off,out=full||new Uint8Array(w*n);
   if(into)off=0;
   if(!w)out.set(data,off);
   else{
    if(data.length!==w*n)throw Error('Unexpected block size '+url);
    if(w<320){
     for(let i=0;i<w;i++){
      for(let j=0,jj=i*n,ptr=i+off;j<n;j++,ptr+=w)out[ptr]=data[jj+j];
     }
    }else{
     for(let j=0;j<n;j++){
      for(let i=0,ptr=j*w+off;i<w;i++,ptr++)out[ptr]=data[i*n+j];
     }
    }
   }
   if(into)d.queue.writeBuffer(into,dest,out);
  }
 };
 try{await Promise.all([worker(),worker(),worker()])}
 catch(error){buffer?.destroy();throw error}
 if(buffer){buffer.unmap();return buffer}
 return into||full;
}
export async function shader(d,name,code) {
 const module=d.createShaderModule({label:name,code});
 const res=await module.getCompilationInfo();
 let problem=res.messages.filter(m=>m.type==='error').map(m=>name+' L'+m.lineNum+':'+m.linePos+' '+m.message+' | '+code.split('\n')[m.lineNum-1]);
 if(problem.length)throw Error(problem.join('\n'));
 return module
}
export function bind(d,pipe,resources,index=0,layout=null) {
 return d.createBindGroup({layout:layout||pipe.getBindGroupLayout(index),entries:resources.map((x,binding)=>({binding,resource:x instanceof GPUBuffer? {buffer:x}:x instanceof GPUTexture?x.createView():x}))})
}
export const triangle='@vertex fn screen(@builtin(vertex_index) i:u32)->@builtin(position) vec4f {var u=array(vec2f(-1,-1),vec2f(3,-1),vec2f(-1,3));return vec4f(u[i],0.,1.);}';
export function target(d,w,h,format='rgba16float',sampleCount=1,label='target'){
 return d.createTexture({size:[w,h,1],format,label,sampleCount,usage:GPUTextureUsage.RENDER_ATTACHMENT|GPUTextureUsage.TEXTURE_BINDING})
}
export function flatPass(encoder,pipe,group,dest,clear=false){
 let pass=encoder.beginRenderPass({colorAttachments:[{view:dest,loadOp:clear?'clear':'load',storeOp:'store'}]});
 pass.setPipeline(pipe);pass.setBindGroup(0,group);pass.draw(3);pass.end()
}
export function textures(d) {
 let mipMapPipeline;
 const filter=d.createSampler({minFilter:'linear',magFilter:'linear',mipmapFilter:'linear'});
 return async (name,input,w=0,h=0,srgb=false)=>{
  const f=srgb?'rgba8unorm-srgb':'rgba8unorm';
  const relief=input instanceof GPUTexture;
  const bitmap=input instanceof ImageBitmap||typeof input==='string'&&input.endsWith('.png');
  let source=input instanceof ImageBitmap?input:bitmap?await createImageBitmap(await (await get(input)).blob(),{colorSpaceConversion:'none',premultiplyAlpha:'none'}):typeof input==='string'?await gz(input):await input;
  if(bitmap){w=source.width;h=source.height}
  const mips=Math.floor(Math.log2(Math.max(w,h)))+1;
  const tex=d.createTexture({label:name,size:[w,h,1],format:f,mipLevelCount:mips,usage:GPUTextureUsage.TEXTURE_BINDING|GPUTextureUsage.COPY_DST|GPUTextureUsage.RENDER_ATTACHMENT});
  if(relief){
   // Surface gradient in the material frame. Prefilter each channel once so
   // the shadows on the aggregate survive oblique views with no 2x2 stair step.
   const module=await shader(d,'Surface gradients',triangle+`
    @group(0) @binding(0) var src:texture_2d<f32>;
    fn height(pixel:vec2i)->vec2f{
     return textureLoad(src,pixel&vec2i(1023),0).rb;
    }
    @fragment fn slope(@builtin(position) pixel:vec4f)->@location(0) vec4f{
     let p=vec2i(pixel.xy);
     var accum=vec4f(0.);
     for(var z=-2;z<=2;z++){
      for(var x=-2;x<=2;x++){
       let v=vec2f(f32(x),f32(z));let r=height(p+vec2i(x,z));
       accum+=vec4f(v*r.x,v*r.y)*exp(-dot(v,v)*.43);
      }
     }
     return clamp(.501961+accum*.642,vec4f(0.),vec4f(1.));
    }`);
   const pipe=d.createRenderPipeline({layout:'auto',vertex:{module,entryPoint:'screen'},fragment:{module,entryPoint:'slope',targets:[{format:f}]}});
   const cmd=d.createCommandEncoder();
   flatPass(cmd,pipe,bind(d,pipe,[input]),tex.createView({baseMipLevel:0,mipLevelCount:1}),true);
   d.queue.submit([cmd.finish()]);
  }else if(bitmap){
   d.queue.copyExternalImageToTexture({source},{texture:tex},[w,h]);source.close();
  }else d.queue.writeTexture({texture:tex},source,{bytesPerRow:w*4},[w,h]);
  if(!mipMapPipeline)mipMapPipeline=new Map();
  if(!mipMapPipeline.has(f)){
   const module=d.createShaderModule({code:triangle+'@group(0) @binding(0)var tex:texture_2d<f32>;@group(0) @binding(1)var s:sampler;@fragment fn pixel(@builtin(position)p:vec4f)->@location(0) vec4f { return textureSampleLevel(tex,s, p.xy*2./vec2f(textureDimensions(tex)),0.);}'});
   mipMapPipeline.set(f,d.createRenderPipeline({layout:'auto',vertex:{module,entryPoint:'screen'},fragment:{module,entryPoint:'pixel',targets:[{format:f}]}}))
  }
  const pipe=mipMapPipeline.get(f), cmd=d.createCommandEncoder();
  let prev=tex.createView({baseMipLevel:0,mipLevelCount:1});
  for(let i=1;i<mips;i++){
   let next=tex.createView({baseMipLevel:i,mipLevelCount:1});
   flatPass(cmd,pipe,bind(d,pipe,[prev,filter]),next,true);prev=next;
  }
  d.queue.submit([cmd.finish()]);
  return tex;
 }
}
export const dot=(a,b)=>a[0]*b[0]+a[1]*b[1]+a[2]*b[2];
export const minus=(a,b)=>[a[0]-b[0],a[1]-b[1],a[2]-b[2]];
export const add=(a,b,t=1)=>[a[0]+b[0]*t,a[1]+b[1]*t,a[2]+b[2]*t];
export const norm=a=>{let l=Math.hypot(...a)||1;return a.map(v=>v/l)};
export const cross=(a,b)=>[a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]];
export const origin=(t,j=0)=>[t[j+3],t[j+7],t[j+11]];
export const column=(t,i)=>[t[i],t[i+4],t[i+8]];
export const point=(m,p)=>[0,4,8].map(i=>m[i+3]+m[i]*p[0]+m[i+1]*p[1]+m[i+2]*p[2]);
export function eye(frame,view) {
 if(view===0)return [column(frame,16),column(frame,17),column(frame,18),origin(frame,16),frame[1]];
 const [p,t,fov]=[null,[[2.55,1.25,-3.44],[0,.99,0],39],[[1.75,.62,1.72],[.43,.59,.57],36],[[1.02,1.54,-1.79],[0,1.29,-.12],28],[[-2.95,2.87,4.15],[0,1.24,-2.72],41],[[-5.4,3.75,-8.2],[0,1.1,0],44],[[1.82,.53,1.8],[.54,.304,.63],33],[[-1.23,1.66,2.29],[-.13,.976,.75],35],[[1.19,1.665,-2.41],[0,1.455,-0.079],35],[[-1.27,1.31,4.55],[0.033,0.968,-0.42],39],[[1.8,6.4,5.64],[-0.63,1.58,-7.85],43],[[0.81,1.53,-1.91],[7.5,3.05,-6.01],46],[[-0.81,1.53,-1.91],[-7.5,3.05,-6.01],46],[[-1.18,1.206,-2.866],[0.08,0.526,-0.816],31.5],[[0.05,1.46,3.07],[0,1.087,0.575],35],[[0,1.354,-5.96],[0,1,0],26]][view];
 const m=frame.subarray(32,44),at=point(m,p),focus=point(m,t),z=norm(minus(at,focus)),x=norm(cross([0,1,0],z)),y=cross(z,x);
 return [x,y,z,at,fov];
}
export function planes(camera,aspect){
 const [right,up,back,o,fov]=camera,sy=Math.tan(fov*Math.PI/360),sx=sy*aspect;
 return [[...back,-dot(back,o)+.086],...[[right,sx],[up,sy]].flatMap(([v,ratio])=>[1,-1].map(flip=>{
  const n=norm(add(back.map(a=>a*ratio),v,flip));return [...n,-dot(n,o)]
 }))];
}
export function inside(planes,x,y,z,a,b,c){
 for(let i=0;i<planes.length;i++){
  let p=planes[i];
  if(x*p[0]+y*p[1]+z*p[2]+p[3]>Math.abs(p[0])*a+Math.abs(p[1])*b+Math.abs(p[2])*c)return false
 }
 return true;
}

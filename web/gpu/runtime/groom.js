import {get,shader,bind} from './io.js';

// One pipeline per GPU device, even when two players share a full race.
const devices=new WeakMap();
export function groomPipeline(d){
 if(!devices.has(d)){
  const pipeline=get('groom.wgsl').then(r=>r.text())
   .then(code=>shader(d,'Coat roots',code))
   .then(async module=>{
    const build=entryPoint=>d.createComputePipelineAsync({label:'Coat '+entryPoint,layout:'auto',compute:{module,entryPoint}});
    const [grow,follow]=await Promise.all([build('grow'),build('follow')]);
    return {grow,follow};
   })
   .catch(error=>{devices.delete(d);throw error});
  devices.set(d,pipeline);
 }
 return devices.get(d);
}
export function expand(d,pipeline,info,vb,ib,roots){
 const coat=d.createBuffer({label:info.name+' coat',size:16*info.guides,
  usage:GPUBufferUsage.STORAGE|GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_SRC});
 try{
  const encoder=d.createCommandEncoder({label:info.name+' groom'});
  const pass=encoder.beginComputePass();
  pass.setPipeline(pipeline);
  pass.setBindGroup(0,bind(d,pipeline,[vb,ib,roots,coat]));
  pass.dispatchWorkgroups(Math.ceil(info.guides/64));pass.end();
  d.queue.submit([encoder.finish()]);
  return coat;
 }catch(e){coat.destroy();throw e}
 finally{roots.destroy()}
}

// Each view has its own weight buffer. The colour pass consumes the
// computed roots before a second view is allowed to update them.
export function fineCoat(d,pipeline,info,vb,ib,morph,nap){
 const groups=new WeakMap();
 const roots=d.createBuffer({label:info.name+' moving fibres',size:16*info.moving,
  usage:GPUBufferUsage.STORAGE|GPUBufferUsage.VERTEX|GPUBufferUsage.COPY_SRC});
 return {roots,update(pass,weights,count){
  if(!groups.has(weights))groups.set(weights,bind(d,pipeline,[vb,ib,nap,roots,morph,weights]));
  pass.setPipeline(pipeline);
  pass.setBindGroup(0,groups.get(weights));
  pass.dispatchWorkgroups(Math.ceil(count/64));
 }};
}

import {get,shader,bind} from './io.js';

// One pipeline per GPU device, even when two players share a full race.
const devices=new WeakMap();
export function groomPipeline(d){
 if(!devices.has(d)){
  const pipeline=get('groom.wgsl').then(r=>r.text())
   .then(code=>shader(d,'Coat roots',code))
   .then(module=>d.createComputePipelineAsync({label:'Coat roots',layout:'auto',compute:{module,entryPoint:'grow'}}))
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

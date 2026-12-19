// One in-flight mesh per visit. The input to a build is immutable, so a
// restarted worker can reconstruct the same patch without reloading the
// park or touching the simulation. Only changed blocks cross on normal frames.
export class BuildQueue {
 constructor(seed){
  this.seed=seed;
  this.resident=new Set();
  this.restarts=0;this.serial=0;
  this.open();
 }
 open(){
  const w=this.thread=new Worker(new URL('./contours.js',import.meta.url),{type:'module',name:'PARKBOUND terrain'});
  w.onmessage=({data})=>{
   if(this.thread!==w)return;
   if(data.error&&data.id===undefined){this.lost(data.error);return}
   if(!this.job||data.id!==this.job.id)return;
   if(data.error){this.lost(data.error);return}
   this.finish(null,data);
  };
  w.onerror=e=>{
   if(this.thread!==w)return;
   e.preventDefault();
   this.lost(e.message||'Terrain worker failed');
  };
  w.onmessageerror=()=>{if(this.thread===w)this.lost('Unreadable terrain packet')};
  w.postMessage(this.seed);
  if(this.plots)w.postMessage(this.plots);
  if(this.edge)w.postMessage({action:'art',edge:this.edge});
 }
 nursery(data){
  if(this.closed)return;
  this.plots={action:'nursery',data};
  this.thread?.postMessage(this.plots);
 }
 rim(edge){
  if(this.closed)return;
  this.edge=edge;
  this.thread?.postMessage({action:'art',edge});
 }
 finish(error,data){
  const task=this.job;
  if(!task)return;
  clearTimeout(task.timer);
  this.job=null;
  if(error)task.reject(error);
  else task.resolve(data);
 }
 discard(){
  this.thread?.terminate();
  this.thread=null;
  this.resident.clear();
 }
 stop(){
  this.closed=true;
  this.discard();
  this.seed=this.edge=this.plots=null;
  this.finish(Error('Terrain worker stopped'));
 }
 lost(why){
  this.discard();
  const task=this.job;
  if(!task||this.closed)return;
  // One retry per patch. A persistent problem goes through the normal
  // streaming backoff, with the previous complete patch still on screen.
  if(task.retry){this.finish(Error(why));return}
  task.retry=true;
  this.restarts++;
  this.send(task);
 }
 send(task){
  clearTimeout(task.timer);
  try{
   if(!this.thread)this.open();
   const {x,z,id,inputs,longRoad}=task;
   const keep=[...inputs.keys()];
   const pages=[];
   for(const [k,bytes] of inputs)if(!this.resident.has(k))pages.push([k,bytes]);
   this.thread.postMessage({action:'build',x,z,id,keep,pages,longRoad});
   this.resident=new Set(keep);
   const check=()=>{
    if(task!==this.job)return;
    if(document.hidden)task.timer=setTimeout(check,4500);
    else this.lost('The park terrain worker stopped responding.');
   };
   task.timer=setTimeout(check,6500);
  }catch(error){this.discard();this.finish(error)}
 }
 build(x,z,inputs,longRoad){
  if(this.closed)return Promise.reject(Error('Terrain worker stopped'));
  // An atlas jump can supersede a routine background rebuild. The old
  // answer must never land the driver or replace the new contact surface.
  if(this.job)this.finish(null,null);
  return new Promise((resolve,reject)=>{
   this.job={id:++this.serial,x,z,inputs,longRoad,resolve,reject};
   this.send(this.job);
  });
 }
}

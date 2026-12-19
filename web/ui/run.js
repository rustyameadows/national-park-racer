// The browser receives only shared code, the selected route and its scenery.
// Immutable content addresses allow a later visit to reuse unchanged sectors.
const packParts=id=>PACKS[id][3]||[PACKS[id]];
// Keep the queue bounded even when an aerial view reveals new sectors.
const available=[],busyLimit=6;
let active=0;
async function network(job){
 if(active>=busyLimit)await new Promise(r=>available.push(r));
 else active++;
 try{return await job()}finally{if(available.length)available.shift()();else active--}
}
async function chunk(spec,store,progress=()=>{}){
 const [path,size,hash]=spec;
 return network(async()=>{
  let loaded=0;
  for(let attempt=0;attempt<3;attempt++){
   const cached=attempt===0&&await store?.match(path).catch(()=>null);
   // A connected client can stop receiving bytes without disconnecting.
   // Watch inactivity, not total download time. Slow but live transfers
   // should keep progressing even on the larger animation bundles.
   const abort=new AbortController();let timer;
   const watch=()=>{clearTimeout(timer);timer=setTimeout(()=>abort.abort(),10400)};
   try{
    if(!cached)watch();
    const response=cached||await fetch(path,{signal:abort.signal,cache:attempt?'reload':'default'});
    if(!response.ok||!response.body)throw Error('missing');
    const reader=response.body.getReader(),payload=new Uint8Array(size);let pos=0;
    while(true){
     const {done,value}=await reader.read();
     if(done)break;
     if(!cached)watch();
     if(pos+value.byteLength>size){await reader.cancel();throw Error('overflow')}
     payload.set(value,pos);pos+=value.byteLength;
     if(pos>loaded){progress(pos-loaded);loaded=pos}
    }
    clearTimeout(timer);
    const digest=new Uint8Array(await crypto.subtle.digest('SHA-256',payload));
    if(pos!==size||Array.from(digest,v=>v.toString(16).padStart(2,'0')).join('')!==hash)throw Error('integrity');
    if(!cached)await store?.put(path,new Response(payload)).catch(()=>{});
    return payload;
   }catch(e){
    if(cached)await store?.delete(path).catch(()=>{});
    if(attempt===2)throw Error('Unable to load '+path);
    if(!cached)await new Promise(r=>setTimeout(r,350*(attempt+1)));
   }finally{clearTimeout(timer)}
  }
 });
}
const parkFiles=(tag,racing)=>['wasm','pck','caravan',tag,tag+(racing?'race':'visit'),tag+(racing?'road':'walk'),...(racing?['track']:[]),...(['BRCA','YOSE','MORA','LAVO','ROMO'].includes(tag)?['summit']:[])];
async function runPark(options,draw) {
 const canvas=document.getElementById('canvas');
 const keys=options.studio?['wasm','pck','caravan']:parkFiles(options.code,!options.explore);
 const grid=options.studio?null:options.code+(options.explore?'walk':'road');
 const gameFiles=keys.filter(k=>k!==grid);
 let total=keys.reduce((a,k)=>a+PACKS[k][1],0);
 let bytes=0;
 const store=await window.caches?.open('parkbound-sectors-1').catch(()=>null);
 const tick=()=>draw(Math.min(.94,.94*bytes/total),bytes,total);
 async function fetchPack(id,details=false) {
  const parts=await Promise.all(packParts(id).map(part=>chunk(part,store,n=>{if(!details){bytes+=n;tick()}})));
  if(id==='wasm'||id==='pck'){
   const decoded=new Response(new Blob(parts).stream().pipeThrough(new DecompressionStream('gzip')));
   return id==='wasm'?decoded:decoded.arrayBuffer();
  }
  if(parts.length===1)return parts[0].buffer;
  const result=new Uint8Array(PACKS[id][1]);let offset=0;
  for(const part of parts){result.set(part,offset);offset+=part.byteLength}
  return result.buffer;
 }
 const terrain=parkTerrain();
 window.parkBlock=id=>terrain.take(id);
 const zones=new Map();
 window.parkZone=i=>{
  if(!options.explore||!Number.isInteger(i)||i<0||i>=16)return null;
  if(!zones.has(i)){
   zones.set(i,null);
   fetchPack(options.code+"z"+i,true)
    .then(buffer=>terrain.unpack(buffer)).then(stub=>zones.set(i,stub))
    .catch(()=>setTimeout(()=>zones.delete(i),30000));
  }
  return zones.get(i);
 };
 const requested=new URLSearchParams(location.search).get('renderer');
 const startGPU=async()=>{
  if(requested==='gl'||!navigator.gpu||!window.isSecureContext)return null;
  try{
   const renderer=await import('./gpu/index.js');
   return await renderer.open(options,canvas,(part,count)=>chunk(part,store,n=>{if(count){bytes+=n;tick()}}),
    size=>{total+=size;tick()},error=>window.parkRenderError(error));
  }catch(error){
   if(requested==='gpu')throw error;
   console.warn('WebGPU initialization failed, using the compatibility renderer.',error);
   return null;
  }
 };
 const graphics=startGPU();
 const game=new Engine({canvas,executable:"park",canvasResizePolicy:0,focusCanvas:true,unloadAfterInit:true,persistentPaths:[],onExit:()=>window.parkExit(),onPrintError:(...a)=>console.error(...a)});
 window.parkWasm=()=>fetchPack("wasm");
 const initialize=game.init('park');
 const jobs=gameFiles.slice(1).map(async(k,i)=>game.preloadFile(await fetchPack(k),i===0?'park.pck':'station'+(i-1)+'.zip'));
 if(grid)jobs.push(fetchPack(grid).then(buffer=>terrain.unpack(buffer)));
 const [scene]=await Promise.all([graphics,initialize,...jobs]);
 if(!scene&&requested==='gpu')throw Error('WebGPU is unavailable in this browser.');
 window.parkScene=scene;
 document.getElementById('frame').classList.toggle('webgpu',!!scene);
 window.parkSettings=JSON.stringify({...options,packs:gameFiles.length-2,webgpu:!!scene});
 draw(.97,total,total);
 window.parkWasm=null;
 await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
 Pads.armLaunch(!options.explore&&!options.studio);
 await game.start({args:['--main-pack','park.pck']});
}

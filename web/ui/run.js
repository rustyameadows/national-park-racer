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
const parkFiles=(tag,racing)=>['wasm','pck','caravan','legacy',tag,tag+(racing?'race':'visit'),tag+(racing?'road':'walk'),...(racing?['track']:[]),...(['BRCA','YOSE','MORA','LAVO','ROMO'].includes(tag)?['summit']:[])];
// Godot still simulates the full route and every wheel. These packs contain
// the exact contact data without also fetching the WebGL landscape.
const supportFiles=(tag,racing)=>['wasm','pck','gauge',tag+'play',...(racing?[]:[tag+'field',tag+'landing',tag+'floor'])];
async function runPark(options,draw) {
 const canvas=document.getElementById('canvas');
 const requested=new URLSearchParams(location.search).get('renderer');
 const wantGPU=requested!=='gl'&&!!navigator.gpu&&window.isSecureContext;
 const district=['VOGS','AMBO','KELS','ARTD'].includes(options.code)&&!options.studio;
 if(district&&!wantGPU)throw Error('This area needs WebGPU.');
 if(district&&options.code==='VOGS'&&!options.explore)throw Error('Valley of the Gods needs WebGPU in Explore mode.');
 const files=gpu=>district?['wasm','pck','gauge',...(options.explore?[]:[options.code+'play'])]:options.studio?['wasm','pck',gpu?'gauge':'caravan']:
  (gpu?supportFiles:parkFiles)(options.code,!options.explore);
 const sizeOf=keys=>keys.reduce((a,k)=>a+PACKS[k][1],0);
 let total=sizeOf(files(wantGPU));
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
 window.parkHasBlock=id=>terrain.has(id);
 window.parkFloorPending=false;
 // Survives a renderer restart. Physics is owned by the original scene.
 let floorJob;
 window.parkFetchFloor=()=>!window.parkFloorPending?Promise.resolve():floorJob??=(async()=>{
  const buffer=await fetchPack(options.code+'floor',true);
  await terrain.unpack(buffer);
  window.parkControl('trail_contacts');
  if(terrain.remaining())throw Error('Incomplete trail collision table');
  window.parkFloorPending=false;
 })().finally(()=>{floorJob=null});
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
 let contacts;
 const startGPU=async()=>{
  if(!wantGPU)return null;
  try{
   const renderer=await import('./gpu/index.js');
   return await renderer.open(options,canvas,(part,count)=>chunk(part,store,n=>{if(count){bytes+=n;tick()}}),
    size=>{total+=size;tick()},error=>window.parkRenderError(error),late=>{
     if(late)total-=sizeOf([options.code+'floor']);
     contacts=prepare(true,late).then(data=>({data}),error=>({error}));
    });
  }catch(error){
   if(district||requested==='gpu')throw error;
   console.warn('WebGPU initialization failed, using the compatibility renderer.',error);
   return null;
  }
 };
 const game=new Engine({canvas,executable:"park",canvasResizePolicy:0,focusCanvas:true,unloadAfterInit:true,persistentPaths:[],onExit:()=>window.parkExit(),onPrintError:(...a)=>console.error(...a)});
 window.parkWasm=()=>fetchPack("wasm");
 const initialize=game.init('park');
 // Start physics downloads when the adapter is ready. If pipeline setup
 // falls back, mount only the GL archives. Never mix two terrain tables.
 const prepare=async (gpu,late=false)=>{
  const keys=files(gpu).slice(2);
  const grids=district||options.studio?[]:options.explore?(gpu?['landing','floor']:['walk']):(gpu?[]:['road']);
  const surveys=grids.map(k=>options.code+k);
  const archivesToLoad=keys.filter(k=>!surveys.includes(k));
  const [archives,batches]=await Promise.all([
   Promise.all(archivesToLoad.map(k=>fetchPack(k))),
   Promise.all(surveys.filter(s=>!late||s!==options.code+'floor').map(k=>fetchPack(k)))
  ]);
  return {archives,batches,late};
 };
 const start=async()=>{
  const scene=await startGPU();
  if(!scene){
   if(district||requested==='gpu')throw Error('WebGPU is unavailable in this browser.');
   if(wantGPU){total=sizeOf(files(false));tick()}
   return [null,await prepare(false)];
  }
  const {error,data}=await contacts;
  if(error)throw error;
  return [scene,data];
 };
 const [[scene,data]]=await Promise.all([start(),initialize,fetchPack('pck').then(b=>game.preloadFile(b,'park.pck'))]);
 window.parkFloorPending=data.late;
 await Promise.all([...data.archives.map((b,i)=>game.preloadFile(b,'station'+i+'.zip')),...data.batches.map(b=>terrain.unpack(b))]);
 window.parkScene=scene;
 document.getElementById('frame').classList.toggle('webgpu',!!scene);
 window.parkSettings=JSON.stringify({...options,region_only:district,packs:data.archives.length,webgpu:!!scene});
 draw(.97,total,total);
 window.parkWasm=null;
 await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
 Pads.armLaunch(!options.explore&&!options.studio);
 await game.start({args:['--main-pack','park.pck']});
}

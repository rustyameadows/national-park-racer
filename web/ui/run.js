// The browser receives only shared code, the selected route and its scenery.
// Immutable content addresses allow a later visit to reuse unchanged sectors.
const parkFiles=(tag,racing)=>['wasm','pck','caravan',tag,tag+(racing?'race':'visit'),...(racing?['track']:[]),...(['BRCA','YOSE','MORA','LAVO','ROMO'].includes(tag)?['summit']:[])];
async function runPark(options,draw) {
 const canvas=document.querySelector('canvas');
 const keys=parkFiles(options.code,!options.explore);
 window.parkSettings=JSON.stringify({...options,packs:keys.length-2});
 const total=keys.reduce((a,k)=>a+PACKS[k][1],0);
 let bytes=0;
 const store=await window.caches?.open('parkbound-sectors-1').catch(()=>null);
 const tick=()=>draw(Math.min(.94,.94*bytes/total),bytes,total);
 async function fetchPack(id,details=false) {
  const [path,size,hash]=PACKS[id];
  let response=await store?.match(path).catch(()=>null);
  const saved=!!response;
  if(!saved)response=await fetch(path);
  if(!response.ok)throw Error("Missing files for this park. Check your connection and retry.");
  const reader=response.body.getReader(),payload=new Uint8Array(size);let pos=0;
  while(true){
   const {done,value}=await reader.read();if(done)break;
   payload.set(value,pos);pos+=value.byteLength;if(!details){bytes+=value.byteLength;tick();}
  }
  const digest=new Uint8Array(await crypto.subtle.digest("SHA-256",payload));
  if(pos!==size||Array.from(digest,v=>v.toString(16).padStart(2,'0')).join('')!==hash){
    await store?.delete(path);throw Error('A download was interrupted. Retry to finish loading.');
  }
  if(!saved)await store?.put(path,new Response(payload)).catch(()=>{});
  if(id==='wasm'||id==='pck'){
   const decoded=new Response(new Blob([payload]).stream().pipeThrough(new DecompressionStream('gzip')));
   return id==='wasm'?decoded:decoded.arrayBuffer();
  }
  return payload.buffer;
 }
 const zones=new Map();
 window.parkZone=i=>{
  if(!options.explore||!Number.isInteger(i)||i<0||i>=16)return null;
  if(!zones.has(i)){
   zones.set(i,null);
   fetchPack(options.code+"z"+i,true)
    .then(buffer=>zones.set(i,new Uint8Array(buffer)))
    .catch(()=>setTimeout(()=>zones.delete(i),30000));
  }
  return zones.get(i);
 };
 const game=new Engine({canvas,executable:"park",canvasResizePolicy:0,focusCanvas:true,unloadAfterInit:true,persistentPaths:[],onExit:()=>window.parkExit(),onPrintError:(...a)=>console.error(...a)});
 window.parkWasm=()=>fetchPack("wasm");
 const initialize=game.init('park');
 const jobs=keys.slice(1).map(async(k,i)=>game.preloadFile(await fetchPack(k),i===0?'park.pck':'station'+(i-1)+'.zip'));
 await Promise.all([initialize,...jobs]);draw(.97,total,total);
 window.parkWasm=null;
 await new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r)));
 await game.start({args:['--main-pack','park.pck']});
}

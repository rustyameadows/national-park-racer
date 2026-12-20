// Offline is explicit. A normal launch only streams sectors in view.
export async function saveGPU(park,explore,cache,load,progress){
 const parts=new Map();
 const url=path=>new URL(path,import.meta.url).href;
 const collect=obj=>{
  if(!obj||typeof obj!=='object')return;
  if(obj.chunks){
   for(const [path,,,,size,digest] of obj.chunks)parts.set(path,[url(path),size,digest]);
  }else for(const value of Object.values(obj))collect(value);
 };
 const names=['cast','textures',...(park==='VOGS'?[]:[park]),...(explore?[park+'-walk',park+'-region',park+'-kit',park+'-stands']:[]),...(park==='JOTR'&&explore?['JOTR-skull']:[])];
 for(const name of names){
  const r=await fetch(url(name+'.json'));
  if(!r.ok)throw Error('Missing '+name);
  collect(await r.json());
 }
 const list=[...parts.values()];let cursor=0,n=0;
 async function take(){
  while(cursor<list.length){
   const part=list[cursor++];
   await load(part,cache);
   if(!await cache.match(part[0]))throw Error('Unable to keep '+part[0]);
   progress(++n,list.length);
  }
 }
 await Promise.all([take(),take(),take(),take()]);
}

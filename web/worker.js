self.addEventListener('install',event=>event.waitUntil((async()=>{
 const cache=await caches.open(shell);
 await cache.addAll(files.map(x=>new Request(x==='index.html'?'./':x,{cache:'reload'})));
 await self.skipWaiting();
})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{
 for(const key of await caches.keys())if(key.startsWith('pb-ui-')&&key!==shell)await caches.delete(key);
 await self.clients.claim();
})()));
self.addEventListener('fetch',event=>{
 const u=new URL(event.request.url);
 const key=u.href.slice(self.registration.scope.length).split('?')[0];
 if(u.origin!==location.origin||event.request.method!=='GET'||key.startsWith('data/')||key.startsWith('gpu/pages/')||u.pathname==='/_parkbound/hub-triggers')return;
 event.respondWith((async()=>{
  const s=await caches.open(shell);
  if(event.request.mode==='navigate'){
    try{return await fetch(event.request)}catch{
     // Sites redirects /index.html. Offline navigation cannot replay a redirect.
     const page=await s.match('./');
     if(!page)return Response.error();
     return page.redirected?new Response(page.body,{headers:page.headers}):page;
    }
  }
  // Keep a previous shell from serving incompatible model indices after an update.
  const gpu=key.startsWith('gpu/');
  const saved=await s.match(event.request)||(!gpu&&await caches.match(event.request));
  if(saved)return saved;
  const req=await fetch(event.request);
  if((key.startsWith('art/')||gpu&&key.endsWith('.json'))&&req.ok)await s.put(event.request,req.clone()).catch(()=>{});
  return req;
 })());
});

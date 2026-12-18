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
 if(u.origin!==location.origin||event.request.method!=='GET'||u.pathname.startsWith('/data/')||u.pathname==='/_parkbound/hub-triggers')return;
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
  const saved=await s.match(event.request)||await caches.match(event.request);
  if(saved)return saved;
  const req=await fetch(event.request);
  if(u.pathname.startsWith('/art/')&&req.ok)await s.put(event.request,req.clone()).catch(()=>{});
  return req;
 })());
});

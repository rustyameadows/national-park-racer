// No external listener, APIs or directory listings. Byte ranges support seeking
// through the UHD clips without downloading the full video on first play.
import {createServer} from 'node:http';
import {createReadStream,statSync,realpathSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {resolve,extname,sep} from 'node:path';
if(!process.argv.includes('--no-build')) await import('./build.mjs');
const port=Number(process.env.PORT||4178);
const base=realpathSync(fileURLToPath(new URL('_site/',import.meta.url)));
const mime={'.html':'text/html; charset=utf-8','.css':'text/css','.js':'text/javascript','.svg':'image/svg+xml',
  '.bin':'application/octet-stream','.png':'image/png','.jpg':'image/jpeg','.webp':'image/webp','.ttf':'font/ttf','.woff2':'font/woff2',
  '.m4a':'audio/mp4','.wav':'audio/wav','.mp4':'video/mp4','.txt':'text/plain'};
const http=createServer((req,res)=>{
  const stop=(status,detail)=>{res.writeHead(status,{'Content-Type':'text/plain; charset=utf-8'});res.end(detail)};
  if(!['GET','HEAD'].includes(req.method))return stop(405,'Read only');
  if(!['localhost','127.0.0.1'].includes((req.headers.host||'').split(':')[0]))return stop(403,'Local access only');
  try{
    const link=new URL(req.url,'http://127.0.0.1');
    let path=decodeURIComponent(link.pathname);
    if(path.endsWith('/'))path+='index.html';
    const file=realpathSync(resolve(base,'.'+path));
    if(!file.startsWith(base+sep))return stop(404,'Page not found');
    const stat=statSync(file);
    if(stat.isDirectory()){
      res.writeHead(308,{Location:link.pathname+'/'+link.search});return res.end();
    }
    const type=mime[extname(file)];
    if(!stat.isFile()||!type)return stop(404,'Page not found');
    const tag=`"${stat.size}-${stat.mtimeMs}"`;
    res.setHeader('ETag',tag);
    res.setHeader('Cache-Control','private, no-cache');
    res.setHeader('X-Content-Type-Options','nosniff');
    res.setHeader('Referrer-Policy','no-referrer');
    res.setHeader('Content-Security-Policy',"default-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'");
    if(req.headers['if-none-match']===tag&&!req.headers.range){res.writeHead(304);return res.end()}
    let start=0,end=stat.size-1;
    const range=req.headers.range?.match(/^bytes=(\d*)-(\d*)$/);
    if(range){
      if(range[1]){start=+range[1]; if(range[2])end=Math.min(end,+range[2]);}
      else start=Math.max(0,stat.size-Number(range[2]));
      if(!(start<=end)){res.setHeader('Content-Range','bytes */'+stat.size);return stop(416,'Invalid range');}
      res.setHeader('Content-Range',`bytes ${start}-${end}/${stat.size}`);
    }
    res.writeHead(range?206:200,{'Content-Type':type,'Content-Length':end-start+1,'Accept-Ranges':'bytes'});
    if(req.method==='HEAD')return res.end();
    const stream=createReadStream(file,{start,end});
    res.on('close',()=>stream.destroy());
    stream.on('error',()=>res.destroy()).pipe(res);
  }catch{return stop(404,'Page not found')}
});
http.listen(port,'127.0.0.1',()=>console.log(`Parkbound game bible · http://127.0.0.1:${port}/`));

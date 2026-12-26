// Check the same output a reader receives, including fragments inside folded entries.
import {existsSync,statSync,openSync,readSync,closeSync,readFileSync,readdirSync} from 'node:fs';
import {fileURLToPath} from 'node:url';
import {join,resolve} from 'node:path';
import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
import './build.mjs';

const base=fileURLToPath(new URL('./_site/',import.meta.url));
const host='http://127.0.0.1:'+(process.env.PORT||4178);
const from=p=>readFileSync(join(base,p),'utf8');
const docs=JSON.parse(from('index.js').slice('window.bookIndex='.length,-1));
const pages=new Map(),assets=new Set();
let links=0, photos=0, clips=0, sounds=0;
const articles=docs.filter(d=>d.number!==null);
assert.deepEqual(articles.map(d=>d.number),Array.from({length:60},(_,i)=>i+1));
const chapters=docs.filter(d=>d.overview);
assert.equal(chapters.length,12);
assert.equal(new Set(chapters.map(d=>d.chapter)).size,chapters.length);
assert(docs.every(d=>d.number||d.overview));
for(const path of ['/','/characters/overview/','/driving/karts/']){
  assert(chapters.some(ch=>ch.path===path && ch.number),path+' must reuse the existing overview');
}
assert.equal(new Set(docs.map(d=>d.path)).size,docs.length);
assert.equal(docs.find(d=>d.path==='/progression/freestyle/').title,'Earn all Freestyle stamps');
for(const [i,{path,chapter,overview,subjects}] of docs.entries()){
  const html=from(path+'index.html');
  const home=chapters.find(d=>d.chapter===chapter);
  assert.equal(home.title,chapter);
  assert.equal(html.match(/<a href="([^"]+)" class="trail"/)?.[1],home.path,path);
  if(overview){
    const body=html.split('<div class="story">')[1].split('<nav aria-label="Turn page"')[0];
    for(const item of docs.filter(d=>d.chapter===chapter&&!d.overview)){
      assert(body.includes('href="'+item.path+'"'),path+' missing '+item.path);
    }
  }
  assert(!/\b(?:undefined|NaN|FIXME|TODO|TBD)\b/.test(html),path);
  const ids=Array.from(html.matchAll(/\bid="([^"]+)"/g),m=>m[1]);
  assert.equal(new Set(ids).size,ids.length,'Duplicate id in '+path);
  for(const {id} of subjects)assert(ids.includes(id),path+'#'+id);
  assert.equal(html.match(/<h1\b/g)?.length,1,path);
  const current=Array.from(html.matchAll(/<a href="([^"]+)" aria-current="page"/g),m=>m[1]);
  assert.deepEqual(current,[path],path);
  const nav=html.split('<nav aria-label="Chapters">')[1].split('</nav>')[0];
  assert.deepEqual([...nav.matchAll(/<a href="([^"]+)"/g)].map(m=>m[1]),docs.map(d=>d.path),path);
  const heads=[...nav.matchAll(/<a href="([^"]+)"[^>]* class="chapter-link">.*?<\/a>\s*<details name="chapters"( open)?>\s*<summary aria-label="Pages in /g)];
  assert.deepEqual(heads.map(m=>m[1]),chapters.map(ch=>ch.path),path);
  assert.deepEqual(heads.filter(m=>m[2]).map(m=>m[1]),[home.path],path);
  for(const [rel,j] of [['prev',i-1],['next',i+1]])assert.equal(html.match(new RegExp('rel="'+rel+'" href="([^"]+)"'))?.[1],docs[j]?.path,path);
  pages.set(path,{html,ids:new Set(ids)});
}
for(const [path,{html,ids}] of pages){
  for(const [,attribute,uri] of html.matchAll(/\b(href|poster|src)="([^"]+)"/g)){
    const u=new URL(uri,host+path);
    if(u.origin!==host){
      assert.equal(attribute,'href','Remote dependency '+uri);
      assert.equal(u.hostname,'github.com',uri);
      continue;
    }
    const key=decodeURIComponent(u.pathname);
    if(key.endsWith('/')){
      ++links;
      assert(pages.has(key),path+' → '+uri);
      if(u.hash)assert(pages.get(key).ids.has(decodeURIComponent(u.hash.slice(1))),path+' → '+uri);
    }else assets.add(key);
  }
  for(const [,id] of html.matchAll(/aria-(?:labelledby|controls)="([^"]+)"/g))assert(ids.has(id),path+' '+id);
}
for(const [,path] of from('book.css').matchAll(/url\("([^"]+)"\)/g))assets.add(path);
function bytes(file,length){
  const buf=Buffer.alloc(length), fd=openSync(file,'r');
  try{readSync(fd,buf,0,length,0)}finally{closeSync(fd)}
  return buf;
}
function webp(b){
  assert.equal(b.toString('ascii',8,12),'WEBP');
  switch(b.toString('ascii',12,16)){
    case 'VP8X':return [1+b.readUIntLE(24,3),1+b.readUIntLE(27,3)];
    case 'VP8 ':return [b.readUInt16LE(26)&16383,b.readUInt16LE(28)&16383];
    case 'VP8L':return [1+(b.readUInt32LE(21)&16383),1+((b.readUInt32LE(21)>>14)&16383)];
    default:throw new Error('Unknown WebP chunk');
  }
}
for(const key of assets){
  const file=resolve(base,'.'+key);
  assert(file.startsWith(base)&&existsSync(file)&&statSync(file).isFile()&&statSync(file).size>0,key);
  if(key.startsWith('/images/')){
    assert.deepEqual(webp(bytes(file,64)),[3840,2160],key); photos++;
  }else if(key.startsWith('/movies/')){
    const buf=bytes(file,65536);
    const pos=buf.indexOf('avc1',64);
    assert(pos!==-1&&buf.indexOf('moov')<buf.indexOf('mdat'),key+' needs a streamable H.264 movie');
    assert.deepEqual([buf.readUInt16BE(pos+28),buf.readUInt16BE(pos+30)],[3840,2160],key);
    clips++;
  }else if(key.startsWith('/sound/')){
    assert(bytes(file,12).includes(key.endsWith('.m4a')?'ftyp':'RIFF'),key);
    sounds++;
  }
}
function verifyUsage(dir,stem){
  for(const e of readdirSync(dir,{withFileTypes:true})){
    const key=stem+'/'+e.name;
    if(e.isDirectory()) verifyUsage(join(dir,e.name),key);
    else assert(assets.has(key),'Unused published asset '+key);
  }
}
verifyUsage('assets','/images');
verifyUsage('movies','/movies');
verifyUsage('music','/sound');
execFileSync('python3',['-B','../apple/Tests/test-stability.py','measurements/races-4k.json','--4k','--all-courses'],{stdio:'inherit'});
console.log(`Checked ${articles.length} numbered pages and ${chapters.length} overviews, ${links} internal links, ${photos} 4K stills, ${clips} 4K clips and ${sounds} audio samples.`);
if(process.argv.includes('--live')){
  const requests=[...pages.keys(),...assets];
  const total=requests.length;
  async function worker(){
    while(requests.length){
      const path=requests.pop(),response=await fetch(host+path,{method:'HEAD'});
      assert.equal(response.status,200,path);
      assert(Number(response.headers.get('Content-Length'))>0,path);
    }
  }
  await Promise.all(Array.from({length:6},worker));
  for(const key of assets){
    if(!/^\/(movies|sound)\//.test(key))continue;
    const response=await fetch(host+key,{headers:{Range:'bytes=8-71'}});
    assert.equal(response.status,206,key);
    assert.equal((await response.arrayBuffer()).byteLength,64,key);
  }
  for(const path of ['/.work/','/../.git/config','/build.mjs','/apple/README.md']){
    assert.equal((await fetch(host+path,{method:'HEAD'})).status,404,path);
  }
  console.log(`Verified ${total} live URLs and seeking in all audio and video files.`);
}

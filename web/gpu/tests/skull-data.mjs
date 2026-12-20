// Compare an independent Python extraction with the production byte decoder,
// including every streamed page and the integrated tyre surface.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {mkdtempSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {world,load} from '../build/world-sample.mjs';

const gpu=fileURLToPath(new URL('../',import.meta.url));
const dest=mkdtempSync(join(tmpdir(),'parkbound-skull-'));
const out=join(dest,'site');
const digest=bytes=>createHash('sha256').update(bytes).digest('hex');
const read=name=>JSON.parse(readFileSync(join(out,name)));
try{
 execFileSync(process.env.PYTHON||'python3',['-B',join(gpu,'build','skull-data.py'),out],{stdio:'inherit'});
 const index=read('index.json');
 const w=world('JOTR');
 await w.prepare(10326.54,1775.43);
 const {meta,bed,types,tops,lookup}=w.region.formation;
 const contact={bed,type:types,cap:tops,lookup};
 const verified=new Set();
 const same=(name,expected)=>{
  const bytes=readFileSync(join(out,name));
  assert.equal(digest(bytes),index.files[name].sha256,name+' export digest');
  assert.equal(bytes.length,index.files[name].bytes,name+' export length');
  assert.equal(digest(bytes),digest(expected),name+' differs from the game');
  verified.add(name);
 };
 assert.equal(index.bits,meta.bits);
 assert.deepEqual(index.origin,meta.origin);
 assert.deepEqual(index.bounds,meta.bounds);
 for(const [key,desc] of Object.entries(meta.files)){
  const ext=['leaves','sky','signs'].includes(key)?'png':key==='draws'?'json':'bin';
  same(key+'.'+ext,contact[key]??load(desc));
 }
 assert.equal(index.pages.length,meta.pages.length);
 for(const [i,page] of meta.pages.entries()){
  const group=index.pages[i];
  for(const k of ['layer','low','high','bits','id'])assert.deepEqual(group[k],page[k]);
  for(const key of ['vb','ib'])same(group[key],load(page.files[key]));
 }
 const course=read('course.json');
 assert.deepEqual(course,read('draws.json')[2]);
 assert.deepEqual(new Set(course.campIds),new Set(w.meta.jumboRoads.map(row=>row[0])));
 assert.equal(verified.size+1,Object.keys(index.files).length);
 console.log('Skull Rock',verified.size,'decoded files match, plus local roads and trail');
}finally{
 rmSync(dest,{recursive:true,force:true});
}

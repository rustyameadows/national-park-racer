// Read the game's measured terrain with its shipping decoder.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {join} from 'node:path';
import {gunzipSync} from 'node:zlib';
import {createHash} from 'node:crypto';
import {unpack} from '../runtime/land.js';
const dir=process.argv[2];
if(!dir)throw Error('Pass the directory containing GPU assets as the first argument');
const json=name=>JSON.parse(readFileSync(join(dir,name+'.json')));
import {unpack as unpackPage} from '../runtime/unpack.js';
function load(params){
 const result=new Uint8Array(params.size);
 let pos=0,chunk=0;
 for(const [url,off,n,w,size,sha] of params.chunks){
  assert.equal(off,pos);
  const blob=readFileSync(join(dir,url));
  assert.equal(blob.length,size);
  assert.equal(createHash('sha256').update(blob).digest('hex'),sha);
  const a=gunzipSync(blob);
  assert.equal(a.length,n*w);
  unpackPage(a,result,off,n,w,params.steps?.[chunk]);
  chunk++;
  pos+=n*w;
 }
 assert.equal(pos,result.byteLength);
 return result;
}
// Compare every shared vertex, including the mask and the vegetation sample.
// Only two rows of edges are retained even on the largest park.
function edges(table,width){
 const south=new Map(),east=new Map();
 let seams=0;
 for(const [num,spec] of Object.entries(table)){
  const i=Number(num);
  const p=unpack(load(spec),257);
  const v=k=>p.q[k]*65536+p.c[k]*256+(p.cover?.[k]??0);
  const edge=(off,stride)=>Array.from({length:257},(_,j)=>v(off+stride*j));
  if(i%width&&east.has(i-1)){
   assert.deepEqual(edge(0,257),east.get(i-1),'west seam '+i);
   seams++;
  }
  if(south.has(i-width)){
   assert.deepEqual(edge(0,1),south.get(i-width),'north seam '+i);
   seams++;
  }
  east.delete(i-1);south.delete(i-width);
  if(table[i+width])south.set(i,edge(256*257,1));
  if((i+1)%width&&table[i+1])east.set(i,edge(256,257));
 }
 return seams;
}
export {load,json,edges};

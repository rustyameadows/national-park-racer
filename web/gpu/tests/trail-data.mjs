// Read the original trail surfaces with two independent decoders.
// The Python exporter also compares the physics masks against the GPU.
import assert from 'node:assert/strict';
import {execFileSync} from 'node:child_process';
import {mkdtempSync,readFileSync,rmSync} from 'node:fs';
import {tmpdir} from 'node:os';
import {join} from 'node:path';
import {fileURLToPath} from 'node:url';
import {createHash} from 'node:crypto';
import {gunzipSync} from 'node:zlib';
import survey from '../../ui/survey.js';

const gpu=fileURLToPath(new URL('../',import.meta.url));
const support=join(gpu,'support');
const manifest=JSON.parse(readFileSync(join(support,'index.json')));
const digest=v=>createHash('sha256').update(v).digest('hex');
const dest=mkdtempSync(join(tmpdir(),'parkbound-survey-'));
try{
 for(const tag of ['JOTR','OLYM','YOSE']){
  const d=join(dest,tag);
  execFileSync(process.env.PYTHON||'python3',['-B',join(gpu,'build','trail-data.py'),tag,d],{stdio:'inherit'});
  const meta=JSON.parse(readFileSync(join(d,'index.json')));
  const s=survey();
  for(const pack of ['floor','landing']){
   const parts=manifest[tag+pack];
   const buf=Buffer.concat((parts[3]??[parts]).map(([name])=>readFileSync(join(support,name))));
   assert.equal(digest(buf),parts[2]);
   s.load(gunzipSync(buf));
  }
  const xyz=readFileSync(join(d,'xyz.bin'));
  let n=0;
  for(const {group,tiles,side,byteOffset} of meta.groups){
   assert.equal(byteOffset,n);
   n+=tiles*side*side*12;
   assert.equal(digest(s.take(group)),digest(xyz.subarray(byteOffset,n)),tag+' group '+group);
  }
  assert.equal(n,xyz.length);
  assert.equal(digest(s.take(meta.groups.length+1)),meta.files['relief.bin'].sha256);
  assert.equal(s.remaining(),0);
  console.log(tag,xyz.length,'bytes and relief chart match the game');
 }
}finally{rmSync(dest,{recursive:true,force:true})}

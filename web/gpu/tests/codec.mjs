// Send the actual Python release format through all three runtime upload paths.
// Use an independent unshuffled digest, including the pad bytes in each vertex.
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {mkdtempSync,readFileSync,rmSync} from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';
import {provider,loadBlock} from '../runtime/io.js';
import {unpack} from '../runtime/unpack.js';

const tmp=mkdtempSync(path.join(os.tmpdir(),'parkbound-codec-'));
const digest=b=>createHash('sha256').update(b).digest('hex');
try{
 const generator=`
import hashlib,json,numpy as np,sys
sys.path.insert(0,sys.argv[1])
import blocks
rows=[]
rng=np.random.default_rng(62131)
for w,n in [(1,255),(4,256),(12,42000),(32,257),(32,216793),(372,2000)]:
    a=rng.integers(256,size=(n,w),dtype=np.uint8)
    if w>2:a[:,1]=200
    a[:,w-1]=np.cumsum(rng.integers(-2,3,n,dtype=np.int16)).astype('u1')
    for pred in [True,False]:
        rows.append([hashlib.sha256(a).hexdigest(),blocks.store(a,predict=pred)])
print(json.dumps(rows))
`;
 const rows=JSON.parse(execFileSync(process.env.PYTHON||'python3',['-B','-c',generator,
   fileURLToPath(new URL('../build/',import.meta.url))],{cwd:tmp,encoding:'utf8'}));
 provider(async ([url,size,hash])=>{
   const file=path.basename(new URL(url).pathname);
   const buf=readFileSync(path.join(tmp,'renderer','pages',file));
   assert.equal(size,buf.length);assert.equal(hash,digest(buf));
   return buf;
 });
 let highBit=0;
 for(const [expected,meta] of rows){
   highBit+=meta.steps?.filter(v=>v>>>31).length||0;
   const cpu=await loadBlock(null,meta,0,'local');
   assert.equal(digest(cpu),expected);
   let mapped=false,output;
   const device={
     createBuffer({size,mappedAtCreation}){
       assert.equal(mappedAtCreation,true);mapped=true;
       output=new ArrayBuffer(size);
       return {getMappedRange(){return output},unmap(){mapped=false}};
     },
     queue:{writeBuffer(buf,offset,bytes){buf.set(bytes,offset)}}
   };
   await loadBlock(device,meta,1,'gpu');
   assert(!mapped);assert.equal(digest(new Uint8Array(output)),expected);
   const dest=new Uint8Array(meta.size);
   await loadBlock(device,meta,0,'late',dest);
   assert.equal(digest(dest),expected);
 }
 assert(highBit>1,'exercise bit 31 in multiple independent pages');
 assert.throws(()=>unpack(new Uint8Array(63),new Uint8Array(64),0,2,32));
 assert.throws(()=>unpack(new Uint8Array(64),new Uint8Array(64),1,2,32));
 console.log('Exact decoded bytes in '+rows.length*3+' uploads, including '+highBit+' signed-bit masks');
}finally{
 rmSync(tmp,{recursive:true,force:true});
}

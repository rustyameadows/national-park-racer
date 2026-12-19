// Decode the visibility data the same way as the WGSL vertex shader and
// prove that no low, medium or close vertex can look into a neighbour.
import assert from 'node:assert/strict';
import {Grove} from '../runtime/crowns.js';
export function testCrowns(world,load){
 const {instances,draws,files,crowns}=world;
 assert(crowns?.length>=10,world.name+' has frozen brush');
 const grove=new Grove(world,false,false);
 const words=new Uint32Array(load(files.exposure).buffer);
 const addresses=words.subarray(0,instances),data=words.subarray(instances);
 const ib=new Uint32Array(load(files.ib).buffer);
 const checked=new Map();
 function vertices(mesh){
  if(checked.has(mesh[1]))return checked.get(mesh[1]);
  assert(mesh[0]%3===0&&mesh[1]+mesh[0]<=ib.length);
  const end=ib.subarray(mesh[1],mesh[1]+mesh[0]).reduce((n,v)=>Math.max(n,v+1),0);
  assert(end>3&&mesh[2]+end<=files.vb.size/32);
  checked.set(mesh[1],end);
  return end;
 }
 const seen=new Set();
 let moving=0,lit=0;
 const roots=new Set();
 for(const a of draws){
  if(a[15]===undefined)continue;
  assert(a[0]===4||a[0]===8);
  const at=m=>grove.tier([a[6]+world.scale*m,a[7],a[8]],a);
  assert.equal(at(800),2);
  assert.equal(at(79),1);
  assert.equal(at(15),0);
  assert.equal(at(world.name==='OLYM-walk'?44:53),0);
  assert.equal(at(88),1);
  assert.equal(at(world.name==='OLYM-walk'?44:53),1);
  assert.equal(at(900),2);
  const levels=crowns[a[15]];
  assert(levels.length===3&&levels[0][0]>levels[2][0]);
  const n=vertices(a.slice(1,4));
  for(let key=a[4];key<a[4]+a[5];key++){
   moving++;
   assert(!roots.has(key));
   roots.add(key);
   const address=addresses[key];
   if(!address)continue;
   assert.equal(address>>>30,1);
   lit++;
   const pair=address&0x3fffffff;
   const base=data[pair],table=data[pair+1];
   assert(base+n<=data.length*4&&table+6<data.length);
   assert.equal(data[table],a[3]);
   if(seen.has(table))continue;
   seen.add(table);
   for(const level of levels){
    const count=vertices(level);
    for(let i=0;i<count;i++){
     const id=level[2]+i;
     let source=id-data[table];
     for(let k=table+1;k<table+7;k+=3){
      const p=(id-data[k])>>>0;
      if(p>=data[k+1])continue;
      const address=data[k+2]+(p>>>1);
      assert(address<data.length);
      source=(data[address]>>>((p%2)*16))&65535;
      break;
     }
     assert(source>=0&&source<n,'Exposure outside source tree');
    }
   }
  }
 }
 assert(moving>1500&&lit>.86*moving);
 return {moving,lit};
}

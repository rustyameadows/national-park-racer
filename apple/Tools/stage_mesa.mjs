// Boot exactly the same entry point that JavaScriptCore will load. The
// original ParkBlock loader verifies the source bytes before decoding.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,existsSync} from 'node:fs';
import {join,dirname} from 'node:path';
import {pathToFileURL} from 'node:url';
import {runInThisContext} from 'node:vm';

const [gpu,worker]=process.argv.slice(2);
const {load} = await import(pathToFileURL(join(gpu,'build/world-sample.mjs')));
const {contact,surface}=await import(pathToFileURL(join(gpu,'runtime/land.js')));
const {stopsFor}=await import(pathToFileURL(join(gpu,'runtime/itineraries.js')));
globalThis.nativeManifest=name=>readFileSync(join(gpu,'bundles',name+'.json'),'utf8');
globalThis.nativePage=json=>load(JSON.parse(json));
runInThisContext(readFileSync(worker,'utf8'),{filename:worker});
for(const [code,datum] of Object.entries({VOGS:1500,AMBO:200,KELS:700,ARTD:0})){
const kit=JSON.parse(nativeManifest(code+'-kit'));
assert.equal(Object.keys(kit.lods).length,Object.keys(kit.meshes).length);
for(const k of Object.keys(kit.meshes)){
 const values=kit.lods[k];
 assert(values?.length===kit.meshes[k].length && values.every(x=>Number.isFinite(x)&&x>=0),'Missing distances for '+k);
}
const deploy=(name,object)=>{
 const path=join(dirname(worker),code+'-'+name+'.json'), text=JSON.stringify(object);
 if(!existsSync(path)||readFileSync(path,'utf8')!==text)writeFileSync(path,text);
};
deploy('lod',kit.lods);
const prepare=openRegion(code);
async function patchAt(stop) {
 const packet=prepare(stop.x,stop.z);
 // Node drains the same already-resolved promises before the next turn.
 await new Promise(resolve=>setImmediate(resolve));
 if(packet.error)throw Error(packet.error);
 const info=JSON.parse(packet.metadata);
 assert.equal(info.code,code);
 assert.equal(info.datum,datum);
 assert(info.flares && info.pages<=27);
 assert.equal(info.blocks.length,460);
 assert.deepEqual(info.meshNames,Object.keys(kit.meshes));
 assert.equal(packet.alt.length,257*257);
 assert.equal(packet.type.length,257*257);
 assert.equal(packet.mesaDelta.length,257*257*2);
 assert(packet.mesaDelta.every(Number.isFinite));
 assert.equal(packet.vb.length,info.blocks.length*1089*32);
 assert.equal(packet.actors.length%10,0);
 assert.equal(packet.mesaRoots.length,packet.actors.length/10*4);
 assert(packet.mesaRoots.every(Number.isFinite));
 assert.equal(packet.colliders.length%5,0);
 assert(packet.alt.every(Number.isFinite) && packet.actors.every(Number.isFinite));
 console.log('Parkbound • '+stop.name+' • '+info.pages+' pages, '+info.blocks.length+
             ' blocks, '+packet.actors.length/10+' actors, '+packet.colliders.length/5+' colliders');
 return {...packet,...info};
}
const stops=stopsFor(code,{}), patch=await patchAt(stops[0]);
const x=Math.trunc(stops[0].x),z=Math.trunc(stops[0].z);
if(code==='VOGS')assert.deepEqual([x,z],[208,377]);
const alt=[],type=[];
for(let j=-8;j<=8;j++)for(let i=-8;i<=8;i++){
 alt.push(contact(patch,x+i,z+j));
 type.push(surface(patch,x+i,z+j));
}
assert(alt.every(Number.isFinite) && type.every(v=>[0,1,4,5,6].includes(v)));
deploy('contacts',{stones:[],canopies:[],start:{x,z,alt,type}});
if(process.argv.includes('--all-stops')){
 for(const stop of stops.slice(1))await patchAt(stop);
}
}

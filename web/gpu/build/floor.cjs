// Give the headless physics capture the very same vertices as the browser.
// Rejoin each content-addressed field with its binary stub, in memory only.
const fs=require('node:fs'),zlib=require('node:zlib');
const terrain=require('../../ui/survey.js')();
const [grid,stub,output,support]=process.argv.slice(2);
terrain.load(zlib.gunzipSync(fs.readFileSync(grid)));
if(support)terrain.load(zlib.gunzipSync(fs.readFileSync(grid.replace(/floor\.bin$/,'landing.bin'))));
const b=fs.readFileSync(stub),parts=[];
const skip=at=>at+8+b.readUInt32LE(at+4);
let p=0,remaining=Infinity;
if(support){
 remaining=b.readUInt32LE(0);p=4;
}else{
 p=skip(0);
 const n=b.readInt32LE(p);
 if(n>=0)throw Error('Expected a visit survey');
 p+=4;
 for(let i=0;i< -n;i++)p=skip(p+12);
}
let start=0;
while(p<b.length&&remaining-->0){
 p+=support?8:16;
 parts.push(b.subarray(start,p));
 for(let i=0;i<(support?1:2);i++){
  const raw=terrain.take(-b.readInt32LE(p));
  if(raw.byteLength!==b.readUInt32LE(p+4))throw Error('Bad survey size');
  const compressed=zlib.deflateSync(raw,{level:1}),header=Buffer.alloc(8);
  header.writeUInt32LE(raw.byteLength);
  header.writeUInt32LE(compressed.length,4);
  parts.push(header,compressed);
  p+=8;
 }
 start=p;
}
if(support){
 // The final external record is the trail chart after the Godot metadata.
 p=b.length-8;
 parts.push(b.subarray(start,p));
 const chart=terrain.take(-b.readInt32LE(p));
 if(chart.byteLength!==b.readUInt32LE(p+4))throw Error('Bad chart size');
 const compressed=zlib.deflateSync(chart,{level:1}),header=Buffer.alloc(8);
 header.writeUInt32LE(chart.byteLength);
 header.writeUInt32LE(compressed.length,4);
 parts.push(header,compressed);
}
if((!support&&p!==b.length)||terrain.remaining())throw Error('Unused terrain payload');
fs.writeFileSync(output,Buffer.concat(parts));

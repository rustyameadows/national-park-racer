import assert from 'node:assert/strict';
import {Impressions} from '../runtime/impressions.js';
const p=new Impressions(),vertices=new Float32Array(3456*8);
let s=0;
p.tick(s,0,1,true);
const drive=(x,px,leg=1)=>{
 p.tick(s+=.025,0,leg,true);
 if(p.usable)for(let j=0;j<2;j++)p.add(j,x,j,px,j,.4,0,.13);
};
for(let i=0;i<500;i++)drive(105000+i*.04,105000+(i-1)*.04);
function draw(x,anchor){
 const count=p.visible(vertices,x-anchor,.5,anchor,0);
 assert(count<=vertices.length);
 return Array.from({length:count/8},(_,i)=>vertices.slice(i*8,i*8+8));
}
const first=draw(105000,0);
assert(first.length>90&&first.length<155);
const moved=draw(105000,105216);
assert.equal(first.length,moved.length);
for(const [i,v] of moved.entries()){
 assert.equal(v[0]+105216,first[i][0]);
 assert.equal(v[2]+105216,first[i][2]);
}
drive(320,105020,2);
assert.equal(draw(320,0).length,0);
assert.equal(draw(105000,105216).length,first.length);
const skip=draw(105000,0)[0][4];
for(let i=0;i<500;i++)p.tick(s,0,2,false);
assert.equal(draw(105000,0)[0][4],skip);
const rest=(t,wet)=>{for(let i=0;i<t*4;i++)p.tick(s+=.25,wet,2,false)};
rest(300,0);
assert.equal(draw(105000,0).length,first.length);
rest(80,1);
assert.equal(draw(105000,0).length,0);
for(let i=0;i<90000;i++)drive(i%40,i%40-1,2);
assert.equal(p.blocks.length,512);
assert.equal(draw(20,0).length,3456);
assert(p.blocks.reduce((bytes,b)=>bytes+b.data.byteLength,0)<=1.5*1024*1024);
console.log('PASS 105 km offset, origin shift, travel, pause, dry rest, rain, bounded history and camera mask');

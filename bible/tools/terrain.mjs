// Encode the untouched RGB grids. For courses with height grids
// instead, render the actual terrain in shaded relief, never as photography.
import {readFileSync,mkdirSync,writeFileSync,unlinkSync} from 'node:fs';
import {gunzipSync} from 'node:zlib';
import {execFileSync} from 'node:child_process';
import {createHash} from 'node:crypto';
import {join} from 'node:path';
import assert from 'node:assert/strict';
import {terrain,bryceRelief} from '../src/route-maps.mjs';
import {courses,repo,here,read} from '../src/game.mjs';
process.chdir(here);
mkdirSync('references',{recursive:true});
function aerial(code,{width,height}){
  const data=readFileSync(join(repo,'geography/tour/terrain',code,'rgb.npy'));
  const header=data.subarray(10,10+data.readUInt16LE(8)).toString('ascii');
  assert(data[6]===1 && header.includes("'|u1'") && header.includes('False') && header.includes(`(${height}, ${width}, 3)`));
  const pixels=data.subarray(10+data.readUInt16LE(8));
  assert.equal(pixels.length,width*height*3);
  return pixels;
}
function readHeights(code,{width,height,left,top,step}){
  if(code==='BRCA'||code==='JOTR'){
    // geography/terrain.py saves the 1 m Hidden Valley window directly.
    const data=readFileSync(join(repo,code==='JOTR'?'elevation.dat':'bryce/elevation.dat'));
    assert.equal(data.length,width*height*4);
    return new Float32Array(data.buffer,data.byteOffset,width*height);
  }
  // Undo the page packing in ParkContent.swift, then the row predictor in
  // SkullRockMap.relief. This uses the local 8 m tiles, not the far horizon.
  const root='web/gpu/bundles/';
  const region=JSON.parse(read(root+code+'-region.json'));
  const tiles=new Map(), [x0,z0,w]=region.bounds;
  assert.equal(region.step,step);
  const tileSize=region.tile/step;
  assert.equal(tileSize,256);
  function get(key){
    if(tiles.has(key))return tiles.get(key);
    const block=region.cells[key];
    assert(block && block.chunks.length===1 && !block.steps,code+' tile '+key);
    const [file,offset,rows,stride,size,digest]=block.chunks[0];
    const packed=readFileSync(join(repo,root,file));
    assert.equal(packed.length,size);
    assert.equal(createHash('sha256').update(packed).digest('hex'),digest);
    const bytes=gunzipSync(packed);
    assert(offset===0 && rows===257**2 && bytes.length===rows*stride);
    const samples=new Float32Array(rows);
    for(let i=0,h=0;i<rows;i++){
      if(i%257===0)h=0;
      h=(h+bytes[i]+(bytes[rows+i]<<8))&65535;
      samples[i]=h/12-128;
    }
    tiles.set(key,samples);
    return samples;
  }
  const out=new Float32Array(width*height);
  for(let j=0;j<height;j++)for(let i=0;i<width;i++){
    const x=i+(left-x0)/step+.5,z=j+(top-z0)/step+.5;
    const key=Math.floor(x/256)+Math.floor(z/256)*w/region.tile;
    out[j*width+i]=get(key)[(z%256)*257+x%256];
  }
  return out;
}
function relief(code,t){
  const {width,height,step}=t;
  // Clamp bright sandstone highlights to the RGB range.
  const a=readHeights(code,t), pixels=new Uint8ClampedArray(a.length*3);
  assert(a.every(v=>Number.isFinite(v) && Math.abs(v)<6000));
  for(let j=0;j<height;j++)for(let i=0;i<width;i++){
    const k=j*width+i;
    const dx=(a[k+(i<width-1?1:0)]-a[k-(i?1:0)])/step;
    const dz=(a[k+(j<height-1?width:0)]-a[k-(j?width:0)])/step;
    const light=(.9+dx*.62+dz*.48)/Math.hypot(1,dx,dz);
    const contour=1-Math.min(1,Math.abs(a[k]-Math.round(a[k]/20)*20)/Math.max(.1,Math.hypot(dx,dz)*step*.8));
    const gain=Math.max(.35,Math.min(1.06,.50+light*.47-contour*.11));
    for(let channel=0;channel<3;channel++)pixels[3*k+channel]=Math.round([244,224,189][channel]*gain);
  }
  for(let i=0;i<pixels.length;i+=3)assert(pixels[i]>=pixels[i+1] && pixels[i+1]>=pixels[i+2]);
  return Buffer.from(pixels.buffer);
}
for(const {code} of courses){
  if(process.argv.length>2&&!process.argv.slice(2).includes(code))continue;
  const t=code==='BRCA'?bryceRelief:terrain(code,{relief:['JOTR','AMBO','KELS','ARTD'].includes(code)});
  if(t.folder)continue; // Native orthophotos are linked from the field archive.
  const ppm=Buffer.from(`P6\n${t.width} ${t.height}\n255\n`);
  const rgb=t.aerial?aerial(code,t):relief(code,t);
  const input='.work/'+code+'.ppm';
  writeFileSync(input,Buffer.concat([ppm,rgb]));
  try{execFileSync('cwebp',['-quiet','-q','94','-sharp_yuv','-m','5',input,'-o','references/'+t.file])}
  finally{unlinkSync(input)}
  console.log(code,t.aerial?'NAIP':'Relief',t.width,t.height);
}

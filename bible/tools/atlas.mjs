// Run after tools/studio.sh --maps. Keep the game's own projected points,
// label bounds and launch choices paired with each neutral map.
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';
process.chdir(fileURLToPath(new URL('..',import.meta.url)));
const exec=promisify(execFile);
const sheets=JSON.parse(readFileSync('.work/studio/atlas.json'));
const queue=Object.keys(sheets);
const exportSheets=async()=>{
  while(queue.length){
    const name=queue.shift(),file='.work/studio/'+name+'.png';
    const header=readFileSync(file).subarray(0,24);
    assert(header.readUInt32BE(16)===4524 && header.readUInt32BE(20)===2916,name);
    await exec('cwebp',['-quiet','-sharp_yuv','-q','90','-m','5',file,'-o','atlas/'+name+'.webp']);
  }
};
mkdirSync('atlas',{recursive:true});
await Promise.all([exportSheets(),exportSheets(),exportSheets()]);
// Keep one line per native pin for readable diffs.
const f=(key,value)=>typeof value==='number'?+value.toFixed(3):value;
writeFileSync('measurements/atlas.json',JSON.stringify(sheets,f,2)
  .replace(/\{\n        "box":[\s\S]*?\n      \}/g,match=>JSON.stringify(JSON.parse(match)))+'\n');
console.log('Exported',Object.keys(sheets).length,'maps');

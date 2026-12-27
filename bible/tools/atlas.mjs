// --maps produces the reference sheets. --map-base all produces the same
// projected points and launch choices, with the labels left to the book.
import {readFileSync,writeFileSync,mkdirSync,renameSync} from 'node:fs';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';
process.chdir(fileURLToPath(new URL('..',import.meta.url)));
const exec=promisify(execFile);
const bases=process.argv.includes('--bases');
const sheets=JSON.parse(readFileSync('.work/studio/'+(bases?'map-bases':'atlas')+'.json'));
const f=(key,value)=>typeof value==='number'?+value.toFixed(3):value;
if(bases){
  const original=JSON.parse(readFileSync('measurements/atlas.json'));
  for(const [name,sheet] of Object.entries(sheets)){
    assert(name.endsWith('-base'));
    assert.deepEqual(JSON.parse(JSON.stringify(sheet,f)),original[name.slice(0,-5)],name+' · refresh the native pin measurements first');
  }
}
const queue=Object.keys(sheets);
const exportSheets=async()=>{
  while(queue.length){
    const name=queue.shift(),file='.work/studio/'+name+'.png';
    const header=readFileSync(file).subarray(0,24);
    assert(header.readUInt32BE(16)===4524 && header.readUInt32BE(20)===2916,name);
    const output='atlas/'+name+'.webp';
    await exec('cwebp',['-quiet','-sharp_yuv','-q',bases?'92':'90','-m','5',file,'-o',output+'.next']);
    renameSync(output+'.next',output);
  }
};
mkdirSync('atlas',{recursive:true});
await Promise.all([exportSheets(),exportSheets(),exportSheets()]);
// Keep one line per native pin for readable diffs.
if(!bases)writeFileSync('measurements/atlas.json',JSON.stringify(sheets,f,2)
  .replace(/\{\n        "box":[\s\S]*?\n      \}/g,match=>JSON.stringify(JSON.parse(match)))+'\n');
console.log('Exported',Object.keys(sheets).length,'maps');

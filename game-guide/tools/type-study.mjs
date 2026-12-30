// Render from the root with the separate binary built by studio.sh --type-study.
import {readFileSync,writeFileSync,mkdirSync,realpathSync,renameSync} from 'node:fs';
import {execFileSync} from 'node:child_process';
import {fileURLToPath} from 'node:url';
import {resolve,join} from 'node:path';
import assert from 'node:assert/strict';
import {editions,samples,studyImage} from '../content/type-study.mjs';

const guide=fileURLToPath(new URL('..',import.meta.url));
const work=resolve(guide,'.work/type-study');
const exe=join(work,'TypeStudy.app/Contents/MacOS/Studio');
const args=process.argv.slice(2);
const exporting=args.includes('--export');
const requested=args.filter(k=>k!=='--export');
for(const k of requested)assert(Object.hasOwn(editions,k),'Choose current, a or b and optionally --export');
const choices=Object.keys(editions).filter(k=>!requested.length||requested.includes(k));
for(const variant of choices){
  const dir=join(work,variant);
  const recipe=join(dir,'cuts.json');
  if(exporting){
    assert.deepEqual(JSON.parse(readFileSync(recipe)),editions[variant].cuts,'Re-render '+variant+' after changing its fonts');
  }else{
    mkdirSync(dir,{recursive:true});
    writeFileSync(recipe,JSON.stringify(editions[variant].cuts,null,2));
    const fonts=realpathSync(process.env.PARKBOUND_FONTS??resolve(guide,'../../parks-font/fonts/variable'));
    execFileSync(exe,[dir,'--interface','--4k'],{stdio:'inherit',env:{...process.env,
      PARKBOUND_FONTS:fonts,PARKBOUND_RECIPE:recipe,PARKBOUND_EDITION:variant}});
  }
  for(const sample of samples){
    const name=sample.plate;
    const raw=join(dir,'interface',name+'.png');
    const header=readFileSync(raw).subarray(0,24);
    assert.equal(header.toString('ascii',1,4),'PNG',raw);
    assert.deepEqual([header.readUInt32BE(16),header.readUInt32BE(20)],[3840,2160],raw);
    if(exporting){
      const folder=join(guide,'assets/type-study');
      mkdirSync(folder,{recursive:true});
      const dest=join(guide,'assets',studyImage(sample,variant)+'.webp');
      execFileSync('cwebp',['-quiet','-m','5','-sharp_yuv','-metadata','icc','-q','96',raw,'-o',dest+'.next']);
      renameSync(dest+'.next',dest);
    }
  }
  console.log(variant,'· five 3840 × 2160 views');
}

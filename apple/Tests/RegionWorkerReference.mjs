// Generate the comparison data independently with the production Node CLI's
// world object. No build-bridge code is used for this side of the test.
import {world, sample, atlas, load} from '../../web/gpu/build/world-sample.mjs';
import {Field} from '../../web/gpu/runtime/contours.js';
import {heights} from '../../web/gpu/runtime/keys.js';
import {unpack} from '../../web/gpu/runtime/land.js';
import {nursery} from '../../web/gpu/runtime/understory.js';
import {stopsFor} from '../../web/gpu/runtime/itineraries.js';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
// The shared CLI supports the three regions that contain walking inserts.
// Use the same production Region.make / Field.build for Utah, which starts
// directly on a graded road. No Mac worker or render adjustments run here.
async function cedarMesa() {
  const {Region}=await import('../../web/gpu/runtime/region.js');
  const read=name=>JSON.parse(readFileSync(new URL('../../web/gpu/bundles/VOGS-'+name+'.json',import.meta.url)));
  const meta=read('region'),kit=read('kit'),stands=read('stands'),walk=read('walk');
  const field=new Field(meta,...['ridges','lines','grades'].map(k=>load(meta.files[k])),walk.visit.extent,walk.scale);
  field.faces=kit.towers.filter(t=>!t.backdrop).map(t=>t.box);
  field.skyline=kit.towers.some(t=>t.backdrop);
  field.kit=nursery({keys:Object.keys(kit.meshes),sites:[],fixtures:stands.fixtures,
                     crowns:load(stands.crowns),clasts:load(stands.clasts)});
  const sheets=new Map(kit.heights.map(s=>[s.name,s]));
  const region=Object.assign(Object.create(Region.prototype),field,{
    seq:0,limit:27,sight:1536,cooldown:new Map(),memo:new Map(),
    stands:{surveys:kit.heights.filter(s=>s.step===1),start(){},prep(){}},
    page(k){
      if(!this.memo.has(k)){
        const page=sheets.get(k)?.files ?? (typeof k==='number'?meta.cells[k]:meta.horizon[k.slice(1)]);
        this.memo.set(k,load(page));
      }
      return this.memo.get(k);
    },
    backfill(){ for(const k of this.viewQueue)this.page(k); },
    buildQueue:{async build(x,z,inputs,overview){
      field.pages.clear();
      for(const [key,bytes] of inputs){
        const spec=sheets.get(key);
        field.pages.set(key,spec ? heights(spec,bytes):unpack(bytes,257));
      }
      const patch=field.build(x,z);
      patch.approach=field.approach(...overview);
      return {patch:{...patch,overview},ms:0};
    }}
  });
  const snap=x=>64*Math.round(x/64);
  return {field,prepare(x,z){
    region.memo.clear();
    return region.make(snap(x),snap(z),0);
  }};
}
const points = {
  VOGS: [[256,-128],[192,-128],[7552,-1088],[7552,-1152],[10624,-2112],[10688,-2112]],
  JOTR: [[668,-7.6],[732,-7.6],[796,-7.6],[860,-7.6],[924,-7.6],[988,-7.6],
         [0,0],[10323.76,1783.71],[-1398.75,9804.55],[13740.29,2685.8],
         [14357.2,2961.1],[22501.5,9716.5],[33335.1,29717.1],[668,-7.6]],
  OLYM: [[33090.7,-11571.2],[-51148.3,-7304.6],[8546,-9754]],
  YOSE: [[-7655,3077],[1513,1670],[29829,-17602]]
};
const comparison = {};
for (const code of process.argv.slice(2)) {
  const mesa=code==='VOGS';
  const w=mesa ? await cedarMesa():world(code), rows=[];
  const visits=[...points[code]];
  if (process.env.REGION_ALL_STARTS==='1') {
    for (const {x,z} of (mesa ? stopsFor(code,{}):atlas(w).stops)) {
      if (!visits.some(p=>p[0]===x && p[1]===z)) visits.push([x,z]);
    }
  }
  for (const [x,z] of visits) {
    const p=await w.prepare(x,z), hashes={};
    for (const key of ['vb','alt','type','mask','junctions','inset','approach','valleyBed',
                       'actors','colliders','shadows','horizon','blockers']) {
      const data=p[key]||p.vegetation[key];
      if (data) hashes[key]=createHash('sha256').update(data).digest('hex');
    }
    rows.push({x,z,center:[p.x,p.z],blocks:p.blocks.length,overview:p.overview,
      actors:p.vegetation.actors.length/10,colliders:p.vegetation.colliders.length/5,
      source:mesa ? 'VOGS-region':sample(w.region,x,z).source,hashes});
  }
  comparison[code]={rows,meshNames:[...w.field.kit.ids.keys()]};
}
process.stdout.write(JSON.stringify(comparison));

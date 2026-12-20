// Generate the comparison data independently with the production Node CLI's
// world object. No build-bridge code is used for this side of the test.
import {world, sample, atlas} from '../../web/gpu/build/world-sample.mjs';
import {createHash} from 'node:crypto';
const points = {
  JOTR: [[668,-7.6],[732,-7.6],[796,-7.6],[860,-7.6],[924,-7.6],[988,-7.6],
         [0,0],[10323.76,1783.71],[-1398.75,9804.55],[13740.29,2685.8],
         [14357.2,2961.1],[22501.5,9716.5],[33335.1,29717.1],[668,-7.6]],
  OLYM: [[33090.7,-11571.2],[-51148.3,-7304.6],[8546,-9754]],
  YOSE: [[-7655,3077],[1513,1670],[29829,-17602]]
};
const comparison = {};
for (const code of process.argv.slice(2)) {
  const w=world(code), rows=[];
  const visits=[...points[code]];
  if (process.env.REGION_ALL_STARTS==='1') {
    for (const {x,z} of atlas(w).stops) {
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
      source:sample(w.region,x,z).source,hashes});
  }
  comparison[code]={rows,meshNames:[...w.field.kit.ids.keys()]};
}
process.stdout.write(JSON.stringify(comparison));

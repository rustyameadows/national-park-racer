// Offline analogue of build/world-sample.mjs. The native bridge only exposes
// verified manifests and ParkBlock loads, with no browser or file APIs in JS.
import {Field} from './runtime/contours.js';
import {heights} from './runtime/keys.js';
import {unpack} from './runtime/land.js';
import {nursery} from './runtime/understory.js';
import {Banks} from './runtime/water.js';
import {below} from './runtime/wawona.js';
import {Region} from './runtime/region.js';
import {Formation,areaGap,WX,HZ} from './runtime/formation.js';

function read(name) {
  const source = nativeManifest(name);
  if (!source) throw Error('Missing catalogue ' + name);
  return JSON.parse(source);
}
function load(desc) {
  const data = nativePage(JSON.stringify(desc));
  if (!data || data.byteLength !== desc.size) throw Error('Missing or damaged regional data');
  return data;
}

// Only the surveyed 1 m edge is needed to join the clipmap. The native
// ground already owns the large quarter-metre contact sheets.
function skullRim(region) {
  const site = new Formation(region);
  site.meta = read('JOTR-skull');
  if (site.meta.origin.join(',') !== '10320,46,1800') throw Error('Skull Rock datum mismatch');
  const w = WX*2+1;
  site.bed = new Int16Array(load(site.meta.files.bed).buffer);
  if (site.bed.length !== w*(HZ*2+1)) throw Error('Incomplete Skull Rock bed');
  for (let p=0; p<site.bed.length; p+=w)
    for (let i=p+1; i<p+w; i++) site.bed[i] += site.bed[i-1];
  return site.edge();
}

globalThis.openRegion = function(code) {
  const meta=read(code+'-region'), walk=read(code+'-walk');
  const kit=read(code+'-kit'), stands=read(code+'-stands');
  if (meta.code!==code || meta.version!==2 || kit.code!==code || !meta.cells ||
      stands.code!==code || walk.name!==code+'-walk' || meta.tile!==2048 || meta.step!==8 || meta.coarse!==128)
    throw Error('Incompatible regional data for '+code);
  const home=walk.visit.extent, scale=walk.scale;
  const field=new Field(meta,...['ridges','lines',meta.regionOnly?'grades':'rim'].map(n=>load(meta.files[n])),home,scale);
  if (stands.banks) field.banks=new Banks(load(stands.banks));
  // Object.keys must run here, on the unmodified text of the kit manifest.
  // A Foundation Dictionary would lose this prototype-to-actor ordering.
  field.faces=kit.towers?.filter(t=>!t.backdrop).map(t=>t.box);
  field.skyline=kit.towers?.some(t=>t.backdrop);
  field.kit=nursery({fixtures:stands.fixtures,
    crowns:stands.crowns?load(stands.crowns):null,clasts:stands.clasts?load(stands.clasts):null,
    keys:Object.keys(kit.meshes),arms:kit.arms,lite:false,
    sites:stands.sites.map(s=>({...s,samples:load(s.samples),centers:load(s.centers)}))});
  const meshNames=Array.from(field.kit.ids.keys());
  const surveys=new Map((kit.heights||[]).map(s=>[s.name,s]));
  let rim, roadKey, road, newPages, roadID=0;
  const r=Object.assign(Object.create(Region.prototype),field,{
    valley:code==='YOSE', hasRock:code==='JOTR', lite:false,
    limit:meta.regionOnly?27:23, sight:1536, seq:0, cooldown:new Map(), memo:new Map(),
    // Stands.prep builds the JS contact index; the Swift simulation builds
    // that same index from the emitted collider buffer on the native side.
    stands:{start(){},prep(){},surveys:[...surveys.values()].filter(s=>s.step===1),
            relief:Object.fromEntries([...surveys].map(([k,s])=>[k,s.files]))},
    page(key) {
      if (this.memo.has(key)) return this.memo.get(key);
      let grid=field.pages.get(key);
      if (!grid) {
        const spec=surveys.get(key);
        grid=spec ? heights(spec,load(spec.files)) :
          unpack(load(typeof key==='number'?meta.cells[key]:meta.horizon[key.slice(1)]),257);
        newPages++;
      }
      this.memo.set(key,grid);
      return grid;
    },
    backfill(){ for (const key of this.viewQueue) this.page(key); },
    buildQueue:{
      async build(x,z,inputs,longRoad) {
        // Keep exactly the decoded pages selected by Region.make. Never
        // accumulate terrain or previous meshes when travelling across parks.
        field.pages=inputs;
        const patch=field.build(x,z);
        // Input priority changes with proximity. A reorder alone should
        // never regenerate the 1536² lighting and approach atlas.
        const key=longRoad.join(',')+'|'+[...inputs.keys()].sort().join(',');
        if (key!==roadKey) {
          road=field.approach(...longRoad);
          roadKey=key;
          roadID++;
        }
        patch.overview=longRoad;
        patch.approach=road;
        return {patch,ms:0};
      }
    }
  });
  const snap=v=>Math.round(v/64)*64;
  async function prepare(x,z) {
    if (!Number.isFinite(x)||!Number.isFinite(z)||!meta.cells[r.cell(x,z)])
      throw Error('Outside regional terrain coverage');
    newPages=0;
    r.memo.clear();
    if (r.hasRock && areaGap(x,z)>-863) {
      if (!rim) rim=skullRim(r);
      field.siteRim=rim;
    } else field.siteRim=null;
    const tunnel=!!(r.valley && below(x,z,false,true));
    const p=await r.make(snap(x),snap(z),0);
    r.memo.clear();
    // No JS object representing a completed patch is retained by this
    // closure. Large typed arrays cross the bridge without element boxing.
    const metadata=JSON.stringify({code,scale,home,datum:r.datum,x:p.x,z:p.z,blocks:p.blocks,
      meshNames,overview:p.overview,garden:p.garden,bridge:p.bridge,falls:p.falls,grove:p.grove,
      level:p.level,flares:!!p.flares,tunnel,hasSkullRim:!!field.siteRim,pages:field.pages.size,newPages});
    const {vb,alt,type,mask,junctions,inset,valleyBed,approach}=p;
    return {metadata,roadID,vb,alt,type,mask,junctions,inset,valleyBed,approach,...p.vegetation};
  }
  // JSCore drains the resolved, entirely local promise queue before handing
  // control back to Swift. No timer, JavaScript event loop or web worker.
  return function(x,z) {
    const packet={};
    prepare(x,z).then(value=>Object.assign(packet,value),
      e=>{ packet.error=String(e)+' '+(e.stack||''); });
    return packet;
  };
};

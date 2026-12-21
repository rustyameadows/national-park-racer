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

// Field.sample mixes the 1 m survey into the 8 m regional grid in a band
// that is centered on the patch. Keep its two endpoints available to Metal
// so the visible blend can follow the lens between publications. Leave the
// original grade, cut underneath a tower, road mask and colliders intact.
function mesaRelief(field,patch) {
  const delta=new Float32Array(257*257);
  for(let j=-75;j<=75;j++)for(let i=-75;i<=75;i++) {
    if (Math.max(Math.abs(i),Math.abs(j))<32) continue;
    const x=patch.x+i*4,z=patch.z+j*4;
    const base=field.sample(x,z,320,0);
    delta[(j+128)*257+i+128]=base-field.y(x,z);
  }
  return delta;
}

// Moving the clipmap changes which resolution planted a distant instance.
// On the fixed cut meshes use the survey itself for the far root. Return a
// render offset and a draw limit separately. The original placed objects,
// contact shadows and collision buffers stay byte-identical to the source.
function mesaRoots(field,names) {
  const kinds=names.map(s=>s.startsWith('ledge')?1:s.startsWith('scrub')?2:s.startsWith('cedar')?3:s==='yucca'||s==='pear'?4:0);
  const pieces=field.kit.clasts;
  const address=(x,z)=>Math.round(x*50)*4194304+Math.round(z*50);
  const placed=new Set();
  // Authored plates and their shrubs already sit on specific triangles.
  if (pieces) for (let i=0;i<pieces.length;i+=10) placed.add(address(pieces[i]/50,pieces[i+2]/50));
  return patch=>{
    const a=patch.vegetation.actors, roots=new Float32Array(a.length/5);
    const sheets=field.faces.filter(([x,z,w,h])=>Math.abs(patch.x-x)<w+558 && Math.abs(patch.z-z)<h+558);
    for(let i=0,j=0;i<a.length;i+=10,j+=2) {
      const k=kinds[a[i]];
      if (!k) continue;
      const x=a[i+1],z=a[i+3];
      if (placed.has(address(x,z))) continue;
      // The 130 m and 211 m scatter bands share meshes with the
      // half-kilometre plates. Match their aspect ratios in mesa-plants.js
      // to leave room for a gradual fade inside the 47 m streaming margin.
      if (k===1 && Math.abs(a[i+5]/a[i+4]-.261-.368*a[i+7]/(Math.PI*2))<.00001) roots[j+1]=122;
      else if (k===1 && Math.abs(a[i+6]/a[i+4]-.717)<.00001) roots[j+1]=194;
      else if (k===2) roots[j+1]=212;
      for(const [e,n,w,h,,rim] of sheets) {
        if (Math.abs(x-e)>w-rim || Math.abs(z-n)>h-rim) continue;
        const sink=k===1?a[i+5]*.182:k===2?a[i+4]*.024:k===3?a[i+6]*.06:0;
        const offset=field.y(x,z)-sink-a[i+2];
        if (Number.isFinite(offset)) roots[j]=offset;
        break;
      }
    }
    return roots;
  };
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
  const anchor=code==='VOGS'?mesaRoots(field,meshNames):null;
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
        if (anchor) {
          patch.mesaRoots=anchor(patch);
          patch.mesaDelta=mesaRelief(field,patch);
        }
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
    return {metadata,roadID,vb,alt,type,mask,junctions,inset,valleyBed,approach,
            mesaDelta:p.mesaDelta,mesaRoots:p.mesaRoots,...p.vegetation};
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

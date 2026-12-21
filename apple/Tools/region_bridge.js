// Offline analogue of build/world-sample.mjs. The native bridge only exposes
// verified manifests and ParkBlock loads, with no browser or file APIs in JS.
import {Field} from './runtime/contours.js';
import {heights} from './runtime/keys.js';
import {contact,unpack,smooth,roadWidth} from './runtime/land.js';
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

// Scenic objects are planted on one of two height fields. When the
// patch moves by 64 m, the 1 m contact sheet can be replaced by a 4 m
// triangle well inside the view. Ease roots onto that same parent along
// with the visible earth. Never move the physical instance or collider.
function mojaveRoots(names) {
  const kinds=names.map(name=>/^(clast|larrea|leaf|scrub|flower|tuft|scree)\d+$/.exec(name)?.[1]);
  const near=(a,b)=>Math.abs(a-b)<.00001;
  return patch=>{
    const a=patch.vegetation.actors,roots=new Float32Array(a.length/10*4);
    // The inner 65 × 65 parent vertices coincide with every fourth
    // sample of the contact sheet, including its boundary vertices.
    function parent(dx,dz){
      const u=dx*.25+32,v=dz*.25+32,i=Math.floor(u),j=Math.floor(v),s=u-i,t=v-j;
      const alt=patch.alt,k=(j*257+i)*4;
      return s+t<=1 ? alt[k]*(1-s-t)+alt[k+4]*s+alt[k+1028]*t :
        alt[k+1032]*(s+t-1)+alt[k+1028]*(1-s)+alt[k+4]*(1-t);
    }
    for(let i=0,j=0;i<a.length;i+=10,j+=4){
      const kind=kinds[a[i]];
      if(!kind)continue;
      const x=a[i+1],z=a[i+3],dx=x-patch.x,dz=z-patch.z;
      const extent=Math.max(Math.abs(dx),Math.abs(dz));
      if(extent<127.99){
        roots[j]=parent(dx,dz)-contact(patch,x,z);
      }
      // Several scatter bands in mojave-forms.js share a mesh but
      // generate over different radii. Identify them by the placement
      // ratios. Reserve the camera margin and both halves of the LOD fade.
      const angle=a[i+7]/(2*Math.PI),h=a[i+5]/a[i+4],d=a[i+6]/a[i+4];
      if(kind==='clast'){
        if(near(d,.81))roots[j+1]=48;                         // splinters at 105 m
        else if(near(d,.791))roots[j+1]=92;                  // satellites at 149 m
        else if(near(h,.483+.442*angle))roots[j+1]=78;       // inner scoria
        else if(!near(d,.53+.47*angle))roots[j+1]=143;       // small plates
        else roots[j+1]=389;                                 // surveyed boulders
      }else if(kind==='larrea'||kind==='leaf'){
        if(near(h,.781+.325*(d-.893)/.18))roots[j+1]=150;   // short shoulder band
        else if(near(h,.641+.371*angle))roots[j+1]=209;
        else roots[j+1]=239;
      }else if(kind==='scrub')roots[j+1]=near(a[i+8],.896)?48:150;
      else if(kind==='flower')roots[j+1]=36;
      else if(kind==='tuft')roots[j+1]=77;
    }
    return roots;
  };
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
// centered on the patch, then into the 32 m hills. Supply both differences
// so the visible blend can follow the lens between publications. Leave the
// original grade, cut underneath a tower, road mask and colliders intact.
function mesaRelief(field,patch) {
  const delta=new Float32Array(257*257*2);
  for(let j=-75;j<=75;j++)for(let i=-75;i<=75;i++) {
    const r=Math.max(Math.abs(i),Math.abs(j)),k=(j+128)*257+i+128;
    if(r<32)continue;
    const x=patch.x+i*4,z=patch.z+j*4;
    const base=field.sample(x,z,320,0);
    if(!field.support) {
      delta[k*2]=base-field.y(x,z);
      continue;
    }
    // Utah mixes both the road grade and the 1 m relief. Store the
    // offset to the regional grid in R. The inner 64 cells of G hold
    // the full shift from the graded fine surface to that same grid.
    const bed=field.support[k];
    delta[k*2]=base-bed;
    if(r>=64)continue;
    const fine=field.y(x,z), mask=patch.mask, m=((j*8+512)*1024+i*8+512)*4;
    const kind=mask[m+1]&7;
    let grade=0;
    if(kind && kind!==3) {
      const d=Math.abs(32*(mask[m]-128)+(mask[m+1]>>3))/384;
      const width=roadWidth(kind)+mask[m+2]/24;
      const fit=1-smooth(width+.48,width+3.28,d);
      // Invert the two falloffs in Field.sample in their original order.
      const rise=(base-fine)*smooth(182,300,r*4);
      grade=(fine+rise-bed)/(1-smooth(188,255,r*4))-fit*rise;
    }
    delta[k*2+1]=base-fine+grade;
  }
  // The 16 m ring replaces the local grid with those same hill pages.
  // Only sample the visible part of the transition, before it submerges.
  for(let j=-110;j<=110;j++)for(let i=-110;i<=110;i++) {
    if (Math.max(Math.abs(i),Math.abs(j))<64) continue;
    const x=patch.x+i*16,z=patch.z+j*16;
    delta[((j+128)*257+i+128)*2+1]=field.sample(x,z,2100,0)-field.sample(x,z,900,0);
  }
  return delta;
}

// The shared generator gives plant() the unrecessed support grid only
// while it places the instances. Keep a reference to that same 4 m grid
// through the render-offset calculation. GPU triangles can be lowered by
// over 70 m under a tower and must never be used for these roots.
class UtahField extends Field {
  get surface(){return this.ground;}
  set surface(grids) {
    this.ground=grids;
    if(grids)this.support=grids[1].support;
  }
}
function mesaSupport(field,patch) {
  const grid=field.support;
  if(grid?.length!==257*257)throw Error('Missing Utah plant support');
  function height(i,j,wide) {
    const k=(j+128)*257+i+128,d=Math.max(Math.abs(i),Math.abs(j));
    if(d<32||d>=75)return grid[k];
    const base=grid[k]+patch.mesaDelta[k*2];
    return wide || d>=64 ? base:base-patch.mesaDelta[k*2+1];
  }
  return (x,z,wide,stride=1)=>{
    const u=(x-patch.x)/4/stride,v=(z-patch.z)/4/stride;
    const a=Math.floor(u),b=Math.floor(v),s=u-a,t=v-b,i=a*stride,j=b*stride;
    const right=height(i+stride,j,wide),bottom=height(i,j+stride,wide);
    return s+t<=1 ? height(i,j,wide)*(1-s-t)+right*s+bottom*t :
      height(i+stride,j+stride,wide)*(s+t-1)+bottom*(1-s)+right*(1-t);
  };
}

// Moving the clipmap changes which resolution planted a distant instance.
// On the fixed cut meshes use the survey itself for the far root. Return a
// render offset and a draw limit separately. The original placed objects,
// contact shadows and collision buffers stay byte-identical to the source.
function mesaRoots(field,names) {
  const kinds=names.map(s=>s.startsWith('ledge')?1:s.startsWith('scrub')?2:s.startsWith('cedar')?3:s==='yucca'||s==='pear'||s.startsWith('rice')||s==='bloom'?4:0);
  const pieces=field.kit.clasts;
  const address=(x,z)=>Math.round(x*50)*4194304+Math.round(z*50);
  const placed=new Set();
  // Authored plates and their shrubs already sit on specific triangles.
  if (pieces) for (let i=0;i<pieces.length;i+=10) placed.add(address(pieces[i]/50,pieces[i+2]/50));
  return patch=>{
    const a=patch.vegetation.actors, roots=new Float32Array(a.length/10*4);
    const floor=mesaSupport(field,patch);
    const sheets=field.faces.filter(([x,z,w,h])=>Math.abs(patch.x-x)<w+558 && Math.abs(patch.z-z)<h+558);
    for(let i=0,j=0;i<a.length;i+=10,j+=4) {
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
      const sink=k===1?a[i+5]*.182:k===2?a[i+4]*.024:k===3?a[i+6]*.06:0;
      const y=a[i+2]+sink;
      if(sheets.some(([e,n,w,h,,rim])=>Math.abs(x-e)<=w-rim && Math.abs(z-n)<=h-rim)) {
        roots[j]=field.y(x,z)-y;
        continue;
      }
      const r=Math.max(Math.abs(x-patch.x),Math.abs(z-patch.z));
      if(r<300) {
        const fine=floor(x,z,false);
        roots[j]=fine-y;
        if(r>=128)roots[j+2]=floor(x,z,true)-fine;
      } else if(r<511.98) {
        roots[j+3]=floor(x,z,true,2)-y;
      }
    }
    return roots;
  };
}

globalThis.openRegion = function(code,stage=false) {
  const base=read(code+'-region'), walk=read(stage?code:code+'-walk');
  const meta=stage?{...base,stage:true,flares:{...base.flares,...base.widths}}:base;
  const kit=read(code+'-kit'), stands=read(code+'-stands');
  if (meta.code!==code || meta.version!==2 || kit.code!==code || !meta.cells ||
      stands.code!==code || walk.name!==(stage?code:code+'-walk') || !!walk.stage!==stage ||
      meta.tile!==2048 || meta.step!==8 || meta.coarse!==128)
    throw Error('Incompatible regional data for '+code);
  const home=walk.visit.extent, scale=walk.scale;
  const layers=['ridges',stage?'race':'lines',stage?'deck':meta.regionOnly?'grades':'rim'];
  const Terrain=code==='VOGS'?UtahField:Field;
  const field=new Terrain(meta,...layers.map(n=>load(meta.files[n])),home,scale);
  if (stands.banks) field.banks=new Banks(load(stands.banks));
  // Object.keys must run here, on the unmodified text of the kit manifest.
  // A Foundation Dictionary would lose this prototype-to-actor ordering.
  field.faces=kit.towers?.filter(t=>!t.backdrop).map(t=>t.box);
  field.skyline=kit.towers?.some(t=>t.backdrop);
  field.kit=nursery({fixtures:stands.fixtures,faces:field.faces,
    crowns:stands.crowns?load(stands.crowns):null,clasts:stands.clasts?load(stands.clasts):null,
    keys:Object.keys(kit.meshes),arms:kit.arms,lite:false,
    sites:stands.sites.map(s=>({...s,samples:load(s.samples),centers:load(s.centers)}))});
  const meshNames=Array.from(field.kit.ids.keys());
  const anchor=code==='VOGS'?mesaRoots(field,meshNames):meta.regionOnly?mojaveRoots(meshNames):null;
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
        if (meta.regionOnly) patch.mesaDelta=mesaRelief(field,patch);
        if (anchor) patch.mesaRoots=anchor(patch);
        if (code==='VOGS')field.support=null;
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
  if (meta.regionOnly) {
    r.station=load(walk.files.journal);
    r.loopLength=walk.loopLength;
  }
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
      level:p.level,spans:p.spans||[],courts:!!p.courts,flares:!!p.flares,tunnel,
      hasSkullRim:!!field.siteRim,pages:field.pages.size,newPages});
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

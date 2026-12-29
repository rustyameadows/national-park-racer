import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {regions,texas,canyon,read,here} from './game.mjs';
import {esc,icon,num,viewLink,parkLine} from './blocks.mjs';
import {locationFor} from './locations.mjs';
import {courseLayers,bendPhotos,bendNames,bendLayers,bendCredit,canyonLayers,canyonWindows,canyonCredit,pacificLayers,pacificWindows,pacificCredit,pacificSheets,stairSheets,stairLayers,stairWindows,stairCredit,sierraLayers,sierraWindows,sierraSheets,sierraCredit,passageLayers,passageWindows,passageSheets,passageCredit,mesaWindows,mesaLayers,mesaSheets,mesaCredit} from './route-maps.mjs';

// Stage the same guides and arrival coordinates as the game. Only the
// simplified lines and the map plates enter the static book.
execFileSync('python3',['-B',resolve(here,'tools/guide_maps.py')]);
const maps='geography/fieldwork/island-time/maps/';
const sheets=JSON.parse(read(maps+'sheets.json'));
const region=JSON.parse(read(maps+'island.json'));
const box=([l,t,w,h])=>`x="${l}" y="${t}" width="${w}" height="${h}"`;
const image=(src,r)=>`<image href="${src}" ${box(r)} preserveAspectRatio="none"/>`;
const miles=m=>(m/1609.344).toFixed(2)+' mi';
const staged=code=>JSON.parse(read('game-guide/.work/paths/'+code+'.json'));
const mojave=Object.fromEntries(['JOTR','AMBO','KELS','ARTD'].map(code=>[code,staged(code).atlas]));
export const atlasFor=code=>regions[code]?.atlas??mojave[code];
const orthos=JSON.parse(read('geography/fieldwork/blue-ridge/data/rasters.json')).aerial;
const surveys={
  JOTR:['jotr-valley','jotr-pinto','jotr-skull','jotr-keys','jotr-arch','jotr-cholla','jotr-west','jotr-north','jotr-south','jotr'],
  AMBO:['ambo','ambo-road','ambo-town'],KELS:['kels','kels-road','kels-sand'],
  ARTD:['artd','artd-spur','artd-mouth'],
  SHEN:['shen','skyline','pky-mid','buck'],ABBT:['peaks-c','abbott-plan'],
  LINN:['linn','linn-route','pilot'],SMKY:['cove','roaring-b','sugar-trail','grsm']
};
const firstRoute={SHEN:0,ABBT:0,LINN:0,SMKY:1,JOTR:0,AMBO:1,KELS:0,ARTD:0,SEQU:2,KICA:0,TIOG:0,DIAB:1,DECP:0,EBEY:1,AKAK:0,HILO:2,HAVO:1,COCR:1,BOQU:0,CHIS:0,ROSS:1,ELEN:0,WACA:0,BONI:3,WUPA:1,GRCA:0,BALD:0,MEND:0,PSUR:0,LEOC:1,AMPH:0,HOGB:0,LCYN:0,BURR:0,GOOS:0,VALL:1,MOKI:0,NABR:2};
const pageCode=code=>code==='SMKY'?'grsm':code==='BONI'?'sucr':code==='BALD'?'redw':code==='AMPH'?'brca':code.toLowerCase();
// Insert the higher-resolution windows at their own UTM bounds. Both ends
// of the Loop Road guide retain the same frame, even at the reverse link.
const orbit=JSON.parse(read('geography/fieldwork/grand-canyon-country/maps/trip.json')).satellite;
const volcano=['north','lava','approach','cinders','painted','saddle','descent','valley','doney','grass','citadel','bonito','overlook','wupatki'];
const arizona={
  WACA:['flagstaff','pine','island'],
  BONI:volcano,WUPA:volcano,
  GRCA:['south','west','grapevine','buggeln','red','tusayan','east','duck','grandview','moran','lipan']
};

export function guideLink(code,title,caption=title){
  const line=atlasFor(code).guides.find(g=>g.title===title);
  assert(line,code+' · '+title);
  return `<a href="/world/courses/${pageCode(code)}/?guide=${line.stop}&amp;distance=0&amp;focus=guide#explore-paths">${esc(caption)}</a>`;
}

export function guideMap(code){
  const atlas=atlasFor(code);
  const [east,north]=regions[code]?.utm??atlas.utm;
  const {sheet,digest,paths}=staged(code);
  const {guides,stops,lines,names,bounds}=atlas;
  assert.equal(digest,atlas.sha256);
  assert.equal(paths.length,guides.length);
  const selected=firstRoute[code];
  const picture=([w,s,e,n])=>[w-east,north-n,e-w,n-s];
  const bend=Boolean(texas[code]);
  const ca=pacificSheets[code];
  const orbitSheet=ca&&pacificLayers[ca[0]+'-wide'];
  const az=canyon[code]&&arizona[code];
  const baseArizona=az&&canyonLayers[az[0]];
  const ut=stairSheets[code],whole=ut&&stairLayers[ut[0]+'-wide'];
  const county=mesaSheets[code],desert=mesaLayers['mes-wide'];
  const high=sierraSheets[code];
  const passageView=passageSheets[code];
  const older=courseLayers[code.toLowerCase()+'-area'];
  const area=older?picture(older.bounds):high||passageView||ca||ut||county?bounds:az?picture(baseArizona.bounds):bend?bounds:picture(sheets[code].bounds);
  const local=bend&&bendPhotos[bendNames[code]];
  if(bend)assert.deepEqual(picture(bendLayers.aerial.bounds),bounds);
  const base=picture(region.bounds);
  // Both volcano shots use this common frame. The wider mosaic fills
  // areas outside the two detailed windows on the long through drive.
  const layers=sheet==='HAVO'?['HAVO','COCR']:[code];
  const inset=(source,rect)=>'<g mask="url(#window-x)"><g mask="url(#window-y)">'+image(source,rect)+'</g></g>';
  // Use elevation around the edges of the flight window. Each inset
  // keeps its own extent and sampling pitch, including a walk off-road.
  const areaSheets=(prefix,items,derived,original)=>{
    const hill=derived[items[0].slice(0,3)+'-relief'];
    return image('/'+prefix+'/maps/'+hill.file,picture(hill.bounds))+items.map(key=>{
      const {file,bounds}=derived[key]??original[key];
      assert(file.endsWith('.webp'),key);
      return inset('/'+prefix+'/'+(derived[key]?'maps':'imagery')+'/'+file,picture(bounds));
    }).join('');
  };
  const chart=older?image('/references/courses/'+code.toLowerCase()+'-map.webp',area)+
    (code==='JOTR'?inset('/references/courses/jotr-valley-map.webp',picture(courseLayers['jotr-valley'].bounds)):''):
    image('/paths/'+sheet+'.png',bounds);
  const layersForCourse=()=>{
    const [l,t,w,h]=area;
    for(const [x,z] of [...stops.map(p=>[p.x,p.z]),...paths.flat()]){
      assert(x>=l&&x<=l+w&&z>=t&&z<=t+h,code+' point outside aerial');
    }
    return image('/'+older.folder+'/'+older.file,area)+surveys[code].map(key=>{
      const sheet=courseLayers[key];
      const src=sheet?'/'+sheet.folder+'/'+sheet.file:'/field/orthos/'+key+'.jpg';
      return inset(src,picture((sheet??orthos[key]).bounds));
    }).join('');
  };
  const photo=older?layersForCourse():high?areaSheets('sierra',high,sierraLayers,sierraWindows):passageView?areaSheets('passage',passageView,passageLayers,passageWindows):county?image('/mesa/maps/'+desert.file,picture(desert.bounds))+
    county.map(name=>{
      const key='mes-'+name;
      const {file,bounds}=mesaLayers[key]??mesaWindows[key];
      assert(file.endsWith('.webp'),file);
      return inset('/mesa/'+(mesaLayers[key]?'maps':'imagery')+'/'+file,picture(bounds));
    }).join(''):ut?image('/staircase/maps/'+whole.file,picture(whole.bounds))+
    (code==='AMPH'?['bry-rim']:['ctr-byway','ctr-approach','ctr-canyon','ctr-bend']).map(name=>{
      const {bounds,file}=stairLayers[name];
      return inset('/staircase/maps/'+file,picture(bounds));
    }).join('')+ut.slice(1).map(name=>{
      const {bounds,file}=stairWindows[ut[0]+'-'+name];
      return inset('/staircase/imagery/'+file,picture(bounds));
    }).join(''):ca?image('/coast/maps/'+orbitSheet.file,picture(orbitSheet.bounds))+
    ca.slice(1).map(name=>{
      const {bounds,file}=pacificWindows[ca[0]+'-'+name];
      return inset('/coast/imagery/'+file,picture(bounds));
    }).join(''):az?image('/canyon/maps/'+orbit.file,picture(orbit.bounds))+
    inset('/canyon/maps/'+baseArizona.file,area)+az.slice(1).map(key=>{
    const {file,bounds}=canyonLayers[key]??canyonWindows[key];
    return inset('/canyon/'+(canyonLayers[key]?'maps':'imagery')+'/'+file,picture(bounds));
  }).join(''):bend?image('/bend/maps/aerial.webp',bounds)+
    inset('/bend/'+local.folder+'/'+local.file,picture(local.bounds)):
    image('/island/maps/island-color.webp',base)+layers.map(id=>{
    const rect=picture(sheets[id].bounds);
    // Fade the detailed window into the regional mosaic over its outer
    // four per cent. The dates of adjoining scenes can differ.
    return inset('/island/maps/'+id+'-color.webp',rect);
  }).join('');
  const roads=lines.filter(l=>l.kind>0).map(l=>{
    const xy=l.xy.map(n=>Math.round(n*10)/10);
    return `<path class="path-kind-${l.kind}" d="M${xy.join(' ')}"><title>${esc(names[l.name])}</title></path>`;
  }).join('');
  const pins=stops.filter(s=>!guides.some(g=>g.stop===s.i)).map(s=>
    `<a class="guide-pin" href="#image-${code.toLowerCase()}-${s.i}" data-arrival data-x="${s.x}" data-z="${s.z}" aria-label="Open ${esc(s.name)} at Explore start ${s.i+1}" title="${esc(s.name)}"><span>${num(s.i+1)}</span></a>`).join('');
  const other=({COCR:'HAVO',HAVO:'COCR',BOQU:'ELEN',ELEN:'BOQU',BONI:'WUPA',WUPA:'BONI',HOGB:'BURR',BURR:'HOGB'})[code];
  const across=g=>g.span>(bend?100000:30000);
  const through=guides.find(across);
  const reverse=other&&regions[other].atlas.guides.find(across);
  if(other)assert(Math.abs(through.span-reverse.span)<.01);
  const returnLink=other?`<a class="guide-back" data-from="${through.stop}" data-to="${reverse.stop}" hidden href="/world/courses/${pageCode(other)}/#explore-paths">Same spot in reverse ${icon('next')}</a>`:'';
  const rows=guides.map((g,i)=>{
    const start=stops[g.stop];
    if(!mojave[code])assert.equal(start.name,g.title);
    const intro=start.name===g.title?start.sub:start.name+' · '+start.sub;
    return `<button type="button" data-guide-stop="${g.stop}" aria-pressed="${i===selected}" data-total="${g.span.toFixed(2)}" data-start="image-${code.toLowerCase()}-${g.stop}" data-intro="${esc(intro)}" data-samples="${JSON.stringify(paths[i])}">
        <strong>${esc(g.title)}</strong><span>${miles(g.span)} · ${start.minutes} min</span></button>`;
  }).join('');
  const line=guides[selected];
  const run=paths[selected];
  const options=(label,key,set,active)=>`<div class="switch" role="group" aria-label="${label}">${set.map(([id,text])=>
    `<button type="button" data-${key}="${id}" aria-pressed="${id===active}">${text}</button>`).join('')}</div>`;
  return `<figure id="explore-paths" data-search="Explore paths" class="guide-board"${older?` data-sheet="${area.join(' ')}"`:bend?' data-wide=""':az?` data-region="${az[0]}" data-sheet="${bounds.join(' ')}"`:''} data-area="${area.join(' ')}" data-first="${selected}">
    <div class="guide-title"><div>${parkLine(locationFor(code))}<strong>Explore paths</strong></div>${viewLink('this Explore path')}</div>
    <div class="guide-layout">
      <div class="guide-column">
        <div class="guide-actions">
          ${options('Explore map layer','surface',[['game','Game'],['satellite',older||high||passageView||ca||ut||county||bend||az?'Aerial':'Satellite']],'game')}
          ${options('Explore map scale','focus',[['area','Area'],['guide','Guide'],['close','Closer']],'guide')}
        </div>
        <div class="guide-canvas">
          <svg viewBox="${area.join(' ')}" role="img" aria-label="Explore paths · ${esc(regions[code]?.name??locationFor(code))}, north up" preserveAspectRatio="xMidYMid meet">
            <defs>
              <linearGradient id="fade-x"><stop stop-color="white" stop-opacity="0"/><stop offset=".04" stop-color="white"/><stop offset=".96" stop-color="white"/><stop offset="1" stop-color="white" stop-opacity="0"/></linearGradient>
              <linearGradient id="fade-y" href="#fade-x" x1="0" x2="0" y1="0" y2="1"/>
              <mask id="window-x" maskContentUnits="objectBoundingBox"><rect width="1" height="1" fill="url(#fade-x)"/></mask>
              <mask id="window-y" maskContentUnits="objectBoundingBox"><rect width="1" height="1" fill="url(#fade-y)"/></mask>
            </defs>
            <g data-plate="game">${chart}</g>
            <g data-plate="satellite" display="none">${photo}</g>
            <g class="guide-roads">${roads}</g>
            <path class="guide-outline" d="M${run.map(([x,z])=>x+' '+z).join(' ')}"/>
            <path class="guide-ink"/>
            <rect class="guide-end"/>
            <circle class="guide-now"/>
          </svg>
          <span class="guide-north">↑ N</span>
          <span class="guide-scale"></span>
          ${pins}
        </div>
        <div class="guide-distance"><strong data-travel>${esc(line.title)}</strong><span data-span>0.00 / ${miles(line.span)}</span></div>
        <input aria-label="Distance on the Explore guide" type="range" min="0" max="${line.span.toFixed(2)}" step="any" value="0">
        <div class="guide-key"><span>Guide</span><span>Road or trail</span><span>Free start</span></div>
        <p class="guide-credit" hidden>${older?esc(older.source.credit)+'.':high?sierraCredit+' · Relief outside the aerial coverage.':passageView?passageCredit+" · Relief outside the aerial coverage.":county?mesaCredit+' · Landsat, USGS, 2024 outside the aerial windows.':ut?stairCredit+' · Landsat, USGS, 2024 outside the aerial windows.':ca?pacificCredit+'. Landsat scenes courtesy of USGS, 2024. Grey marks gaps in both satellite scenes.':az?canyonCredit+' · Landsat 9, USGS, June 27, 2025 outside the aerial survey.':bend?bendCredit+' · USGS relief outside the aerial survey.':'Contains modified Copernicus Sentinel data (2025, 2026).'}</p>
      </div>
      <div class="guide-side">
        <div role="group" aria-label="Guided drives">${rows}</div>
        <div class="guide-intro"><p>${esc(stops[line.stop].sub)}</p><a data-arrival href="#image-${code.toLowerCase()}-${line.stop}">View the start ${icon('expand')}</a>${returnLink}</div>
      </div>
    </div>
    <figcaption>Choose a guide, then select a point on its path or drag the slider. Select a numbered start to open the view. Distances and times follow Explore.</figcaption>
  </figure>`;
}

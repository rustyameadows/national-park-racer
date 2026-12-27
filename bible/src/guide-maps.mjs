import {execFileSync} from 'node:child_process';
import assert from 'node:assert/strict';
import {resolve} from 'node:path';
import {islands,read,here} from './game.mjs';
import {esc,icon,num,viewLink,parkLine} from './blocks.mjs';
import {locationFor} from './locations.mjs';

// Extract from the same pages as the game. Only the lossless map images
// enter the static site. The simplified paths travel in each HTML file.
execFileSync('python3',['-B',resolve(here,'tools/guide_maps.py')]);
const maps='geography/fieldwork/island-time/maps/';
const sheets=JSON.parse(read(maps+'sheets.json'));
const region=JSON.parse(read(maps+'island.json'));
const box=([l,t,w,h])=>`x="${l}" y="${t}" width="${w}" height="${h}"`;
const image=(src,r)=>`<image href="${src}" ${box(r)} preserveAspectRatio="none"/>`;
const miles=m=>(m/1609.344).toFixed(2)+' mi';
const firstRoute={AKAK:0,HILO:2,HAVO:1,COCR:1};

export function guideLink(code,title,caption=title){
  const line=islands[code].atlas.guides.find(g=>g.title===title);
  assert(line,code+' · '+title);
  return `<a href="/world/courses/${code.toLowerCase()}/?guide=${line.stop}&amp;distance=0&amp;focus=guide#explore-paths">${esc(caption)}</a>`;
}

export function guideMap(code){
  const {atlas,utm:[east,north]}=islands[code];
  const {sheet,digest,paths}=JSON.parse(read('bible/.work/paths/'+code+'.json'));
  const {guides,stops,lines,names,bounds}=atlas;
  assert.equal(digest,atlas.sha256);
  assert.equal(paths.length,guides.length);
  const selected=firstRoute[code];
  const picture=([w,s,e,n])=>[w-east,north-n,e-w,n-s];
  const area=picture(sheets[code].bounds);
  const base=picture(region.bounds);
  // Both volcano shots use this common frame. The wider mosaic fills
  // areas outside the two detailed windows on the long through drive.
  const layers=sheet==='HAVO'?['HAVO','COCR']:[code];
  const photo=image('/island/maps/island-color.webp',base)+layers.map(id=>{
    const rect=picture(sheets[id].bounds);
    // Fade the detailed window into the regional mosaic over its outer
    // four per cent. The dates of adjoining scenes can differ.
    return `<g mask="url(#window-x)"><g mask="url(#window-y)">${image('/island/maps/'+id+'-color.webp',rect)}</g></g>`;
  }).join('');
  const roads=lines.filter(l=>l.kind>0).map(l=>{
    const xy=l.xy.map(n=>Math.round(n*10)/10);
    return `<path class="path-kind-${l.kind}" d="M${xy.join(' ')}"><title>${esc(names[l.name])}</title></path>`;
  }).join('');
  const pins=stops.filter(s=>!guides.some(g=>g.stop===s.i)).map(s=>
    `<a class="guide-pin" href="#image-${code.toLowerCase()}-${s.i}" data-arrival data-x="${s.x}" data-z="${s.z}" aria-label="Open ${esc(s.name)} at Explore start ${s.i+1}" title="${esc(s.name)}"><span>${num(s.i+1)}</span></a>`).join('');
  const other=code==='COCR'?'HAVO':code==='HAVO'?'COCR':null;
  const through=guides.find(g=>g.span>30000);
  const reverse=other&&islands[other].atlas.guides.find(g=>g.span>30000);
  const returnLink=other?`<a class="guide-back" data-from="${through.stop}" data-to="${reverse.stop}" hidden href="/world/courses/${other.toLowerCase()}/#explore-paths">Same spot in reverse ${icon('next')}</a>`:'';
  const rows=guides.map((g,i)=>{
    const start=stops[g.stop];
    assert.equal(start.name,g.title);
    return `<button type="button" data-guide-stop="${g.stop}" aria-pressed="${i===selected}" data-total="${g.span.toFixed(2)}" data-start="image-${code.toLowerCase()}-${g.stop}" data-intro="${esc(start.sub)}" data-samples="${JSON.stringify(paths[i])}">
        <strong>${esc(g.title)}</strong><span>${miles(g.span)} · ${start.minutes} min</span></button>`;
  }).join('');
  const line=guides[selected];
  const run=paths[selected];
  const options=(label,key,set,active)=>`<div class="switch" role="group" aria-label="${label}">${set.map(([id,text])=>
    `<button type="button" data-${key}="${id}" aria-pressed="${id===active}">${text}</button>`).join('')}</div>`;
  return `<figure id="explore-paths" data-search="Explore paths" class="guide-board" data-area="${area.join(' ')}" data-first="${selected}">
    <div class="guide-title"><div>${parkLine(locationFor(code))}<strong>Explore paths</strong></div>${viewLink('this Explore path')}</div>
    <div class="guide-layout">
      <div class="guide-column">
        <div class="guide-actions">
          ${options('Explore map layer','surface',[['game','Game'],['satellite','Satellite']],'game')}
          ${options('Explore map scale','focus',[['area','Area'],['guide','Guide'],['close','Closer']],'guide')}
        </div>
        <div class="guide-canvas">
          <svg viewBox="${area.join(' ')}" role="img" aria-label="Explore paths · ${esc(islands[code].name)}, north up" preserveAspectRatio="xMidYMid meet">
            <defs>
              <linearGradient id="fade-x"><stop stop-color="white" stop-opacity="0"/><stop offset=".04" stop-color="white"/><stop offset=".96" stop-color="white"/><stop offset="1" stop-color="white" stop-opacity="0"/></linearGradient>
              <linearGradient id="fade-y" href="#fade-x" x1="0" x2="0" y1="0" y2="1"/>
              <mask id="window-x" maskContentUnits="objectBoundingBox"><rect width="1" height="1" fill="url(#fade-x)"/></mask>
              <mask id="window-y" maskContentUnits="objectBoundingBox"><rect width="1" height="1" fill="url(#fade-y)"/></mask>
            </defs>
            <g data-plate="game">${image('/paths/'+sheet+'.png',bounds)}</g>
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
        <p class="guide-credit" hidden>Contains modified Copernicus Sentinel data (2025, 2026).</p>
      </div>
      <div class="guide-side">
        <div role="group" aria-label="Guided drives">${rows}</div>
        <div class="guide-intro"><p>${esc(stops[line.stop].sub)}</p><a data-arrival href="#image-${code.toLowerCase()}-${line.stop}">View the start ${icon('expand')}</a>${returnLink}</div>
      </div>
    </div>
    <figcaption>Choose a guide, then select a point on its path or drag the slider. Select a numbered start to open the view. Distances and times follow Explore.</figcaption>
  </figure>`;
}

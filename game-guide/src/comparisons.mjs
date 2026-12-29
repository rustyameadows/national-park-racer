import assert from 'node:assert/strict';
import {regions} from './game.mjs';
import {esc,viewLink,icon,parkLine} from './blocks.mjs';
import {locationFor} from './locations.mjs';
import {file} from './field.mjs';

const outside=(url,label)=>`<a href="${esc(url)}" target="_blank" rel="noreferrer">${esc(label)} ${icon('out')}</a>`;
// The camera station is the first pair of coordinates. The second pair
// supplies a direction, not a geographic subject or a range measurement.
function cameraMap(code,frame,{cards,resolveFrame,backdrop,zone,widthMetres}){
  const {atlas,utm:[east,north]}=regions[code];
  const viewpoints=cards[code];
  assert.equal(viewpoints.length,atlas.stops.length+1);
  const pose=typeof frame==='number'?viewpoints[frame]:
    frame.startsWith('parks/')?viewpoints.at(-1):resolveFrame?.(code,frame,viewpoints);
  assert(pose&&pose.length===7,code+' '+frame);
  const [x,z,lookX,lookZ,above,pitch,lens]=pose;
  const bearing=(360+Math.atan2(lookX-x,z-lookZ)*180/Math.PI)%360;
  const facing=String(Math.round(bearing)%360).padStart(3,'0')+'°';
  const which=atlas.stops.map(s=>({...s,d:Math.hypot(s.x-x,s.z-z)})).sort((a,b)=>a.d-b.d)[0];
  const {bounds:[w,s,e,n],credit,src}=backdrop(code,[east+x,north-z],[east+which.x,north-which.z]);
  // Draw directly in local metres. The north edge of the image is z=0.
  const cx=x+east-w,cy=z+n-north,tx=which.x+east-w,ty=which.z+n-north;
  const W=e-w,H=n-s;
  assert([cx,tx].every(k=>k>=0&&k<=W)&&[cy,ty].every(k=>k>=0&&k<=H),code+' camera outside registered map');
  const width=Math.min(W,H*1.6,Math.max(2.35*which.d,widthMetres[code]));
  const height=width/1.6,unit=width/480;
  const left=Math.max(0,Math.min(W-width,(cx+tx-width)*.5));
  const top=Math.max(0,Math.min(H-height,(cy+ty-height)*.5));
  const segment=[1000,500,200,100,50].find(d=>d<=width*.24);
  const onTop=which.d/unit<33;
  const start=esc(which.name);
  const heading=esc('Parkbound camera facing '+facing+' from grid north near '+which.name);
  const link='#image-'+code.toLowerCase()+'-'+which.i;
  const span=which.d<1000?Math.round(which.d)+' m':(which.d/1000).toFixed(2)+' km';
  const line=onTop?'':`<path d="M${tx} ${ty} L${cx} ${cy}" stroke="#fff" stroke-dasharray="${unit*7} ${unit*5}" stroke-width="${unit*2}"/>
      <circle cx="${tx}" cy="${ty}" r="${unit*10}" stroke-width="${unit*3}" fill="#111" stroke="white"/>`;
  const scale=`<path d="M0 0v6h${segment/unit}v-6" fill="none" stroke="#fff" stroke-width="3"/>
      <text x="0" y="-7">${segment} m</text>`;
  return `<details class="game-camera" data-camera="${code}" data-heading="${bearing.toFixed(2)}">
    <summary>Game camera · ${facing} from grid north</summary>
    <div class="camera-layout">
    <svg role="img" aria-label="${heading}" viewBox="${left} ${top} ${width} ${height}">
      <image href="${src}" width="${W}" height="${H}" preserveAspectRatio="none"/>
      ${line}
      <g transform="translate(${cx} ${cy}) scale(${unit}) rotate(${bearing})">
        <path d="M0-24 L14 15 0 9 -14 15Z" fill="white" stroke="#111" stroke-width="3" stroke-linejoin="round"/>
      </g>
      <g class="camera-scale" transform="translate(${left} ${top}) scale(${unit})">
        <path d="M451 46V19m-7 8 7-8 7 8" stroke="white" fill="none" stroke-width="3"/><text x="444" y="68">N</text>
        <g transform="translate(21 273)">${scale}</g>
      </g>
    </svg>
    <div><strong>Nearest Explore start</strong>
      <a href="${link}" data-arrival aria-haspopup="dialog">${start} ${icon('expand')}</a>
      <span>${span} in a straight line${onTop?'':' · marked with a dot'}</span>
      <strong>${above} m above the game surface</strong>
      <span>Pitch ${pitch}° · Vertical view ${lens}°</span>
      <span>UTM ${zone}N · NAD83<br>${Math.round(east+x)} E · ${Math.round(north-z)} N</span>
    </div>
    </div>
    <div class="survey-credits">The arrow marks the game view. The photographer’s position can differ. ${esc(credit)}</div>
  </details>`;
}

export function pairs(code,study){
  const {comparisons,stops,plates,root,folder}=study;
  const list=comparisons[code],stop=stops.find(s=>s.explore===code);
  const options=list.map(([k,name])=>`<option value="${k}">${esc(name)}</option>`).join('');
  const buttons=list.map(([k,name],i)=>`<button type="button" data-visit="${k}" aria-pressed="${!i}">${esc(name)}</button>`).join('');
  const views=list.map(([k,name,frame,note],i)=>{
    const p=plates[k],src=typeof frame==='number'?'arrivals/'+code+'-'+frame:frame;
    assert.equal(p.stop,stop.id);
    if(typeof frame==='number')assert(regions[code].atlas.stops[frame]);
    const picture=(url,label,alt)=>`<a href="${url}" class="frame" data-location="${esc(locationFor(code))}" aria-label="Enlarge ${esc(label+' · '+name)}" data-caption="${esc(alt)}">
      <img src="${url}" alt="${esc(alt)}" loading="lazy" decoding="async"><span class="expand">${icon('expand')}</span></a>`;
    const byline=p.credit+(p.date?' · '+p.date:'');
    return `<div class="visit-scene" data-scene="${k}"${i?' hidden':''}>
      <div class="study-pair" data-gallery>
        <div><span>Photograph</span>${picture('/'+folder+'/plates/'+k+'.webp','photograph',name+' · '+byline)}</div>
        <div><span>Parkbound</span>${picture('/images/'+src+'.webp','game capture',name+' · Parkbound · 3840 × 2160')}</div>
      </div>
      <h3>${esc(name)}</h3><p>${esc(note)}</p>
      ${cameraMap(code,frame,study)}
      <div class="survey-credits">${outside(p.page,p.title)} · ${esc(byline)} · ${outside(p.license,p.rights)} · Resized and converted to WebP.</div>
    </div>`;
  }).join('');
  return `<figure class="visits island-pairs" id="explore-views">${parkLine(locationFor(code))}<div class="visit-layout">
      <div class="visit-points"><div class="profile-top"><strong>Compare views</strong>${viewLink('this comparison')}</div>
      <select aria-label="Choose a comparison">${options}</select>
      <div role="group" aria-label="Choose a comparison">${buttons}</div></div>
      <div class="visit-stack" aria-live="polite">${views}</div></div>
    <figcaption>Open either image, then use the arrows to compare at full size. The cameras and dates differ. ${file(root+'data/photos.json','Photo register')}</figcaption></figure>`;
}

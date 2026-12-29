// The site is plain HTML. These helpers keep its repeatable parts consistent.
import {imageLocation} from './locations.mjs';
export const esc = text => String(text).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
export const slug = name => name.toLowerCase().replaceAll('’','').replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,'');
export const num = n => String(n).padStart(2,'0');
export function link(url,name){
  const [path,id] = url.split('#');
  return `<a href="/${esc(path)}/${id?'#'+esc(id):''}">${esc(name)}</a>`;
}
export const photo = src=>src.startsWith('/') ? src : '/images/'+src+'.webp';
export const p = text=>`<p>${text}</p>`;
export const names = (links)=>links.map(([to,text])=>link(to,text)).join(' · ');
export const arrow=`<path d="M3.5 12h17M14 5.5l6.5 6.5-6.5 6.5"/>`;
const paths={
  next:arrow, prev:'<path d="M20.5 12h-17M10 5.5 3.5 12l6.5 6.5"/>',
  search:'<circle cx="10.5" cy="10.5" r="6.8"/><path d="m16 16 5 5"/>',
  menu:'<path d="M3 6h18M3 12h18M3 18h13"/>',
  chevron:'<path d="m9 5 7 7-7 7"/>',
  cross:'<path d="M5 5l14 14M19 5 5 19"/>',
  expand:'<path d="M9 4H4v5M15 4h5v5M4 15v5h5M20 15v5h-5"/>',
  copy:'<path d="M10 13a4.8 4.8 0 0 0 7.2.7l3-3a4.8 4.8 0 1 0-6.8-6.8l-1.7 1.7M14 11a4.8 4.8 0 0 0-7.2-.7l-3 3a4.8 4.8 0 1 0 6.8 6.8l1.7-1.7"/>',
  check:'<path d="M4 12l5 5L20 6"/>',
  zoom:'<circle cx="10.5" cy="10.5" r="6.8"/><path d="m16 16 5 5M7.7 10.5h5.6m-2.8-2.8v5.6"/>',
  out:'<path d="M5 19 19 5M6 5h13v13"/>',
  back:'<path d="M5 12h14M12 5.5 5.5 12l6.5 6.5"/>'
};
export const icon=name=>`<svg class="icon i-${name}" width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${paths[name]}</svg>`;
export const viewLink=label=>`<button class="tool copy-view" type="button" aria-label="Copy link to ${esc(label)}" title="Copy link to this view">${icon('copy')}</button>`;
export function page(key,title,lead,...blocks){
  const refs=blocks.filter(Array.isArray).flat();
  return {key,title,lead,refs,html:blocks.filter(b=>!Array.isArray(b)).join('\n')};
}
export function section(title,...content){
  const id=slug(title);
  return `<section aria-labelledby="${id}"><h2 id="${id}" data-search="${esc(title)}"><a href="#${id}" title="Link to this section">${esc(title)}${icon('copy')}</a></h2>${content.map(x=>x.startsWith('<')?x:p(x)).join('')}</section>`;
}
export const sub=(title,description)=>`<div><h3>${esc(title)}</h3>${p(description)}</div>`;
export const columns=(...items)=>`<div class="columns">${items.join('')}</div>`;
export const facts=rows=>`<dl class="facts">${rows.map(([label,value,place])=>`<div><dt>${parkLine(place,label)}${esc(label)}</dt><dd>${value}</dd></div>`).join('')}</dl>`;
export const fold=(title,content,open=false,id=slug(title),place)=>`<details class="fold" id="${id}" data-search="${esc(title)}" ${open?'open':''}><summary>${place?`<span>${parkLine(place)}${esc(title)}</span>`:esc(title)}</summary>${content}</details>`;
export function table(headers,rows,label,cls=''){
  const tr=values=>`<tr>${values.map((v,i)=>i?`<td>${v}</td>`:`<th scope="row">${v}</th>`).join('')}</tr>`;
  return `<div class="data ${cls}"><table aria-label="${esc(label)}"><thead><tr>${headers.map(v=>`<th scope="col">${esc(v)}</th>`).join('')}</tr></thead><tbody>${rows.map(tr).join('')}</tbody></table></div>`;
}
export const media=(src,caption,alt=caption)=>gallery([[src,caption,alt]]);
export function gallery(images,style='',place,action=''){
  const locations=images.map(([src])=>place??imageLocation(src));
  const slides=images.map(([src,caption,alt],i)=>{
    const url=photo(src);
    const label=[locations[i],caption].filter(Boolean).join(' · ');
    return `<a href="${esc(url)}" class="frame" aria-label="Enlarge image · ${esc(label)}" data-caption="${esc(caption)}"${locations[i]?` data-location="${esc(locations[i])}"`:''} ${i?'hidden':''}><img src="${esc(url)}" loading="lazy" decoding="async" alt="${esc(alt||caption)}" ${url.startsWith('/images/')?'width="3840" height="2160"':''}><span class="expand">${icon('expand')}</span></a>`;
  }).join('');
  const controls=images.length>1?`<div class="arrows"><span class="value">01 / ${num(images.length)}</span><button type="button" data-step="-1" aria-label="Previous image">${icon('prev')}</button><button type="button" data-step="1" aria-label="Next image">${icon('next')}</button></div>`:'';
  const location=style!=='race-scenes'&&locations.some(Boolean)
    ?parkLine(locations[0])||'<small class="park-line" hidden></small>':'';
  return `<figure class="gallery ${style}" data-gallery>${slides}<figcaption><span aria-live="polite">${location}<span class="description">${esc(images[0][1])}</span></span>${controls}${action}</figcaption></figure>`;
}
// Front and back images must share their camera, dimensions and race state.
export function comparison(place,first,second,label,base='Day'){
  const left=esc(base.toLowerCase()),right=esc(label.toLowerCase());
  const subject=base==='Day'||base==='Golden hour'?`the ${left} and ${right} lighting at ${esc(place)}`
    :`weather at ${esc(place)} · ${esc(base)} and ${esc(label)}`;
  const image=(file,condition)=>`<img src="${photo(file)}" width="3840" height="2160" alt="${esc(place)} · ${esc(condition)}" loading="lazy">`;
  return `<figure class="comparison"><div class="wipe">
    ${image(second,label)}${image(first,base)}
    <span aria-hidden="true">↔</span>
    <input type="range" aria-label="Compare ${subject}" data-base="${left}" data-other="${right}" min="0" max="100" value="50" aria-valuetext="50% ${left}, 50% ${right}">
  </div><figcaption><strong>${esc(base)}</strong><span>${esc(place)} · Drag to compare</span><strong>${esc(label)}</strong></figcaption></figure>`;
}
export function video(slug,poster,caption,sound='Silent',detail=''){
  return `<figure class="movie"><video controls playsinline preload="none" poster="${photo(poster)}" width="3840" height="2160" aria-label="${esc(caption)}"><source src="/movies/${slug}.mp4" type="video/mp4"></video><figcaption>${esc(caption)} · ${esc(sound)}${detail}</figcaption></figure>`;
}
export const audio=items=>`<div class="samples">${items.map(([file,label,details])=>`<figure><figcaption><strong>${esc(label)}</strong>${esc(details)}</figcaption><audio controls preload="none" src="/sound/${file}" aria-label="${esc(label)}"></audio></figure>`).join('')}</div>`;
// A few stop titles already spell out the whole park. Keep the title intact
// and add just its state above it in that case.
export function locationLine(place,title=''){
  const [park,state]=place.split(' · ');
  return state&&(title===park||title.startsWith(park+', '))?state:place;
}
export const parkLine=(place,title)=>place?`<small class="park-line">${esc(locationLine(place,title))}</small>`:'';
export const tile=(key,src,title,caption,location)=>`<a class="tile" href="/${key}/"><img src="${photo(src)}" width="3840" height="2160" alt="" loading="lazy"><div><span>${parkLine(location)}${esc(title)}</span>${icon('out')}</div><small>${esc(caption)}</small></a>`;
export const tiles=(cards)=>`<div class="tiles">${cards.join('')}</div>`;

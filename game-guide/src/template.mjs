import {esc, icon, num, slug, locationLine, parkLine} from './blocks.mjs';

const guideName = 'Game Guide';
const rootURL = 'https://github.com/rustyameadows/national-park-racer/blob/';
// Guide pages and their research move with main. Game code stays at the captured build.
const onMain = ['geography/fieldwork/','docs/road-trips/','docs/research/','game-guide/'];
export const url = p => p.key ? '/'+p.key+'/' : '/';
const ctl = (action,label,glyph)=>`<button class="tool ${action}" type="button" aria-label="${label}" title="${label}">${icon(glyph)}</button>`;

function bookNav(chapters,page){
  const anchor=p=>`<a href="${url(p)}"${p===page?' aria-current="page"':''}`;
  const row=p=>{
    const name=p.nav??p.title;
    return `${anchor(p)}>${parkLine(p.location,name)}${p.stop?p.stop+'. ':''}${esc(name)}</a>`;
  };
  return chapters.map(chapter=>{
    const {name,number,overview,items}=chapter;
    let body=items.filter(p=>!p.group&&(!p.kind||p.kind==='Index')).map(row).join('');
    const journeys=items.filter(p=>p.kind==='Trip');
    if(journeys.length){
      const branches=journeys.map(p=>{
        const entries=items.filter(s=>s.trip===p.trip&&s.stop);
        return `<details class="karts journey"${p===page||entries.includes(page)?' open':''}>
          <summary>${esc(p.title)}</summary>${anchor(p)}>Itinerary</a>${entries.map(row).join('')}</details>`;
      }).join('');
      const others=items.filter(p=>p.kind==='Circuit'&&!p.trip);
      body+=`<details class="karts journeys"${page.trip?' open':''}><summary>Trips & stops</summary>${branches}</details>
        <details class="karts"${others.includes(page)?' open':''}><summary>Standalone courses</summary>${others.map(row).join('')}</details>`;
    }
    for(const group of new Set(items.map(p=>p.group).filter(Boolean))){
      const members=items.filter(p=>p.group===group);
      body+=`<details class="karts"${members.includes(page)?' open':''}><summary>${esc(group)}</summary>${members.map(row).join('')}</details>`;
    }
    return `<div class="chapter">
      ${anchor(overview)} class="chapter-link"><span aria-hidden="true">${num(number)}</span><span>${esc(name)}</span></a>
      <details name="chapters"${chapter===page.chapter?' open':''}>
        <summary aria-label="Pages in ${esc(name)}" title="Pages in ${esc(name)}">${icon('chevron')}</summary>
        <div class="children">${body}</div>
      </details>
    </div>`;
  }).join('');
}
function step(target,dir){
  const name = dir==='prev' ? 'Previous page':'Next page';
  const title=[target?.location,target?.title].filter(Boolean).join(' · ');
  return target ? `<a class="tool" rel="${dir}" href="${url(target)}" aria-label="${esc(name+' · '+title)}" title="${esc(title)}">${icon(dir)}</a>`
    : `<span class="tool disabled" aria-hidden="true">${icon(dir)}</span>`;
}
function turn(target,dir){
  if(!target) return '<span></span>';
  const label = target.kind ?? (target.number ? num(target.number) : 'Chapter '+num(target.chapter.number));
  return `<a href="${url(target)}"><small>${dir==='prev'?'Previous':'Next'} · ${label}</small>${parkLine(target.location,target.title)}<div>${dir==='prev'?icon('prev'):''}${esc(target.title)}${dir==='next'?icon('next'):''}</div></a>`;
}

export function documentHTML(chapters,page,revision,version,hasAllo,count){
  const {chapter,title,lead,refs,prev,next}=page;
  const folio=page.number ? num(page.number)+' <i>/</i> '+count : (page.kind??'Overview');
  const sources=refs.map(ref=>`<a href="${rootURL}${onMain.some(prefix=>ref.startsWith(prefix)) ? 'main' : revision}/${encodeURI(ref)}" target="_blank" rel="noreferrer">${esc(ref)}${icon('out')}</a>`).join('');
  const identifiers=new Set();
  const body=page.html
    .replace('loading="lazy" decoding="async"','loading="eager" fetchpriority="high" decoding="sync"')
    .replace(/<a href="([^"]+)" class="frame"/g,(tag,src)=>{
      const key='image-'+slug(src.split('/').at(-1).replace(/\.[^.]+$/,''));
      let id=key,count=1;
      while(identifiers.has(id))id=key+'-'+(++count);
      identifiers.add(id);
      return tag+' id="'+id+'"';
    });
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="color-scheme" content="light">
<meta name="robots" content="noindex,nofollow">
<title>${esc(title)} · Parkbound ${guideName}</title>
<meta name="description" content="${esc(lead)}">
<link rel="icon" href="/book.svg" type="image/svg+xml">
${hasAllo?'<link rel="preload" as="font" type="font/ttf" crossorigin href="/fonts/AlloVariable.ttf">':''}
<link rel="preload" as="font" type="font/woff2" crossorigin href="/fonts/Junicode2-Variable-Roman.woff2">
<link rel="stylesheet" href="/book.css">
<script defer src="/index.js"></script>
${page.html.includes('data-series=')||page.html.includes('data-deck=')||page.html.includes('data-guide-stop=')?'<script defer src="/field.js"></script>':''}
<script defer src="/book.js"></script>
${page.key==='interface'?'<link rel="stylesheet" href="/screens.css"><script defer src="/screens.js"></script>':''}
${chapter.overview.key==='world'?'<script defer src="/world.js"></script>':''}
${page.key==='world/archive'?'<script defer src="/registers.js"></script><script defer src="/archive.js"></script>':''}
${page.key==='world/real-places'?'<script defer src="/stone.js"></script>':''}
</head>
<body>
<a class="skip" href="#reading">Skip to page</a>
<header class="compact"><button class="tool contents-toggle" type="button" aria-expanded="false" aria-controls="contents" aria-label="Open contents">${icon('menu')}</button><a href="/">Parkbound <em>${guideName}</em></a>${ctl('open-search','Search','search')}</header>
<div class="shade" hidden></div>
<aside id="contents" aria-label="${guideName}">
  <div class="mast"><a href="/">Parkbound <em>${guideName}</em></a>${ctl('close-menu','Close contents','cross')}</div>
  <button type="button" class="search open-search">${icon('search')}<span>Search</span><kbd>⌘ K</kbd></button>
  <nav aria-label="Chapters">${bookNav(chapters,page)}</nav>
</aside>
<main id="reading" tabindex="-1">
  <article${chapter.overview.key==='world'?' class="world"':''}>
    <div class="running">
      <a href="${url(chapter.overview)}" class="trail"><span>${num(chapter.number)}</span>${esc(chapter.name)}</a>
      <div class="steps">${ctl('copy','Copy page link','copy')}<span class="folio">${folio}</span>${step(prev,'prev')}${step(next,'next')}</div>
    </div>
    <header class="headline">${page.location?`<div class="park-line">${esc(locationLine(page.location,title))}</div>`:''}<h1 ${title.length>35?'class="long"':''}>${esc(title)}</h1><p class="lead">${esc(lead)}</p></header>
    <div class="story">${body}</div>
    ${sources?`<details class="sources"><summary>Game sources</summary><div>${sources}</div></details>`:''}
    <nav aria-label="Turn page" class="turn">${turn(prev,'prev')}${turn(next,'next')}</nav>
    <footer>Parkbound · ${guideName} <span>Game version ${esc(version)}</span></footer>
  </article>
</main>
<dialog id="finder" aria-label="Search the ${guideName}">
  <div class="query">${icon('search')}<input type="search" autocomplete="off" aria-label="Search pages" placeholder="Search the ${guideName}" spellcheck="false">${ctl('close','Close search','cross')}</div>
  <div class="results"></div>
</dialog>
<dialog id="viewer" aria-label="Image viewer">
  <div class="magnify"><img alt=""></div>
  <div class="viewer-bar"><span aria-live="polite" class="legend"></span><span class="counter"></span>${ctl('earlier','Previous image','prev')}${ctl('later','Next image','next')}<button class="tool zoom" aria-pressed="false" type="button" aria-label="Actual size" title="Actual size">1:1</button>${ctl('image-link','Copy image link','copy')}${ctl('close','Close image','cross')}</div>
  <div class="notice" role="status"></div>
</dialog>
<div role="status" class="notice"></div>
</body></html>`;
}

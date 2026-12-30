import {esc,slug,icon,photo} from './blocks.mjs';
import {screenURL} from '../content/screens.mjs';
import {icons,badges} from './icon-index.mjs';

const sources={system:'SF Symbols',sign:'Park signs',text:'Text prompts',art:'Illustrations'};
const groups=[...new Set(icons.map(i=>i.group))];
const download='<svg class="icon" width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.65" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3v12m-5-5 5 5 5-5M4 16v4h16v-4"/></svg>';

function linksFor(item){
  const {stamps,cases,jobs}=item;
  const section=(label,items)=>items.length?`<details><summary>${label} <span>${items.length}</span>${icon('chevron')}</summary><ul>${items.join('')}</ul></details>`:'';
  const used=stamps.filter(s=>s.byDefault).length;
  return (used?`<p class="fallback-note">The passport uses this symbol by default for ${used} stamps.</p>`:'')+
    section('Freestyle stamps',stamps.map(s=>`<li><a href="${s.link}">${esc(s.title)} <span>${esc(s.place)}</span></a></li>`))+
    section('Lost &amp; Found',cases.map(c=>`<li>${esc(c.title)} <span>${esc(c.object)} · ${esc(c.place)}</span></li>`))+
    section('Photo assignments',[...new Set(jobs)].map(title=>`<li>${esc(title)}</li>`));
}

// Link the crop to its original 4K image. A point pin on a screen opens the
// existing viewer at this icon. Stamp sheets use the numbered passport entry.
function context(item){
  if(!item.example)return '';
  const {view,stamp,coords:[x,y]}=item.example;
  const [w,h]=stamp?[206,230]:item.driver?[386,448]:item.id==='item.mystery'?[929,750]:
    item.id.startsWith('item.')?[910,228]:item.id.startsWith('roadArt.')?[706,340]:[586,218];
  const left=Math.max(0,Math.min(3840-w,x-(stamp||item.driver?w*.5:item.id.startsWith('item.')&&item.id!=='item.mystery'?160:w*.38)));
  const top=Math.max(0,Math.min(2160-h,y-h/2+(item.driver?36:0)));
  const href=stamp?stamp.link:screenURL(view.key)+'#pin='+x+','+y;
  const name=stamp?stamp.title+' · '+stamp.place:view.screen.name+(view.screen.views.length>1?' · '+view.label:'');
  return `<a class="real-use${stamp?' stamp-use':item.driver?' portrait-use':''}" href="${href}">
    <div class="sample-window"><svg role="img" aria-label="${esc(item.name+' in '+name)}" width="${w}" height="${h}" viewBox="${Math.round(left)} ${top} ${w} ${h}">
      <image href="${photo(view.image)}" width="3840" height="2160"/>
    </svg></div>
    <span>${esc(name)} ${icon('next')}</span></a>`;
}

export function iconHTML(preview,version,build,revision){
  const {sheets,missing,native}=preview;
  const all=[...sheets,{id:'items',file:'/game/icons.png',columns:8,keys:badges.map(i=>i.id)}];
  const tiles=new Map();
  const images=all.map(({id,file,keys,columns})=>{
    keys.forEach((key,i)=>tiles.set(key,{id,x:i%columns,y:Math.floor(i/columns)}));
    return `<image id="art-${id}" href="${file}" width="${columns}" height="${Math.ceil(keys.length/columns)}"/>`;
  }).join('');
  function glyph(item){
    if(item.driver)return `<img src="/icons/${item.id}" alt="" width="416" height="416" loading="lazy">`;
    if(missing.has(item.id))return '<span class="absent">Missing</span>';
    const tile=tiles.get(item.id);
    if(!tile)return '<span class="absent">Mac only</span>';
    return `<svg class="specimen" viewBox="${tile.x} ${tile.y} 1 1" aria-hidden="true"><use href="#art-${tile.id}"/></svg>`;
  }
  function tile(item){
    const {id,kind,name,use,group,source}=item;
    const status=missing.has(id)?'Unavailable':!native&&kind==='system'?'Mac only':'';
    const available=status?`<p class="missing-note">${missing.has(id)?'The game requests this name, but this Mac returned no symbol.':'Open the Guide on a Mac with Xcode for the native preview.'}</p>`:'';
    const ref=item.files[0],code=`https://github.com/rustyameadows/national-park-racer/blob/${revision}/${ref.file}#L${ref.line}`;
    return `<div class="sample" data-key="${id}" data-kind="${kind}" data-source="${source}" data-use="${esc(use)}" data-status="${status}">
      <a class="pick" href="#icon-${id}" aria-haspopup="dialog">
        <span class="glyph">${glyph(item)}</span><span class="sample-name">${esc(name)}</span>
      </a>
      <template id="icon-${id}">
        <div class="identity">
          <div class="glyph">${glyph(item)}</div>
          <div><span>${esc(group)}</span><h2>${esc(name)}</h2><p>${esc(use)}.</p></div>
        </div>
        ${available}
        ${context(item)}
        <div class="reference"><span>${sources[kind]}</span><code dir="ltr">${item.char?esc(item.char)+' · ':''}${id}</code></div>
        ${linksFor(item)}
        <div class="ref-links">${item.driver?`<a href="/characters/${item.driver}/">${esc(name)} ${icon('next')}</a>`:''}
          <a href="${code}" target="_blank" rel="noreferrer">Game source ${icon('out')}</a>
        </div>
      </template>
    </div>`;
  }
  const sections=groups.map(group=>{
    const list=icons.filter(i=>i.group===group);
    return `<section data-group="${slug(group)}"><h2>${esc(group)} <span>${list.length}</span></h2>
      <div class="icon-grid">${list.map(tile).join('')}</div></section>`;
  }).join('');
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="robots" content="noindex,nofollow">
<title>Game icons · Interface · Parkbound Game Guide</title>
<meta name="description" content="The symbols, prompts and illustrated icons used in Parkbound on Mac.">
<link rel="icon" type="image/svg+xml" href="/book.svg">
<link rel="stylesheet" href="/book.css">
<link rel="stylesheet" href="/icons.css">
<script defer src="/icons.js"></script>
</head>
<body class="icon-page">
<svg width="0" height="0" aria-hidden="true" class="sheet"><defs>${images}</defs></svg>
<main class="inventory">
  <nav aria-label="Interface"><a href="/interface/#game-icons">${icon('prev')} Interface</a>
    <a href="/interface/type-study/">Type comparisons ${icon('next')}</a>
  </nav>
  <header><h1>Game icons</h1><button type="button" id="csv" title="Download the visible names, references and uses as a CSV">${download} Designer CSV</button></header>
  <div class="filters">
    <label>${icon('search')}<input type="search" id="lookup" aria-label="Search icons" placeholder="Search icons" autocomplete="off" spellcheck="false"></label>
    <select id="groups" aria-label="Filter by group">
      <option value="">All groups</option>${groups.map(v=>`<option value="${slug(v)}">${esc(v)}</option>`).join('')}
    </select>
    <select id="kinds" aria-label="Filter by source">
      <option value="">All sources</option>${Object.entries(sources).map(([id,v])=>`<option value="${id}">${v}</option>`).join('')}
    </select>
    <button id="reset" hidden type="button">Clear</button>
    <span role="status" id="count">${icons.length} entries</span>
  </div>
  ${!native?'<p class="missing-note">Native SF Symbols previews need a Mac with Xcode. Choose a reference for its use in the game.</p>':''}
  <div id="collection">${sections}</div>
  <p id="empty" hidden>No matching icons. Try a different name or clear the filters.</p>
  <footer><span>Parkbound · Mac ${esc(version)} · Build ${esc(build)}</span>
    <span>Symbols shown at a common weight. Open an entry for its use in the game.</span></footer>
</main>
<dialog id="inspect" aria-label="Icon details">
  <div class="detail-tools">
    <button type="button" id="previous" class="tool" aria-label="Previous icon">${icon('prev')}</button>
    <button type="button" id="next" class="tool" aria-label="Next icon">${icon('next')}</button>
    <button type="button" id="copy">${icon('copy')} <span>Copy link</span></button>
    <button type="button" id="dismiss" class="tool" aria-label="Close" autofocus>${icon('cross')}</button>
  </div>
  <div class="detail-body"></div>
</dialog>
</body></html>`;
}

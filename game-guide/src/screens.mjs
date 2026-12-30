import {esc, icon, num, photo} from './blocks.mjs';
import {samples,studyURL} from '../content/type-study.mjs';
import {groups, screens, views, screenURL} from '../content/screens.mjs';

const pin = '<svg class="icon" width="20" height="20" viewBox="0 0 24 24" stroke="currentColor" stroke-width="1.6" fill="none" stroke-linecap="round" aria-hidden="true"><circle cx="12" cy="12" r="7.5"/><path d="M12 1v6m11 5h-6M12 23v-6M1 12h6"/><circle cx="12" cy="12" r="1" stroke="none" fill="currentColor"/></svg>';

export function screenDirectory(){
  const categories = [{id:'all',name:'All screens'},...groups];
  const filters = categories.map(({id,name,tab})=>
    `<a href="#mac-${id}" data-category="${id}">${esc(tab??name)}</a>`).join('');
  const select = categories.map(({id,name})=>`<option value="${id}">${esc(name)}</option>`).join('');
  function card({id,name,views}){
    return `<a class="screen-card" data-views="${views.length}" id="screen-${id}" href="${screenURL(id)}">
      <img src="/previews/${id}.webp" alt="" loading="lazy" decoding="async" width="800" height="450">
      <div><strong>${esc(name)}</strong>${views.length>1?`<span>${views.length} views</span>`:''}${icon('next')}</div>
    </a>`;
  }
  const sets = groups.map(({name,id,screens})=>
    `<div class="screen-set" id="mac-${id}" data-set="${id}">
      <h2>${esc(name)}</h2><div class="screen-grid">${screens.map(card).join('')}</div>
    </div>`).join('');
  return `<a class="type-entry" id="type-study" data-search="Parkbound 0.218 · Font comparisons" href="${studyURL(samples[0])}">
    <span>Parkbound 0.218</span><strong>Compare type on five screens</strong>${icon('next')}
  </a>
  <a class="type-entry" id="game-icons" data-search="Game icons · Symbols and controller prompts" href="/interface/icons/">
    <span>Mac interface</span><strong>Game icons</strong>${icon('next')}
  </a>
  <div class="screen-index" id="mac-all">
    <div class="screen-filters">
      <nav aria-label="Screen groups">${filters}</nav>
      <label hidden>Show <select aria-label="Screen group">${select}</select></label>
      <span class="screen-count" aria-live="polite">${screens.length} screens · ${views.length} views</span>
    </div>
    ${sets}
    <h2 class="screen-reading">Interface guides</h2>
  </div>`;
}

export function captureViewer(file,images){
  return `<div class="screen-canvas" tabindex="0" role="group" aria-label="4K capture. Press Enter to zoom." aria-describedby="screen-note">
    <div class="screen-image" dir="ltr">
      ${images}
      <span class="selection" hidden></span>
    </div>
  </div>
  <div class="review-tools">
    <button type="button" id="mark" hidden aria-pressed="false" title="Mark a point or draw a box">${pin}Mark</button>
    <button type="button" id="copy-screen" hidden>${icon('copy')}<span>Copy link</span></button>
    <div class="image-tools">
      <button type="button" id="actual" hidden aria-pressed="false" title="Zoom to original size">1:1</button>
      <a href="${file}" target="_blank" rel="noopener" title="Open the original 3840 × 2160 image">4K ${icon('out')}</a>
    </div>
  </div>
  <div class="annotation" hidden>
    <div id="mark-help" role="status"></div>
    <div class="note-entry" hidden>
      <label for="note">Note</label>
      <input type="text" id="note" placeholder="What should change?" maxlength="1500" autocomplete="off">
      <button type="button" id="copy-note">Copy note</button>
    </div>
    <button type="button" id="clear-mark">Cancel</button>
  </div>`;
}

export function screenHTML(view,version,build,revision){
  const {screen,key,label,note,image,source}=view;
  const i=screens.indexOf(screen),title=screen.name+(screen.views.length>1?' · '+label:'');
  const file=photo(image),study=samples.find(sample=>sample.key===key);
  const nav=(delta,rel,name)=>`<a class="tool" rel="${rel}" aria-label="${name} screen" title="${name} screen" href="${screenURL(screens[(i+delta+screens.length)%screens.length].id)}">${icon(rel)}</a>`;
  const tabs=screen.views.map(v=>`<a href="${screenURL(v.key)}"${v.key===key?' aria-current="page"':''}>${esc(v.label)}</a>`).join('');
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="color-scheme" content="light">
<meta name="robots" content="noindex,nofollow">
<title>${esc(title)} · Interface · Parkbound Game Guide</title>
<meta name="description" content="${esc(note)}">
<link rel="icon" href="/book.svg" type="image/svg+xml">
<link rel="stylesheet" href="/book.css">
<link rel="stylesheet" href="/screens.css">
<script defer src="/screens.js"></script>
</head>
<body class="screen-page">
<main class="screen-review">
  <nav class="review-nav" aria-label="Screen navigation">
    <a class="all-screens" href="/interface/#screen-${screen.id}">${icon('prev')}<span>All screens</span></a>
    <span class="review-group">${esc(screen.section)}</span>
    <div>${nav(-1,'prev','Previous')}<span>${num(i+1)} / ${screens.length}</span>${nav(1,'next','Next')}</div>
  </nav>
  <header class="review-header">
    <h1>${esc(screen.name)}</h1>
    ${screen.views.length>1?`<nav class="review-tabs" aria-label="Screen states">${tabs}</nav>`:''}
  </header>
  ${captureViewer(file,`<img width="3840" height="2160" fetchpriority="high" decoding="sync" draggable="false" alt="${esc(title)} in Parkbound on Mac" src="${file}">`)}
  <div class="screen-info">
    <div><h2>How to get here</h2><p>${esc(view.entry)}</p></div>
    <div><h2>On screen</h2><p id="screen-note">${esc(note)}</p></div>
  </div>
  <footer class="screen-source">
    ${study?`<a href="${studyURL(study)}">Compare type ${icon('next')}</a>`:'<a href="/interface/">Parkbound · Game Guide</a>'}
    <span>Mac ${esc(version)} · Build ${esc(build)} · 3840 × 2160</span>
    <a href="https://github.com/rustyameadows/national-park-racer/blob/${revision}/apple/Platform/${source}.swift" target="_blank" rel="noreferrer">Game source ${icon('out')}</a>
  </footer>
</main>
<div role="status" class="notice"></div>
</body></html>`;
}

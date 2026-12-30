import {esc, icon, num, photo} from './blocks.mjs';
import {captureViewer} from './screens.mjs';
import {screenURL} from '../content/screens.mjs';
import {editions, samples, studyURL, studyImage} from '../content/type-study.mjs';

const versions=Object.keys(editions);
function title(k){
  const {title,label}=editions[k];
  return title===label?label:label+' · '+title;
}
function face(k,detail){
  if(k==='current')return detail.current;
  const {family,axes}=editions[k].cuts[detail.role];
  return (family==='Italic'?'Serif Italic':family)+' '+axes.wght;
}
function option(d){
  const specs=versions.map(k=>'data-'+k+'="'+esc(face(k,d))+'"').join(' ');
  return `<option value="${d.id}" data-rect="${d.rect.join(' ')}" ${specs}>${esc(d.title)}</option>`;
}

export function studyHTML(sample,version,build){
  const i=samples.indexOf(sample), first=sample.details[0], start='a';
  const file=k=>photo(studyImage(sample,k));
  const nav=(delta,rel,name)=>{
    const other=samples[(i+delta+samples.length)%samples.length];
    return `<a class="tool" rel="${rel}" data-route aria-label="${name} screen, ${esc(other.title)}" title="${esc(other.title)}" href="${studyURL(other)}">${icon(rel)}</a>`;
  };
  const picker=samples.map(s=>`<option value="${studyURL(s)}"${s===sample?' selected':''}>${esc(s.title)}</option>`).join('');
  const toggles=versions.map(k=>
    `<button type="button" data-look="${k}" aria-keyshortcuts="${editions[k].label[0]}" aria-pressed="${k===start}">${esc(title(k))}</button>`).join('');
  const images=versions.map(k=>
    `<img width="3840" height="2160" src="${file(k)}" draggable="false" alt="${esc(sample.title+' · '+title(k))} in Parkbound on Mac" data-version="${k}"${k===start?' fetchpriority="high"':' hidden'}>`).join('');
  const closeups=versions.map(k=>{
    const [, ,w,h]=first.rect;
    return `<figure data-crop="${k}">
      <figcaption><strong>${esc(title(k))}</strong><span>${esc(face(k,first))}</span></figcaption>
      <svg role="img" aria-label="${esc(first.title+' · '+title(k))}" viewBox="${first.rect.join(' ')}" width="${w}" height="${h}">
        <image href="${file(k)}" width="3840" height="2160"/>
      </svg>
    </figure>`;
  }).join('');
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="color-scheme" content="light">
<meta name="robots" content="noindex,nofollow">
<title>${esc(sample.title)} · Parkbound 0.218 · Interface · Parkbound Game Guide</title>
<meta name="description" content="${esc(sample.note)}">
<link rel="icon" href="/book.svg" type="image/svg+xml">
<link rel="stylesheet" href="/book.css">
<link rel="stylesheet" href="/screens.css">
<link rel="stylesheet" href="/type-study.css">
<script defer src="/type-study.js"></script>
<script defer src="/screens.js"></script>
</head>
<body class="screen-page type-page">
<main class="screen-review">
  <nav class="review-nav" aria-label="Screen navigation">
    <a class="all-screens" href="/interface/#type-study" aria-label="Back to Interface">${icon('prev')}<span>Interface</span></a>
    <span class="review-group">Parkbound 0.218</span>
    <a class="study-icons" href="/interface/icons/">Icons</a>
    <div>${nav(-1,'prev','Previous')}<span>${num(i+1)} / ${num(samples.length)}</span>${nav(1,'next','Next')}</div>
  </nav>
  <header class="review-header">
    <h1>${esc(sample.title)}${icon('chevron')}<select id="sample" aria-label="Choose screen">${picker}</select></h1>
    <div class="review-tabs" role="group" aria-label="Compare typography">${toggles}</div>
  </header>
  ${captureViewer(file(start),images)}
  <section class="details" aria-labelledby="close-ups">
    <div class="detail-header">
      <h2 id="close-ups">Close-ups</h2>
      <select id="detail" aria-label="Compare a detail">${sample.details.map(option).join('')}</select>
    </div>
    <div class="close-ups"${first.rect[2]/first.rect[3]<1.6?' data-square':''}>${closeups}</div>
  </section>
  <div class="screen-info">
    <div><h2>On screen</h2><p id="screen-note">${esc(sample.note)}</p></div>
    <div><h2>Compare type</h2><p>Press C for Current, A for Trail signs or B for Travel print. Mark any area to see it in all three versions.</p></div>
  </div>
  <footer class="screen-source">
    <a href="${screenURL(sample.key)}">Original screen ${icon('next')}</a>
    <span>Mac ${esc(version)} · Build ${esc(build)} · 3840 × 2160</span>
    <a href="/interface/">Parkbound · Game Guide</a>
  </footer>
</main>
<div role="status" class="notice"></div>
</body></html>`;
}

import {existsSync,readFileSync,writeFileSync,mkdirSync,statSync,copyFileSync,constants,linkSync,renameSync} from 'node:fs';
import {homedir} from 'node:os';
import {resolve,dirname,join} from 'node:path';
import {fileURLToPath} from 'node:url';
import assert from 'node:assert/strict';
import {repo,here,read,cast,courses,stampCount} from './src/game.mjs';
import {documentHTML,url} from './src/template.mjs';
import {openings,chapterGuide} from './content/chapters.mjs';
import {registers} from './content/field-guide.mjs';
import {atlasPages} from './content/places.mjs';
import {stops} from './src/atlas.mjs';
import {editions,samples,studyURL,studyImage} from './content/type-study.mjs';
import {icons,faces,iconURL} from './src/icon-index.mjs';
import {iconSheets} from './tools/icons.mjs';
import {iconHTML} from './src/icons.mjs';
import {studyHTML} from './src/type-study.mjs';
import {screenDirectory,screenHTML} from './src/screens.mjs';
import {screens,views,screenURL} from './content/screens.mjs';

const exportAt=process.argv.indexOf('--public-out');
const folder=exportAt>0?resolve(process.argv[exportAt+1]):null;
process.chdir(here);
const out=resolve('_site');
const revision='5ea57670';
const version=read('apple/project.yml').match(/MARKETING_VERSION: (.*)/)[1].trim();
const build=read('apple/project.yml').match(/CURRENT_PROJECT_VERSION: (.*)/)[1].trim();
const layout=[
  ['The Vision','vision',3],['The World','world',2],['Characters','characters',13],
  ['Driving & Karts','driving',16],['Racing','racing',3],['Explore','explore',6],
  ['Progression & Long-Term Goals','progression',4],['Art Direction','art',4],
  ['Graphics','graphics',3],['Sound & Music','sound',3],['Interface','interface',2],
  ['Playing Together','together',1]
];
const chapters=[],pages=[];
let count=0;
for(const [name,file,expected] of layout){
  const articles=(await import('./content/'+file+'.mjs')).default;
  const opening=openings[file];
  assert.equal(articles.length,expected,file);
  const items=articles.filter(p=>p.key!==opening.entry);
  if(file==='world')items.push(...atlasPages);
  const overview=opening.entry===undefined
    ? {key:items[0].key.split('/')[0],lead:opening.lead,number:null,refs:[]}
    : articles.find(p=>p.key===opening.entry);
  assert(overview,'Missing chapter overview for '+file);
  const chapter={name,opening,overview,items,number:chapters.length+1};
  chapters.push(chapter);
  for(const page of [overview,...items]){
    page.chapter=chapter;
    if(page.number!==null){
      page.number=page.kind?null:++count;
      assert(page.title && page.lead && page.html && page.refs.length, page.key);
      for(const ref of page.refs) assert(existsSync(join(repo,ref)),ref);
    }
    assert(/^[a-z0-9/-]*$/.test(page.key) && !pages.some(p=>p.key===page.key),page.key);
    pages.push(page);
  }
  overview.alias=overview.title;
  overview.title=name;
  if(overview.number===null)overview.html=chapterGuide(chapter);
  if(file==='interface')overview.html=screenDirectory()+overview.html;
}
assert.equal(count,60);
// Atlas pages have their own reading order. Continue from the second
// World article to Characters in the numbered book.
const book=pages.filter(p=>!p.kind);
for(const list of [book,atlasPages]){
  list.forEach((page,i)=>{page.prev=list[i-1];page.next=list[i+1];});
}
atlasPages[0].prev=atlasPages[0].chapter.overview;
atlasPages.at(-1).next=atlasPages[0].chapter.overview;
function target(file){
  const path=join(out,file);
  mkdirSync(dirname(path),{recursive:true});
  return path;
}
const documents=new Set();
function write(file,data){
  documents.add(file.replace(/^\//,''));
  const to=target(file);
  writeFileSync(to+'.next',data);
  renameSync(to+'.next',to);
}
// A real, self-contained static build. Hard links keep the 4K plates cheap on disk.
// No symlinks to the game tree and no access to the rest of the checkout.
const linked = new Map();
function asset(from,file){
  if(linked.has(file))return;
  const to=target(file);
  assert(statSync(from).isFile(),from);
  if(!existsSync(to)||statSync(to).ino!==statSync(from).ino||statSync(to).dev!==statSync(from).dev){
    try{linkSync(from,to+'.next')}catch{copyFileSync(from,to+'.next',constants.COPYFILE_FICLONE)}
    renameSync(to+'.next',to);
  }
  linked.set(file,from);
}
const allo=process.env.ALLO_FONT||join(homedir(),'Library/Fonts/AlloVariable.ttf');
const hasAllo=existsSync(allo);
if(hasAllo)copyFileSync(allo,target('fonts/AlloVariable.ttf'));
else console.warn('Using local Allo or the system fallback. Set ALLO_FONT to supply Allo Variable.');
for(const name of ['Junicode2-Variable-Roman.woff2','Junicode2-Variable-Italic.woff2','OFL.txt']) asset('junicode-2/'+name,'fonts/'+name);
write('book.css',(readFileSync('src/book.css','utf8')+'\n'+readFileSync('src/world.css','utf8')+'\n'+readFileSync('src/field.css','utf8')).replace('/* Local face */',hasAllo?'url("/fonts/AlloVariable.ttf") format("truetype"),':''));
asset('measurements/stone.bin','stone.bin');
for(const name of ['book.js','world.js','archive.js','field.js','stone.js','book.svg','screens.css','screens.js','type-study.css','type-study.js','icons.css','icons.js'])write(name,readFileSync('src/'+name));
write('registers.js','window.parkRegisters=JSON.parse('+JSON.stringify(JSON.stringify(registers))+');');
// These are individual plates from the Interface chapter, outside the
// numbered reading order. Direct links work even with scripts disabled.
for(const {id} of screens)asset('previews/'+id+'.webp','previews/'+id+'.webp');
const routes=new Set(pages.map(url));
for(const view of views){
  assert(/^[a-z0-9-]+$/.test(view.key)&&!routes.has(screenURL(view.key)),view.key);
  routes.add(screenURL(view.key));
  assert(existsSync(join(repo,'apple/Platform/'+view.source+'.swift')),view.source);
  asset('assets/'+view.image+'.webp','images/'+view.image+'.webp');
  write(join(screenURL(view.key),'index.html'),screenHTML(view,version,build,revision));
}
for(const sample of samples){
  const path=studyURL(sample);
  assert(!routes.has(path),path);
  routes.add(path);
  for(const edition of Object.keys(editions)){
    const file=studyImage(sample,edition)+'.webp';
    asset('assets/'+file,'images/'+file);
  }
  write(join(path,'index.html'),studyHTML(sample,version,build));
}
assert(!routes.has(iconURL));
routes.add(iconURL);
for(const item of faces)asset('../web/ui/art/'+item.id,'icons/'+item.id);
write(join(iconURL,'index.html'),iconHTML(iconSheets(icons,asset),version,build,revision));
const search=[];
for(const page of pages){
  const html=documentHTML(chapters,page,revision,version,hasAllo,count);
  for(const [,folder,name] of html.matchAll(/(?:src|poster|href)="\/(images|art|movies|sound|game|atlas|references|surveys|field|island|bend|canyon|coast|staircase|sierra|passage|mesa|paths)\/([^"]+\.[a-z0-9]+)"/g)){
    const from={sierra:'../geography/fieldwork/high-sierra',passage:'../geography/fieldwork/pacific-passage',mesa:'../geography/fieldwork/canyon-country',staircase:'../geography/fieldwork/grand-staircase',coast:'../geography/fieldwork/california-dreamin',canyon:'../geography/fieldwork/grand-canyon-country',bend:'../geography/fieldwork/big-bend',paths:'.work/paths',island:'../geography/fieldwork/island-time',field:'../geography/fieldwork/blue-ridge',atlas:'atlas',references:'references',surveys:'../geography/fieldwork/mojave',images:name.startsWith('arrivals/')?'../web/ui/art/places':name.startsWith('parks/')?'../web/ui/art':'assets',art:'../art',movies:'movies',game:'../web/gpu/bundles',
      sound:['loose-gravel.m4a','grandview.m4a'].includes(name)?'music':name.endsWith('.m4a')?'../apple/Audio':existsSync('../sounds/'+name)?'../sounds':'../explore'}[folder];
    assert(!name.includes('..'));
    const fileName=folder==='images' ? name.replace(/^(arrivals|parks)\//,'') : name;
    asset(join(from,fileName),folder+'/'+name);
  }
  for(const [,to] of page.html.matchAll(/href="(\/[^"#]*\/)(?:#[^"]+)?"/g)){
    assert(routes.has(to),page.key+' → '+to);
  }
  const subjects=[...page.html.matchAll(/id="([^"]+)" data-search="([^"]+)"(?: data-location="([^"]+)")?/g)].map(([,id,name,location])=>({
    id, title:name.replaceAll('&amp;','&').replaceAll('&quot;','"'),location:location?.replaceAll('&amp;','&')
  }));
  if(page.key==='interface'){
    for(const {screen,key,label} of views)subjects.push({
      id:'screen-'+screen.id,path:screenURL(key),title:screen.name+(screen.views.length>1?' · '+label:'')
    });
  }
  // A cross-link to another stop on this trip does not put the current race
  // in that park. Index the whole route only on the itinerary and directory.
  const article=page.stop?page.html
    .replace(/<ol class="stop-order">[\s\S]*?<\/ol>/g,' ')
    .replace(/<div class="map-pair local-map [\s\S]*?<\/ol><\/div>/g,' '):page.html;
  const content=(page.lead+' '+article).replace(/<[^>]*>/g,' ').replaceAll('&amp;','&').replace(/\s+/g,' ').trim();
  search.push({path:url(page),title:page.title,alias:page.alias,location:page.location??page.searchPlace,chapter:page.chapter.name,
    overview:page===page.chapter.overview,number:page.number,kind:page.kind,content,subjects});
  write(join(page.key,'index.html'),html);
}
// Keep a reader's saved survey position when a preview becomes a playable course.
// The local server allows scripts only from external files on its own origin.
write('course-link.js',"location.replace(document.querySelector('a').pathname+location.search+location.hash);");
for(const stop of stops.filter(s=>s.course)){
  const path='/'+stop.key+'/';
  assert(pages.some(p=>url(p)===path));
  write('world/stops/'+stop.id+'/index.html',
    '<!doctype html><html lang="en"><meta charset="utf-8"><title>Parkbound</title>'+
    '<noscript><meta http-equiv="refresh" content="0;url='+path+'"></noscript>'+
    '<a href="'+path+'">Open this course in The World</a><script src="/course-link.js"></script></html>');
}
write('index.js','window.bookIndex='+JSON.stringify(search)+';');
if(folder){
  const {publicGuide}=await import('./tools/public.mjs');
  publicGuide({repo,out,folder,documents,linked});
}
console.log(`${count} numbered pages, ${atlasPages.length} atlas pages, ${chapters.length} chapter overviews, ${linked.size} assets · ${cast.length} racers · ${courses.length} courses · ${stampCount} Freestyle stamps`);

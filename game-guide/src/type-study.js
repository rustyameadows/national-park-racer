'use strict';
(()=>{
  const one=s=>document.querySelector(s), all=s=>[...document.querySelectorAll(s)];
  const sample=one('#sample'), detail=one('#detail'), panel=one('.close-ups');
  const toggles=all('[data-look]'), images=all('[data-version]'), crops=all('[data-crop]');
  const start=toggles.find(el=>el.getAttribute('aria-pressed')==='true').dataset.look;
  const first=detail.options[0].value;
  const defaultScreen=[...sample.options].findIndex(o=>o.defaultSelected);
  const search=new URL(location.href).searchParams;
  const initial=search.get('detail');
  let look=start, preset=first, restoring=true;
  if([...detail.options].some(o=>o.value===initial))preset=initial;

  // Store only the comparison in the query. The shared viewer owns the mark.
  function link(path){
    const url=new URL(path,location.href);
    if(look===start)url.searchParams.delete('look');
    else url.searchParams.set('look',look);
    return url;
  }
  function remember(){
    const url=link(location.href);
    if(detail.value==='mark'||(detail.value===first&&!url.hash))url.searchParams.delete('detail');
    else url.searchParams.set('detail',detail.value);
    history.replaceState(null,'',url);
  }
  function choose(key){
    const active=toggles.find(t=>t.dataset.look===key);
    if(!active)return;
    look=key;
    for(const t of toggles)t.setAttribute('aria-pressed',String(t===active));
    // Keep the viewport and selection in native pixels during a switch.
    for(const img of images)img.hidden=img.dataset.version!==key;
    one('.image-tools a').href=images.find(img=>!img.hidden).src;
    for(const a of all('a[data-route]'))a.href=link(a.pathname);
    document.title=sample.options[defaultScreen].text+' · '+active.textContent+' · Parkbound 0.218 · Interface · Parkbound Game Guide';
    if(!restoring)remember();
  }
  for(const t of toggles)t.onclick=()=>choose(t.dataset.look);
  document.addEventListener('keydown',e=>{
    if(e.metaKey||e.ctrlKey||e.altKey||e.isComposing||e.defaultPrevented||e.target.matches('input,textarea,select'))return;
    const button=toggles.find(t=>t.getAttribute('aria-keyshortcuts')===e.key.toUpperCase());
    if(button)choose(button.dataset.look);
  });
  sample.onchange=()=>{location.href=link(sample.value)};
  // History navigation can restore a changed select value over the page heading.
  window.addEventListener('pageshow',()=>{sample.selectedIndex=defaultScreen});

  function showDetail(id){
    detail.value=id;
    const selected=detail.selectedOptions[0];
    const [,,width,height]=selected.dataset.rect.split(' ').map(Number);
    panel.toggleAttribute('data-square',width/height<1.6);
    for(const item of crops){
      const svg=item.querySelector('svg');
      const spec=item.querySelector('figcaption span');
      spec.textContent=selected.dataset[item.dataset.crop]??'';
      svg.setAttribute('viewBox',selected.dataset.rect);
      svg.setAttribute('width',width);
      svg.setAttribute('height',height);
      svg.setAttribute('aria-label',selected.text+' · '+item.querySelector('strong').textContent);
    }
  }
  // Include just enough context around a point or a box to read nearby text.
  function windowFor([x,y,w=1,h=1]){
    const height=Math.min(2160,Math.max(244,h+96,w/6));
    const width=Math.min(3840,Math.max(540,w+120,height*1.4));
    const left=Math.max(0,Math.min(3840-width,x+(w-width)/2));
    const top=Math.max(0,Math.min(2160-height,y+(h-height)/2));
    return [left,top,width,height].map(Math.round).join(' ');
  }
  document.addEventListener('screenmark',e=>{
    detail.querySelector('option[value="mark"]')?.remove();
    if(e.detail){
      const mark=new Option('Your mark','mark');
      mark.dataset.rect=windowFor(e.detail);
      detail.add(mark);
    }
    // A new mark follows the pointer. A saved link can also specify a
    // preset to display alongside an existing mark.
    const explicit=restoring&&initial===preset;
    restoring=false;
    showDetail(e.detail&&!explicit?'mark':preset);
    remember();
  });
  detail.onchange=()=>{
    if(detail.value!=='mark')preset=detail.value;
    showDetail(detail.value);
    remember();
  };
  showDetail(preset);
  choose(toggles.some(t=>t.dataset.look===search.get('look'))?search.get('look'):start);
})();

'use strict';
(()=>{
  const one=s=>document.querySelector(s);
  const dialog=one('#inspect'),body=one('.detail-body'),copy=one('#copy');
  const query=one('#lookup'),groups=one('#groups'),kinds=one('#kinds'),reset=one('#reset');
  const counter=one('#count'),csv=one('#csv');
  const clean=s=>s.normalize('NFD').replace(/\p{M}/gu,'').toLowerCase().replace(/[.·_-]/g,' ').trim();
  const sets=[...document.querySelectorAll('[data-group]')];
  const items=[...document.querySelectorAll('.sample')].map(el=>{
    const group=el.closest('section'),link=el.querySelector('a'),content=el.querySelector('template').content;
    const name=el.querySelector('.sample-name').textContent;
    const term=clean([name,el.dataset.source,el.dataset.key,el.dataset.status,content.textContent].join(' '));
    return {el,link,content,name,term,group:group.dataset.group,kind:el.dataset.kind};
  });
  let visible=items,active,previousTitle=document.title;
  function filter(){
    const words=clean(query.value).split(/\s+/).filter(Boolean);
    visible=items.filter(i=>{
      i.el.hidden=!!((groups.value&&i.group!==groups.value)||(kinds.value&&i.kind!==kinds.value)||!words.every(w=>i.term.includes(w)));
      return !i.el.hidden;
    });
    for(const set of sets){
      const count=set.querySelectorAll('.sample:not([hidden])').length;
      set.hidden=count===0;
      set.querySelector('h2 span').textContent=count;
    }
    counter.textContent=visible.length+(visible.length===1?' entry':' entries');
    one('#empty').hidden=visible.length>0;
    csv.disabled=!visible.length;
    reset.hidden=!(query.value||groups.value||kinds.value);
  }
  function change(){
    filter();
    const header=one('.inventory header');
    if(header.getBoundingClientRect().bottom<0)window.scrollTo({top:header.offsetTop+header.offsetHeight,behavior:'instant'});
  }
  query.oninput=groups.onchange=kinds.onchange=change;
  reset.onclick=()=>{
    groups.value=kinds.value=query.value='';
    change();query.focus({preventScroll:true});
  };
  // Export names and usage for original drawings. No pictures or font files.
  csv.onclick=()=>{
    const quote=value=>'"'+value.replaceAll('"','""')+'"';
    const rows=visible.map(i=>{
      const d=i.el.dataset;
      return [i.content.querySelector('.identity span').textContent,i.name,d.source,d.key,d.use,d.status,
        i.content.querySelector('.ref-links a:last-child').href];
    });
    rows.unshift(['Group','Name','Source','Reference','Game use','Preview status','Code']);
    const text=rows.map(row=>row.map(quote).join(',')).join('\r\n')+'\r\n';
    const url=URL.createObjectURL(new Blob(['\uFEFF',text],{type:'text/csv;charset=utf-8'}));
    const a=document.createElement('a');
    a.href=url;a.download='parkbound-icons.csv';a.click();
    setTimeout(()=>URL.revokeObjectURL(url),30000);
  };
  function show(){
    const item=items.find(i=>i.link.hash===location.hash);
    if(!item){
      if(dialog.open)dialog.close();
      document.title=previousTitle;
      active=null;
      return;
    }
    if(item.el.hidden)reset.click();
    active=item;
    body.replaceChildren(item.content.cloneNode(true));
    dialog.setAttribute('aria-label',item.name);
    document.title=item.name+' · '+previousTitle;
    copy.querySelector('span').textContent='Copy link';
    one('#previous').disabled=one('#next').disabled=visible.length===1;
    if(!dialog.open)dialog.showModal();
    dialog.scrollTop=0;
  }
  function browse(delta){
    const item=visible[(visible.indexOf(active)+delta+visible.length)%visible.length];
    history.replaceState(null,'',item.link.hash);
    show();
  }
  function close(){
    const last=active;
    history.replaceState(null,'',location.pathname+location.search);
    show();
    last?.link.focus({preventScroll:true});
    const r=last?.link.getBoundingClientRect();
    if(r&&(r.top<one('.filters').offsetHeight||r.bottom>innerHeight))last.link.scrollIntoView({block:'center'});
  }
  one('#previous').onclick=()=>browse(-1);
  one('#next').onclick=()=>browse(1);
  one('#dismiss').onclick=close;
  dialog.oncancel=e=>{e.preventDefault();close()};
  dialog.onclick=e=>{
    const r=dialog.getBoundingClientRect();
    if(e.target===dialog&&(e.clientX<r.left||e.clientX>r.right||e.clientY<r.top||e.clientY>r.bottom))close();
  };
  copy.onclick=async()=>{
    const url=location.href;
    try{
      await navigator.clipboard.writeText(url);
      if(location.href===url)copy.querySelector('span').textContent='Link copied';
    }catch{window.prompt('Copy icon link',url)}
  };
  addEventListener('keydown',e=>{
    if(e.ctrlKey||e.metaKey||e.altKey||e.isComposing)return;
    if(dialog.open&&(e.key==='ArrowLeft'||e.key==='ArrowRight')){
      e.preventDefault();browse(e.key==='ArrowRight'?1:-1);
    }else if(!dialog.open&&e.key==='/'&&!e.target.matches('select,input')){
      e.preventDefault();query.focus();
    }
  });
  addEventListener('hashchange',show);
  addEventListener('pageshow',filter);
  filter();show();
})();

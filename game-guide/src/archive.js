'use strict';
(()=>{
  const {sources,camps,places}=window.parkRegisters;
  const get=selector=>document.querySelector(selector);
  const all=selector=>[...document.querySelectorAll(selector)];
  const el=(tag,text,cls)=>{
    const node=document.createElement(tag);
    if(text)node.textContent=text;
    if(cls)node.className=cls;
    return node;
  };
  const fold=text=>text.normalize('NFKD').replace(/[\u0300-\u036f'’ʻ]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,' ').trim();
  const fmt=n=>n.toLocaleString('en-US');
  const entries=all('[data-entry]').map(row=>({
    row, key:row.dataset.entry, title:row.querySelector('strong').textContent, text:fold(row.dataset.terms)
  }));
  const terms=new Map(entries.map(p=>[p.key,p]));
  const labels={read:'Reading',evidence:'Measurements & sources',game:'Game files',review:'Verification',guide:'Game Guide',build:'Building the park'};
  function github(path,name){
    const link=el('a',name??path);
    link.href='https://github.com/rustyameadows/national-park-racer/blob/main/'+path.split('/').map(encodeURIComponent).join('/');
    link.target='_blank';link.rel='noreferrer';
    return link;
  }
  for(const {row,key} of entries){
    const container=row.querySelector('.archive-files');
    if(!places[key])continue;
    row.addEventListener('toggle',()=>{
      if(!row.open||container.childElementCount)return;
      for(const [type,paths] of Object.entries(places[key])){
        const block=el('details');
        block.append(el('summary',labels[type]+' · '+paths.length));
        const list=el('div',null,'archive-paths');
        for(const path of paths)list.append(github(path));
        block.append(list);container.append(block);
      }
    });
  }
  const input=get('#find-record');
  const status=get('.archive-total'),section=get('.archive-records'),sites=get('.archive-sites');
  const list=section.querySelector('div'),more=get('.archive-more');
  const records=sources.map(([path,at,record])=>({path,at,record,text:[at,JSON.stringify(record),path].join(' ').toLowerCase()}));
  const groups=all('.archive-group');
  let hits=[],next=0;
  function append(){
    const end=Math.min(next+15,hits.length);
    for(;next<end;next++){
      const {path,at,record}=hits[next];
      const summary=el('summary');
      const title=record?.title||record?.name||record?.source_id||record?.label||record?.id;
      summary.append(el('strong',title?String(title):at),el('span',path+(title?' · '+at:'')));
      const item=el('details');
      item.append(summary,github(path,'Open register on GitHub ↗'));
      item.addEventListener('toggle',()=>{
        if(item.open&&!item.querySelector('pre'))item.append(el('pre',JSON.stringify(record,null,2)));
      });
      list.append(item);
    }
    more.hidden=next===hits.length;
    more.textContent='Show more records · '+fmt(hits.length-next)+' remaining';
  }
  more.onclick=append;
  function siteMatches(text){
    const words=text.replace(/\b(site|campsite|campground|camp)\b/g,' ').trim().split(/ +/);
    const suffix=words.at(-1);
    sites.replaceChildren();
    sites.hidden=true;
    if(words.length<2||!/[0-9]/.test(suffix))return [];
    const names=words.slice(0,-1);
    const results=camps.filter(([key,id])=>{
      const ident=id.toLowerCase();
      return (ident===suffix||(key==='sheep'&&ident==='g'+suffix))&&names.every(t=>terms.get(key).text.includes(t));
    });
    for(const [key,id,label,arrival] of results){
      const gap=Math.hypot(label[0]-arrival[0],label[1]-arrival[1]);
      const pair=v=>v.slice(0,2).map(n=>n.toFixed(2)).join(', ');
      const item=el('div');
      item.append(el('h3',terms.get(key).title+' · Site '+id),
        el('p',`The kart arrives ${gap.toFixed(2)} m from the label.`),
        el('span',`Map label (${pair(label)}) · Arrival (${pair(arrival)}) · JOTR game metres east and south`));
      sites.append(item);
    }
    sites.hidden=!results.length;
    return results;
  }
  function find(){
    const raw=input.value.trim().toLowerCase(),text=fold(raw);
    const words=text.split(' '),matches=siteMatches(text);
    let placeCount=0;
    // Exact landmarks come before other sites whose aliases mention them.
    for(const group of groups){
      const rows=[...group.querySelectorAll('[data-entry]')];
      const order=el=>text&&fold(terms.get(el.dataset.entry).title)===text?-1:entries.findIndex(p=>p.row===el);
      for(const row of rows.sort((a,b)=>order(a)-order(b)))group.append(row);
    }
    for(const {row,key,text:haystack} of entries){
      const match=words.every(word=>haystack.includes(word))||matches.some(([k])=>k===key);
      row.hidden=!match;
      if(match)placeCount++;
    }
    for(const group of groups)group.hidden=!group.querySelector('[data-entry]:not([hidden])');
    hits=[];
    if(matches.length){
      hits=[...new Set(matches.flatMap(row=>row[4]))].map(i=>records[i]);
    }else if(raw.length>=2){
      const direct=[],partial=[];
      for(const entry of records){
        if(entry.text.includes(raw))direct.push(entry);
        else if(words.length>1&&words.every(word=>entry.text.includes(word)))partial.push(entry);
      }
      hits=direct.concat(partial);
    }
    next=0;list.replaceChildren();section.hidden=!hits.length;
    if(hits.length)append();
    const counts=[placeCount+' place'+(placeCount===1?'':'s'),fmt(hits.length)+' source record'+(hits.length===1?'':'s')];
    status.textContent=!raw?'':!placeCount&&!hits.length?'No results. Try a shorter name or a source ID.':counts.join(' · ');
    if(matches.length===1)terms.get(matches[0][0]).row.open=true;
    else if(text)for(const p of entries){
      if(fold(p.title)===text||p.key.toLowerCase()===raw)p.row.open=true;
    }
  }
  for(const button of all('[data-example]'))button.onclick=()=>{
    input.value=button.textContent;find();input.focus({preventScroll:true});
  };
  input.value=new URLSearchParams(location.search).get('find')||'';
  input.oninput=find;
  find();
})();

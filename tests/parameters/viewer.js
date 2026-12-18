'use strict';
(() => {
const $ = selector => document.querySelector(selector);
const $$ = selector => Array.from(document.querySelectorAll(selector));
const data = JSON.parse($('#catalog').textContent);
const {sections, entries, excerpts, itemKeys, parks} = data;
const ids = Object.keys(entries), count = ids.length;
const escape = value => String(value).replace(/[&<>"']/g, c=>({'&':'&amp;', '<':'&lt;', '>':'&gt;', '"':'&quot;', "'":'&#39;'}[c]));
const icons = {
  search:'M20 20l-5-5M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0',
  pinned:'M7 3h10v2l-1 1v5l3 3v1H5v-1l3-3V6L7 5zm5 12v6',
  guide:'M12 21a9 9 0 1 1 0-18 9 9 0 1 1 0 18M9.5 9a2.5 2.5 0 1 1 4.1 2c-1 .7-1.6 1-1.6 2.5M12 16.5v.1',
  menu:'M3 6h18M3 12h18M3 18h18', close:'M5 5l14 14M19 5 5 19',
  overview:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
  all:'M4 6h1m4 0h11M4 12h1m4 0h11M4 18h1m4 0h11',
  arrow:'M4 12h16m-6-6 6 6-6 6', back:'M20 12H4m6-6-6 6 6 6',
  more:'M9 5l7 7-7 7', down:'M6 9l6 6 6-6',
  check:'M4 12l5 5L20 6', link:'M9 15l6-6m-4-2 2-2a4 4 0 1 1 6 6l-2 2M7 11l-2 2a4 4 0 1 0 6 6l2-2',
  code:'M7 7l-5 5 5 5M17 7l5 5-5 5M14 4l-4 16',
  boost:'M14 2 4 14h7l-1 8 10-13h-7z',
  pace:'M4 18a10 10 0 1 1 16 0H4M12 14l5-6M12 6v1M5 12h1M7 8l1 1M18 12h1M11 15a1 1 0 1 0 2 0 1 1 0 1 0-2 0',
  engine:'M5 7v10M12 7v10M19 7v5H5M3 5a2 2 0 1 1 4 0 2 2 0 1 1-4 0M10 5a2 2 0 1 1 4 0 2 2 0 1 1-4 0M17 5a2 2 0 1 1 4 0 2 2 0 1 1-4 0M3 19a2 2 0 1 1 4 0 2 2 0 1 1-4 0M10 19a2 2 0 1 1 4 0 2 2 0 1 1-4 0',
  drift:'M5 21c0-4 8-3 8-7S3 10 7 5M12 21c0-3 8-3 8-8S10 8 14 3M3 5l5-2 1 5',
  handling:'M12 21a9 9 0 1 1 0-18 9 9 0 1 1 0 18M3 11h6l3 3 3-3h6M12 14v7M10 8h4',
  draft:'M3 5h10M1 10h9M4 15h4M13 9l7 5-7 5M9 14h10',
  strategy:'M4 20V5m0 9h7l3-3 4 3m-2-4 3-5m-4 0h4v4M8 20h12M4 5l4 4M4 5 1 8',
  traffic:'M4 20v-4c0-5 15-4 15-10V3m-4 3 4-3 3 3M4 3v4c0 2 1 2 2 3m8 4c4 1 5 2 5 6m-4-3 4 3 3-3',
  contact:'M12 2l2.5 6 6-2-3 6 4 5-7-.2L12 22l-3-5-7 .3 4-5.3-3-6 6 2z',
  pickups:'M3 7l9-5 9 5v10l-9 5-9-5zM3 7l9 5 9-5m-9 5v10M8 4l9 5',
  effects:'M14 3l2.4 6.6L23 12l-6.6 2.4L14 21l-2.4-6.6L5 12l6.6-2.4zM5 2v5M2.5 4.5h5M4 17v4M2 19h4',
  recovery:'M3 17c3-1 4-9 7-10s4 6 6 5c2-.5 3-7 5-9M3 21c5 0 6-8 8-7s3 4 5 4c3 0 4-5 5-6',
  race:'M5 22V3m0 1c6-5 8 5 15 0v10c-7 5-9-5-15 0M12 5v8M6 9c5-4 8 4 14 0',
  karts:'M6 18H4v-6l2-2 2-5h8l2 5 2 2v6h-2M8 18h8M5 18v2m14-2v2M6 10h12M7 14h2m6 0h2',
  course:'M3 5l6-2 6 3 6-2v15l-6 2-6-3-6 2zM9 3v15m6-12v15',
  forks:'M12 21v-5c0-6-7-5-7-11m0 0 3 3M5 5 2 8m10 9c0-9 7-7 7-14m0 0-3 3m3-3 3 3',
  surface:'M7 16a4 4 0 1 1 0-8 6 6 0 0 1 11.5 1A3.5 3.5 0 1 1 19 16H7m1 3-1 2m6-2-1 2m6-2-1 2',
  input:'M7 5h10c3 0 5 8 5 12 0 3-3 3-4 1l-3-3H9l-3 3c-2 2-4 2-4-1 0-4 2-12 5-12M6 10h4M8 8v4m8-3h.4m1.5 2.5h.4',
  camera:'M3 7h4l2-3h6l2 3h4v13H3zM8 13a4 4 0 1 1 8 0 4 4 0 1 1-8 0',
  feel:'M2 12h4l3-8 5 16 3-8h5',
  zoom:'M3 9V3h6M15 3h6v6M3 15v6h6m6 0h6v-6'
};
function icon(name, size=18){
  return `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round" aria-hidden="true"><path d="${icons[name]}"/></svg>`;
}
const groups = [
  ['Driving', 'boost drift engine handling draft contact', 'teal'],
  ['Rivals', 'pace strategy traffic', 'orange'],
  ['Items', 'pickups effects recovery', 'indigo'],
  ['Race & parks', 'race karts course surface forks', 'green'],
  ['Controls & feel', 'input camera feel', 'blue']
].map(([name, names, tint])=>({name, names:names.split(' '), tint}));
const order = groups.flatMap(group=>group.names);
const tone = name => groups.find(g=>g.names.includes(name))?.tint || 'teal';
const grouped = Object.fromEntries(order.map(key=>[key,ids.filter(id=>entries[id].section===key)]));
const kinds = {menu:'Game menu',switch:'In race',code:'Code setting',rule:'Shared rule',route:'Course data'};
const has = (object, key) => Object.hasOwn(object, key);
const ordered = order.flatMap(s=>grouped[s]);
const pins = new Set();
const input = $('#query'), main = $('#content'), sheet = $('#sheet'), menu = $('#menu');
let view = 'overview', focusId = '', selectedKind = '', query = '', previous = [], origin;
const value = id => escape(entries[id].value);
const marker = id => `<span class="token ${entries[id].kind}">${kinds[entries[id].kind]}</span>`;
const label = id => escape(entries[id].title);
const face = idx => `<img class="face" alt="" src="${data.faces[idx]}">`;
const badge = idx => `<img class="badge" alt="" src="${data.icons[idx]}">`;
function cell(id, html='', cls='', txt=''){
  const description = escape(txt || (entries[id].title + ' · ' + entries[id].value));
  return `<button type="button" class="hit ${cls}" data-id="${id}" aria-label="${description}" title="${description}">${html || value(id)}</button>`;
}
function pin(id){
  return `<button class="bare pin" data-pin="${id}" aria-pressed="${pins.has(id)}" title="${pins.has(id)?'Unpin':'Pin'} ${label(id)}" aria-label="Pin ${label(id)}">${icon('pinned',16)}</button>`;
}
function announce(message){$('#status').textContent=message}

function navigation(){
  const item=(id,text,n)=>`<a href="#${id}" ${view===id || (id==='overview' && view==='all') ?'aria-current="page"':''}>${icon(id,17)}<span>${text}</span><small>${n}</small></a>`;
  const html=`<div class="railbox">${item('overview','All systems',count)}
    ${groups.map(g=>`<div class="navgroup ${g.tint}"><h2>${g.name}</h2>${g.names.map(key=>item(key,sections[key].title,grouped[key].length)).join('')}</div>`).join('')}
    </div>`;
  $$('.rail').forEach(el=>{el.innerHTML=html});
  $('.saved').innerHTML=icon('pinned',17)+`<span>Pinned</span><b>${pins.size}</b>`;
  $('.saved').setAttribute('aria-label','Pinned parameters, '+pins.size);
  $('.saved').classList.toggle('current', view==='pinned');
}
function panel(key, title, sub, html, cls=''){
  return `<section class="panel ${tone(key)} ${cls}" data-system="${key}">
    <a class="panelHead" href="#${key}" aria-label="All ${grouped[key].length} entries in ${sections[key].title}">
      <span class="sym">${icon(key,19)}</span><h2>${title || sections[key].title}</h2>
      <span class="open">${grouped[key].length} ${icon('arrow',15)}</span>
    </a>${sub?`<p class="sub">${sub}</p>`:''}${html}</section>`;
}
function facts(pairs){
  return `<div class="facts">${pairs.map(([id,short])=>cell(id,`<span>${short||label(id)}</span><strong>${value(id)}</strong>`,'fact')).join('')}</div>`;
}
function mini(pairs){
  return `<div class="mini">${pairs.map(spec=>{
    const [id,short]=Array.isArray(spec)?spec:[spec];
    return cell(id, `<span>${short || label(id)}</span><b>${value(id)}</b>`,'minirow');
  }).join('')}</div>`;
}
function boosts(){
  return panel('boost','Boost bank','Road refill time for each successive charge.',
    `<div class="bankCells">${data.refill.map((v,i)=>cell('charge'+(i+1), `<span>Cell ${i+1}</span><b>${v}<small> s</small></b><i><em style="width:${v/Math.max(...data.refill)*100}%"></em></i>`,'battery')).join('')}</div>`
    +facts([['gate','Gas required'],['capacity','Capacity'],['burst','Burst length'],['power','Speed bonus']]), 'boostcard');
}
function pace(){
  const bands=[['aifriendly','Friendly'],['aicare','Rally · cautious'],['aireg','Rally · regular'],['aifast','Rally · quick'],['aiexpert','Expert']];
  return panel('pace','AI throttle','Base gas before variation, corners and traffic.',
    `<div class="pace">${bands.map(([id,name])=>cell(id,`<span>${name}</span><i><em style="width:${value(id)}"></em></i><b>${value(id)}</b>`,'gas')).join('')}</div>`
    +cell('airule',`<span class="dot"></span>Rally has 3 cautious, 6 regular and 2 quick rivals. ${icon('more',14)}`,'note'), 'gascard');
}
function engine(){
  const max=data.gears[0][3];
  const rows = data.gears.map(([lo,hi,down,start,end],i)=>cell('gear'+(i+1),
    `<span class="digit">${i+1}</span><span>${down??'–'}</span><span>${i===4?'–':hi}</span>
    <i><em style="width:${start/max*100}%"><u style="width:${end/start*100}%"></u></em></i><b>${start} <small>→</small> ${end}</b>`,'gear',
    `Gear ${i+1}, ${entries['gear'+(i+1)].brief} Acceleration ${start} to ${end} u/s²`)).join('');
  return panel('engine','Engine & gears','Shift speeds in u/s. Pull at entry and exit in u/s².',
    `<div class="gears"><div class="gear key"><span>Gear</span><span>Down</span><span>Up</span><span>Pull</span></div>${rows}</div>
    <div class="strip">${cell('shift','Shift <b>'+value('shift')+'</b>')}${cell('top','Base top <b>'+value('top')+'</b>')}</div>`,'gearcard');
}
function drift(){
  return panel('drift','Drift rewards','Work builds in a turn. Release for the highest earned kick.',
    `<div class="stages"><div class="stage key"><span>Stage</span><span>Work</span><span>Duration</span><span>Speed bonus</span></div>
    ${data.kicks.map(([w,d,p],i)=>`<div class="stage s${i+1}">${cell('tier'+(i+1),`<i class="chevs">${icon('more',14).repeat(i+1)}</i><b>${i+1}</b>`)}
      ${cell('tier'+(i+1),String(w))}${cell('kicktime'+(i+1))}${cell('kick'+(i+1))}</div>`).join('')}</div>`
    +mini([['slideon','Engages above'],['alignment','Minimum bend'],['driftbonus','Bank credit rate']]),'driftcard');
}
function weights(){
  const columns=[0,1,2,3,4,6], titles=['Canopy','Firefly','Gust','Stone','Weed','Aurora','Sunburst'];
  const header=columns.map(idx=>'<th scope="col">'+cell(itemKeys[idx],badge(idx)+'<span>'+titles[idx]+'</span>','pinlabel',data.names[idx]+' · item details')+'</th>').join('');
  const rows=data.weights.map((weights,i)=>`<tr><th scope="row">${cell('pool'+i,data.bands[i],'',data.bands[i]+' · all base weights')}</th>
    ${columns.map(idx=>{
      const w=weights[idx];
      return `<td>${cell('pool'+i,`<span class="heat ${w>25?'dark':''} ${w===0?'off':''}" style="--a:${w?(.074+w/58):0}">${w}</span>`,'',`${data.bands[i]} · ${data.names[idx]} · weight ${w}`)}</td>`;
    }).join('')}</tr>`).join('');
  return panel('pickups','Item weights by place','Relative weights before repeat and full-bank adjustments. Darker cells carry more weight.',
    `<div class="weightwrap"><table class="weights" aria-label="Base pickup weights"><thead><tr><th scope="col">Place</th>${header}</tr></thead><tbody>${rows}</tbody></table></div>
    ${cell('auroragap',badge(5)+'<span><b>Aurora Run</b> rolls separately for 7th–12th, based on the gap to sixth.</span>'+icon('more',15),'auroranote')}`,'weightcard');
}
const axes=['karttop','kartpull','kartsteer','kartdrift'];
function karts(){
  const heads=['Top','Pull','Steer','Drift'];
  return panel('karts','Kart tuning','Multipliers on the same base kart. 100% is neutral. Select a driver for the full setup.',
    `<div class="drivers"><div class="driver key"><span>Driver</span>${heads.map((short,i)=>cell(axes[i],short)).join('')}${cell('kartstyle','AI style')}</div>
    ${data.karts.map((kart,i)=>cell('kart'+i,`<span class="who">${face(i)}${kart.name}</span>${kart.tune.map(n=>`<span class="tune ${n>100?'plus':n<100?'minus':''}" style="--depth:${n===100?0:0.035+Math.abs(n-100)*.012}">${n}%</span>`).join('')}<span class="style">${kart.style}</span>`,
        'driver',kart.name+', top, pull, steering, drift '+kart.tune.join('%, ')+'%, '+kart.style)).join('')}</div>
    <div class="legend"><span><i class="pos"></i>Above base</span><span><i class="neg"></i>Below base</span>${cell('kartstyle','How AI styles work '+icon('more',13))}</div>`,'kartcard');
}

function powers(){
  return panel('effects','Item powers','Select an item to inspect its rules and limits.',
    `<div class="powers">${itemKeys.map((id,idx)=>cell(id,badge(idx)+'<b>'+data.names[idx]+'</b><span>'+value(id)+'</span>'+icon('more',14),'powerrow')).join('')}</div>`,'powercard');
}
function recovery(){
  return panel('recovery','Aurora Run','What controls guided recovery.',mini([['aurora','Duration range'],['aurorapower','Guided surge'],['auroratrim','Early release'],['auroracool','Draw cooldown']]),'recoverycard');
}
const lands = {cliff:'Cliff',water:'Lake',ford:'Ford',loose:'Loose',bank:'Bank'};
function roadbar(park){
  const pct=n=>(100*n/park.length).toFixed(4)+'%';
  return `<span class="road" aria-hidden="true">${park.hazards.map(([lo,hi,side,kind])=>`<i class="${kind} ${side<0?'left':'right'}" style="left:${pct(lo)};width:${pct(hi-lo)}"></i>`).join('')}${park.rows.map(f=>`<em style="left:${f*100}%"></em>`).join('')}</span>`;
}
function roadkey(){
  return `<div class="legend roadkey">${Object.entries(lands).map(([value,text])=>`<span><i class="${value}"></i>${text}</span>`).join('')}<span><i class="pinmark"></i>Pickup</span></div>`;
}
function courses(){
  return panel('course','Courses & pickup rows','Each strip follows one lap. Top marks the left edge, bottom the right. Open a park for distances.',
    `<div class="courses"><div class="park key"><span>Park</span><span class="axis">Start <b>½ lap</b> Finish</span><span>Rows</span></div>
    ${parks.map(p=>cell('course'+p.code.toLowerCase(),`<span>${p.name}</span>${roadbar(p)}<b>${p.rows.length}</b>`, 'park')).join('')}</div>${roadkey()}`,'coursecard');
}
function surroundings(){
  return panel('surface','Weather & grip','Maximum reductions before the grip floor.',
    `<div class="weather">${[['damp','Damp',16],['frost','Frost',31],['wash','Wet tires',12],['grit','Grit',6]].map(([id,name,n])=>cell('conditions',`<span>${name}</span><i><em style="width:${n/35*100}%"></em></i><b>−${n}%</b>`,'gas',name+' · grip penalty '+n+'%')).join('')}</div>`+mini(['grip','fall','rejoin']),'weathercard')+
    panel('forks','Joshua Tree shortcuts','Sand lane and Wind Window.',mini(['forkentry','windgate','windboost','windarc']),'shortcard');
}
const compact = {
  race:['driver','difficulty','grid','format','weather','laps'],
  strategy:['patience','firstwait','spacing','fullwait','aiclear','itemwait'],
  traffic:['scan','builddraft','passhold','passmargin','aispace','aislow'],
  handling:['loadgas','loadrate','lock','driftlock','transfer','travel'],
  draft:['draftzone','draftwidth','draftspeed','towhold','draftpay','passpay'],
  contact:['boxwidth','boxlength','repeatcontact','knock','rail','railslow'],
  input:['steerdead','triggerdead','trigger','reversehold','touch','autotoggle'],
  camera:['boom','camheight','lens','lookdead','lookspeed','orbit'],
  feel:['spring','wheelspin','impactmotor','proximity','pinflash','rumble']
};
function dashboard(){
  const block=key=>panel(key,'',sections[key].sub,mini(compact[key]),'compact');
  return `<div class="dashboard">
    ${boosts()}${pace()}${engine()}${weights()}${drift()}
    <div class="leftwide">${karts()}</div>
    <div class="stack">${powers()}${recovery()}</div>
    ${['strategy','traffic','race','handling','draft','contact'].map(block).join('')}
    <div class="leftwide">${courses()}</div>
    <div class="stack">${surroundings()}</div>
    ${['input','camera','feel'].map(block).join('')}
  </div>`;
}

const kindsGroup = {game:['menu','switch'], engine:['code','rule'], course:['route']};
const relatedTerms = {
  boost:'boost refill recharge cells meter nitro acceleration turbo speed burst momentum charge replenishment fuel gas bar reload regeneration recovery',
  drift:'boost slide skid drift hop jump charging mini turbo',
  pace:'computer driver cpu opponents rivals difficulty ai throttle gas speed line racing rubber band',
  strategy:'computer cpu opponents rivals difficulty ai decision item boost',
  traffic:'computer cpu opponents rivals difficulty ai passing',
  effects:'item power up powerup pickup attack defensive buff weapon projectile',
  pickups:'pin pickup item power up powerup probability odds loot random chance',
  recovery:'aurora run recovery catch up catchup comeback autopilot boost rubber band item',
  karts:'tune car driver acceleration top speed kart character rating',
  engine:'transmission gear shift motor pull gas throttle speed acceleration',
  handling:'turn steering tires tyres line corner physics handling grip',
  contact:'crash impact hit collision wall bumper',
  surface:'conditions weather terrain rescue water falling physics offroad',
  input:'gamepad controller button joystick switch xbox keyboard',
  feel:'feedback suspension kart controller sound haptics rumble',
  draft:'slipstream tow drafting overtake boost pass'
};
const synonyms={
  charge1:'boost refill recharge replenishment time empty first cell road passive regen rate speed',
  charge2:'boost refill recharge replenishment time second cell road passive regen rate speed',
  charge3:'boost refill recharge replenishment time third cell road passive regen rate speed',
  burst:'boost length duration time timer how long does it last',
  spacing:'ai boost usage rate wait rival cooldown time',ready:'ai boost use conditions cpu computer boost fire trigger',
  airhythm:'rally ai throttle changes pace gas variation',aiexpert:'ai expert fast hard',
  roadclean:'boost refill conditions dirty ground',aurora:'catch up power item fast recovery',
  gate:'boost refill minimum throttle gas full pedal',capacity:'how many boosts bank size max refill',
  driftwork:'drift charge rate speed slide',driftcredit:'boost refill drift credit bank',
  trigger:'zr zl rt lt r2 l2 y rear boost back button',binding:'switch pro ps5 dualsense xbox face layout',
  roll:'random rng award item odds pin distribution',firefly:'speed tail trail',
  stonerange:'shell rock projectile target',weedlife:'tumbleweed banana trap',
  sun:'refill charge stock spare full bank', auroraodds:'catch up item weight probability distribution',
  grid:'fifth twelfth starting last back',airule:'rubberband rubber band catchup catch up',
  top:'maximum vmax top speed velocity',
  motor:'ramp throttle acceleration',partial:'throttle acceleration gas',
  aifast:'rally quick fast best leader',aireg:'rally normal middle medium',aicare:'rally slow cautious'
};
function norm(text){
  return text.toLowerCase().normalize('NFKD').replace(/[\u0300-\u036f]/g,'').replace(/[^a-z0-9%.×+]+/g,' ').trim();
}
const hay = Object.fromEntries(ordered.map(id=>{
  const e=entries[id],s=e.section;
  const where=e.refs.map(r=>excerpts[r][0]).join(' ');
  const extra = s==='course' ? parks.filter(p=>'course'+p.code.toLowerCase()===id).map(p=>p.code+' '+p.state+' '+p.source).join(' ') : '';
  const code=e.refs.map(r=>excerpts[r][2].split('\n').map(l=>l.split('#')[0].split('//')[0]).join(' ')).join(' ');
  return [id,[e.title, e.value, e.group, sections[s].title, (synonyms[id]||'')+' '+extra, e.brief, e.detail, where+' '+kinds[e.kind], relatedTerms[s]||'', code.replace(/[^A-Za-z_]/g,' ')].map(norm)];
}));
function search(text){
  const q=norm(text);
  if(!q)return ordered;
  const words=q.split(' ');
  return ordered.map(id=>{
    const fields=hay[id], priority=[90,45,53,48,42,36,20,18,7,1];
    let rating=0;
    for(const word of words){
      const index=fields.findIndex((str,i)=>i===9 ? (word.length>3&&str.split(' ').includes(word)):str.includes(word));
      if(index<0)return null;
      rating+=priority[index];
    }
    if(words.length>1 && (fields[4].startsWith(q+' ') || fields[4]===q))rating+=210;
    if(fields[0]===q)rating+=600;
    else if(fields[0].includes(q))rating+=150;
    return [id,rating];
  }).filter(Boolean).sort((a,b)=>b[1]-a[1]).map(pair=>pair[0]);
}
function row(id,mixed){
  const e=entries[id];
  const photo=id.match(/^kart(\d+)$/),item=itemKeys.indexOf(id);
  const thumb=photo?face(+photo[1]):item>=0?badge(item):'';
  return `<div class="line ${tone(e.section)}">
    ${pin(id)}
    <button class="read" data-id="${id}" aria-label="${escape(e.title+', '+e.value)}">
      <span class="name">${thumb}<span>${mixed?`<small>${sections[e.section].title}</small>`:''}<strong>${label(id)}</strong></span></span>
      <b class="number">${value(id)}</b>
      <span class="brief">${escape(e.brief)}</span>
      ${marker(id)}${icon('more',14)}
    </button>
  </div>`;
}
function listHTML(selected,mixed){
  const results=[];
  let last='',group='';
  for (const id of selected){
    const e=entries[id], section=e.section;
    if(!mixed && last!==section){
      if(last)results.push('</section>');
      results.push(`<section class="catalog ${tone(section)}">`);
      if(view==='all')results.push(`<a href="#${section}" class="listinghead"><span class="sym">${icon(section,20)}</span><h2>${sections[section].title}</h2>${icon('arrow',17)}</a>`);
      last=section;
      group='';
    }
    if(!mixed && group!==e.group){
      group=e.group;
      results.push(`<h3>${escape(group)}</h3>`);
    }
    results.push(row(id,mixed));
  }
  if(last)results.push('</section>');
  return mixed?`<section class="catalog mixed">${results.join('')}</section>`:results.join('');
}
function viewSwitch(){
  const isHome=view==='overview'||view==='all';
  return `<div class="viewbar">
    ${[['overview','Dashboard'],['all','Full list']].map(([key,title])=>`<a class="${isHome&&view===key?'active':''}" href="#${key}">${icon(key,16)}${title}</a>`).join('')}
  </div>`;
}
function overviewPart(key){
  if(selectedKind)return '';
  const see=(id,t)=>cell(id,t,'insetlink');
  if(key==='pace'){
    const columns=['Friendly','Rally','Expert'];
    const line=(what,refs,labels)=>`<tr><th scope="row">${what}</th>${labels.map((text,n)=>{
      const ref=typeof refs==='string'?refs:refs[n];
      return `<td>${cell(ref,text,'',columns[n]+' · '+what+' · '+text)}</td>`;
    }).join('')}</tr>`;
    const table=`<table class="levels" aria-label="AI difficulty settings">
      <thead><tr><th scope="col">Driving input</th>${columns.map(n=>`<th scope="col">${n}</th>`).join('')}</tr></thead>
      <tbody><tr><th scope="row">Base throttle</th>
      <td>${cell('aifriendly')}</td><td class="triple">${['aicare','aireg','aifast'].map(id=>cell(id)).join('')}</td><td>${cell('aiexpert')}</td></tr>
      ${line('Character step',['aifriendly','aiseat','aiexpert'],['+2.7 pp','+1.4 pp','+1.2 pp'])}
      ${line('Road variation',['aifriendly','airhythm','aiexpert'],['0–6 pp','0–7.1 pp','0–2 pp'])}
      ${line('Start delay factor','aistart',['×1.45','×1.05','×0.65'])}
      ${line('Base corner caution','caution',['0.62','0.16','0'])}
      ${line('Mistake strength','lapse',['×1','×1','×0.25'])}
      ${line('Base drift threshold','aitrigger',['0.396','0.396','0.35'])}
      ${line('First boost delay','firstwait',['+3.4 s','+2.25 s','+0 s'])}
      ${line('Boost opportunity','chance',['> 0.65','> 0.17','> −0.36'])}
      </tbody></table>`;
    return `<section class="insight orange"><h2>Difficulty settings</h2>
       <p>${see('airule','Rally seats')} have three base throttle levels. The other difficulties each have one. The character step depends on the driver, and the road adds a separate variation.</p>
       ${table}<div class="explain">${icon('boost',16)} <span>${see('gate','Road refill')} requires 99.9% gas. Even the quickest Rally seats stay below that threshold. Rivals can still earn ${see('draftpay','drafting credit')} and ${see('driftcredit','drift credit')}.</span></div></section>`;
  }
  const strip=(label,points)=>`<div class="rulebox"><h3>${label}</h3>${mini(points)}</div>`;
  if(key==='boost'){
    return `<section class="insight teal"><h2>How the bank works</h2><p>Everyone starts with ${see('startcell','one cell')}. Regular road charging needs ${see('gate','99.9% gas')} and ${see('roadclean','clean contact')}. It reaches the full rate at ${see('rollgate','16 u/s')}.</p>
      <div class="flow">
      ${strip('Time per cell', [['charge1','First'],['charge2','Second'],['charge3','Third'],['recharge','During burst']])}
      ${strip('Other ways to fill', [['draftpay','Draft'],['passpay','Close pass'],['rampcredit','Landing'],['sun','Sunburst']])}
      ${strip('Spending a charge', [['cost','Cost'],['burst','Duration'],['power','Speed bonus'],['surge','Extra pull']])}
      </div>
      <div class="explain">${icon('drift',17)}<span>${see('driftcredit','Drift credit')} adds to the bank on release. A ${see('tier1','drift kick')} fires separately, even with a full bank. ${see('pursuitpay','Pursuit credit')} can also build behind the pack.</span></div>
    </section>`;
  }
  if(key==='strategy'){
    const steps=[
      ['ready','Charge ready','At least one cell, low to the road, no burst, spin or Aurora.'],
      ['spacing','Timing','The first delay has elapsed and enough time has passed since the previous burst.'],
      ['chance','Opportunity','Passing, an Apex exit, spare charge, the final stretch or a favorable road phase.'],
      ['aiclear','Clear road','A straight, open main road, with no Firefly active or charge reserved for the ramp.']
    ];
    return `<section class="insight orange"><h2>When a rival spends a boost</h2>
      <p>Ordinary use needs all four checks. The ${see('aijump','jump approach')} can bypass the last three. ${see('format','Boosts only')} always satisfies the opportunity check.</p>
      <div class="gateflow">${steps.map(([key,name,body],i)=>cell(key,`<span class="gateheading"><strong>${i+1}</strong> ${name}</span><span>${body}</span>`,'step')).join('')}</div>
      <div class="explain">${icon('pace',17)}<span>${see('patience','Driving style')} sets patience. ${see('firstwait','Difficulty')} and ${see('fullspacing','race format')} add delays. The ${see('fullwait','nearly full bank rule')} can shorten the wait.</span></div></section>`;
  }
  return '';
}
function render(){
  navigation();
  const overview=view==='overview', all=view==='all', saved=view==='pinned', searching=view==='search';
  const focused=has(sections,view);
  const wrapper=focused?sections[view]:{};
  const pool=overview||all?ordered:saved?[...pins]:searching?search(query):grouped[view];
  const filtered=!selectedKind?pool:pool.filter(id=>kindsGroup[selectedKind].includes(entries[id].kind));
  const title=overview||all?'Race parameters':saved?'Pinned parameters':searching?'Search results':wrapper.title;
  const caption=overview?`Single-player · ${count} entries across ${order.length} systems. Select a value for its rules and source.`:
    all?'All single-player racing settings and rules, grouped by system.':
    saved?'Compare any settings together. Pins stay here until you reload this page.':
    searching?`${filtered.length} ${filtered.length===1?'match':'matches'} for “${escape(query)}”`:escape(wrapper.sub);
  const choices=[['','All'],['game','In game'],['engine','In code'],['course','Course data']].map(([k,name])=>{
    const num=pool.filter(id=>!k||kindsGroup[k].includes(entries[id].kind)).length;
    return (!num&&k!==selectedKind)?'':`<button class="filter" data-group="${k}" aria-pressed="${k===selectedKind}">${name} <small>${num}</small></button>`;
  }).filter(Boolean);
  const tabs=choices.length===2 && !selectedKind ? `<span class="sectioncount">${pool.length} entries</span>` : choices.join('');
  const trail=overview||all?'':`<a href="#overview" class="trail">${icon('back',14)}All systems</a>`;
  const lists=overview?'':`${overviewPart(view)}<div class="filters">${tabs}<button data-action="guide" class="tip">${icon('guide',15)}Units & labels</button></div>
    ${filtered.length ? '<div class="columns key"><span>Parameter</span><span>Current value</span><span>What it controls</span><span>Type</span></div>' : ''}
    ${filtered.length ? listHTML(filtered,searching||saved):`<div class="empty">${icon(saved?'pinned':'search',24)}
       <h2>${saved && !pool.length?'No pinned settings yet':'No matching settings'}</h2>
       <p>${saved && !pool.length?'Select the pin on any entry to put it here.':'Try a different term or clear the filter.'}</p>
       ${selectedKind?'<button data-group="" class="filter">Show all types</button>':'<a href="#all">Browse the full list →</a>'}</div>`}`;
  main.innerHTML=`<div class="heading">
    <div>${trail}<h1>${title}</h1><p>${caption}</p></div>${viewSwitch()}
  </div>${overview?dashboard():lists}
  <footer><span>${icon('race',14)} Single-player race <i>·</i> Read-only <i>·</i> ${data.revision}</span><button data-action="top">Back to top ↑</button></footer>`;
  document.title=title+' · PARKBOUND';
  input.closest('.search').classList.toggle('hastext',!!input.value);
  $('[data-action="clear"]').hidden=!input.value;
  if(searching)announce(filtered.length+' matches');
  const active=$('#sidebar [aria-current]');
  if(active && (active.getBoundingClientRect().bottom > innerHeight || active.getBoundingClientRect().top < 60)){
    const parent=$('#sidebar');
    parent.scrollTop+=active.getBoundingClientRect().top-parent.getBoundingClientRect().top-48;
  }
}

function extra(id){
  const park=parks.find(p=>'course'+p.code.toLowerCase()===id);
  if(park){
    const rows=park.hazards.map(([x,y,side,kind])=>`<tr><td><i class="${kind}"></i>${lands[kind]}</td><td>${side<0?'Left':'Right'}</td><td>${x}–${y} u</td></tr>`).join('');
    return `<div class="parkdetail"><h3>One lap · ${park.length.toFixed(2)} u</h3>${roadbar(park)}${roadkey()}
      <h3>Pickup rows · fraction of lap</h3><div class="stations">${park.rows.map(n=>`<span>${n}</span>`).join('')}</div>
      <small>${park.source}</small>
      <h3>Roadside sections</h3><table><thead><tr><th>Surface</th><th>Side</th><th>Start–end</th></tr></thead><tbody>${rows}</tbody></table>
    </div>`;
  }
  if (/^pool\d$/.test(id)){
    const idx=Number(id.slice(-1));
    return `<div class="distribution"><h3>Base weights</h3>${data.weights[idx].map((n,i)=>cell(itemKeys[i],
      badge(i)+'<span>'+data.names[i]+'</span><b>'+(i===5?'Separate':n)+'</b>'+icon('more',14),'powerrow')).join('')}</div>`;
  }
  if(/^kart\d+$/.test(id)){
    const kart=data.karts[Number(id.slice(4))];
    return `<div class="distribution"><h3>Driver multipliers</h3>${axes.map((aid,i)=>cell(aid,`<span>${label(aid)}</span><b>${kart.tune[i]}%</b>${icon('more',14)}`,'powerrow')).join('')}</div>`;
  }
  if(id==='night'||id==='localweather'||id==='stations') {
    return `<div class="distribution"><h3>${id==='stations'?'Rows per course':'Local weather'}</h3>${parks.map(p=>cell('course'+p.code.toLowerCase(),`<span>${p.name}</span><b>${id==='stations'?p.rows.length:p.weather}</b>${icon('more',14)}`,'powerrow')).join('')}</div>`;
  }
  return '';
}
function source(id){
  const refs=entries[id].refs;
  return `<div class="sources"><h3>Source in the game</h3>${refs.map(ref=>{
    const [file,start,code]=excerpts[ref], lines=code.split('\n');
    const tagged=lines.map((text,i)=>`<span class="coderow"><i>${start+i}</i><code>${escape(text)}</code></span>`).join('');
    return `<details><summary>${icon('code',15)}<span>${file} · ${start}${lines.length>1?'–'+(start+lines.length-1):''}</span>${icon('down',15)}</summary>
      <div class="snippet" tabindex="0">${tagged}</div></details>`;
  }).join('')}</div>`;
}
const categoryNote = {
  menu:'Available through the game’s menus. Defaults describe a fresh session.',
  switch:'Change this during play with the listed control.',
  code:'Tuned in the game source. The source lines below show where.',
  rule:'A shared rule. Check the other parts of the game that rely on it before changing it.',
  route:'Authored in the course data or route definitions for the listed parks.'
};
function showGuide(){
  return `<div class="sheetHead"><span>${icon('guide')} Reference guide</span></div>
    <h2 id="sheetTitle">Reading the dashboard</h2>
    <p>This is a read-only snapshot of the single-player web race. The values come from the game files. They do not change with your saved preferences.</p>
    <h3>Where settings live</h3>${Object.keys(kinds).map(k=>`<div class="guideitem"><span class="token ${k}">${kinds[k]}</span><p>${categoryNote[k]}</p></div>`).join('')}
    <h3>Units & notation</h3>
    <dl class="guide">
      <dt>u</dt><dd>Race distance units. One meter is 1.62 u at Joshua Tree, 1.90 u at Bryce Canyon and 1.65 u everywhere else.</dd>
      <dt>u/s</dt><dd>Speed. The speedometer multiplies by 3.6, then divides by that park’s units per meter for km/h.</dd>
      <dt>u/s²</dt><dd>Acceleration, or the change in speed per second.</dd>
      <dt>Tick</dt><dd>One physics update, 1/60 second. A per-tick percentage describes how much of a gap closes in each update.</dd>
      <dt>pp</dt><dd>Percentage points, added directly to a percentage.</dd>
      <dt>Work</dt><dd>Drift progress weighted by speed, bend and the kart’s drift rating. It can build faster or slower than the clock.</dd>
      <dt>× / →</dt><dd>Multiplier / transition between settings. A smooth transition eases in and out near the two limits.</dd>
      <dt>rad</dt><dd>Radians. Half a turn is π radians. A lane offset is negative on the left and positive on the right.</dd>
      <dt>Level</dt><dd>Friendly is 0, Rally 1 and Expert 2. Seat numbers start with the player at 0. A character’s index starts at Maple, also 0.</dd>
    </dl>
    <h3>Using the guide</h3>
    <p>Press <kbd>/</kbd> to search. Choose a chart value or list entry to inspect its rule, follow related settings and open a source excerpt. <kbd>Esc</kbd> closes the panel. Pins are kept in this tab’s memory until reload.</p>
    <p>One entry can group several related coefficients. The catalog covers racing and associated control feedback. Explore, split-screen differences, artwork and rendering settings are outside its scope.</p>
    <p class="muted">Game ${data.revision} · Source fingerprint ${data.fingerprint} · ${count} entries in ${order.length} systems</p>
    <details class="license"><summary>Lato font license ${icon('down',15)}</summary><pre>${escape(data.license)}</pre></details>`;
}
function detail(id){
  const e=entries[id], s=e.section, photo=id.match(/^kart(\d+)$/),item=itemKeys.indexOf(id);
  const thumb=photo?face(+photo[1]):item>=0?badge(item):'';
  const links=e.links.filter(x=>!(photo && axes.includes(x)));
  return `<div class="sheetHead ${tone(s)}"><a href="#${s}">${icon(s)}${sections[s].title}</a>${icon('more',13)}<span>${escape(e.group)}</span></div>
    <div class="subject">${thumb}<div><h2 id="sheetTitle">${label(id)}</h2><strong>${value(id)}</strong></div></div>
    <p class="lead">${escape(e.brief)}</p><p>${escape(e.detail)}</p>
    <div class="context">${marker(id)}<span>${categoryNote[e.kind]}</span></div>
    ${extra(id)}
    <h3>Related settings</h3><div class="links">${links.map(x=>cell(x,`<span>${label(x)}</span><b>${value(x)}</b>${icon('more',14)}`,'related')).join('')}</div>
    ${source(id)}<div class="footnote">${icon('code',15)} Race source · ${data.revision}</div>`;
}

function paintSheet(id){
  const guide=id==='guide';
  const tools=`<div class="dialogbar">
    ${previous.length?`<button data-action="previous">${icon('back',16)}Back</button>`:`<span class="readonly">${guide?'PARKBOUND':'Parameter details'}</span>`}
    ${guide?'':`<button class="savebutton" data-pin="${id}" aria-pressed="${pins.has(id)}">${icon('pinned',16)}${pins.has(id)?'Pinned':'Pin'}</button>
    <button class="bare" data-action="copy" aria-label="Copy link to this setting" title="Copy link to this setting">${icon('link',17)}</button>`}
    <button class="bare done" aria-label="Close details" data-action="close">${icon('close',18)}</button>
    </div>`;
  $('#sheetContent').innerHTML=tools+`<article>${guide?showGuide():detail(id)}</article>`;
  if(!sheet.open)sheet.showModal();
  sheet.scrollTop=0;
  sheet.querySelector('.done').focus({preventScroll:true});
}
function path(id=''){
  const p=new URLSearchParams();
  if(view==='search')p.set('q',query);
  if(selectedKind)p.set('type',selectedKind);
  if(id)p.set('param',id);
  return '#'+view+(p.size?'?'+p.toString():'');
}
function open(id, keep=true){
  if(!sheet.open){
    origin=document.activeElement;
    previous=[];
  } else if(keep && focusId && focusId!==id){
    previous.push(focusId);
  }
  focusId=id;
  if(location.hash!==path(id))history.replaceState(null,'',path(id));
  paintSheet(id);
}
function restore(){
  if(sheet.open)sheet.close();
  focusId='';
  if(!origin)return;
  if(origin.isConnected)origin.focus({preventScroll:true});
  else if(origin.dataset?.id)main.querySelector('[data-id="'+origin.dataset.id+'"]')?.focus({preventScroll:true});
  origin=null;
}
function close(){
  if(menu.open){menu.close();return}
  if(sheet.open){restore();history.replaceState(null,'',path())}
}
function navigate(){
  const [raw,params='']=location.hash.slice(1).split('?');
  const p=new URLSearchParams(params);
  query=p.get('q')||'';
  view=has(sections,raw)||['overview','pinned','all'].includes(raw)?raw:raw==='search'&&query?'search':'overview';
  selectedKind=has(kindsGroup,p.get('type'))?p.get('type'):'';
  const id=p.get('param');
  if(menu.open)menu.close();
  if(sheet.open)restore();
  input.value=query;
  render();
  window.scrollTo(0,0);
  main.focus({preventScroll:true});
  if(id==='guide'||has(entries,id))open(id);
}
let beforeSearch='#overview';
function find(){
  if(!input.value.trim()){
    if(view==='search'){
      history.replaceState(null,'',beforeSearch);
      navigate();
    }
    input.focus();
    return;
  }
  const fresh=view!=='search';
  if(fresh)beforeSearch=path();
  query=input.value.trim();
  view='search';
  selectedKind='';
  history[fresh?'pushState':'replaceState'](null,'',path());
  render();
  window.scrollTo(0,0);
}
function togglePin(id,button){
  const isPinned=pins.has(id);
  if(isPinned)pins.delete(id);else pins.add(id);
  const scroll=window.scrollY;
  const inside=sheet.open;
  if(view==='pinned')render();
  else{
    navigation();
    main.querySelectorAll('[data-pin="'+id+'"]').forEach(el=>{
      el.setAttribute('aria-pressed',String(!isPinned));
      el.title=(isPinned?'Pin ':'Unpin ')+entries[id].title;
    });
  }
  if(inside){
    button.setAttribute('aria-pressed',String(!isPinned));
    button.innerHTML=icon('pinned',16)+(isPinned?'Pin':'Pinned');
  }
  else if(!button.isConnected)main.focus({preventScroll:true});
  window.scrollTo(0,scroll);
  announce((isPinned?'Unpinned ':'Pinned ')+entries[id].title);
}
async function copyLink(button){
  try{
    await navigator.clipboard.writeText(location.href);
    button.innerHTML=icon('check',17);
    button.title='Copied';
    announce('Link copied');
    setTimeout(()=>{button.innerHTML=icon('link',17);button.title='Copy link to this setting'},1600);
  }catch{
    const el=document.createElement('input');
    el.readOnly=true;
    el.className='copylink';
    el.value=location.href;
    el.setAttribute('aria-label','Select and copy address');
    sheet.querySelector('.copylink')?.remove();
    sheet.querySelector('.dialogbar').after(el);
    el.select();
  }
}
$$('dialog').forEach(dialog=>{
  dialog.addEventListener('cancel',e=>{e.preventDefault();close()});
  dialog.addEventListener('click',event=>{
    if(event.target!==dialog)return;
    const rect=dialog.getBoundingClientRect();
    if(event.clientX<rect.left||event.clientX>rect.right||event.clientY<rect.top||event.clientY>rect.bottom)close();
  });
});
menu.addEventListener('close',()=>$('.mobile-menu').setAttribute('aria-expanded','false'));
document.addEventListener('click',event=>{
  const button=event.target.closest('button,a');
  if(!button)return;
  if(button.tagName==='A'){
    if(button.classList.contains('skip')){event.preventDefault();main.focus();return}
    if(button.hash===location.hash){event.preventDefault();if(menu.open)menu.close();window.scrollTo(0,0)}
    return;
  }
  const {action,id,pin,group}=button.dataset;
  if(id){open(id);return}
  if(pin){togglePin(pin,button);return}
  if(group!==undefined){
    selectedKind=group;
    history.replaceState(null,'',path());
    render();window.scrollTo(0,0);
    main.querySelector('[data-group="'+group+'"]')?.focus({preventScroll:true});
    return;
  }
  switch(action){
    case 'menu':
      menu.showModal();$('.mobile-menu').setAttribute('aria-expanded','true');
      menu.querySelector('[aria-current]')?.scrollIntoView({block:'nearest'});
      break;
    case 'guide':open('guide');break;
    case 'top':window.scrollTo(0,0);main.focus({preventScroll:true});break;
    case 'close':close();break;
    case 'previous':if(previous.length)open(previous.pop(),false);break;
    case 'copy':copyLink(button);break;
    case 'clear':input.value='';find();break;
  }
});
document.addEventListener('keydown',event=>{
  if(sheet.open||menu.open||event.metaKey||event.ctrlKey||event.altKey)return;
  if(event.key==='/'&&document.activeElement!==input){event.preventDefault();input.focus();input.select()}
  if(event.key==='Escape' && view==='search'){event.preventDefault();input.value='';find()}
  if(event.key==='Enter' && document.activeElement===input){
    event.preventDefault();main.querySelector('.read')?.focus();
  }
});
input.addEventListener('input',find);
input.placeholder='Search all '+count+' entries';
$('.glass').innerHTML=icon('search',18);
$('.mobile-menu').innerHTML=icon('menu',21);
$('.tools [data-action="guide"]').innerHTML=icon('guide',17)+'<span>Guide</span>';
$$('[data-action="clear"],.menuhead [data-action="close"]').forEach(el=>el.innerHTML=icon('close',17));
window.addEventListener('hashchange',navigate);
navigate();
})();

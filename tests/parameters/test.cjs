// Validate the parameter reference only. Deliberately never navigate to the game.
'use strict';
const {chromium}=require('playwright-core');
const {pathToFileURL}=require('node:url');
const assert=require('node:assert/strict');
const path=require('node:path');

const arg=process.argv[2];
if(!arg)throw Error('Supply the viewer HTML path or a localhost /parameters.html URL');
const address=arg.startsWith('http:')?new URL(arg):pathToFileURL(path.resolve(arg));
if(address.protocol!=='file:')assert(address.hostname==='127.0.0.1'&&address.pathname==='/parameters.html');
const faults=[], foreign=[];
const h=async(page,hash)=>{
  await page.evaluate(s=>{location.hash=s},hash);
  await page.waitForFunction(s=>location.hash==='#'+s,hash);
  await page.evaluate(()=>new Promise(resolve=>requestAnimationFrame(()=>requestAnimationFrame(resolve))));
};
const sign=async(page,key)=>await page.waitForSelector(key,{state:'visible'});

async function checkLayout(page,query){
  const overflow=await page.evaluate(query=>{
    let hits=[];
    if(document.documentElement.scrollWidth>innerWidth+1)hits.push('body');
    for(const el of document.querySelectorAll(query)){
      if(!el.getClientRects().length)continue;
      if(el.scrollWidth>el.clientWidth+2 && el.clientWidth>0)hits.push([el.className,el.textContent.trim().slice(0,42),el.scrollWidth-el.clientWidth]);
    }
    return hits;
  }, query);
  if(overflow.length)faults.push(['overflow at '+page.viewportSize().width,overflow.slice(0,8)]);
}
async function inspectAll(page,systemCount,count){
  await h(page,'all');
  await sign(page,'.catalog .read');
  const items=page.locator('.read');
  assert.equal(await items.count(),count);
  assert.equal(await page.locator('.listinghead').count(),systemCount);
  const problems=await page.evaluate(()=>{
    const broken=[], all=JSON.parse(document.getElementById('catalog').textContent).entries;
    for (const button of document.querySelectorAll('.read')){
      const id=button.dataset.id,e=all[id];
      button.click();
      const d=document.getElementById('sheet');
      if(!d.open||d.querySelector('h2').textContent!==e.title||d.querySelector('.subject strong').textContent!==e.value
         ||!d.innerText.includes(e.brief)||d.querySelectorAll('.sources details').length!==e.refs.length
         ||d.querySelectorAll('.related').length<1||d.querySelectorAll('.snippet').length<1
         ||d.scrollWidth>d.clientWidth+2)broken.push(id);
      d.querySelector('.done').click();
      if(d.open)throw new Error('Dialog did not close');
    }
    return broken;
  });
  assert.deepEqual(problems,[]);
  console.log('Inspected',count,'records in',systemCount,'systems');
}
async function run(){
  const browser=await chromium.launch({executablePath:process.env.CHROMIUM,headless:true,
    args:['--disable-dev-shm-usage','--disable-background-networking','--disable-gpu']});
  try{
    const context=await browser.newContext({viewport:{width:1376,height:850},serviceWorkers:'block'});
    const page=await context.newPage();
    page.setDefaultTimeout(4500);
    page.on('pageerror',e=>faults.push(e.message));
    page.on('console',m=>{if(m.type()==='error')faults.push(m.text().slice(0,200))});
    page.on('request',r=>{if(r.url().split('#')[0]!==address.href && !r.url().startsWith('data:'))foreign.push(r.url())});
    await page.goto(address.href);
    await page.evaluate(()=>document.fonts.ready);
    const [systems,count,missing]=await page.evaluate(()=>{
      const {sections,entries}=JSON.parse(document.getElementById('catalog').textContent);
      return [Object.keys(sections).length,Object.keys(entries).length,
        Object.keys(sections).filter(id=>!document.querySelector('[data-system="'+id+'"]'))];
    });
    assert.deepEqual(missing,[]);
    assert.equal(systems,20);
    assert(count>=380);
    assert.equal(await page.locator('.dashboard .panel').count(),systems);
    assert.equal(await page.locator('.courses .hit').count(),13);
    assert.equal(await page.locator('.drivers .driver.hit').count(),12);
    assert.equal(await page.locator('.weights tbody .heat').count(),30);
    assert.equal(await page.locator('.road i').count(),100);
    assert.equal(await page.locator('.road em').count(),131);
    assert.equal(await page.locator('form,canvas,video,iframe,[src^="http"]').count(),0);
    assert.deepEqual(await page.evaluate(()=>Array.from(document.images).filter(i=>!i.complete||!i.naturalWidth).map(i=>i.className)),[]);
    assert.deepEqual(await page.locator('.battery b').allTextContents(),['5.5 s','8 s','12 s']);
    assert.deepEqual(await page.locator('.pace b').allTextContents(),['69%','74%','80.3%','89%','95.7%']);
    await page.locator('.bankCells [data-id="charge1"]').click();
    await sign(page,'#sheet[open]');
    assert.equal(await page.locator('#sheetTitle').innerText(),'First cell refill');
    await page.locator('.sources summary').first().click();
    assert((await page.locator('details[open] .snippet').innerText()).includes('ROAD_SECONDS'));
    await page.locator('.savebutton').click();
    await page.locator('.links [data-id="gate"]').click();
    await page.locator('.links [data-id="aifast"]').click();
    assert.match(await page.locator('#sheetTitle').innerText(),/front pair/);
    await page.locator('.savebutton').click();
    await page.locator('[data-action="previous"]').click();
    assert.match(await page.locator('#sheetTitle').innerText(),/Throttle threshold/);
    await page.keyboard.press('Escape');
    assert(await page.locator('#sheet').isHidden());
    await page.locator('.saved').click();
    await sign(page,'.mixed');
    assert.deepEqual(await page.locator('.read').evaluateAll(nodes=>nodes.map(n=>n.dataset.id)),['charge1','aifast']);
    await page.locator('button[data-pin="aifast"]').click();
    assert.equal(await page.locator('.read').count(),1);
    await page.keyboard.press('/');
    assert(await page.locator('#query').evaluate(el=>el.matches(':focus')));
    for (const [q,key] of [['boost refill','charge1'],['expert','aiexpert'],['switch trigger','trigger'],['Joshua Tree','coursejotr'],['AURORA','aurora'],['Maple','kart0'],['5.5 s','charge1'],['gear 4','gear4'],['road_seconds','charge1'],['drift','tier1'],['steering','steerdead']]){
      await page.fill('#query',q);
      if(!(await page.locator('.read[data-id="'+key+'"]').count()))faults.push(['missing search match',q,key]);
    }
    await page.fill('#query','boost refill');
    assert.deepEqual(await page.locator('.read').evaluateAll(nodes=>nodes.slice(0,3).map(n=>n.dataset.id)),['charge1','charge2','charge3']);
    await page.fill('#query','<b>madeUp</b>');
    assert.equal(await page.locator('main .heading p b').count(),0);
    assert.equal(await page.locator('.empty').count(),1);
    await page.keyboard.press('Escape');
    await page.locator('.viewbar a[href="#all"]').click();
    await sign(page,'[data-group="game"]');
    await page.locator('[data-group="game"]').click();
    assert.equal(await page.locator('.read .token.code').count(),0);
    assert(await page.locator('.token.menu').count()>=8);
    await page.locator('.read[data-id="difficulty"]').click();
    const deep=page.url();
    assert.match(deep,/param=difficulty/);
    await page.reload();
    await sign(page,'#sheet[open]');
    assert.equal(await page.locator('#sheetTitle').innerText(),'Rival difficulty');
    assert.equal(await page.locator('.saved b').innerText(),'0');
    await page.locator('#sheet .sheetHead a').click();
    await sign(page,'h1:has-text("Race setup")');
    await page.locator('.tools [data-action="guide"]').click();
    await sign(page,'#sheet .guide');
    await page.keyboard.press('Escape');
    await inspectAll(page,systems,count);
    for(const [pageName, selector, key] of [
      ['boost','.insight [data-id="charge2"]','charge2'],
      ['pace','.levels [data-id="aifast"]','aifast'],
      ['strategy','.gateflow [data-id="ready"]','ready']]){
      await h(page,pageName);
      await page.locator(selector).first().click();
      await sign(page,'#sheet[open]');
      assert(page.url().includes('param='+key));
      await page.keyboard.press('Escape');
      assert(!page.url().includes('param='));
    }
    const checked=await page.evaluate(()=>{
      const d=JSON.parse(document.getElementById('catalog').textContent);
      return Object.keys(d.entries).filter(k=>{
        const item=d.entries[k];
        return item.refs.some(r=>!(d.excerpts[r]&&d.excerpts[r][2])) ||
          item.links.some(l=>!d.entries[l]) || !item.value || !item.brief || !item.detail;
      });
    });
    assert.deepEqual(checked,[]);

    for(const width of [1920,1440,1366,1250,1200,1081,1024,956,912,820,768,705,704,480,390,375,360,320]){
      await page.setViewportSize({width,height:width===956?1098:860});
      await h(page,'overview');
      await checkLayout(page,'.panel,.dashboard,.heading,.top,.viewbar,.tool,.key,.hit,.who,.pinlabel,.tune,th,td,#sidebar .rail a');
      await h(page,'all');
      await checkLayout(page,'.catalog,.line,.read,.read .token,.brief,.filters,.heading,.columns');
      if([1366,956,768,390,320].includes(width)){
        for(const topic of ['pace','strategy','boost']){
          await h(page,topic);
          await checkLayout(page,'.levels,.levels td,.insight,.rulebox,.rulebox .hit,.step,.gateheading');
        }
      }
    }
    await page.locator('.mobile-menu').click();
    await page.locator('#menu a[href="#course"]').click();
    await sign(page,'h1:has-text("Courses")');
    await page.locator('.read[data-id="coursejotr"]').click();
    await sign(page,'#sheet[open]');
    assert.equal(await page.locator('.parkdetail tbody tr').count(),8);
    await checkLayout(page,'#sheet,#sheet article,#sheet .subject,#sheet .context,.related');
    await page.locator('#sheet .done').click();
    await h(page,'overview?param=pool1');
    await sign(page,'#sheet[open]');
    await checkLayout(page,'#sheet,#sheet article,.distribution,.powerrow');
    await page.locator('#sheet .done').click();
    for(const id of ['pace','contact','strategy','draft','recovery','feel','surface','pickups','karts']){
      await h(page,id);
      assert((await page.locator('.catalog .read').count())>5);
    }
    await h(page,'overview');
    assert.equal(await page.locator('.dashboard img.badge').count(),14);
    assert.deepEqual(await context.cookies(),[]);
    assert.deepEqual(await page.evaluate(()=>[window.localStorage.length,window.sessionStorage.length]),[0,0]);
    assert(!faults.length,JSON.stringify(faults).slice(0,900));
    assert.deepEqual(foreign,[]);
    assert.deepEqual(faults,[]);
    console.log('OK links, pins, source excerpts, search, filters, 18 responsive widths, no external requests:',address.href);
  }finally{await browser.close()}
}
run().catch(e=>{console.error(e,JSON.stringify(faults).slice(0,2000));process.exitCode=1});

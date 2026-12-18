/* Usage: node tests/balance/test.cjs /path/to/balance.html [screens-dir]
   Also accepts the loopback URL of an existing local build. */
const assert=require('node:assert/strict')
const {chromium}=require('playwright-core')
const {mkdirSync}=require('node:fs')
const path=require('node:path')
const {pathToFileURL}=require('node:url')
const arg=process.argv[2], imageDir=process.argv[3]
const link=arg.startsWith('http://127.0.0.1:')?arg:pathToFileURL(path.resolve(arg)).href
async function test(){
 const browser=await chromium.launch({executablePath:process.env.CHROMIUM,headless:true,args:['--disable-dev-shm-usage','--disable-background-networking','--disable-gpu']})
 let errors=[]
 try{
  const page=await browser.newPage({viewport:{width:1366,height:923}})
  page.on('pageerror',err=>errors.push(err.message))
  page.on('console',msg=>{if(msg.type()==='error')errors.push(msg.text())})
  page.on('request',r=>{if(!(r.url().startsWith('data:')||r.url().split('#')[0]===link.split('#')[0]))errors.push(r.url())})
  page.setDefaultTimeout(6000)
  await page.goto(link,{waitUntil:'load'})
  const ready=async()=>{await page.waitForSelector('#plot[aria-busy=false] #needle',{state:'attached'});await page.evaluate(()=>document.fonts.ready)}
  const take=async name=>{if(!imageDir)return;mkdirSync(imageDir,{recursive:true});await page.mouse.move(0,0);await page.screenshot({path:path.join(imageDir,name+'.png'),fullPage:true})}
  const text=s=>page.locator(s).innerText()
  const tab=t=>page.click('[data-t="'+t+'"]')
  const pick=(id,v)=>page.selectOption('#'+id,''+v)
  const range=(id,v)=>page.locator('#'+id).evaluate((e,y)=>{e.value=y;e.dispatchEvent(new Event('input',{bubbles:true}))},v)
  await ready()
  await take('balance')
  // Decode every baked trace and compare to its displayed flag gap.
  const facts=await page.evaluate(async()=>{
    const keys=Object.keys(RESULTS)
    const check=async k=>{
       const r=RESULTS[k],tr=await unpack(k)
       if(r.gap!==tr.s[1].at(-1)/10||tr.s.length!==12||tr.s.some(x=>x.length!==tr.n))throw Error('Trace '+k)
       if(tr.s[0].some((v,i,a)=>i&&a[i-1]>=v))throw Error('Nonmonotone clock '+k)
       if(tr.s[3].some(v=>v<1||v>11))throw Error('Front rival '+k)
       if(tr.s[2].some(v=>v<1||v>12))throw Error('Rank '+k)
       for(const [clock,who,action] of tr.moments){
         if(!Number.isInteger(clock)||clock<0||clock>tr.end*100+1||who<0||who>11||action<1||action>9)throw Error('Event '+k)
       }
       if(r.pressure>r.close||r.pressure>r.seats[0][5])throw Error('Lead '+k)
       for(let seat=0;seat<12;seat++){
         const m=r.seats[seat],opening=k.includes('.driving.')?0:100
         if(Math.abs(opening+sum(m[8])-m[2]*100-m[9])>4)throw Error('Charge mismatch '+k)
       }
    }
    for(let i=0;i<keys.length;i+=8)await Promise.all(keys.slice(i,i+8).map(check))
    return {runs:keys.length,seeds:META.seeds,parks:Object.keys(parks),scenarios:META.scenarios,styles:META.styles}
  })
  console.log(facts)
  assert.equal(facts.parks.length,13)
  const nStyles=facts.styles.length
  assert.equal(facts.runs,13*((facts.scenarios.length-2)*nStyles*facts.seeds.length+2*nStyles-1))
  if(facts.seeds.length===4&&facts.styles.includes('lift')){
    const summary=await page.evaluate(()=>['stock','pace98'].map(k=>measures(META.parks.flatMap(p=>allRuns(k,p.code)))))
    assert.deepEqual(summary.map(s=>[s.wins,s.n,Math.round(s.close*1000)]),[[48,52,91],[40,52,249]])
  }
  await page.click('#help')
  assert(await page.locator('dialog').isVisible())
  await page.keyboard.press('Escape')
  await page.click('#styles summary')
  assert.equal(await page.locator('[data-style]').count(),facts.styles.length)
  assert.match(await text('#styles'),/Boost, no drift/)
  await page.click('#changes summary')
  await page.click('#parkList summary')
  await take('comparisons')
  await page.click('[data-exp=gate]')
  await ready()
  await page.click('#focus [data-id=stock]')
  assert.equal(await text('#gap0'),'+334 m')
  assert.equal(await text('#gap1'),'+206 m')
  await page.click('#next')
  assert.match(await text('#live'),/Boost/)
  assert.match(await text('#live'),/Pip/)
  assert.match(await text('#onTrack'),/Pip · Boost · 0:03\.93/i)
  await page.click('#ledger summary')
  await page.waitForSelector('#eventRows .logRow')
  await pick('actionType','1')
  assert(await page.locator('#eventRows button').count()>0)
  assert.equal(await page.locator('#eventRows button[aria-pressed=true]').count(),1)
  await take('pass')
  await pick('whoActed','player');await pick('actionType','items')
  assert.equal(await page.locator('#eventRows button').count(),27)
  await page.locator('#eventRows button').first().click()
  assert.match(await text('#onTrack'),/Maple.+0:07\.42/i)
  await page.click('#focus [data-id=test]')
  assert.match(await text('#logName'),/Earlier road charge/)
  await page.click('#focus [data-id=stock]')
  await pick('whoActed','ai');await pick('actionType','2')
  await page.locator('#eventRows button').first().click()
  assert.match(await text('#onTrack'),/Drift kick/i)
  await page.click('#ledger summary')
  await page.click('#play')
  await page.waitForTimeout(350)
  await page.click('#play')
  await page.click('#seeAI')
  assert.equal(await text('#profile h2'),'Pip')
  assert.equal(await text('#variant option:checked'),'Current Rally')
  assert.equal(await text('#chosenRun [aria-pressed=true]'),'Run 1')
  await page.click('#chosenRun [data-id=all]')
  await page.click('#ask summary')
  assert.match(await text('#ask summary'),/Pip/)
  assert.equal(await text('#answer'),'Wait for the timer')
  await range('supply',3)
  assert.equal(await text('#answer'),'Spend one cell')
  await range('ahead',5)
  assert.equal(await text('#answer'),'Make room first')
  await page.click('#intent [data-id=pass]')
  assert.equal(await text('#answer'),'Spend one cell')
  await range('bend',80)
  assert.equal(await text('#answer'),'Wait for the exit')
  await range('supply',.5)
  assert.equal(await text('#answer'),'Save up a charge')
  await page.click('#resetThink')
  assert.equal(await text('#answer'),'Wait for the timer')
  await take('rivals')
  for(let i=1;i<=11;i++){
    await page.click('[data-seat="'+i+'"]')
    assert.equal(await text('#profile h2'),await text('[data-seat="'+i+'"] b'))
    assert.equal(await page.locator('.fuelRows>div').count(),8)
  }
  for(const k of facts.scenarios){
    await pick('variant',k)
    assert.equal(await page.locator('.driverRow[aria-pressed]').count(),11)
    assert.equal(await page.locator('#ask').isVisible(),k!=='driving')
    if(k==='pace98'){
      await page.click('[data-seat="5"]')
      assert(!/100\.8%/.test(await text('#profile')))
    }
  }
  await tab('gap');await ready()
  for(const p of facts.parks){await pick('course',p);await ready()}
  for(const s of [...facts.styles].reverse()){
    await pick('driving',s)
    for(const k of facts.scenarios.filter(x=>x!=='stock')){
      await pick('variant',k);await ready()
      assert((await text('#gap1')).endsWith(' m'))
      assert.equal(await page.locator('#plot path.curve').count(),2)
      assert.equal(await page.locator('#plot path[d*=NaN]').count(),0)
      await page.click('#focus [data-id=test]')
      if(k==='driving')assert(await page.locator('#next').isDisabled())
    }
  }
  await pick('course','JOTR');await pick('variant','pace98')
  for(const s of facts.seeds){await pick('trial',s);await ready()}
  await pick('trial',2026);await ready()
  assert.equal(await text('#gap1'),'+74 m')
  if(facts.styles.includes('lift')){
    await page.click('#styles summary')
    await page.click('[data-style=lift]');await ready()
    assert.equal(await page.inputValue('#driving'),'lift')
    await page.click('#parkList summary')
    await page.click('[data-park=BRCA]');await ready()
    assert.equal(await page.inputValue('#course'),'BRCA')
    await page.reload();await ready()
    assert.equal(await page.inputValue('#course'),'BRCA')
    assert.equal(await page.inputValue('#driving'),'lift')
    await pick('course','JOTR');await pick('driving','casual');await ready()
  }
  await tab('boost')
  assert.equal(await text('.big'),'5.50 s')
  await page.click('#dash');assert.equal(await text('.big'),'No charge')
  await range('gate',90);assert.equal(await text('.big'),'5.50 s')
  await page.click('[data-id=draft]');assert.equal(await text('.big'),'2.25 s')
  await page.click('[data-id=chase]');await range('behind',126)
  assert.equal(await text('.big'),'2.68 s')
  await range('duration',2.2);await range('first',7)
  await page.click('#restore');assert.equal(await text('.big'),'5.50 s')
  await range('turn',94);await range('hold',2.5)
  assert.match(await text('#release'),/2\.55/)
  await range('turn',10);assert.match(await text('#release'),/None/)
  await range('turn',75);await range('hold',1.25);await pick('drifter',7)
  await page.click('.more summary');await take('boost')
  await tab('items')
  await range('rank',1);assert.equal(await text('#chance0'),'54%')
  assert.equal(await text('#chance5'),'0%')
  await range('rank',12);await range('gap6',90);assert.equal(await text('#chance5'),'68.5%')
  await page.click('#moreItems summary');await page.check('#dry')
  assert.equal(await text('#chance5'),'100%')
  await page.check('#lock');assert.equal(await text('#chance5'),'0%')
  await pick('last',1);await page.check('#repeat');assert.equal(await text('#chance1'),'0%')
  await range('bank',3);await range('since',16)
  await page.click('#fresh');await take('items')
  await tab('kart')
  await page.click('#engine [data-id="1"]');assert.equal(await text('#km0'),'127.9 km/h')
  await range('second',320);assert.match(await text('#travel0'),/\+13\.3 m/)
  await page.click('#engine [data-id="2"]');assert.equal(await text('#km0'),'72.9 km/h')
  await range('second',320);assert.match(await text('#travel0'),/−21\.9 m/)
  for(let n=0;n<12;n++){
    await pick('pick',n);await range('second',180)
    assert.equal(await text('#gear0'),'Gear 5')
  }
  await pick('pick',0);await pick('match',5);await range('second',220)
  await take('kart')
  for(const width of [320,390,550,690,875,880,965,1090,1366]){
    await page.setViewportSize({width,height:855})
    for(const t of ['ai','boost','items','kart','gap']){
      await tab(t)
      if(t==='gap')await ready()
      await page.evaluate(()=>document.querySelectorAll("main details").forEach(d=>d.open=true))
      await page.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))))
      const fail=await page.evaluate(()=>[...document.querySelectorAll('body,header,.wrap,main *')].filter(e=>e.clientWidth&&!e.matches('input,select,.sr,svg *')&&e.scrollWidth>e.clientWidth+4).map(e=>[e.tagName,e.id,e.className,e.scrollWidth-e.clientWidth]))
      if(fail.length)errors.push([t,width,fail])
      if(width===390)await take('phone-'+t)
    }
  }
  assert.deepEqual(errors,[])
  console.log('All balance viewer checks passed.')
 }finally{await browser.close()}
}
test().catch(e=>{console.error(e);process.exitCode=1})

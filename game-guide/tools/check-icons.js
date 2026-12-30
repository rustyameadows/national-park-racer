// Run with Playwright CLI run-code. Clipboard and CSV stay inside this test tab.
async page=>{
  const base=new URL(page.url()).origin+'/interface/icons/';
  const errors=[],check=(ok,message)=>{if(!ok)throw Error(message+' at '+page.url())};
  page.setDefaultTimeout(9000);
  page.on('pageerror',e=>errors.push(e.message));
  page.on('response',r=>{if(r.status()>=400)errors.push(r.status()+' '+r.url())});
  await page.addInitScript(()=>{
    Object.defineProperty(navigator,'clipboard',{configurable:true,value:{writeText:async t=>{window.copied=t}}});
    const save=URL.createObjectURL.bind(URL),click=HTMLAnchorElement.prototype.click;
    URL.createObjectURL=blob=>{
      if(blob.type.startsWith('text/csv'))window.sheet=blob.text();
      return save(blob);
    };
    HTMLAnchorElement.prototype.click=function(){
      if(this.download){window.saved=this.download;return}
      return click.call(this);
    };
  });
  const count=()=>page.locator('.sample:visible').count();
  const fit=async(w,h)=>{
    await page.setViewportSize({width:w,height:h});
    await page.evaluate(()=>document.fonts.ready);
    check(await page.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1&&
      [...document.querySelectorAll('dialog[open],.sample:not([hidden])')].every(el=>el.scrollWidth<=el.clientWidth+1)),'Overflow at '+w);
  };
  await page.goto(base);
  const total=await count();
  const inventory=await page.evaluate(async()=>{
    const samples=[...document.querySelectorAll('.sample')];
    const links=samples.map(el=>el.querySelector('template').content.querySelector('a.real-use')?.href).filter(Boolean);
    const sheets=await Promise.all([...document.querySelectorAll('svg defs image')].map(async el=>{
      const image=new Image();image.src=el.getAttribute('href');await image.decode();return image.naturalWidth;
    }));
    return {sheets,crops:links.length,pins:links.filter(x=>x.includes('#pin=')).length,
      unique:new Set(samples.map(el=>el.dataset.key)).size,
      missing:samples.filter(el=>el.dataset.status).map(el=>el.dataset.key),
      blank:samples.filter(el=>!el.querySelector('.glyph>*')||
        (el.querySelector('use')&&!document.getElementById(el.querySelector('use').getAttribute('href').slice(1)))).map(el=>el.dataset.key)};
  });
  check(inventory.unique===total&&!inventory.blank.length&&inventory.sheets.every(n=>n>0),'Icon sheet '+JSON.stringify(inventory));
  for(const w of [320,390,480,768,1024,1440,3840])await fit(w,800);
  await page.evaluate(()=>{
    document.documentElement.dir='rtl';
    document.documentElement.style.fontSize='200%';
    document.querySelector('.sample-name').textContent='Fahrerassistenzfunktionen';
  });
  await fit(390,760);await fit(1280,900);
  await page.reload();
  const download=async n=>{
    await page.click('#csv');
    const csv=await page.evaluate(async()=>({text:await window.sheet,file:window.saved}));
    check(csv.file==='parkbound-icons.csv'&&csv.text.trim().split('\r\n').length===n+1&&csv.text.includes('https://github.com/'),'Designer CSV');
    return csv.text;
  };
  await download(total);
  await page.selectOption('#groups','park-signs');
  const signs=await count();
  check(signs>0&&(await download(signs)).includes('park.hammer'),'Park signs');
  await page.selectOption('#kinds','system');
  check(!await count()&&await page.isVisible('#empty')&&await page.isDisabled('#csv'),'Empty intersection');
  await page.click('#reset');
  await page.selectOption('#kinds','system');
  const symbols=await count();
  check(symbols>0&&symbols<total,'System filter');
  await page.evaluate(()=>window.scrollTo(0,document.body.scrollHeight));
  await page.fill('#lookup','flag.checkered.2.crossed');
  check(await count()===1&&await page.locator('.sample:visible').evaluate(el=>el.getBoundingClientRect().top>0),'Search from bottom');
  await page.locator('.sample:visible a').click();
  await page.waitForSelector('dialog[open]');
  check(await page.isDisabled('#next'),'One match');
  await page.click('#copy');
  check(await page.evaluate(()=>window.copied===location.href),'Copied URL');
  await page.reload();
  await page.waitForSelector('dialog[open]');
  const screen=await page.getAttribute('.real-use','href');
  await page.keyboard.press('ArrowRight');
  check(page.url()!==base+'#icon-flag.checkered.2.crossed','Next');
  await page.keyboard.press('ArrowLeft');
  check(page.url()===base+'#icon-flag.checkered.2.crossed','Previous');
  await page.keyboard.press('Escape');
  check(!await page.isVisible('dialog')&&page.url()===base,'Dismiss');
  await page.goto(new URL(screen,base).href);
  check(await page.evaluate(()=>document.body.textContent.includes('Marked at')),'Pinned screen');
  for(const key of ['park.hammer','face_0.webp','crown.fill','item.mystery','lantern.fill']){
    await page.goto(base+'#icon-'+key);
    await page.waitForSelector('dialog[open]');
    await fit(320,680);await fit(1440,870);
    if(key==='park.hammer'){
      await page.click('dialog summary');
      check(await page.isVisible('dialog details[open] a'),'Passport link');
    }
  }
  check(!errors.length,errors.slice(0,4).join(', '));
  return {total,symbols,signs,...inventory};
}
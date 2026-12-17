const {chromium}=require("playwright-core")
const options={headless:true,executablePath:process.env.CHROMIUM,args:['--no-first-run','--ignore-gpu-blocklist','--enable-unsafe-swiftshader','--use-gl=angle','--use-angle=gl','--disable-dev-shm-usage']};
module.exports=options;
if(require.main===module)(async()=>{const b=await chromium.launch(options);try{const p=await b.newPage();console.log(await p.evaluate(()=>{let c=document.createElement('canvas'),g=c.getContext('webgl2');return g&&g.getParameter(g.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL)}));}finally{await b.close()}})()

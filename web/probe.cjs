const {chromium}=require("playwright-core")
const options={headless:true,executablePath:process.env.CHROMIUM,args:['--no-first-run','--ignore-gpu-blocklist','--enable-unsafe-swiftshader','--use-gl=angle','--use-angle=gl','--disable-dev-shm-usage']};
// Opt in for tests on Linux hosts where headless Chromium requires Vulkan.
// No browser preferences or command line flags ship in the web game.
if(process.env.PARKBOUND_TEST_GPU==='1'){
 options.args.push('--enable-unsafe-webgpu','--enable-features=Vulkan');
}
module.exports=options;
if(require.main===module)(async()=>{const b=await chromium.launch(options);try{const p=await b.newPage();console.log(await p.evaluate(()=>{let c=document.createElement('canvas'),g=c.getContext('webgl2');return g&&g.getParameter(g.getExtension('WEBGL_debug_renderer_info').UNMASKED_RENDERER_WEBGL)}));}finally{await b.close()}})()

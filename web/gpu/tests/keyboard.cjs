// Keep the automated, keyboard-only drive independent of any controllers
// being used in another window. The real browser and game are untouched.
module.exports=page=>page.addInitScript(()=>{
 Object.defineProperty(navigator,'getGamepads',{value:()=>[]});
});

// Standard virtual controller for browser tests. No real device input.
function simulate(boot){
 const joy={connected:true,id:'Virtual gamepad (STANDARD GAMEPAD Vendor: 045e Product: 028e)',index:0,mapping:'standard',axes:[0,0,0,0],buttons:Array.from({length:17},()=>({value:0,pressed:false,touched:false}))};
 window.pad=(arr=[],buttons={})=>{joy.axes=[0,0,0,0].map((_,i)=>arr[i]||0);joy.buttons=joy.buttons.map((_,i)=>({value:buttons[i]||0,pressed:buttons[i]>.5,touched:buttons[i]>0}));};
 Object.defineProperty(navigator,'getGamepads',{value:()=>{joy.timestamp=performance.now();return joy.connected?[joy,null,null,null]:[null,null,null,null]}});
 window.plug=(value)=>{joy.connected=value;let e=new Event('gamepad'+(value?'connected':'disconnected'));Object.defineProperty(e,'gamepad',{value:joy});window.dispatchEvent(e)};
 joy.connected=!!boot;
}
module.exports={simulate};

// node web/input-order.cjs. Real normalizer in a tiny browser fixture. No
// controller, engine, graphics drivers, network or external modules needed.
const assert=require('node:assert/strict'),fs=require('node:fs'),vm=require('node:vm');
const {simulate}=require('./inputs.cjs');
const hub={id:'Game Controller Hub (Vendor: 0000 Product: 0000)',mapping:'',buttons:11,rest:Array(8).fill(0)};
const cases=[
 [hub,[0,1,2,3],'switch2'],
 [{id:'Nintendo Switch Pro Controller'},[1,0,3,2],'switch'],
 [{id:'Nintendo Switch 2 Pro Controller'},[1,0,3,2],'switch2'],
 [{id:'8BitDo SN30 Pro'},[1,0,3,2],'bitdo'],
 [{id:'Xbox Wireless Controller'},[0,1,2,3],'xbox'],
 [{id:'Wireless Controller (STANDARD GAMEPAD Vendor: 054c Product: 09cc)'},[0,1,2,3],'ps4'],
 [{id:'DualSense Wireless Controller'},[0,1,2,3],'ps5'],
 [{id:'Generic USB gamepad'},[0,1,2,3],'generic']
];
function start(config,store){
 const world={performance,location:{hostname:'localhost'},document:{hidden:false,addEventListener(){}},navigator:{},unfocused:false,
  addEventListener(){},$:()=>({open:false}),pref:(k,d)=>store.get(k)??d,save:(k,v)=>store.set(k,v)};
 world.window=world;
 const scripts=['gamepad','legend'].map(n=>fs.readFileSync(__dirname+'/ui/'+n+'.js','utf8')).join('\n');
 vm.runInNewContext('('+simulate.toString()+')('+JSON.stringify(config)+');\n'+scripts+'\nObject.assign(window,{Pads,Legend})',world);
 world.read=()=>world.Pads.poll()[0];
 world.read();
 return world;
}
let count=0;
for(const [profile,raw,kind] of cases){
 const store=new Map();
 let page=start(profile,store);
 const orders=['auto',...Object.keys(page.Pads.styles)];
 for(const style of orders){
  page.Pads.update(page.read(),{style});
  // The on-disk override and a freshly loaded tab have the same result.
  page=start(profile,store);
  const pad=page.read();
  if(style==='auto')assert.equal(pad.family,kind);
  for(const [action,slot] of raw.entries()){
   page.pad([],{[slot]:1});
   const signal=page.read(),game=page.parkGamepads()[0];
   const expected=Array.from({length:16},(_,j)=>action===j);
   for(const current of [signal,game]){
    assert.deepEqual(Array.from(current.buttons.slice(0,16),b=>b.pressed),expected,kind+' '+style+' '+action);
    assert.ok(current.physical[current.map[action]].pressed,'diagram disagrees with controls');
   }
   if(['switch','switch2','xbox','bitdo'].includes(signal.family))
    assert.equal(page.Legend.text(signal,action),'ABXY'[action]);
   page.pad();page.read();count++;
  }
 }
 // The artwork selector must keep an intentional remap too.
 page.Pads.exchange(page.read(),0,3);page.Pads.update(page.read(),{style:'switch2'});
 page=start(profile,store);page.pad([],{[raw[3]]:1});
 assert.equal(page.parkGamepads()[0].buttons[0].pressed,true);
 page.Pads.reset(page.read());
 assert.equal(page.parkGamepads()[0].buttons[0].pressed,false);
}
// A saved positional override from the old setup must not double-swap a Hub.
const old=start(hub,new Map([['layout2.hub.raw-11-8',JSON.stringify({style:'switch',letters:'switch'})]]));
old.pad([],{0:1});assert.ok(old.parkGamepads()[0].buttons[0].pressed);
console.log('PASS',count,'face button checks, intentional swaps, reloads, restore defaults and Hub upgrade');

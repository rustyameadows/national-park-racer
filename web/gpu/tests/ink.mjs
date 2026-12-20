import assert from 'node:assert/strict';
import {Journey} from '../runtime/journey.js';
const ink=new Journey();
function view(x,z,scale=1){
 const moves=[],lines=[];
 const noop=()=>{};
 const mock={save:noop,restore:noop,beginPath:noop,stroke:noop,fill:noop,arc:noop,
  moveTo:(u,v)=>moves.push([u,v]),lineTo:(u,v)=>lines.push([u,v])};
 ink.paint(mock,x,z,400,300,scale);
 return {moves,lines};
}
for(let i=0;i<80001;i++)ink.add(2*i,0,1);
ink.add(6,2,2);
ink.add(8,2,2);
ink.add(-501,7,3);
ink.add(-503,9,3);
assert.equal(ink.legs,3);
assert.equal(ink.count,80005);
assert.equal(ink.metres,160002+Math.sqrt(8));
const {moves,lines}=view(0,0);
assert.deepEqual(moves,[[200,150],[206,152]]);
assert.deepEqual(lines.at(-1),[208,152]);
assert(lines.length<165,'minimap touched offscreen points');
assert.equal(view(44000,4444).moves.length,0);
const overview=view(0,0,.001);
assert(overview.lines.length<700,'lost scale-dependent thinning');
assert(overview.lines.length>=630,'dropped legs at low zoom');
console.log('Journey retains 160 km, separates three legs and culls offscreen');

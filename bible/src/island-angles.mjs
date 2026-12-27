// Ordered like measurements/island-views.json. One frame and one full-frame
// stability measurement per camera in Tests/IslandTime4K.sh.
import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
const source=readFileSync(new URL('../measurements/island-views.json',import.meta.url));
export const cameraHash=createHash('sha256').update(source).digest('hex');
const views=JSON.parse(source);
const shots={
  AKAK:[['stream','Fern stream'],['forest','Ginger bend'],['framing','ʻAkaka upper bend'],
    ['pool','Kolekole pool'],['under','Kahūnā outflow'],['rapids','Kolekole rapids']],
  HILO:[['landing','Mokuʻola landing'],['tower','Mokuʻola tower'],['lantern','Stone lanterns'],
    ['lawn','Waihonu Pond'],['bay','Mauna Loa from Hilo Bay'],['arch','Waihonu arch']],
  HAVO:[['vents','Western vents'],['drive','Crater Rim Drive'],['cone','Puʻupuaʻi'],
    ['summit','Halemaʻumaʻu from the east']],
  COCR:[['lookout','Kealakomo'],['inland','Coast road'],['deck','Kealakomo deck'],
    ['pali','Hōlei Pali'],['flows','Lava fields'],['switchback','Hōlei Pali turns']]
};
assert.deepEqual(Object.keys(views),Object.keys(shots));
export const angles=Object.entries(shots).flatMap(([code,list])=>{
  assert.equal(views[code].length,list.length);
  return list.map(([slug,name],i)=>{
    const pose=views[code][i];
    assert(pose.length===7&&pose.every(Number.isFinite));
    const n=String(i).padStart(2,'0');
    return {code,name,pose,frame:code.toLowerCase()+'-'+slug,key:code+'-'+n,file:code+'/'+n+'-View'};
  });
});

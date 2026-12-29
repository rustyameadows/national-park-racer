// The earliest trips predate the fieldbook's common map format.
import {read} from './game.mjs';
import {localSheets} from './local-sheets.mjs';
import {courseOrigin,terrain} from './route-maps.mjs';

const grids=JSON.parse(read('geography/fieldwork/blue-ridge/terrain/grids.json')).grids;
const hills={SHEN:'ridge',ABBT:'abbott',LINN:'linn',GRSM:'creek'};
export const mapRegister='game-guide/measurements/course-layers.json';
export function courseMap(t,native){
  const blue=t.id==='blue-ridge-run';
  const reliefFor=({race})=>{
    if(blue){
      const hill=hills[race];
      return {src:'/field/terrain/'+hill+'.webp',bounds:grids[hill].bounds};
    }
    const {left,top,step,width,height,file}=terrain(race,{relief:true});
    const [e,n]=courseOrigin(race);
    return {src:'/references/'+file,bounds:[e+left,n-top-step*height,e+left+step*width,n-top]};
  };
  return localSheets(t,native,{prefix:blue?'ridge':'mojave',origin:s=>courseOrigin(s.race),
    registration:mapRegister,reliefFor,credit:relief=>relief?
      (blue?'USGS 3DEP relief':'Shaded relief from the game’s terrain · 1 m at Hidden Valley and 8 m elsewhere'):
      'USDA NAIP via USGS The National Map'});
}

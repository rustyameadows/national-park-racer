import {read,route,ridge,islands,texas,canyonRaces,californiaRaces} from './game.mjs';
import assert from 'node:assert/strict';

// East and south in metres from each game's local origin. All backdrops
// are north-up. Keep the original grid spacing and pixel edge registration.
export const bendNames={BOQU:'boquillas',CHIS:'chisos',ROSS:'ross',ELEN:'santa'};
const windows=JSON.parse(read('geography/fieldwork/big-bend/imagery/register.json')).sheets;
export const bendLayers=JSON.parse(read('geography/fieldwork/big-bend/maps/layers.json'));
export const bendCredit='USDA FSA · NAIP · October 2024';
// A river sheet ends at the edge of the US photo survey. Substitute
// only its registered display copy, on precisely the same pixel grid.
export const bendPhotos=Object.fromEntries(Object.entries(windows).map(([key,raw])=>{
  const edge=bendLayers['edge-'+key];
  if(!edge)return [key,{...raw,folder:'imagery',credit:bendCredit}];
  for(const field of ['bounds','shape','pitch'])assert.deepEqual(edge[field],raw[field],key);
  assert.equal(edge.terrain_pixels,raw.shape[0]*raw.shape[1]-raw.valid);
  return [key,{...edge,folder:'maps',credit:bendCredit+' · Gray shows USGS relief.'}];
}));
// The BONI Explore map and SUCR timing trace have different origins.
const field='geography/fieldwork/grand-canyon-country/';
export const canyonWindows=JSON.parse(read(field+'imagery/register.json')).sheets;
export const canyonLayers=JSON.parse(read(field+'maps/layers.json'));
export const canyonCredit='USDA FSA · NAIP · Arizona, 2025';
const coast='geography/fieldwork/california-dreamin/';
export const pacificWindows=JSON.parse(read(coast+'imagery/register.json')).sheets;
export const pacificLayers=JSON.parse(read(coast+'maps/layers.json'));
export const pacificCredit='USDA FSA · NAIP · California, 2024';
export const pacificSheets={
  BALD:['red','hills','creek','grove'],
  MEND:['men','outer','river','bluffs'],
  PSUR:['sur','north','south','light','river','turn','bridge'],
  LEOC:['leo','canyon','west','valley','sequit']
};
export function terrain(code){
  if(californiaRaces[code]){
    const name=({REDW:'red-grove',MEND:'men-bluffs',PSUR:'sur-highway',LEOC:'leo-canyon'})[code];
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file}=pacificLayers[name]??pacificWindows[name];
    // Never register the older racing circuit against the BALD drive origin.
    const [e,n]=code==='REDW'?JSON.parse(read('atlas/REDW/profile.dat')).origin:californiaRaces[code].utm;
    assert(Math.abs(width*step-east+west)<.01 && Math.abs(height*step-north+south)<.01);
    return {file,folder:pacificLayers[name]?'coast/maps':'coast/imagery',aerial:true,step,width,height,
      left:west-e,top:n-north,credit:code==='PSUR'?pacificCredit+' · Aerial images from two flights meet over the ocean':pacificCredit};
  }
  if(canyonRaces[code]){
    const name=({WACA:'pine',SUCR:'bonito',WUPA:'doney-drive',GRCA:'grapevine'})[code];
    const sheet=canyonLayers[name]??canyonWindows[name];
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file}=sheet;
    const [e,n]=code==='SUCR'?JSON.parse(read('atlas/SUCR/profile.dat')).origin:canyonRaces[code].utm;
    assert(Math.abs(width*step-east+west)<.01 && Math.abs(height*step-north+south)<.01);
    return {file,folder:canyonLayers[name]?'canyon/maps':'canyon/imagery',aerial:true,step,width,height,
      left:west-e,top:n-north,credit:canyonCredit};
  }
  if(texas[code]){
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file,folder,credit}=bendPhotos[bendNames[code]];
    const [e,n]=texas[code].utm;
    assert.equal(width*step,east-west);
    assert.equal(height*step,north-south);
    return {file,folder:'bend/'+folder,aerial:true,step,width,height,
      left:west-e,top:n-north,credit};
  }
  if(islands[code]){
    const {bounds:[west,south,east,north],credit,date}=JSON.parse(read('geography/fieldwork/island-time/maps/sheets.json'))[code];
    const [e,n]=islands[code].utm;
    return {file:code+'-color.webp',folder:'island/maps',aerial:true,step:1,
      left:west-e,top:n-north,width:east-west,height:north-south,
      credit:'Sentinel-2 · '+date.replace(/(....)(..)(..)/,'$1-$2-$3')+' · '+credit};
  }
  if(ridge[code]){
    const name={SHEN:'skyline',ABBT:'abbott-plan',LINN:'linn-route'}[code];
    const {bounds}=JSON.parse(read('geography/fieldwork/blue-ridge/data/rasters.json')).aerial[name];
    const [e,n]=ridge[code].utm;
    return {file:name+'.jpg',folder:'field/orthos',aerial:true,step:1,
      left:bounds[0]-e,top:n-bounds[3],width:bounds[2]-bounds[0],height:bounds[3]-bounds[1]};
  }
  if(code==='JOTR')return {file:'valley.jpg',left:-275,top:-240,width:1600,height:1200,step:.4,aerial:true};
  if(code==='BRCA')return {file:'brca.webp',left:-500,top:-600,width:1300,height:1500,step:1};
  if(['AMBO','KELS','ARTD'].includes(code)){
    const {samples}=route(code);
    const x=samples.map(s=>s.x),z=samples.map(s=>s.z);
    const pad=code==='ARTD'?2304:1200,step=8;
    const left=Math.floor((Math.min(...x)-pad)/step)*step;
    const top=Math.floor((Math.min(...z)-pad)/step)*step;
    return {file:code.toLowerCase()+'.webp',left:left-step/2,top:top-step/2,step,
      width:Math.ceil((Math.max(...x)+pad-left)/step),height:Math.ceil((Math.max(...z)+pad-top)/step)};
  }
  const {rgb,dem}=JSON.parse(read('geography/tour/terrain/'+code+'/info.json'));
  const {width,height,resolution:step,xmin,ymax}=rgb;
  assert.equal(rgb.attribution,'USDA NAIP imagery via USGS The National Map');
  return {file:code.toLowerCase()+'.webp',width,height,step,aerial:true,
    left:xmin-(dem.xmin+dem.xmax)/2,top:(dem.ymin+dem.ymax)/2-ymax};
}

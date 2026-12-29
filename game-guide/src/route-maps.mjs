import {read,route,ridge,islands,texas,canyonRaces,californiaRaces,staircaseRaces,sierra,passage,mesa} from './game.mjs';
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
const county='geography/fieldwork/canyon-country/';
export const mesaWindows=JSON.parse(read(county+'imagery/register.json')).sheets;
export const mesaLayers=JSON.parse(read(county+'maps/layers.json'));
export const mesaCredit='USDA FSA · NAIP · Utah, July 2024';
// The guides share the full map. Load the finer windows only where the selected district goes.
export const mesaSheets={
  GOOS:['bends','south','san-juan','camp','rim'],
  VALL:['desert','gods','cedar','seven','castle','wash','ship','west','hairpins'],
  MOKI:['plateau','muley','gods','cedar','panorama','incline','hairpins'],
  NABR:['plateau','white','approach','bridges','center','entrance','sipapu','kachina','owachomo']
};
const stair='geography/fieldwork/grand-staircase/';
export const stairWindows=JSON.parse(read(stair+'imagery/register.json')).sheets;
export const stairLayers=JSON.parse(read(stair+'maps/layers.json'));
export const stairCredit='USDA FSA · NAIP · Utah, 2024';
export const stairSheets={
  AMPH:['bry','amphitheater','inspiration','point','sunset'],
  HOGB:['ctr','ridge','river','boulder','falls','calf','creek','hogback'],
  LCYN:['ctr','long','deer','entry','gulch','wash','bend','wall','camp'],
  BURR:['ctr','fold','post','muley','strike','floor','drop','turns']
};
export const bryceRelief={file:'brca.webp',left:-500,top:-600,width:1300,height:1500,step:1};
export const sierraSheets={
  SEQU:["seq-forest","seq-wolverton","seq-generals","seq-four","seq-sherman","seq-sherman-south","seq-museum","seq-log","seq-crescent","seq-moro","seq-bends","seq-grade","seq-ledge","seq-foot","seq-reach","seq-hill"],
  KICA:["kin-valley","kin-cedar","kin-entry","kin-camp","kin-bridge","kin-river","kin-falls","kin-meadow","kin-end"],
  YOSE:["val-floor","val-merced","val-oak","val-fork","val-rock","val-view","val-bridge","val-cooks","val-junction"],
  TIOG:["tio-crest","tio-dana","tio-cathedral","tio-west","tio-pothole","tio-bridge","tio-camp","tio-dome","tio-lyell","tio-fork","tio-mono","tio-bend","tio-rise","tio-gate","tio-basin","tio-walk"]
};
export const sierraCredit='USDA FSA · NAIP · California 2024';
export const sierraLayers=JSON.parse(read('geography/fieldwork/high-sierra/maps/layers.json'));
export const sierraWindows=JSON.parse(read('geography/fieldwork/high-sierra/imagery/register.json')).sheets;
export const sierraOrigin=code=>code==='YOSE'?[271680,4180720,1208]:sierra[code].utm;
export const passageSheets={"DIAB":["dia-basin","dia-gorge","dia-dam","dia-arm","dia-dual"],"DECP":["pas-sound","pas-north","pas-lake","pas-bridges","pas-beach"],"EBEY":["pra-reserve","pra-bluff","pra-landing","pra-engle","pra-wayside","pra-barns","pra-ferry"],"OLYM":["hoh-mosses"]};
export const passageCredit='USDA FSA · NAIP · Washington 2023. Grey marks offshore gaps';
export const passageLayers=JSON.parse(read('geography/fieldwork/pacific-passage/maps/layers.json'));
export const passageWindows=JSON.parse(read('geography/fieldwork/pacific-passage/imagery/register.json')).sheets;
export const passageOrigin=code=>code==='OLYM'?[430240,5301520,189]:passage[code].utm;

export const courseLayers=JSON.parse(read('game-guide/measurements/course-layers.json'));
export const courseOrigin=code=>ridge[code]?.utm??(['JOTR','AMBO','KELS','ARTD'].includes(code)
  ?JSON.parse(read('web/gpu/bundles/'+code+'-region.json')).utm
  :JSON.parse(read('atlas/'+code+'/profile.dat')).origin);
export function terrain(code,{itinerary=false,relief=false}={}){
  const sheet=courseLayers[code.toLowerCase()];
  // On the Parkway the tighter, metre-resolution originals fit the race
  // profile. A square on the itinerary needs the wider registered window.
  if(sheet&&!relief&&(itinerary||!ridge[code])){
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file,folder,source}=sheet;
    const [e,n]=courseOrigin(code);
    assert(Math.abs(width*step-east+west)<.01 && Math.abs(height*step-north+south)<.01);
    return {file,folder,aerial:true,step,width,height,left:west-e,top:n-north,credit:source.credit};
  }
  if(sierraSheets[code]){
    // The 9 km north–south span of the valley photo is too short
    // for a square around the 9.7 km east–west course.
    // The entire Cook's Meadow circuit fits on the 60 cm sheet.
    const key=code==='YOSE'?'val-cooks':itinerary&&code==='KICA'?'kin-cedar':sierraSheets[code][0];
    const layer=sierraLayers[key]??sierraWindows[key];
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file}=layer;
    const [e,n]=sierraOrigin(code);
    assert(Math.abs(width*step-east+west)<.01 && Math.abs(height*step-north+south)<.01);
    return {file,folder:'sierra/'+(sierraLayers[key]?'maps':'imagery'),aerial:true,step,width,height,
      left:west-e,top:n-north,credit:sierraCredit};
  }
  if(passageSheets[code]){
    const layer=passageLayers[passageSheets[code][0]]??passageWindows[passageSheets[code][0]];
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file}=layer;
    const [e,n]=passageOrigin(code);
    assert(Math.abs(width*step-east+west)<.01 && Math.abs(height*step-north+south)<.01);
    return {file,folder:'passage/'+(passageLayers[passageSheets[code][0]]?'maps':'imagery'),aerial:true,step,width,height,
      left:west-e,top:n-north,credit:passageCredit};
  }
  if(mesa[code]){
    const key=({GOOS:'san-juan',VALL:'gods',MOKI:'cedar',NABR:'bridges'})[code];
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file}=mesaLayers['mes-'+key];
    const [e,n]=mesa[code].utm;
    assert(Math.abs(width*step-east+west)<.01 && Math.abs(height*step-north+south)<.01);
    return {file,folder:'mesa/maps',aerial:true,step,width,height,left:west-e,top:n-north,credit:mesaCredit};
  }
  if(staircaseRaces[code]){
    // The AMPH origin matches BRCA. The older lap retains its own scale.
    // The wider Burr sheet and the close crop in Long Canyon share a slug.
    const name=({BRCA:'bry-sunset',HOGB:'ctr-byway',LCYN:'ctr-canyon',BURR:'ctr-bend'})[code];
    const layer=code==='BRCA'?stairWindows[name]:stairLayers[name];
    const {bounds:[west,south,east,north],pitch:step,shape:[height,width],file}=layer;
    const [e,n]=staircaseRaces[code].utm;
    if(code==='BRCA')assert.deepEqual([397100,4164500],[e,n]);
    assert(Math.abs(width*step-east+west)<.01 && Math.abs(height*step-north+south)<.01);
    return {file,folder:code==='BRCA'?'staircase/imagery':'staircase/maps',aerial:true,step,width,height,
      left:west-e,top:n-north,credit:stairCredit};
  }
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
  if(code==='JOTR')return {file:'jotr.webp',left:-600,top:-600,width:1200,height:1200,step:1};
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

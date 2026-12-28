// Park context for the book. Keep the game's titles, order and launch IDs.
// The state belongs to the stop, even when the park crosses a state line.
import assert from 'node:assert/strict';
import {courses,read,trips} from './game.mjs';

const states={
  AZ:'Arizona',CA:'California',CO:'Colorado',HI:'Hawaiʻi',ME:'Maine',
  NC:'North Carolina',NM:'New Mexico',TN:'Tennessee',TX:'Texas',
  UT:'Utah',VA:'Virginia',WA:'Washington',WY:'Wyoming'
};
const site=(park,abbr,short=park.replace('National Park','NP').replace('National Monument','NM')
  .replace('State Historic Park','SHP').replace('State Park','SP'))=>{
  const state=states[abbr];
  assert(state,park);
  return {park,state,abbr,location:park+' · '+state,compact:short+' · '+abbr};
};
const ridge=JSON.parse(read('geography/fieldwork/blue-ridge/study.json')).units;
const onRidge=(id,state)=>site(ridge.find(unit=>unit.stops.includes(id)).name,state);
const mesa=site('Cedar Mesa','UT');
const escalante=site('Grand Staircase-Escalante National Monument','UT','Grand Staircase-Escalante NM');
const bigBend=site('Big Bend National Park','TX');
const volcanoes=site('Hawaiʻi Volcanoes National Park','HI');
const yosemite=site('Yosemite National Park','CA');

// Keys are the released race / Explore codes, or a stable catalogue ID for
// a proposal. State roads and county parks retain their own geography.
const sites={
  JOTR:site('Joshua Tree National Park','CA'),
  AMBO:site('Mojave Trails National Monument','CA'),
  KELS:site('Mojave National Preserve','CA','Mojave Preserve'),
  ARTD:site('Death Valley National Park','CA'),
  REDW:site('Redwood National and State Parks','CA','Redwood Nat’l & State Parks'),
  'mendocino-headlands':site('Mendocino Headlands State Park','CA'),
  'point-sur':site('Point Sur State Historic Park','CA'),
  'leo-carrillo':site('Leo Carrillo State Park','CA'),
  goosenecks:site('Goosenecks State Park','UT'),
  'valley-of-the-gods':site('Bears Ears National Monument','UT'),
  'moki-dugway':site('Cedar Mesa · UT 261','UT','Cedar Mesa'),
  VOGS:mesa,'muley-point':site('Glen Canyon National Recreation Area','UT','Glen Canyon NRA'),
  'natural-bridges':site('Natural Bridges National Monument','UT'),
  BRCA:site('Bryce Canyon National Park','UT'),
  hogback:escalante,'long-canyon':escalante,
  'burr-trail-switchbacks':site('Capitol Reef National Park','UT'),
  'diablo-lake':site('Ross Lake National Recreation Area','WA','Ross Lake NRA'),
  'deception-pass':site('Deception Pass State Park','WA'),
  'ebeys-landing':site('Ebey’s Landing National Historical Reserve','WA','Ebey’s Landing Reserve'),
  OLYM:site('Olympic National Park','WA'),
  SHEN:onRidge('skyline-drive','VA'),ABBT:onRidge('peaks-of-otter','VA'),
  LINN:onRidge('linn-cove-viaduct','NC'),GRSM:onRidge('great-smoky-mountains','TN'),
  AKAK:site('ʻAkaka Falls State Park','HI'),
  HILO:site('Liliʻuokalani Gardens, Hilo','HI','Liliʻuokalani Gardens'),
  HAVO:volcanoes,COCR:volcanoes,
  sequoia:site('Sequoia National Park','CA'),
  'kings-canyon':site('Kings Canyon National Park','CA'),
  YOSE:yosemite,'tioga-pass':yosemite,
  'walnut-canyon':site('Walnut Canyon National Monument','AZ'),
  SUCR:site('Sunset Crater Volcano National Monument','AZ'),
  wupatki:site('Wupatki National Monument','AZ'),
  'grand-canyon-south-rim':site('Grand Canyon National Park','AZ'),
  'big-bend':bigBend,BOQU:bigBend,CHIS:bigBend,ROSS:bigBend,ELEN:bigBend,
  ROMO:site('Rocky Mountain National Park','CO'),
  WHSA:site('White Sands National Park','NM'),
  YELL:site('Yellowstone National Park','WY'),
  ACAD:site('Acadia National Park','ME'),
  MORA:site('Mount Rainier National Park','WA'),
  LAVO:site('Lassen Volcanic National Park','CA')
};
sites.GOOS=sites.goosenecks;
sites.VALL=sites['valley-of-the-gods'];
sites.MOKI=sites['moki-dugway'];
sites.NABR=sites['natural-bridges'];
sites.AMPH=sites.BRCA;
sites.HOGB=sites.hogback;
sites.LCYN=sites['long-canyon'];
sites.BURR=sites['burr-trail-switchbacks'];
sites.BALD=sites.REDW;
sites.MEND=sites['mendocino-headlands'];
sites.PSUR=sites['point-sur'];
sites.LEOC=sites['leo-carrillo'];
sites.SMKY=sites.GRSM;
sites.WACA=sites['walnut-canyon'];
sites.BONI=sites.SUCR;
sites.WUPA=sites.wupatki;
sites.GRCA=sites['grand-canyon-south-rim'];
export function placeFor(code){
  assert(Object.hasOwn(sites,code),'Missing park and state for '+code);
  return sites[code];
}
for(const c of courses)assert.equal(placeFor(c.code).state,c.region,c.code+' race state');
export const locationFor=code=>placeFor(code).location;

// Include surveyed stops that have already shipped in the game even if the
// proposal catalogue still omits their race and Explore codes.
export const sheets=JSON.parse(read('bible/measurements/atlas.json'));
const byStop=new Map(trips.flatMap(t=>t.stops.map((s,i)=>{
  const pin=sheets[t.id].pins[i];
  assert.equal(pin.name,s.name);
  const code=s.race??s.explore??pin.race??pin.explore??(t.id==='far-west-texas'?'big-bend':s.id);
  return [s.id,placeFor(code)];
})));
export const stopLocation=id=>byStop.get(id).location;

// Only identify photographs with a recorded location. Cast renders, general
// menu captures and recordings of multiple races have no single park.
const surveyCodes={amboy:'AMBO',kelso:'KELS',artists:'ARTD'};
export function imageLocation(src){
  if(/^\/(?:coast|mesa)\/maps\//.test(src)){
    const id=src.split('/').at(-1).split('.')[0].replace(/-options$/,'');
    if(byStop.has(id))return stopLocation(id);
  }
  const angle=src.match(/^mesa\/angles-([a-z]{4})-/);
  if(angle)return locationFor(angle[1].toUpperCase());
  if(src==='arrivals/MOKI-11'||/^mesa\/moki-11-(?:vista|walk)/.test(src))return locationFor('muley-point');
  if(src.startsWith('staircase/dawn-'))return locationFor('LCYN');
  if(src.startsWith('staircase/fold-'))return locationFor('BURR');
  if(src.startsWith('/staircase/')){
    const sheet=src.split('/').at(-1).split('.')[0];
    if(sheet.startsWith('bry-'))return locationFor('AMPH');
    if(/^ctr-(fold|post|muley|floor|strike|drop|turns)/.test(sheet))return locationFor('BURR');
    if(/^ctr-(canyon|approach|long|deer|entry|gulch|wash|wall|camp|cliffs)/.test(sheet))return locationFor('LCYN');
    if(/^ctr-(byway|ridge|river|boulder|falls|calf|creek|hogback)/.test(sheet))return locationFor('HOGB');
  }
  if(src.startsWith('/bend/'))return bigBend.location;
  if(src==='utah/02-view')return locationFor('muley-point');
  if(src.startsWith('utah/')||src==='field/moki')return locationFor('VOGS');
  if(/^(?:study|tricks|freestyle)\/|^field\/(?:face|fork|jump-|sand-)|^(?:flight|places)\/(?:skul|jumb)-/.test(src))return locationFor('JOTR');
  const survey=src.match(/^\/surveys\/([^/]+)\/fieldmap\.webp$/);
  if(survey)return locationFor(surveyCodes[survey[1]]);
  const menu=src.match(/^menus\/(.+)-(?:region|stage)$/);
  if(menu)return stopLocation(menu[1]);
  const code=src.match(/^(?:races|arrivals|cover|racefilm|weather|places|flight|ridge|island|texas|canyon|california|staircase|mesa|menus|parks|field)\/(?:stages-|split-)?([a-z]{4})(?:-|$)/i)?.[1].toUpperCase();
  return sites[code]?.location;
}

// Layout boxes on each native 754 × 486 sheet. Pin positions remain exactly
// as drawn by the game. The optional shorter line identifies a trail or a
// landmark when the stop already names its parent park.
const labels={
  'joshua-tree':[84,365,278,'Hidden Valley'],
  'amboy-crater':[76,302,326],
  'kelso-dunes':[457,239,279],
  'artists-drive':[16,67,280,'Artists Drive'],
  redwood:[316,57,333,'Lady Bird Johnson Grove'],
  'mendocino-headlands':[324,145,325,'Heeser Drive'],
  'point-sur':[402,277,302,'Highway 1'],
  'leo-carrillo':[161,377,259,'Mulholland to North Beach'],

  goosenecks:[106,370,244,'San Juan Rim'],
  'valley-of-the-gods':[455,266,283],
  'moki-dugway':[131,297,213],
  'natural-bridges':[359,68,326,'Bridge View Drive'],
  'bryce-canyon':[24,334,275,'Navajo Loop'],
  hogback:[35,163,382,'The Hogback'],
  'long-canyon':[309,106,382,'Long Canyon'],
  'burr-trail-switchbacks':[466,224,274,'Burr Trail Switchbacks'],

  'diablo-lake':[375,68,354,'Diablo Lake'],
  'deception-pass':[39,173,295],
  'ebeys-landing':[374,258,362],
  olympic:[186,329,269,'Hall of Mosses'],
  'skyline-drive':[447,18,286,'Skyline Drive'],
  'peaks-of-otter':[521,177,221],
  'linn-cove-viaduct':[12,317,267],
  'great-smoky-mountains':[188,395,366,'Fighting Creek Nature Trail'],

  'akaka-falls':[111,45,251],
  'hilo-bay':[447,104,263],
  'hawaii-volcanoes':[12,309,293,'Crater Rim Drive'],
  'chain-of-craters':[96,379,298],
  sequoia:[162,392,259],
  'kings-canyon':[144,333,282],
  'yosemite-valley':[14,102,258],
  'tioga-pass':[378,66,262],

  'walnut-canyon':[76,371,324],
  'sunset-crater':[23,301,375,'Lava Flow Trail'],
  wupatki:[458,191,278],
  'grand-canyon-south-rim':[313,67,310,'South Rim'],
  'boquillas-canyon':[495,178,243],
  'chisos-basin':[248,133,233],
  'ross-maxwell':[276,254,261],
  'santa-elena-canyon':[24,310,247]
};
export function stopContext(stop){
  const [x,y,w,mapName=stop.name]=labels[stop.id];
  const place=byStop.get(stop.id);
  const mapLocation=stop.id==='ebeys-landing'?place.park+' · '+place.abbr:place.location;
  return {...place,captionBox:[x,y,w],mapName,mapLocation};
}

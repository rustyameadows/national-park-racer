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
sites.SEQU=sites.sequoia;
sites.KICA=sites['kings-canyon'];
sites.TIOG=sites['tioga-pass'];
sites['tioga-lake']=site('Inyo National Forest','CA');
sites.DIAB=sites['diablo-lake'];
sites.DECP=sites['deception-pass'];
sites.EBEY=sites['ebeys-landing'];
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
export const sheets=JSON.parse(read('game-guide/measurements/atlas.json'));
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
  if(/^\/(?:coast|sierra|passage|mesa)\/maps\//.test(src)){
    const id=src.split('/').at(-1).split('.')[0].replace(/-options$/,'');
    if(byStop.has(id))return stopLocation(id);
  }
  const angle=src.match(/^(?:sierra|passage|mesa)\/angles-([a-z]{4})-/);
  if(src==='arrivals/TIOG-12'||/^sierra\/tiog-12-/.test(src))return locationFor('tioga-lake');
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
  if(src==='utah/02-view'||src==='utah/cedar-passport'||src.startsWith('roam/vogs-'))return locationFor('muley-point');
  if(src.startsWith('utah/')||src==='field/moki')return locationFor('VOGS');
  if(/^(?:study|tricks|freestyle)\/|^field\/(?:face|fork|jump-|sand-)|^(?:flight|places)\/(?:skul|jumb)-/.test(src))return locationFor('JOTR');
  const survey=src.match(/^\/surveys\/([^/]+)\/fieldmap\.webp$/);
  if(survey)return locationFor(surveyCodes[survey[1]]);
  const menu=src.match(/^menus\/(.+)-(?:region|stage)$/);
  if(menu)return stopLocation(menu[1]);
  const code=src.match(/^(?:courses|races|arrivals|cover|racefilm|weather|places|flight|ridge|island|texas|canyon|california|staircase|sierra|passage|mesa|menus|parks|field|roam)\/(?:stages-|split-)?([a-z]{4})(?:-|$)/i)?.[1].toUpperCase();
  return sites[code]?.location;
}

// The itinerary map and the Mac share captions and hit boxes. Retain
// the independent park lookup to catch a label attached to the wrong pin.
export function stopContext(stop){
  const {place:location,compact,title:mapName,x,y,width}=stop.caption;
  const place=byStop.get(stop.id);
  assert.equal(location,place.location,stop.id+' park and state');
  assert.equal(compact,place.compact,stop.id+' compact park and state');
  const mapLocation=stop.id==='ebeys-landing'?place.park+' · '+place.abbr:location;
  return {...place,captionBox:[x,y,width],mapName,mapLocation};
}

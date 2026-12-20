// These are starts on the mapped alignments, expressed in local metres.
// Names describe the road or area, not a promise that a structure is modeled.
// A visit with a resident trail keeps that entrance at index zero.
// Named high points on the survey, separate from the stops on the road.
export const landmarks={
 VOGS:[
  ['Castle Butte',7567,-4360,1723],
  ['Rooster Butte',11390,-173,1577],
  ['Setting Hen Butte',11795,385,1555],
  ['Seven Sailors',10273,3461,1480],
  ['Lady in the Bathtub',5331,-722,1694]
 ]
};
const stops={
 VOGS:[
  ['Moki Dugway',208.5,377.1,.705,'Lower switchbacks to the valley turn','switchbacks'],
  ['Valley of the Gods',653.9,1273.7,1.138,'West to east · 26.3 km of red dirt','gods'],
  ['Muley Point',-4697.9,4782.3,.565,'San Juan River overlook to UT 261','muley',2.782],
  ['Castle Butte',7655.1,-3509.6,-.124,'Around the northern bend','castle'],
  ['Rooster Butte',11327.2,-1357.2,-3.045,'South past the Setting Hen','rooster'],
  ['Valley East',11157,4397.8,-1.198,'From US 163 toward the towers','sailors'],
  ['Cedar Mesa',1728.9,-4475.7,-2.977,'Across the mesa to the rim','cedars'],
  ['Dugway Summit',-287.2,-231.7,-2.57,'Full descent from the end of the pavement','dugway'],
  ['Moki Ascent',123.2,665.3,-.957,'Up through the hairpins','ascent'],
  ['Southern Loop',11167.6,4440.7,-2.638,'US 163 and UT 261 · paved return','highways']
 ],
 JOTR:[
  ['Hidden Valley','Trail loop and ranger station'],
  ['Skull Rock',10323.76,1783.71,2.157,'Trail loop · 2.75 km','skull'],
  ['Keys View Road',-176.5,9117.,-2.919,'Climb to the overlook','keys'],
  ['Indian Cove',1303.7,-9147.6,-1.638,'Group camp approach',null,null,'indian'],
  ['Cholla Cactus Garden',22501.5,9716.5,3.14159,'Nature trail · 380 m','garden'],
  ['Black Rock',-20360.7,-6420.3,-2.965,'Campground road',null,null,'black'],
  ['Park Boulevard',-5622,-5842.9,-.61,'Western approach'],
  ['Pinto Basin',29922.4,11746.4,-1.63,'Open desert'],
  ['Cottonwood Springs',32716.7,31643.3,-.75,'South approach'],
  ['Park Boulevard East',13924.7,-665.5,-2.27,'West to Skull Rock','bend'],
  ['Keys View',-1398.75,9804.55,1.761,'Coachella Valley overlook',null,-2.085],
  ['Hidden Valley to Skull Rock',668,-7.6,2.17,'Park Boulevard · 14.7 km','valley'],
  ['Arch Rock',13740.29,2685.8,3.127,'From the Twin Tanks trailhead','arch'],
  ['Heart Rock',14357.2,2961.1,.98,'Spur from the Arch Rock loop','heart'],
  ['West Entrance',-8766.88,-8693.56,1.658,'From Joshua Tree · Park Boulevard','westGate',2.173],
  ['North Entrance',12388.62,-7173.58,3.133,'From Twentynine Palms · Utah Trail','northGate',3.481],
  ['South Entrance',34589.69,37275.65,.144,'From I-10 · Cottonwood Springs Road','southGate',.943],
  ['Hidden Valley Campground',779.19,-201.26,-.052,'One-way fork by the kiosk',null,-.262,'hidden'],
  ['Ryan Campground',1568.7,3393,3.159,'North loop · Site 1',null,2.496,'ryan'],
  ['Sheep Pass',4713.04,1623.49,2.042,'Group camp · Entrance boards',null,2.405,'sheep'],
  ['Jumbo Rocks',9799,2427.3,-1.658,'West on the campground road',null,null,'jumbo'],
  ['Belle',13929.5,1291.46,-.872,'Granite towers along the loop',null,-.768,'belle'],
  ['White Tank',14344.35,3245.41,.018,'North along the sandy lane',null,.144,'white'],
  ['Cottonwood Campground',33335.1,29717.1,-2.932,'Group camp · Picnic shelters',null,-1.711,'cotton'],
  ['Black Rock Horse Camp',-20263.29,-6606.7,.855,'Hitching rails and picnic tables',null,1.943,'horse']
 ],
 OLYM:[
  ['Hall of Mosses','Rain forest loop and ranger station'],
  ['Hurricane Ridge',33090.7,-11571.2,-1.95,'West to Hurricane Hill','hurricane'],
  ['Lake Crescent',7833.5,-20916.7,-1.75,'US 101 · South shore','crescent'],
  ['Hoh Road',-4178.8,3179.2,2.54,'Along the Hoh River'],
  ['Sol Duc',-242,-19183.7,2.616,'Hot Springs Road to the trailhead','sol'],
  ['Mora Road',-51148.3,-7304.6,-1.38,'Dickey River to Rialto Beach','mora'],
  ['Kalaloch',-32636.1,32326.4,-.08,'South Beach Road'],
  ['Elwha Valley',22780.2,-13198.7,-1.35,'Olympic Hot Springs Road'],
  ['Rialto Beach',-53429,-9582,2.81,'Split Rock · Pacific coast'],
  ['Hurricane Hill',30300.5,-13830.6,2.001,'Olympic Mountains · Summit walk'],
  ['Sol Duc Falls Trail',7418.41,-10116.68,2.338,'Forest path to the waterfall','falls'],
  ['Sol Duc Falls',8545.6,-9766.4,3.142,'Footbridge and mist']
 ],
 YOSE:[
  ['Cook’s Meadow','Valley loop and ranger station'],
  ['Tenaya Lake',12246.7,-9707.8,.96,'Tioga Road','tenaya'],
  ['Glacier Point Road',949.9,2800.2,.32,'To the Geology Hut and Half Dome view','glacier'],
  ['Southside Drive',-4235.1,2592.7,1.77,'East through the valley'],
  ['Mariposa Grove Road',-3751.2,26360.4,2.592,'To the Big Trees Loop','grove'],
  ['Wawona Road',-8269.8,18531,.576,'South of the valley'],
  ['Big Oak Flat Road',-17818.6,-1131.6,2.17,'From the west'],
  ['Tuolumne Meadows',22267,-14033.6,1.46,'Tuolumne Lodge Road'],
  ['Tioga Pass',29827.02,-17604.37,-3.084,'East entrance · Tioga Road','pass'],
  ['Tunnel View',-7655,3077,1.403,'Wawona Road · Valley overlook'],
  ['Wawona Tunnel',-9062.7,2997.9,1.604,'East to Tunnel View','wawona'],
  ['Glacier Point',1513.6,1671.47,3.103,'Half Dome overlook',null,1.306],
  ['Mariposa Grove',-2482.9,27000.6,.953,'Big Trees Loop to Grizzly Giant','giant'],
  ['Grizzly Giant',-1584.2,26802.3,.158,'To the California Tunnel Tree','tunnelTree',1.628],
  ['California Tunnel Tree',-1530.1,26736.2,.108,'Carriage passage']
 ]
};
// Rounded to the nearest minute from uninterrupted guided visits. A
// player can leave or resume a drive at any point.
const minutes={switchbacks:6,dugway:10,gods:40,muley:12,castle:6,rooster:5,sailors:9,cedars:7,ascent:9,highways:26,westGate:2,northGate:2,southGate:1,grove:4,giant:5,tunnelTree:1,sol:20,falls:4,skull:7,keys:3,arch:4,heart:1,garden:2,bend:7,valley:23,crescent:6,mora:3,tenaya:5,pass:2,wawona:2,glacier:6,hurricane:12};
export function stopsFor(code,home){
 return stops[code].map(([name,x,z,heading,sub,mode,view,camp],i)=>i||code==='VOGS'?
  {i,name,x,z,heading,sub,mode,view,camp,minutes:minutes[mode],
   // Starts on existing hand-built terrain need no new aerial vegetation plot.
   landscape:mode!=='skull'&&(!camp||camp==='indian'||camp==='black')}:{...home,i,name,sub:x,mode:'home'});
}
export const prettyDistance=d=>d<1000?Math.round(d)+' m':(d/1000).toFixed(d<10000?1:0)+' km';
export const stopDistance=(a,b)=>Math.hypot(a.x-b.x,a.z-b.z);
export const closestStop=(at,stops)=>stops.reduce((a,b)=>stopDistance(at,b)<stopDistance(at,a)?b:a);

// One small drawing per arrival, shared by the map, controller list and
// departure cards. Roofs and posts use a 24 unit grid. Paths stay plain
// data so the same itinerary can be read in a worker or a route test.
const entrances={
 westGate:'M1 7 23 5v3L1 10Zm2 4h3v7H3Zm15-1h3v8h-3Zm-8 1h4v7h-4ZM1 19h6v2H1Zm8 0h6v2H9Zm8 0h6v2h-6Z',
 northGate:'M1 12 10 5l9 7-1.8 1.9L10 8.6l-7.2 5.3ZM5 13.9l5-3.7 5 3.7v6.6h-3v-5H8v5H5Zm12-11H23l-1.6 1.9L23 7h-4v3l-2-1.6Z',
 southGate:'M1 9h11v3H3v2h9v3H1Zm12-2h4v12h-4ZM1 18h11v2H1Zm17.8-7V7h1.7v4c0 .8.3 1.1.7 1.1V4.5H23V20h-1.8v-5.7q-2.4-.6-2.4-3.3Z',
 pass:'M2 9 6 6h12l4 3v2H2Zm3 3h14v8h-5v-6h-4v6H5Zm9-9h3v2h-3Z'
};
const tent='M8 4.3 9.9 3 12 6.3 14.1 3 16 4.3l-2.6 4L23 21h-7l-4-9-4 9H1l9.6-12.7Z';
export const gateShape=p=>p.camp?tent:entrances[p.mode];
export function gateGlyph(p){
 const d=gateShape(p);
 return d?'<svg class="'+(p.camp?'tentGlyph':'gateGlyph')+'" viewBox="0 0 24 24" aria-hidden="true"><path d="'+d+'"/></svg>':'';
}

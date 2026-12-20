// Access lines for campsites. See parks/campgrounds.md. These are
// refinements of the public roads overlay, never routes for a race.
import {aisle,northWalk,arc,branch,southWalk} from './programs.js';
export function campRoads(meta,roads,alignment){
 const paved=[];
 for(const road of roads){
  const title=meta.names[road.name];
  // At Ryan the GIS segment cuts through three of the granite
  // boulders visible in the inventory fork photo. Bend around the
  // east side of that island, meeting the same end points.
  if(title==='Ryan Campground'&&road.xy.length===12&&Math.abs(road.west-1546)<.19){
   Object.assign(road,alignment([...road.xy.slice(0,4),1550.6,3493.1,1551,3486.8,
    1551.8,3478.2,1552.26,3473.8,1552.62,3467.4,1552.41,3463.5,...road.xy.slice(-2)]));
  }
  if(title==='Hidden Valley Campground'){
   if(road.north< -463||road.xy.length===28&&road.north< -216)road.kind=4;
  }
  if(title==='Black Rock Campground'&&Math.abs(road.north+6663.7)<.12){
   // At the welcome sign the generic round cap of the second lane
   // covered the east fence. Follow the aerial throat around the island.
   if(road.xy.length===12)Object.assign(road,alignment([-20032.3,-6555.4,-20030.4,-6562.7,
    -20029.2,-6584.4,-20029.2,-6628,-20027.9,-6638.32,-20025.52,-6650.41,
    -20025.4,-6654.73,-20026.16,-6658.74,-20028.9,-6662.57,-20030.6,-6663.7]));
   if(road.xy.length===32)Object.assign(road,alignment([...road.xy.slice(0,-4),
    -20036.45,-6654.43,-20034.94,-6658.74,-20030.6,-6663.7]));
  }
  if(title==='Black Rock Campground'&&Math.abs(road.west+20298.8)<.16&&Math.abs(road.east+20251.7)<.16){
   // Two Joshua islands straddle the public GIS centreline. Trace the
   // asphalt between the crowns where they narrow the parking aisle.
   Object.assign(road,alignment([-20251.7,-6365.5,-20262.1,-6369.18,-20270.3,-6370.4,
    -20279.06,-6369.91,-20282.4,-6370.13,-20286.72,-6371.97,-20296.4,-6370.5,-20298.8,-6370.8]));
  }
  if(title==='White Tank Campground'&&road.west<14131){
   road.kind=5;
   continue;
  }
  if(title==='Belle Campground'&&road.west<13762){
   const i=road.xy.findIndex((v,k)=>k%2===1&&v>=1312);
   if(i>2){
    paved.push({kind:5,name:road.name,...alignment(road.xy.slice(0,i+1))});
    Object.assign(road,alignment(road.xy.slice(i-1)));
   }
  }
  // A paved fork at the three signs, then compacted sand beyond.
  if(title==='Indian Cove Campground'&&road.west>1277&&road.east<1335&&road.north> -8792&&road.south< -8722){
   // The straight NPS segment crosses the granite lip at S6. Trace
   // the actual bend from the fork apron instead of moving that stone.
   if(Math.abs(road.west-1301.6)<.25&&Math.abs(road.north+8789.1)<.25)
    Object.assign(road,alignment([1301.6,-8753.9,1303.7,-8760.8,1306.46,-8765,
     1308.85,-8769.6,1310.76,-8774.2,1313.01,-8779.91,1317.4,-8789.1]));
   road.kind=5;
   continue;
  }
  if(['Belle Campground','White Tank Campground','Ryan Campground',
   'Indian Cove Campground','Indian Cove Group Campground','Indian Cove Day Use Area',
   'Black Rock Horse Campground'].includes(title))road.kind=4;
 }
 roads.push(...paved);
 function access(title,points,kind=4){
  let name=meta.names.indexOf(title);
  if(name<0)name=meta.names.push(title)-1;
  const first=points[0],last=points[points.length-1];
  if(roads.some(r=>r.kind&&Math.abs(r.xy[0]-first)<.18&&Math.abs(r.xy.at(-1)-last)<.18))return;
  roads.push({kind,name,...alignment(points)});
 }
 // NPS 34074042. Retain the two street joins and both tapers. The
 // curb and the drainage grates sit between two narrow through lanes.
 access('Cottonwood Dump Station',[32999.66,29588.01,33005.95,29583.23,33015.91,29577.94,
  33020.07,29577.05,33026.1,29577.26,33031.97,29580.67,33045.39,29596.07,33048.8,29602.42,
  33049.22,29606.79,33048.4,29612.34,33045.89,29617.2,33042.01,29621.98,33033.38,29629.96],5);
 // Small paths stay paths in the overview, even at the parking bays.
 access('Indian Cove Amphitheater',aisle,1);
 access('Cottonwood Amphitheater',[...northWalk,...arc.slice(2)],1);
 access('Cottonwood Amphitheater',branch,1);
 access('Cottonwood Amphitheater',southWalk,1);
 // Two segments recorded under Black Rock Water Tank in NPS roads.
 // The access to the tank beyond the campground is excluded.
 access('Black Rock Campground',[-20344.82,-6350.34,-20344.95,-6307.08,-20348.52,-6250.99,
  -20351.7,-6241.2,-20352.7,-6233.32,-20334.81,-6219.35,-20331.5,-6215.66,-20327.85,-6209.79,
  -20322.61,-6197.62,-20311.42,-6158.07]);
 // The paired pull-throughs at Belle curve around small granite islands.
 access('Belle Campground',[13931.8,1324,13935.3,1332.8,13941,1342.5,13951.2,1358.8,
  13960,1366.2,13970.4,1372.9,13984.6,1379.5,13991.2,1384.2]);
 access('Belle Campground',[13981,1382,13988.1,1378.9,13998.3,1375,14008.4,1373.3,14018,1374.2,
  14025.3,1377.1,14035.7,1378.7,14044.3,1382.1,14052.1,1389.1]);
 // Pedestrian approaches in the Ryan cultural landscape inventory.
 access('Ryan Ranch',[1660.57,3617.27,1664.56,3615.79,1667.6,3615.7,1670.6,3613.7,1673.9,3612,1676.7,3610.2,1679.6,3609.1,1682.9,3607.5,1685.6,3606.1,1686.7,3604.4],1);
 access('California Riding and Hiking Trail',[1613.76,3635.29,1614.52,3638.17,1616.28,3642.01,1619,3646.05,1622.24,3649.28],1);
 access('California Riding and Hiking Trail',[1632.79,3634.24,1631.36,3637.82,1628.52,3641.95,1622.24,3649.28],1);
 access('California Riding and Hiking Trail',[1622.24,3649.28,1623.06,3653.75,1624.23,3660.56],1);
 // White Tank's southeast fan. Ends on sand at the actual spur.
 access('White Tank Campground',[14358,3264,14365.2,3260.3,14372.1,3254.3,14378.6,3250.7,14384.4,3249.9]);
 // Last two pull-ins and the common turnout for 8–12. Follow the clear
 // lanes in NAIP. The loop inside the upper gravel apron is an aiming aid.
 access('Indian Cove Campground',[1623.1,-8596.2,1629.7,-8614,1636.6,-8633,1646.7,-8647,
  1652.6,-8654,1653.2,-8662,1653.1,-8671.8,1653,-8679.5,1652,-8684,1648,-8686,
  1645,-8683,1645.5,-8679.5,1648,-8679,1653,-8679.5]);
 access('Indian Cove Campground',[1714,-8550.3,1719.5,-8554,1722.3,-8559.1,1722.5,-8561.1]);
 access('Indian Cove Campground',[1737,-8548.1,1738.7,-8557.1,1738.9,-8568.2,1737.4,-8573.8]);
}

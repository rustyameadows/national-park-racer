// Access lines for campsites. See parks/campgrounds.md. These are
// refinements of the public roads overlay, never routes for a race.
import {aisle,northWalk,arc,branch,southWalk} from './programs.js';
import {footpaths} from './cottonwood.js';
export function campRoads(meta,roads,alignment){
 const paved=[];
 const matched=new Set();
 for(const road of roads){
  const title=meta.names[road.name];
  if(title==='Jumbo Rocks Campground'&&meta.jumboRoads){
   // 47 and 48 are two-point branches with the same start. The loops
   // elsewhere can share both endpoints but differ in sample count.
   const m=road.xy;
   const fits=meta.jumboRoads.filter(([,n,x,z,,x1,z1])=>m.length===n*2&&
    Math.abs(m[0]-x)<.11&&Math.abs(m[1]-z)<.11&&
    Math.abs(m.at(-2)-x1)<.11&&Math.abs(m.at(-1)-z1)<.11);
   const fit=fits[0];
   if(fits.length!==1||matched.has(fit[0]))throw new Error('Jumbo Rocks survey and source road disagree.');
   matched.add(fit[0]);
   Object.assign(road,alignment(fit[4]));
   continue;
  }
  // At Ryan the GIS segment cuts through three of the granite
  // boulders visible in the inventory fork photo. Bend around the
  // east side of that island, meeting the same end points.
  if(title==='Ryan Campground'&&road.xy.length===12&&Math.abs(road.west-1546)<.19){
   Object.assign(road,alignment([...road.xy.slice(0,4),1550.6,3493.1,1551,3486.8,
    1551.8,3478.2,1552.26,3473.8,1552.62,3467.4,1552.41,3463.5,...road.xy.slice(-2)]));
  }
  if(title==='Hidden Valley Campground'){
   // The low island, one-way sign and kiosk all sit on the inner
   // edges of the lane. Align the whole loop with the same survey.
   const n=road.xy.length;
   if(n===92&&Math.abs(road.west-725.3)<.25){
    Object.assign(road,alignment([
     777.95,-209.85,772.7,-214.2,769.6,-216.9,766.2,-221.4,763.05,-227.35,759.8,-233.65,
     756.8,-240.2,753.8,-246.2,750.55,-252.3,748,-258.35,746.15,-264.9,745.52,-271.25,
     744.95,-282.12,744.15,-294.3,743.5,-304.7,742.14,-312.9,741.2,-318.1,738.7,-323.13,
     735.97,-327.32,733.5,-333.15,730.55,-339.58,729.42,-345.53,729.96,-350.82,732.11,-357.33,
     736.99,-372.06,740.85,-383.93,743.39,-390.23,746.55,-396.29,750.04,-400.96,754.92,-405.7,
     760.53,-410.23,765.7,-415.25,770.44,-420.98,774.4,-427.03,778.05,-432.9,781.48,-438.3,
     785.68,-442.65,791.28,-445.76,797.9,-445.94,804.51,-443.24,809.68,-438.6,812.16,-433.42,
     814.14,-428.71,816.45,-421.43,818.88,-413.03,821.95,-405.5,825.46,-399.18,828.53,-393.15,
     832.02,-386.46,833.73,-382.45,834.34,-378.93,833.38,-375.07,831.2,-371.17,827.73,-369.17,
     822.55,-367.89,815.46,-367,808.39,-365.82,802.4,-363.58,797.04,-360.32,792.1,-356.24,
     786.63,-351.26,781.82,-346.07,778.51,-341.44,775.02,-335.43,772.17,-329.52,769.95,-323.76,
     768.56,-317.14,767.88,-310.85,768.46,-304.2,770.03,-297.81,771.97,-291.4,773.76,-284.43,
     775.35,-277.35,776.61,-270.8,777.65,-263.45,778.54,-256.35,779.17,-249.14,779.63,-242.22,
     779.67,-235.23,779.64,-228.35,779.43,-220.84,779.05,-214.78,777.95,-209.85]));
   }else if(n===4)Object.assign(road,alignment([777.95,-209.85,778.53,-205.7,779.21,-201.43,780.05,-196.96]));
   else if(n===18)Object.assign(road,alignment([
     780.05,-196.96,781.81,-189.2,783.33,-183.6,786.38,-180.04,794.43,-178.5,811.23,-179.89,
     844.7,-190.41,865.67,-193.01,878.7,-192.85]));
   else if(n===28&&road.north< -216&&road.north> -430){
    Object.assign(road,alignment([
     780.05,-196.96,789.6,-200.19,795.49,-203.17,809.84,-216.86,823.8,-225.93,829.75,-228.9,
     844.11,-231.15,852.44,-230.89,861.37,-229.03,866.07,-227.58,868.58,-225.99,870,-223.52,
     872.29,-211.31,878.7,-192.85]));
    road.kind=4;
   }else if(n===6){
    Object.assign(road,alignment([
     878.7,-192.9,888.3,-190.15,894.04,-188.13,898.52,-186.78,901.13,-185.44,908.65,-182.93,
     911.24,-181.31,913.48,-179.6,918.84,-177.52,926.57,-174.53,933.87,-171.58,942.5,-166.5]));
   }else if(n===72){
    Object.assign(road,alignment([...road.xy.slice(0,8),
     1005.13,-222.94,1013.42,-229.24,1021.31,-236.83,1028.02,-242.04,1034.96,-248.09,
     1039.04,-252.46,1042.47,-256.64,1045.10,-260.79,1047.91,-265.82,1050.21,-268.93,
     1053.54,-272.29,1056.82,-275.09,1062.16,-279.82,1067.23,-284.33,1071.6,-288.12,
     1076.37,-292.23,1079.48,-295.61,1082.24,-300.33,1083.99,-306.03,1084.24,-310.68,
     1083.49,-315.68,1081.62,-320.34,1078.72,-324.18,1075.3,-327.2,1071.57,-329.48,
     1064.05,-333.52,1057.99,-337.11,...road.xy.slice(32,-16),
     973,-467.2,965.48,-473.96,959.7,-476.21,953.31,-476.07,946.69,-475.4,938.7,-474.52,
     932.6,-473.28,929.7,-477]));
    road.kind=4;
   }else if(road.north< -463)road.kind=4;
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
 if(meta.jumboRoads&&matched.size!==meta.jumboRoads.length)throw new Error('Incomplete Jumbo Rocks road overlay.');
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
 for(const curve of footpaths)access('Cottonwood Group Campground',curve,1);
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
 access('Indian Cove Campground',[1737,-8548.1,1738.7,-8557.1,1738.9,-8568.3]);
}

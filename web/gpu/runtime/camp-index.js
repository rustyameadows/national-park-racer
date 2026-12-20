// A field label and the lane where a kart can arrive are different
// things. In particular, two sites may share a turnout with a walk in.
import {plots,sheepGroups} from './camp-map.js';

export function campSites(meta){
 if(meta.code!=='JOTR')return [];
 const rows=[];
 for(const [camp,sites] of Object.entries(plots)){
  for(const [id,x,z,,a,b,m,n] of sites){
   // Use the numbered post on the two walk-ins where ownership of
   // the tables themselves is uncertain.
   const walk=camp==='indian'&&(id==='100'||id==='101');
   const stop={camp,id,x:walk?m:x,z:walk?n:z,a,b};
   if(camp==='cotton'&&id==='A22')stop.label='Host';
   rows.push(stop);
  }
 }
 for(const [id,x,z] of meta.jumbo||[]){
  const [a,b]=meta.jumboApproach?.[id]??[x,z];
  rows.push({camp:'jumbo',id,x,z,a,b});
 }
 sheepGroups.forEach(([a,b,,x,z],i)=>rows.push({camp:'sheep',id:'G'+(i+1),x,z,a,b}));
 return rows;
}

export function laneFor(r,site){
 const {camp,id,x,z,a,b}=site;
 const lane=r.nearest(a,b,80,4);
 if(!lane||!r.inside(lane.x,lane.z))return null;
 // Keep the hand-placed pull-in for short spurs missing from the
 // regional lines, e.g. Indian Cove 21 and 22.
 const spur=camp!=='jumbo'&&camp!=='sheep'&&lane.distance>2;
 const u=spur?a:lane.x,v=spur?b:lane.z;
 const group=id.startsWith('G');
 const name=site.label?'Camp host':group?'Group site '+id.slice(1):camp==='ryan'&&id==='32'?'Bike camp':'Site '+id;
 const place=r.waypoints.find(p=>p.camp===camp);
 return {x:u,z:v,heading:Math.atan2(x-u,v-z),site,name:place.name+' · '+name,sub:'Roadside arrival'};
}

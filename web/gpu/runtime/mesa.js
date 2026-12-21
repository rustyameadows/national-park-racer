// Positive indices count forwards from one. Negative ones use the same
// road in reverse. No snapping to the next branch across the cliff face.
const trips={
 bristol:['Route 66 to Crater Road',[-1],527],
 craterRoad:['Across the lava to the trailhead',[2,3],841],
 village:['The highway through Amboy',[1],413],
 crossing:['The grade crossing to the motel',[1],989],
 dunesRoad:['Kelbaker Road to the trailhead',[2],4672],
 fanBend:['The last turn on Dunes Road',[2],819],
 dunesTrail:['The sand approach',[3],359],
 paletteDrive:['The whole scenic drive',[2],14151],
 firstHill:['First Hill to the upper fan',[2],2050],
 highCut:['From the high cut to the Palette junction',[2],2113],
 spur:['The view opens at the end of the spur',[3],201],
 knife:['The hairpin and knife cut',[2],2230],
 esses:['The northern bends',[2],2185],
 valleyExit:['Out onto the valley floor',[2],1808],
 desolation:['To the mouth of Desolation Canyon',[4],790],
 switchbacks:['The lower switchbacks',[3,4],3110],
 dugway:['Down the Moki Dugway',[3,4],5190],
 gods:['Valley of the Gods Road',[5],26300],
 muley:['Muley Point to the Dugway',[1],8028],
 castle:['Around Castle Butte',[5],3640],
 rooster:['Rooster Butte to the Setting Hen',[5],2890],
 sailors:['From the east entrance',[ -5 ],5660],
 cedars:['South along Cedar Mesa',[2],4780],
 ascent:['Up the Moki Dugway',[-3],4350],
 highways:['The southern loop',[6,7],17000]
};
export function mesaDrive(park,stop){
 const plan=trips[stop.mode];if(!plan)return;
 const [title,legs,limit]=plan;
 const roads=park.roads.filter(r=>r.kind);
 const path=[];
 let distance=0;
 for(const id of legs){
  const line=roads[Math.abs(id)-1].xy,step=id>0?2:-2;
  let best=Infinity,index;
  const prev=path.at(-1)||stop;
  for(let i=0;i<line.length;i+=2){
   const d=(line[i]-prev.x)**2+(line[i+1]-prev.z)**2;
   if(d<best){best=d;index=i}
  }
  if(best>16)throw Error('Disconnected leg of '+title);
  for(let i=index;i>=0&&i<line.length;i+=step){
   const x=line[i],z=line[i+1];
   const last=path.at(-1);
   const gap=last?Math.hypot(last.x-x,last.z-z):0;
   if(last&&gap<.01)continue;
   path.push({x,z});
   distance+=gap;
   if(distance>=limit)break;
  }
  if(distance>=limit)break;
 }
 return {path,title};
}

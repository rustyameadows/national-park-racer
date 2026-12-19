// Build a continuous line through chosen NPS segments. Using two anchors
// resolves divided roads, reversals and parallel trails. The coordinates
// between anchors still come from the park pack at full resolution.
export function follow(park,points,kind,toX,toZ){
 const start=points.at(-1);
 const close=(a,x,z)=>Math.hypot(a.x-x,a.z-z)<.16;
 for(const e of park.roads){
  if(e.kind!==kind||e.west>toX+.16||e.east<toX-.16||e.north>toZ+.16||e.south<toZ-.16)continue;
  let from=-1,to=-1;
  const p=e.xy;
  for(let j=0;j<p.length;j+=2){
   if(from<0&&close(start,p[j],p[j+1]))from=j;
   if(Math.abs(toX-p[j])<.16&&Math.abs(toZ-p[j+1])<.16)to=j;
  }
  if(from<0||to<0||from===to)continue;
  const dir=from<to?2:-2;
  for(let k=from+dir;k!==to+dir;k+=dir)points.push({x:p[k],z:p[k+1]});
  return;
 }
 throw Error('Missing '+park.meta.code+' segment to '+toX+', '+toZ);
}

// Fit a narrow finished grade between field control points. Keep the
// lateral falloff entirely outside the tyre line. Beyond the shoulder
// the point survey or regional elevation is untouched.
export function runningGrade(points,half,edge){
 const segments=[];
 for(let i=1;i<points.length;i++){
  const [x,z,y]=points[i-1],[x1,z1,y1]=points[i],a=x1-x,b=z1-z;
  segments.push({x,z,y,a,b,dy:y1-y,inv:1/(a*a+b*b)});
 }
 return function(x,z,h){
  let dsq=edge*edge,target=h;
  for(let i=0;i<segments.length;i++){
   const v=segments[i],u=x-v.x,w=z-v.z,t=Math.max(0,Math.min(1,(u*v.a+w*v.b)*v.inv));
   const dx=u-t*v.a,dz=w-t*v.b,d=dx*dx+dz*dz;
   if(d>=dsq)continue;
   dsq=d;
   const factor=i===0?t:i===segments.length-1?1-t:1;
   target=h+(v.y+v.dy*t-h)*factor*factor*(3-2*factor);
  }
  const s=Math.max(0,Math.min(1,(Math.sqrt(dsq)-half)/(edge-half)));
  return target+(h-target)*s*s*(3-2*s);
 };
}

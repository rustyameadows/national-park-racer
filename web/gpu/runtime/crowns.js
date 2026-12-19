// Distances in park metres. Each cluster occupies a surveyed cell. Select
// the same branch set in the main, near shadow and reflection passes.
export class Grove {
 constructor(world,fast,quality){
  this.meshes=world.crowns;
  this.current=new Uint8Array(world.instances).fill(2);
  const scale=world.scale*(fast?.67:quality?1.19:1);
  const near=world.name==='OLYM-walk'?39:47;
  const mid=world.name==='JOTR-walk'?123:104;
  this.ranges=[near,near+10,mid,mid+18].map(m=>(m*scale)**2);
 }
 tier(eye,a,far=false){
  if(far)return 2;
  const dx=a[6]-eye[0],dy=a[7]-eye[1],dz=a[8]-eye[2];
  const q=dx*dx+dy*dy+dz*dz;
  const i=a[4],last=this.current[i];
  return this.current[i]=q<this.ranges[+(last===0)]?0:q<this.ranges[2+(last!==2)]?1:2;
 }
}

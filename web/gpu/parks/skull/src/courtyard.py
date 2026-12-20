"""Cut the parking shoulders, paths, pitches and amphitheater into the
hand-shaped ground. All dimensions are in site metres. Never redo the
grading of a through lane while working on an adjacent turnout.
"""
from ground import *
from plots import art,records,tables

court=np.array([10067.81,2424.15])-origin
yaw=103.
front=np.array([-np.sin(np.radians(yaw)),np.cos(np.radians(yaw))])

def walkway(way):
 raw=np.array(way)-[10320.,1800.,1316.]
 path=sample(raw[:,:2],.31,.59)
 return path,np.interp(leng(path),leng(raw[:,:2]),raw[:,2])
path,climb=walkway(plan('stage')['path']['grade']+[[10063.44,2421.,1330.74],[10062.64,2423.04,1330.71]])
path5,climb5=walkway(foot['vaultWalk'])

def aprons():
 # Edges are drawn out and back to the highway. Close their inner mouths
 # on that strip. An edge can straddle a junction (e.g. 57 into 58 at #10).
 tree=cKDTree(np.concatenate([p[:,:2] for p in camp_roads]))
 for name,coords in survey['apronEdges'].items():
  if name=='theater':
   # NAIP 2022 shows a deeper parking shelf than the 2017 returns.
   coords=plan('close-edges')['theater2022']
  edge=np.array(coords)-origin
  if name!='122':
   joins=tree.data[tree.query(edge[::-1])[1]]
   edge=np.vstack((edge,joins))
  yield name,edge
 control=survey['station']['controls']
 yield 'north',np.array(control['northBay'][:-1])-origin
 right=np.array(control['asphaltRightEdge'])-origin
 shoulder=tree.data[tree.query(right[::-1])[1]]
 yield 'kiosk',np.vstack((right,shoulder))
 yield 'accessible',np.array(plan('122')[1]['xz'])-origin

def outline(x,z,poly):
 # Signed distance to a hand-drawn edge, including concave sides.
 near=np.full(np.broadcast(x,z).shape,1e7)
 inside=np.zeros_like(near,dtype=bool)
 for a,b in zip(poly,np.roll(poly,-1,axis=0)):
  dx,dz=b-a
  if dx*dx+dz*dz<1e-8:continue
  tx=x-a[0];tz=z-a[1]
  f=np.clip((tx*dx+tz*dz)/(dx*dx+dz*dz),0.,1.)
  near=np.minimum(near,(tx-f*dx)**2+(tz-f*dz)**2)
  if abs(dz)>1e-9:
   inside^=((z>a[1])!=(z>b[1]))&(tx<tz*dx/dz)
 return np.where(inside,-1.,1.)*np.sqrt(near)

def yard():
 g=np.load('dist/desert.npy')
 bed=g[:,:,0]
 lanes=g[:,:,2].copy()
 def inset(p,r):
  x,z=p
  m=int(np.ceil(r/DX))+2
  i,j=round((x-x0)/DX),round((z-z0)/DX)
  u,v=slice(j-m,j+m+1),slice(i-m,i+m+1)
  return g[u,v],X[v][None,:]-x,Z[u][:,None]-z,lanes[u,v]
 for name,edge in aprons():
  p=(edge.max(0)+edge.min(0))*.5
  q,u,v,l=inset(p,np.max(np.abs(edge-p))+3.5)
  r=outline(u,v,edge-p)
  if name in ('118 dirt','accessible'):
   q[:,:,1]=np.minimum(q[:,:,1],r)
   if name=='118 dirt':
    # A short sandy lip on the west side of lane 65, across from 119.
    # Stay inside the field width and leave the asphalt drive clear.
    q[:,:,2]=np.maximum(q[:,:,2],np.minimum(-r+.048,q[:,:,2]+.109))
   if name=='accessible':
    h=22.52-.013*(v+.5)
    q[:,:,0]+=(h-q[:,:,0])*smooth((2.78-r)/3.4)*smooth(l*.64)
   continue
  q[:,:,2]=np.minimum(q[:,:,2],r)
  q[:,:,0]+=(gaussian_filter(q[:,:,0],1.94)-q[:,:,0])*smooth((2.-r)/2)*smooth(l*.68)

 # Blend local pad elevations where adjacent shelves overlap. The
 # tabletop is an independently surveyed point above the slab.
 mass=np.zeros_like(bed);level=np.zeros_like(bed);cover=np.zeros_like(bed)
 for name,p,a,_ in art():
  h=grade(bed,p[None])[0]
  if name.isdigit():
   t=tables()[name]
   if t['topY']:h=float(t['topY'])-1316.-.76
   radius=2.48
  elif name.startswith('JR'):
   h=float(records('vaults')[int(name[2:])]['floorApprox'])-1316
   radius=2.78
  else:radius=1.
  q,x,z,l=inset(p,18.)
  r=np.hypot(x,z)-radius
  w=smooth((14.6-r)/13.4)*smooth((l-.11)/3.68)
  j=round((p[1]-z0)/DX);i=round((p[0]-x0)/DX)
  m=len(q)//2
  area=np.s_[j-m:j+m+1,i-m:i+m+1]
  # The falloff between sites is independent of the blend back to the desert.
  # A steep interpolation weight alone makes a cup with a rim around each table.
  cover[area]=np.maximum(cover[area],w)
  strength=w*w/(1+np.maximum(r+.68,0.)**2)**1.46
  mass[area]+=strength
  level[area]+=strength*h
  q[:,:,1]=np.minimum(q[:,:,1],r-(.82 if name.isdigit() else 0.))
 bed+=(level/np.maximum(mass,1e-15)-bed)*cover

 def walk(p,y,radius):
  mid=p.mean(0)
  q,x,z,l=inset(mid,np.max(np.abs(p-mid))+10.4)
  r,i=cKDTree(p-mid).query(np.stack(np.broadcast_arrays(x,z),-1))
  q[:,:,1]=np.minimum(q[:,:,1],r-radius)
  q[:,:,0]+=(y[i]-q[:,:,0])*smooth((10.1-r)/8.92)*smooth((l-.26)*.389)
 walk(path,climb,1.29)
 walk(path5,climb5,1.06)

 # Seat the WNW facing stage, its two banks of raked concrete benches
 # and side wings on a single gently rising wedge of coarse sand.
 q,x,z,l=inset(court,42.)
 a=x*front[0]+z*front[1]
 b=z*front[0]-x*front[1]
 sd=np.hypot((np.abs(a-6.48)-8.9).clip(0),(np.abs(b)-np.clip(.42*a+3.65,3.55,8.18)).clip(0))-1.34
 q[:,:,1]=np.minimum(q[:,:,1],sd)
 rise=np.interp(a,[-3.,1.2,3.3,6.6,9.87,12.3,14.4,18.,28.],
                [14.89,14.89,14.66,14.61,14.916,15.28,15.54,16.11,17.1])
 rise+=np.clip((np.abs(b)-2.34)*.036,0,.195)*smooth((a-7.)*.29)
 # The bank rounds the back of the rows to the viewpoint above the
 # south aisle. Keep the entrance ramp and slate level on the other side.
 uphill=smooth((a-6.9)*.147)
 bank=smooth((22.2-sd)/17.73)*uphill
 shelf=np.maximum(bank,smooth((9.4-sd)/9.52))
 rise+=smooth((a-13.9)*.23)*smooth((abs(b)-5.34)*.17)*.82
 q[:,:,0]+=(rise-q[:,:,0])*shelf*smooth((l-.41)*.21)
 # Southern shelf above site 18. Preserve the narrow foot under the
 # perched stone and let the shelf meet the lower east side naturally.
 # The return profile in jumbo-penguin.csv has the foot at 1339.63 m.
 q,x,z,_=inset(np.array([9932.73,2530.68])-origin,35.)
 t=.961*x-.276*z
 u=.276*x+.961*z
 crown=23.24-.021*np.maximum(.0,t)-.053*np.maximum(.0,u)
 radius=np.hypot(t/1.18,u)
 grade_in=smooth((31.-radius)/23.3)
 q[:,:,0]+=np.maximum(0.,crown-q[:,:,0])*grade_in
 # Embedded tread stones. The ground carries the full-width rounded
 # changes in grade so the tyre suspension also works on an uphill start.
 # This uses the same half-metre samples as the rest of the rideable sand.
 p=np.array([10135.62,2326.])-origin
 q,x,z,_=inset(p,6.)
 bumps=np.zeros_like(q[:,:,0])
 for lip in foot['treadEdges']:
  a,b=np.array([lip['a'],lip['b']])[:,:2]-origin-p
  dx,dz=b-a
  u=np.clip(((x-a[0])*dx+(z-a[1])*dz)/(dx*dx+dz*dz),0.,1.)
  r=np.hypot(x-a[0]-u*dx,z-a[1]-u*dz)
  bumps=np.maximum(bumps,(.039 if lip['id']=='T4' else .068)*smooth((.52-r)*2.17))
 q[:,:,0]+=bumps
 np.save('dist/beds.npy',g)
if __name__=='__main__':yard()

"""Build race ribbons, adaptive 3DEP terrain, mapped woodland and surface anchors."""
from routesheet import *
from scipy.ndimage import gaussian_filter as gf,gaussian_filter1d as gf1,map_coordinates as sample,uniform_filter as uf
from scipy.spatial import cKDTree
import struct,zlib,time
M=1.65
lake={'ACAD':0.,'ROMO':2892.36,'LAVO':1794.05}
def arc(a):return np.r_[0.,np.linalg.norm(np.diff(a,axis=0),axis=1).cumsum()]
def blur(a,k):return gf1(a,k,axis=0,mode='wrap')
def close(a):return np.vstack([a,a[0]])
def interp(d,s,p):return np.column_stack([np.interp(d,s,c) for c in p.T])
def curv(q):
 f=np.roll(q,-1,0)-np.roll(q,1,0);v=np.arctan2(f[:,0],-f[:,1])
 return np.angle(np.exp(1j*(np.roll(v,-1)-np.roll(v,1))))/np.maximum(.001,np.linalg.norm(f,axis=1))
def sample_on(a,x,z,res=2):
 return sample(a,[(a.shape[0]-.999999)*.5+z/res,(a.shape[1]-.999999)*.5+x/res],mode='nearest',order=1)
def smooth(x):
 t=np.clip(x,0,1)
 return t*t*(3-2*t)
def asfloats(a):return np.ascontiguousarray(a,dtype='<f4').tobytes()
def save(p,b):p.write_bytes(struct.pack('<I',len(b))+zlib.compress(b,3))
def build(c):
 start=time.time()
 folder,geo,proj,src,origin=project(c)
 root=Path('../../atlas')/c;root.mkdir(parents=True,exist_ok=True)
 info=json.loads(Path('routes',c+'.json').read_text())
 rng=np.random.default_rng(30+sum(map(ord,c)))
 dem=np.load(folder/'dem.npy');far=np.load(folder/'far.npy')
 nir=np.load(folder/'nir.npy').astype('f')
 rgb=np.load(folder/'rgb.npy').astype('f')
 light=rgb.mean(2)
 nd=(nir-rgb[:,:,0])/(nir+rgb[:,:,0]+.1)
 ndvi=gf(nd,1.3)
 lum=gf(light,1.)
 texture=np.sqrt(np.maximum(.0,uf(light*light,6)-uf(light,6)**2))
 # Smooth in arc length, holding even the smallest genuine folds.
 assert np.max(abs(src[-1]-src[0]))<.02
 raw_s=arc(src);length=raw_s[-1]
 s=np.linspace(0,length,round(length*4),endpoint=False)
 if c=='SUCR':
  # The western switchback is narrower than two racing lanes. Spread both
  # shoulders beside the mapped spur while keeping the turn at the trailhead.
  a=(raw_s>32)&(raw_s<1154.)
  arcpoints=np.c_[np.cos(np.linspace(np.pi*1.08,np.pi*1.58,9)),np.sin(np.linspace(np.pi*1.08,np.pi*1.58,9))]*9+[-170.,68.]
  back=np.c_[np.cos(np.linspace(np.pi*.58,np.pi*1.08,9)),np.sin(np.linspace(np.pi*.58,np.pi*1.08,9))]*9+[-170.,68.]
  controls=np.vstack([arcpoints,[-155,62.5],[-148,68.2],src[a],[-154,81],[-162,79.1],back])
  control_s=np.r_[np.linspace(0,11,9),21,29,raw_s[a],1158,1166,np.linspace(1174,length,9)]
  xy=blur(interp(s,control_s,controls),11)
 else:xy=blur(interp(s,raw_s,src),16)
 for k in range(3 if c=="SUCR" else 5):
  knots=arc(close(xy));q=np.linspace(0,knots[-1],round(knots[-1]*4),endpoint=False)
  xy=interp(q,knots,close(xy));s=np.interp(q,knots,np.r_[s,length])
  weight=blur(smooth((np.abs(curv(xy))-.044)/.043),19)
  xy+=(blur(xy,15)-xy)*weight[:,None]
 # Broaden only apexes with a turning radius below ~8m by spreading
 # the approach tangents outward. Let the hairpin keep its facing.
 for _ in range(6):
  turn=curv(xy)
  if np.abs(turn).max()<.147:break
  vec=np.roll(xy,-1,0)-np.roll(xy,1,0)
  outward=vec[:,::-1]*[-1,1]
  outward/=np.maximum(np.linalg.norm(outward,axis=1)[:,None],.001)
  weight=blur(np.clip((np.abs(turn)-.085)/.07,0,1),16)
  if c=="SUCR":weight[(s<36)|(s>1154)]=0.
  xy+=outward*weight[:,None]*np.sign(blur(turn,19))[:,None]*2.15
  xy=blur(xy,5)
  knots=arc(close(xy));q=np.linspace(0,knots[-1],round(knots[-1]*4),endpoint=False)
  xy=interp(q,knots,close(xy));s=np.interp(q,knots,np.r_[s,length])
 if c=="SUCR":
  for lap in range(6):
   turn=abs(curv(xy))
   if turn.max()<.15:break
   blend=blur((turn>.095).astype(float),30)
   blend[(s<36)|(s>1154)]=0.
   xy+=np.minimum(1.,blend*8)[:,None]*(blur(xy,21)-xy)
   knots=arc(close(xy));q=np.linspace(0,knots[-1],round(knots[-1]*4),endpoint=False)
   xy=interp(q,knots,close(xy));s=np.interp(q,knots,np.r_[s,length])
 d=arc(close(xy))
 alt=blur(sample_on(dem,*xy.T),33 if c in ('SUCR','ACAD','GRSM','MORA','LAVO') else 20)
 if c in lake:alt=blur(np.maximum(alt,lake[c]+.52),6.)
 # Keep a level grid on the nearest available straight. Preserve order and direction.
 grade=np.gradient(alt)*4
 rough=blur(abs(curv(xy)),29)*17+blur(np.abs(grade),22)*1.8
 select=np.minimum(s,length-s)<min(150.,length*.16)
 cost=rough+np.minimum(s,length-s)*.00087+1.6*(~select)
 index=np.argmin(cost);shift=s[index]
 xy=np.roll(xy,-index,axis=0);alt=np.roll(alt,-index);s=np.roll((s-shift)%length,-index)
 baseline=int(np.floor(alt.mean()))
 path=close(np.c_[xy[:,0],alt-baseline,xy[:,1]])*M
 dist=arc(path)
 st=np.linspace(0,dist[-1],round(dist[-1]*2),endpoint=False)
 track=interp(st,dist,path)
 gps=np.interp(st,dist,np.r_[s,length])
 k=blur(curv(track[:,[0,2]]),2.)
 bend=blur(np.tanh(k*21.),4.)
 tr=np.column_stack([track,gps,bend,k,np.full(len(k),dist[-1])])
 (root/'line.dat').write_bytes(asfloats(tr))
 # Above max grade and tight turns appear in QA, do not edit real stations ad hoc.
 dt=np.gradient(st)/np.minimum(40.5,np.minimum(np.sqrt(25.5/np.maximum(.001,abs(k))),1.48/np.maximum(.001,abs(k))))
 tm=np.cumsum(dt)
 rows=[]
 for t in np.linspace(4.,tm[-1]-3.,max(5,round(tm[-1]/6.45))):
  pos=np.argmin((tm-t)**2*.4+np.abs(bend))
  rows.append(round(float(st[pos]/dist[-1]),6))
 dirs=np.roll(track,-1,0)-np.roll(track,1,0)
 right=np.column_stack((-dirs[:,2],dirs[:,0]))
 right/=np.linalg.norm(right,axis=1)[:,None]
 # Local map in metres (east, south). y in m relative to datum, increases upward.
 road=track/M
 query=cKDTree(road[:,[0,2]])
 def survey(x,z):
  d,i=query.query(np.c_[x.ravel(),z.ravel()])
  d=d.reshape(x.shape);i=i.reshape(x.shape)
  across=right[i,0]*(x-road[i,0])+right[i,1]*(z-road[i,2])
  return d,i,across
 def natural(x,z):
  rad=np.maximum(abs(x),abs(z))
  a=sample_on(dem,x,z)-baseline
  if np.max(rad)>1080:
   b=sample_on(far,x,z,40)-baseline
   a+=(b-a)*smooth((rad-1080.)/240.)
  return a
 def graded(x,z):
  h=natural(x,z)
  d,i,across=survey(x,z)
  level=road[i,1]-.108*bend[i]*across
  dirt=level-.14-.11*np.clip(d-3.4,0,2)
  w=smooth((d-4.4)/5.86)
  patch=dirt+(h-dirt)*w
  # Narrow transition for the sloping shoulders. Maintain clearance.
  if c in lake:
   edge=lake[c]-baseline
   patch=np.maximum(patch,np.where(d<4.5,edge+.22,edge-.8))
  return patch,d
 def tex(x,z):
  return sample_on(ndvi,x,z),sample_on(lum,x,z),sample_on(texture,x,z)
 # Shared data for skirts, vegetation anchors and elevation references.
 rails=[]
 for side in [-1,1]:
  probe=road[:,[0,2]]+right*7.7*side
  exposure=blur(road[:,1]-natural(*probe.T),9)
  if c in lake:exposure+=1.6*(natural(*probe.T)+baseline<lake[c]+.68)
  bad=exposure>1.74
  changes=np.where(np.diff(np.r_[0,bad.astype(int),0]))[0]
  rails.append([[round(float(st[a]),2),round(float(st[b-1]),2)] for a,b in changes.reshape(-1,2) if b-a>=12])
 # Keep original stations at each sample to link the race back to the federal trail.
 base=np.array([origin[0],origin[1]])
 inv=np.column_stack([*[(origin[0]+road[:,0]),(origin[1]-road[:,2]),(baseline+road[:,1])]])
 line=Path('charts',c+'-line.csv')
 np.savetxt(line,np.c_[st,inv,(gps+shift)%length],delimiter=',',fmt='%.4f',header='d,E,N,h,gps_m',comments='')
 raw_geom=[list(proj.lonlat(*v[:2])) for v in inv[::6]]
 raw_geom.append(raw_geom[0])
 Path('charts',c+'.geojson').write_text(json.dumps({'type':'Feature','properties':dict(park=c,route=info['trail'],fictional_race=True),'geometry':{'type':'LineString','coordinates':raw_geom}}))
 # Quadtree with gap skirts. Each cell has 33 x 33 visible samples plus a skirt ring.
 # Keep one-metre tread neighborhoods, fine granite faces, and 40m skyline data.
 tiles=[]
 def sub(x,z,step):
  r=16*step
  dist_road=query.query((x,z))[0]-r*1.414
  if step>1 and (step>64 or dist_road < {64:6100,32:2200,16:1200,8:540,4:165,2:35}.get(step,1.e6)):
   for ox in [-1,1]:
    for oz in [-1,1]:sub(x+ox*r*.5,z+oz*r*.5,step//2)
  else:tiles.append((x,z,step))
 sub(0,0,1024)
 store=bytearray()
 for step in [1,2,4,8,16,32,64]:
  blocks=np.array([tile for tile in tiles if tile[2]==step])
  if not len(blocks):continue
  hpos=np.arange(-17,18)
  for starti in range(0,len(blocks),96):
   p=blocks[starti:starti+96]
   u=p[:,0,None,None]+step*hpos[None,None,:];v=p[:,1,None,None]+step*hpos[None,:,None]
   x,z=np.broadcast_arrays(u,v)
   if step<=4:
    h,dd=graded(x,z)
   else:h=natural(x,z);dd=np.zeros_like(h)+999
   sy,sx=np.gradient(h,step,axis=(1,2))
   normals=np.stack((-sx,np.ones_like(h),-sy),axis=-1)
   normals/=np.linalg.norm(normals,axis=-1,keepdims=True)
   high=np.maximum(abs(x),abs(z))>1330
   if step<=8:
    ndx,lit,txt=tex(x,z)
   else:ndx=np.full_like(h,.28);lit=np.full_like(h,99)
   ndx=np.where(high,.28,ndx)
   lit=np.where(high,99.,lit)
   rgbx=np.stack([np.clip(.5+.83*ndx,0,1),lit/255.,smooth((dd-4.)/9.),np.ones_like(h)],axis=-1)
   # Store an outer skirt at coincident border XZ, dropping vertically.
   ij=np.clip(np.arange(35),1,33)
   low=np.ones((35,35));low[1:-1,1:-1]=0
   verts=np.stack([x,h,z],axis=-1)[:,ij][:,:,ij].copy()
   verts[:,:,:,1]-=low*(.37+step*1.15)
   verts=np.rint(verts*M*64)/64.
   nm=np.rint(normals[:,ij][:,:,ij]*64)/64.
   pal=np.rint(rgbx[:,ij][:,:,ij]*64)/64.
   for j,row in enumerate(p):
    store+=struct.pack('<i',step)+asfloats(verts[j])+asfloats(nm[j])+asfloats(pal[j])
 save(root/'terrain.dat',store)
 # Raster-informed forest density. Use aerial infrared, canopy texture and brightness.
 def scatter():
  gx=np.arange(-1134,1134,4.75)
  x,z=np.meshgrid(gx,gx);x=x.ravel()+rng.uniform(-2,2,x.size);z=z.ravel()+rng.uniform(-2,2,z.size)
  d=query.query(np.c_[x,z])[0]
  add=np.flatnonzero(d<27.)
  x=np.r_[x,x[add]+2.4];z=np.r_[z,z[add]+1.6]
  h,d=graded(x,z)
  n,l,b=tex(x,z)
  grade=np.sqrt((natural(x+1.,z)-natural(x-1.,z))**2+(natural(x,z+1.)-natural(x,z-1.))**2)/2.
  cover=np.ones_like(n)
  if c in ['ROMO','LAVO','ACAD']:cover[h+baseline<lake[c]+.49]=0
  if c=='ACAD':cover*=smooth((148-l)/48)*smooth((n+.25)/.20)
  elif c=='SUCR':cover*=smooth((n-.109)/.125)*.45
  elif c=='WHSA':return np.empty((0,8))
  elif c=='YELL':cover*=smooth((n-.04)/.18)*smooth((132-l)/60)
  elif c=='YOSE':cover*=smooth((n-.18)/.20)*smooth((98-l)/46)*smooth((b-9)/13)
  elif c=='MORA':cover*=smooth((n-.125)/.21)*smooth((102-l)/60)*.8
  elif c=='LAVO':cover*=smooth((n-.085)/.21)*smooth((142-l)/55)
  else:cover*=smooth((n-.02)/.18)
  thick=smooth((d-4.95)/3.1)
  cover*=thick*smooth((1.35-grade)/.6)
  if c in ['ROMO','ACAD','YOSE','MORA']:cover*=.56
  # Keep long views across meadows and the lake, with clusters grown at real canopy sites.
  chance=cover*np.interp(d,[0,30,105,250,500,1100,1400],[.78,.68,.35,.20,.113,.044,.008])
  # Thin dense stands separately near the camera to avoid forest walls.
  near=d<25.
  chance[near]*=min(1.,440./max(1.,chance[near].sum()))
  mid=(d>=25.)&(d<90.)
  chance[mid]*=min(1.,1330./max(1.,chance[mid].sum()))
  yes=np.where(rng.random(x.size)<chance)[0]
  yes=yes[np.argsort(d[yes])[:21300]]
  x,z,d,n,h,grade,cover=[a[yes] for a in (x,z,d,n,h,grade,cover)]
  low,high={'ACAD':(7,23),'REDW':(47,102),'OLYM':(21,57),'SUCR':(5,12),'YELL':(10,30),'YOSE':(18,48),'MORA':(9,28)}.get(c,(14,39))
  size=low+(high-low)*np.clip(.3*cover+.70*rng.random(x.size),0.,1.)
  seed=rng.random(x.size)
  return np.column_stack([M*x,M*h-np.minimum(3.,.07+grade*.65),M*z,size,d*M,seed,n,np.minimum(1,grade)])
 trees=scatter()
 (root/'grove.dat').write_bytes(asfloats(trees))
 # Georeferenced outcrop/flower clumps on both verges. Samples follow the actual terrain cut.
 anchor=[]
 for j in range(10):
  ids=np.arange(j%3,len(st),4 if j<3 else 9)
  across=rng.uniform(4.18,7.0,len(ids)) if j<3 else rng.uniform(6.7,33.,len(ids))
  across*=rng.choice([-1,1],len(ids))
  u,v=(road[ids][:,[0,2]]+right[ids]*across[:,None]+rng.normal(0,.37,(len(ids),2))).T
  y,d=graded(u,v)
  n,l,_=tex(u,v)
  mask=(d>4.13)&(y+baseline>lake.get(c,-1000)+.14)
  anchor.append(np.c_[u*M,y*M,v*M,d*M,n,l/255.,rng.random(u.size),rng.random(u.size)][mask])
 anchors=np.vstack(anchor)
 (root/'edge.dat').write_bytes(asfloats(anchors))
 meta=dict(code=c,datum=baseline,origin=origin,crs=geo['crs'],rail=rails,rows=rows,length_gps=length,grid_offset=shift,length_m=round(float(dist[-1]/M),2),scale=M,rise_m=round(float(alt.max()-alt.min()),2),lake=lake.get(c,-9999),estimated_s=round(float(tm[-1]),3),trees=len(trees),sectors=[round(float(st[np.argmin(abs(tm-t))]),2) for t in np.linspace(0,tm[-1],8,endpoint=False)])
 (root/'profile.dat').write_text(json.dumps(meta,ensure_ascii=False))
 # Separation test outside 25m along the path.
 ids=np.arange(0,len(track),5);idx=cKDTree(track[ids][:,[0,2]])
 pairs=idx.query_pairs(17.,output_type='ndarray')
 pairs=pairs[(abs(pairs[:,0]-pairs[:,1])>16)&(abs(pairs[:,0]-pairs[:,1])<len(ids)-16)]
 m=np.linalg.norm(track[ids[pairs[:,0]],:]-track[ids[pairs[:,1]],:],axis=1).min() if len(pairs) else 99.
 print(c,'race',meta['length_m'],'time',meta['estimated_s'],'max curve',round(max(abs(k)),3),'slope',round(abs(np.gradient(track[:,1])).max()*2,3),'narrow',round(m,2),'foliage',len(trees),sum(trees[:,4]<40),'tiles',len(tiles),'sec',round(time.time()-start,2),flush=True)
if __name__=='__main__':
 for name in sys.argv[1:]:build(name)

import sys,os
os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0,'libs')
import numpy as np
from scipy.ndimage import gaussian_filter,maximum_filter,map_coordinates
from scipy.spatial import cKDTree
from scipy.spatial.transform import Rotation
rng=np.random.default_rng(848)
H=np.load('dem/hidden.npy')[1549:2549,1548:2548].astype('f')
r=np.load('ortho/rgb.npy')[2000:3000,:1000,0].astype('f')/255.
veg=np.load('ortho/ndvi.npy')[2000:3000,:1000].astype('f')
y,x=np.gradient(gaussian_filter(H,1))
slope=np.hypot(x,y)
shelf=H-gaussian_filter(H,6.5)
relief=maximum_filter(slope,7)
edge=gaussian_filter(slope,2)
def sample(a,p):return map_coordinates(a,[499.5-p[:,1],499.5+p[:,0]],order=1,mode='nearest')
road=[np.loadtxt(f+'.csv',delimiter=',',skiprows=1)[:,1:3]-[576500,3764100] for f in ['line','sand','jump']]
trees=[cKDTree(a) for a in road]
lines=[np.loadtxt(f+'.csv',delimiter=',',skiprows=1) for f in ['line','sand','jump']]
record=[]
def add(p,w,h,b,yaw,flaw=0.):
 z=sample(H,p)
 # Fit every small stone to the graded surface rather than leaving it at
 # the pre-cut lidar elevation. Recess tall walls slightly into their ledge.
 for j,tree in enumerate(trees):
  d0,idx=tree.query(p)
  row=lines[j][idx]
  dip=np.clip(1-(d0-(4.28 if j==0 else 3.0))/(3.64 if j==0 else 2.4),0,1)
  dip=dip**2*(3-2*dip)
  plane=row[:,3]-.21
  adj=dip*(plane-z)
  z+=np.where(adj<0,adj,adj*.6)
 z-=h*np.clip(sample(slope,p)*.28,0,.27)

 n=len(z)
 pitch=rng.uniform(-.24,.24,n)
 roll=rng.uniform(-.4,.4,n)
 rot=Rotation.from_euler('yxz',np.column_stack([yaw,pitch,roll])).as_matrix()
 d=np.stack([t.query(p)[0] for t in trees])
 keep=np.min(d-[ [4.5],[2.96],[2.9]],axis=0)
 w=np.minimum(w,np.maximum(0.,keep)*.825)
 shape=np.column_stack((w,h,b))
 rot*=shape[:,None,:]
 dist=d.min(axis=0)
 center=np.column_stack((p[:,0],z-1270+h*(rng.uniform(-.42,.05,n)+flaw),-p[:,1]))
 color=np.clip(.5+.45*(sample(r,p)-.55)+.12*sample(shelf,p)+rng.normal(0,.10,n),.15,.98)
 file=np.column_stack((np.concatenate([rot,center[:,:,None]],axis=2).reshape(-1,12)*1.62,color,rng.random(n),rng.random(n),dist))
 mask=(keep>.23)&(w>.14)&(np.maximum.reduce((b,w,h*.5))<keep*.95)&(dist<np.where(h>1.8,540,178))
 record.append(file[mask])
for length,scale,mode in [(8.4,9.7,0),(4.,5.5,1),(2.,3.3,2),(.7,1.45,3)]:
 # Candidate areas from slope, relief and visible rock in the aerial survey.
 field=shelf/length+.48*edge+1.66*(r-.47)-np.maximum(veg-.04,0)*2.
 noise=rng.random(H.shape,dtype=np.float32)
 region=gaussian_filter(field,length*.23)+noise*.53
 sel=(maximum_filter(region,int(scale))==region)&(edge>(.41 if mode<2 else .18))&(field>.09)
 if mode==3:sel&=(noise>.94)
 iy,ix=np.where(sel)
 pts=np.column_stack((ix-499.5,499.5-iy))+rng.uniform(-.38,.38,(len(iy),2))
 ledge=np.clip(shelf[iy,ix]/length,-.66,.8)
 w=length*rng.uniform(.4,.96,len(iy))
 height=length*rng.uniform(.35,1.,len(iy))*(1.-.43*ledge)
 b=w*rng.uniform(.46,1.05,len(iy))
 yaw=np.arctan2(-y[iy,ix],x[iy,ix])+rng.normal(0.,.42,len(iy))
 add(pts,w,height,b,yaw,-.24)
 # Correlated split faces and toppled slabs.
 if mode==1 or mode==0:
  keys=rng.random(len(iy))<.61
  p=pts+np.column_stack((np.cos(yaw),np.sin(yaw)))*w[:,None]*1.45
  add(p[keys],w[keys]*.76,height[keys]*.94,b[keys]*.93,yaw[keys],-.15)
# Low talus, little attendant pieces and isolated stones below the walls.
for i,v in enumerate(road):
 step=4 if i==0 else 3
 n=len(v[::step])
 for side in [1,-1]:
  for j in range(5 if i==0 else 2):
   hd=np.gradient(v[::step],axis=0)
   hd=hd/np.linalg.norm(hd,axis=1)[:,None]
   p=v[::step]+(hd[:,::-1]*[1,-1])*side*(rng.exponential(4.,n)[:,None]+(3.95 if i==0 else 2.97))
   rock=sample(relief,p)
   w=np.minimum(3.4,rng.lognormal(-.51,.83,n)*(.5+.84*rock))
   add(p,w,w*rng.uniform(.38,1.34,n),rng.uniform(.56,.89,n)*w,rng.random(n)*6.28)
# Art-directed formation on the new island at the north split.
pts=np.array([[-72,133],[-71,139],[-77,139],[-65,135],[-74,145],[-63,132],[-75,130],[-71,136]],float)
add(pts,np.array([4.6,5.8,3.4,3.3,3.7,2.,2.,3.6]),np.array([5,7,5,3,3.7,3,2.5,6.9]),np.array([4.,5.,3.4,3.,3.,1.4,2.,4.]),rng.random(len(pts))*.41,.34)
out=np.concatenate(record)
out.astype('<f4').tofile('../granite.dat')
print(out.shape,[len(x) for x in record])

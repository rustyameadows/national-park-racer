import numpy as np,os,sys,struct
from pathlib import Path
os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0,'libs')
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates,gaussian_filter1d,gaussian_filter
out=Path('../')
course=np.load('course.npy')
u,e,n,h,g=course.T
m=1.62
E0,N0=576500,3764100
def raw(name,x):x.astype('<f4').tofile(out/name)
dem=np.load('dem/hidden.npy')
shadegrid=np.load('sky.npy')
ndvi=np.load('ortho/ndvi.npy')
rgb=np.load('ortho/rgb.npy')[:,:,0].astype('f')/255.
raw('elevation.dat',dem[1449:2649,1448:2648])
xy=np.column_stack((e[:-1],n[:-1]))
tree=cKDTree(xy)
def direction(pts):
 diff=(np.roll(pts,-2,axis=0)-np.roll(pts,2,axis=0))
 return diff/np.linalg.norm(diff,axis=1)[:,None]
dir=direction(xy)
yaw=np.arctan2(dir[:,0],dir[:,1])
cur=gaussian_filter1d(np.angle(np.exp(1j*(np.roll(yaw,-1)-np.roll(yaw,1))))/(u[2]-u[0]),2.2,mode='wrap')
curve=gaussian_filter1d(np.tanh(cur*21),5,mode='wrap')
bank=-curve*.108
raw('trace.dat',np.column_stack((np.array([e[:-1]-E0,h[:-1]-1270,N0-n[:-1]]).T*m,g[:-1],curve,cur,np.zeros_like(cur)+u[-1])))
print('Geom',len(g),max(abs(cur)),u[-1],flush=True)
additions=[]
for key in ['sand','jump']:
 rows=np.loadtxt(key+'.csv',delimiter=',',skiprows=1)
 sp,ex,ny,hz,gz=rows.T
 coords=rows[:,1:3]
 # Blend all merges to the nearest point on the banked main track.
 near,ix=tree.query(coords)
 side=np.sum((coords-xy[ix])*dir[ix][:,::-1]*[1,-1],axis=1)
 along=np.sum((coords-xy[ix])*dir[ix],axis=1)
 plane=h[ix]+np.tan(bank[ix])*side+along*np.gradient(h)[ix]*m/.5
 factor=np.clip((near-3.58)/3.6,0,1)
 hz=plane+(hz-plane)*factor**2*(3.-2.*factor)
 vel=np.gradient(coords,axis=0)
 mag=np.linalg.norm(vel,axis=1)
 unit=vel/mag[:,None]
 yaw=np.unwrap(np.arctan2(unit[:,0],unit[:,1]))
 curv=gaussian_filter1d(np.gradient(yaw)/(mag*m),5)
 ratio=np.clip(mag*m/.5,.25,1.12)
 progress=(gz-926)/(969-926)
 ramp=np.where(gz<926,np.maximum(0,(gz-913)/13)**2*2.05,0.) if key=='jump' else gz*0.
 hover=np.where((gz>=926)&(gz<969),2.05*(1-progress)+4*progress*(1-progress)*6.35,0.) if key=='jump' else gz*0.
 raw(key+'.dat',np.column_stack([sp,(ex-E0)*m,(hz-1270)*m+ramp+hover,(N0-ny)*m,gz,ratio,curv,ramp+hover]))
 valid=((gz<926)|(gz>=969)) if key=='jump' else gz>0
 additions.append((cKDTree(coords[valid]),hz[valid],gz[valid],key))
def sam(a,y,x):
 return map_coordinates(a,[y,x],order=1,mode='nearest')
def shade(X,Y,level):
 original=sam(dem,3766148.5-Y,X-574452.5)
 delta=0.
 score=1.
 rr=sam(rgb,3766599.5-Y,X-576000.5)
 fg=sam(ndvi,3766599.5-Y,X-576000.5)
 # Outside NAIP footprint use surface relief only.
 outside=(Y<3762601)|(X<576001)|(X>579998)|(Y>3766598)
 rr=np.where(outside,.65,rr)
 fg=np.where(outside,.03,fg)
 if level==0:
  points=np.column_stack((X.ravel(),Y.ravel()))
  dist,ix=tree.query(points)
  q=np.sum((points-xy[ix])*dir[ix][:,::-1]*[1,-1],axis=1)
  fwd=np.sum((points-xy[ix])*dir[ix],axis=1)
  def ease(x):
   t=np.clip(x,0,1)
   return t*t*(3.-2.*t)
  plane=h[ix]+np.tan(bank[ix])*q+fwd*np.gradient(h)[ix]*m/.5
  # Dig only at the course surface. Smooth the shoulder into the real slopes.
  weight=1-ease((dist-4.28)/np.where(original.ravel()>plane+9.,1.92,3.64))
  delta=(weight*(plane-.165-original.ravel())).reshape(X.shape)
  score=1.-weight.reshape(X.shape)
  for kdt,zs,gs,kind in additions:
   sep,ix2=kdt.query(points)
   close=1.-ease((sep-3.)/2.4)
   bridge=close*(zs[ix2]-.24-original.ravel())
   delta=np.where((sep<3.2)&(dist<4.3),np.minimum(delta.ravel(),bridge),np.where(close>weight,bridge,delta.ravel())).reshape(X.shape)
   score=np.minimum(score,1.-close.reshape(X.shape))
 height=original+delta
 occlusion=sam(shadegrid,3766148.5-Y,X-574452.5)
 mark=np.stack([rr,np.clip((fg-.025)*4.6,0.,1.),occlusion,score+X*0],axis=-1)
 return height,mark
# Same sample positions along adjacent tile edges. Coarser grids are
# tucked into the perimeter of the previous ring by a short vertical hem.
outf=open(out/'mesh.dat','wb')
def store(verts,normals,colors):
 rows,cols=verts.shape[:2]
 outf.write(struct.pack('<ii',rows,cols))
 outf.write(verts.astype('<f4').tobytes())
 outf.write(normals.astype('<f4').tobytes())
 outf.write(colors.astype('<f4').tobytes())
count=[0]*5
for j in range(-11,14):
 for i in range(-12,13):
  x=E0+i*96
  y=N0+j*96
  b=np.array([x+48.,y-48.])
  mind=np.linalg.norm(xy-b,axis=1).min()
  level=0 if mind<112. else (1 if mind<280. else 2 if mind<560 else 3)

  step=[.5,1,2,4][level]
  ar=np.arange(-step,96+1.5*step,step)
  X,Y=np.meshgrid(x+ar,y-ar)
  H,col=shade(X,Y,level)
  zv,xv=np.gradient(H,step)
  norm=np.stack([-xv,np.ones_like(xv),-zv],axis=2)
  norm/=np.linalg.norm(norm,axis=2,keepdims=True)
  vtx=np.stack((X-E0,H-1270,N0-Y),axis=2)*m
  store(vtx[1:-1,1:-1],norm[1:-1,1:-1],col[1:-1,1:-1])
  ring=np.r_[1:len(ar)-2]; end=ring*0+len(ar)-2; one=ring*0+1
  ids=(np.r_[one,ring,end,end-ring,[1]],np.r_[ring,end,end-ring,one,[1]])
  side=vtx[ids]
  store(np.stack((side,side-[0,m*step*3.8,0])),np.stack([norm[ids]]*2),np.stack([col[ids]]*2))
  count[level]+=1
print(count,outf.tell(),flush=True)

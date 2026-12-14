import sys,os,json
os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0,'libs')
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d as gf,map_coordinates, median_filter
from dem.projection import project,lonlat
from scipy.interpolate import CubicSpline
def calc(points):return np.r_[0,np.cumsum(np.linalg.norm(np.diff(points,axis=0),axis=1))]
base=np.array([576500.,3764100.])
src=np.array([project(*p) for p in json.load(open('hidden-valley.geojson'))['features'][0]['geometry']['coordinates']])
D=calc(src)
dem=np.load('dem/jtree.npy')
def height(xy):return map_coordinates(dem,[3766599.5-xy[:,1],xy[:,0]-576000.5],order=1)
M=1.62
q=np.linspace(0,D[-1],int(D[-1]*5),endpoint=False)
xy=np.stack([np.interp(q,D,v) for v in src.T],axis=1)
chain=q.copy()
def resample(xy,chain,sep):
 arc=calc(np.vstack((xy,xy[0])))
 z=np.linspace(0,arc[-1],round(arc[-1]/sep),endpoint=False)
 return np.stack([np.interp(z,arc,np.r_[v,v[0]]) for v in xy.T],axis=1),np.interp(z,arc,np.r_[chain,D[-1]])
def curvature(xy):
 grad=(np.roll(xy,-1,axis=0)-np.roll(xy,1,axis=0))*.5
 norm=np.linalg.norm(grad,axis=1);hd=np.arctan2(grad[:,0],grad[:,1])
 return np.angle(np.exp(1j*(np.roll(hd,-1)-np.roll(hd,1))))*.5/norm
xy=gf(xy,21,axis=0,mode='wrap')
for j in range(3):
 xy,chain=resample(xy,chain,.25)
 k=gf(np.clip((np.abs(curvature(xy))-.047)/.05,.13,1),20,mode='wrap')
 xy+=(gf(xy,16,axis=0,mode='wrap')-xy)*k[:,None]
xy,chain=resample(xy,chain,.25)
raw=height(xy)
fwd=np.roll(xy,-1,axis=0)-np.roll(xy,1,axis=0)
radial=fwd[:,::-1]*[2.,-2.]
trough=np.min([height(xy+radial*k) for k in np.arange(-2.,2.01,.5)],axis=0)
alt=gf(np.minimum(median_filter(raw,size=19,mode='wrap'),trough+2.),22,mode='wrap')
xyz=np.column_stack((xy,alt));arc=calc(np.vstack((xyz,xyz[0])))
q=np.linspace(0,arc[-1],round(arc[-1]*M*2)+1)
arr=np.array([np.interp(q,arc,np.r_[v,v[0]]) for v in xyz.T]).T
station=np.interp(q,arc,np.r_[chain,D[-1]])
sample=np.column_stack([q*M,arr,station])
def write(s,a):np.savetxt(s+'.csv',a,fmt='%.5f',delimiter=',',header='d,E,N,h,gps_m',comments='')
write('line',sample);np.save('course.npy',sample)
print('Length, game, peak, low, ascent, max grade, max curve',arc[-1],q[-1]*M,alt.max(),alt.min(),np.maximum(np.diff(alt),0).sum(),np.abs(np.gradient(alt)*4).max(),np.abs(curvature(xy)).max())
fullsrc=np.stack([np.interp(np.arange(0,D[-1],.3),D,v) for v in src.T],axis=1)
for left,right in [(xy,fullsrc),(fullsrc,xy)]:
 gaps,ids=cKDTree(right).query(left)
 print('dist mean, 90 95 max',gaps.mean(),np.percentile(gaps,[90,95,100]))
# Two purpose-built game lines, parameterized by the corresponding main-line station.
for name,low,high,controls in [('sand',538,690,[[-53,129],[-68,116],[-82,105]]),('jump',895,1002,[[-159,-36],[-139,-42],[-120,-50]])]:
 idx=np.where((station>=low)&(station<=high))[0];a,b=idx[[0,-1]]
 orig=sample[idx].copy();d=orig[:,0]
 knots=np.vstack([arr[a,:2],base+controls,arr[b,:2]])
 tangent=lambda i:(arr[i+2,:2]-arr[i-2,:2])/np.linalg.norm(arr[i+2,:2]-arr[i-2,:2])
 spl=CubicSpline(calc(knots),knots,bc_type=((1,tangent(a)),(1,tangent(b))))
 p=np.linspace(0,spl.x[-1],900)
 result=spl(p)
 length=calc(result)
 ease=lambda t:np.clip(t,0,1)**2*(3.-2.*np.clip(t,0,1))
 # Match the end tangents, then reparameterize by arc length.
 fact=(d[-1]-d[0])/M
 progress=(d-d[0])/M; t=progress/fact
 path=progress-(fact-length[-1])*ease(t)
 sub=np.stack([np.interp(path,length,u) for u in result.T],axis=1)
 blend=ease(np.minimum(progress,fact-progress)/9)
 sub=orig[:,1:3]+blend[:,None]*(sub-orig[:,1:3])
 orig[:,1:3]=sub;dist=cKDTree(arr[:,:2]).query(sub)[0]*M
 z=gf(height(sub),12,mode='nearest')
 if name=='jump':
  z=np.interp(t,[0,.22,.73,1],[z[0],max(z[:50].mean(),z[45]),z[-44],z[-1]])
  z=gf(z,10,mode='nearest')
 orig[:,3]+=(z-orig[:,3])*ease((dist-4)/8)
 print(name,d[0],d[-1],calc(sub)[-1], 'max offset',np.max(dist))
 write(name,orig)
 for r in range(0,len(sub),30):print(*np.round(np.r_[orig[r,4],sub[r]-base,orig[r,3],dist[r]],1))

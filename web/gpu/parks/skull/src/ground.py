"""Editable ground form and route fitting. Individual boulder crowns are always separate meshes."""
from journey import *
from scipy.ndimage import distance_transform_edt
from scipy.interpolate import RectBivariateSpline
import time
# 85 by 80 squares of 16 metres
x0,z0=-1056,-320
W,H=1344,1216
DX=.5
X=np.arange(x0,x0+W+DX,DX,dtype='f4');Z=np.arange(z0,z0+H+DX,DX,dtype='f4')
XW=len(X);ZH=len(Z);size=(ZH,XW)
def smooth(x):
 t=np.clip(x,0,1)
 return t*t*(3-2*t)
def grade(g,v):
 return map_coordinates(g,[(v[...,1]-z0)/DX,(v[...,0]-x0)/DX],mode='nearest',order=1)
def nearest(seg,span):
 tree=cKDTree(seg[:,:2]);n=len(seg)
 index=np.full(size,n,dtype='i4');dist=np.full(size,span+1,dtype='f4')
 # Query bounded rectangles in 32m blocks. Do no work for the open desert.
 cells=np.unique(((seg[:,:2]-[x0,z0])//32).astype(int),axis=0)
 for east,south in cells:
  x,y=east*64,south*64
  left,top=max(0,x-span*2),max(0,y-span*2)
  right,bottom=min(XW,x+64+2*span),min(ZH,y+64+2*span)
  if right<=left or bottom<=top:continue
  sl=np.s_[top:bottom,left:right]
  if np.all(index[sl]!=n):continue
  cover=np.stack(np.meshgrid(X[left:right],Z[top:bottom]),-1)
  ids=tree.query(cover,distance_upper_bound=span,workers=1)
  index[sl]=np.minimum(ids[1],n-1);dist[sl]=np.minimum(ids[0],span+1)
 index[index==n]=0
 return index,dist
def shoal(s):return .15*np.sin(s*1.71)+.09*np.sin(s*.47)+.062*np.sin(s*.33+.83)+.039*np.sin(s*2.16+.49)
def half(s):return 1.716+.14*np.cos(.048*s)+.116*np.sin(.136*s)+.18*np.sin(.014*s)+.052*np.sin(.76*s)
def build():
 stamp=time.monotonic()
 path=np.concatenate(walks)
 # Pack sand 3.0–4.1 m across in most places. The easements below remove rocky grade spikes.
 routing=base
 h=line_h.copy()
 for a,b,margin in [(2428.,2488.,8.2),(1682.,1727.,4.1),(2535.,2634.,3.7),(702.,765.,3.75)]:
  filt=gaussian_filter1d(h,margin/.4)
  h=h+smooth(np.minimum(L-a,b-L)/16)*(filt-h)
 path[:len(walks[0]),2]=h[trail_mask]
 wid=half(L)[trail_mask]
 # Leave shoulder room at the base of the steps opposite the theatre.
 neck=np.linalg.norm(walks[0][:,:2]-[-185.9,526.48],axis=1)
 wid+=(1.14-wid)*smooth((13.-neck)/6.)
 widths=np.concatenate([wid,np.full(len(walks[1]),1.29),np.full(len(walks[2])+len(walks[3]),1.28)])
 ip,dp=nearest(path,24)
 hy=path[:,2].astype('f')[ip]
 ht=widths.astype('f')[ip]
 # Centreline, dune distances and asymmetric turnout width.
 paved=np.concatenate([boulevard,*camp_roads])
 ik,dk=nearest(paved,26)
 lot=np.hypot(*((boulevard[:,:2]-entrance).T))
 margin=np.r_[3.81+smooth((63.-lot)/21)*3.07,np.concatenate([margins(k,len(m))for k,m in enumerate(camp_roads)])]
 road_width=margin.astype('f')[ik]
 av=paved[:,2].astype('f')[ik]
 # Covering apron around the junction eases the turn into the campground.
 jct=np.hypot(X[None,:]+772.42,Z[:,None]-624.71)
 road_width+=1.618*smooth((13-jct)*.125)
 roadS=dk-road_width
 # Preserve the original gravel pullouts and hard shoulders. Center lines only on Park Boulevard.
 center=(np.where((ik<len(boulevard))&(jct>5.3),dk,-dk-1.0)).astype('f')
 bed=np.loadtxt('art/floor.txt')
 assert bed.shape==(17,19)
 hills=RectBivariateSpline(-300.+np.arange(17)*75,-1050+np.arange(19)*75,bed)(Z,X).astype('f')
 elev=hills
 def sculpt(cx,cz,rx,rz,degrees,gain):
  nonlocal elev
  r=max(rx,rz)*1.6
  iz=slice(max(0,round((cz-z0-r)/DX)),min(ZH,round((cz-z0+r)/DX)))
  ix=slice(max(0,round((cx-x0-r)/DX)),min(XW,round((cx-x0+r)/DX)))
  xx,zz=X[ix][None,:]-cx,Z[iz][:,None]-cz
  sn,cs=np.sin(np.radians(degrees)),np.cos(np.radians(degrees))
  radius=((xx*cs+zz*sn)/rx)**2+((zz*cs-xx*sn)/rz)**2
  elev[iz,ix]+=smooth(1.-radius*.502)*gain
 # Sand fans, drainage seams and saddles under named stone families.
 for cmd in [
   (18,-9,41,17,-34,-.41),(39,-14,17,12,-39,.77),(56,-12,19,21,-30,.83),(80,14,41,35,-41,2.),
   (-32,51,37,12,-39,-.58),(-102,154,64,23,-52,1.26),(-43,140,52,44,-45,3.),
   (-123,248,57,22,-32,1.67),(-249,338,70,44,-55,2.),(-195,336,33,63,-43,1.),
   (-290,386,84,11,-61,-1.16),(-297,518,67,33,-44,-1.49),(-215,471,56,23,38,2.92),
   (-160,502,46,52,42,3.2),(-203,548,52,18,8,-.85),(-398,580,82,26,54,-.89),
   (-342,534,38,92,-25,1.19),(-483,673,60,63,-21,-.68),(-635,614,71,33,-33,1.2),
   (-714,632,29,16,37,1.37),(-686,493,65,44,-44,1.5),(-725,454,70,60,-48,2.8),
   (-636,402,69,27,31,1.37),(-571,392,49,18,-43,-2.58),(-583,319,67,31,-33,3.41),
   (-608,281,58,31,28,3.),(-645,190,119,68,52,3.5),(-557,190,74,58,-43,-1.85),
   (-458,129,96,28,-54,-1.2),(-382,75,120,20,-12,-1.42),(-264,86,86,34,-30,-1.91),
   (-170,22,36,19,-26,-1.34),(-117,-43,38,51,-43,1.38),(-88,-74,32,28,0,.78),
   (-31,-29,42,13,-36,-.74),(-5,-56,69,25,-49,-.16)]:
  sculpt(*cmd)
 # Sand swells and granular relief at metres and decimetres. Only small-scale details use noise.
 rng=np.random.default_rng(469)
 noise=np.zeros(size,'f')
 for period,amp in [(19.,.461),(6.91,.237),(2.34,.091),(1.031,.052),(.55,.026)]:
  tmp=rng.normal(0,amp,(int(H/period)+6,int(W/period)+6)).astype('f')
  step=DX/period
  for i in range(0,ZH,384):
   noise[i:i+384]+=map_coordinates(tmp,np.meshgrid(2+np.arange(i,min(i+384,ZH))*step,2+np.arange(XW)*step,indexing='ij'),order=3)
 # At an actual junction use the road's grade before easing to the footpath.
 rw=smooth(1.-(dk-road_width+.21)*.067)
 slope=smooth((16.-dp)/15.)
 w=smooth((10.-dp)/8.6)
 ground=elev+noise
 ground+=slope*np.clip(hy-ground,-3,3)
 ground+=(hy-ground)*w
 foot=dp-ht
 # Smooth cross-section rises at the margins but never creates tall berms.
 ground+=.085*smooth((foot+1.33)*.93)*(1.-smooth((foot-.46)*.66))
 ground+=.036*(1.-smooth((foot+.5)/1.51))*np.sin(X[None,:]*.914+Z[:,None]*1.49)
 ground+=rw*(av-ground)
 gravel=1.-smooth((roadS-.19)/1.93)
 ground+=gravel*(av+.035-.08*dk/np.maximum(1.,road_width)-ground)
 # Unify the two halves of the parking crossing. Avoid centimeter seams from sample indexing.
 ground=gaussian_filter(ground,.73)
 ink=np.where(roadS<.24,2,np.where(foot<.2,1,0)).astype('u1')
 export=np.stack([ground,foot,roadS,center,dp,dk],-1).astype('f4')
 np.save('dist/desert.npy',export)
 from courtyard import yard
 yard()
 ground=load()[:,:,0]
 # 120 Hz wheel queries and rendered map use the same heights.
 print('range',ground.min(),ground.max(),'prepared',time.monotonic()-stamp,flush=True)
 b=grade(ground,base)
 np.save("dist/route.npy",np.column_stack([base[:,0],b,base[:,1]]))
 print('profile',np.percentile(abs(np.gradient(b,L)),[50,90,99,100]),'incline',np.sum(np.maximum(0,np.diff(b))))
 print('big deviations',[(int(L[i]),round(float(b[i]),2),round(float(h[i]),2))for i in np.where(abs(b-h)>1.)[0][::4]][:24])
def load():
 return np.load("dist/beds.npy",mmap_mode='r')
if __name__=='__main__':build()

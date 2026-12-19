"""Seamless physical surface maps and packing for both renderers."""
import sys,os
import numpy as np
from scipy.ndimage import map_coordinates,gaussian_filter as blur
from scipy.spatial import cKDTree
from pathlib import Path
from PIL import Image
rng=np.random.default_rng(33121);size=1024
z,x=np.mgrid[:size,:size].astype('f')
def noise(n,a=1,disturb=None):
 y0,x0=(z,x) if disturb is None else (z+disturb[1],x+disturb[0])
 v=rng.standard_normal((n,n)).astype('f')
 v=map_coordinates(v,[y0*n/size,x0*n/size],order=3,mode="grid-wrap")
 return (v-v.mean())/v.std()*a
def cells(n,uv):
 centers=rng.random((n,2))*size
 q=np.stack(uv,-1)%size
 d,i=cKDTree(centers,boxsize=size).query(q,k=2,workers=5)
 return d[:,:,0].astype('f'),(d[:,:,1]-d[:,:,0]).astype('f'),i[:,:,0]
def sat(v):return np.clip(v,0,1)
def smooth(v):
 t=sat(v);return t*t*(3-2*t)
def smoothn(v):return blur(v,.66,mode='wrap')
def fmt(v):return np.rint(sat(v)*255).astype('u1')
def make():
 # The red and green channels describe exfoliation and flecks of mica.
 warp=[noise(6,22)+noise(24,5)+noise(93,1.4)+noise(408,.6) for _ in range(2)]
 vein=noise(14,1,warp);chips=noise(67,.52,warp)+noise(173,.43)+noise(408,.33)
 stone=.58*noise(7,1,warp)+.4*vein+chips*.43
 ds,joint,i=cells(19,[x+warp[0],z+warp[1]])
 wet=sat(.46+.34*noise(7)+.22*noise(23))
 hue=rng.uniform(-1,1,19)[i]
 split=(1-smooth(joint/(1.24+sat(.72+vein)*7.8)))*wet
 ox=(1-smooth(joint/36))*wet
 cleft=(1-smooth(joint/2.7))*wet
 plate=noise(37,1,warp)-vein*.26+.23*chips
 crumb=sat(plate*4)*sat(.4+noise(6))
 quartz=sat(.8*noise(211)+.4*noise(149)+.26*chips-.64)
 mica=sat(.96*noise(536)+.38*chips-.82)
 pit=sat(-.85-noise(212)+.32*noise(379))
 sand=noise(1024)
 h0=fmt(.53+.096*stone+.031*hue+.053*crumb-.138*ox-.22*split-.116*cleft+.047*quartz-.046*pit+.013*sand)
 g0=fmt(.503+.061*stone+.05*chips+.032*hue-.12*ox-.21*split-.21*cleft+.206*quartz-.177*mica-.075*pit+.049*sand)
 # Stones varying in size sit in a fine matrix. Grit collects at their margins.
 warp=[noise(28,3.)+noise(118,.94)+noise(528,.35) for _ in range(2)]
 h=np.zeros_like(z);t=np.zeros_like(z);s=noise(4)*.48+noise(16)*.3+noise(55)*.26
 for count,density,lo,hi,weight in [(810,.24,5.,18.,1),(5900,.4,1.,7.,.64),(35000,.52,.65,3.2,.36)]:
  d,border,ids=cells(count,[x+warp[0]*.64,z+warp[1]*.57])
  radius=rng.uniform(lo,hi,count)[ids].astype('f')
  bias=rng.random(count)[ids].astype('f')
  mask=smooth(8*(density+.17*s-bias))
  rad=sat(1.-d/radius)
  amp=mask*smooth(border*.4)*smooth(rad*2.3)
  w=amp*(.78+.22*rad)
  edge=smoothn(amp)-amp
  tone=rng.uniform(-1.,1.,count)[ids]
  t+=weight*((tone*.19+.016)*w-.54*edge)
  h+=weight*(.53*w+.05*amp*chips-.125*edge)
 h+=.305+noise(80,.026)+noise(212,.028)+noise(384,.031)+sand*.024
 grain=fmt(.417+s*.062+.064*sand+.052*chips+.58*(h-.3)+t)
 data=np.stack([h0,g0,fmt(h),grain],-1)
 data.tofile('bake/stone.dat')
 for k,a in [('joint',h0),('mineral',g0),('grit',fmt(h)),('dust',grain)]:
  Image.fromarray(a).resize((384,384)).save('figures/'+k+'.png')
def layer(t):
 here=Path('bake')/t
 m=np.fromfile(here/'field.f32','f').reshape(2,1024,1024,8)
 assert np.isfinite(m).all()
 _,a,b,c,x0,z0,side,y0,y1=map(float,(here/'bake.in').read_text().split())
 # A cross bilateral filter at each shelf preserves sky changes at sharp rock edges.
 layers=[]
 for arr in m:
  u=np.zeros_like(arr);weight=np.zeros((size,size,1),'f')
  for dz in range(-2,3):
   for dx in range(-2,3):
    shift=np.roll(arr,(dz,dx),(0,1))
    w=np.exp(-(dz*dz+dx*dx)*.374-abs(shift[:,:,5]-arr[:,:,5])*.71-abs(shift[:,:,3]-arr[:,:,3])*2.73)[:,:,None]
    weight+=w
    u+=shift*w
  v=u/weight
  layers.append(fmt(np.dstack([np.sqrt(v[:,:,:3]*np.array([1.32,1.75,2.2],'f')),v[:,:,3]])))
 ground,top=m
 ao=.45*blur(ground[:,:,4],.75)+.55*ground[:,:,4]
 sun=.26*blur(ground[:,:,6],.76)+.74*ground[:,:,6]
 levels=fmt(np.stack([(ground[:,:,5]-y0)/(y1-y0),(top[:,:,5]-y0)/(y1-y0),ao,sun],axis=-1))
 # Separate auxiliary textures give continuous wrap and derivative-based mip selection.
 result=np.concatenate([np.concatenate(layers,axis=1),np.concatenate([levels,levels],axis=1)],axis=0)
 result.tofile(here/'light.dat')
 Image.fromarray(np.dstack([layers[1][:,:,0],fmt(.65*top[:,:,3]+.35*top[:,:,6]),fmt(top[:,:,3])])).resize((530,530)).save('figures/'+t+'-irr.png')
 print(t,"layers",result.shape,'sky',round(float(top[:,:,3].mean()),3),'occlusion',float(ao.min()))
if __name__=='__main__':
 for k in sys.argv[1:]:
  if k=='maps':make()
  else:layer(k)

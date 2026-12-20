"""Godot tyre/boom collision atlas and non-rendering tour guide."""
from ground import *
from pathlib import Path
import json
root=Path('game/terrain')
# A guided-only visit to the existing lookout before the nature loop. It
# rejoins on the trailhead apron, following the near edge of the pullout.
# It contributes no changes to land, trails, vegetation or collisions.
def opening():
 a=sample(np.vstack([base[0],base[5],base[9],viewpath[1:-1],
   [18.81,-35.44],[17.9,-36.01],[16.42,-36.33],[15.21,-36.12],
   [10.14,-32.51],[4.11,-28.31],[-.21,-24.57],[-1.02,-23.25],
   [-1.42,-21.94],[-.25,-19.72],[1.46,-17.94],base[0]]),.2,.854,True)
 return a
def skywalk():
 a=opening();n=len(a)-1
 d=leng(a);length=d[-1]
 t=np.roll(a[:-1],-4,axis=0)-np.roll(a[:-1],4,axis=0)
 turn=np.abs(np.gradient(np.unwrap(np.arctan2(t[:,0],-t[:,1])),length/n))
 speed=np.minimum(6.4,1.137/(turn+.0021))
 speed=np.clip(speed,1.71,np.interp(d[:-1],[0,12,20,27,33,41,48,60,70,81,92,101],[5.1,5.1,4.1,2.4,2.18,2.2,4.13,6.,5.4,6.71,5.2,5.1]))
 for i in range(1,48):speed=np.minimum(speed,(np.roll(speed,-i)**2+2*3.41*(length/n*i))**.5)
 speed=gaussian_filter1d(speed,2.28,mode='wrap').astype('f4')
 np.column_stack([a[:-1],d[:-1]]).astype('<f4').tofile(root/'look.dat')
 speed.tofile(root/'slow.dat')
 print('approach',round(length,2),'m',len(speed),'points',round(np.sum(length/n/speed),1),'sec')
 return a
def bake():
 a=load();f=a[:,:,0]
 np.rint(f*128).astype('<i2').tofile(root/'bed.dat')
 hz=np.load('dist/brows.npy',mmap_mode='r')
 t=hz[:-1,:-1]
 # Only tiles carrying geometry require storage. Quantisation is 7.8 millimetres.
 y,x=t.shape[0]//64,t.shape[1]//64
 tile=t.reshape(y,64,x,64).transpose(0,2,1,3)
 full=np.max(tile,axis=(2,3))>-99
 index=np.full((y,x),-1,'i2')
 index[full]=np.arange(np.sum(full))
 index.tofile(root/'lookup.dat')
 np.rint(tile[full]*128).astype('<i2').tofile(root/'cap.dat')
 print('pages',np.count_nonzero(full),'of',len(full.ravel()))
 material=np.select([a[:,:,2]<.08,a[:,:,1]<.0,a[:,:,2]<1.76],[5,1,6],default=0)
 material.astype('u1').tofile(root/'type.dat')
 s=np.column_stack([base,L])
 s[:-1].astype('<f4').tofile(root/'tour.dat')
 p=np.linspace(0,length,len(base))[:-1]
 def diff(dx):
  return (np.roll(base[:-1],-dx,axis=0)-np.roll(base[:-1],dx,axis=0))
 t=diff(3);yaw=np.unwrap(np.arctan2(t[:,0],-t[:,1]))
 turn=np.abs(np.gradient(yaw,.4))
 speed=np.minimum(8.35,1.09/(turn+.0021))
 speed=np.maximum(speed,1.74)
 # Give the driver a chance to take in the distinctive seams and the paired towers.
 for mid,margin,v in [(481.,19.,4.8),(1811.,15.,5.5),(2738.,11.,4.91)]:
  speed=np.minimum(speed,v+.01*np.maximum(.0,np.abs(p-mid)-margin)**2)
 # Braking distance into each bend uses the physics' coasting deceleration.
 for i in range(1,33):speed=np.minimum(speed,(np.roll(speed,-i)**2+2*3.62*(.4*i))**.5)
 speed=gaussian_filter1d(speed,1.14,mode='wrap').astype('f4')
 speed.tofile(root/'pace.dat')
 # The map is traced from the same local coordinate system, no tiles embedded.
 def series(coords,step):
  return np.vstack([coords[::step,:2],coords[-1,:2]]).round(2).tolist()
 # Include drives and the two short Discovery portions.
 from courtyard import path as access_path,path5
 path={'approach':series(skywalk(),4),'walk':series(access_path,4),'distance':length,'loop':series(base,5),'road':series(boulevard,16),'camp':[series(p,8)for p in camp_roads],
       'campIds':[34073900+k for k in street_order],
       'spurs':[series(p,4)for p in [*walks[1:],path5]],'extent':[x0+9,z0+9,x0+W-9,z0+H-9]}
 Path('web/course.json').write_text(json.dumps(path,separators=(',',':')))
 # Contours for Scout's physical map accessory, drawn from the same hand-sculpted field.
 f[::67,::69][:37,:37].astype('f4').tofile('game/materials/survey.dat')
 print('tour',len(s)-1,round(float(length),2),speed.min(),round(float(np.sum(.4/speed)),1),'seconds')
if __name__=='__main__':bake()

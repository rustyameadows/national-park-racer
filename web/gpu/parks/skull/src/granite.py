"""Cut and assemble authored rock shapes. No elevation lookup, scatter or automatic placement.
An entry locates one block by x,z, top elevation, dimensions, long-axis bearing and tilt.
Yaw in plan, measured clockwise from east in our east/south frame. Heights relative to 1316 m.
The artist specifies the beds, mantle, shoulders, gaps, skylights, dikes and washes."""
from dataclasses import dataclass
from quartz import geology
import functools,math
import numpy as np
from form import normals,unit,signed_norm,deg
from pathlib import Path
# Roundness horizontally and vertically, taper, near-brow offset, shoulder shift, inclined joint, corner loss.
chisels={
'round':(2.15,2.19,.085,.038,.047,.0,.067), # water worn
'heel':(2.68,2.46,.212,-.118,.092,.0,.136), # overhung knob
'crown':(2.83,2.29,.123,-.049,.051,.147,.063), # cap
'mitten':(2.29,2.65,-.231,.062,-.075,.0,.071), # attached bulb
'blade':(3.59,3.2,.128,.144,.153,-.148,.204), # tall split fin
'corner':(4.92,4.16,.069,-.049,-.07,.15,.215),
'quoin':(3.98,3.53,-.063,-.044,.045,.0,.169),
'shelf':(3.86,3.96,.085,.06,.03,.091,.139),
'bread':(3.48,2.69,.155,-.162,.069,.0,.189),
'table':(3.64,5.32,.02,-.038,.003,.0,.166),
'sill':(2.93,4.95,-.096,.133,-.012,.0,.071),
'bank':(3.32,3.32,.245,-.084,.102,.0,.146),
'stack':(3.75,3.08,.099,.045,.026,.28,.113),
'bell':(2.24,2.61,.27,.174,-.157,-.26,.073),
'wedge':(2.97,3.61,.16,.383,.034,.122,.314),
'tooth':(2.47,2.13,.219,-.296,.087,-.13,.125),
'foot':(4.11,3.04,.071,-.056,.079,.0,.239),
'dike':(5.26,3.5,.078,.27,-.032,.171,.135)}
@functools.lru_cache(None)
def box(n):
 # One vertex at every joint, including cube corners.
 v=[];f=[];ids={}
 for axis in range(3):
  for side in [-1,1]:
   for i in range(n+1):
    for j in range(n+1):
     point=[0,0,0];point[axis]=side*n;point[(axis+1)%3]=side*(2*i-n);point[(axis+2)%3]=j*2-n
     key=tuple(point)
     if key not in ids:ids[key]=len(ids)
     v.append(ids[key])
     if i and j:
      a,b,c,d=v[-n-3],v[-2],v[-1],v[-n-2]
      if (i+j+axis)%2:f.extend(((a,b,c),(c,d,a)))
      else:f.extend(((a,b,d),(b,c,d)))
 s=np.array(list(ids),'f')/n
 index=np.array(f,'i')
 assert signed_norm(s,index)>0
 return unit(s*(1.055-.176*s*s)),index
def rot(ang,lean=0,roll=0):
 a,b,c=np.array([ang,lean,roll])*deg
 co=np.cos;si=np.sin
 return np.array([[co(a),0,-si(a)],[0,1,0],[si(a),0,co(a)]])@np.array([[co(b),-si(b),0],[si(b),co(b),0],[0,0,1.]])@np.array([[1.,0,0],[0,co(c),-si(c)],[0,si(c),co(c)]])
def smooth(v):
 t=v.clip(0,1);return t*t*(3-2*t)
@dataclass(slots=True)
class Stone:
 kind:str;x:float;z:float;top:float;width:float;depth:float;h:float;angle:float;lean:float=0;roll:float=0;tone:float=.675;form:int=0;name:str='';seam:tuple=None
 def __repr__(self):return f'{self.name or self.kind} ({self.x}, {self.z})'
 def faces(self,n):
  shape,upright,taper,shear,ledge,joint,breakage=chisels[self.kind]
  seed=self.form or ((int(self.x*100)*37441 ^ int(self.z*100)*52391 ^ int(self.top*100)*397) % 104729)
  v,tri=box(n)
  if self.kind not in ("round","bell","mitten","tooth"):shape*=1.23;upright*=1.19
  x,y,z=v.T
  extent=np.array([self.width,self.h,self.depth],'f')
  aa=np.abs(x)**shape+np.abs(z)**shape
  den=(aa**(upright/shape)+np.abs(y)**upright)**(1/upright)
  X,Y,Z=(v/den[:,None]).T
  x=X.copy();y=Y.copy();z=Z.copy()
  # Compress one crown corner. A bed should read as different blocks even from behind.
  phase=(seed%57)*.39
  x*=1-taper*y+.026*z*y+(.052+.021*np.cos(phase))*np.cos(z*2.12+y*2.07+phase)
  z*=1-.75*taper*y+.032*x*y+.069*np.sin(x*2.813+y*1.76-phase)
  x+=shear*y+.043*np.sin(phase+2.567*z)
  z+=ledge*y+.066*np.cos(2.159*x+.77*y-phase)
  # Soften fracture lips and expose the planes at complementary angles.
  for side,k,offset in [(1.,.22,0.),(-1.,.35,3.9)]:
   tilt=phase+offset
   plane=np.array([side,.61+.19*np.sin(tilt),.66*np.cos(tilt+.22)])
   bevel=breakage*smooth((x*plane[0]+y*plane[1]+z*plane[2]-1.071+k*.24)/.621)
   x-=bevel*plane[0];y-=bevel*plane[1];z-=bevel*plane[2]
  h=joint+np.clip(np.sin(phase*.72),-.83,.83)*.19
  seam=np.abs(y-h+.15*x-.061*z+.066*np.sin(x*3.12+z*2+phase)+.018*np.cos(7*x+12*z))
  joint_stress=np.zeros_like(x) if not joint else smooth((.092-seam)*13.)*smooth(.27+.612*np.cos(x*2.-z+phase))
  edge=np.abs(x*.913+y*.141+.16*np.cos(2.53*z)+.061*np.sin(y*4.12+phase)+.434*np.sin(phase))
  chip=smooth((.091-edge)*13.1)*smooth(1.83*(y-.19*z-.229))
  if self.kind in ['round','mitten','heel','table','sill']:chip*=.1
  chip*=smooth((np.cos(phase)+.61)*1.34)
  incision=np.maximum(joint_stress,chip)
  y+=.044*np.cos(z*2.87+2.13*x+phase)*np.sin(1.346*phase+1.88*y)
  warp=.021*np.sin(x*6.019+z*3.546+phase)*np.cos(y*4.819+z*6.42-phase)
  warp+=.0116*np.sin(x*10.86-y*5.19+z*10.136+phase)*np.sin(z*11.43-y*6.21+phase)
  p=np.column_stack([x,y,z])
  # Side planes weather at different rates, leaving one hard corner on a domed rock.
  plane=np.array([.58*math.cos(phase),.326*math.sin(phase+.66),1. if seed%2 else -1.])
  plane/=np.linalg.norm(plane);cut=p@plane-.826
  pinch=np.maximum(0.,cut)
  p-=(pinch*smooth(pinch/.14))[:,None]*plane*.838
  p*=1+(warp-.056*incision)[:,None]
  # Keep the measured crown and footprint locked through sculpting and LOD.
  p=(p-p.min(0))/np.ptp(p,axis=0)-.5
  points=(p*extent)@rot(self.angle,self.lean,self.roll).T
  points+=np.array([self.x,self.top-points[:,1].max(),self.z])
  points=points.astype('f4')
  normal=normals(points,tri)
  # Procedural rock weathering shaders use per-vertex controls, occlusion filled later.
  base=Y*.5+.5
  tone=self.tone+.061*np.sin(phase+.814*Y+1.51*X+.69*Z)
  ink=np.column_stack([tone,incision,np.full_like(x,(seed%197)/197.),np.ones_like(x)]).astype('f')
  uv=np.column_stack([base,np.full_like(x,1. if self.kind=='dike' else 0.)])
  if self.seam is not None:return geology((points,tri,normal,ink,uv),*self.seam)
  return points,tri,normal,ink,uv
def read_file(name):
 stones=[];section=''
 for i,line in enumerate(Path('art/'+name+'.stones').read_text().splitlines()):
  line=line.split('#')[0].strip()
  if line.startswith('['):section=line[1:-1];continue
  if not line:continue
  k,*raw=line.split()
  try:
   vals=[float(v) for v in raw[:10]]
   rock=Stone(k,*vals,name=f'{section} • {i+1}')
   assert k in chisels and min(rock.width,rock.depth,rock.h)>.0 and 0<=rock.tone<=1
   if len(raw)>10:rock.form=int(raw[10])
   if name=="seam" and rock.kind!="dike" and rock.x<-238 and rock.top>23:
    rock.seam=(np.array([.032,1.,-.015]),np.array([-254.,24.16,318.]),.164,.126)
   # A thin exposed quartz stripe slants across the sunlit face at 85.
   if name=='headwall' and rock.kind=='wedge' and section.startswith('Paired domes'):
    rock.seam=(np.array([-.15,.76,.63]),np.array([-39.8,10.54,650.51]),.055,.039)
   stones.append(rock)
  except Exception as exc:raise ValueError(f'{name}:{i+1}, {line}') from exc
 return stones
if __name__=='__main__':
 for k in chisels:
  a=Stone(k,0,0,2.,4.,4.,5.,0.);m=a.faces(10)
  print(k,signed_norm(*m[:2]))

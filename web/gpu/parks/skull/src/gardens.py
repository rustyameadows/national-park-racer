"""The granite yard. Repeated formations are assembled by hand with varied scale,
aspect, bearing, inclinations, caps, surrounding toes, companion ledges and split faces.
No dependency on a scanned surface, photo geometry or automatic outcrop distribution."""
from granite import *
from ground import grade,load
from pathlib import Path
import itertools
@functools.lru_cache(None)
def recipes():
 out={}
 for line in Path("art/joints.txt").read_text().splitlines():
  s=line.split("#")[0].strip()
  if not s:continue
  if s.startswith('['):key=s[1:-1];out[key]=[];continue
  shape,*pts=s.split()
  out[key].append((shape,*map(float,pts)))
 return out
def arrange(plans=None):
 a=[]
 g=load()[:,:,0]
 if plans is None:plans=sorted(Path('art').glob("*.yard"))
 for file in plans:
  section=file.stem
  for i,line in enumerate(file.read_text().splitlines()):
   s=line.split("#")[0].strip()
   if s.startswith('['):section=s[1:-1];continue
   if not s:continue
   k,*pts=s.split()
   try:
    scale=[1.,1.,1.,0.,.0]
    x,z,angle,size,*attr=map(float,pts)
    for j,t in enumerate(attr):scale[j]=t
    yscale,unshift,depth,light,lift=scale
    angle*=deg
    ca,sa=np.cos(angle),np.sin(angle)
    # Anchor full bearings to the artist's grade, and seat blocks on its cross slopes.
    # The two upper tiers use the same datum as their parent block.
    gy=grade(g,np.array([[x,z]],float))[0]
    def offset(dx,dz):
     return (x+size*(ca*dx-sa*dz*depth),z+size*(sa*dx+ca*dz*depth))
    for j,(kind,d,b,top,w,span,h,turn,lean,roll,tone)in enumerate(recipes()[k]):
     px,pz=offset(d,b)
     crown=gy+size*top*yscale+lift
     foot=gy+size*(top-h)*yscale+lift
     if top-h<.06:
      base=grade(g,np.array([[px,pz]],float))[0]
      crown+=np.clip((base-gy)*.35,-1,1)
      foot=min(foot,base-.67,.35*base+.65*gy-size*.64)
      if crown-base<.24:crown=base+.235
     yaw=np.degrees(angle)+turn
     a.append(Stone(kind,px,pz,crown,w*size*unshift,span*size*depth,crown-foot,yaw,lean,roll,np.clip(tone+light,.22,.95),name=f'{section} • {file.stem}:{i+1}.{j}'))
     if k=='N':
      normal=angle+np.radians(34.)
      a[-1].seam=(np.array([-np.sin(normal),.04,np.cos(normal)]),np.array([x,gy+size*1.7,z]),.154*size,.087*size)
     elif k=='P':
      a[-1].seam=(np.array([.027,1.,.041]),np.array([x,gy+size*2.17*yscale,z]),.141*size,.117*size)
   except Exception as e:raise RuntimeError(f'{file}:{i+1} {s}') from e
 return a
if __name__=='__main__':
 print('kits',len(recipes()),'individual blocks',len(arrange()))

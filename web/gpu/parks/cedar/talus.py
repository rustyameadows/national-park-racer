"""Place scree from actual surface triangles, with separate art direction
for individual bends. This avoids hovering along the top of a switchback
and at the bases of pinnacles. Locations of pieces are interpretations.
"""
import sys, json
from pathlib import Path
from scipy.spatial import cKDTree
import numpy as np
from alignment import HERE,roads,interpolate,stations
from outcrops import PARTS, CACHE, DATUM, SCALE, FACES, SUN
from shelves import MOKI
from blocks import ROOT
sys.path.insert(0,str(HERE.parent.parent))
from assetio import read_block

# East, south, horizontal radii, strength of the loose skirt, reach of the
# largest thrown plate, strength of woody cover. The road bed is protected.
SCENES={
 'dugway':[
  (-311,-153,97,164,.12,2.,.81),   # juniper bend
  (-264,-42,124,60,.31,2.65,.79),
  (-166,52,91,49,.58,3.7,.49),     # first view
  (-67,6,62,117,.86,3.31,.39),
  (-52,116,109,94,.38,2.22,.73),
  (45,145,57,88,.64,3.31,.47),
  (181,67,114,54,.71,3.86,.49),
  (285,84,117,80,.49,3.36,.55),    # shattered shelf above the drop
  (267,158,91,167,.54,2.69,.48),
  (186,237,126,59,.976,3.87,.84),
  (12,261,72,155,.68,2.43,.17),
  (66,328,88,81,.72,3.11,.43),
  (198,338,83,128,.86,3.66,.36),   # outside the nose
  (315,382,95,106,.32,2.27,.23),
  (183,458,118,71,.91,4.62,.43),
  (-62,371,123,76,.41,3.31,.25),
  (-221,260,116,61,.59,3.1,.12),
  (-302,364,78,117,.49,3.28,.22),
  (-176,460,87,44,.79,2.41,.28),
  (-121,577,229,97,.24,1.97,.17),
  (112,589,65,149,.72,4.29,.29),
  (243,626,144,76,.174,2.15,.19)
 ],
 'castle':[(7541,-4289,135,86,.75,5.6,.27),(7444,-4382,76,129,.87,5.22,.17),
           (7603,-4429,116,105,.62,3.18,.16)],
 'rooster':[(11391,-245,83,94,.66,4.47,.34),(11452,-156,63,121,.69,5.17,.17)],
 'hen':[(11782,412,77,114,.63,4.36,.21),(11698,306,90,94,.43,2.61,.34)],
 'sailors':[(10205,3523,152,134,.57,3.3,.27),(10352,3513,92,130,.82,4.64,.12)],
 'lady':[(5315,-728,133,201,.62,3.06,.21)]
}

def unit(v):
    return v/np.maximum(1.e-6,np.linalg.norm(v,axis=1)[:,None])

def seeds(face,road,seed):
    rng=np.random.default_rng(seed)
    desc=json.loads((PARTS/(face.key+'.json')).read_text())['near']
    vb=np.frombuffer(read_block(desc['vb'],ROOT),'u1').reshape(-1,32)
    pos=vb[:,:12].copy().view('<f4')/SCALE
    idx=np.frombuffer(read_block(desc['ib'],ROOT),'<u4').reshape(-1,3)
    # Weight *actual* surface, retaining pockets in a concave face.
    a,b,c=pos[idx].transpose(1,0,2)
    cross=np.cross(b-a,c-a)
    if cross[:,1].sum()<0:cross*=-1
    normal=unit(cross)
    area=np.linalg.norm(cross,axis=1)*.5
    wall=normal[:,1]
    centre=(a+b+c)/3.
    x,y,z=centre.T
    margin=np.minimum(face.rx-np.abs(x-face.x),face.rz-np.abs(z-face.z))
    mask=(margin>face.skirt*.9)&(y>face.foot-DATUM+18)&(wall>.089)
    pick=np.flatnonzero(mask)
    area=area[pick]
    times=round(area.sum()*(.153 if face==MOKI else .123))
    q=rng.choice(pick,times,p=area/area.sum())
    # Uniform barycentric sample. All the smaller pieces start on the
    # surface of their parent, even at low grazing angles.
    u,v=rng.random((2,len(q),1))
    t=np.sqrt(u)
    p=(1-t)*a[q]+v*t*b[q]+(1-v)*t*c[q]
    x,y,z=p.T
    n=normal[q];up=n[:,1]
    edge=road.query(p[:,[0,2]])[0]
    if face==MOKI:edge-=3.72
    else:edge-=2.8
    density=np.zeros(len(p))
    plants=np.zeros(len(p))
    scale=np.zeros(len(p))
    fallback=[(face.x,face.z,face.rx,face.rz,.52,3.13,.16)]
    for cx,cz,rx,rz,power,size,leaf in SCENES.get(face.key,fallback):
        halo=np.exp(-((x-cx)/rx)**2-((z-cz)/rz)**2)
        density=np.maximum(density,power*halo)
        plants=np.maximum(plants,leaf*halo)
        scale=np.maximum(scale,(.592+.408*halo)*size*halo**.26)
    a,b,c,d,e,f,g=rng.random((7,len(p)))
    tilt=np.arctan2(n[:,2],n[:,0])
    band=np.sin(x*.172-z*.21+y*.431+2.43*np.cos(.13*x+.163*z+.247*y))
    clusters=np.clip(.422+.392*band+.323*np.cos(.331*x+.196*z-.506*y),.17,1)
    shadow=np.clip(n@SUN,0,1)
    # Bed-parallel ledges, fallen clasts and woody shrubs share the
    # location rule. A branch high on bare vertical sandstone is excluded.
    stack=up<.68
    seedling=(up>.681)&(e<.253+.629*plants)
    size=(.24+.846*a**3)*np.maximum(scale,1.25)*(.67+.564*d)
    size=np.where(seedling,.468+1.27*b*b+.194*e,size)
    angle=np.where(stack,tilt+.5*np.pi+.348*(b-.5),tilt+c*1.46)
    take=(rng.random(len(p))<np.where(seedling,plants*.89,density)*clusters)&(edge>size*.773+.48)
    take&=(up>.57)|(c<.82)
    # A small contact pad keeps the camera and the nearest tyre surface
    # consistent. Outlying strata more than a metre tall remain physical.
    width=size
    length=np.where(stack,width*(.31+.276*c),width*(.392+.554*e))
    height=width*np.where(stack,.173+.163*f,.237+.423*f)
    tint=(.788+.383*g)*(.787+.24*shadow)
    shape=np.where(seedling,8+np.floor(4*f),np.floor(8*g))
    xx=x[take];zz=z[take]
    t=np.stack([xx,y[take],zz,width[take],height[take],length[take],angle[take],
                 tint[take],shape[take],np.where(stack[take],1,0)],axis=1)
    print(face.key,len(p),len(t),'bushes',np.count_nonzero(seedling[take]))
    return t

def build():
    road=cKDTree(np.vstack([interpolate(p,np.arange(0,stations(p)[-1],1.39))
                             for _,k,p in roads()]))
    pts=np.vstack([seeds(face,road,454305+i*73) for i,face in enumerate([MOKI,*FACES])])
    # 2 cm positions. 1 cm sizes. 1/80 radian angles. Ordered for spatial
    # locality and stored as integers to keep the download small.
    ids=np.lexsort((pts[:,0],np.floor(pts[:,2]/8.)))
    a=np.rint(pts[ids]*[50,50,50,100,100,100,80,128,1,1]).astype('<i4')
    np.save(CACHE/'clasts.npy',a)
    print(len(pts),'pieces')
if __name__=='__main__':build()

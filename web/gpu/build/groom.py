"""Surface assignments for WebGPU strand expansion.

The cut, length and allowed surfaces stay in the asset. For each contiguous
group of root samples we need only its first slot, first sample seed and
the triangle in the unaltered opaque index buffer. The GPU supplies the
barycentric weights, strand root, pigment, direction and occlusion.
"""
from math import gcd
import numpy as np

# Density per square unit and length by species. Mica uses the scale shader.
GROOM=[(36900,1.),(30100,.83),(34700,1.67),(35100,.9),(27400,.87),
       (25900,.75),(32500,1.18),(34200,1.04),(0,0),(38100,1.48),(36800,1.15),(24800,.82)]


def scramble(x):
    """The integer permutation in groom.wgsl. All operations wrap to 32 bits."""
    x=(x^(x>>16))*np.uint32(0x7feb352d)
    x=(x^(x>>15))*np.uint32(0x846ca68b)
    return x^(x>>16)


def barycentric(seeds):
    bits=scramble(seeds)
    q=(np.column_stack([bits&65535,bits>>16]).astype('f')+.5)*(1./65536.)
    q[q.sum(axis=1)>1.]=1.-q[q.sum(axis=1)>1.]
    return np.column_stack([q,1.-q.sum(axis=1)])


def length_at(p,actor,driver,seeds):
    length=GROOM[driver][1]
    # Keep the muzzle, beak, and eyelids readable under all expressions.
    front=np.clip((-p[:,2]-.209)*7.3,0,1)
    near=np.clip((.361-abs(p[:,0]))*11.,0,1)
    # A shallow nap softens the border of the sculpted brow and cheek.
    # The mobile skin has its own hairs and is never sampled here.
    power=1.-.683*front*near
    if driver in (2,9):
        power+=.441*np.clip((-p[:,1]-.141)*9.,0,1)*front*near
    if driver in (1,6,7,10):
        power*=1.+np.clip((abs(p[:,0])-.27)*5,0,1)*.56
    if driver in (2,9):
        power*=1.+.15*np.cos(61*p[:,2]+23*p[:,0])*np.sin(108*p[:,1])
    jitter=(scramble(seeds^0xaa264c11)>>8).astype('f')*(1./16777216.)
    return np.where(actor==0,power,.72)*length*(.53+.73*jitter)


class Groom:
    def __init__(self,driver,first):
        self.driver=driver
        self.first=first
        self.seed=(driver+1)*10_000_000
        self.count=0
        self.runs=[]
        self.moving=[]

    def add(self,actor,label,has_keys,obj,index_start):
        density=GROOM[self.driver][0]
        if has_keys and density and label in ("Smile","Grip","Bend"):
            self.movable(actor,label,obj,index_start)
        if not density or has_keys or label in ('Grip','Smile','Lids'):
            return
        # Keep only continuous skin surfaces. Individual modeled hairs
        # have low-valence ends and must not grow a second coat.
        v,_,colors,_,idx=obj
        local=actor-self.first
        use=np.bincount(idx.ravel())
        faces=np.where(use[idx].min(axis=1)>3)[0]
        if not len(faces):
            return
        tri=v[idx[faces]]
        area=.5*np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
        samples=int(area.sum()*density*(1 if local==0 else .63 if local<16 else .28))
        if samples<4:
            return
        rng=np.random.default_rng(3037+self.driver*131+local)
        choice=rng.choice(len(faces),samples,replace=True,p=area/area.sum())
        # Retain the hand-tuned distribution of roots over each face,
        # including each sparse triangle around the seam of a muzzle.
        face=faces[np.sort(choice)]
        seeds=np.arange(self.seed,self.seed+samples,dtype='<u4')
        self.seed+=samples
        weights=barycentric(seeds)
        vertices=idx[face]
        p=np.sum(v[vertices]*weights[:,:,None],axis=1)
        ao=np.sum(colors[vertices,3]*weights,axis=1)
        allowed=(length_at(p,local,self.driver,seeds)>.10)&(ao>.17)&(np.abs(p).max(axis=1)<1.999)
        ids=np.where(allowed)[0]
        if not len(ids):
            return
        split=np.r_[True,(np.diff(ids)!=1)|(np.diff(face[ids])!=0)]
        i=ids[split]
        self.runs.append(np.column_stack((self.count+np.where(split)[0],index_start+3*face[i],seeds[i])))
        self.count+=len(ids)

    def table(self):
        # A permutation of [0,n) distributes any prefix over the whole
        # animal. Drawing fewer fibres at distance never leaves bare patches.
        assert self.runs and self.count>0
        step=min(17971,(2**32-1)//self.count)
        while gcd(step,self.count)!=1:
            step-=1
        header=np.array([[self.count,self.first,self.driver],
                         [step,int(1e6*GROOM[self.driver][1]),0]],dtype='<u4')
        runs=np.concatenate(self.runs)
        assert runs[0,0]==0 and (np.diff(runs[:,0])>0).all()
        return np.vstack([header,runs]).astype('<u4')
    def movable(self,actor,label,obj,index_start):
        """The short pile on a muzzle or finger bends with the skin.
        Keep a triangle address and barycentric seed, never a rest XYZ.
        """
        v,_,tint,_,idx=obj
        jaw=label=="Smile"
        if jaw:
            # Eighty radial sections, ten bands from cheek to lip.
            # The rolled rim and dark gum line remain clean.
            assert len(idx)==1600
        tri=v[idx]
        area=.5*np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
        if jaw:
            area[9*160:]=0
        soft=label=="Bend"
        if soft:
            incident=np.bincount(idx.ravel())
            area[incident[idx].min(axis=1)<=3]=0
        samples=int(area.sum()*(119000 if jaw else 19500 if soft else 32000))
        if not samples:return
        rng=np.random.default_rng(376*actor+719)
        which=rng.choice(len(idx),samples,replace=True,p=area/area.sum())
        seeds=rng.integers(1,1<<24,size=samples,dtype='<u4')
        f=idx[which]
        weights=barycentric(seeds)
        ao=np.sum(tint[f,3]*weights,axis=1)
        length=(.369 if jaw else .604 if soft else .462)*(.71+.699*rng.random(samples))
        if jaw:
            # Pat down the nap beside the lips. Keep the jawline softer.
            y=np.sum(v[f,1]*weights,axis=1)
            length*=np.clip((8.64-which//160)*.293,.23,1.)
            length*=1.+np.clip((-y-.11)*6.,0.,.553)
        keep=(ao>.25)&(length>.119)
        span=np.rint(length[keep]*67.).astype('<u4')
        self.moving.append(np.column_stack([index_start+which[keep]*3,seeds[keep]|(span<<24)]).astype('<u4'))

    def mobile(self):
        if not self.moving:return None
        pts=np.concatenate(self.moving)
        # Random access at low density still covers both paws and both
        # sides of the muzzle. The compute dispatch can draw any prefix.
        return pts[np.random.default_rng(1637+self.driver).permutation(len(pts))]

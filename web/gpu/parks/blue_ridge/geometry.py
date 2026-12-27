"""Instanced woodwork and folded foliage. Packed 32-byte local vertices."""
from collections import defaultdict

import numpy as np

from survey import unit


def rgb(color):
    if isinstance(color,str):return np.array(tuple(bytes.fromhex(color)),dtype='f')/255
    return np.asarray(color,dtype='f')


# right, up and forward are the three transformed axes of the mesh.
def poses(at,side,up,forward,tint=(1,1,1),variation=0):
    a,b,c,p,col=np.broadcast_arrays(side,up,forward,at,rgb(tint))
    q=np.stack([a,b,c,p],axis=-1).reshape(-1,12)
    return np.column_stack([q,col.reshape(-1,3),np.broadcast_to(variation,(len(q),))]).astype('<f4')


def place(at,size=(1,1,1),angle=0,tint=(1,1,1),variation=0):
    a,b,c=np.broadcast_arrays(np.cos(angle),np.sin(angle),0.)
    sz=np.broadcast_to(np.array(size),np.broadcast_shapes(np.shape(at),np.shape(size)))
    return poses(at,np.stack((a,c,b),axis=-1)*sz[...,0:1],
         np.array([0,1,0])*sz[...,1:2],np.stack((-b,c,a),axis=-1)*sz[...,2:3],tint,variation)


def sticks(a,b,width,depth,tint,variation=0):
    a,b=np.asarray(a),np.asarray(b)
    up=b-a
    p=unit(up)
    side=np.cross(p,[0,1,0])
    fallback=np.linalg.norm(side,axis=-1)<.03
    side=unit(np.where(fallback[...,None],np.cross(p,[0,0,1]),side))
    return poses((a+b)*.5,side*np.asarray(width)[...,None],up,
                 np.cross(side,p)*np.asarray(depth)[...,None],tint,variation)


def transform(piece,p):
    v,i=piece
    t=p[0,:12].reshape(3,4)
    n=unit(v[:,3:6]@np.linalg.inv(t[:,:3]))
    out=v.copy()
    out[:,:3]=v[:,:3]@t[:,:3].T+t[:,3]
    out[:,3:6]=n
    out[:,6:9]*=p[0,12:15]
    return out,i


def join(pieces):
    vertices=[]; indexes=[];base=0
    for v,i in pieces:
        vertices.append(v);indexes.append(i+base);base+=len(v)
    return np.vstack(vertices),np.concatenate(indexes)


def grid(p,tint,kind,uv=None,normals=None):
    """Join each pair of sections in the order they were surveyed."""
    p=np.asarray(p)
    a,b=p.shape[:2]
    if normals is None:normals=unit(np.cross(np.gradient(p,axis=1),np.gradient(p,axis=0)))
    if uv is None:uv=np.stack(np.meshgrid(np.linspace(0,1,b),np.linspace(0,1,a)),axis=-1)
    color=rgb(tint)
    if color.shape[-1]==3:
        color=np.concatenate((color,np.ones((*color.shape[:-1],1))),axis=-1)
    vertex=np.concatenate((p,normals,np.broadcast_to(color,(a,b,4)),
                           np.broadcast_to(uv,(a,b,2)),np.broadcast_to(kind,(a,b))[...,None]),axis=-1)
    k=np.arange(a*b).reshape(a,b)[:-1,:-1].reshape(-1,1)
    return vertex.reshape(-1,13).astype('f'),(k+[0,1,b,b,1,b+1]).ravel().astype('<u4')


def plank(kind=8):
    faces=[]
    for i in range(3):
        for sign in (1,-1):
            p=np.array([[[-1,-1,sign],[1,-1,sign]],[[-1,1,sign],[1,1,sign]]],float)*.5
            p[:,:,0]*=sign
            faces.append(grid(np.roll(p,i,axis=2),'ffffff',kind))
    return join(faces)


def column(profile,k,kind,color='ffffff',phase=0.,ruffle=0.,seed=0):
    # Interleaved rings are deliberately offset on successive courses.
    a=np.linspace(0,np.pi*2,k+1)
    q=np.array(profile)
    jitter=np.random.default_rng(seed).uniform(-1,1,(len(profile),k))*ruffle
    jitter=np.c_[jitter,jitter[:,0]]
    r=q[:,1,None]*(1+jitter)
    t=a+np.arange(len(q))[:,None]*phase
    p=np.stack((r*np.cos(t),np.broadcast_to(q[:,0:1],r.shape)+.23*jitter,r*np.sin(t)),axis=-1)
    n=unit(np.cross(np.gradient(p,axis=0),np.gradient(p,axis=1)))
    n[:,0]=n[:,-1]=unit(n[:,0]+n[:,-1])
    return grid(p,color,kind,normals=n)


def lump(n,kind,seed,rough=.14):
    return column([(-.52,.01),(-.34,.39),(-.03,.52),(.28,.42),(.48,.22),(.54,.01)],
               n,kind,phase=.36,ruffle=rough,seed=seed)


def encode(vertices):
    q=np.zeros((len(vertices),32),'u1')
    q[:,:12].view('<f4')[:]=vertices[:,:3]
    q[:,12:15].view('i1')[:]=np.rint(np.clip(vertices[:,3:6],-1,1)*127)
    q[:,16:20]=np.rint(np.clip(vertices[:,6:10],0,1)*255)
    q[:,20:28].view('<f4')[:]=vertices[:,10:12]
    q[:,28:].view('<u2')[:,0]=vertices[:,12]
    return q


class Gallery:
    """Shared meshes, static draw clusters and compact cylindrical contacts."""
    def __init__(self):
        self.models={}
        self.groups=defaultdict(list)
        self.views=[]
        self.solids=[]
        self.pads=[]
        for kind in [1,5,8,9,11,15,16,20]:
            self.models['box'+str(kind)]=[(plank(kind),0.,0.)]
        self.models['pole']=[(column([(-.5,.001),(-.5,.5),(.5,.5),(.5,.001)],8,1),0.,0.)]
        self.models['rock']=[(lump(8,18,98,.25),0.,110.),(lump(4,18,98,.18),110.,650.)]

    def static(self,piece,mode=0,end=0):
        v,ib=piece
        self.views.append((piece,place([0.,0.,0.]),v[:,:3].min(axis=0),v[:,:3].max(axis=0),mode,0,end))

    def group(self,key,t,*,mode=0,end=0):
        if len(t):self.groups[(key,mode,end)].append(t)

    def beam(self,a,b,width,color,depth=None,kind=8,**options):
        t=sticks(a,b,width,width if depth is None else depth,color)
        self.group('box'+str(kind),t,**options)

    def box(self,at,scale,color,angle=0,kind=8,**options):
        self.group('box'+str(kind),place(at,scale,angle,color),**options)

    def solid(self,p,radius,height,base=-.5):
        p=np.atleast_2d(np.asarray(p))
        self.solids.append(np.column_stack((p[:,0],p[:,2],p[:,1]+base,p[:,1]+height,
                                            np.broadcast_to(radius,(len(p),)))).astype('<f4'))

    def bake(self,store):
        # One model can serve thousands of disjoint patches. Sort instances
        # by Z then X so the native renderer can coalesce consecutive draws.
        vertices=[];indexes=[];objects=[];rows=[]
        first=0;vi=0;ii=0
        for (model,mode,end),chunks in self.groups.items():
            t=np.vstack(chunks)
            t=t[np.max(abs(t[:,0:12]),axis=1)>0]
            x,y,z=t[:,3],t[:,7],t[:,11]
            spacing=224 if model=='hillside' else 48 if model.startswith('tree') else 64
            # Dense clumps near a camera need a finer spatial partition.
            # Keep the default layout stable for existing published worlds.
            spacing=getattr(self,'spacing',{}).get(model,spacing)
            # Measure one enclosing box across *all* resolutions. A different
            # center per mesh can drop a complete cell for a few frames where
            # two thresholds meet, or draw the same canopy twice.
            ids=np.floor(x/spacing)+32768*np.floor(z/spacing)
            order=np.argsort(ids,kind='stable')
            sorted_t=t[order]
            spans=np.r_[0,np.flatnonzero(np.diff(ids[order]))+1,len(t)]
            shapes=self.models[model]
            bounds=[piece[0][:,:3] for piece,lo,hi in shapes]
            low=np.min([v.min(axis=0) for v in bounds],axis=0)
            high=np.max([v.max(axis=0) for v in bounds],axis=0)
            mid=(low+high)*.5
            mats=sorted_t[:,:12].reshape(-1,3,4)
            center=mats[:,:,:3]@mid+mats[:,:,3]
            radius=abs(mats[:,:,:3])@(high-mid)+.04
            lower=np.minimum.reduceat(center-radius,spans[:-1])
            upper=np.maximum.reduceat(center+radius,spans[:-1])
            for piece,lo,hi in shapes:
                far=min(end,hi) if hi and end else max(end,hi)
                if far and lo>=far:continue
                for j,(s,b) in enumerate(zip(spans,spans[1:])):
                    self.views.append((piece,sorted_t[s:b],lower[j],upper[j],mode,lo,far))
        mesh_ids={}; instance_ids={}
        for piece,t,low,high,mode,start,end in self.views:
            if id(piece) not in mesh_ids:
                v,ix=piece
                assert np.isfinite(v).all() and ix.max()<len(v)
                mesh_ids[id(piece)]=(ii,len(ix))
                vertices.append(encode(v));indexes.append(ix+vi)
                vi+=len(v);ii+=len(ix)
            offset,count=mesh_ids[id(piece)]
            center=(high+low)*.5; radius=(high-low)*.5
            key=(t.ctypes.data,len(t))
            if key not in instance_ids:
                instance_ids[key]=first
                first+=len(t)
                objects.append(t)
            rows.append([offset,count,instance_ids[key],len(t),*np.round(center.astype(float),3),
                         *np.round(radius.astype(float)+.02,3),mode,start,end])
        print('scene',vi,'vertices',ii//3,'faces',first,'instances',len(rows),'clusters',flush=True)
        return {'v':store(np.vstack(vertices)),'i':store(np.concatenate(indexes).astype('<u4')),
                'objects':store(np.vstack(objects)),'rows':store(np.asarray(rows,dtype='<f4')),
                'solids':store(np.vstack(self.solids))}

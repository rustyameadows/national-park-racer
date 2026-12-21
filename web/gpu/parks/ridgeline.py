"""Common silhouette sampling, normal weighting and spatial drawing for the regional parks."""
import numpy as np
from scipy.ndimage import gaussian_filter

def important(alt,x0,z0,step,seats,priority):
    # Prefer abrupt changes of slope to ruggedness alone. Include both
    # the flanks and the crown. Stagger sparse interior samples to remove
    # the cross hatching that regular terrain decimation can introduce.
    z,x=np.indices(alt.shape,dtype='i4')
    dz,dx=np.gradient(alt)
    d=np.hypot(dx,dz)
    edges=abs(alt-gaussian_filter(alt,.84))
    shoulder=abs(alt-gaussian_filter(alt,2.74))
    ridge=abs(alt-gaussian_filter(alt,6.81))
    fold=(.223*d+2.46*edges+.597*shoulder+.284*ridge)
    freq=(fold+.163*step)*priority
    result=[]
    for size,count in seats:
        # One high point of error from each neighbourhood at this scale.
        # An independent selection keeps a lone pin in otherwise flat sand.
        weight=(fold+size*.1*step)*priority if size>1 else freq
        if size>1:
            width=(alt.shape[1]-1)//size*size
            height=(alt.shape[0]-1)//size*size
            cells=weight[:height,:width].reshape(height//size,size,width//size,size).transpose(0,2,1,3)
            peak=cells.reshape(-1,size*size).argmax(1)
            tile=np.arange(len(peak))
            i=tile%(width//size)*size+peak%size
            j=tile//(width//size)*size+peak//size
            score=weight[j,i]
        else:
            j=z.ravel();i=x.ravel();score=weight.ravel()
        selected=np.argpartition(score,max(0,len(score)-count))[-count:]
        a=i[selected];b=j[selected]
        result.append(np.stack([a*step+x0,alt[b,a],b*step+z0],axis=1))
        freq[b,a]=0
    return np.vstack(result).astype('f4')

def norm(x):
    return x/np.maximum(1.e-8,np.linalg.norm(x,axis=1,keepdims=True))
def summed(f,t,n):
    k=f.reshape(-1)
    if t.ndim==1:return np.bincount(k,t.repeat(3),minlength=n)
    return np.column_stack([np.bincount(k,u.repeat(3),minlength=n)for u in t.T])
def vertex_normals(v,f):
    a,b,c=v[f.T]
    raw=np.cross(b-a,c-a)
    if raw[:,1].sum()<0:raw*=-1
    return norm(summed(f,raw/np.maximum(1.e-5,np.linalg.norm(raw,axis=1,keepdims=True)**.62),len(v)))

def draw_cells(a,idx,side,scale):
    """Spatial index without duplicating a single vertex at a seam."""
    points=a[:,:12].copy().view('<f4')/scale
    faces=idx.reshape(-1,3)
    mid=points[faces].mean(1)
    keys=np.floor(mid[:,0]/side)+2048*np.floor(mid[:,2]/side)
    order=np.argsort(keys,kind='stable')
    cells,counts=np.unique(keys,return_counts=True)
    start=0;draws=[]
    f=faces[order]
    for n in counts:
        pos=points[f[start:start+n].ravel()]
        lo=pos.min(0);hi=pos.max(0)
        draws.append([int(start*3),int(n*3),*((lo+hi)*.5).round(2).tolist(),
                      *((hi-lo)*.5+.1).round(2).tolist()])
        start+=n
    return f.ravel(),draws

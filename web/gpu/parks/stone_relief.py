"""Fracture and loose aggregate relief made at build time.

The three independent fields are height, cavity darkening and a projection
of fallen plates. No colour or lighting is baked in. The driver and the sun
can approach from either side. Used at different physical scales in rock,
loose sand and river gravel. All channels wrap at the tile boundary.
"""
import numpy as np
from scipy.ndimage import gaussian_filter,map_coordinates
from scipy.spatial import cKDTree
from PIL import Image

def sat(x):return x.clip(0,1)
def form(size=1536):
    rng=np.random.default_rng(49247)
    def noise(pitch):
        n=round(size/pitch)
        a=rng.random((n,n),dtype='f4')*2-1
        return map_coordinates(a,np.indices((size,size),dtype='f4')*(n/size),order=1,mode='grid-wrap')
    def blur(a,w):return gaussian_filter(a,w,mode='wrap')
    def cells(count,p,dx,dy):
        points=rng.uniform(0,1,(count,2))
        tree=cKDTree(points,boxsize=1)
        a=np.indices((size,size),dtype='f4')
        a[0]+=dx
        a[1]+=dy
        a%=size
        dist,closest=tree.query((a/size).transpose(1,2,0),k=2,workers=3)
        ids=closest[:,:,0]
        delta=size*(dist[:,:,1]-dist[:,:,0])
        c=rng.random(count,dtype='f4')[ids]
        lean=rng.standard_normal((count,2),dtype='f4')[ids]*.37
        relative=(a.transpose(1,2,0)/size-points[ids]+.5)%1.-.5
        plane=c+np.sum(lean*relative,axis=2)*np.sqrt(count)
        norm=delta*np.sqrt(count)/size
        return tuple(row.astype('f4')for row in [norm,plane,c,dist[:,:,0]*np.sqrt(count)])
    # Uneven vertical joints on top of the longer horizontal ledges. Ripples
    # run obliquely across the cuts. Leave some faces intact for varnish.
    v=noise(237);u=noise(194)
    s=noise(57);t=noise(49);w=noise(71);dust=noise(3)
    a=noise(16);b=noise(13)
    x=39*v+13*s+3.7*a+1.12*dust
    y=17*u+7*t+3.05*b
    n,p,c,d=cells(113,1,x,y)
    m,l,q,r=cells(578,1,.43*y+.7*x,.83*y+1.08*dust)
    joints=sat(1.-n/.092)*(.69+.49*u)
    split=sat(1.-m/.183)*sat(.61+v*.46+t*.36)
    face=.494+.24*(p-.5)+.137*(l-.5)+.074*s+.058*t+.092*b+.031*dust
    face-=.283*joints+.131*split+.234*sat(.184-n)+.222*sat(.223-m)
    edge=face-blur(face,7.)
    cav=sat(.542+1.08*edge+.081*sat(.87-n)+.167*(q-.5)+.066*a-.29*joints-.156*split)
    # Plates of different size, partly buried and with sunken perimeters.
    f,h,g,e=cells(2910,1,.127*y,.116*x)
    def plates(g,e,h,f):
        amount=sat((.508+.328*g-e)*7.)*sat((f-.039)*4.9)
        return amount*(.116+.221*h-.201*e)-.069*sat(.618-e)
    large=plates(c,d,p,n)
    midden=plates(q,r,l,m)
    chips=plates(g,e,h,f)
    soil=.423+np.maximum(1.04*large*(.616+u*.536),1.136*midden*(.621+.621*w))
    soil+=chips*sat(.72+t*.37+v*.39-1.91*large-1.712*midden)+dust*.024+noise(6.1)*.038
    soil+=.41*(soil-blur(soil,5))
    return np.rint(255*sat(np.stack([face,cav,soil],axis=2))).astype('u1')

def make(file,size=1536):
    Image.fromarray(form(size)).save(file,'PNG')
if __name__=='__main__':
    import sys
    make(sys.argv[1])

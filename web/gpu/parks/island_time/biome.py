"""Low frequency cover, soil and exposure from registered 10 m imagery.

Contains modified Copernicus Sentinel data (2025, 2026). These are controls for
materials and planting. Never turn a shadow into a cliff or water collision.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
import rasterio as rio

from voyage import FIELD, read, smooth
from cover import REGION, canopy_values, join_shore
from functools import lru_cache
from scipy.ndimage import distance_transform_edt
from paths import digest


@lru_cache
def flanks():
    """One far material for the whole trip. Never infer collision from colour."""
    info=read('cover/flanks.json')
    file=FIELD/'cover/Flanks.tif'
    if (info['bounds']!=[214980,2100020,302020,2215220] or digest(file)!=info['sha256']
            or max(abs(v-.5) for v in info['to_26905_m'])>.05):
        raise ValueError('Distant slopes and renderer registration differ')
    with rio.open(file) as ds:
        data=ds.read()
    if data.shape!=(5,2880,2176):raise ValueError('Distant slope dimensions')
    blank=data[4]==0
    # Only fill holes here, after storing the observed pixels in fieldwork.
    near=distance_transform_edt(blank,return_distances=False,return_indices=True)
    a=data[:4].transpose(1,2,0).copy()
    a[blank]=a[tuple(q[blank] for q in near)]
    # No green readings out at sea. Keep forest extending to the beach
    # separate from the water in the actual 1 m bay surface.
    return a.reshape(-1,4)

# The same scale and frame are used by IslandTime.h. A texel is centred
# 5 m into each cell. Preserve true north and avoid an extra resample.
SCENES={'AKAK':(1024,('Rainforest',)), 'HILO':(1536,('Uplands','Bay')),
        'HAVO':(2560,('Descent','Summit','Shore'))}


class Biome:
    def __init__(self,area):
        code=area.code
        size,keys=SCENES[code]
        self.side=size
        self.code=code
        self.offset={'AKAK':1536,'HILO':-5120}.get(code,0)
        index=read('imagery/satellite.json')
        values,(west,north)=canopy_values(REGION[code])
        if code=='HILO':
            forest,(fw,fn)=canopy_values('Uplands')
        data={}
        for key in keys:
            if key in ('Uplands','Shore'):dx,dz=read('cover/inventory.json')[key]['to_26905_m']
            else:dx,dz=read('cover/inventory.json')[REGION[code]]['to_26905_m']
            with rio.open(FIELD/'imagery'/(key+'.tif')) as src:
                a=src.read().astype('f')
                e,s,x,n=index[key]['bounds']
                data[key]=a,e+dx,n+dz
        out=np.empty((size,size,4),'u1')
        axis=(np.arange(size,dtype='f')+.5-.5*size)*10.
        for row in range(0,size,128):
            e,n=area.geo((axis+self.offset)[None,:],axis[row:row+128,None])
            e,n=np.broadcast_arrays(e,n)
            def get(v,w,y):
                return map_coordinates(v,[(y-n)/10.-.5,(e-w)/10.-.5],order=1,mode='nearest')
            cover=get(values,west,north)
            if code=='HAVO':join_shore(cover,e,n)
            if code=='HILO':
                # Preserve the garden at 10 m. The September western crop
                # continues the cover to the hills above the bay. Blend
                # only in the overlap so a cloud cannot paint a hard seam.
                pad=np.minimum(np.minimum(e-west,north-n),np.minimum(west+values.shape[1]*10-e,n-(north-values.shape[0]*10)))
                valid=smooth(fw+forest.shape[1]*10,fw+forest.shape[1]*10-270,e)
                cover+=(get(forest,fw,fn)-cover)*smooth(741,5,pad)*valid
            brightness=np.full_like(cover,44.)
            warm=np.full_like(cover,5.)
            for key,(a,w,y) in data.items():
                edge=np.minimum(np.minimum(e-w,y-n),np.minimum(w+a.shape[2]*10-e,n-(y-a.shape[1]*10)))
                if edge.max()<0:continue
                r,g,b=[get(c,w,y) for c in a]
                mean=(r+g+b)/3.
                # No bright cloud imprint or hard seam between the two
                # acquisition windows above the Chain of Craters junction.
                valid=smooth(0,196,edge)*smooth(121,83,mean)*smooth(5,14,mean)
                brightness+=(mean-brightness)*valid
                warm+=(r-b-warm)*valid
            dense=smooth(.48,.76,cover)*smooth(61,33,brightness)
            if code=='AKAK':
                dense*=smooth(57,37,brightness)
            rgba=np.stack((cover,dense,(warm+8)/35,(brightness-18)/58),axis=2)
            out[row:row+len(cover)]=np.rint(np.clip(rgba,0,1)*63)*4
        self.data=out
        self.data[:,:,1]=gaussian_filter(out[:,:,1],.8)

    def at(self,pts):
        x,z=pts.T
        return tuple(map_coordinates(self.data[:,:,i],[z/10+.5*self.side-.5,
                                 (x-self.offset)/10+.5*self.side-.5],order=1,mode='nearest').astype('f')/252.
                     for i in (0,1))

    def bytes(self):return self.data.reshape(-1,4)

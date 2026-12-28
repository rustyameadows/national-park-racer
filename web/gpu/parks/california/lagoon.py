"""Little Sur's tidal lagoon. The aerial and the bare earth are different dates.

Trace the channel around the beach, keeping its rock point and the sand
bar in front. A single constant-width NHD ribbon would miss both arms.
"""
import numpy as np
from rasterio.features import rasterize
from affine import Affine
from scipy.ndimage import distance_transform_edt,gaussian_filter
from shapely.geometry import Polygon
from geometry import grid
from country import read,xy,smooth


class Mouth:
    def __init__(self,area):
        source=read('data/lagoon.json')
        assert area.zone=='sur' and source['crs']==26910
        poly=Polygon(xy(area.zone,source['ring']))
        assert poly.is_valid,poly
        self.x,self.z=184,1192
        mask=rasterize([(poly,1)],out_shape=(560,640),dtype='uint8',
            transform=Affine.translation(self.x-.5,self.z-.5)).astype(bool)
        self.delta=gaussian_filter(distance_transform_edt(mask)-distance_transform_edt(~mask),2.)
        print('Little Sur lagoon',round(poly.area),'m² from',source['source'],flush=True)

    def gap(self,x,z):
        i=np.clip(np.rint(x).astype(int)-self.x,0,self.delta.shape[1]-1)
        j=np.clip(np.rint(z).astype(int)-self.z,0,self.delta.shape[0]-1)
        return self.delta[j,i]

    @staticmethod
    def level(x,z):
        # The largest low flat on the measured grid is 2.3125 m. Show
        # the outlet seen on the flight running down to the Pacific.
        return 2.31-1.78*smooth(1589.,1705.,z)+.64*smooth(618.,789.,x)

    def grade(self,x,z,y,cover):
        sl=(x>self.x)&(x<824)&(z>self.z)&(z<1752)
        if not np.any(sl):return
        u,v=x[sl],z[sl]
        gap=self.gap(u,v)
        h=self.level(u,v)
        # Move only the channel and its low sand margin. Exclude the
        # rock pinnacle, the highway and the measured banks uphill.
        w=smooth(-19.,0.,gap)*smooth(10.,3.8,y[sl])*smooth(819.,779.,u)
        floor=h-np.clip(gap*.136,-.72,1.032)
        y[sl]+=w*(floor-y[sl])
        cover[sl]*=1.-smooth(-5.,0.,gap)

    def place(self,g):
        x,z=np.meshgrid(np.arange(self.x,821,4),np.arange(self.z,1741,4))
        sd=self.gap(x,z)
        h=self.level(x,z)-smooth(-2.,-8.,sd)*4.1
        # Join the upstream reach without extending through the bluff.
        h-=smooth(780.,806.,x)*2.32
        uv=np.stack([smooth(9.,0.,sd),-x-z*.64],axis=-1)
        v,i=grid(np.stack((x,h,z),-1),'4a7776',42,uv)
        faces=i.reshape(-1,3)
        keep=sd.ravel()[faces].max(1)>-3.2
        faces=faces[keep]
        sel,idx=np.unique(faces.ravel(),return_inverse=True)
        g.static((v[sel],idx.astype('<u4')),end=5200)

"""Rio Grande wetted channel, riparian mask and optical cover for the Chisos."""
import numpy as np
import rasterio
from rasterio.features import rasterize
from rasterio.transform import from_origin
from scipy.ndimage import (map_coordinates, distance_transform_edt, gaussian_filter,
                           gaussian_filter1d, percentile_filter)
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import dijkstra
from scipy.spatial import cKDTree
import shapely as sh

from bend import FIELD, ORIGIN, smooth, ground, utm
from capture import projected, LOCAL

def sample(image,i,j):
    shape=np.shape(i)
    return map_coordinates(image,[np.ravel(i),np.ravel(j)],order=1,mode='nearest').reshape(shape)

def section(pts):
    """Fit a gently falling river to the lower returns along connected water pixels.

    Distance is measured *within* the NHD mask, so averaging does not jump
    the tight bend beside Cottonwood. North bank and cliff are not symmetric.
    A low percentile rejects the high wall on the outer side of a bend.
    """
    tree=cKDTree(pts)
    links=tree.sparse_distance_matrix(tree,19.,output_type='coo_matrix')
    edges=csr_matrix((links.data,(links.row,links.col)),shape=links.shape)
    out=np.empty(len(pts),'f')
    missing=np.ones(len(pts),bool)
    while missing.any():
        # West enters from the left, east leaves to the north. Use the
        # farthest two connected points and orient by the sampled ends.
        d=dijkstra(edges,directed=False,indices=missing.argmax())
        i=np.argmax(np.where(np.isfinite(d),d,-1))
        dist=dijkstra(edges,directed=False,indices=i)
        valid=np.isfinite(dist)
        s=dist[valid]
        h=ground(utm(pts[valid]))
        bins=(s//48).astype('i')
        order=np.argsort(bins)
        groups=np.split(h[order],np.where(np.diff(bins[order])!=0)[0]+1)
        t=np.unique(bins)*48.+24.
        floor=np.array([np.percentile(y,13) for y in groups])
        # A gorge can hide the water entirely on the cross-border DEM.
        # Bridge short gaps with the adjacent low marks.
        low=percentile_filter(floor,18,size=15,mode='nearest')
        y=gaussian_filter1d(np.minimum(floor,low+.54),2.3)
        if len(y)>6:
            rev=np.corrcoef(t,y)[0,1]>0
            curve=y[::-1] if rev else y
            curve=np.minimum.accumulate(curve)
            y=gaussian_filter1d(curve[::-1] if rev else curve,2.5)
        out[valid]=np.interp(s,t,y)+.13-ORIGIN[2]
        missing[valid]=False
    return out

class Basin:
    def __init__(self):
        x,z,X,Z=LOCAL
        self.x,self.z=x,z
        e,n,_=ORIGIN
        body=projected()
        water=sh.intersection(sh.union_all([body[k] for k in (9032579,117774,116851)]),sh.box(e+x,n-Z,e+X,n-z))
        self.shapes=sh.get_parts(water)
        self.lines=[(np.asarray(r.exterior.coords)-[e,n])*[1,-1] for r in self.shapes if r.area>1200]
        # Do the wide raster on small independent windows around each bank.
        self.reaches=[]
        for geom in self.shapes:
            if geom.area<1200:continue
            w,s,b,a=geom.bounds
            ox,oz=(np.floor((np.array([w-e,n-a])-256)/8)*8).astype(int)
            nx,nz=(np.ceil((np.array([b-e,n-s])+256-[ox,oz])/8)+1).astype(int)
            matrix=from_origin(e+ox-4,n-oz+4,8,8)
            mask=rasterize([(geom,1)],(nz,nx),transform=matrix).astype(bool)
            iz,ix=np.where(mask)
            bed=np.zeros(mask.shape,'f')
            bed[iz,ix]=section(np.c_[ix*8+ox,iz*8+oz])
            dist,closest=distance_transform_edt(~mask,return_indices=True)
            bed=bed[tuple(closest)]
            dist=np.where(mask,.5-distance_transform_edt(mask),dist-.5)
            self.reaches.append((ox,oz,ox+(nx-1)*8,oz+(nz-1)*8,
                                 gaussian_filter((dist*8).astype('f'),.49),gaussian_filter(bed,1.6)))
        with rasterio.open(FIELD/'imagery/cover.tif') as src:
            self.density=np.empty(src.shape,'u1')
            for i in range(0,src.height,192):
                r,g,b,ir=src.read(window=((i,min(i+192,src.height)),(0,src.width))).astype('f')
                ndvi=(ir-r)/np.maximum(1,ir+r)
                f=.52*smooth(-.046,.14,ndvi)+.38*smooth(.057,.29,ndvi)+.1*smooth(216,70,g)
                self.density[i:i+len(r)]=np.where(r+g+b+ir>1,np.rint(f*254),255)

    def growth(self,x,z,h):
        i=(z-self.z)/8
        j=(x-self.x)/8
        # Interpolate the footprint without bleeding the nodata byte at
        # scene boundaries into the river groves or shaded canyon walls.
        if not hasattr(self,'greenness'):
            self.valid=(self.density<255).astype('f')
            self.greenness=gaussian_filter(self.valid*self.density,.76)/254.
            self.valid=gaussian_filter(self.valid,.76)
        weight=sample(self.valid,i,j)
        return sample(self.greenness,i,j)+(1-weight)*(.082+.493*smooth(550,1040,h)).astype('f')

    def river(self,x,z):
        x,z=np.broadcast_arrays(x,z)
        gap=np.full(x.shape,320.,'f')
        bed=np.zeros_like(gap)
        for ox,oz,right,bottom,dist,water in self.reaches:
            inside=(x>=ox)&(z>=oz)&(x<=right)&(z<=bottom)
            if not inside.any():continue
            i=(z[inside]-oz)/8
            j=(x[inside]-ox)/8
            d=sample(dist,i,j)
            bed[inside]=np.where(d<gap[inside],sample(water,i,j),bed[inside])
            gap[inside]=np.minimum(d,gap[inside])
        return gap,bed

    def shape(self,x,z,terrain):
        gap,water=self.river(x,z)
        wet=gap<0
        bank=smooth(0,16,gap)
        h=np.where(wet,water,water+bank*(np.maximum(terrain,water+.087)-water))
        return np.where(gap>=16,terrain,h),wet,gap

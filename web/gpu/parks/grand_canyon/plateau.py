"""Measured volcanic, high desert and rim relief with a common wheel surface."""
import numpy as np
import shapely as sh
import rasterio
from rasterio.features import rasterize
from rasterio.transform import from_origin
from scipy.ndimage import gaussian_filter,map_coordinates,distance_transform_edt,maximum_filter

from country import FIELD, smooth
from paths import LOCAL,OUTER,NAMES,features
from heights import posts,pages
from sparse import SparseRelief
from habitat import underlay, roadside

SHEETS=dict(walnut='flagstaff',loop='north',rim='south')

def riverbanks(polygons, grid, shape):
    """Signed distance from texel centres to the Colorado, in a ±36 m band.

    The two hydrography features meet inside the frame. Dissolve that seam
    before computing distance. Keep islands, narrows and side channels.
    """
    h,w=shape
    water=sh.union_all(polygons)
    inside=rasterize([(water,1)],shape,transform=grid,dtype='uint8').astype(bool)
    # Visit only the banks. Use exact point-to-segment distances to keep a
    # bank in the same place at the 16 m and coarser mesh detail levels.
    boundary=water.boundary
    on=rasterize([(boundary,1)],shape,transform=grid,all_touched=True,dtype='uint8')
    row,col=np.nonzero(maximum_filter(on,size=7))
    x,y=grid*(col+.5,row+.5)
    bounds=sh.box(grid.c-100,grid.f-h*16-100,grid.c+w*16+100,grid.f+100)
    edges=[]
    for line in sh.get_parts(sh.intersection(boundary,bounds)):
        p=sh.get_coordinates(line)
        if len(p)>1:edges.extend(sh.linestrings(np.stack((p[:-1],p[1:]),axis=1)))
    # STRtree reports query indices, which need not follow spatial order.
    (i,_),metres=sh.STRtree(edges).query_nearest(sh.points(x,y),return_distance=True,all_matches=False)
    if len(i)!=len(row):raise ValueError('Missing riverbank segment')
    a,b=row[i],col[i]
    signed=np.where(inside[a,b],metres,-metres)
    mask=inside.astype('f')
    mask[a,b]=np.clip(.5+signed/72.,0.,1.)
    return mask

class Cover:
    """Three low-frequency terrain channels from the 2025 four-band observations.

    Use 8 m data to separate dormant grass, cones and woods. Reconstruct only
    vegetation density, soil brightness and the extent of dark volcanic rock.
    Use the June Landsat scene for continuous colour beyond the road corridors.
    """
    def __init__(self,area,y):
        self.zone=zone=area.zone
        x0,z0,x1,z1=LOCAL[zone]
        e,n,datum=area.origin
        self.x=x0
        self.z=z0
        self.wet=np.zeros_like(y,bool)
        if zone=='rim':
            shapes=features()
            self.wet=rasterize([(shapes[key],1) for key in NAMES['river']],y.shape,
                transform=from_origin(e+x0-8,n-z0+8,16,16),dtype='uint8').astype(bool)
        size=(len(y)-1,y.shape[1]-1)
        self.maps=np.zeros((*size,4),'f')
        sag=gaussian_filter(y,6.2)-y
        local=gaussian_filter(y,1.1)-y
        self.maps[:,:,2]=(.5+.31*np.tanh(.29*local)+.19*np.tanh(sag*.045))[:-1,:-1]
        self.maps[:,:,3]=.0
        underlay(area,self.maps)
        with rasterio.open(FIELD/'imagery'/(SHEETS[zone]+'.tif')) as src:
            assert src.crs.to_epsg()==26912 and src.res==(8.,8.)
            l,t,r,b=(int(v) for v in (src.bounds.left-e,n-src.bounds.top,src.bounds.right-e,n-src.bounds.bottom))
            self.origin=(l,t)
            v=src.read().astype('f')
            red,green,blue,ir=v
            self.valid=np.all(v>0,axis=0)
            raw=np.zeros((*red.shape,3),'f')
            ndvi=(ir-red)/np.maximum(ir+red,1)
            if zone=='loop':
                raw[:,:,0]=.48*smooth(.007,.122,ndvi)+.52*smooth(.093,.273,ndvi)
                # Cinders absorb across the visible bands. Do not turn
                # the low reflectance of an evergreen crown into lava.
                black=smooth(113.,64.,red)*smooth(9.,-1.,red-blue)
                basalt=gaussian_filter(black*smooth(.22,.035,ndvi),1.32)
                raw[:,:,2]=np.clip(1.18*basalt,0.,1.)
            else:
                raw[:,:,0]=.61*smooth(.026,.214,ndvi)+.39*smooth(.137,.333,ndvi)
            raw[:,:,1]=np.clip((red*.59+green*.29+blue*.12-33.)/125.,0.,1.)
            self.veg=gaussian_filter(raw[:,:,0],.58)
            self.lava=raw[:,:,2]
            # Plane is registered by texel centre. Start inside the
            # overlap at a cell corner even for an 8 m offset in the survey.
            a,c=max(0,(l-x0+15)//16),min(size[1],(r-x0)//16)
            b0,d=max(0,(t-z0+15)//16),min(size[0],(b-z0)//16)
            rows,cols=np.ogrid[b0:d,a:c]
            zz,xx=np.broadcast_arrays((z0+rows*16-t+4)/8.,(x0+cols*16-l+4)/8.)
            valid=map_coordinates(self.valid.astype('f'),[zz,xx],order=1)>.999
            feather=distance_transform_edt(np.pad(valid,1))[1:-1,1:-1]
            w=smooth(0,64,feather)*np.maximum(smooth(0,210,feather),roadside(area,rows,cols))
            for layer,channel in enumerate((0,1,3)):
                mapped=map_coordinates(gaussian_filter(raw[:,:,layer],1.1),[zz,xx],order=1)
                prev=self.maps[b0:d,a:c,channel]
                prev+=w*(mapped-prev)
        self.maps[:,:,0][self.wet[:-1,:-1]]=0
        if zone=='rim':
            grid=from_origin(e+x0,n-z0,16,16)
            self.maps[:,:,3]=riverbanks([shapes[key] for key in NAMES['river']],grid,size)
        print(zone,'habitat',size,'water',self.wet.sum(),flush=True)

    def habitat(self):
        return np.clip(np.rint(self.maps*255),0,255).astype('u1').reshape(-1,4)

    def shape(self,x,z,y):
        wet=self.wet[(z-self.z)//16,(x-self.x)//16]
        return y,wet,None

    def growth(self,x,z,y):
        return map_coordinates(self.maps[:,:,0],[(z-self.z-8)/16,(x-self.x-8)/16],order=1,mode='nearest')

    def detail(self,x,z):
        l,t=self.origin
        coords=[(z-t-4)/8,(x-l-4)/8]
        return tuple(map_coordinates(r,coords,order=1,mode='nearest') for r in (self.veg,self.lava))

class Plateau(SparseRelief):
    def __init__(self,area):
        self.area=area
        region=area.zone
        self.bounds=LOCAL[region]
        self.x,self.z,self.X,self.Z=self.bounds
        self.limit=[self.x+160,self.z+160,self.X-160,self.Z-160]
        self.far=(*OUTER[region][:2],posts(region,'skyline')-area.origin[2])
        self.y=posts(region,'regional')-area.origin[2]
        self.grid=self.y.shape
        assert max(np.abs(self.far[2].min()),self.far[2].max())<2048
        self.basin=Cover(area,self.y)
        self.kind=np.zeros(self.grid,'u1')
        self.cover=np.zeros(self.grid,'u1')
        self.xz,src,self.idx=pages(region)
        self.inset=np.empty(src.shape,'f')
        self.attrs=np.empty(src.shape,'<u2')
        self.wide()
        self.rows=np.vstack([np.c_[r.y,r.width,r.kind] for r in area.roads])
        self.fine(src)
        del self.rows

    def grade(self,x,z,h,kinds,green):
        d,i=self.area.tree.query(np.c_[x.ravel(),z.ravel()],distance_upper_bound=16.,workers=4)
        q=np.flatnonzero(np.isfinite(d))
        level,width,material=self.rows[i[q]].T
        gap=d[q]-width
        lane=material!=2
        target=level-np.where(lane,.124,.158)
        blend=smooth(np.where(lane,8.25,5.9),1.84,gap)
        h.ravel()[q]+=blend*(target-h.ravel()[q])
        green.ravel()[q]*=smooth(.7,5.9,gap)
        kinds.ravel()[q[gap<2.4]]=4

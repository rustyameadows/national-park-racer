"""Ground, cover and separated road beds for the Pacific districts."""
import numpy as np
import rasterio
from rasterio.enums import Resampling
from rasterio.transform import from_origin
from rasterio.features import rasterize
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt as distance
from scipy.spatial import cKDTree
from country import FIELD, smooth
from paths import read,LOCAL,OUTER,CRS
from heights import posts,pages
from sparse import SparseRelief
from banks import hydro
import windows
from lagoon import Mouth

SEA=.78

def available(values,invalid):
    if invalid.any():
        j,i=distance(invalid,return_distances=False,return_indices=True)
        values[:,invalid]=values[:,j[invalid],i[invalid]]
    return values

def fetch(area):
    reg=read('imagery/orbits.json')['fields'][area.zone]
    with rasterio.open(FIELD/'imagery'/reg['file']) as ds:
        assert ds.crs.to_epsg()==CRS[area.zone]
        raw=ds.read().astype('f')
        return ds.bounds.left-area.origin[0],area.origin[1]-ds.bounds.top,available(raw,raw[0]==0)*.0000275-.2

def pix(field,x,z,order=1):
    return map_coordinates(field,np.broadcast_arrays(z,x),order=order,mode='nearest')

class LandCover:
    """Measured vegetation, albedo, coastal distance and woody canopy.

    Two observations are blended across the margin of the actual aerial
    flight. The wider Landsat grid fills the remaining field. The procedural
    scatter samples finer texture and measured heights at trunk locations.
    """
    def __init__(self,area,y):
        k=self.zone=area.zone
        self.x,self.z,X,Z=LOCAL[k]
        size=len(y)-1,y.shape[1]-1
        self.maps=np.zeros((*size,4),'f')
        x=self.x+np.arange(size[1])[None,:]*16+8
        z=self.z+np.arange(size[0])[:,None]*16+8
        left,top,raw=fetch(area)
        r,g,b,n=raw
        index=(n-r)/np.maximum(.025,n+r)
        brightness=np.clip((.39*r+.47*g+.14*b)*4.3,0,1)
        vegetation=smooth(.13,.72,index)
        forest=smooth(.32,.71,index)*smooth(.67,.25,brightness)
        for j,v in [(0,vegetation),(1,brightness),(3,forest)]:
            self.maps[:,:,j]=pix(gaussian_filter(v,.48),(x-left)/30-.5,(z-top)/30-.5)
        with rasterio.open(FIELD/'imagery'/(k+'-region.tif')) as src:
            assert src.crs.to_epsg()==CRS[k]
            l=src.bounds.left-area.origin[0]
            t=area.origin[1]-src.bounds.top
            pitch=max(src.res[0],4.)
            h,w=round(src.height*src.res[0]/pitch),round(src.width*src.res[0]/pitch)
            layer=src.read(out_shape=(4,h,w),resampling=Resampling.average).astype('f')
        self.origin=(l,t,pitch)
        self.zone=k
        j=(z-t)/pitch-.5;i=(x-l)/pitch-.5
        margin=np.minimum(np.minimum(i,w-1-i),np.minimum(j,h-1-j))
        missing=np.max(layer,axis=0)==0
        u=pix(gaussian_filter(missing.astype('f'),19.),i,j)
        weight=smooth(0,95,margin)*smooth(.45,0,u)
        r,g,b,n=layer
        v=(n-r)/np.maximum(n+r,1)
        self.veg=smooth(.021,.37,v)*smooth(35,119,n)
        if k=='sur':
            # Low evergreen scrub grows through the drier, pale slopes.
            # Calibrate against the Bixby gulch and Little Sur bank.
            self.veg=smooth(-.056,.316,v)*smooth(36.,119.,n)
        self.albedo=np.clip((r*.43+g*.47+b*.1-30)/196.,0.,1.)
        self.wood=smooth(.16,.34,v)*smooth(.77,.31,self.albedo)*smooth(55,128,n)
        if k=='red':
            self.wood=np.maximum(self.wood,smooth(.23,.365,v)*.91)
        for j0,field in [(0,self.veg),(1,self.albedo),(3,self.wood)]:
            hi=pix(gaussian_filter(field,3.27 if k in ('sur','leo') else 1.85),i,j)
            target=self.maps[:,:,j0]
            target+=weight*(hi-target)
        grid=from_origin(area.origin[0]+self.x,area.origin[1]-self.z,16,16)
        sea=hydro(k,'ocean')
        if k=='men':sea+=hydro(k,'river')
        wet=rasterize([(g,1) for g in sea],out_shape=size,transform=grid,dtype='uint8').astype(bool)
        # At 16 m resolution keep only plausible water. Shallow offshore
        # posts are hydroflattened at a different datum in each survey.
        cell=.25*(y[:-1,:-1]+y[1:,1:]+y[:-1,1:]+y[1:,:-1])
        self.wet=wet=(wet&(cell<3.3))|(cell<=1.15)
        self.maps[:,:,2]=np.clip(.5+(distance(wet)-distance(~wet))*.042,0,1)
        self.maps[wet,0]=0
        self.maps[wet,3]=0
        self.maps=np.clip(self.maps,0,1)
        print(k,'land cover',size,'ocean',int(wet.sum()),flush=True)

    def habitat(self):
        return np.rint(self.maps*255).astype('u1').reshape(-1,4)

    def shape(self,x,z,y):
        sea=pix(self.maps[:,:,2],(x-self.x)/16-.5,(z-self.z)/16-.5)
        cut=smooth(.22,.56,sea)*smooth(2.05,.96,y)
        # Keep the low shelves and stacks above the waves. Push flat
        # offshore grids well below every viewing distance of the sea.
        # Submerge only measured water. The higher dry strip is often
        # the entire usable beach. Blend down offshore to clear the
        # horizon without scooping a wall out of the wet sand.
        under=smooth(.97,.26,y)*smooth(.236,.816,sea)
        h=y+np.minimum(0,SEA-.169-y)*cut
        h-=under*(1.31+5.76*smooth(.6,1.,sea))
        wet=h<SEA
        return h,wet,sea

    def growth(self,x,z,y):
        cover=pix(self.maps[:,:,0],(x-self.x)/16-.5,(z-self.z)/16-.5)
        l,t,d=self.origin
        i=(x-l)/d-.5;j=(z-t)/d-.5
        m=np.minimum.reduce((i,j,self.veg.shape[1]-1-i,self.veg.shape[0]-1-j))
        amount=smooth(0.,64.,m)*.724
        live=pix(self.veg,i,j)
        return np.clip(cover+amount*(live-cover),0.,1.)*smooth(SEA,2.0,y)

    def detail(self,x,z):
        l,t,d=self.origin
        a=(x-l)/d-.5;b=(z-t)/d-.5
        return tuple(pix(v,a,b) for v in (self.veg,self.albedo,self.wood))

class Relief(SparseRelief):
    def __init__(self,area):
        self.area=area
        self.bounds=LOCAL[k:=area.zone]
        self.x,self.z,self.X,self.Z=self.bounds
        self.limit=[self.x+160,self.z+160,self.X-160,self.Z-160]
        horizon=posts(k,'skyline').copy()
        horizon-=smooth(1.8,1.18,horizon)*12.
        self.far=(*OUTER[k][:2],horizon)
        self.y=posts(k,'regional').copy()
        self.grid=self.y.shape
        assert max(abs(self.far[2].min()),self.far[2].max())<2048
        self.basin=LandCover(area,self.y)
        self.mouth=Mouth(area) if area.zone=='sur' else None
        self.kind=np.zeros(self.grid,'u1');self.cover=np.zeros(self.grid,'u1')
        self.xz,src,self.idx=pages(k)
        self.inset=np.empty(src.shape,'f')
        self.attrs=np.empty(src.shape,'<u2')
        self.wide()
        self.prepare()
        self.fine(src)
        self.joints()
        del self.bed,self.rows

    def prepare(self):
        points=[];data=[]
        for r in self.area.roads+self.area.backdrop:
            # Deck surfaces are carried explicitly. Do not fill the gap
            # under a bridge, or undercut the lower lane with an upper one.
            keep=r.structure==0
            fade=np.ones_like(r.y)
            for a,b,kind in r.spans:
                fade=np.minimum(fade,smooth(0.,3.,np.maximum(a-r.axis,r.axis-b)))
            points.append(r.p[keep])
            data.append(np.c_[r.y,r.width,r.material+0*r.y,r.bank,r.right,r.p,fade][keep])
        self.bed=cKDTree(np.vstack(points))
        self.rows=np.vstack(data)

    def grade(self,x,z,h,kinds,green):
        d,i=self.bed.query(np.column_stack((x.ravel(),z.ravel())),distance_upper_bound=16.,workers=4)
        windows.cut(self.area.zone,x,z,h,kinds,green)
        if self.mouth is not None:self.mouth.grade(x,z,h,green)
        q=np.flatnonzero(np.isfinite(d))
        level,width,material,bank,rx,rz,ex,ez,fade=self.rows[i[q]].T
        gap=d[q]-width
        lane=material!=2
        lateral=(x.ravel()[q]-ex)*rx+(z.ravel()[q]-ez)*rz
        target=level+bank*np.clip(lateral,-width,width)-np.where(lane,.145,.126)
        reach=np.where(lane,6.9,4.6)
        blend=smooth(reach,1.42,gap)*fade
        y=h.ravel()
        y[q]+=blend*(target-y[q])
        green.ravel()[q]*=1.-(1-smooth(.5,5.9,gap))*fade
        kinds.ravel()[q[(gap<2.15)&(blend>.62)]]=4

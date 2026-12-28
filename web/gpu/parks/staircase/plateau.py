"""The Claron amphitheater and Slickrock basin, measured in metres."""
import numpy as np
import rasterio
from rasterio.enums import Resampling
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt as distance
from scipy.spatial import cKDTree
from country import FIELD, smooth
from paths import read,LOCAL,OUTER,CRS
from heights import posts,pages
from sparse import SparseRelief
from paths import xy
from water import channels,WIDTH,DROPS
import boulder
from survey import unit

SUN=dict(bry=[.863,.442,-.247],ctr=[.741,.595,.313])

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

class Cover:
    """Vegetation, luminance, iron staining and canopy in a single world atlas.

    Reflectance from Landsat fills the extent. Resolve changes between
    pale domes, open red benches and tree crowns using the registered
    colour and infrared flight. Rock pigment uses chromaticity so a
    shaded limestone cap does not turn into red rock.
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
        bright=np.clip((.39*r+.47*g+.14*b)*3.13,0,1)
        green=smooth(.112,.655,index)
        stain=smooth(.06,.39,(r-b)/np.maximum(.024,r+b))
        woodland=smooth(.27,.64,index)*smooth(.74,.23,bright)
        for j,v in enumerate([green,bright,stain,woodland]):
            self.maps[:,:,j]=pix(gaussian_filter(v,.52),(x-left)/30-.5,(z-top)/30-.5)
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
        self.veg=smooth(.012,.276,v)*smooth(35,119,n)
        self.albedo=np.clip((r*.43+g*.47+b*.1-46)/190.,0.,1.)
        self.wood=smooth(.078,.228,v)*smooth(.74,.36,self.albedo)*smooth(40,114,n)
        self.oxide=smooth(.067,.298,(r-b)/np.maximum(r+b,12))
        self.oxide*=1.-.72*self.veg
        for col,field in enumerate([self.veg,self.albedo,self.oxide,self.wood]):
            hi=pix(gaussian_filter(field,8.4/pitch),i,j)
            target=self.maps[:,:,col]
            target+=weight*(hi-target)
        self.maps=np.clip(self.maps,0.,1.)
        self.fords=None
        self.flows={}
        if k=='ctr':
            segments=[]
            for name,rec in channels().items():
                q=xy(k,rec[:,1:3])
                radius=WIDTH[name]
                height=rec[:,3]-area.origin[2]
                flow=np.c_[q,height,np.full(len(q),radius),rec[:,0]]
                self.flows[name]=flow
                # Centre line and both pools. Leave space behind the hanging
                # sheet below the lip for its separate rock backing.
                if name=='calf':
                    use=np.ones(len(q),bool)
                    for f in DROPS.values():
                        s=rec[:,0]
                        use&=(s<=f['start'])|(s>=f['end'])
                    flow=flow[use]
                segments.append(flow)
            self.rivers=np.vstack(segments)
            self.fords=cKDTree(self.rivers[:,:2])
        print(k,'land cover',size,flush=True)

    def habitat(self):
        return np.rint(self.maps*255).astype('u1').reshape(-1,4)

    def shape(self,x,z,y):
        if self.fords is None:
            # Preserve the crown in the 16 m sheet. On the 2 m model
            # separate Thor's neck from its neighbour and cut through
            # the high fin behind the Peekaboo Loop. See stone.py.
            h=y.copy()
            if h.ndim==3:
                m=(x>75)&(x<119)&(z>-118)&(z<-77)
                d=np.hypot(x[m]-98.5,z[m]+98.5)
                h[m]=np.minimum(h[m],75.+1.62*np.maximum(0.,d-3.)**2)
                # The Queen's crown is only a few metres across. Retain
                # the height of the surveyed high point while resolving
                # the pedestal as carved geometry rather than a filled cone.
                m=(x>591)&(x<633)&(z>-268)&(z<-227)
                d=np.hypot(x[m]-612.3,z[m]+249.3)
                h[m]=np.minimum(h[m],5.6+.479*np.maximum(0.,d-4.)**2)
                m=(x>69)&(x<126)&(z>1461)&(z<1546)
                for ez,w in [(1504.,7.4),(1487.,4.8)]:
                    extent=np.hypot((x[m]-101.)/20.,(z[m]-ez)/w)
                    cut=smooth(1.12,.67,extent)
                    h[m]-=cut*np.maximum(0.,h[m]-(165.2+5.*extent**2))
            return h,np.zeros(h.shape,bool),None
        h=y.copy()
        wet=np.zeros(y.shape,bool)
        # Grade the ribbon before fitting the road. The creek is a separate
        # mesh. Its contact depth need not match its shaded edge.
        scan=(x<-10990)&(z>-5200)
        if scan.any():
            u,v=x[scan],z[scan]
            d,i=self.fords.query(np.c_[u,v],distance_upper_bound=10.,workers=3)
            keep=np.isfinite(d)
            ids=np.flatnonzero(scan)[keep]
            q=self.rivers[i[keep]]
            height=q[:,2];width=q[:,3]
            dist=d[keep]
            weight=smooth(width+2.7,width*.73,dist)
            bank=height-.48+.54*smooth(.46*width,width+1.,dist)
            h.flat[ids]+=weight*(bank-h.flat[ids])
            wet.flat[ids]=dist<width
        if x.min()<-15000:
            for f in DROPS.values():
                px,pz=xy('ctr',f['pool'][:2])
                if x.max()<px-42 or z.min()>pz+42 or z.max()<pz-42:continue
                lx,lz=xy('ctr',f['lip'][:2])
                speed=np.hypot(px-lx,pz-lz)
                dx,dz=(px-lx)/speed,(pz-lz)/speed
                a,b=f['radius']
                u=(x-lx)*dx+(z-lz)*dz
                v=(z-lz)*dx-(x-lx)*dz
                d=np.hypot(v/a,(u-speed)/b)
                high=f['lip'][2]-1850
                low=f['pool'][2]-1850
                bed=low-1.22+.53*smooth(.6,1.,d)
                cut=smooth(1.31,.84,d)*smooth(-.35,2.7,u)
                h+=cut*(np.minimum(bed,h)-h)
                # Open the well behind the falling sheet and preserve
                # the incoming lip and the dry rim on both sides.
                # Cut back into the cliff before fitting the overhang.
                # The rear wall turns over ~2 relief cells behind the lip.
                # The lip is a solid mesh, not a stretched heightfield.
                cap=smooth(-12,-5,u)*smooth(.6,-3.9,u)*smooth(7.1,3.5,abs(v))
                h+=cap*(high-.22-h)
                neck=a*.84+1.48
                well=smooth(neck+1.9,neck-1.3,abs(v))*smooth(-6.45,-1.72,u)*smooth(speed+4,speed-2.4,u)
                h+=well*(np.minimum(low-1.,h)-h)
                wet|=(cut>.55)|(well>.6)
        if z.min() < -3060 and x.min() < -17140:boulder.bed(x,z,h,wet)
        return h,wet,None

    def growth(self,x,z,y):
        cover=pix(self.maps[:,:,0],(x-self.x)/16-.5,(z-self.z)/16-.5)
        l,t,d=self.origin
        i=(x-l)/d-.5;j=(z-t)/d-.5
        m=np.minimum.reduce((i,j,self.veg.shape[1]-1-i,self.veg.shape[0]-1-j))
        live=pix(self.veg,i,j)
        return np.clip(cover+.81*smooth(0.,54.,m)*(live-cover),0.,1.)

    def detail(self,x,z):
        l,t,d=self.origin
        a=(x-l)/d-.5;b=(z-t)/d-.5
        return tuple(pix(v,a,b) for v in (self.veg,self.albedo,self.wood,self.oxide))

class Relief(SparseRelief):
    def __init__(self,area):
        self.area=area
        self.bounds=LOCAL[k:=area.zone]
        self.x,self.z,self.X,self.Z=self.bounds
        self.limit=[self.x+160,self.z+160,self.X-160,self.Z-160]
        horizon=posts(k,'skyline').copy()
        horizon-=area.origin[2]
        self.far=(*OUTER[k][:2],horizon)
        self.y=posts(k,'regional')-area.origin[2]
        self.grid=self.y.shape
        assert max(abs(self.far[2].min()),self.far[2].max())<2048
        self.basin=Cover(area,self.y)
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
            data.append(np.c_[r.y,r.width,r.kind,r.bank,r.right,r.p,fade][keep])
        self.bed=cKDTree(np.vstack(points))
        self.rows=np.vstack(data)

    def grade(self,x,z,h,kinds,green):
        d,i=self.bed.query(np.column_stack((x.ravel(),z.ravel())),distance_upper_bound=16.,workers=4)
        q=np.flatnonzero(np.isfinite(d))
        level,width,material,bank,rx,rz,ex,ez,fade=self.rows[i[q]].T
        gap=d[q]-width
        lane=material!=2
        lateral=(x.ravel()[q]-ex)*rx+(z.ravel()[q]-ez)*rz
        target=level+bank*np.clip(lateral,-width,width)-np.where(lane,.145,.126)
        reach=np.where(lane,5.24,3.38)
        blend=smooth(reach,1.24,gap)*fade
        y=h.ravel()
        y[q]+=blend*(target-y[q])
        green.ravel()[q]*=1.-(1-smooth(.5,5.9,gap))*fade
        kinds.ravel()[q[(gap<2.15)&(blend>.62)]]=4

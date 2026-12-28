"""The San Juan, Cedar Mesa and White Canyon, measured in metres."""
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
from water import river
from arches import FRAME, floor, SITES
from paths import utm
from survey import unit

SUN=dict(mes=[.768,.528,.362])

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
    shaded sandstone cap does not turn into red rock.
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
        # Overlay only the registered flight windows. The satellite
        # remains visible outside them, with a feather inside every edge.
        self.sheets=[]
        spec=read('imagery/register.json')['sheets']
        for name in ('desert','bends','south','san-juan','gods','muley','plateau','cedar','approach','bridges'):
            rec=spec['mes-'+name]
            with rasterio.open(FIELD/'imagery'/rec['file']) as src:
                assert src.crs.to_epsg()==CRS[k]
                l=src.bounds.left-area.origin[0]
                t=area.origin[1]-src.bounds.top
                pitch=src.res[0]
                layer=src.read().astype('f')
                assert layer.max(axis=0).min()>0,rec['file']
            h,w=layer.shape[1:]
            r,g,b,n=layer
            v=(n-r)/np.maximum(n+r,1)
            veg=smooth(.015,.275,v)*smooth(35,119,n)
            albedo=np.clip((r*.43+g*.47+b*.1-46)/190.,0.,1.)
            wood=smooth(.073,.215,v)*smooth(.73,.36,albedo)*smooth(43,112,n)
            oxide=smooth(.056,.307,(r-b)/np.maximum(r+b,12))*(1.-.72*veg)
            j0=max(0,int((t-self.z)//16))
            i0=max(0,int((l-self.x)//16))
            j1=min(size[0],int((t+pitch*h-self.z)//16)+1)
            i1=min(size[1],int((l+pitch*w-self.x)//16)+1)
            j=(z[j0:j1]-t)/pitch-.5
            i=(x[:,i0:i1]-l)/pitch-.5
            margin=np.minimum(np.minimum(i,w-1-i),np.minimum(j,h-1-j))
            weight=smooth(0,168./pitch,margin)
            fields=(veg,albedo,wood,oxide)
            for col,field in enumerate([veg,albedo,oxide,wood]):
                hi=pix(gaussian_filter(field,9.2/pitch),i,j)
                target=self.maps[j0:j1,i0:i1,col]
                target+=weight*(hi-target)
            self.sheets.append((l,t,pitch,w,h,np.rint(np.stack(fields)*255.).astype('u1')))
        self.maps=np.clip(self.maps,0.,1.)
        w=river()
        self.rivers=np.c_[xy(k,w[:,1:3]),w[:,3]-area.origin[2],w[:,4],w[:,0]]
        self.fords=cKDTree(self.rivers[:,:2])
        self.flows={'sanjuan':self.rivers}
        print(k,'land cover',size,flush=True)

    def habitat(self):
        return np.rint(self.maps*255).astype('u1').reshape(-1,4)

    def shape(self,x,z,y):
        h=y.copy()
        wet=np.zeros(y.shape,bool)
        # Maintain two distinct surfaces at the bridges. Cut the height
        # field down to the creek, then restore the measured spans in stone.
        if z.min()<-33500:
            for k in FRAME:
                a,b=xy('mes',SITES[k][:2])
                m=(abs(x-a)<74)&(abs(z-b)<74)
                if not m.any():continue
                p=utm('mes',np.c_[x[m],z[m]])
                h[m]=floor(k,p,h[m]+1500.)-1500.
        # Project onto a local segment to keep river banks continuous
        # at the 4 m sampling interval, particularly at gravel bars.
        scan=(x>-5620)&(x<5450)&(z>5860)&(z<14300)
        if scan.any():
            pts=np.c_[x[scan],z[scan]]
            d,i=self.fords.query(pts,distance_upper_bound=53.,workers=3)
            keep=np.isfinite(d)
            ids=np.flatnonzero(scan)[keep]
            q=self.rivers[i[keep]]
            prev=self.rivers[np.maximum(0,i[keep]-1)]
            foll=self.rivers[np.minimum(len(self.rivers)-1,i[keep]+1)]
            delta=pts[keep]-q[:,:2]
            vec=np.where(np.sum((foll-prev)[:,:2]*delta,axis=1)[:,None]>0,foll,prev)-q
            f=np.clip(np.sum(delta*vec[:,:2],axis=1)/np.maximum((vec[:,:2]**2).sum(axis=1),.001),0,1)
            best=q+vec*f[:,None]
            H,width=best[:,2],best[:,3]
            dist=np.linalg.norm(pts[keep]-best[:,:2],axis=1)
            d=dist-width
            shape=H-1.12+1.23*smooth(-5.,2.,d)
            h.flat[ids]+=smooth(5.,-.25,d)*(shape-h.flat[ids])
            wet.flat[ids]=dist<width
        return h,wet,None

    def texture(self,x,z,channels):
        x,z=np.broadcast_arrays(x,z)
        u=(x-self.x)/16-.5;v=(z-self.z)/16-.5
        out=[pix(self.maps[:,:,j],u,v) for j in (0,1,3,2)[:channels]]
        left,right,up,down=x.min(),x.max(),z.min(),z.max()
        for l,t,pitch,w,h,sheet in self.sheets:
            if right<l or left>=l+w*pitch or down<t or up>=t+h*pitch:continue
            m=(x>=l)&(x<l+w*pitch)&(z>=t)&(z<t+h*pitch)
            if not m.any():continue
            i=(x[m]-l)/pitch-.5;j=(z[m]-t)/pitch-.5
            a=smooth(0.,96./pitch,np.minimum(np.minimum(i,w-1-i),np.minimum(j,h-1-j)))
            for target,source in zip(out,sheet):
                target[m]+=a*(pix(source,i,j)/255.-target[m])
        return tuple(out)

    def growth(self,x,z,y):
        return np.clip(self.texture(x,z,1)[0],0.,1.)

    def detail(self,x,z):
        return self.texture(x,z,4)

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

"""The height field is earth only. Tread, bridge and tunnel are separate."""
from functools import cached_property
import numpy as np
from scipy.ndimage import distance_transform_edt, map_coordinates, gaussian_filter
from scipy.spatial import cKDTree
import shapely as sh
from PIL import Image

from survey import FIELD, GRIDS, DETAILS, surface, smooth, panorama, read, distances, interp


# Trace on orthos/abbott-plan.jpg, 0.6 m per pixel. The dark strip below
# the south shore is canopy shadow. Keep the island a separate ring.
LAKE=[(400,204),(418,199),(452,202),(467,197),(528,218),(544,242),(567,308),
      (560,342),(573,372),(633,392),(655,417),(685,475),(711,486),(751,548),
      (756,587),(815,651),(878,716),(856,830),(769,815),(705,808),(616,816),
      (535,819),(512,805),(470,782),(441,749),(395,714),(343,701),(297,681),
      (263,650),(221,609),(209,554),(218,493),(250,465),(319,404),(342,368),
      (356,318),(398,286)]
ISLAND=[(470,330),(482,321),(497,328),(515,355),(504,383),(483,391),(466,374)]


def shore(area):
    def world(ring):
        return np.array(ring)*.6+[-300,-300]
    p=sh.Polygon(world(LAKE),[world(ISLAND)])
    # Smooth the short digitised chords while preserving the concave shore.
    return p.buffer(5).buffer(-10).buffer(5)


def nearest(mask,pitch):
    return distance_transform_edt(~mask)*pitch


def ground_cover(name,e,n):
    # Variation on the 2021 air photo separates open hayfields from woods.
    # Road, shoreline and building exclusions are applied after this prior.
    if name=='cove':
        rgb=np.array(Image.open(FIELD/'orthos/cove.jpg'),dtype='f')
        grey=rgb.mean(axis=2)
        sigma=gaussian_filter(grey**2,2.8)-gaussian_filter(grey,2.8)**2
        amount=smooth(64,320,sigma)*smooth(181,115,gaussian_filter(grey,1.8))
        return map_coordinates(gaussian_filter(amount,1.4),[(3946000-n)*.25-.5,(e-241000)*.25-.5],order=1,mode='nearest')
    if name=='peaks':
        # West meadow and the field east of the lodge, then unbroken forest.
        x,z=e-623400,4145300-n
        west=np.hypot((x+135)/164,(z+35)/107)
        lawn=np.hypot((x-110)/208,(z+123)/164)
        return smooth(.84,1.1,np.minimum(west,lawn))
    return np.ones_like(e)


def skyline(x,z,far):
    a,b,h=far
    return map_coordinates(h,[(z-b)/32,(x-a)/32],order=1,mode='nearest')


def pack_h(h):
    return np.clip(np.rint(h*16)+32768,0,65535).astype('<u2')


class Plate:
    """2 metre survey under the road, with a 32 metre horizon around it."""
    def __init__(self,area,far,cache):
        self.area=area
        self.far=far
        self.pitch=1 if area.name=='sugar' else 2
        self.paths=np.vstack([r.p for r in area.roads])
        lo=self.paths.min(axis=0)
        hi=self.paths.max(axis=0)
        self.x,self.z=np.floor((lo-540)/1024).astype(int)*1024
        self.X,self.Z=np.ceil((hi+540)/1024).astype(int)*1024
        self.width,self.depth=(self.X-self.x)//self.pitch+1,(self.Z-self.z)//self.pitch+1
        self.bounds=list(map(int,(self.x,self.z,self.X,self.Z)))
        self.limit=list(map(int,(self.x+260,self.z+260,self.X-260,self.Z-260)))
        self.grid=(self.depth,self.width)
        self.xs,self.zs=np.arange(self.x,self.X+1,self.pitch,dtype='f'),np.arange(self.z,self.Z+1,self.pitch,dtype='f')
        # Cache only within the caller's scratch directory. Include all
        # placement code so a crest edit can never leave stale tire contact.
        from hashlib import sha256
        from pathlib import Path
        source=sha256()
        for module in ('land.py','survey.py','itinerary.py'):
            source.update(Path(__file__).with_name(module).read_bytes())
        for key in (area.name,DETAILS.get(area.name)):
            if key:
                source.update(repr(GRIDS[key]).encode())
                source.update((FIELD/'terrain'/(key+'.tif')).read_bytes())
        if area.name=='cove':
            source.update((FIELD/'orthos/cove.jpg').read_bytes())
        source.update(repr(far[:2]).encode())
        source.update(far[2].tobytes())
        for r in area.roads:
            for column in (r.p,r.y,r.bank,r.structure,r.width,r.kind):source.update(column.tobytes())
        self.cache=cache/(area.name+'-'+source.hexdigest()[:12]+'-terrain.npz')
        if self.cache.exists():
            sheet=np.load(self.cache)
            self.y,self.kind,self.cover=sheet['y'],sheet['kind'],sheet['cover']
            assert self.y.shape==self.grid
        else:
            self.build()
            np.savez(self.cache,y=self.y,kind=self.kind,cover=self.cover)
        print(area.name,self.bounds,self.grid,'heights',self.y.min(),self.y.max(),flush=True)

    def build(self):
        name=self.area.name
        self.kind=np.zeros(self.grid,np.uint8)
        self.y=np.empty(self.grid,'f')
        self.cover=np.empty(self.grid,'f')
        x0,y0,x1,y1=GRIDS[name]['bounds']
        # The three Skyline tiles form an L. The empty southwest corner of
        # other rectangles comes from the registered horizon instead.
        for j in range(0,self.depth,184):
            x,z=np.meshgrid(self.xs,self.zs[j:j+184])
            e,n=self.area.geo(x,z)
            h=surface(name,e,n)-self.area.origin[2]
            back=skyline(x,z,self.far)
            d=np.minimum(np.minimum(e-x0,x1-e),np.minimum(n-y0,y1-n))
            if name=='fork':
                a,b,c,f=GRIDS['grotto']['bounds']
                d=np.maximum(d,np.minimum(np.minimum(e-a,c-e),np.minimum(n-b,f-n)))
            if name=='ridge':
                d=np.minimum(d,np.maximum(e-730000,4280000-n))
            hw=np.minimum(np.minimum(x-self.x,self.X-x),np.minimum(z-self.z,self.Z-z))
            self.y[j:j+len(z)]=back+(h-back)*smooth(6,90,d)*smooth(48,248,hw)
            self.cover[j:j+len(z)]=ground_cover(name,e,n)
        if name=='peaks':
            sel=(abs(self.zs)<335)[:,None]&(abs(self.xs)<335)[None,:]
            i,j=np.where(sel)
            wet=np.zeros(self.grid,bool)
            wet[i,j]=sh.contains_xy(shore(self.area),self.xs[j],self.zs[i])
            outside=nearest(wet,self.pitch)
            self.y[wet]=-.69-np.minimum(5,nearest(~wet,self.pitch)[wet]*.24)
            self.y=np.where((~wet)&(outside<60),np.maximum(self.y,-.37+np.minimum(.6,outside*.1)),self.y)
            self.cover*=smooth(1,8,outside)
            self.kind[wet]=80
        for r in self.area.roads:
            self.grade(r)
        # A road crossing a previously fitted lane must never close it.
        for r in reversed(self.area.roads):
            self.grade(r,overlay=True)
        self.y=(pack_h(self.y).astype('f')-32768)/16
        self.cover=np.clip(np.round(self.cover*255),0,255).astype('u1')

    def grade(self,r,overlay=False):
        # A sparse mask keeps the nearest-axis solve on the shoulder only.
        p=r.p
        radius=11 if overlay else 51
        lo=np.maximum(np.floor((p.min(axis=0)-[self.x,self.z]-radius)/self.pitch).astype(int),0)
        hi=np.minimum(np.ceil((p.max(axis=0)-[self.x,self.z]+radius)/self.pitch).astype(int),[self.width,self.depth])
        sl=np.s_[lo[1]:hi[1],lo[0]:hi[0]]
        seeds=np.zeros(self.y[sl].shape,bool)
        x,z=(np.rint((p-[self.x,self.z])/self.pitch).astype(int)-lo).T
        seeds[z,x]=True
        # Process a wide area in slabs to bound the working set.
        tree=cKDTree(p)
        size=radius//self.pitch+2
        for off in range(0,len(seeds),256):
            a,b=max(0,off-size),min(len(seeds),off+256+size)
            selected=seeds[a:b]
            if not selected.any():continue
            mask=nearest(selected,self.pitch)[off-a:off-a+256]<radius
            i,j=np.nonzero(mask)
            if not len(i):continue
            i+=off+lo[1];j+=lo[0]
            xz=np.c_[self.xs[j],self.zs[i]]
            d,k=tree.query(xz)
            lateral=np.sum((xz-p[k])*r.right[k],axis=1)
            h=r.y[k]+lateral*r.bank[k]
            gap=d-r.width[k]
            t=r.axis[k]
            bed=self.y[i,j]
            bridge=r.structure[k]==1
            tunnel=r.structure[k]==2
            radius_grading=10 if r.material==1 else 5
            level=h-.28-.12*np.minimum(1,np.maximum(0,gap))
            if not overlay:
                # Keep the ground low enough that a wheel on the sloped
                # shoulder cannot catch a terrain triangle through the deck.
                grade=1-smooth(1.25,radius_grading,gap)
                level=np.where(bridge,np.minimum(level-.62,bed),level)
                if r.name=='tunnel':
                    inside=np.minimum(t-9084,9278-t)
                    roof=h+9.6+np.maximum(0,inside-10)*.17
                    level=np.where(tunnel,np.maximum(bed,roof),level)
                    cut=1-smooth(0,6,np.maximum(0,inside))
                    level=np.where(tunnel,level+(h-.4-level)*cut,level)
                    grade=np.where(tunnel,1-smooth(0,9,gap),grade)
                    # Punch only the two entrances. Keep the massif overhead
                    # in flight, and clear full triangles around the opening.
                    self.kind[i,j]=np.where((inside>-0.2)&(inside<8)&(gap<3.15),70,self.kind[i,j])
                self.y[i,j]=bed+(level-bed)*grade
                # Keep the open side of a ledge open. Tree locations are
                # fixed in the map, independent of frame, player or camera.
                clear=2.4 if r.half>3 else .8
                if r.name=='viaduct':
                    clear=np.where(bridge,17.,3.4)
                v=smooth(clear,clear+5,gap)
                self.cover[i,j]*=v
                if r.name=='lake':
                    self.cover[i,j]*=np.where((t>645)&(t<1120),1,smooth(3,25,d))
                self.kind[i,j]=np.where((gap<2.4)&~bridge&~tunnel&(self.kind[i,j]!=70),4,self.kind[i,j])
            else:
                inroad=(gap<=.75)&~tunnel
                self.y[i,j]=np.where(inroad,np.minimum(bed,h-.28),bed)

    def field(self,x,z):
        ix=(np.asarray(x)-self.x)/self.pitch
        iz=(np.asarray(z)-self.z)/self.pitch
        return map_coordinates(self.y,[iz,ix],order=1,mode='nearest')

    def bytes(self):
        out=np.zeros((*self.grid,4),'u1')
        out[:,:,:2].view('<u2')[:,:,0]=pack_h(self.y)
        out[:,:,2]=self.cover
        out[:,:,3]=self.kind
        return out.reshape(-1,4)

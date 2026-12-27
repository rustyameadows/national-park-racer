"""Survey surfaces, channel cuts and independent deck contact for Island Time."""
from hashlib import sha256
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree
import shapely as sh

from voyage import FIELD, smooth, read
from paths import project
from landform import surface, blend, lookup
from cover import canopy
from land import Plate, pack_h, skyline, nearest

SHEETS = {
    'AKAK':([-2048,-2048,5120,2048],2,[-57344,-20480]),
    'HILO':([-1024,-1024,2048,1024],1,[-65536,-32768]),
    'HAVO':([-11264,-11264,12288,11264],4,[-53248,-63488]),
}
SHEETS['COCR']=SHEETS['HAVO']
# x,z, horizontal normal of the drop, lip, pool (absolute metres).
DROPS = [
    (-785.,305.,(.851,-.525),373.,238.28),
    (-510.,-142.,(.518,.855),319.,247.),
]


def panorama(area):
    """The mountain horizon exceeds 4,000 m. Use 1/4 m far-page units."""
    x0,z0=SHEETS[area.code][-1]
    # Both crests and room for atmospheric fade on every sheet. The
    # southern edge from the falls, and the northern edge from the rim,
    # have to extend farther than the road book's square overview.
    cols,rows={'HILO':(2561,2305),'AKAK':(2305,2689)}.get(area.code,(3073,2945))
    x,z=np.meshgrid(x0+np.arange(cols)*32,z0+np.arange(rows)*32)
    e,n=area.geo(x,z)
    elev=lookup('island',blend('island')[0],e,n)
    elev=np.where(n>2215200,-4,elev)
    # No extension of a plateau over missing coastal data.
    elev=np.where(elev<=.12,-4.,elev)-area.origin[2]
    return x0,z0,(np.rint(elev*4)*.25).astype('f')


def cascade(x,z,number):
    """Infall line and lip shared by cliff cut, ledges, water and foam."""
    cx,cz,f,lip,pool=DROPS[number]
    u=(x-cx)*f[0]+(z-cz)*f[1]
    v=(z-cz)*f[0]-(x-cx)*f[1]
    u=u-(.006*v*v+1.4*np.sin(v*.091))
    return u,v


def rim(number,u,v):
    cx,cz,f,lip,pool=DROPS[number]
    axial=u+.006*v*v+1.4*np.sin(v*.091)
    return cx+axial*f[0]-v*f[1],cz+axial*f[1]+v*f[0]


def traverse(d):
    """The broad level portion of the trail inside the crater."""
    return smooth(377,423,d)*smooth(1670,1615,d)


def gorge(x,z,h):
    # Recess at the foot, a gently cupped lip and projecting side walls.
    # Cross-fade into the mapped canyon, leaving its unsurveyed floor low.
    for i,(_,__,f,lip,base) in enumerate(DROPS):
        u,v=cascade(x,z,i)
        radius=1. if i==0 else .68
        d=np.hypot((u-16)/1.3,v)
        amount=smooth(97*radius,43*radius,d)
        width=(21+17*smooth(0,46,u))*radius
        wet=1-smooth(width*.80,width*1.08,abs(v))
        bottom=base-2.36+4.6*(1-wet)
        cliff=lip+4.3*(1-smooth(31,6,abs(v)))+2*np.sin(v*.16)*smooth(6,28,abs(v))
        cliff+=smooth(-3,-56,u)*3.5
        # Recess the support inside the authored wall. The east-facing
        # flat span of the older grid rounded the whole cataract into a hill.
        cut=smooth(3,36,lip-bottom)*smooth(36*radius,8*radius,abs(v))
        # Leave a full coarse cell behind the base of the fine wall.
        # Otherwise the 2 m diagonal can poke through the overhang as a
        # green spike where the cliff is undercut at the plunge pool.
        recess=smooth(32*radius,18*radius,abs(v))
        face=1-smooth(-4.8,1.3,u+cut*1.9+2.68*recess)
        bank=bottom+(cliff-bottom)*face
        h+=amount*(bank-h)
    # Cut a view from the game rail to the lower pool. Protection at the
    # rim uses the nearest actual track and the physical railing, not a hole
    # in the receiver. Blend outward for the two independent photo angles.
    along=(x+761)*.876-(z-291)*.482
    across=(z-291)*.876+(x+761)*.482
    cone=smooth(-4,11,along)*smooth(224,180,along)*smooth(73,17,abs(across))
    h-=np.maximum(h-(235.1+.49*np.clip(along,0,215)),0)*cone
    return h


def pond():
    f=next(f for f in read('data/features.geojson')['features'] if f['id']=='hilhyd12/1930343')
    return project(f).buffer(2.2).buffer(-3.1).buffer(1.65)


def entrance_vectors(area):
    # The same centre and line are consumed by the little stream meshes.
    for s,total,drop in [(223,67,4.7),(554,72,4.4)]:
        t=np.linspace(-total,total,2*total+1)
        r=area.main
        pos=r.pos(s+np.sin(t/12)*4+np.sin(t/4.1)*.95,t)
        # Both are local artistic channels, no claim of an NHD tributary.
        sign=-1 if s==223 else 1
        pos[:,1]=r.pos(s)[1]-drop+sign*t*.073+np.sin(t*.19)*.1
        yield t,pos


class Earth(Plate):
    def __init__(self,area,far,cache):
        self.area,self.far=area,far
        self.code=area.code
        self.bounds,self.pitch,_=SHEETS[area.code]
        self.x,self.z,self.X,self.Z=self.bounds
        self.limit=[self.x+230,self.z+230,self.X-230,self.Z-230]
        self.paths=np.vstack([r.p for r in area.roads])
        self.xs=np.arange(self.x,self.X+1,self.pitch,dtype='f')
        self.zs=np.arange(self.z,self.Z+1,self.pitch,dtype='f')
        self.width,self.depth=len(self.xs),len(self.zs)
        self.grid=(self.depth,self.width)
        # Only unchanged fitted roads and source windows can reuse a sheet.
        digest=sha256()
        for file in [Path(__file__),FIELD/'landform.py',
                     FIELD/'cover.py',FIELD/'data/features.geojson',FIELD/'terrain/grids.json',
                     FIELD/'cover/inventory.json']:
            digest.update(file.read_bytes())
        if area.code=='AKAK':
            digest.update(Path(__file__).with_name('basins.py').read_bytes())
            digest.update((FIELD/'paths.py').read_bytes())
            from basins import Rivers
            self.rivers=Rivers(self)
        if area.code in ('HAVO','COCR'):
            for file in (Path(__file__).with_name('strata.py'),Path(__file__).with_name('insets.py'),
                         FIELD/'volcanic.py',
                         FIELD/'terrain/local/surfaces.json'):
                digest.update(file.read_bytes())
        for r in area.roads:
            for a in [r.p,r.y,r.width,r.kind,r.structure,r.bank,r.axis]:
                digest.update(a.tobytes())
        cache=cache/('island-'+digest.hexdigest()[:20]+'.npz')
        if cache.is_file():
            with np.load(cache) as f:
                self.y,self.kind,self.cover=f['y'],f['kind'],f['cover']
        else:
            self.build()
            np.savez(cache,y=self.y,kind=self.kind,cover=self.cover)
        self.insets=None
        if self.code in ('HAVO','COCR'):
            from insets import Relief,pack
            extra=cache.with_suffix('.npy')
            if not extra.is_file():
                np.save(extra,pack(self))
            self.insets=Relief(self,np.load(extra))
            from banks import tie_trail
            tie_trail(self)
        print('Sheet',area.name,self.grid,self.y.min(),self.y.max(),flush=True)

    def build(self):
        self.kind=np.zeros(self.grid,'u1')
        self.cover=np.empty(self.grid,'f')
        self.y=np.empty(self.grid,'f')
        if self.code=='HILO':
            garden=pond()
            sh.prepare(garden)
        for j in range(0,self.depth,122):
            x,z=np.meshgrid(self.xs,self.zs[j:j+122])
            section=slice(j,j+len(z))
            e,n=self.area.geo(x,z)
            h=surface(self.code,e,n)
            green=canopy(self.code,e,n)
            if self.code=='AKAK':
                if -480<z[0,0]<600:
                    region=(x<-250)&(x>-972)
                    h[region]=gorge(x[region],z[region],h[region])
            if self.code=='HILO':
                inside=sh.contains_xy(garden,e,n)
                h[inside]=-1.07
                # At the gardens, water is the actual pond plus ocean voids.
                # Retain low dry islands even where a mixed pixel is dark.
                garden_area=(x>122)&(x<282)&(z>-158)&(z<59)&~inside
                h[garden_area]=np.maximum(h[garden_area],.66)
                green=np.maximum(.37,green)
            ocean=h<=.16
            h[ocean]=-3.8 if self.code!='HILO' else -1.45
            self.kind[section]=np.where(ocean,80,0)
            green[ocean]=0
            back=skyline(x,z,self.far)
            d=np.minimum(np.minimum(x-self.x,self.X-x),np.minimum(z-self.z,self.Z-z))
            self.y[section]=back+(h-self.area.origin[2]-back)*smooth(36,203,d)
            self.cover[section]=green
        if self.code in ('HAVO','COCR'):
            import strata
            strata.refine(self)
        if self.code=='AKAK':
            self.hydrology()
        if self.code=='HILO':
            # In the one-metre grid the spur to the old masonry alternates
            # between ground and cap returns. Support the visible cap with
            # its measured high line rather than leaving it above the kart.
            sl,(x,z)=self.selection(230,-461,254,-451)
            y=self.y[sl]
            span=np.maximum(abs(x-241.4)-6.65,abs(z+455.94-.065*(x-241.4))-.69)
            w=smooth(2.1,.07,span)
            y+=w*(1.366-y)
            self.kind[sl][w>.6]=0
        for path in self.area.roads:
            self.grade(path)
        for path in reversed(self.area.roads):
            self.grade(path,True)
        if 'iki' in self.area.by:
            # Two switchbacks can occupy a single cell. Clear all four
            # corners touched by the lower tread and retain the upper mesh.
            r=self.area.by['iki']
            for x in np.linspace(-r.half-.2,r.half+.2,7):
                q=r.pos(r.axis,x)
                ij=np.floor((q[:,[0,2]]-[self.x,self.z])/self.pitch).astype(int)
                for i,j in [(0,0),(1,0),(0,1),(1,1)]:
                    np.minimum.at(self.y,(ij[:,1]+i,ij[:,0]+j),q[:,1]-.21+.133*traverse(r.axis))
        self.y=(pack_h(self.y).astype('f')-32768)/16
        self.cover=np.rint(np.clip(self.cover,0.,1.)*255).astype('u1')

    def field(self,x,z):
        if self.insets is None:return super().field(x,z)
        from insets import triangle
        x,z=np.broadcast_arrays(x,z)
        u=np.clip((x-self.x)*.25,0,self.width-1)
        v=np.clip((z-self.z)*.25,0,self.depth-1)
        i=np.minimum(u.astype(int),self.width-2)
        j=np.minimum(v.astype(int),self.depth-2)
        y=triangle(self.y[j,i],self.y[j,i+1],self.y[j+1,i],self.y[j+1,i+1],u-i,v-j)
        return y+self.insets.height(x,z)

    def index(self,x,z):
        j=np.clip(np.rint((x-self.x)/self.pitch).astype(int),0,self.width-1)
        i=np.clip(np.rint((z-self.z)/self.pitch).astype(int),0,self.depth-1)
        return i,j

    def selection(self,x,z,X,Z):
        col=slice(max(0,int((x-self.x)//self.pitch)),min(self.width,int((X-self.x)//self.pitch)+1))
        row=slice(max(0,int((z-self.z)//self.pitch)),min(self.depth,int((Z-self.z)//self.pitch)+1))
        return (row,col),np.meshgrid(self.xs[col],self.zs[row])

    def hydrology(self):
        self.rivers.carve(self)
        for t,pos in entrance_vectors(self.area):
            p=pos[:,[0,2]]
            sl,(x,z)=self.selection(*(p.min(0)-13),*(p.max(0)+13))
            dis,k=cKDTree(p).query(np.stack((x,z),axis=-1))
            weight=smooth(11.,3.8,dis)*smooth(abs(t[0]),abs(t[0])*.6,abs(t[k]))
            h=self.y[sl]
            h+=weight*(pos[k,1]-.48-h)
            self.kind[sl][(dis<3.25)&(weight>.85)]=81

    def grade(self,r,overlay=False):
        # Sparse solve around the road surface. Large elevation corrections
        # need a wider bank than ordinary repaving. The final pass clamps the
        # underside without laying new ground over already placed bridges.
        radius=12 if overlay else (64 if r.name=='falls' else 36)
        p=r.p
        lo=np.maximum(np.floor((p.min(0)-[self.x,self.z]-radius)/self.pitch).astype(int),0)
        hi=np.minimum(np.ceil((p.max(0)-[self.x,self.z]+radius)/self.pitch).astype(int),[self.width,self.depth])
        seeds=np.zeros(tuple((hi-lo)[::-1]),bool)
        jj,ii=(np.rint((p-[self.x,self.z])/self.pitch).astype(int)-lo).T
        seeds[ii,jj]=True
        tree=cKDTree(p)
        halo=radius//self.pitch+2
        for off in range(0,len(seeds),248):
            a,b=max(0,off-halo),min(len(seeds),off+248+halo)
            part=seeds[a:b]
            if not part.any():continue
            i,j=np.nonzero(nearest(part,self.pitch)[off-a:off-a+248]<radius)
            if not len(i):continue
            i+=off+lo[1]
            j+=lo[0]
            pts=np.c_[self.xs[j],self.zs[i]]
            d,k=tree.query(pts)
            delta=pts-p[k]
            lane=(delta*r.right[k]).sum(1)
            h=r.y[k]+lane*r.bank[k]
            gap=d-r.width[k]
            bed=self.y[i,j]
            deck=r.structure[k]==1
            floor=h-.21-self.pitch*.061
            if r.name=='iki':
                # The worn trace crosses the old lake almost flush with
                # the flow. Retain the deeper bench on both switchbacks.
                floor+=.341*traverse(r.axis[k])
                # Close the step along the path by the upper parking spur.
                floor+=.263*smooth(3420,3495,r.axis[k])*smooth(3651,3582,r.axis[k])
            if r.name in ('craterTrail','rimPath','vent','cinder','Rim path','Uēkahuna path','ikiRoad'):
                floor+=.251
            inner=max(1.1,self.pitch*1.28)
            if overlay:
                self.y[i,j]=np.where(gap<inner,np.minimum(bed,floor),bed)
                continue
            reach=(5.6 if r.half<2.8 else 10.5)+np.minimum(radius-14.,1.2*abs(h-bed))
            reach=np.maximum(reach,inner+3.)
            # The pullout passes 18 m from a near-vertical wall. Ordinary
            # fill over this drop leaves teeth above the measured lip.
            if r.name in ('iki','puhimau'):reach=np.minimum(9.,reach)
            if r.name=='falls':
                exposed=(r.axis[k]>327)&(r.axis[k]<481)&(lane>0)
                reach=np.where(exposed,np.minimum(10.,reach),reach)
            fit=1.-smooth(inner,reach,gap)
            level=floor-.10*np.clip(gap,0,1)
            # Leave open water under the entire clear span and retain the
            # observed bank at the two approaches.
            level=np.where(deck,np.minimum(level-.65,bed),level)
            self.y[i,j]=bed+(level-bed)*fit
            self.cover[i,j]*=smooth(1.1,6.6,gap)
            self.kind[i,j]=np.where((gap<1.7)&~deck,4,self.kind[i,j])

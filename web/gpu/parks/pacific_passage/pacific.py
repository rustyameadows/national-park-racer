"""Terrain, shoreline and vegetation weights for the three Washington landscapes.

The local 16 metre grid and 2 metre insets share their posts. Keep heights
absolute in fieldwork. Subtract the game datum only when building the mesh.
"""
import numpy as np
import rasterio
from rasterio.transform import from_origin
from rasterio.features import rasterize
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt as distance
from scipy.spatial import cKDTree
from country import FIELD,smooth
from paths import read,LOCAL,OUTER,CRS,project
from heights import posts,pages
from sparse import SparseRelief

SEA=1.38
# Nominal water elevations. The Diablo level is from the 2016 class 9 returns.
# Elsewhere use the broad flat posts, with a small visual lift for the shoals.
BODIES={
  'dia':[(368.30,[5420365,9137767]),(473.72,[3976089]),(267.32,[6143595]),(797.43,[6505899])],
  'pas':[(2.79,[2883117]),(37.56,[5053797]),(124.87,[3003805])],
  'pra':[(1.54,[2287968])]
}
CHANNELS={'pas':[9075185,9075205,9136938,9137944,9137945],'pra':[9075172,9075173,9136938,9137956]}
PHOTOS=dict(dia='dia-basin',pas='pas-sound',pra='pra-reserve')

def pix(field,x,z,order=1):
    return map_coordinates(field,np.broadcast_arrays(z,x),order=order,mode='nearest')

class LandCover:
    def __init__(self,area,y):
        k=self.zone=area.zone
        self.datum=area.origin[2]
        self.x,self.z,X,Z=LOCAL[k]
        size=len(y)-1,y.shape[1]-1
        self.maps=np.zeros((*size,4),'f')
        x=self.x+np.arange(size[1])[None,:]*16+8
        z=self.z+np.arange(size[0])[:,None]*16+8
        cell=.25*(y[:-1,:-1]+y[1:,1:]+y[:-1,1:]+y[1:,:-1])
        absolute=cell+self.datum
        # Outside the actual 2023 flight extracts use relief and the local
        # tree line as a fallback. No photographs are texture maps.
        dz,dx=np.gradient(cell,16)
        slope=np.hypot(dx,dz)
        baseline=smooth(1.35,.38,slope)*smooth(1830.,1290.,absolute)
        self.maps[:,:,0]=.78*baseline
        self.maps[:,:,1]=.54-.16*baseline
        self.maps[:,:,3]=.83*baseline
        reg=read('imagery/register.json')['sheets'][PHOTOS[k]]
        with rasterio.open(FIELD/'imagery'/reg['file']) as ds:
            assert ds.crs.to_epsg()==CRS[k]
            l=ds.bounds.left-area.origin[0];t=area.origin[1]-ds.bounds.top
            pitch=ds.res[0]
            layer=ds.read().astype('f')
        h,w=layer.shape[1:]
        self.origin=(l,t,pitch)
        j=(z-t)/pitch-.5;i=(x-l)/pitch-.5
        margin=np.minimum(np.minimum(i,w-1-i),np.minimum(j,h-1-j))
        weight=smooth(0,52,margin)
        r,g,b,n=layer
        v=(n-r)/np.maximum(n+r,1)
        self.albedo=np.clip((r*.4+g*.49+b*.11-30)/191.,0.,1.)
        if k=='dia':
            self.veg=smooth(-.05,.22,v)*smooth(36.,115.,n)
            # Shadowed evergreen slopes lose infrared along with visible light.
            self.wood=smooth(-.024,.223,v)*smooth(.758,.352,self.albedo)*smooth(36,90,n)
        else:
            self.veg=smooth(-.008,.271,v)*smooth(50,124,n)
            self.wood=smooth(.105,.393,v)*smooth(.648,.312,self.albedo)*smooth(65,129,n)
        for ch,field in [(0,self.veg),(1,self.albedo),(3,self.wood)]:
            hi=pix(gaussian_filter(field,1.63),i,j)
            dest=self.maps[:,:,ch]
            dest+=weight*(hi-dest)
        # On the prairie, retain the contrast between summer fields before
        # the regional foliage curve saturates. The marks describe growth
        # and reflectance on the flight date, not crop identity or ownership.
        if k=='pra':
            vfield=pix(gaussian_filter(v,1.38),i,j)
            red=pix(gaussian_filter(g-r,1.19),i,j)
            growth=smooth(.054,.327,vfield)*.68+.32*smooth(-6.,18.,red)
            breaks=pix(gaussian_filter(self.albedo,1.35),i,j)
            field=weight*smooth(7.,19.,absolute)*smooth(.26,.077,slope)*smooth(.61,.18,self.maps[:,:,3])
            self.maps[:,:,0]+=field*(growth-self.maps[:,:,0])
            self.maps[:,:,1]+=field*(breaks-self.maps[:,:,1])
        grid=from_origin(area.origin[0]+self.x,area.origin[1]-self.z,16,16)
        geo={int(f['id'].split('-')[1]):project(f) for f in read('data/context.geojson')['features']
             if f['properties']['area']==k}
        def plane(ids):
            return rasterize([(geo[oid],1) for oid in ids],out_shape=size,transform=grid,dtype='uint8').astype(bool)
        wet=np.zeros(size,bool)
        self.salt=np.zeros(size,'f')
        if k in CHANNELS:
            chart=plane(CHANNELS[k])
            # DEM tide marks vary through the strait and across the tile boundary.
            # Keep both islands by including the actual rise of dry land.
            wet=(chart&(absolute<2.78))|(absolute<1.19)
            self.salt=(distance(wet)-distance(~wet)).astype('f')
        self.planes=[]
        for level,ids in BODIES[k]:
            shape=plane(ids)
            if not np.any(shape):continue
            seen=shape&(absolute<level+1.2)
            dry=distance(~shape)
            wet|=seen
            self.planes.append((level-self.datum, np.clip(distance(shape)-dry,-12,12).astype('f')))
        self.wet=wet
        self.maps[:,:,2]=np.clip(.5+(distance(wet)-distance(~wet))*.042,0,1)
        self.maps[wet,0]=0;self.maps[wet,3]=0
        self.maps=np.clip(self.maps,0,1)
        print(k,'land cover',size,'water cells',int(wet.sum()),flush=True)

    def habitat(self):
        return np.rint(self.maps*255).astype('u1').reshape(-1,4)

    def shape(self,x,z,y):
        i=(x-self.x)/16-.5;j=(z-self.z)/16-.5
        wet=np.zeros_like(y,dtype=bool)
        if self.zone!='dia':
            salt=pix(self.salt,i,j)
            submerged=smooth(-1.8,2.3,salt)*smooth(3.,1.08,y)
            y=y-submerged*(1.38+4.8*smooth(1.,10.,salt))
            wet=y<SEA
        for level,chart in self.planes:
            gap=pix(chart,i,j)
            # Only lower posts close to the shoreline elevation. Retain
            # every steep headland and the bed below the dam.
            w=smooth(-1.4,1.65,gap)*smooth(level+.95,level-.1,y)
            y=y-np.maximum(0.,y-level+1.42)*w
            wet|=(gap>-1.6)&(y<level)&(y>level-14.)
        return y,wet,pix(self.maps[:,:,2],i,j)

    def growth(self,x,z,y):
        cover=pix(self.maps[:,:,0],(x-self.x)/16-.5,(z-self.z)/16-.5)
        l,t,d=self.origin
        i=(x-l)/d-.5;j=(z-t)/d-.5
        m=np.minimum(np.minimum(i,j),np.minimum(self.veg.shape[1]-1-i,self.veg.shape[0]-1-j))
        amount=smooth(0.,38.,m)*.728
        live=pix(self.veg,i,j)
        return np.clip(cover+amount*(live-cover),0.,1.)*smooth(SEA,2.7,y+self.datum)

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
        if k!='dia':horizon-=np.rint(smooth(2.1,1.55,horizon)*80.)/8.
        self.farUnit=.125
        horizon-=area.origin[2]
        self.far=(*OUTER[k][:2],horizon)
        self.y=posts(k,'regional')-area.origin[2]
        self.grid=self.y.shape
        assert np.max(np.abs(horizon))<4096 and np.max(np.abs(self.y))<2048
        self.basin=LandCover(area,self.y)
        self.kind=np.zeros(self.grid,'u1');self.cover=np.zeros(self.grid,'u1')
        self.xz,src,self.idx=pages(k)
        self.inset=np.empty(src.shape,'f')
        self.attrs=np.empty(src.shape,'<u2')
        self.wide()
        self.prepare()
        self.fine(src)
        self.joints()
        assert np.max(np.abs(self.y))<2048
        del self.bed,self.rows

    def clearance(self):
        # Unsupported deck intervals are excluded from the grading pass so
        # bridges never fill the channel. Apply only the subsequent *lowering*
        # constraint to every lane, including abutments and sidewalks.
        keep=[r.structure for r in self.area.roads]
        try:
            for r in self.area.roads:r.structure=np.zeros_like(r.structure)
            super().clearance()
        finally:
            for r,v in zip(self.area.roads,keep):r.structure=v

    def prepare(self):
        points=[];data=[]
        for r in self.area.roads:
            # Deck surfaces are carried explicitly. Do not fill the gap
            # under a bridge, or undercut the lower lane with an upper one.
            keep=r.structure==0
            fade=np.ones_like(r.y)
            for a,b,kind in r.spans:
                fade=np.minimum(fade,smooth(0.,3.,np.maximum(a-r.axis,r.axis-b)))
            points.append(r.p[keep])
            grade=r.material if r.name!='shore' else 3
            data.append(np.c_[r.y,r.width,grade+0*r.y,r.bank,r.right,r.p,fade][keep])
        self.bed=cKDTree(np.vstack(points))
        self.rows=np.vstack(data)

    def grade(self,x,z,h,kinds,green):
        d,i=self.bed.query(np.column_stack((x.ravel(),z.ravel())),distance_upper_bound=16.,workers=4)
        q=np.flatnonzero(np.isfinite(d))
        level,width,material,bank,rx,rz,ex,ez,fade=self.rows[i[q]].T
        gap=d[q]-width
        lane=material==1
        lateral=(x.ravel()[q]-ex)*rx+(z.ravel()[q]-ez)*rz
        target=level+bank*np.clip(lateral,-width,width)-np.where(lane,.145,.126)
        target[material==3]=level[material==3]-.035
        reach=np.where(lane,6.9,4.6)
        blend=smooth(reach,1.42,gap)*fade
        y=h.ravel()
        y[q]+=blend*(target-y[q])
        green.ravel()[q]*=1.-(1-smooth(.5,5.9,gap))*fade
        kinds.ravel()[q[(gap<2.15)&(blend>.62)]]=4
        if self.area.zone=='dia':
            self.dam_bed(x,z,h,green)

    def dam_bed(self,x,z,h,green):
        # Laser and DEM at the near-vertical face include both the road
        # and the natural bank. A triangular post interpolates across that
        # step and can pierce the arch or the seven southern chutes.
        # Seat only the downstream side, using the actual deck station.
        take=np.flatnonzero((x>-1800)&(x<-1490)&(z>-1080)&(z<-557))
        if not len(take):return
        r,a,b=self.area.spans['wall']
        coords=np.c_[x.ravel()[take],z.ravel()[take]]
        d,j=cKDTree(r.p).query(coords)
        lane=np.sum((coords-r.p[j])*r.right[j],axis=1)
        chain=r.axis[j]-a
        # Gates discharge onto a 29 m apron. Keep the cut behind that
        # face even at oblique viewing angles. The central retaining wall
        # is keyed further down into the natural channel.
        dx=-lane
        arch=smooth(99.,46.,abs(chain-151.))
        depth=(13.+.821*np.clip(dx,0.,30.))*(1.-arch)+arch*102.
        cover=smooth(-1.,2.,dx)*smooth(52.,30.,dx)*smooth(-6.,4.,chain)*smooth(b-a+1.,b-a-8.,chain)
        y=h.ravel()
        y[take]-=cover*np.maximum(0.,y[take]-r.y[j]+depth)
        green.ravel()[take]*=1.-cover

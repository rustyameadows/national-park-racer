"""Map bare rock, evergreen and riparian strips from California RGBN and 3DEP.

The four habitat bytes are growth, visible reflectance, signed wet margin
and crown cover. They colour procedural materials. The aerial is never
projected onto the game world. Road banks and riverbeds share the 2 m insets.
"""
import numpy as np
import rasterio
from rasterio.transform import from_origin
from rasterio.features import rasterize
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt as distance
from scipy.spatial import cKDTree
from shapely.affinity import affine_transform
import shapely as sh
from country import FIELD,smooth
from paths import read,LOCAL,OUTER,CRS,project
from heights import posts,pages
from sparse import SparseRelief

PHOTOS=dict(seq=['seq-forest'],kin=['kin-cedar','kin-valley'],tio=['tio-crest','tio-dana'])

def pix(field,x,z,order=1):
    return map_coordinates(field,np.broadcast_arrays(z,x),order=order,mode='nearest')

def curve_samples(points,origin):
    p=np.array(points)
    xz=(p[:,1:3]-origin[:2])*[1.,-1.]
    level=p[:,3]-origin[2]
    diff=np.gradient(xz,axis=0)
    dist=np.maximum(np.linalg.norm(diff,axis=1),.15)
    tangent=diff/dist[:,None]
    drop=np.clip(np.gradient(level)/dist,-2.2,0.)
    return np.c_[xz,level,p[:,4],tangent,drop]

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
        dz,dx=np.gradient(cell,16)
        slope=np.hypot(dx,dz)
        # Fill outside the flight with broad life zones and granite on steep
        # aspects. Slope and elevation stay independent of floor tint.
        baseline=smooth(1.08,.29,slope)*smooth(3370.,2790.,absolute)
        self.maps[:,:,0]=.79*baseline
        self.maps[:,:,1]=.56-.24*baseline
        self.maps[:,:,3]=.86*baseline
        self.photos=[]
        catalog=read('imagery/register.json')['sheets']
        for key in PHOTOS[k]:
            with rasterio.open(FIELD/'imagery'/catalog[key]['file']) as ds:
                assert ds.crs.to_epsg()==CRS[k]
                l=ds.bounds.left-area.origin[0];t=area.origin[1]-ds.bounds.top
                pitch=ds.res[0]
                layer=ds.read().astype('f')
            h,w=layer.shape[1:]
            j=(z-t)/pitch-.5;i=(x-l)/pitch-.5
            margin=np.minimum(np.minimum(i,w-1-i),np.minimum(j,h-1-j))
            weight=smooth(0,42,margin)
            r,g,b,n=layer
            v=(n-r)/np.maximum(n+r,1)
            albedo=np.clip((r*.36+g*.53+b*.11-29)/192.,0.,1.)
            veg=smooth(.025,.31,v)*smooth(28,99,n)
            if k=='tio':
                # Dry meadow in the summer flight can have almost neutral
                # NDVI. Warm straw with a strong NIR return still differs
                # from bare, pale granite in the blue channel.
                straw=smooth(18.,51.,r-b)*smooth(113.,184.,n)*smooth(-.06,.052,v)
                veg=np.maximum(veg,.51*straw)
            # Rich near-IR without dark crowns often means a meadow.
            # A small local shadow response separates woodland from grass.
            shadow=gaussian_filter(np.maximum(0.,.37-albedo),1.55)
            wood=smooth(.028,.262,v)*smooth(.54,.24,albedo)*smooth(35,85,n)
            wood*=.36+.64*smooth(.013,.15,shadow)
            for ch,field in [(0,veg),(1,albedo),(3,wood)]:
                hi=pix(gaussian_filter(field,1.45),i,j)
                dest=self.maps[:,:,ch]
                dest+=weight*(hi-dest)
            self.photos.append((l,t,pitch,veg,albedo,wood))
            del layer,r,g,b,n,v,shadow
        if k=='seq':
            # Cells with actual high returns take precedence over the shadows
            # of standing trees in the summer flight.
            for key,item in read('data/laser.json')['surveys'].items():
                oi,oj=item['origin']
                with np.load(FIELD/'terrain'/item['file']) as scan:
                    high=scan['canopy']>65
                xx=x+area.origin[0]-oi-.5
                zz=(area.origin[1]-z)-oj-.5
                nx=np.flatnonzero((xx[0]>=0)&(xx[0]<999))
                nz=np.flatnonzero((zz[:,0]>=0)&(zz[:,0]<999))
                ix=np.ix_(nz,nx)
                for c,v in [(3,high),(0,high*.92)]:
                    value=pix(gaussian_filter(v.astype('f'),6.),xx[:,nx],zz[nz,:])
                    self.maps[:,:,c][ix]=np.maximum(self.maps[:,:,c][ix],value)
        record=read('data/channels.json')
        self.reaches={key:curve_samples(rec['points'],area.origin) for key,rec in record['reaches'].items() if rec['zone']==k}
        network=np.vstack(list(self.reaches.values()))
        self.samples=network
        self.stream=cKDTree(network[:,:2])
        self.lakes=[]
        wet=np.zeros(size,bool)
        if k=='tio':
            features={f['id']:f for f in read('data/context.geojson')['features']}
            for lake in record['lakes']:
                poly=affine_transform(project(features[lake['id']]),[1,0,0,-1,-area.origin[0],area.origin[1]])
                poly=poly.intersection(sh.box(-7990,-7990,7990,7990))
                l,t,r,b=map(int,np.round(poly.bounds))
                step=2.
                l-=24;t-=24;r+=24;b+=24
                shape=rasterize([(poly,1)],(int((b-t)/step)+1,int((r-l)/step)+1),transform=from_origin(l-1,t-1,step,-step)).astype(bool)
                depth=distance(shape)-distance(~shape)
                mask=(depth*step).astype('f')
                self.lakes.append((lake['level']-self.datum,poly,l,t,mask))
                wet|=pix(mask,(x-l)/step,(z-t)/step)>0
        # Rasterise the near-shore influence on the same centre grid as
        # the GPU. Use exact sections and tangents for the actual bed.
        d,i=self.stream.query(np.column_stack((np.tile(x.ravel(),len(z)),np.repeat(z.ravel(),x.size))),distance_upper_bound=44.,workers=4)
        channel=(d<self.samples[np.minimum(i,len(network)-1),3]+5.3).reshape(size)
        # A metre-wide creek can run between two entire rows of 16 m
        # cells. Keep a conservative query mask independent of the tint.
        self.search=distance(~(d<32.).reshape(size)).astype('f')
        wet|=channel
        self.maps[:,:,2]=np.clip(.5+(distance(wet)-distance(~wet))*.115,0,1)
        self.maps[wet,3]*=.2
        self.maps=np.clip(self.maps,0,1)

    def habitat(self):
        return np.rint(self.maps*255).astype('u1').reshape(-1,4)

    def shape(self,x,z,y):
        wet=np.zeros(y.shape,bool)
        y=y.copy(order='C')
        bank=pix(self.maps[:,:,2],(x-self.x)/16-.5,(z-self.z)/16-.5)
        search=pix(self.search,(x-self.x)/16-.5,(z-self.z)/16-.5)
        near=np.flatnonzero(search.ravel()<.80)
        if len(near):
            u=x.ravel()[near];v=z.ravel()[near]
            d,i=self.stream.query(np.column_stack((u,v)),distance_upper_bound=28,workers=3)
            hit=np.isfinite(d)
            ix=near[hit]
            p,q,level,width,tx,tz,grade=self.samples[i[hit]].T
            along=np.clip((u[hit]-p)*tx+(v[hit]-q)*tz,-3.3,3.3)
            normal=np.sqrt(np.maximum(d[hit]**2-along**2,d[hit]**2*.055))
            # Two metres between posts. Reserve enough width for the
            # interpolated middle of a channel, even on a diagonal.
            width=np.maximum(width,2.26)
            surface=level+grade*along
            base=y.ravel()[ix]
            # Fit the bottom and a narrow raised lip. Keep the visible rock
            # on steep banks. Short waterfalls retain the measured drop.
            bed=surface-(.45+np.minimum(1.66,width*.175))*smooth(1.15,.40,normal/width)
            slope=smooth(.79,1.19,normal/width)
            target=bed+slope*np.clip(base-surface,.24,3.1)
            weight=smooth(1.65,1.03,normal/width)*smooth(10.,5.,abs(base-surface))
            y.ravel()[ix]+=weight*(target-base)
            # At the toe of Roaring River Falls the concave change of
            # grade sits between posts. Linear interpolation would otherwise
            # backfill the outside thirds of the jet before it reaches water.
            # Cut down only the bed. Never lift the surface or the two pools.
            if self.zone=='kin':
                blend=smooth(4.4,1.1,abs(q-1038.05))*smooth(5.63,2.31,normal)
                y.ravel()[ix]-=1.24*blend
            wet.ravel()[ix]=(normal<width)&(y.ravel()[ix]<surface)
        for level,shape,l,t,mask in self.lakes:
            j=(z-t)*.5;i=(x-l)*.5
            inside=(i>0)&(j>0)&(i<mask.shape[1]-1)&(j<mask.shape[0]-1)
            if not np.any(inside):continue
            d=pix(mask,i[inside],j[inside])
            depth=np.clip(.22+.34*d,.08,3.9)
            base=y[inside]
            y[inside]+=smooth(-3.,1.,d)*(level-depth-base)
            wet[inside]|=(d>0)
        return y,wet,bank

    def growth(self,x,z,y):
        return pix(self.maps[:,:,0],(x-self.x)/16-.5,(z-self.z)/16-.5)*smooth(3330.,3020.,y+self.datum)

    def detail(self,x,z):
        result=np.stack([pix(self.maps[:,:,c],(x-self.x)/16-.5,(z-self.z)/16-.5) for c in (0,1,3)])
        for l,t,d,veg,albedo,wood in self.photos:
            i=(x-l)/d-.5;j=(z-t)/d-.5
            m=np.minimum(np.minimum(i,j),np.minimum(veg.shape[1]-1-i,veg.shape[0]-1-j))
            w=smooth(0.,36.,m)
            view=np.stack([pix(f,i,j) for f in (veg,albedo,wood)])
            result+=w*(view-result)
        return tuple(result)


class Relief(SparseRelief):
    def __init__(self,area):
        self.area=area
        self.bounds=LOCAL[k:=area.zone]
        self.x,self.z,self.X,self.Z=self.bounds
        self.limit=[self.x+160,self.z+160,self.X-160,self.Z-160]
        horizon=posts(k,'skyline').copy()
        self.farUnit=.125
        horizon-=area.origin[2]
        self.far=(*OUTER[k][:2],horizon)
        self.y=posts(k,'regional')-area.origin[2]
        self.grid=self.y.shape
        assert np.max(np.abs(horizon))<4096 and np.max(np.abs(self.y))<2048
        self.basin=LandCover(area,self.y)
        self.kind=np.zeros(self.grid,'u1');self.cover=np.zeros(self.grid,'u1')
        raw,heights,_=pages(k)
        # The research corridor extends west of the Tioga approach. A
        # one-page apron keeps the residual at the world boundary zero.
        inside=(np.abs(raw+64)<8064).all(axis=1)
        self.xz=raw[inside]
        src=heights[inside]
        self.idx=np.full((128,128),-1,'i')
        self.idx[(self.xz[:,1]-self.z)//128,(self.xz[:,0]-self.x)//128]=np.arange(len(self.xz))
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
            grade=r.material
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

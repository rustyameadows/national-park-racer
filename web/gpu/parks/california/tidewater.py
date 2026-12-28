"""Flat Pacific horizon, bathymetric bands and perennial valley water."""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree,Delaunay
from shapely import MultiLineString, get_parts, line_merge
from country import read,xy,smooth,unit
from heights import sample
from banks import hydro
from geometry import grid
from pacific import SEA
import windows


def shores(p):
    # Derive sub-cell zero crossings in both directions. Remove the wide
    # grid wherever a high-resolution page replaces it, including caves.
    cuts=[]
    def intersect(y,x,z,res):
        for dz,dx in ((0,1),(1,0)):
            j,i=np.nonzero(np.diff(y<SEA,axis=dx))
            h=y[j,i]
            t=(SEA-h)/(y[j+dz,i+dx]-h)
            xz=np.c_[x+(i+dx*t)*res,z+(j+dz*t)*res]
            if res==16:
                xz=xz[p.idx[np.minimum(j//8,len(p.idx)-1),np.minimum(i//8,p.idx.shape[1]-1)]<0]
            if len(xz):cuts.append(xz)
    intersect(p.y,p.x,p.z,16)
    for (x,z),y in zip(p.xz,p.inset):
        if y.min()<=SEA<=y.max():intersect(y,x,z,2)
    return cKDTree(np.vstack(cuts))


def surf(g,p):
    # Eight-metre bands follow the coves and stacks. Tighten the grid at
    # the accessible shore. Sparse ocean and inland faces stay planar.
    edge=shores(p)
    n=0
    for i in range(p.x,p.X,1024):
        for j in range(p.z,p.Z,1024):
            base=np.array([i,j])
            d=edge.query(base+512)[0]
            if d>930:
                if p.field(i+512,j+512)>SEA:continue
                x,z=np.meshgrid(np.arange(i,i+1025,256),np.arange(j,j+1025,256))
                g.static(grid(np.stack([x,x*0+SEA,z],-1),'227991',7))
                continue
            # Split only along the coast. Signed distance is an attribute,
            # independent of texture repetition and the player's camera.
            samples=[]
            near=p.area.gap(np.array([base+512]))[0]
            fine=near<1470 and p.area.zone!='red'
            for pitch,d1 in [(64,1e5),(16,183),(8,88),(4,38 if fine else 0)]:
                if not d1:continue
                a=np.arange(0,1025,pitch)
                xz=np.stack(np.meshgrid(a,a),axis=-1).reshape(-1,2)
                if pitch==64:
                    samples.append(xz)
                else:
                    # Adjacent tiles share all edge samples.
                    multiple=64 if pitch==16 else pitch*2
                    q=xz[(xz%multiple!=0).any(axis=1)]
                    r=edge.query(q+base,distance_upper_bound=d1)[0]
                    samples.append(q[r<=d1])
            v=np.unique(np.vstack(samples),axis=0)
            tri=Delaunay(v).simplices
            xz=v+base
            s=edge.query(xz)[0]
            s*=np.where(p.field(*xz.T)<SEA,1.,-1.)
            x,z=xz.T
            margin=np.minimum.reduce([x-p.x,p.X-x,z-p.z,p.Z-z])
            dist=np.clip(s,-260,260)+smooth(684.,0.,margin)*361.
            pts=np.c_[x,np.full_like(x,SEA,dtype=float),z]
            tint=np.tile([.127,.47,.59,1.],(len(pts),1))
            vb=np.c_[pts,np.tile([0.,1.,0.],(len(pts),1)),tint,dist,np.zeros(len(x)),
                     np.full_like(x,27)].astype('f')
            g.static((vb,tri[:,::-1].ravel().astype('<u4')))
            n+=len(vb)
    print('Pacific band',len(edge.data),'shore cuts',n,'vertices',flush=True)
    for x in range(-36864,36864,4096):
        for z in range(-36864,36864,4096):
            # Split at the four sides of the regional sheet; no overlapping
            # water even in the transition between sky and playable areas.
            xs=np.unique(np.clip([x,x+4096,p.x,p.X],x,x+4096))
            zs=np.unique(np.clip([z,z+4096,p.z,p.Z],z,z+4096))
            for l,r in zip(xs,xs[1:]):
                for t,b in zip(zs,zs[1:]):
                    if l>=p.x and r<=p.X and t>=p.z and b<=p.Z:continue
                    X,Z=np.meshgrid(np.linspace(l,r,5),np.linspace(t,b,5))
                    g.static(grid(np.stack([X,0*X+SEA,Z],-1),'227991',7))


# NHD tracks a stream, not a guarantee of width or flow. Sample the floor
# on either side and trace the low channel rather than flattening a valley.
WIDTH={'Redwood Creek':13.8,'Prairie Creek':5.,'Little Sur River':6.85,
       'Bixby Creek':2.13,'Rocky Creek':1.85,'Arroyo Sequit':1.67}

def channels(k):
    # A single stream can cross dozens of NHD record boundaries. Join
    # coincident nodes before deriving tangents, widths, UVs or water
    # levels. Keep disjoint reaches apart rather than drawing chords.
    flows={}
    props=[f['properties'] for f in read('data/channels.geojson')['features']
           if f['properties']['role']=='flow' and f['properties']['source'][:3]==k]
    for m,segment in zip(props,hydro(k,'flow'),strict=True):
        name=m.get('name')
        if name not in WIDTH:continue
        # The photographed lagoon replaces the downstream NHD lines
        # from the confluence by the inland willow thicket.
        if name=='Little Sur River' and xy(k,np.asarray(segment.coords))[:,0].max()<787.:continue
        flows.setdefault(name,[]).append(segment)
    for name,parts in flows.items():
        for reach in get_parts(line_merge(MultiLineString(parts))):
            if reach.length>=2.:yield name,reach


def rivers(g,p):
    k=p.area.zone
    p.riparian=None
    if k=='men':return
    corridors=[]
    for name,segment in channels(k):
        width=WIDTH[name]
        s,w,t=sample(segment,2.)
        pts=xy(k,w)
        if p.area.gap(pts[::8]).min()>1100.:continue
        right=np.c_[-t[:,1],-t[:,0]]
        span=np.linspace(-1.46,1.46,19)
        test=pts[:,None,:]+right[:,None,:]*width*span[None,:,None]
        z=p.field(test[...,0],test[...,1])
        # Low thalweg with a weak prior for the mapped line.
        off=z+span[None,:]**2*.34
        j=np.argmin(off,axis=1)
        side=gaussian_filter1d(span[j]*width,5.)
        channel=pts+right*side[:,None]
        point=gaussian_filter1d(channel,.99,axis=0)
        straight=unit(np.gradient(point,axis=0))
        normal=straight[:,::-1]*[-1.,1.]
        # The source recognises channels, not fixed bank widths. A
        # changing footprint follows the valley floor between crossings.
        # Reduce flow on steep or intermittently dry arroyo sections.
        floor=p.field(*point.T)
        lo=z[np.arange(len(z)),j]
        h=.54*lo+.46*floor
        river=width>4
        depth=.178 if k=='leo' else .25 if not river else .415
        h=np.minimum(h+depth*1.66,gaussian_filter1d(h,2.15)+depth)
        h=np.where(h<SEA+.165,SEA-.36,h)
        rough=.11*np.sin(point[:,0]*.372+point[:,1]*.143)+.107*np.sin(point[:,0]*.193-point[:,1]*.27)
        spread=width*(.864+rough)
        x=np.array([-1.18,-.9,-.59,-.29,0,.29,.59,.9,1.18])
        bed=point[:,None,:]+normal[:,None,:]*spread[:,None,None]*x[None,:,None]
        y=p.field(bed[...,0],bed[...,1])
        # Tuck the quieter outside water into actual ground and retain
        # small dry shelves. A dipped edge hides the ends of the sheet.
        heights=h[:,None]-.038*x*x
        heights=np.minimum(heights,y+.69-smooth(.55,1.17,abs(x))*1.024)
        heights-=smooth(.77,1.18,abs(x))**2*.53
        # Keep the entire wet band below crossings or adjacent footpaths.
        distance,i=p.area.tree.query(bed.reshape(-1,2))
        j=np.concatenate([r.y for r in p.area.roads])[i]
        close=distance<=p.area.widths[i]+1.2
        heights=np.minimum(heights,np.where(close,j-.22,np.inf).reshape(heights.shape))
        v=np.stack((bed[...,0],heights,bed[...,1]),-1)
        uv=np.stack(np.broadcast_arrays(x[None,:],s[:,None]),axis=-1)
        if not (heights>SEA).any():continue
        # The same cross sections mask woody plants and grass from the
        # wetted channel. Their sparse centre lines stay off the GPU.
        wet=(heights>=y-.116)&(heights>=SEA)
        radius=np.max(np.where(wet,abs(x),0.),axis=1)*spread
        select=radius>0
        corridors.append(np.c_[point[select],radius[select]])
        for lo in range(0,len(v)-1,100):
            sl=slice(lo,lo+101)
            if heights[sl].max()<=SEA:continue
            g.static(grid(v[sl],'438385',42,uv[sl]),end=1900)
    if corridors and any(len(v) for v in corridors):
        pts=np.vstack(corridors)
        p.riparian=(cKDTree(pts[:,:2]),pts[:,2])


def contacts(g):
    """Index the actual water and window faces, before instancing.

    Only the stream mesh and the two horizontal faces of the rock arch
    participate. Ocean level is constant. Vertical lips carry solids.
    """
    first=0
    panels=[]
    for (v,ix),*rest in g.views:
        kind=int(v[0,12])
        if kind in (18,42) and (kind==42 or id(v) in g.openings):
            assert np.all(v[:,12]==kind)
            assert np.max(np.ptp(v[ix.reshape(-1,3),:3:2],axis=1))<32
            panels.append([first,len(ix),kind])
        first+=len(ix)
    assert panels
    return panels


def install(g,p):
    g.openings=set()
    windows.rock(g,p)
    surf(g,p)
    rivers(g,p)
    if p.mouth:p.mouth.place(g)

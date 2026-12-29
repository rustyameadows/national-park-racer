"""Separate tidal water and enclosed glacial/lake surfaces.
Foam coordinates use metres from the final carved edge, independent of the eye.
"""
import numpy as np
from scipy.spatial import cKDTree,Delaunay
from geometry import grid
from country import smooth
from paths import OUTER
from pacific import SEA,pix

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
            fine=near<1470 and p.area.zone!='dia'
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
    west,north,east,south=OUTER[p.area.zone]
    for x in range(west,east,4096):
        for z in range(north,south,4096):
            # Split at the four sides of the regional sheet; no overlapping
            # water even in the transition between sky and playable areas.
            xs=np.unique(np.clip([x,x+4096,p.x,p.X],x,x+4096))
            zs=np.unique(np.clip([z,z+4096,p.z,p.Z],z,z+4096))
            for l,r in zip(xs,xs[1:]):
                for t,b in zip(zs,zs[1:]):
                    if l>=p.x and r<=p.X and t>=p.z and b<=p.Z:continue
                    X,Z=np.meshgrid(np.linspace(l,r,5),np.linspace(t,b,5))
                    g.static(grid(np.stack([X,0*X+SEA,Z],-1),'227991',7))


def basins(g,p):
    # A global horizontal plane at Diablo would drown the valley on
    # the downstream side of the dam. Clip to the actual NHD basin.
    from shapely import box,union_all,constrained_delaunay_triangles,get_parts
    from shapely.affinity import affine_transform
    from paths import read,project
    from pacific import BODIES
    geo={int(f['id'].split('-')[1]):project(f) for f in read('data/context.geojson')['features']
           if f['properties']['area']==p.area.zone}
    east,north,datum=p.area.origin
    for (level,ids),(height,gap) in zip(BODIES[p.area.zone],p.basin.planes):
        assert abs(height+datum-level)<.01
        feature=union_all([geo[v] for v in ids])
        plan=affine_transform(feature,[1.,0.,0.,-1.,-east,north])
        main=p.area.zone=='dia' and ids[0]==5420365
        # Small overlap inside the banks, so wave motion can never leave
        # a horizontal gap. The rock wall caps the western edge.
        plan=plan.simplify(1.34).buffer(5.6 if not main else 3.3,quad_segs=2)
        if main:
            # The shore polygon pulls back ~12–27 m from the actual
            # crest. Extend the impoundment up to the upstream wall.
            from shapely import Polygon
            road,start,end=p.area.spans['wall']
            st=np.linspace(start,end,198)
            lower=road.pos(st,1.72)[:,[0,2]]
            upper=road.pos(st,38.)[:,[0,2]]
            plan=plan.union(Polygon(np.vstack((lower,upper[::-1]))).buffer(0))
        l,t,r,b=plan.bounds
        tone='279a9e' if main else ('2f829a' if p.area.zone=='dia' else '427e77')
        for x in np.arange(np.floor(l/512)*512,r,512):
            for z in np.arange(np.floor(t/512)*512,b,512):
                part=plan.intersection(box(x,z,x+512,z+512))
                if part.is_empty or part.area<.2:continue
                tris=constrained_delaunay_triangles(part)
                face=np.array([np.array(tri.exterior.coords)[:3] for tri in get_parts(tris)])
                a=face[:,1]-face[:,0]
                c=face[:,2]-face[:,0]
                turn=a[:,0]*c[:,1]-a[:,1]*c[:,0]
                face[turn>0]=face[turn>0,::-1]
                v=face.reshape(-1,2);pts=np.c_[v[:,0],np.full(len(v),height),v[:,1]]
                tint=np.tile([*(np.asarray(list(bytes.fromhex(tone)))/255.),1.],(len(pts),1))
                vb=np.c_[pts,np.tile([0.,1.,0.],(len(pts),1)),tint,
                         np.zeros((len(pts),2)),np.full(len(v),7)].astype('f')
                g.static((vb,np.arange(len(v),dtype='<u4')))

def install(g,p):
    if p.area.zone!='dia':surf(g,p)
    basins(g,p)

def contacts(g):
    # A single analytic sea plane plus the *same* horizontal triangles
    # used to draw closed lakes. Only local static ranges are indexed.
    start=0
    out=[]
    for (v,ix),*extra in g.views:
        # Offshore grid patches also use material 7. Sea is analytic
        # in native contact, including any split at the 16 km boundary.
        if int(v[0,12])==7 and abs(v[0,1]-SEA)>.01:
            assert (v[:,12]==7).all() and np.ptp(v[:,1])<.01
            assert np.max(np.ptp(v[ix.reshape(-1,3),:3:2],axis=1))<=512.01
            out.append([start,len(ix),7])
        start+=len(ix)
    assert out
    return out

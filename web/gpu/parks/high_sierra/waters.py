"""Running water, alpine lakes and contact from the same visible triangles."""
import numpy as np
from scipy.ndimage import gaussian_filter1d as blur
from scipy.spatial import cKDTree
import shapely as sh
from country import unit,smooth,distances
from geometry import grid,rgb,join

def streams(g,p):
    """Tie the bank to the sampled earth and bury the last row.

    The terrain grid gets wider away from the detailed corridor. Do not
    leave a ribbon hanging in the air there. Keep the surveyed level along
    the main channel, pull the edges down into the field and pass below the
    non-bridge approaches (small road culverts). At foot crossings without
    a visible deck keep the water shallow.
    """
    a=p.area
    y=np.concatenate([r.y for r in a.roads])
    support=np.concatenate([r.structure for r in a.roads])
    kind=np.concatenate([np.full(len(r.y),r.material) for r in a.roads])
    riparian=[]
    for name,q in p.basin.reaches.items():
        wide=name in ('kings','tuolumne','dana','roaring','marble')
        s=distances(q[:,:2])
        across=np.array([-1.33,-1.,-.81,-.59,-.29,0.,.29,.59,.81,1.,1.33] if wide
                        else [-1.53,-1.,-.69,0.,.69,1.,1.53])
        edge=np.abs(across)
        centre=q[:,:2]
        half=q[:,3]
        # Spread sharp turns over the inner bank rather than folding the
        # full river width over itself at a single digitised vertex.
        m=np.clip(half/np.median(np.diff(s)),.4,24.)
        n=q[:,4:6]
        for scale in (1.3,2.8,6.2,12.,24.):
            t=smooth(.44,1.,m/scale)
            n=unit(n+t[:,None]*(blur(q[:,4:6],scale,axis=0,mode='nearest')-n))
        n=n[:,::-1]*[-1,1]
        pos=centre[:,None]+n[:,None]*(half[:,None]*across)[:,:,None]
        h=p.field(*np.moveaxis(pos,-1,0))
        height=q[:,2,None]-.015*edge**2
        lip=smooth(.79,edge[-1],edge)
        height-=lip*(.46+.74*smooth(2.,9.,half[:,None]))
        height=np.minimum(height,h+np.minimum(2.68,.88+half[:,None]*.38)-lip*3.3)
        # Match each endpoint to the bed. A confluence can have a different
        # water level. Avoid a step through bare ground upstream of a join.
        joinWeight=smooth(6.,0.,np.minimum(s,s[-1]-s))[:,None]
        height=np.minimum(height,h+(1.-joinWeight)*4.-.20)
        d,i=a.tree.query(pos.reshape(-1,2),distance_upper_bound=18.,workers=3)
        i=i.clip(0,len(a.points)-1)
        gap=d-a.widths[i]
        walk=kind[i]==2
        cap=y[i]-np.where(support[i]!=0,.88,np.where(walk,.31,.82))
        cap+=np.maximum(0.,gap-np.where(walk,1.08,1.98))*.51
        height=np.minimum(height,cap.reshape(h.shape))
        if name=='roaring':
            # Sample the two margins and the centre through the landing.
            # The rock streambed cannot come through the sheet at the toe.
            jet=(q[:,1]>1036.1)&(q[:,1]<1040.71)&(np.abs(q[:,0]-1524.)<3.)
            if jet.sum()<3:raise ValueError('No Roaring River landing')
            gap=(height-h)[jet][:,np.abs(across)<=.59]
            print('Roaring River • toe clearance %.3f m'%gap.min(),flush=True)
            if gap.min()<=.12:raise ValueError('Waterfall clipped by rock')
        visible=height>h-.025
        radius=half*np.max(np.where(visible,edge,0.),axis=1)
        keep=radius>0
        riparian.append(np.c_[centre[keep],radius[keep],q[keep,2]])
        v=np.stack((pos[...,0],height,pos[...,1]),axis=-1)
        uv=np.stack(np.broadcast_arrays(across,s[:,None]),axis=-1)
        tint={'kings':'508b82','tuolumne':'388c8d','roaring':'328c8a','dana':'528f91'}.get(name,'649991')
        # Distances remain continuous between draw clusters. Keep local
        # coordinates small enough for the packed half-precision UVs.
        for j in range(0,len(q)-1,83):
            sl=slice(j,j+84)
            if not visible[sl].any():continue
            local=uv[sl].copy()
            local[:,:,1]-=np.floor(s[j]/256)*256
            g.static(grid(v[sl],tint,42,local),end=10100 if wide else 2400)
    strip=np.vstack(riparian)
    p.riparian=(cKDTree(strip[:,:2]),strip[:,2],strip[:,3])

def lake_mesh(poly,y,tint):
    # Clip in cells smaller than the native contact bound. Batch the
    # resulting triangles for rendering, never issue one draw per cell.
    l,t,r,b=poly.bounds
    pitch=26.
    x,z=np.meshgrid(np.arange(l,r,pitch),np.arange(t,b,pitch))
    pieces=sh.intersection(sh.box(x,z,x+pitch,z+pitch),poly).ravel()
    tris=sh.get_parts(sh.constrained_delaunay_triangles(pieces[sh.area(pieces)>.00001]))
    if not len(tris):return
    face=sh.get_coordinates(tris).reshape(-1,4,2)[:,:3]
    a=face[:,1]-face[:,0]
    b=face[:,2]-face[:,0]
    d=a[:,0]*b[:,1]-a[:,1]*b[:,0]
    face[d>0]=face[d>0,::-1]
    v=face[np.abs(d)>.00002].reshape(-1,2)
    if not len(v):return
    up=np.tile([0.,1.,0.],(len(v),1))
    channel=np.tile([*rgb(tint),1.],(len(v),1))
    vb=np.c_[v[:,0],np.full(len(v),y),v[:,1],up,channel,np.zeros((len(v),2)),np.full(len(v),7)].astype('f')
    return vb,np.arange(len(v),dtype='<u4')

def install(g,p):
    streams(g,p)
    for i,(y,poly,*_) in enumerate(p.basin.lakes):
        basin=lake_mesh(poly,y,'357e8c' if y>0 else '458c8d')
        if basin:g.static(basin)

def contacts(g):
    blocks=[]
    base=0
    for (v,ix),*_ in g.views:
        k=int(v[0,12])
        if k in (7,42):
            assert np.all(v[:,12]==k) and (k!=7 or np.ptp(v[:,1])<.01)
            span=np.max(np.ptp(v[ix.reshape(-1,3),:3:2],axis=1))
            assert span<32,(k,span)
            if blocks and blocks[-1][2]==k and sum(blocks[-1][:2])==base:
                blocks[-1][1]+=len(ix)
            else:blocks.append([base,len(ix),k])
        base+=len(ix)
    assert blocks
    return blocks

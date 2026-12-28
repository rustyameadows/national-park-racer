"""Local occlusion at the bases of trees and rock shelves.

The sun shadow follows the player. A dark footprint still needs to tie a
distant trunk to its measured slope after it leaves the shadow textures.
Accumulate in world metres before copying common 2 m boundary samples.
"""
import numpy as np

# Radius along each horizontal axis in model space, maximum added shade.
# Leave the moving sun and real-time headlights free to light the ground.
SHAPES={
    'tree-pine':(4.9,4.9,18), 'tree-young':(4.6,4.6,17),
    'tree-cedar':(4.16,4.16,23), 'sage':(2.99,2.99,21),
    'talus':(1.3,1.3,13), 'bench':(.73,.91,17),
    'walnut-bed':(.62,.83,15), 'shrub-bank':(1.01,1.01,9), 'fallen-block':(.86,.81,11)
}

def contacts(p,g):
    # The same object may appear at several mesh densities. g.groups
    # contains a single placement before the detail variants are emitted.
    mask=np.zeros_like(p.attrs,dtype='u1')
    rows,cols=p.idx.shape
    for (key,_,_),chunks in g.groups.items():
        if key not in SHAPES:continue
        wide,deep,strength=SHAPES[key]
        t=np.vstack(chunks).astype(float)
        width=np.hypot(t[:,0],t[:,8])*wide
        depth=np.hypot(t[:,2],t[:,10])*deep
        keep=(np.maximum(width,depth)>.96)
        if not keep.any():continue
        t=t[keep]
        width=np.clip(width[keep],2.12,9.)
        depth=np.clip(depth[keep],2.12,9.)
        # Compute in the placement's own axes, including stretched ledges.
        u,v=(t[:,3]-p.x)*.5,(t[:,11]-p.z)*.5
        c,s=t[:,0],t[:,8]
        length=np.maximum(.01,np.hypot(c,s))
        c,s=c/length,s/length
        i,j=np.rint(u).astype(int),np.rint(v).astype(int)
        reach=int(np.ceil(max(width.max(),depth.max())*.5))
        for dy in range(-reach,reach+1):
            b=j+dy
            rz=2.*(b-v)
            for dx in range(-reach,reach+1):
                a=i+dx
                rx=2.*(a-u)
                dist=((rx*c+rz*s)/width)**2+((rz*c-rx*s)/depth)**2
                k=np.flatnonzero((dist<1.)&(a>=0)&(b>=0)&(a<64*cols)&(b<64*rows))
                page=p.idx[b[k]//64,a[k]//64]
                use=page>=0
                q=k[use]
                value=np.rint(strength*(1.-dist[q])**1.55).astype('u1')
                np.maximum.at(mask,(page[use],b[q]%64,a[q]%64),value)
    # Each insert has its own copy of the eastern and southern posts.
    # Fill shared posts from a single owner, including four-way corners.
    x,z=p.xz.T
    i,j=(x-p.x)//128,(z-p.z)//128
    for row,col in [(0,1),(1,0),(1,1)]:
        other=p.idx[j+row,i+col]
        k=other>=0
        v=slice(None,64)
        mask[k,-1 if row else v,-1 if col else v]=mask[other[k],0 if row else v,0 if col else v]
    # A diagonal insert can touch a pair of empty neighbours. Never
    # darken a vertex where it would meet a bare regional triangle.
    for row,col in [(0,1),(0,-1),(1,0),(-1,0),(1,1),(1,-1),(-1,1),(-1,-1)]:
        empty=p.idx[j+row,i+col]<0
        across={1:-1,-1:0,0:slice(None)}
        mask[empty,across[row],across[col]]=0
    shade=np.minimum(27,(p.attrs&31)+mask)
    p.attrs=(p.attrs&0xffe0)|shade
    print('grounded canopy and rock',int(np.count_nonzero(mask)),'posts',flush=True)
    if p.area.zone=='walnut':walnut_contact(p,g)

def walnut_contact(p,g):
    """Shelter at tree roots and recesses under the exposed limestone.

    The opposite rim is visible long after close shadow maps and the
    2 m surface inserts give way to the 16 m grid. The spare fourth
    channel has a separate 1.5 m grid around that reach of the canyon.
    """
    count=1024
    north,west,pitch=1280,-992,1.5
    bank=np.zeros((count,count),'f')
    shapes={'shrub-bank':(1.59,1.61,.72),'fallen-block':(.86,.81,.635),
            'tree-pine':(4.74,4.74,.854),'tree-young':(4.79,4.79,.83),
            'tree-cedar':(2.31,2.19,.842),'walnut-bed':(.598,.784,.918),'bench':(.69,.75,.834)}
    for (model,_,_),chunks in g.groups.items():
        if model not in shapes:continue
        t=np.vstack(chunks)
        t=t[(t[:,3]>west-12)&(t[:,3]<west+pitch*count+12)&
            (t[:,11]>north-12)&(t[:,11]<north+pitch*count+12)]
        if not len(t):continue
        radius_x,radius_z,occlude=shapes[model]
        scale=np.maximum(.01,np.hypot(t[:,0],t[:,8]))
        c,s=t[:,0]/scale,t[:,8]/scale
        wide=np.clip(radius_x*scale/pitch,.9,6.)
        deep=np.clip(radius_z*np.hypot(t[:,2],t[:,10])/pitch,.9,6.)
        u=(t[:,3]-west)/pitch-.5
        v=(t[:,11]-north)/pitch-.5
        if model=='walnut-bed':
            u+=s*deep*.45
            v-=c*deep*.45
        a,b=np.rint(u).astype(int),np.rint(v).astype(int)
        reach=int(np.ceil(max(wide.max(),deep.max())))+1
        for dy in range(-reach,reach+1):
            j=b+dy
            rz=j-v
            for dx in range(-reach,reach+1):
                i=a+dx
                rx=i-u
                r2=((rx*c+rz*s)/wide)**2+((rz*c-rx*s)/deep)**2
                k=(r2<1)&(i>=0)&(j>=0)&(i<count)&(j<count)
                np.maximum.at(bank,(j[k],i[k]),occlude*(1.-r2[k])**1.46)
    assert np.isfinite(bank).all() and bank.max()<=1
    p.basin.maps[:,:,3]=bank
    print('walnut pockets',int((bank>.01).sum()),'samples',flush=True)

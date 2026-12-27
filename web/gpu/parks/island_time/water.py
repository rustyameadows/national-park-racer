"""Falling water, splash pools, deck channels and the measured coastal break."""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from geometry import grid, place
from earth import DROPS, rim, entrance_vectors
from survey import smooth, unit


def ocean(g,p):
    # All the long horizontal sightlines use a true water plane, including
    # the continuation outside the detailed sheet. Split it into cells so
    # inland and shadow views do not draw one enormous ocean triangle.
    height=.125-p.area.origin[2]
    for a in range(-6,6):
        for b in range(-6,6):
            x,z=np.meshgrid(np.linspace(a*6144,(a+1)*6144,9),np.linspace(b*6144,(b+1)*6144,9))
            if p.code=='AKAK' and a<0 and b>=0:continue
            if p.code=='HAVO' and (b<0 or (a in (-1,0,1) and b in (0,1))):continue
            w=np.stack((x,0*x+height,z),axis=-1)
            g.static(grid(w,'2d7892',7))


def surf(g,p):
    # Extend the surf past the western edge of Kealakomo’s field of view.
    # These six cells replace part of the flat outer water plane.
    # Record actual distance to the coastline at the game water level.
    # A smooth support for the foam prevents self-intersecting ribbons
    # along the little coves and keeps the horizon one continuous plane.
    from scipy.spatial import cKDTree
    y0=.125-p.area.origin[2]
    xs=np.arange(-6144,12289,4.)
    j=((xs-p.x)/p.pitch).astype(int)
    top=np.searchsorted(p.zs,4352)
    level=p.y[top:,j]
    valid=level<y0
    i=np.where(valid.any(axis=0),valid.argmax(axis=0),len(level)-1)
    assert i.min()>0
    first,second=p.y[top+i-1,j],p.y[top+i,j]
    weight=np.clip((y0-first)/np.where(second!=first,second-first,.1),0,1)
    shore=p.zs[top+i-1]+weight*p.pitch
    a=np.c_[xs,shore]
    # The first crossing alone misses offshore rocks and the sides of
    # narrow headlands. Intersect the water plane along both grid axes.
    assert valid[-1].all() and not valid[0].any()
    cuts=[]
    for dz,dx in ((1,0),(0,1)):
        v,u=np.nonzero(np.diff(valid,axis=dx))
        h=level[v,u]
        frac=(y0-h)/(level[v+dz,u+dx]-h)
        cuts.append(np.c_[xs[u]+p.pitch*dx*frac,p.zs[top+v]+p.pitch*dz*frac])
    chain=cKDTree(np.concatenate(cuts))
    # Keep the plane continuous. Widen the dense band wherever a cove
    # crosses the same north-south line more than once. Every column has
    # the same number of rows, including the outer edges of each tile.
    center=gaussian_filter1d(shore,7.)
    last=p.zs[-1-(~valid[::-1]).argmax(axis=0)]
    # Turning around a cape, the crossing can leap hundreds of metres
    # from one column to the next. Fit envelopes with at most 1 m of
    # along-shore shift per metre across. This avoids needle triangles
    # stretching the wave into white stripes at the corners of bays.
    def lower(h):
        left=np.minimum.accumulate(h-xs)+xs
        right=np.minimum.accumulate((h+xs)[::-1])[::-1]-xs
        return np.minimum(left,right)
    first=lower(np.minimum(center,shore))
    end=-lower(-np.maximum(center,last))
    span=np.linspace(-57.,83.,42)[:,None]
    middle=first[None,:]+span+(end-first)[None,:]*((span+57.)/140.)
    assert np.max(np.abs(np.diff(middle,axis=1)))<=p.pitch+1e-4
    z=np.vstack([np.zeros(len(xs)),first[None,:]-np.array([249,131,81])[:,None],
                 middle,end[None,:]+np.array([104,124,176,297,523])[:,None],np.full(len(xs),12288.)])
    assert (np.diff(z,axis=0)>0).all()
    x=np.broadcast_to(xs,z.shape)
    dist=chain.query(np.c_[x.ravel(),z.ravel()])[0].reshape(z.shape)
    dist=np.minimum(dist,362.)
    dist[p.field(x,z)>=y0]*=-1.
    # The measured shore ends at the edges of this sheet. Fade out surf,
    # never the ocean, as the view reaches the distant terrain.
    dist+=smooth(756.,0.,np.minimum(x-xs[0],xs[-1]-x))*460.
    uv=np.stack((dist,np.zeros_like(x)),axis=-1)
    ocean=np.stack((x,np.full_like(x,y0),z),axis=-1)
    for i in range(0,x.shape[1]-1,56):
        sl=slice(i,i+57)
        for lo,hi in [(0,3),(3,len(z)-4),(len(z)-4,len(z)-1)]:
            rows=slice(lo,hi+1)
            g.static(grid(ocean[rows,sl],'2d7892',27,uv[rows,sl]))
    # Dark blocks at the foot break the long outline. Avoid the obsolete
    # arch, whose broad host cliff is retained by the elevation model.
    rng=np.random.default_rng(112)
    east=np.searchsorted(xs,4656)
    forward=unit(np.c_[np.ones_like(center)*4,np.gradient(gaussian_filter1d(shore,1.6))])
    side=forward[:,::-1]*[-1,1]
    for delta,count,span in [((-4,9),3643,(.82,5.8)),((1,24),1127,(.42,3.3))]:
        idx=rng.integers(east+105,len(a)-55,count)
        xz=a[idx]+side[idx]*rng.uniform(*delta,(len(idx),1))
        y=p.field(*xz.T)
        d=rng.uniform(*span,len(idx))
        high=rng.uniform(.61,1.34,len(idx))*d
        # Anchor blocks at the tide line. The terrain rises several
        # metres over one cell on the scarp itself, where a centred
        # boulder could otherwise appear suspended on the sheer face.
        shoal=y<=y0+.27
        at=np.c_[xz[:,0],np.maximum(y,y0)-high*.223,xz[:,1]]
        rocks=place(at,np.c_[d*1.21,high,d],rng.random(len(d))*6.28,'433e42',rng.random(len(d)))
        g.group('rock',rocks[shoal])


def headwater(g,k,scale,rise):
    """Tie the falling sheet to an irregular bed, including both banks.

    The gorge is cut back under the cliff. Carry a lip from the uncut
    ground to that wall rather than leaving a raised ribbon across the gap.
    The upstream limit is buried beneath a shallow rocky cascade.
    """
    rng=np.random.default_rng(348+k)
    start=-45 if k==0 else -28
    def reach(u):
        v=np.sin(u/17.)*1.7
        width=scale*(2.78+.261*np.sin(u*.37)+.21*np.sin(u*1.7))
        y=rise+.34+smooth(-3,-56,u)*3.5+.165*smooth(-4.,.2,u)
        return v,width,y
    # Join the bank behind the brow to the outer wall. The returned
    # end faces go below the shelf so drone views from either side work.
    u=np.linspace(start-.25,-.16,154)[:,None]
    cross=np.linspace(-1,1,61)[None,:]
    center,width,h=reach(u)
    outer=abs(cross)
    v=center+cross*width*3.33
    y=h-.243+smooth(.198,.488,outer)*(.64+.37*np.sin(v*1.3+u*.56)+.15*np.sin(v*3.3-u))
    y-=2.92*smooth(.646,1.,outer)+.68*smooth(-.69,.44,u)
    x,z=rim(k,u,v)
    b=np.stack((x,y,z),axis=-1)
    g.static(grid(b,'736657',33))
    # The brow reaches the vertical face in ravine.cliff. Bury only
    # the upstream and lateral skirts. A square downstream return shows
    # through the aerated water when the camera is low in the bowl.
    for section in (b[:,0],b[:,-1],b[0]):
        skirt=np.stack([section,section-[0,1.42,0]],axis=1)
        uv=np.stack([np.linspace(5.,11.,len(skirt)),np.ones(len(skirt))],axis=1)
        g.static(grid(skirt,'ffffff',30,np.broadcast_to(uv[:,None,:],(*skirt.shape[:2],2))))
    across=np.linspace(-1.,1.,17)[None,:]
    u=np.linspace(start,1.01,192)[:,None]
    center,width,h=reach(u)
    v=center+across*width
    x,z=rim(k,u,v)
    y=h+.028*np.sin(u*2.26+v*4)-smooth(0,.99,np.abs(across))*.09-1.75*smooth(start+1.84,start,u)
    spray=smooth(-9.,1.,u)+.32*smooth(.34,.93,np.sin(v*.81+u))
    tint=np.stack([.284*spray,.67*spray,.38*across**2+u*0],axis=-1)
    g.static(grid(np.stack((x,y,z),axis=-1),tint,32,np.stack(np.broadcast_arrays(v,u),axis=-1)))
    for bank in (-1,1):
        t=rng.uniform(start,.03,216)
        center,width,h=reach(t)
        ratio=rng.uniform(.912,2.26,len(t))
        off=center+bank*width*ratio
        x,z=rim(k,t,off)
        size=rng.uniform(.34,1.79,len(t))*scale
        at=np.c_[x,h+size*.017+smooth(1.,1.62,ratio)*.371,z]
        g.group('streamstone',place(at,np.c_[size,size*.84,size*1.31],
                                    rng.random(len(t))*6.28,'847362',rng.random(len(t))))
        green=(ratio>1.51)&(size>.64)
        s=size[green]
        tips=at[green]+np.array([0,.221,0])*s[:,None]
        g.group('vines',place(tips,np.c_[s*1.61,s*2.64,s*1.72],
                              rng.random(len(s))*6.28,'335927',rng.random(len(s))))


def splash(g,p,k):
    _,__,f,lip,pool=DROPS[k]
    scale=1. if k==0 else .56
    base=pool-p.area.origin[2]
    rise=lip-p.area.origin[2]
    rng=np.random.default_rng(1069+k)
    # The pools and their outlets share a continuous surface in basins.py.
    # Pressure at the foot of the curtain throws up irregular, low crests.
    # Bury their skirts in the pool and keep them out of the contact mesh.
    # UV stores the wave phase and height above the submerged skirt.
    from geometry import join
    spray=[]
    mist=np.random.default_rng(172+k)
    for j in range(186):
        theta=mist.uniform(-np.pi,np.pi)
        radius=mist.uniform(.63,7.13)
        along,across=np.cos(theta),np.sin(theta)
        size=mist.uniform(.28,1.16)*(1.-.052*radius)
        rise_m=mist.uniform(.24,1.14)*scale*size
        rings=np.array([[-.26,1.04],[.36,.54],[.83,.29],[1.,0.]])
        arc=np.linspace(0,2*np.pi,8)[None,:]+rings[:,0:1]*.33
        extent=mist.uniform(.67,1.29,arc.shape)*size*rings[:,1:2]
        r=radius+np.cos(arc)*extent*.796+rings[:,0:1]*size*.61
        side=np.sin(arc)*extent*1.32
        u=(19+r*along-side*across)*scale
        v=(r*across+side*along)*scale*.866
        x,z=rim(k,u,v)
        lift=np.broadcast_to((rings[:,0:1]+.26)*rise_m,x.shape)
        y=base+.045-.26*rise_m+lift
        uv=np.stack((np.full_like(x,theta+radius*3.46),lift),axis=-1)
        spray.append(grid(np.stack((x,y,z),axis=-1),'e1eff5',28,uv))
    g.static(join(spray))
    # Crown and stream above the lip, joined to a curved, accelerating sheet.
    headwater(g,k,scale,rise)
    # A small coherent core, surrounded by thin independent streams which
    # broaden and start to break apart in the aerated lower third.
    for j in range(69):
        t=np.linspace(0,1,183)[:,None]
        q=np.linspace(-1.,1.,5)[None,:]
        eddy=rng.uniform(-.8,.8) if j else 0.
        fringe=j>=45
        offset=(0 if not j else rng.uniform(-2.29,2.29))*scale
        width=(1.43 if j==0 else rng.uniform(.039,.239))*scale
        if fringe:
            offset=np.sign(offset)*rng.uniform(1.48,2.29)*scale
            width=rng.uniform(.031,.082)*scale
        fall=rise-base
        spread=.879-.287*np.sin(t*np.pi)+t**3*.529
        if fringe:spread+=.72*t+.167*np.sin(13*t+2*j)*t
        var=.25*np.sin(38*t+3.7*j)+.21*np.sin(67*t+1.4*j)+.09*np.cos(151*t-j)
        finger=width*(1.+var*(.57 if not j else 1.25))
        v=(offset+q*finger)*spread
        # The chute turns at the toe of the lip. Carry the whole stream
        # sideways, then into the middle of the observed plunge basin.
        bend=(3.26 if not k else -2.47)*np.sin(t*np.pi)*np.exp(-1.73*t)
        v+=scale*(bend+.39*np.sin(9*t)*np.sin(np.pi*t))
        if fringe:v+=.463*scale*t*np.cos(41*t+4.21*j)
        # Stray streams are blown outward on the exposed side of
        # the fall. At the lip they still join the unbroken surface above.
        v+=scale*(.41*np.sin(17*t)+.69*np.sin(6*t)+1.09*eddy)*t
        v+=scale*(np.sin(34*t+j)*t*.53+np.sin(70*t+3*j)*t*t*.31+.76*np.cos(9*t+j*4)*t)
        u=.48+rng.uniform(.1,.87)+(18.6+eddy*5.4)*scale*t+q*eddy*.57+width*np.sin(j+t*47)*.095
        u+=1.18*np.sin(t*np.pi)+var*t*t*.92
        x,z=rim(k,u,v)
        y=rise+.5-t*t*(fall+1.1)+q*0
        uv=np.stack(np.broadcast_arrays((q+1)*.5+j*1.41,t),axis=-1)
        g.static(grid(np.stack((x,y,z),axis=-1),'c7e8ec' if not j else 'edfaf8',26,uv))


def bankfern():
    """Small banks of pinnate leaves growing from moss seams."""
    from geometry import join
    from canopy import frond
    rng=np.random.default_rng(221)
    root=np.array([0.,-.149,0.])
    pieces=[]
    for i in range(10):
        color=np.array([.612,.824,.344])*rng.uniform(.73,1.13)
        pieces.append(frond(root,2.39*i,rng.uniform(.234,.482),.94-.094*i,.269,
                            .071,22,color,.817))
    return join(pieces)


def rills(g,p):
    """Shallow pools, ledges and wakes beneath the two bridge decks.

    The channels cross the same trail in opposite directions. The second
    coordinate always increases downhill, including for the foam texture.
    """
    rng=np.random.default_rng(957)
    g.models['bankfern']=[(bankfern(),0.,53.)]
    for t,points in entrance_vectors(p.area):
        sign=np.sign(points[0,1]-points[-1,1])
        # Detail the channel at 20 cm, without changing its banks at the
        # resolution of the terrain grid. Shallow terraces drop into pools.
        s=np.linspace(t[0],t[-1],5*(len(t)-1)+1)
        pos=np.column_stack([np.interp(s,t,c) for c in points.T])
        direction=unit(np.gradient(pos,axis=0))
        side=unit(np.cross(direction,[0,1.,0]))
        pos[:,1]-=smooth(37,65,abs(s))*18
        q=np.linspace(-1.,1.,37)[None,:]
        a=s[:,None]*sign
        w=q*(3.65+np.cos(a*.173)*.41)
        lng=a+.21*np.sin(w*1.53-a*.41)+.128*np.cos(w*3+a*1.26)
        phase=lng+.74*np.sin(lng*.23)
        drop=np.mod(phase+2.4,6.)-3.
        lip=.06*drop-.345*(smooth(-.91,.74,drop)-.5)
        ledge=smooth(-.46,.59,drop)*smooth(2.46,.59,drop)
        foam=np.zeros_like(drop)
        eddy=foam.copy()
        exposure=foam.copy()
        # Seed the wakes with the actual position and width of each stone.
        for bank in (-1,1,0):
            n=188 if bank else 48
            idx=rng.integers(65,len(pos)-65,n)
            offset=rng.uniform(2.14,4.21,n)*bank if bank else rng.uniform(-2.19,2.19,n)
            d=rng.uniform(.12,1.85,n) if bank else rng.uniform(.28,1.25,n)
            centers=pos[idx]+side[idx]*offset[:,None]
            centers[:,1]+=np.where(bank,.047,-.103)*d
            g.group('streamstone',place(centers,np.c_[d,d*.88,d*1.1],
                                         rng.random(n)*6.28,'756656',rng.random(n)))
            if bank:
                rows=(d>.95)&(abs(offset)<3.76)&(rng.random(n)>.43)
                at=centers[rows]+np.array([.16,.364,.083])*d[rows,None]
                scale=rng.uniform(.54,1.32,len(at))
                g.group('bankfern',place(at,scale[:,None],rng.random(len(at))*6.28))
            for i,x,r in zip(idx,offset,d*.52):
                sl=slice(i-19,i+20)
                along=(a[sl]-a[i])/(r+.18)
                across=(w[sl]-x)/(r+.08)
                radius=along**2+across**2
                eddy[sl]+=.08*np.exp(-radius*.41)
                exposure[sl]=np.maximum(exposure[sl],np.exp(-radius*.51))
                foam[sl]+=np.exp(-across**2*.734-((along-1.33)*.64)**2)
        flow=pos[:,None,:]+side[:,None,:]*w[:,:,None]
        flow[:,:,1]+=lip+.029*np.sin(a*1.6+3*q)+.016*np.cos(a*.37-8*q)+eddy
        tint=np.stack([ledge,np.minimum(foam,1),exposure],axis=-1)
        uv=np.stack(np.broadcast_arrays(w,a),axis=-1)
        g.static(grid(flow,tint,32,uv))


def install(g,p):
    ocean(g,p)
    if p.code=='AKAK':
        for k in range(2):splash(g,p,k)
        rills(g,p)
        p.rivers.water(g,p)
    if p.code=='HAVO':surf(g,p)

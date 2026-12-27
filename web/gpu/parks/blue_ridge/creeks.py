"""Fit river ribbons to the measured terrain below bridges.

Water positions on the two named falls are local scene interpretations. The
signed Cataract spur stops at the TS194 marker. There is no invented route
between the marker, the waterfall pin and the independent road circuit.
"""
import numpy as np
from scipy.spatial import cKDTree

from survey import read, distances, interp, unit, smooth, filt
from geometry import grid, place
from places import Frame, pad

UP=np.array([0.,1.,0.])


def cascade(g,p,r,source,grotto):
    rng=np.random.default_rng(76 if grotto else 88)
    if grotto:
        # The one-metre relief drops northwest into the ravine. Keep
        # the pool on that side and the abutment against the uphill wall.
        f=Frame(g,r.pos(2073.7),r.bearing(2073.7)+np.pi*.5)
        height=7.45
    else:
        f=pad(g,p,source[0],source[1],.23)
        height=7.6
    x0,z0=f.o[0],f.o[2]
    # Flanking ledges and the deep overhang behind the curtain.
    g.pads.append((x0,z0,11.))
    for i in range(4):
        x=np.linspace(-10,10,9)
        z=-(3.88 if i<3 else 1.85) if grotto else -1.3-i*.35
        origin=f.p(x,i*2.24,z)+rng.uniform(-.49,.49,(9,3))
        if grotto and i<3:
            # Trillium Gap wraps tightly under the overhang. Trim the
            # flanks to the back of the *curved* shelf, not a tangent.
            bed=cKDTree(r.p)
            for j,rock in enumerate(origin):
                dx,dz=np.mgrid[-9.:9.1:.35,0:10:.35]
                pts=rock+f.ex*dx.reshape(-1,1)-f.ez*dz.reshape(-1,1)
                distance=bed.query(pts[:,[0,2]])[0]
                valid=distance>r.half+2.67
                assert valid.any(), "Grotto abutment crosses the shelf"
                origin[j]=pts[np.argmin(np.where(valid,(dx*dx*1.55+dz*dz).ravel(),np.inf))]
        g.group('rock',place(origin,np.tile([4.29,4.28,3.49],(9,1)),
            rng.uniform(-.24,.24,9),'756753' if i%2 else '635a4e'))
        if not i:g.solid(origin,1.49,5.1)
    # Split shale bench. A broad base fills the seams, with progressively
    # finer, offset facets toward the edge. Leave headroom over the trail.
    shelf=np.random.default_rng(217)
    for tier,(y,depth,h) in enumerate([(-1.75,5.,2.71),(-.92,4.95,1.85),(-.21,3.8,1.11)]):
        x=np.linspace(-8,8,7+3*tier)
        z=-.44+.42*tier if grotto else -2.49+.23*tier
        cap=f.p(x,height+y+.38*np.sin(.71*x)+shelf.uniform(-.23,.16,len(x)),z-.022*x*x+shelf.uniform(-.41,.32,len(x)))
        scale=shelf.uniform(.69,1.26,cap.shape)*[5.83-1.06*tier,h,depth]
        if grotto:
            # Keep the extended lips either side of the pour. The sheet
            # bends forward through its first half metre of travel.
            cap-=np.maximum(0.,1.-np.abs(x)/5.)[:,None]*1.25*f.ez
        g.group('rock',place(cap,scale,f.yaw+shelf.uniform(-.41,.28,len(x)),['605648','77705a','536046'][tier]))
    for k in range(22):
        x=shelf.choice([-1,1])*shelf.uniform(1.53,8.)
        y=height+.08+.38*np.sin(.71*x)+shelf.uniform(-.22,.26)
        z=(1.18 if grotto else -1.78)-.02*x*x+shelf.uniform(-.14,1.3)
        size=shelf.uniform(.4,1.97)
        g.group('rhodo',place(f.p(x,y,z),[size*1.65,size*.76,size],x,
                               ['47652c','64723a','536619','888134'][k%4]))
    # A thin lip gives the water a visible run-in at higher viewpoints.
    x=np.linspace(-1.52,1.57,12)
    run=np.stack([f.p(x,height+.61+.18*t-.13*x*x, (2.09 if grotto else -.09)-t*4.3) for t in [1,.6,.3,0]])
    g.static(grid(run,'599895',7),end=414)
    # The rock shelf is inside the water, with a separate path behind.
    forward=2.47 if grotto else .28
    # A folded apron over the shelf. Every thread has its own start,
    # launch angle and time of flight. UV.y is fall time (not height).
    t=np.linspace(0.,1.,51)[:,None]
    lip=height+.65
    y=lip-(lip+.16)*t*t
    for i in range(26):
        a=(i-12.5)*.106
        core=1.-abs(a)*.59
        w=rng.uniform(.122,.284)*(.63+core)
        bow=rng.uniform(-.34,.41)+a*.142
        u=np.linspace(-.5,.5,6)[None,:]
        tilt=rng.uniform(-.3,.38)
        spread=1.+.39*t+.33*np.sin(24*t+4.3*i)*t*t
        x=a+t*bow+u*w*spread+.057*np.sin(i*27.+t*47)*t*t
        z=(forward-.86+t*(2.42+rng.uniform(-.19,.24))+.74*np.minimum(t*5,1)
           +.13*np.sin(a*7.6)+u*tilt+.038*np.cos(t*33+u*6+i)*t)
        points=f.p(x,y,z)
        tex=np.stack(np.broadcast_arrays(u+.5+i*.691,t*2.71+.23*i),axis=-1)
        g.static(grid(points,'b0dfd8' if i%3 else '599895',23,tex),end=420)
    # Feathered jets at the edges and an irregular crown of white water.
    # They occupy the downstream pool, beyond the walking shelf.
    for j in range(42):
        x=rng.uniform(-1.82,1.82)
        spread=np.linspace(-1.,1.,5)[None,:]
        v=np.linspace(0.,1.,11)[:,None]
        h=rng.uniform(.21,.72)
        pos=f.p(x+.156*spread+.24*v*x,
                .038+h*np.sin(v*3.28)*(1-.59*spread**2),
                forward+rng.uniform(1.65,2.29)+v*rng.uniform(.28,1.19)+.09*spread**2)
        tex=np.stack(np.broadcast_arrays(.49*spread+j*.37,v*.72+.53*j),axis=-1)
        g.static(grid(pos,'c0ded3',23,tex),end=179)
    # Boulder talus and ferns frame the downstream pool on its low side.
    shelf_test=cKDTree(r.p)
    for i in range(58):
        x=shelf.choice([-1,1])*shelf.uniform(2.18,7.41)
        pt=f.p(x,0.,forward+shelf.uniform(1.73,9.91))
        if shelf_test.query(pt[[0,2]])[0]<r.half+1.82:continue
        pt[1]=p.field(pt[0:1],pt[2:3])[0]-.11
        span=shelf.uniform(.51,2.28)
        g.group('rock',place(pt,[span*1.42,span*.76,span],x,'5f6352' if i%2 else '756d61'))
        if span>1.38:g.solid(pt,span*.47,span*.37)
        if i%2:g.group('rhodo',place(pt+[.53,.24,.25],[1.1,.82,1.3],-x,'7d8d36'))
    for i in range(24):
        u=rng.uniform(-1.,1.)
        g.group('rock',place(f.p(u*3,-.11,forward+rng.uniform(1.,3.)),
                  [rng.uniform(.32,1.26),.56,rng.uniform(.44,1.34)],u,'989883'))

    distance=np.linspace(0,16,27)
    flow=f.p(.22*np.sin(distance*.86),.112-.083*distance-.0037*distance**2,forward+1+distance)
    width=2.17+.38*np.sin(distance*1.32)+.73*np.exp(-((distance-1.44)**2))
    # On steep ground the stream follows the actual gorge after the pool.
    natural=filt(p.field(flow[:,0],flow[:,2]),1.42)
    flow[:,1]+=smooth(2.,11.,distance)*np.minimum(0,natural+.18-flow[:,1])
    flow[:,1]=np.minimum.accumulate(flow[:,1])
    # Cut a shallow pool out of earth, leaving the upper footpath intact.
    x0,z0=flow[2,[0,2]]
    zone=np.where((abs(p.xs-x0)<8)[None,:]&(abs(p.zs-z0)<8)[:,None])
    x,z=p.xs[zone[1]],p.zs[zone[0]]
    pc=np.c_[x,z]
    radius=np.linalg.norm(pc-[x0,z0],axis=1)
    dist,j=cKDTree(r.p).query(pc)
    channel=(1.-smooth(1.8,4.8,radius))*smooth(r.half,r.half+1.3,dist)
    p.y[zone]-=channel*np.maximum(0,p.y[zone]-f.o[1]+.48)
    p.cover[zone]=0
    # Bury both banks and both ends in the cut terrain. A flat edge can
    # otherwise be seen from below while rounding the footpath.
    line=np.stack([flow+q*width[:,None]*f.ex-abs(q)**5*.14*UP for q in [-1.47,-.91,-.59,0,.59,.91,1.47]],axis=1)
    ground=p.field(line[:,:,0].ravel(),line[:,:,2].ravel()).reshape(line.shape[:2])
    rim=np.zeros(ground.shape,bool)
    rim[:,[0,-1]]=True
    rim[[0,-1],:]=True
    line[:,:,1]=np.where(rim,np.minimum(line[:,:,1],ground-.76),line[:,:,1])
    g.static(grid(line,'3f8382',7),end=406)


def stream(g,p,key,observations,tree,widths,road_y,raised):
    coords=(np.array(observations['en'])-p.area.origin[:2])*[1,-1]
    s=distances(coords)
    step=np.linspace(0,s[-1],max(6,round(s[-1]/1.24)))
    pts=filt(interp(step,s,coords),1.36)
    dist,index=tree.query(pts)
    reach=(dist<153)&(pts[:,0]>p.x+16)&(pts[:,0]<p.X-16)&(pts[:,1]>p.z+16)&(pts[:,1]<p.Z-16)
    if not reach.any():return
    rng=np.random.default_rng(int(key[2:]))
    name=observations['attributes'].values()
    wide='Roaring Fork' in name or 'Fighting Creek' in name
    width=2.55 if wide else 1.34
    # Grade the bed in the footprint of the creek only. Under a road,
    # the surveyed deck remains the top surface of the road contact model.
    delta=dist-widths[index]
    raw=p.field(pts[:,0],pts[:,1])
    water=filt(raw,2.55)-.13
    under=road_y[index]-np.where(raised[index],.92,.41)
    water=np.minimum(water,under+.51*np.maximum(0,delta-1.8))
    rights=unit(np.gradient(pts,axis=0))[:,::-1]*[-1,1]
    start_ends=np.diff(np.r_[0,reach,0].astype(int))
    for start,finish in zip(np.where(start_ends==1)[0],np.where(start_ends==-1)[0]):
        if finish-start<5:continue
        a,b=start,finish
        path=pts[a:b]
        extent=int(np.ceil(width/p.pitch))+2
        dl=np.mgrid[-extent:extent+1,-extent:extent+1].reshape(2,-1).T
        e=np.rint((path-[p.x,p.z])/p.pitch).astype(int)
        k=np.unique(e[:,None,0]+p.width*e[:,None,1]+dl[:,0]+p.width*dl[:,1])
        i,j=k//p.width,k%p.width
        xyz=np.c_[p.xs[j],p.zs[i]]
        radius,t=cKDTree(path).query(xyz)
        floor=water[a+t]-.337
        blend=1.-smooth(width-.18,width+1.78,radius)
        p.y[i,j]+=np.minimum(0,floor-p.y[i,j])*blend
        p.cover[i,j]=np.rint(p.cover[i,j]*(1.-blend)).astype(np.uint8)
        p.kind[i,j]=np.where(radius<width,81,p.kind[i,j])
        noise=filt(rng.uniform(-.45,.42,len(path)),2.1)
        cx=path[:,0];cz=path[:,1]
        points=[]
        for offset in (-1.46,-1,0,1,1.46):
            sides=path+rights[a:b]*(offset*(width+noise[:,None]))
            lateral,ii=tree.query(sides)
            shoulder=lateral-widths[ii]
            # A centerline below a parallel path can still have its far
            # edge emerge through the bank on a cross-slope. Cap both
            # edges at the grade of the nearest path, with room for a lip.
            cap=road_y[ii]-np.where(raised[ii],.82,.54)+np.maximum(0,shoulder-.33)*.52
            level=np.minimum(water[a:b]-(.67 if abs(offset)>1 else .014*offset),cap)
            lip=p.field(sides[:,0],sides[:,1])-.51
            if abs(offset)>1:level=np.minimum(level,lip)
            else:level[[0,-1]]=np.minimum(level[[0,-1]],lip[[0,-1]])
            points.append(np.c_[sides[:,0],level,sides[:,1]])
        shape=np.stack(points,axis=1)
        uv=np.stack(np.meshgrid(np.arange(5)*.5,step[a:b]),axis=-1)
        for lo in range(0,len(path)-1,65):
            idx=slice(lo,lo+66)
            g.static(grid(shape[idx],'3f8381',7,uv[idx]),end=790)
        sel=np.arange(0,len(path),3)
        sel=sel[delta[a+sel]>.91]
        if not len(sel):continue
        rocks=path[sel]+rights[a:b][sel]*rng.uniform(-width,width,(len(sel),1))
        rock=np.c_[rocks[:,0],water[a:b][sel]-.054,rocks[:,1]]
        w=rng.uniform(.27,1.24,len(sel))
        g.group('rock',place(rock,np.c_[w,w*.71,w*.97],rng.uniform(0,6.28,len(sel)),'6c685a'),end=224)


def drain(g,p):
    if p.area.name not in ('fork','sugar'):return
    data=read('smokies/observations.json')
    widths,y,raised=[np.concatenate([getattr(r,key) for r in p.area.roads]) for key in ('width','y','structure')]
    tree=cKDTree(p.paths)
    for key,record in data.items():
        if key.startswith('WS'):stream(g,p,key,record,tree,widths,y,raised==1)
    grotto=p.area.name=='fork'
    point=data['P3' if grotto else 'P2']['en']
    cascade(g,p,p.area.roads[-1],(np.array(point)-p.area.origin[:2])*[1,-1],grotto)
    p.y=np.rint(p.y*16)/16

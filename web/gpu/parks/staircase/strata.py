"""Sub-grid relief from the local shape of the two-metre terrain.

Read ridge lines on the original surface, then measure exposed height
again on the finished road cut. Extrusions are artwork. Keep them inside
the outcrop footprint and away from the paths, waterfalls and arches.
"""
import numpy as np
from scipy.ndimage import maximum_filter,minimum_filter

from country import unit, smooth
from heights import pages
from geometry import place,grid,join,rgb
from stone import signed,skin

def block(kind,seed,detail):
    """One stratified mass per draw. Normalized axes run along the rim,
    from foot to crown and from the supporting wall to the exposed face.
    All resolutions keep the same bedding planes, split and cap."""
    rng=np.random.default_rng(seed+3803)
    if kind=='spire':
        shoulder=rng.uniform(.53,.812)
        neck=rng.uniform(.29,.48)
        head=rng.uniform(.41,.763)
        cap=rng.uniform(.783,.91)
        beds=[(-.44,1.52),(.047,1.33),(.24,1.08),(.33,1.12),(.404,.895),(.545,.81),(.564,.86),
              (.687,shoulder),(.721,shoulder*1.05),(cap-.038,neck),(cap,head),
              (.963,head*.85),(.992,head*.71),(1.,.01)]
        square=rng.uniform(.42,.84)
        lean=rng.uniform(-.34,.36)
    elif kind=='flute':
        nick=rng.uniform(.17,.412)
        lip=rng.uniform(.71,.9)
        beds=[(-.35,1.57),(.009,1.31),(nick,1.),(nick+.053,1.035),(.51,.834),
              (.582,.894),(lip,.762),(.956,.682),(.988,.52),(1.,.01)]
        square=rng.uniform(.39,.74)
        lean=rng.uniform(-.27,.29)
    elif kind=='shelf':
        # The Fold is a succession of tilted rock fins. Keep a broad
        # apron, a cut joint and a projecting shoulder. Break the crown
        # on a different plane in each variant, including at distance.
        joint=rng.uniform(.382,.592)
        ledge=rng.uniform(.703,.876)
        cap=rng.uniform(.38,.77)
        beds=[(-.41,1.67),(.074,1.425),(.244,1.132),(joint-.106,1.012),
              (joint-.031,.851),(joint,.933),(joint+.041,1.051),
              (ledge,.876),(ledge+.037,.941),(.945,.686),(.982,cap*.72),(1.,.012)]
        square=rng.uniform(.357,.791);lean=rng.uniform(-.311,.334)
    else:
        beds=[(-.77,.73),(-.04,1.),(.41,.98),(.58,.97),(.948,.776),(1.,.019)]
        square=rng.uniform(.33,.849);lean=rng.uniform(-.193,.221)
    phases=rng.uniform(-np.pi,np.pi,5)
    count=(7,13,21)[detail] if kind=='shelf' else (6,10,18)[detail]
    angle=np.arange(count)*2*np.pi/count
    flute=.119*np.sin(3.*angle+phases[0])+.066*np.sin(5.*angle+phases[2])+.059*np.sin(8.*angle+phases[1])
    edge=.166*np.sin(6.*angle+phases[4])+.067*np.cos(3.*angle+phases[0])
    lift=np.cos(angle)*rng.uniform(-.101,.11)+np.sin(angle)*rng.uniform(-.136,.187)
    shape=[];colors=[]
    for j,(h,size) in enumerate(beds):
        if detail==0:
            coarse=[0,2,4,6,8,10,11] if kind=='shelf' else [0,2,len(beds)-5,len(beds)-3,len(beds)-1]
            if j not in coarse:continue
        if detail==1 and j in [5,7] and len(beds)>9:continue
        crack=flute+.04*np.cos(j+angle*4.2)
        face=signed(np.sin(angle),square)
        x=size*(1.+crack)*signed(np.cos(angle),square)+lean*h
        y=h+.026*size*edge+lift*(size if kind=='scree' else .175)
        z=size*face*(1.+crack*.92)-.09*h+.05*np.sin(h*6.21+phases[4])
        if kind=='shelf':
            ledge_cut=np.sin(3.67*h+2.13*angle+phases[3])
            sag=.054*(np.cos(angle+phases[3])+.38*ledge_cut+.214*np.sin(angle*5+phases[4]))
            y+=size*sag+.022*edge
            x+=.074*ledge_cut*size
            z+=.091*np.sin(h*7.61+3*angle+phases[1])*size
        tone=.786+.172*h+edge+.082*np.sin(phases[3]+j*3.)
        colors.append(np.clip(tone,.22,1.)[:,None]*[1.,.971,.929])
        shape.append(np.c_[x,y,z])
    return skin(np.asarray(shape),np.asarray(colors),46 if kind!='scree' else 18)

def palette(g,kind,n):
    limits={'spire':(212,687,2620),'flute':(196,614,2540),'shelf':(118,519,2070),'scree':(65,142,413)}
    first,second,third=limits[kind]
    for i in range(n):
        k=i+{'spire':21,'flute':170,'shelf':433,'scree':954}[kind]
        g.models[kind+str(i)]=[(block(kind,k,2),0.,first),(block(kind,k,1),first,second),
                               (block(kind,k,0),second,third)]

def groups(g,kind,rng,points,size,angle,color=(1.,1.,1.),variants=19):
    palette(g,kind,variants)
    keys=rng.integers(0,variants,len(points))
    for i in range(variants):
        m=keys==i
        if not m.any():continue
        g.group(kind+str(i),place(points[m],size[m],angle[m],color[m] if np.ndim(color)>1 else color))

def candidates(p):
    k=p.area.zone
    xz,height,_=pages(k)
    pick=[]
    for start in range(0,len(height),140):
        # Nine metre shoulders on either side of the local crown.
        # Compare opposite samples too, to include narrow arêtes.
        src=height[start:start+140]
        h=np.nan_to_num(src,nan=-1.e5)
        crest=maximum_filter(h,(1,5,5))
        low=minimum_filter(h,(1,11,11))
        ridge=(h==crest)&(h-low>4.45)
        safe=(low>0)
        concave=np.zeros_like(h)
        for axis in (1,2):
            opp=(h-np.roll(h,3,axis))+(h-np.roll(h,-3,axis))
            concave=np.maximum(concave,opp)
        ridge|=(concave>4.2)&(h-low>6.)&(concave==maximum_filter(concave,(1,4,4)))
        # Do not generate a line of stones along an inset seam.
        tile,j,i=np.nonzero(ridge&safe)
        use=(i>=3)&(j>=3)&(i<=61)&(j<=61)
        pick.append(xz[start+tile[use]]+np.c_[i[use],j[use]]*2.)
    return np.vstack(pick)

def exposures(g,p,rng):
    bry=p.area.zone=='bry'
    q=candidates(p)
    d=p.area.gap(q)
    limit=np.where((q[:,0]>-7410)&(q[:,0]<-1340),558.,442.)
    if bry:limit=np.full(len(q),727.)
    keep=(d>6.1)&(d<limit)
    x,z=q.T
    if bry:
        keep&=(x>-410)&(z<2311)&(z>-3410)
        for a,b,w in [(98.5,-98.5,23),(200,106,25),(613,-249,22),(100.,1497.,34)]:
            keep&=np.hypot(x-a,z-b)>w
    else:
        for a,b,w in [(-19161,11341,64),(-16977,5054,42),(-19756,2178,36),(-6489,1102,66)]:
            keep&=np.hypot(x-a,z-b)>w
    q=q[keep];d=d[keep]
    angle=np.arange(12)*(np.pi/6.)
    axes=np.c_[np.cos(angle),np.sin(angle)]
    height=p.field(*q.T)
    sample=q[:,None,:]+axes[None,:,:]*(8.6 if bry else 13.2)
    relief=height[:,None]-p.field(*np.moveaxis(sample,-1,0))
    exposed=np.minimum(relief[:,:6],relief[:,6:])
    strongest=relief.argmax(axis=1)
    front=axes[strongest]
    drop=np.max(relief,axis=1)
    prominence=np.max(exposed,axis=1)
    chance=(.673 if bry else .599)+.294*smooth(3.,12.,prominence)
    chance*=1.-.78*smooth(241.,669.,d)
    use=(drop>(5.31 if bry else 8.7))&(rng.random(len(q))<chance)
    # Only exposed beds receive a column. Do not replace earth mounds
    # under a canopy, or add trees on top of newly exposed stone.
    green,_,wood,_=p.basin.detail(*q.T)
    use&=(green<.54)&(wood<.335)
    units=use&(prominence>3.2)&bry
    facing=use&~units
    for mask,kind in [(units,'spire'),(facing,'flute' if bry else 'shelf')]:
        n=mask.sum()
        if not n:continue
        dz=drop[mask]
        a=front[mask]
        # Soil over a rounded DEM crown blends into the pedestal.
        reach=(np.clip(2.59+.068*dz,2.06,5.11) if bry else np.clip(3.38+.12*dz,3.,10.6))
        reach=np.minimum(reach*rng.uniform(.79,1.13,n),.418*(d[mask]-1.3))
        radius=reach*rng.uniform(.723,1.26,n)
        yaw=np.arctan2(-a[:,0],a[:,1])+rng.uniform(-.281,.28,n)
        loc=q[mask]+a*(reach*rng.uniform(.16,.701,n))[:,None]
        extension=rng.uniform(.58,3.76,n) if bry else rng.uniform(.141,1.66,n)
        if kind=='spire':extension+=rng.uniform(1.51,6.8,n)
        tall=np.clip(1.23*dz+extension,6.,73.)
        top=height[mask]+extension
        # Place each pedestal across the full cut instead of trusting a
        # single upslope post. The maximum outer radius includes flute,
        # angular corner and lean. Keep the same cap at all three LODs.
        angle=np.arange(20)*(.1*np.pi)
        a=np.c_[np.cos(yaw),np.sin(yaw)]
        b=a[:,::-1]*[-1.,1.]
        xz=loc[:,None,:]+2.28*(a[:,None,:]*(radius[:,None]*np.cos(angle))[:,:,None]
                             +b[:,None,:]*(reach[:,None]*np.sin(angle))[:,:,None])
        foot=np.min(p.field(xz[:,:,0],xz[:,:,1]),axis=1)
        tall=np.maximum(tall,(top-foot+2.28)/1.245)
        root=top-tall
        color=rng.uniform(.51,1.,(n,1))*np.array([1.,.953,.92])
        groups(g,kind,rng,np.c_[loc[:,0],root,loc[:,1]],np.c_[radius,tall,reach],yaw,color)
        print(kind,n,'crowns',round(float(tall.max()),1),'m',flush=True)

def chamber(g,p):
    # The true slot is narrower than a two metre raster can resolve.
    # Use the two opposing 8 m sections for their independent heights.
    # A fluted wall turns into a shallow overhang above a dry opening.
    r=p.area.by['singing']
    s=np.linspace(32.,r.axis[-1],245)
    h=np.interp(s,r.axis,r.y)
    rng=np.random.default_rng(241)
    depth,pitch=np.meshgrid(s,np.array([-.34,0.,.035,.069,.104,.14,.176,.201,.235,.29,
                                       .37,.46,.518,.541,.587,.646,.699,.714,.796,.871,.94,1.0,1.08]))
    tip=np.clip(pitch,0.,1.)
    for side in (-1.,1.):
        wall=r.pos(s,8.6*side)
        exposed=p.field(wall[:,0],wall[:,2])-h
        from scipy.ndimage import gaussian_filter1d
        height=np.clip(gaussian_filter1d(exposed,10),.14,76.)
        mouth=1.-smooth(34.,64.,s)
        slot=2.21+.43*np.sin(.199*s+side*1.7)+.28*np.sin(.48*s)+2.74*mouth
        grain=.377*np.sin(.899*depth+tip*8.7+side)+.197*np.sin(1.96*depth+tip*1.88)+.12*np.cos(4.1*depth)
        ledge=smooth(.131,.298,tip)*smooth(.87,.51,tip)
        gap=slot+tip**1.54*3.81-.908*ledge+.63*grain
        gap+=.364*np.sin(.379*depth+.342*height*tip)+.258*np.sin(13.81*tip+.347*depth)
        gap=np.maximum(gap,1.902-.689*ledge)
        gap+=4.8*smooth(.813,1.,tip)+.72*(pitch<0.)
        level=height[None,:]*pitch-.12+.18*np.sin(depth*.76)+.71*grain*tip
        q=r.pos(depth.ravel(),side*gap.ravel(),level.ravel()).reshape((*tip.shape,3))
        # Check clearance against the whole winding passage. An offset
        # at a tight corner may turn back across the next section.
        foot=q[:4].reshape(-1,3)
        from scipy.spatial import cKDTree
        dist,i=cKDTree(r.p).query(foot[:,[0,2]])
        fix=dist<1.62
        run=unit(foot[:,[0,2]][fix]-r.p[i[fix]])
        foot[fix,0]+=run[:,0]*(1.62-dist[fix])
        foot[fix,2]+=run[:,1]*(1.62-dist[fix])
        tint=np.clip(.721+.24*tip+.121*grain+.116*np.sin(depth*.36)
                     +rng.uniform(-.053,.056,tip.shape),.427,1.)
        g.static(grid(q,rgb('ffc999')[None,None,:]*tint[:,:,None],46),end=865)
        for u in np.arange(48.,r.axis[-1],9.):
            q=r.pos(u)
            g.pads.append((*q[[0,2]],5.25))

def scree(g,p,rng):
    # Erosion fans develop below high scarps. Use the uphill sample,
    # tangent, and slope of the underlying face to set the size and lie.
    bry=p.area.zone=='bry'
    road=np.vstack([r.p[::8] for r in p.area.roads if r.name in (
        'highway','fold','burr','upper','post','singing','escalante','hq','surprise','falls','twist',
        'pool','strike','rim','peek','queens','navajo','window','spur','bluff','trail')])
    seeds=np.repeat(road,4 if bry else 6,axis=0)
    q=seeds+rng.normal(0.,34.7,seeds.shape)
    gap=p.area.gap(q)
    q=q[gap>3.06];x,z=q.T
    y=p.field(x,z)
    grad=np.c_[p.field(x+2.2,z)-p.field(x-2.2,z),p.field(x,z+2.2)-p.field(x,z-2.2)]
    axis=unit(grad)
    slope=np.linalg.norm(grad,axis=1)/4.4
    cliff=p.field(*(q+axis*19.4).T)-y
    use=(slope<1.19)&(cliff>3.)&(rng.random(len(q))<.068+.311*smooth(4.,17.,cliff))
    if not use.any():return
    count=use.sum()
    n=np.repeat(np.flatnonzero(use),rng.integers(2,6,count))
    bank=axis[n]
    hit=q[n]+rng.normal(0.,1.318,(len(n),2))+bank*rng.uniform(-1.,1.,(len(n),1))
    weight=smooth(4.,16.,cliff[n])
    size=np.exp(rng.uniform(-1.52,.631,len(n)))*(.701+.512*weight)
    gap=p.area.gap(hit)
    valid=(gap>size*1.56+.33)
    if p.riparian is not None:
        tree,radius=p.riparian
        dist,i=tree.query(hit,distance_upper_bound=15.)
        valid&=dist>radius[np.minimum(i,len(radius)-1)]+.74
    if bry:
        valid&=(hit[:,0]>-462)&(hit[:,1]<2230)
    else:
        valid&=(np.linalg.norm(hit-[-16977,5054],axis=1)>15.)
        valid&=(np.linalg.norm(hit-[-19756,2178],axis=1)>10.)
    # Test the *final* location. A fragment kicked a metre sideways
    # from a flat site may land halfway up the wall of a narrow gully.
    # Reject unstable sites where the next LOD drops out under a stone.
    x,z=hit.T
    h=p.field(x,z)
    drop=np.zeros_like(h)
    for ax,az in [(1.,0.),(-1.,0.),(0.,1.),(0.,-1.)]:
        step=np.maximum(1.16,size)
        drop=np.maximum(drop,np.abs(h-p.field(x+ax*step,z+az*step))/step)
    u=x/4.;v=z/4.
    i=np.floor(u);j=np.floor(v)
    a,b,c,d=(p.field(4*(i+du),4*(j+dv)) for du,dv in ((0,0),(1,0),(0,1),(1,1)))
    u-=i;v-=j
    lod=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
    valid&=(drop<.943)&(h-lod<.186*size+.084)
    q=hit[valid];n=n[valid];bank=bank[valid];size=size[valid]
    h=p.field(*q.T)
    yaw=np.arctan2(bank[:,0],-bank[:,1])+rng.uniform(-.65,.65,len(n))
    y=h-.206*size*(1.+drop[valid])
    angle=bank[:,0]*.182+bank[:,1]*.361
    pale=np.clip(.68+.26*np.cos(q[:,0]*.00431+q[:,1]*.00373)+angle,.1,1.)
    if bry:pale*=.45
    else:
        pale=np.where((q[:,0]<-12200)|(q[:,0]>14200),.8,.49*pale)
    color=rgb('af522c')+pale[:,None]*(rgb('e4cbaa')-rgb('af522c'))
    color*=rng.uniform(.51,.971,(len(n),1))
    at=np.c_[q[:,0],y,q[:,1]]
    dims=size[:,None]*rng.uniform([.61,.423,.487],[1.16,1.27,.971],(len(n),3))
    groups(g,'scree',rng,at,dims,yaw,color,variants=7)
    print(len(n),'fragments',flush=True)

def install(g,p):
    rng=np.random.default_rng(19537 if p.area.zone=='bry' else 48653)
    exposures(g,p,rng)
    if p.area.zone=='ctr':chamber(g,p)
    scree(g,p,rng)

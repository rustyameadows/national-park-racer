"""Sierra trees. Fit an individual giant and share form across the grove.

The timber archive supplies lower rings, crown cells and the height of
General Sherman. Bark, roots, individual branch paths and the crowns of
neighbouring trees are illustrations. All tiers keep their original axis.
"""
import numpy as np
from scipy.spatial import cKDTree
from country import xy,read,unit,smooth
from geometry import grid,join,rgb,place,transform
from forest import UP,PI,twig,roundel,spray

BARK=53
HERO=read('data/timber.json')['sherman']

def bole(profile,seed,n,shape,hero):
    # Wider and more fluted near the ground. A narrow dark furrow lies
    # between the raised fibres. Lock the frequencies to the angle as
    # the cross section changes rather than projecting down from above.
    y,x,z,rad=np.array(profile).T
    theta=np.linspace(0,2*PI,n+1,dtype=float)[None,:]
    t=theta+.036*np.sin(y[:,None]*.137+seed)+.009*np.cos(y[:,None]*.357)
    buttress=smooth(10.,-.15,y)[:,None]
    vein=.5+.5*np.sin(theta*9+.32*seed+.45*np.sin(t*3))
    fan=.5+.5*np.cos(t*5+.8*seed)
    fissure=(.5+.5*np.cos(theta*17+np.sin(t*7+seed)))**5
    fold=(.115*vein+.096*fan-.101-.084*fissure)*(.29+1.42*buttress)
    # Buttresses are part of the measured trunk mesh. Keep one continuous
    # surface, even from the near railing, as each ridge reaches the soil.
    feet=(.5+.5*np.cos(theta*11+1.17*np.sin(theta*4+.078*seed)))**3
    asymmetry=.5+.5*np.sin(theta*5+seed*.376)
    root=feet*(.122+.075*asymmetry)*smooth(5.1 if hero else 2.71,-.54,y)[:,None]**2
    r=rad[:,None]*(1+fold+root)
    side=np.sin(t)
    v=np.stack((x[:,None]+np.cos(t)*r,np.broadcast_to(y[:,None],t.shape),z[:,None]+side*r),-1)
    if hero:
        # Fit the widest chord in each published plane. Preserve the
        # cross-section's centre and the variation between the buttresses.
        dims=HERO['published']
        for height,key in [(0.,'maximumDiameterAtBase'),(18.3,'diameter18_3'),(54.9,'diameter54_9')]:
            i=np.argmin(abs(y-height))
            assert abs(y[i]-height)<.01
            c=np.array([x[i],height,z[i]])
            q=v[i]-c
            v[i]=c+q*(dims[key]/np.max(np.linalg.norm(q[:,None,:]-q[None,:,:],axis=-1)))
    normal=unit(np.cross(np.gradient(v,axis=0),np.gradient(v,axis=1)))
    normal[:,0]=normal[:,-1]=unit(normal[:,0]+normal[:,-1])
    color=rgb(shape)*(.804+.27*vein+.094*fan-.24*fissure)[...,None]
    color*=.61+.39*smooth(-1.,4.2,y)[:,None,None]
    if hero:
        scar=smooth(.38,.09,np.abs(np.cos(t)-.3))*smooth(12.,2.,y[:,None])*smooth(.14,.75,side)
        color*=1.-.68*scar[...,None]
    uv=np.stack(np.broadcast_arrays(theta*(3.1 if hero else 1.52),y[:,None]),axis=-1)
    return grid(v,color,BARK,uv,normal)

def radial(angle):return np.array([np.cos(angle),0.,np.sin(angle)])

def crown_groups():
    # Merge adjacent occupied 2 m cells. The strongest cluster fixes
    # the first crown position. Neighbours add mass without making a
    # second tree full of overlapping crowns over the same branch.
    e,n,h,count=np.array(HERO['crown'],float).T
    cloud=np.c_[e,h,-n]
    tree=cKDTree(cloud)
    spent=np.zeros(len(h),bool)
    masses=[]
    for i in np.argsort(-count,kind='stable'):
        if spent[i]:continue
        group=np.array(tree.query_ball_point(cloud[i],3.56))
        group=group[~spent[group]]
        spent[group]=True
        center=np.average(cloud[group],weights=count[group],axis=0)
        radius=float(np.clip(.434+.095*np.sqrt(count[group].sum()),1.16,3.51))
        masses.append((center,radius,count[group].sum()))
    return masses

def sherman(tier):
    sx,sy=HERO['origin']
    x,z=np.array(HERO['axisReference'])-[sx,sy]
    rings=[(-6,-.25,.0,5.3),(-1.2,-.29,0.,5.18),(0,-.31,0.,5.08)]
    rings.extend((h,dx+x,-dz-z,r) for h,dx,dz,r,*_ in HERO['sections'])
    rings.extend([(31.,.05,.3,2.51),(39.6,.47,.58,2.38),(46.8,.51,.45,2.28),
                  (54.9,.29,.36,HERO['published']['diameter54_9']*.5),(63,.15,.35,1.96),
                  (71,-.071,.7,1.45),(78.8,.38,.8,1.06),(80.3,.37,.91,.088)])
    tree=[bole(rings,183,(116,52,16)[tier],'a76037',True)]
    rng=np.random.default_rng(7446)
    spray_rng=np.random.default_rng(766)
    # The position of the limb junction is designed from the heights
    # of groups in the scan. Each branch aims up at its own measured mass.
    for i,(tip,r,count) in enumerate(crown_groups()):
        h=tip[1];reach=np.linalg.norm(tip[::2])
        branch=np.array([.25,max(HERO['published']['firstLargeBranch'],h-2.4-reach*.632),.36])
        knee=branch+(tip-branch)*[.84,.263,.84]+radial(i)*.72
        size=np.array([r*2.6,r*2.74,r*2.3])
        shade=rng.uniform(.79,1.12)*np.array([1.038,1.,.946])*(.714+.357*smooth(41.,72.,h))
        if tier==2 and count<50:continue
        if reach>2.75 and tier<2:
            tree.append(twig(branch,knee,.28+r*.348,.834,'91512b',7))
            tree.append(twig(knee,tip,.21+r*.263,.178,'814420',6))
        # Vertical sprays along each upturned lateral.
        poly=roundel(1.,1.,(11,7,5)[tier],i+541,int(tier>0))
        tree.append(transform(poly,place(tip,size,float(i),shade)))
        if tier==0:
            n=max(6,int(3*r))
            pos=spray_rng.normal(size=(n,3))
            buds=tip+unit(pos)*size*.417
            tree.append(spray(buds,r*.67+.51,spray_rng,0,shade))
    tree.append(transform(roundel(6.,8.,11,91,0),place([.39,79.15,.86],1.,0.,[1.2,1.17,1.])))
    v,ix=join(tree)
    # Fit the highest visible needles, including tips snapped off in the
    # scan. Do not stretch the whole stem to reach the published height.
    v[:,1]=np.minimum(v[:,1],HERO['observedTop'])
    return v,ix

def elder(tier,seed):
    """Mature broad crowns. Heights and trunk diameters are scaled separately."""
    rng=np.random.default_rng(seed)
    sprig=np.random.default_rng(seed+13)
    drift=radial(seed)*1.09
    form=[(-5.,2.18),(.14,2.03),(1.4,1.72),(3.47,1.54),(8.2,1.33),(17,1.20),
          (31.,1.01),(44.,.85),(52.,.592),(57.4,.25),(59.,.044)]
    if tier>1:form=[form[i] for i in (0,2,6,8,10)]
    rings=[]
    for y,rad in form:
        x,_,z=drift*(y/60.)**2
        rings.append((y,x,z,rad))
    wood='ac582e' if seed%2 else '9f522a'
    pieces=[bole(rings,seed,[35,18,7,5][tier],wood,False)]
    parts=17
    for j in range(parts):
        a=j*2.399+seed+rng.uniform(-.3,.3)
        h=j/(parts-1)
        start=(19 if seed%2 else 23)+h*(36 if seed%2 else 32)
        d=radial(a)
        length=(7.18-3.28*h)*rng.uniform(.64,1.18)
        up=rng.uniform(3.5,7.92)*(1.-.46*h)
        joint=UP*start+drift*(start/60.)**2
        elbow=joint+length*.82*d+UP*(up*.19)
        end=joint+d*length+UP*up
        shade=rng.uniform(.7,1.04)*np.array([1.041,.983,.948])*(.862+.24*h)
        globe=[length*.914+1.83,up*1.084+2.1,3.65]
        if tier<2:
            pieces.append(twig(joint,elbow,.8-.37*h,.783,'995227',5))
            pieces.append(twig(elbow,end,.445-.226*h,.27,'8e502c',5))
            pieces.append(transform(roundel(1,1,(7,5)[tier],j+seed,1),place(end,globe,a,shade)))
            if tier==0:
                v=radial(a+.5*PI)
                ends=end+.415*(sprig.uniform(-1,1,size=(11,3))*globe)
                for tip in [-1,1]:
                    q=.38*elbow+.62*end+v*tip*2.56
                    pieces.append(twig(elbow,q,.187,.29,'8b4d28',4))
                    pieces.append(transform(roundel(3.85,3.71,5,seed+j+tip,1),place(q,1.,a,shade*.91)))
                pieces.append(spray(ends,1.85,sprig,0,shade))
    # Keep a common silhouette, with deeply indented feathery edges.
    rings=10 if tier<3 else 5
    n=(15,11,8,5)[tier]
    heights=np.linspace(22 if seed%2 else 27,60,rings)
    angle=np.linspace(0,PI*2,n+1)[None,:]+heights[:,None]*.147
    radius=(5.75+.72*np.sin(heights*.588))*smooth(60,52,heights)
    teeth=1.+.295*np.cos(angle*3+seed)+.18*np.sin(angle*5+heights[:,None]*.32)
    r=(radius[:,None]+.095)*teeth*(1.14 if tier>1 else .83)
    v=np.stack((np.cos(angle)*r,heights[:,None]+np.cos(angle*4)*1.03,np.sin(angle)*r),axis=-1)
    v+=drift*np.square(heights[:,None,None]/60.)
    t,ix=grid(v,'ffffff',0)
    t[:,3:6]=unit(-t[:,3:6]+[0.,.615,0.])
    t[:,6:9]*=.584+.315*smooth(22.,56.,t[:,1:2])+.15*t[:,4:5]
    pieces.append((t,ix))
    return join(pieces)

def stands(g):
    from flora import scales
    g.models['general-sherman']=scales(sherman,(0,147,446,3490))
    g.spacing['general-sherman']=72
    for k,seed in [('red',1871),('gold',264)]:
        g.models['tree-'+k]=scales(lambda i:elder(i,seed),(0,72,181,531,2800))
        g.spacing['tree-'+k]=44

def general(g,p):
    c=xy('seq',HERO['origin'])
    ground=p.field(c[0],c[1])
    pt=np.array([c[0],ground-.079,c[1]])
    g.group('general-sherman',place(pt,1.,0.,'497342',.35))
    g.solid(pt,4.79,5.42,base=-2.)
    g.solid(pt,3.15,33.6,base=1.24)
    g.solid(pt,2.31,70.,base=16.)
    g.pads.append((pt[0],pt[2],9.19))
    # Low wooden rail enclosing the grove, with a short lookout aligned
    # with the ring at the south side. Leave the mapped wheel path free.
    rail=p.area.by['returnGiant']
    s=np.linspace(49.,106.,39)
    q=rail.pos(s,0)
    sign=np.sign(np.mean(np.sum((rail.pos(s,1.)-q)[:,::2]*(c-q[:,::2]),axis=1)))
    path=rail.pos(s,sign*(rail.half+.56))
    d=p.area.gap(path[:,::2])
    good=d>.31
    hit=good[1:]&good[:-1]
    lows=path[good]-[0,.51,0]
    tops=path[good]+[0,1.15,0]
    g.beam(lows,tops,.151,'8d6240',kind=8,end=330)
    g.solid(path[good],.141,1.14)
    for h in [.626,1.034]:
        off=np.array([0.,h,0.])
        g.beam(path[1:][hit]+off,path[:-1][hit]+off,.125,'ad8053',.132,8,end=364)
    return c

def candidates():
    all_stems=[]
    for rec in read('data/groves.json')['areas'].values():
        stems=np.array(rec['stems'])
        off=np.array(rec['origin'])
        pts=xy('seq',stems[:,:2]+off)
        all_stems.append(np.c_[pts,stems[:,2:4],stems[:,7:]])
    return np.vstack(all_stems)

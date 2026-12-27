"""Life returning to cold lava. Short ʻōhiʻa, tall bunchgrass and steam cracks."""
import numpy as np
from scipy.spatial import cKDTree

from geometry import grid,place,join,transform,lump,rgb
from forest import twig,spray,tint
from places import pad,UP
from routes import rail

BLADE=['a69c58','ae914f','ac8c44','c8b272','918844','958042','a68e40']


def shelf(x,z):
    """Dry bands on the upper pāhoehoe, shared by the grass and exposed slabs."""
    dist=np.hypot(x-3825,(z-3681)*1.27)
    seam=.48+.206*np.sin(.123*x-.072*z)+.201*np.cos(.131*x+.274*z)
    return seam*np.clip((158-dist)/79,0,1)


def high_grass(g,p,garden):
    """Broken low ground cover at Kealakomo, using the photo and
    colour survey to separate the grass pockets from exposed rock."""
    rng=np.random.default_rng(7255)
    origin=np.array([3825,3681])
    anchors=rng.uniform([-148,-27],[142,96],(2880,2))+origin
    spread=rng.uniform(.26,1.11,(len(anchors),1))
    patch=anchors.repeat(9,axis=0)+rng.normal(0,1,(len(anchors)*9,2))*spread.repeat(9,axis=0)
    x,z=patch.T
    cover,_=garden.bio.at(patch)
    dist=np.hypot(x-origin[0],(z-origin[1])*1.27)
    seam=.38+.146*np.sin(.123*x-.072*z)+.174*np.cos(.131*x+.274*z)
    soil=np.clip((cover-.182)*1.95+.095,0,1)
    margin=np.clip((158-dist)/79,0,1)
    d,k=garden.lanes.query(patch)
    allow=(d>garden.width[k]+1.09)&(z>3650)
    show=allow&(rng.random(len(x))<seam*soil*margin*1.43)
    # Small shrubs with arching grass, then bare dark lava below them.
    low=show&(rng.random(len(x))<.122)
    leaf=['504833','5c5737','564a36','5f5233','635f35','575133']
    garden.sprinkle('brush',patch[low],rng.uniform(.44,1.36,sum(low)),leaf,-.063,end=281)
    tall=show&~low
    garden.sprinkle('bentGrass',patch[tall],rng.uniform(.56,1.38,sum(tall)),BLADE+leaf,-.09,end=164)
    # Tufts bow in a common direction across the shelf. Cut the field with
    # the same pavement mask as the anchored shrubs and basalt blocks.
    bands=allow & (rng.random(len(patch))<shelf(x,z)*soil*1.68)
    seed=patch[bands]
    sweep=np.repeat(seed,5,axis=0)+rng.normal(0,.52,(len(seed)*5,2))
    dist,road=garden.lanes.query(sweep)
    a,b=sweep[dist>garden.width[road]+.89].T
    length=rng.uniform(.49,1.08,len(a))
    reach=length*rng.uniform(1.14,1.79,len(a))
    palette=['927746','826d44','7b6c35','8b7450','786d41','645934','62572e']
    stems=place(np.c_[a,p.field(a,b)-.079,b],np.c_[reach,length,reach],
                rng.uniform(.09,.79,len(a)),tint(palette,rng.random(len(a)),rng.uniform(.76,1.27,len(a))),
                rng.random(len(a)))
    g.group('bentGrass',stems)
    # Rough, dark blocks stand above the glassier low lobes on the slope.
    out=allow&(rng.random(len(x))<.064*margin*soil)
    pts=patch[out]
    h=p.field(*pts.T)
    w=rng.uniform(.46,1.47,len(pts))
    y=w*rng.uniform(.48,1.04,len(pts))
    at=np.c_[pts[:,0],h-.116*y,pts[:,1]]
    g.group('rock',place(at,np.c_[1.19*w,y,w],rng.random(len(w))*6.28,
             tint(['353033','343133','37363c','494442','353438'],rng.random(len(w)),rng.uniform(.7,1.12,len(w))),
             rng.random(len(w))),end=324)
    solid=y>1.19
    if solid.any():g.solid(at[solid],.425*w[solid],.43*y[solid])


def fumaroles(g,p):
    """Vents and the low rail. Plumes in IslandTime.h share these locations."""
    rng=np.random.default_rng(993)
    by=p.area.by
    steam=by['steam']
    vent=by['vent']
    for a,b in ((61,89),(103,150)):
        rail(g,steam,a,b,steam.half+1.24,'776044',height=.879)
    for a,b,side in ((45,122,1),(85,156,-1)):
        rail(g,vent,a,b,side*(vent.half+.84),'805c3b',height=.89)
    rail(g,by['craterTrail'],2665,2789,2.63,'806542',height=.86)
    # Protect the clear, nearly due-north run along the cinder walk from
    # fast-growing ferns. Keep both return routes to the junction open.
    cinder=by['cinder']
    start=cinder.pos(10)
    angle=cinder.bearing(11)
    for d in (14,22,30,38,46):
        g.pads.append((start[0]+np.sin(angle)*d,start[2]-np.cos(angle)*d,4.36))

    for x,z,angle in [(-7096,-9113,.12),(-7156,-9131,.42),
                                     (-7024,-8989,1.48),(-7057,-9018,1.331)]:
        f=pad(g,p,x,z,angle)
        g.pads.append((x,z,4.2))
        # Open crack with darker fractured margins and a broken stone lip.
        a=np.linspace(-4.72,4.74,59)
        b=.34*np.sin(a*1.55)+rng.normal(0,.105,len(a))
        w=.083+.61*np.maximum(0,1-(a/4.8)**2)*rng.uniform(.62,1.14,len(a))
        q=np.linspace(-1,1,9)
        shape=f.p(a[:,None],0,b[:,None]+q*w[:,None])
        y=p.field(shape[:,:,0],shape[:,:,2])
        shape[:,:,1]=y+.109+.13*q*q
        c=rgb('231f24')*(.42+1.1*np.abs(q[:,None]))
        g.static(grid(shape,c,18),end=282)
        for s in (-1,1):
            base=f.p(a,0,b+s*(w+.28))
            base[:,1]=p.field(base[:,0],base[:,2])+.119
            d=rng.uniform(.33,.82,len(a))
            shades=tint(['504544','4c4343','6a6252','4f4241'],rng.random(len(d)),rng.uniform(.68,1.13,len(d)))
            g.group('rock',place(base,np.c_[d,d*.856,d*1.34],rng.random(len(d)),shades),end=336)
            g.solid(base[::3],.29,.56)
        g.solid(shape[::3,4],.329,.61)
    # Preserve an irregular grass edge across the path, so the white steam
    # drifts against dark gold even from the lower walking camera.
    v=rng.uniform([-7202,-9141],[-6991,-8949],(21886,2))
    width=np.concatenate([r.width for r in p.area.roads])
    d,i=cKDTree(p.paths).query(v)
    x,z=v.T
    mask=(d>width[i]+.72)&(d<width[i]+28.41)
    mask&=rng.random(len(x))<.57+.32*np.cos(.42*x+.11*z)+.24*np.sin(.81*z)
    for x0,z0,r in g.pads:
        if -7300<x0<-6900:mask&=((x-x0)**2+(z-z0)**2>(r*.86)**2)
    x,z=v[mask].T
    n=len(x)
    scale=rng.uniform(.95,2.06,n)
    g.group('tuft',place(np.c_[x,p.field(x,z)-.081,z],np.c_[scale,scale*1.31,scale],
                       rng.uniform(0.,6.28,n),tint(BLADE,rng.random(n),rng.uniform(.7,1.12,n))))


def ahu(g,p):
    """Stone markers along the lake traverse. Irregular stations and
    interlocking courses, always beyond the full two-way tread. The park
    guide and ground reference establish the type, not individual locations.
    """
    rng=np.random.default_rng(8094)
    r=p.area.by['iki']
    colors=['464247','464145','564e4b','39343a','615253','575058']
    for j,d in enumerate(np.arange(412,1665,51.4)):
        at=r.pos(d+rng.uniform(-8.,8.),(1 if j%2 else -1)*(r.half+rng.uniform(1.42,2.48)))
        at[1]=p.field(at[:1],at[2:])[0]
        height=rng.uniform(1.19,1.64)
        stones=[]
        for level,n in enumerate([8,7,6,5,4,3,1]):
            phase=rng.uniform(0,2)
            a=np.arange(n)*(np.pi*2/n)+phase
            radius=[.437,.383,.327,.278,.221,.134,0.][level]
            mid=[.023,.179,.332,.483,.617,.753,.868][level]*height
            pts=at+np.c_[np.cos(a)*radius,mid+rng.uniform(-.024,.024,n),np.sin(a)*radius]
            scale=.449-.031*level
            size=np.c_[scale*rng.uniform(1.01,1.28,n),height*rng.uniform(.203,.261,n),scale*rng.uniform(.93,1.14,n)]
            stones.append(place(pts,size,a+rng.uniform(-.74,.74,n),tint(colors,rng.random(n),rng.uniform(.88,1.04,n))))
        g.group('rock',np.vstack(stones),end=397)
        g.solid(at,.535,height*.89)
        g.pads.append((at[0],at[2],1.3))


def sapling():
    # Basal branches and red flower clusters, with a compact shape for
    # shrubs sheltered in the cracks on the Kīlauea Iki traverse.
    rng=np.random.default_rng(247)
    parts=[];small=[]
    for j in range(12):
        a=j*2.4
        side=np.array([np.cos(a),0,np.sin(a)])
        at=UP*(.54+.091*j)+side*(1-j*.062)*rng.uniform(.19,.64)
        stem=twig(UP*-.16,at,.054,.34,'6c5040',5)
        color=np.array([.89,.93,.79])*rng.uniform(.77,1.14)
        sz=rng.uniform(.38,.69)
        branch=transform(lump(6,0,117+j,.27),place(at,[sz,sz*.94,sz],a,color))
        parts.extend([stem,branch])
        if j%2:
            small.append(stem)
            small.append(transform(lump(4,0,117+j,.26),place(at,[sz*1.48,sz,sz*1.48],a,color)))
        tips=at+rng.uniform(-.64,.64,(12,3))*sz
        parts.append(spray(tips,rng.uniform(.091,.189,12),rng))
        for k in range(2):
            p=at+side*(.327*sz)+UP*.41*sz+.079*k*side
            pom=transform(lump(4,29,208+j*2+k,.46),place(p,[.105,.148,.112],a,'e22d16' if k else 'fc6228'))
            parts.append(pom)
            if k==1:small.append(pom)
    return [(join(parts),0,43),(join(small),43,149)]


def pioneers(g,p,garden):
    rng=np.random.default_rng(1643)
    g.models['treeSprout']=sapling()
    anchors=rng.uniform([-5672,-7371],[-4460,-6761],(1157,2))
    x,z=anchors.T
    floor=p.field(x,z)
    ok=(floor>423)&(floor<436)
    ok&=rng.random(len(z))<.237+.177*np.sin(.034*z-.049*x)
    a=anchors[ok]
    pts=np.vstack((a,a+rng.normal(0,1.74,a.shape),a+rng.normal(0,4.7,a.shape)))
    d,i=garden.lanes.query(pts)
    pts=pts[(d>garden.width[i]+1.85)]
    x,z=pts.T
    y=p.field(x,z)
    n=len(y)
    d=rng.uniform(.33,1.31,n)**1.64
    shades=tint(['839140','617539','758534','658546','435c34'],rng.random(n),rng.uniform(.85,1.21,n))
    g.group('treeSprout',place(np.c_[x,y-.067,z],np.c_[d,d*rng.uniform(.71,1.05,n),d],
                       rng.random(n)*6.28,shades,rng.random(n)))
    pts=pts[rng.integers(0,n,n*5)]+rng.normal(0,.89,(n*5,2))
    d,i=garden.lanes.query(pts)
    x,z=pts[(d>garden.width[i]+.51)].T
    s=rng.uniform(.31,1.27,len(x))
    g.group('tuft',place(np.c_[x,p.field(x,z)-.041,z],np.c_[s,s,s],rng.random(len(s))*6.28,
                    tint(BLADE,rng.random(len(s)),rng.uniform(.74,1.09,len(s)))))

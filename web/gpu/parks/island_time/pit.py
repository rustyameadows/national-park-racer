"""Puhimau wall and rim. Scale from the 2019 ground returns, surface
character from the July 2024 USGS view. Individual ledges are interpreted.
"""
import numpy as np
from forest import UP, twig, spray, tint
from geometry import place, join, grid, transform, lump
from survey import smooth

CENTER=np.array([-5187.,-4874.])
OLIVE=['72854c','547735','98a950','597d3e','7e8e48','6c993c','47702f']
STRAW=['6d5e38','837843','7c5430','927438','868939','7f8f42']
STONE=['413e3b','514d4a','383437','5b5555','3d3434','564949']


def grade(p,pts):
    x,z=pts.T
    return np.hypot(p.field(x+.6,z)-p.field(x-.6,z),p.field(x,z+.6)-p.field(x,z-.6))/1.2


def shelf(p,rays,altitude):
    """Intersect radial rays with a cut through the *contact* field.
    Work at fixed height, even where the wall is almost vertical.
    """
    lo=np.full_like(altitude,7.)
    hi=np.full_like(altitude,158.)
    for _ in range(13):
        r=(lo+hi)*.5
        x,z=(CENTER+r[...,None]*rays).T
        ground=p.field(x,z).T
        below=ground<altitude
        lo=np.where(below,r,lo)
        hi=np.where(below,hi,r)
    return (lo+hi)*.5


def fracture(g,p,rng):
    """Short fault blocks rooted in the observed face. Resolve the back
    edge against the surface at every height, including the two ends."""
    count=195
    def scale(lo,hi):return rng.uniform(lo,hi,(count,1,1))
    az=scale(0,2*np.pi)
    floor=scale(388,458)
    height=scale(1.65,9.7)
    arc=scale(.036,.137)
    v,u=np.mgrid[-1:1:11j,-1:1:16j]
    d=scale(-.5,.5)
    angle=az+arc*(u+d*v)
    y=floor+height*v+u*scale(-2.2,2.2)+rng.uniform(-.23,.23,angle.shape)
    rays=np.stack((np.cos(angle),np.sin(angle)),axis=-1)
    r=shelf(p,rays,y)
    # Hide the edges in the parent shape. Vary the strike, plane,
    # crumbling margin and exposure individually, never ring the pit.
    distance=np.hypot(u,v)+.083*np.sin(5*u-3*v+az*2)+.097*np.cos(11*v+az)
    chip=rng.uniform(-.29,.33,angle.shape)
    protrude=scale(.26,1.56)*(1.-.36*v+u*scale(-.28,.35))
    offset=protrude+chip-smooth(.29,.83,distance)*3.63
    xz=CENTER+(r-offset)[:,:,:,None]*rays
    xyz=np.stack((xz[:,:,:,0],y,xz[:,:,:,1]),axis=-1)
    colors=scale(.73,1.08)[:,:,:,None]*np.array([.296,.289,.283])
    for j in range(count):
        if r[j].min()<35. or r[j].max()>152.:continue
        if np.max(abs(np.diff(r[j],axis=1)))>6:continue
        g.static(grid(xyz[j],colors[j],34),end=970)


def brush():
    rng=np.random.default_rng(873)
    near=[]
    middle=[]
    for i in range(11):
        a=i*2.39
        v=.51-.037*i
        end=np.array([np.cos(a)*v,.41+i*.052+(.12*np.cos(2*a)),np.sin(a)*v])
        leaf=twig(-UP*.114,end,.033,.43,'665344',4)
        near.append(leaf)
        shell=transform(lump(6,0,75+i,.247),place(end,[.514,.42,.501],a,[.86,.91,.86]))
        near.append(shell)
        for j in range(2):
            pos=end+rng.uniform(-.163,.163,(7,3))
            near.append(spray(pos,rng.uniform(.116,.249,len(pos)),rng))
        if i%2==0:
            middle.append(leaf)
            middle.append(transform(lump(5,0,75+i,.219),place(end,[.697,.647,.719],a)))
    return [(join(near),0,53),(join(middle),53,416)]


def bent_grass():
    """Tufts swept back from the rim. Keep each arch on the same root."""
    from canopy import bearing
    rng=np.random.default_rng(3388)
    pieces=[]
    for j in range(37):
        radial=bearing(2.399*j)
        across=np.cross(UP,radial)
        base=radial*rng.uniform(.07,.37)-UP*.162
        reach=radial*rng.uniform(.13,.46)+np.array([.322,0.,.021])
        high=rng.uniform(.37,.94)
        width=across*rng.uniform(.012,.027)
        point=base+.33*reach+UP*high*.84
        bend=base+.67*reach+UP*high
        end=base+reach+UP*high*rng.uniform(.48,1.24)
        blade=np.stack([[base-width,base+width],[point-width,point+width],
                        [bend-width*.67,bend+width*.67],[end,end+.054*width]])
        tone=rng.uniform(.74,1.21)
        pieces.append(grid(blade,np.array([[[.36,.43,.28]],[[.81,.91,.79]],
                            [[1.,.98,.91]],[[1.,1.,.91]]])*tone,19))
    return [(join(pieces),0,62),(join(pieces[::3]),62,162)]


def meadow(g,p,garden,rays,edge):
    # Soft fringe on the lookout side of the pit. Sample the actual
    # brink. It moves up to 26 m across the view, even on this one side.
    rng=np.random.default_rng(11236)
    g.models['bentGrass']=bent_grass()
    indices=np.flatnonzero(rays[:,1]>.737)
    k=rng.choice(indices,9340)
    depth=rng.uniform(.82,17,len(k))
    pts=CENTER+rays[k]*(edge[k]+depth)[:,None]
    x,z=pts.T
    bed=p.field(x,z)
    band=.57+.27*np.cos(x*.873-z*.285)+.16*np.sin(1.77*x+.635*z)
    cover=np.clip(band+.23*smooth(11,3,depth),0,1)
    lanes,i=garden.lanes.query(pts)
    mask=(lanes>garden.width[i]+1.14)&(bed>458)&(grade(p,pts)<.75)
    mask&=rng.random(len(x))<cover
    scale=rng.uniform(.57,1.22,len(k))
    tints=tint(['aa9f54','869442','779242','858f50','c2ae78','9c823e','b49656'],
               rng.random(len(k)),rng.uniform(.72,1.06,len(k)))
    sizes=np.c_[scale,scale*rng.uniform(.69,1.05,len(k)),scale]
    grass=place(np.c_[x,bed-.041,z],sizes,rng.uniform(-1.17,.41,len(k)),tints,rng.random(len(k)))
    g.group('bentGrass',grass[mask])


def windwood():
    """A low, open canopy of forked stems along the exposed pit rim."""
    from canopy import bearing
    rng=np.random.default_rng(37309)
    mid=[]
    fine=[]
    far=[]
    for i in range(7):
        phase=i*2.399
        start=bearing(phase)*.14-UP*.62
        knee=bearing(phase+.31)*.48+UP*(1.21+.08*i)
        head=bearing(phase)*(1.38-.095*i)+UP*(2.17+.279*i)
        head[0]+=.524
        fork=knee+(head-knee)*.522
        wood='929389' if i%3 else 'aca195'
        mid.extend([twig(start,knee,.124,.63,wood,4),twig(knee,head,.082,.38,wood,4)])
        if i%2==0:far.append(twig(start,head,.176,.32,wood,3))
        for j in range(3):
            end=head+.67*bearing(phase+2.27*j)+UP*rng.uniform(-.281,.421)
            branch=twig(fork,end,.065,.24,wood,4)
            mid.append(branch)
            fine.append(twig(fork+.67*(end-fork),end+.25*bearing(phase+j)+UP*.39,.043,.23,wood,4))
            if i==1 or (j==1 and i%2):continue
            tone=.72+.32*rng.random()
            hue=np.array([tone,tone,.92*tone])
            cloud=lump(5,0,20+3*i+j,.385)
            mid.append(transform(cloud,place(end,[1.41,.91,1.27],phase,hue)))
            if j==0:far.append(transform(cloud,place(head,[2.5,1.31,2.22],phase,hue)))
            pos=end+rng.uniform(-.61,.61,(10,3))*[1.,.671,1.]
            fine.append(spray(pos,rng.uniform(.21,.49,len(pos)),rng,color=hue))
    return [(join(mid+fine),0,101),(join(mid),101,339),(join(far),339,782)]


def rim(g,p,garden,rays,edge):
    """Use the July plate for shape and density. Preserve the clear
    ledge in front of the camera and the grassy opening across the pit."""
    rng=np.random.default_rng(74881)
    g.models['windwood']=windwood()
    k=rng.integers(0,len(rays),5719)
    depth=rng.uniform(6,123,len(k))
    pts=CENTER+rays[k]*(edge[k]+depth)[:,None]
    x,z=pts.T
    light=.47+.21*np.sin(x*.071+z*.163)+.27*np.cos(x*.187-z*.119)
    h=p.field(x,z)
    lanes,i=garden.lanes.query(pts)
    hold=(lanes>garden.width[i]+5.2)&(h>458)&(grade(p,pts)<.77)
    hold&=rng.uniform(0,1,len(k))<light
    hold&=garden.sight(pts,.58)
    scale=rng.uniform(.53,1.47,len(k))*(.487+.77*smooth(3,36,depth))
    shade=tint(['676e54','676c52','62774c','658147','556a48','848256','72885a'],
               rng.uniform(0,1,len(k)),rng.uniform(.73,1.12,len(k)))
    sizes=np.c_[scale,scale*rng.uniform(.69,1.11,len(k)),scale]
    stems=place(np.c_[x,h-.16,z],sizes,rng.uniform(-1.13,.54,len(k)),shade,rng.random(len(k)))
    g.group('windwood',stems[hold])


def landscape(g,p,garden):
    rng=np.random.default_rng(7816)
    fracture(g,p,rng)
    g.models['brush']=brush()
    # Irregular dark lava blocks break the surveyed brink, then yield
    # to orange bunchgrass and bushes on the upper bench.
    angle=np.arange(1570)*2*np.pi/1570
    rays=np.c_[np.cos(angle),np.sin(angle)]
    edge=shelf(p,rays,np.full(len(angle),461.7))
    rim(g,p,garden,rays,edge)
    meadow(g,p,garden,rays,edge)

    def scatter(count,delta):
        k=rng.integers(0,len(angle),count)
        pts=CENTER+rays[k]*(edge[k]+rng.uniform(*delta,count))[:,None]
        d,i=garden.lanes.query(pts)
        near=d-garden.width[i]
        h=p.field(*pts.T)
        return pts,h,near

    pts,h,clear=scatter(4290,(-1.79,5.83))
    n=len(pts)
    alluvium=rng.uniform(.35,1.66,n)**1.84
    v=alluvium*rng.uniform(.21,.62,n)
    m=(clear>alluvium+.91)&(h>457)&(grade(p,pts)<.62)
    # Flat blocks need soil under their outer edge too. A near-vertical
    # bend can start half a metre from an otherwise level centre.
    for a in np.arange(8)*(.25*np.pi):
        edgepoint=pts+np.array([np.cos(a),np.sin(a)])*(alluvium*.546)[:,None]
        m&=p.field(*edgepoint.T)>h-v*.414-.132
    at=np.c_[pts[:,0],h-.273*v,pts[:,1]]
    pose=place(at,np.c_[alluvium*1.28,v,alluvium],rng.random(n)*6.28,
               tint(STONE,rng.random(n),rng.uniform(.68,1.03,n)),rng.random(n))
    g.group('rock',pose[m],end=685)
    hit=m&(v>1.41)
    g.solid(at[hit],alluvium[hit]*.34,v[hit]*.39)

    pts,h,clear=scatter(3124,(-.44,34.4))
    x,z=pts.T
    wet=.37+.18*np.cos(x*.217+z*.106)+.131*np.sin(x*.416-z*.198)
    mask=(h>458)&(grade(p,pts)<.92)&(clear>3)&(rng.random(len(h))<wet)
    scale=rng.uniform(.71,2.91,len(h))
    scale[z>-4810]*=.52
    m=mask&(scale>1.91)&(z<-4910)&(clear>11)
    garden.sprinkle('treeLehua',pts[m],scale[m]*.276,OLIVE,-.185,radius=.31,height=3.7)
    m=mask&~m
    garden.sprinkle('brush',pts[m],scale[m],OLIVE,-.11,end=416)

    pts,h,clear=scatter(16511,(.29,19.7))
    x,z=pts.T
    band=.55+.17*np.sin(x*.79-z*1.821)+.19*np.sin(.693*x+.93*z)
    mask=(h>451)&(grade(p,pts)<.93)&(clear>.947)&(rng.random(len(h))<band)
    garden.sprinkle('tuft',pts[mask],rng.uniform(.37,1.17,sum(mask)),STRAW,-.023,end=201)

    # Green pockets on broken shelves. The sparseness on the central,
    # dark drop matters as much as the stronger growth near the lip.
    k=rng.integers(0,len(rays),982)
    y=rng.uniform(418,464,len(k))
    d=shelf(p,rays[k],y)
    pts=CENTER+rays[k]*d[:,None]
    scale=rng.uniform(.2,1.21,len(y))
    near,i=garden.lanes.query(pts)
    keep=(near>garden.width[i]+2.38)&(d>54)&(d<152)
    keep&=(np.sin(d*.287+pts[:,0]*.04+pts[:,1]*.087)>.021)
    keep&=(abs(p.field(*pts.T)-y)<.87)&(y>437)
    pts+=rays[k]*.212
    loc=np.c_[pts[:,0],y-.19,pts[:,1]]
    shrubs=place(loc,np.c_[scale*1.21,scale,scale],rng.random(len(y))*6.28,
                 tint(OLIVE,rng.random(len(y)),rng.uniform(.49,.83,len(y))),rng.random(len(y)))
    g.group('brush',shrubs[keep],end=416)

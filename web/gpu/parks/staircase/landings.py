"""Architecture and roadside furniture at the inhabited stops.

Approximate footprints read in the project's NAIP sheets. Buildings have
exteriors only. Colour, architecture, fence sections and furniture are
interpretations for this game. Local coordinates are metres.
"""
import numpy as np
from geometry import place,rgb
from places import cabin,gable,Frame,bench,windows
from country import unit

def site(g,p,x,z,a=0):
    y=p.field([x],[z])[0]
    return Frame(g,[x,y,z],a)

def rails(g,p):
    # Openings to the Navajo descent, Sunset Point and the rim access
    # paths. These follow the walking tread, not the straight chord.
    for key,start,end in [('rim',3554,3590),('rim',3622,3668),
                          ('rim',3732,3754),('bluff',29,47),('lookout',4,13)]:
        r=p.area.by[key]
        s=np.linspace(start,end,int((end-start)/2.52)+1)
        q=r.pos(s,r.half+.67)
        gaps=p.area.gap(q[:,[0,2]])
        soil=p.field(q[:,0],q[:,2])
        keep=(gaps>.439)&(np.abs(soil-q[:,1])<1.27)
        # Sand-coloured piers sit on the same terraced bed as the fence.
        leg=q.copy()
        leg[:,1]=np.minimum(soil,q[:,1])-.421
        g.beam(leg[keep],q[keep]+[0,1.03,0],.164,'60402a',end=510)
        g.solid(q[keep],.103,1.04,-.42)
        for height,depth,ink in [(1.02,.139,'a7693b'),(.317,.084,'784327'),(.66,.068,'5c351e')]:
            s=keep[1:]&keep[:-1]
            shift=np.array([0,height,0])
            g.beam(q[:-1][s]+shift,q[1:][s]+shift,.152,ink,depth=depth,end=492)
        for j in (0,len(q)-1):
            if not keep[j]:continue
            b=leg[j]
            h=q[j,1]-b[1]+1.06
            g.box(b+[0,.5*h,0],[.49,h,.48],'a27351',kind=5,end=545)
            g.box(q[j]+[0,1.14,0],[.614,.15,.585],'e6bc87',kind=5,end=547)
            g.solid(q[j],.289,1.22,-.63)
    for x,z,turn in [(-53.,-93.,.071),(-73.,-91.,-.18),(-122.,-93.,-.13)]:
        f=site(g,p,x,z,turn)
        if p.area.gap(np.array([[x,z]]))[0]>1.76:
            bench(f)
            g.pads.append((x,z,2.17))

def picnic(f):
    # Splayed steel legs. Wide planks overhang both bearers.
    for u in (-.738,.738):
        for side in [-1,1]:
            f.post((u,.685,.12*side),(u,-.245,.684*side),.082,'424d48',kind=9,end=158)
        f.box(u,.387,0,.094,.091,1.683,'524438',9,end=203)
        f.box(u,.694,0,.111,.086,.86,'584939',9,end=219)
        f.edge(u,0.,0.,.483,.83)
    for v,ink in enumerate(['a96342','c98a53','bd7043','b46737']):
        f.box(0,.75,(v-1.5)*.197,2.14,.079,.182,ink,end=214)
    for side in (-1,1):
        for v in (.627,.814):
            f.box(0,.457,v*side,2.14,.064,.173,'c18851',end=213)
    f.edge(0,0.,0.,.516,.81)

def campground(g,p):
    # Clearings on the Calf Creek loop. The two crossings, the river
    # and the walk to the falls pass between the tables.
    rng=np.random.default_rng(4205)
    r=p.area.by['calf']
    for station,sign in [(437,-1),(514,-1),(547,-1),(637,-1),(656,1),(694,1),(737,1)]:
        offsets=np.array([7.,6.,5.3,4.88,8.67,10.1,12.])
        q=r.pos(np.full(len(offsets),station),offsets*sign)
        x,z=q[:,0],q[:,2]
        ground=p.field(x,z)
        d=p.area.gap(q[:,[0,2]])
        amplitude=np.max(np.abs([p.field(x+a,z+b)-ground for a,b in [(-1,0),(1,0),(0,-1),(0,1)]]),axis=0)
        tree,width=p.riparian
        dist,i=tree.query(q[:,[0,2]])
        good=np.flatnonzero((amplitude<.236)&(d>2.1)&(dist>width[i]+2.1))
        if not len(good):continue
        i=good[0]
        f=site(g,p,x[i],z[i],r.bearing(station)+rng.uniform(-.812,.819))
        picnic(f)
        g.pads.append((x[i],z[i],2.96))
        if station in (437,637):
            f.box(.42,.844,.04,.817,.111,.425,'2a534f',9,end=167)
            f.box(.42,.931,.04,.863,.119,.474,'eeb442',9,end=167)
            f.box(.42,.892,.312,.26,.04,.076,'483432',9,end=88)

def house(g,p,x,z,w,d,turn,roof,wall='a05c39',stories=1,porch=1.39,rustic=False):
    f=site(g,p,x,z,turn)
    # The walk-in facade is the height reference. Survey the surrounding
    # corners too, so a foundation cannot end in midair on a side hill.
    q=f.p(np.array([-1,1,-1,1])*w*.5,0,np.array([-1,-1,1,1])*d*.5)
    grade=p.field(q[:,0],q[:,2])
    f.o[1]=max(f.o[1],grade.max()-.14)
    base=f.o[1]-grade.min()+1.56
    f.box(0,-.5*base,0,w+.26,base+.76,d+.39,'795747',5)
    cabin(f,w,d,stories,porch,country=rustic,chimney=rustic,roof=roof,wall=wall)
    return f

def portico(door,g,p):
    # The west gable faces the court. Trim its short end separately
    # from the long wall of the stock cabin and light the entry.
    from signs import label
    door.box(0.,1.56,.287,2.36,2.54,.167,'d79859')
    for sign in (-1,1):
        x=.529*sign
        door.box(x,1.63,.422,1.,2.33,.126,'28463e')
        door.box(x,1.968,.492,.794,1.201,.076,'e9a95c',15,end=296)
        door.box(x,1.968,.546,.046,1.22,.072,'704120')
        for v in (1.75,2.17):
            door.box(x,v,.54,.8,.044,.05,'833f24')
        door.box(sign*.19,1.4,.562,.087,.218,.081,'e7ad52',9,end=119)
        windows(door,sign*2.45,1.791,.33,1.55,1.582,True)
        for v in (1.36,2.4):
            door.box(3.81*sign,v,4.175,.573,.138,.57,'422f28',9,end=238)
        door.post((3.795*sign,2.33,3.89),(2.832*sign,3.,3.89),.228,'813c19')
        door.box(3.8*sign,2.05,4.19,.284,.482,.269,'fed47d',15,end=373)
        door.box(3.8*sign,1.79,4.19,.304,.049,.308,'6c4123',9,end=167)
        for height in (6.17,):
            door.post((sign*4.74,height,0.31),(0.,height+1.14,.31),.185,'5a2e15')
        windows(door,sign*1.18,5.77,.349,1.65,.657)
    door.box(0.,2.979,4.62,4.514,.632,.168,'b37637')
    door.box(0.,2.979,4.71,4.343,.51,.083,'21473e')
    label(door,'BRYCE CANYON LODGE',0.,2.986,4.766,.247,3.962,'ffdda0')
    # Seat-height ledges with a border of sage on the lower terrace.
    rng=np.random.default_rng(136)
    for sign in (-1,1):
        root=door.p(sign*5.88,0.,5.85)
        bed=site(g,p,root[0],root[2],door.yaw)
        bed.box(0.,-.17,0.,5.16,1.193,1.61,'895c46',5)
        bed.box(0.,.36,0.,5.,.18,1.37,'573428',5)
        for z in (-.76,.76):
            bed.box(0.,.435,z,5.25,.135,.19,'e8b987',5,end=199)
        x=np.linspace(-2.12,2.12,7)
        bed.edge(x,0,0,.668,.442)
        at=bed.p(x,.38,rng.uniform(-.14,.14,len(x)))
        g.group('sage',place(at,[.494,.57,.46],rng.random(len(x))*6.2,'869049'))
        g.pads.append((root[0],root[2],4.3))

def lodge(g,p):
    # South of Lodge Loop. Interlocking green gables followed by
    # the low string of cabins, as seen on bry-sunset and bry-inspiration.
    main=house(g,p,-161.5,-579,51.,12.36,1.79,'265045','763a22',2,2.7,True)
    for j in [-1,0,1]:
        q=main.p(j*19.87,0.,9.73)
        f=house(g,p,q[0],q[2],18.,10.,.218,'325e50','864727',1 if j else 2,0.,True)
        door=Frame(g,f.p(-8.83,.12,0),1.789)
        if j:
            windows(door,np.array([-2.64,-.85,.85,2.64]),1.722,.377,1.23,1.463)
            door.box(0.,2.59,.492,8.87,.128,.42,'4b3123')
            door.box(0.,3.31,.41,10.1,.201,.27,'5b301a')
        else:
            gable(door,8.6,9.,3.38,1.53,roof='25554d')
            for u in (-3.8,3.8):
                door.box(u,.14,3.9,1.41,2.1,1.34,'9b7355',5)
                door.box(u,1.97,3.9,.43,3.,.39,'6b371b')
                door.edge(u,0.,3.9,.61,3.56)
            door.box(0,2.98,4.38,8.7,.36,.31,'78422c')
            door.box(0,-.36,2.3,8.31,1.51,5.67,'ac8664',5)
            portico(door,g,p)
            for i in range(6):
                door.box(0,-.15-.095*i,5.24+.32*i,4.4,.981-.167*i,.353,'b99473',5)
    for x,z,turn in [(-174,-391,-1.94),(-155,-418,1.08),(-181,-420,-.64),
                     (-139,-459,-.26),(-126,-414,2.87),(-116,-438,-.51),
                     (-213,-406,-.45),(-261,-548,-.14),(-270,-593,.051)]:
        house(g,p,x,z,11.8,7.4,turn,'325848',rustic=True)
    house(g,p,-312.,-379.,41.3,14.6,-1.145,'756155','9e6e4c',2)
    house(g,p,-56.,-614.,36.7,16.,1.57,'84624d','875137',2)

def fence(g,p,ends,trees=False):
    blocks=[]
    def sample(pts):
        x,z=pts.T
        return np.c_[x,p.field(x,z),z]
    rng=np.random.default_rng(int(abs(ends[0][0])*317))
    for start,stop in zip(ends,ends[1:]):
        length=np.linalg.norm(np.subtract(stop,start))
        q=np.linspace(start,stop,1+round(length/3.75))
        pts=sample(q)
        gap=p.area.gap(q)
        flag=(gap>2.05)
        safe=flag[1:]&flag[:-1]
        top=pts+np.array([0,1.28,0])
        lower=pts-np.array([0,.536,0])
        g.beam(lower[flag],top[flag],.15,'70482d',end=421)
        g.solid(pts[flag],.101,1.19)
        for y in [.416,1.07]:
            a=pts[:-1][safe]+[0,y,.0]
            b=pts[1:][safe]+[0,y,.0]
            g.beam(a,b,.066,'9c6638',depth=.117,end=557)
        if trees:
            d=unit(np.subtract(stop,start))
            row=q[::2]+d[::-1]*[1.,-1.]*3.5
            row+=rng.uniform(-1.,1.,row.shape)
            row=sample(row[p.area.gap(row)>5.5])
            blocks.extend(row)
    if not blocks:return
    n=len(blocks)
    size=rng.uniform([.51,.68,.47],[.78,1.18,.87],(n,3))
    col=rgb('e9b34e')+rng.random((n,1))*(rgb('9fa549')-rgb('e9b34e'))
    g.group('tree-cotton',place(np.array(blocks)-[0,.192,0],size,rng.uniform(0,6.28,n),col,rng.random(n)))
    g.solid(blocks,.29,8.3)
    for x,_,z in blocks:g.pads.append((x,z,3.6))

def boulder_turn(g,p):
    # Building clusters either side of the junction, registered against
    # the bends and the pond on ctr-boulder. Two roofs on a larger wing.
    for x,z,width,depth,theta,roof in [
            (-17299,-3042,19.,11.,1.76,'884636'),(-17235,-3110,18.,11.,.39,'834831'),
            (-17196,-3084,19.,12.,.326,'955038'),(-17169,-3029,17.,14.,-.52,'90583e'),
            (-17126,-3004,13.,11.,.05,'b4482b'),(-17119,-3061,14.,8.7,-.236,'ba4732'),
            (-17114,-3079,9.,7.,1.43,'a55336'),(-17391,-2840,14.,8.7,1.52,'3e5b54'),
            (-17507,-3097,18.,9.8,1.68,'c8b79b'),(-17527,-3044,14.,8.,1.62,'a7573d')]:
        house(g,p,x,z,width,depth,theta,roof,wall='b8764f',porch=1.56)
    fence(g,p,[(-17370,-3286),(-17376,-3071),(-17380,-3000),(-17386,-2970),
               (-17403,-2954),(-17501,-2950),(-17616,-2950)],True)
    fence(g,p,[(-17328,-2907),(-17147,-2903),(-17015,-2900)])
    fence(g,p,[(-17436,-2907),(-17492,-2907),(-17630,-2907),(-17765,-2896)])
    # The byway continues beyond this visit. A row of reflectors and
    # checked rail ends frame the playable turning point at the farm.
    fence(g,p,[(-17323,-3088),(-17318,-3064),(-17318,-3004),(-17327,-2979)])
    fence(g,p,[(-17233,-3062),(-17198,-3053),(-17185,-3044)])
    fence(g,p,[(-17139,-2940),(-17138,-2983),(-17135,-3012)])
    for x in (-17344.5,-17333.5):
        f=site(g,p,x,-3128)
        f.box(0.,.27,0.,.281,2.08,.234,'5e391d',end=298)
        for y in (.68,1.07):
            f.box(0.,y,.113,.323,.238,.126,'fecc5f',15,end=318)
        f.edge(0,0,0,.176,1.31)
        g.pads.append((x,-3128,1.46))
    fence(g,p,[(-16943,-2934),(-16972,-3155),(-16967,-3264)],True)

def install(g,p):
    if p.area.zone=='bry':
        rails(g,p)
        lodge(g,p)
    else:
        campground(g,p)
        boulder_turn(g,p)

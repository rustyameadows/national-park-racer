"""Tread follows the same samples used for contact, map and ghosts."""
import numpy as np
from places import Frame
from roads import band
from earth import traverse
from signs import arch
from furniture import on_course, turn_board, closure, pennants, park_sign

ASPHALT={'approach':'706868','town':'776f69','kalani':'797571','garden':'797778','peninsula':'746e70','rim':'63636b','chain':'676568'}
TRACK={'falls':'b49471','gardenPath':'c4ac8e','red':'af9d80','iki':'9d948f','cinder':'afa395','craterTrail':'aa9380','rimPath':'ac9c8d'}
SIGNS={
 'AKAK':[('approach',191,-1,'ʻAKAKA FALLS','UPHILL'),
         ('approach',4860,1,'ʻAKAKA FALLS','STATE PARK'),
         ('falls',69,1,'KAHŪNĀ','LOOKOUT'),('falls',303,-1,'ʻAKAKA FALLS','KOLEKOLE STREAM')],
 'HILO':[('garden',82,1,'LILIʻUOKALANI','GARDENS'),('pier',59,1,'MOKUʻOLA','ISLAND WALK'),
         ('peninsula',119,-1,'BANYAN DRIVE','WAIĀKEA')],
 'HAVO':[('rimApron',16,-1,'UĒKAHUNA','CRATER RIM TRAIL'),('craterTrail',553,-1,'KĪLAUEA','OVERLOOK'),
         ('rim',648,1,'KĪLAUEA','OVERLOOK'),('rim',2736,1,'STEAM VENTS','WAHINEKAPU'),
         ('rim',6244,1,'KĪLAUEA IKI','OVERLOOK'),('rim',8619,1,'PUʻUPUAʻI','CINDER CONE'),
         ('devastation',98,-1,'DEVASTATION','TRAIL'),('chain',144,-1,'CHAIN OF CRATERS','ROAD'),
         ('chain',1487,-1,'PUHIMAU','CRATER'),('chain',5783,-1,'MAUNAULU','TURNOUT'),
         ('chain',15587,1,'KEALAKOMO','OVERLOOK'),('chain',18678,1,'HŌLEI PALI','DESCENT'),
         ('chain',29984,-1,'ROAD END','PACIFIC COAST')],
}


def rail(g,r,a,b,side,color='684736',wood=True,height=.92,solid=True):
    if b<=a:return
    spacing=2.46 if wood else 4.13
    d=np.linspace(a,b,max(2,round((b-a)/spacing)+1))
    q=r.pos(d,side)
    base=q-[0,.41,0]
    top=q+[0,height+.045,0]
    g.beam(base,top,.137 if wood else .101,color if wood else '586064',kind=8 if wood else 5,end=368)
    for y in ([height,.48*height] if wood else [height-.13]):
        band(g,r,a,b,[side-.055,side-.055,side+.055,side+.055],
             [y-.12,y+.038,y+.038,y-.12],color if wood else '949897',8 if wood else 5,1.56,limit=820)
    if solid:
        d=np.linspace(a,b,round((b-a)/.68)+1)
        g.solid(r.pos(d,side),.29,height)


def bridge(g,r,p,a,b,key):
    w=r.half
    if key=='footbridge':
        from moku import crossing
        crossing(g,r,p,a,b)
        return
    stone=key=='stone'
    shade={'stone':'726963','vermilion':'b33323','stream':'754330'}.get(key,'714534')
    band(g,r,a,b,[w,-w],[-.32,-.32],'75645a',5 if stone else 8,.74)
    for sign in (-1,1):
        side=w*sign
        band(g,r,a,b,[side,side],[.014,-.43],'83746a' if stone else '73402c',5 if stone else 8,.72)
        if key=='vermilion':
            rail(g,r,a,145,side,'71665c',True,.66)
            rail(g,r,145,163,side,'d23922',True,.95)
            rail(g,r,163,b,side,'71665c',True,.66)
            d=np.linspace(145,163,28)
            g.beam(r.pos(d,side,.06),r.pos(d,side,.94),.067,'a7281d',end=151)
            # The stone arch is built with the shelter in harbour.py.
        else:
            rail(g,r,a,b,side,shade,True,.94 if not stone else .56)
        if r.name=='Kealakomo deck':
            # The bluff falls several metres under the timber span.
            # Carry the bents to the last bay, each foot on local rock.
            stations=np.linspace(a+1.3,b-.37,5)
            feet=r.pos(stations,side*.817,-.33)
            floor=p.field(feet[:,0],feet[:,2])
            low=feet.copy()
            low[:,1]=np.minimum(floor-.64,feet[:,1]-.84)
            g.beam(feet,low,.287,'635342',kind=8,end=608)
            g.beam(feet[0],feet[-1],.271,'65442f',.42,8,end=608)
            brace=feet.copy()
            brace[:,1]-=np.maximum(.645,feet[:,1]-floor-.32)
            g.beam(brace[1:],feet[:-1],.153,'886043',end=412)
            g.beam(brace[:-1],feet[1:],.153,'76523c',end=412)
            if sign==1:
                across=r.pos(stations,-side*.817,-.33)
                acrossLow=across.copy()
                acrossLow[:,1]=p.field(across[:,0],across[:,2])+.12
                g.beam(across,feet,.325,'594636',end=572)
                g.beam(brace[-3:],across[-3:],.179,'795c41',end=489)
                g.beam(acrossLow[-3:],feet[-3:],.179,'705139',end=489)
            continue
        step=5
        for s in np.linspace(a,b,max(round((b-a)/step)+1,3))[1:-1]:
            if key=='vermilion' and abs(s-154)<8.31:continue
            q=r.pos(s,side*.84,-.27)
            h=p.field(q[:1],q[2:])[0]
            g.beam(q,[q[0],min(h-1,q[1]-.5),q[2]],.29,'655949' if key!='footbridge' else '847e76',kind=5,end=386)
    if key=='belvedere':
        f=Frame(g,r.pos(b),r.bearing(b))
        # The cap board closes the last supported post. Leave room for a
        # kart centred on the end of the lookout to turn away from the rail.
        f.box(0,-.17,-.44,2*w,.33,.92,'89593d')
        f.o=f.p(0,0,-.86)
        posts=np.linspace(-w,w,6)
        height=.72 if r.name=='Kahūnā lookout' else .87
        f.post((posts,-.24,0),(posts,height,0),.12)
        for y in (.48*height,height):
            f.box(0,y,0,w*2,.11,.145,'a36b44')
            for side in (-w,w):f.box(side,y,.44,.12,.114,.93,'795039')
        f.edge(np.linspace(-w,w,12),0,0,.27,height)
        if r.name=='Kealakomo deck':
            for y in (.18,.375,.618):
                f.box(0,y,0,w*2,.146,.115,'764832')
                for side in [-w,w]:
                    f.box(side,y,.44,.107,.135,.942,'754330')
                    band(g,r,a,b,[side-.05,side-.05,side+.05,side+.05],
                         [y-.064,y+.064,y+.064,y-.064],'754330',8,.94,limit=490)


def painted(g,r,a,b,w,offset,color,spacing):
    """One surface per reach. IslandTime.h filters paint in signed road metres.

    40 white margins, 41 double yellow, 42 town dashes, 43 coastal dashes.
    The fourth colour byte holds half-width in cm above 3 m. Keep global
    chainage in UV.y so the asphalt and dash pattern continue over joins.
    """
    from geometry import rgb
    cm=round(100*w)-300
    assert 0<=cm<=255 and abs(w-(300+cm)*.01)<1e-4
    tint=[*rgb(color),cm/255]
    style=41 if r.name in ('rim','chain','approach') else 42 if r.name in ('town','peninsula') else 40
    def section(start,end,material):
        if end>start:
            band(g,r,start,end,[-w,0,w],[offset]*3,tint,material,spacing)
    if r.name=='chain':
        # Open straights on the lower flows. Centre pairs for the blind
        # sections and returns. Clip the spans at any change of structure.
        for start,end in [(25271,25828),(26195,27104),(27862,28111),(28364,29642)]:
            if end<=a or start>=b:continue
            section(a,start,style)
            section(max(a,start),min(b,end),43)
            a=min(end,b)
    section(a,b,style)


def sidewalk(g,r,a,b,side,extent):
    w=r.half
    band(g,r,a,b,side*np.array([w-.04,w-.04,w+.15,w+.16,w+extent,w+extent]),
            [-.12,.115,.135,.117,.09,-.66],'bbae97',5,.96,limit=683)
    band(g,r,a,b,side*np.array([w-.045,w-.045,w+.146]),[.012,.138,.141],'ded8c8',5,.96,limit=327)


def paving(g,r,p):
    borders=np.r_[0,np.flatnonzero((np.diff(r.kind)!=0)|(np.diff(r.structure)!=0))+1,len(r.axis)-1]
    for lo,hi in zip(borders,borders[1:]):
        if hi<=lo:continue
        a,b=r.axis[lo],r.axis[hi]
        w=r.width[lo]; kind=r.kind[lo]
        mat={1:2,2:3,3:4,4:2}[kind]
        color=ASPHALT.get(r.name,'85807b') if mat==2 else TRACK.get(r.name,'b49471') if mat==3 else 'a66940'
        spacing=.53 if r.name in ('iki','islet','red','gardenPath') else .93 if r.half<4.49 else 1.32
        if r.name=='islet' and a<108:
            # Pale horizontal planking at Mokuʻola, unlike the red pond bridge.
            color='aa9986' if mat==4 else 'acaaa3'
        offset=.026 if not getattr(r,'through',False) else 0.
        if kind==1:
            painted(g,r,a,b,w,offset,color,spacing)
        else:
            band(g,r,a,b,[-w,0,w],[offset]*3,color,mat,spacing)
        for sign in (-1,1):
            if r.structure[lo]!=1:
                lip='a48965' if p.code=='AKAK' else 'a4a18c' if p.code=='HILO' else '827769'
                depth=1.43
                if r.name=='iki':
                    # An irregular gravelly shoulder with no kerb around the
                    # cooled lake. Keep the supported tread width unchanged.
                    def ledge(s):
                        return sign*(w+.145+.028*np.sin(s*1.68+sign)+.019*np.sin(s*4.47))
                    # Settle into the graded bank at the 48 cm contact limit.
                    band(g,r,a,b,[sign*w,ledge,sign*(w+.478),sign*(w+.806)],
                         [offset,lambda s:-.027+.011*traverse(s),lambda s:-.179+.033*traverse(s),
                          -.49],'584d45',6,spacing)
                elif r.name in ('craterTrail','rimPath','vent','cinder','Rim path','Uēkahuna path'):
                    # Crumbled ash beyond the path, with no upright kerb.
                    def lipWidth(s):
                        return sign*(w+.34+.132*np.sin(s*2.17+sign)+.106*np.sin(s*5.06))
                    band(g,r,a,b,[sign*w,lipWidth,sign*(w+.94),sign*(w+1.53)],
                         [offset,lambda s:-.041+.043*np.sin(s*3.56+sign),-.266,-depth],
                         '76614e',6,.487)
                else:
                    band(g,r,a,b,[sign*w,sign*(w+.32),sign*(w+.67),sign*(w+.95)],
                         [offset-.002,-.065,-.36,-depth],lip,6,spacing)
    for a,b,key in r.spans:bridge(g,r,p,a,b,key)
    if r.name=='town':
        for a,b,s in [(121,309,1),(108,166,-1),(191,307,-1)]:
            sidewalk(g,r,a,b,s,1.7 if s>0 else 2.18)


def fence(g,p):
    area=p.area
    b=area.by
    def r(key,start,end,sign,**kw):
        road=b[key]
        rail(g,road,start,end,sign*(road.half+.21),**kw)
    if p.code=='AKAK':
        for start,end in [(94,164.1),(169.9,176),(177,206),(239,279),(306,422),(434,507),(568,592)]:
            r('falls',start,end,1,height=.83)
        for start,end in [(32,92),(252,337),(462,515),(568,645)]:
            r('falls',start,end,-1,height=.77)
        for start,end in [(3674,3762),(4073,4202),(4550,4630)]:
            r('approach',start,end,1,wood=False)
    elif p.code=='HILO':
        # Dark shoreline coping remains low enough to see the bay.
        road=b['garden']
        start,end=182,401
        side=-road.half-1.32
        band(g,road,start,end,[side+.36,side+.36,side-.39,side-.39],[-.26,.41,.41,-2.5],'68645f',5)
        g.solid(road.pos(np.arange(start,end,.78),side),.49,.49)
    else:
        for start,end in [(149,433),(850,1310),(1768,1942),(5470,5664),(6177,6293),
                          (6481,6837),(6917,7000),(7369,7638),(8982,9147)]:
            r('rim',start,end,1,wood=False)
        for start,end,side in [(867,1132,1),(9644,9970,1),(14350,14681,1),(16613,17429,1),
                               (18338,19067,1),(19371,19856,-1),(20433,20923,-1),(21676,22200,-1),
                               (22728,23262,1),(24451,24920,1),(28010,28256,1),(29228,29478,1)]:
            r('chain',start,end,side,wood=False)
        for key,s,t in [('ikiRoad',21,44),('ikiRoad',61,110),('west',246,317),('puhimau',17,77)]:
            side=-1 if key=='puhimau' else 1
            r(key,s,t,side,wood=True,height=.77)
        # Irregular lava shoulders swallow small features at speed.
        # Mark the approach to each descending curve before the guardrail.
        road=b['chain']
        for lo,hi,sign in [(17054,17723,1),(18980,19361,1),(19871,20192,-1),
                           (21640,22247,-1),(22556,22732,1),(23492,23862,1),
                           (24753,25112,-1),(27194,27680,1),(29533,29950,1)]:
            d=np.arange(lo,hi,32.)
            v=road.pos(d,sign*(road.half+1.1))
            h=p.field(v[:,0],v[:,2])
            foot=v.copy();foot[:,1]=np.minimum(foot[:,1]-.6,h-.13)
            g.beam(foot,v+[0,.82,0],.134,'745740',kind=8,end=323)
            g.beam(v+[0,.82,0],v+[0,1.05,0],.137,'e7dbc6',kind=9,end=336)
            g.beam(v+[0,.92,0],v+[0,1.,0],.145,'ffb437',kind=16,end=291)
            g.solid(v,.139,1.05)
        # A visible alternating reflector line stops at the turnaround.
        q=b['chain']
        u=Frame(g,q.pos(q.axis[-1]),q.bearing(q.axis[-1]))
        u.o=u.p(0,0,-.91)
        for off in (-3.,0.,3.):
            u.box(off,.61,0,.11,1.34,.11,'5c5447',5)
        u.box(0,.84,0,7.44,.24,.138,'f7e3be',16)
        for x in np.linspace(-3.3,3.3,16):
            u.box(x,.84,.092,.24,.244,.04,'e46b2e',16)
        u.edge(np.linspace(-3.6,3.6,14),0,0,.31,1.1)


def diversions(g,t):
    """Readable race-only closures on the spurs a driver might mistake
    for the circuit. Keep the entire kart path plus a shoulder open, even
    where a turnout meets the main road on a shallow diagonal.
    """
    from scipy.spatial import cKDTree
    branches={
        'AKAK':[('entry',True)],
        'HILO':[('peninsula',False),('peninsula',True),('pier',False)],
        'HAVO':[('west',False),('steam',False),('steam',True),
                ('ikiRoad',False),('ikiRoad',True),('cone',True)],
        'COCR':[('pali',False),('pali',True)],
    }
    r,start,end,_=t.race
    lane=cKDTree(r.p)
    for name,reverse in branches[t.code]:
        road=t.areas[0].by[name]
        w=road.half-.24
        for depth in np.arange(r.half+1.63,min(road.axis[-1]*.62,51.),.5):
            d=road.axis[-1]-depth if reverse else depth
            p=road.pos(d)
            facing=road.bearing(d)+(np.pi if reverse else 0)
            f=Frame(g,p,facing)
            gap,q=lane.query(f.p(np.linspace(-w,w,11),0,0)[:,[0,2]])
            if min(gap)>r.half+1.04:break
        else:raise ValueError('No clear diversion '+name)
        if not r.loop and not start<r.axis[q[5]]<end:continue
        sign=np.sign(np.dot(f.ex[[0,2]],r.forward[q[5]]))
        on_course(f,f'closure-{w}-{sign}',320,closure,w,sign)


def race_dress(g,t):
    diversions(g,t)
    # Keep the outside of the gorge, lake and turnouts visible. Use the
    # Parkbound arch and reflectors only where the bend needs a cue.
    r,start,end,_=t.race
    arch(g,r,start,False,t.title)
    if not r.loop:arch(g,r,end,True,t.title)
    span=r.axis[-1] if r.loop else end-start
    angles=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    def clear(d):
        no={'AKAK':[(300,470),(702,736)],'HILO':[(346,515)],
            'HAVO':[(6267,6512),(2780,3050)],'COCR':[(15634,15896)]}
        return not any(a<d<b for a,b in no[t.code])
    for k in np.arange(94,span-55,173 if r.loop else 294):
        d=(k+start)%r.axis[-1]
        j=np.searchsorted(r.axis,d)
        if not clear(d) or np.any(r.structure[max(j-26,0):j+26]):continue
        f=Frame(g,r.pos(d),r.bearing(d))
        w=r.half+.68
        on_course(f,f'flags-{w}',310,pennants,w)
    for k in np.arange(7,span-10,11.9 if r.loop else 20.):
        d=(start+k)%r.axis[-1]; j=np.searchsorted(r.axis,d)
        if j<37 or j>=len(r.axis)-36 or r.structure[j] or not clear(d):continue
        delta=angles[j+34]-angles[j-34]
        if abs(delta)<(.125 if t.code=='COCR' else .19):continue
        turn=np.sign(delta)
        f=Frame(g,r.pos(d,-turn*(r.half+.5)),r.bearing(d)-.22*turn)
        on_course(f,f'arrow-{turn}',295,turn_board,turn)


def wayfinding(g,p):
    for key,s,side,title,sub in SIGNS[p.code]:
        path=p.area.by[key]
        q=path.pos(s,(path.half+2.65)*side)
        f=Frame(g,q,path.bearing(s)+.18*side)
        park_sign(f,title,sub)
        g.pads.append((q[0],q[2],4.8))

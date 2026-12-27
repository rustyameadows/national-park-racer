"""Waihonu, Mokuʻola and the Waiākea waterfront.

Use the shoreline and corrected paths for plan placement. Plate 'shelter'
sets the bridge profile, posts, low rock and roof relationship. Buildings
and lanterns are interpretations at game scale. No survey of interiors.
"""
import numpy as np
from scipy.spatial import cKDTree

from geometry import column, grid, place, rgb, join, transform
from places import Frame, PI, pad, bench, gable, UP

RUST='c63820'
RED='df4024'
DARK='542d23'


def hip(f,w,d,clear,rise,shade='443e38',eave='613621',curve=.14,tiles=True):
    """Hipped roof with a raked eave, open rafter ends and hip caps."""
    h=clear
    spine=(w-d)/2
    assert spine>=0
    for j in range(4):
        u=np.linspace(-1.,1.,23)[None,:]
        t=np.linspace(.015,1,12)[:,None]
        s=1 if j%2==0 else -1
        if j<2:
            x=(spine+d*.5*t)*u
            z=s*d*.5*t+u*0
        else:
            x=s*(spine+d*.5*t)+u*0
            z=d*.5*t*u
        y=h+rise*(1-t)**1.42+curve*u**4*t
        ridge=1.+.057*np.cos(t*56)-.11*t
        pos=f.p(x,y,z)
        f.g.static(grid(pos,rgb(shade)*ridge[:,:,None],20),end=774)
        for q in range(11):
            f.g.beam(pos[q,0],pos[q+1,0],.13,eave,kind=8,end=386)
        f.g.beam(pos[-1,:-1],pos[-1,1:],.118,eave,kind=8,end=308)
        if tiles:
            for q in (2,4,6,8,10):
                f.g.beam(pos[q,:-1],pos[q,1:],.037,'353335',kind=5,end=115)
        # Exterior rafters are distinct from the surface and catch light
        # when viewed from the other bank in the water pass.
        for q in range(6,11):
            f.g.beam(pos[q,1:-1:2]-.123*UP,pos[q+1,1:-1:2]-.123*UP,.104,'803e29',end=180)
    f.box(0,h+rise-.019,0,w-d+.41,.126,.16,eave,end=665)
    f.box(0,h-.063,0,.81*w,.143,.8*d,'4b3625',end=332)


def stone_span(g,r,station):
    """Short basalt arch between two low causeways in the shelter plate.

    The narrow garden bridge is widened for the kart. Keep the rise of
    the fitted route. Shape the masonry beneath it without extending a
    row of timber bents through the opening of the arch.
    """
    rng=np.random.default_rng(8311)
    stations=station+np.linspace(-9.,9.,145)
    t=(stations-station)/6.38
    spring=np.sqrt(np.maximum(0.,1.-t*t))
    deck=r.pos(stations)[:,1]
    soffit=np.minimum(deck-.637,-.356+2.57*spring)
    # Both faces meet the same underside and run up under the road.
    def at(x,y):
        p=r.pos(stations,x)
        p[:,1]=y
        return p
    w=r.half+.095
    body=[at(-w,deck-.15),at(-w,soffit),at(w,soffit),at(w,deck-.15)]
    shade=np.array([1.,.63,.63,1.])[:,None]*rgb('47433f')
    g.static(grid(np.stack(body,axis=1),shade,5))
    stone=['6b665d','585751','6c6a61','766e65','4d4c4a','615d57','807a6f']
    for sign in (-1,1):
        # Radial blocks meet at the crown. Their irregular outer corners
        # cover the backing, leaving a thin, continuous dark mortar joint.
        theta=np.linspace(-1.54,1.54,38)
        pos=station+6.38*np.sin(theta)
        for i in range(len(theta)-1):
            a,b=theta[i:i+2]
            u=np.array([a+.0019,b-.0019])
            width=rng.uniform(.368,.457)
            arc=[]
            for lift in (0.,width):
                s=station+(6.38+lift)*np.sin(u)
                q=r.pos(s,sign*(w+.082))
                q[:,1]=np.minimum(np.interp(s,stations,deck)-.087,
                                  np.interp(station+6.38*np.sin(u),stations,soffit)-.036+lift*np.cos(u))
                arc.append(q)
            face=np.stack(arc,axis=1)
            inset=face.copy()
            inset[:,:,[0,2]]-=sign*.23*np.array([
                        [np.cos(r.bearing(s)),np.sin(r.bearing(s))] for s in pos[i:i+2]])[:,None,:]
            col=stone[rng.integers(len(stone))]
            g.static(join([grid(face,col,5),grid(np.stack([face[:,0],inset[:,0]],axis=1),col,5),
                           grid(np.stack([inset[:,1],face[:,1]],axis=1),col,5)]))
        edge=r.pos(stations,sign*(w+.021),-.125)
        for i in range(0,len(edge)-1,6):
            g.beam(edge[i],edge[i+6],.248,stone[rng.integers(len(stone))],.206,5,end=542)
        # Basalt piers and the exposed stone footings at water level.
        for direction in (-1,1):
            for row in range(6):
                i=np.linspace(6.42,9.03,6)
                i[1:-1]+=rng.uniform(-.172,.172,len(i)-2)
                for s0,s1 in zip(i,i[1:]):
                    s=station+(s0+s1)*.5*direction
                    q=r.pos(s,sign*(w+rng.uniform(-.043,.021)))
                    h=q[1]-.225
                    q[1]=.244*row+.11
                    if q[1]+.103<h:
                        g.box(q,[.36,.236,s1-s0-.015],stone[rng.integers(len(stone))],r.bearing(s),5,end=472)
            d=station+direction*rng.uniform(6.68,9.62,47)
            q=r.pos(d,sign*(w+rng.uniform(-.16,1.15,len(d))))
            q[:,1]=rng.uniform(-.074,.388,len(q))
            scale=rng.uniform(.45,1.33,(len(q),1))
            g.group('rock',place(q,scale*[1.,.806,1.32],rng.random(len(q))*6.28,
                                 rgb('474543')*rng.uniform(.67,1.18,(len(q),1)),rng.random(len(q))),end=519)


def pagoda(g,r):
    # The arched approach and player contact use the red crossing's fitted
    # rise. The roof and all four feet are in that same physical frame.
    station=154.
    f=Frame(g,r.pos(station),r.bearing(station))
    g.pads.append((f.o[0],f.o[2],8.))
    for sign in (-1,1):
        for q in (-1,1):
            x=sign*1.74
            z=q*2.08
            f.box(x,1.53,z,.262,3.73,.262,RED)
            f.box(x,-.061,z,.335,.535,.335,'5d5952',5)
            f.box(x,.23,z,.28,.072,.28,DARK)
            f.box(x,3.22,z,.57,.218,.57,DARK)
            f.box(x,3.39,z,.38,.12,.84,RED)
            f.box(x,3.57,z,.66,.084,.45,'efb050')
            f.edge(x,-.4,z,.212,3.8)
        f.box(0,3.13,sign*2.08,4.43,.227,.29,'942313')
        f.box(sign*1.74,3.44,0,.25,.25,5.51,'96321d')
        f.box(0,3.43,sign*2.23,5.32,.175,.315,'782219')
    stone_span(g,r,station)
    f.box(0,3.37,0,.179,.238,5.36,'b14622')
    hip(f,6.91,6.37,3.66,.98,'423e39','422d26',.109)


def ground(g,p,x,z,yaw):
    f=pad(g,p,x,z,yaw)
    assert f.o[1]>.27,('garden tie on water',x,z,f.o[1])
    return f


def lantern(g,p,x,z,yaw,scale=1.):
    """Granite lantern with a hexagonal plinth, window, eaves and finial."""
    f=ground(g,p,x,z,yaw)
    g.pads.append((x,z,1.7*scale))
    f.edge(0,-.51,0,.324*scale,2.32*scale)
    def stone(rows,sides,shade):
        mesh=column(rows,sides,5,shade,phase=.43)
        g.static(transform(mesh,place(f.o,[scale]*3,yaw)),end=344)
    stone([(-.4,.42),(.17,.396),(.26,.294),(.27,.172),(1.41,.158),(1.51,.27),
           (1.61,.288),(1.61,.372),(1.74,.37),(1.76,.223)],8,'b6b1a1')
    stone([(1.73,.234),(2.08,.229),(2.13,.327)],6,'b7b5a4')
    for j in range(4):
        h=Frame(g,f.o,yaw+j*PI/2)
        h.box(0,1.918*scale,.217*scale,.156*scale,.179*scale,.026*scale,'2b2925',8,end=133)
        h.box(0,1.92*scale,.234*scale,.018*scale,.18*scale,.016*scale,'aba58f',5,end=94)
    stone([(2.058,.004),(2.068,.504),(2.136,.482),(2.31,.401),(2.391,.303),
           (2.419,.108),(2.478,.154),(2.58,.13),(2.695,.006)],10,'77756c')


def home(g,p,x,z,yaw,w,d,open_sides=False):
    f=ground(g,p,x,z,yaw)
    g.pads.append((x,z,w*.65+1.12))
    f.box(0,-.53,0,w,1.47,d,'545653',5)
    h=2.92
    f.box(0,.195,0,w+.1,.151,d+.16,'9a7152')
    f.edge(np.arange(-w/2+.37,w/2,.68),.12,-d/2+.16,.416,.55)
    if not open_sides:
        f.box(0,1.58,0,w-.31,2.76,d-.34,'e9d6b7')
        for side in (-1,1):
            f.box(0,1.71,side*(d/2-.134),w-1.03,1.81,.073,'466766',11)
            f.box(side*(w/2-.128),1.71,0,.066,1.81,d-1.13,'466766',11)
            for y in (.57,1.13,2.44):
                f.box(0,y,side*(d/2-.07),w,.083,.095,'352920')
                f.box(side*(w/2-.075),y,0,.088,.083,d,'352920')
            f.edge(np.arange(-w/2+.27,w/2,.55),0,side*(d/2-.18),.39,h)
            f.edge(side*(w/2-.17),0,np.arange(-d/2+.26,d/2,.54),.39,h)
    for side in (-1,1):
        for dx in np.linspace(-w/2+.12,w/2-.12,5):
            f.box(dx,1.46,side*(d/2-.096),.16,3.218,.16,'512f20')
            f.edge(dx,0,side*(d/2-.096),.18,h)
    hip(f,w+2.26,d+2.26,3.18,1.73,'524f4a','604933')
    return f


def hotel(g,p):
    """Curved, light-coloured waterfront block viewed through palms. The
    arc and storeys describe a silhouette, not a current building survey.
    """
    # Constant-radius arc facing the water, with a continuous inner gallery.
    for theta in np.linspace(.028,1.017,29):
        off=np.array([np.cos(theta),np.sin(theta)])*111
        x,z=np.array([319,-273])+off
        f=Frame(g,[x,1.78,z],theta+PI/2)
        g.pads.append((x,z,12.6))
        f.box(0,10,0,4.45,29.,18.18,'dedaca',5)
        f.box(0,24.41,0,4.53,.53,21.6,'f0ead3',5)
        # Alligator ends have deep balcony returns facing the drive.
        # Put the outer surface completely beyond the overlapping arc cells.
        if theta<.03 or theta>1.011:
            sign=-1 if theta<.03 else 1
            f.box(sign*2.26,13.33,0,.3,21.89,6.18,'cfb896',5)
            f.box(sign*2.61,12.12,0,.49,24.52,3.67,'d9cab1',5)
            for z in (-6.,6.):
                f.box(sign*2.27,13.24,z,.17,21.11,5.164,'527477',11)
                for y in np.arange(2.58,24,3.09):
                    f.box(sign*2.39,y,z,.73,.412,6.73,'f2ead3',5)
                for a in (-2.64,0.,2.64):
                    f.box(sign*2.37,13.29,z+a,.133,21.59,.182,'e5dbbd',5)
            f.box(0,25.,0,1.52,.93,11.3,'a09078',5)
        f.box(0,2.56,10.61,4.51,.3,3.42,'bcb59b',5)
        f.edge(0,-1,0,2.45,26)
        for side in (-1,1):
            f.edge(0,-1,side*4.56,2.48,26)
            f.edge(0,-1,side*8.27,2.45,26)
            f.box(0,13.3,side*9.141,3.77,21.94,.066,'436367',11)
            for y in np.arange(2.58,24,3.09):
                f.box(0,y,side*9.73,4.47,.224,2.24,'e6ddbd',5,end=1113)
                f.box(0,y+.54,side*10.64,4.51,.934,.079,'a59f86',5,end=626)
                f.box(0,y+1.08,side*10.76,4.53,.079,.145,'f7ecd5',5,end=470)
                f.box(1.85,y+1.53,side*9.78,.18,3.23,2.34,'ddd6ba',5,end=677)
                f.box(0,y+1.49,side*9.27,.08,2.61,.149,'332d27',5,end=416)


def planted_bank(g,p):
    rng=np.random.default_rng(6121)
    # Tangible trunks at the bank. The low crowns and rocks take on
    # silhouette in the mirror behind the red posts.
    for i,(x,z,size) in enumerate([(243,-103,1.41),(241,-26,1.47),(182,-97,1.09),
                     (166,-128,.83),(280,-88,1.14),(138,-26,1.32),(286,19,1.29),
                     (267,-126,.94),(234,74,1.38),(302,-163,1.31),(321,-208,1.17)]):
        f=ground(g,p,x,z,i)
        g.pads.append((x,z,4.*size))
        tone=['659058','759c4c','5b8b4b','879c3e','428749'][i%5]
        g.group('treeBough',place(f.o-UP*.24,[size,size,size],i,tone,.19*i))
        f.edge(0,-.22,0,.43*size,4.6)
    k=cKDTree(p.paths)
    w=np.concatenate([road.width for road in p.area.roads])
    for x,z,radius,hue in [(202,-94,12,'4f712f'),(242,-42,8,'466832'),(154,-21,10,'517531'),
                          (267,-114,7,'4a7036'),(252,1,13,'476d39'),(137,1,9,'436134'),
                          (318,-230,18,'467434'),(205,-397,7,'5f8b41'),(322,-157,9,'43753f')]:
        theta=rng.uniform(0,np.pi*2,24)
        dist=rng.uniform(2,radius,len(theta))
        pts=np.c_[np.cos(theta),np.sin(theta)]*dist[:,None]+[x,z]
        d,i=k.query(pts)
        pts=pts[(d>w[i]+1.7)&(p.field(*pts.T)>.39)]
        n=len(pts)
        y=p.field(*pts.T)
        scale=rng.uniform(.36,.996,n)
        g.group('hedge',place(np.c_[pts[:,0],y-.14,pts[:,1]],
                      np.c_[scale*1.367,scale*.954,scale*1.33],rng.random(n)*6.28,
                      rgb(hue)*rng.uniform(.84,1.22,(n,1)),rng.random(n)))


def gardens(g,p):
    b=p.area.by
    from moku import shore,tower
    shore(g,p)
    tower(g,p)
    pagoda(g,b['red'])
    # Lamp cluster on the east bank, a pair beside the crossing and two
    # set against the shallow islands in the pond.
    for j,(x,z) in enumerate([(281,-65),(270,-62),(251,-56),(183,-98),(187,-117),(149,-44),(230,-22),(162,-16)]):
        lantern(g,p,x,z,j*2.39,1.04 if j<3 else .87)
    home(g,p,271,-8,.32,12.1,8.7)
    home(g,p,224,-385,.18,8.74,5.16,True)
    home(g,p,192,-382,.62,6.52,4.39,True)
    home(g,p,280,-186,-.31,8.,4.14,True)
    for x,z,yaw in [(280,-72,1.33),(235,-16,2.93),(166,-10,.53),(226,-370,2.63),
                    (326,-190,-.72),(138,-42,-.89),(307,-61,1.82)]:
        bench(ground(g,p,x,z,yaw))
        g.pads.append((x,z,1.54))
    hotel(g,p)
    planted_bank(g,p)
    # Low basalt coping around the tidal pond and the landing. Vary block
    # size continuously and leave the sightline from the stone path clear.
    rng=np.random.default_rng(121)
    k=cKDTree(p.paths)
    w=np.concatenate([road.width for road in p.area.roads])
    for bounds in [(119,-152,308,57),(167,-423,259,-330),(266,-270,369,-180),(43,-172,148,70)]:
        sl,(x,z)=p.selection(*bounds)
        heights=p.y[sl]
        wet=(p.kind[sl]==80)&(heights<0)
        edge=(wet!=np.roll(wet,1,0))|(wet!=np.roll(wet,1,1))
        edge[0,:]=edge[:,0]=False
        x=x[edge];z=z[edge]
        c=np.c_[x,z]+rng.uniform(-.39,.39,(len(x),2))
        d,i=k.query(c)
        c=c[(d>w[i]+1.22)&(rng.random(len(x))<.82)]
        n=len(c)
        r=rng.uniform(.44,1.86,n)
        y=r*.123+.16
        tone=rgb('4c4845')*rng.uniform(.63,1.16,(n,1))
        g.group('rock',place(np.c_[c[:,0],y,c[:,1]],np.c_[r*1.42,r*.76,r],
                                  rng.uniform(0,PI,n),tone,rng.random(n)),end=465)

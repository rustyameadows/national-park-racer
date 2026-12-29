"""The untimed Whidbey Island to Port Townsend crossing.

The track uses the archived state ferry line, extended into and out of
the two slips in pra-ferry / sea-dock. The double-ended boat is original
art, with overall dimensions from WSF's 64-vehicle fleet guide. Deck
openings, rigging, paint and the two terminal exteriors are interpreted.
"""
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d
from paths import routes,xy
from geometry import grid,join,transform,Gallery
from buildings import House,approach,barn,BLACK,PALE,SLATE,TIN,WOOD,TRIM,SASH
from pacific import SEA

DOCK='716558'
IRON='414c4e'
SEA_GREEN='216151'
FOREST='21483e'
SKY='4a7386'
CREAM='eee7ce'
DECK='758177'
RUBBER='23292c'
GOLD='efaf32'
WHITE='edeadf'
LIFE='d95628'


def verify_slips(path):
    d,x,z=np.asarray(path).T
    # Sweep the entire beam (including the rubbing strip) every metre.
    # Assume a rectangular bow, wider than the actual tapered opening.
    for centre,axis,sign in [([1344.,5467.],0.,1),([-5081.,10814.],-35.,-1)]:
        t=np.arange(146.) if sign==1 else d[-1]-np.arange(146.)
        def pos(s):return np.c_[np.interp(s,d,x),np.interp(s,d,z)]
        a=np.radians(axis)
        rot=np.array([[np.cos(a),np.sin(a)],[-np.sin(a),np.cos(a)]])
        p=(pos(t)-centre)@rot.T
        f=(pos(t+14)-pos(t-14))@rot.T
        f/=np.linalg.norm(f,axis=1)[:,None]
        side=np.c_[f[:,1],-f[:,0]]
        hull=sh.polygons(p[:,None,:]+np.stack([10.19*r*side+41.74*s*f for r,s in ((1,1),(-1,1),(-1,-1),(1,-1))],axis=1))
        margin=[sh.distance(sh.box(-8,-30,8,1.16),hull).min()]
        for t in [3.,49.,67.]:
            for side in (-1,1):
                u=(10.91 if t==3. else 15.49)*side
                margin.append(sh.distance(sh.box(u-.32,t-3.,u+.32,t+3.),hull).min())
        if min(margin)<.3:
            raise ValueError('Hull touches a terminal fender: '+str(margin))
        print('minimum slip margin %.2fm'%min(margin))


def crossing():
    # Vessel centre, from a point half a hull outboard of each ramp.
    # Preserve the state vertices between the two approaches. Smooth
    # the heading on a ship length, never round a corner through land.
    a=xy('pra',routes()['ferry'].coords)
    line=sh.LineString(a)
    stations=np.linspace(0,line.length,721)
    p=sh.get_coordinates(sh.line_interpolate_point(line,stations))
    first=np.array([[1344,5511.7],[1344,5521.7],[1345,5539],[1348,5554],[1358,5580],[1379,5629]])
    last=np.array([[-4992,10939],[-5022,10897],[-5036,10879],[-5048,10861],[-5055,10851]])
    chain=sh.LineString(np.vstack([first,p[stations<line.length-205],last]))
    q=sh.get_coordinates(sh.line_interpolate_point(chain,np.linspace(0,chain.length,681)))
    # Mirror tangents outside the two knots. A reflected value would
    # flatten the velocity at either end and kink the ramp alignment.
    pad=np.vstack([2*q[0]-q[16:0:-1],q,2*q[-1]-q[-2:-18:-1]])
    q=gaussian_filter1d(pad,3.45,axis=0)[16:-16]
    # Leave the fender line parallel to the piles before making way.
    # Use a Hermite join over the next two hull lengths.
    start=q[0,1]+46.
    end=q[18,1]
    t=np.clip((q[:18,1]-start)/(end-start),0.,1.)
    slope=(q[19,0]-q[17,0])/(q[19,1]-q[17,1])
    q[:18,0]=1344+(3*t*t-2*t**3)*(q[18,0]-1344)+slope*(end-start)*(t-1)*t*t
    # Steer onto the arrival line, then follow the actual orientation
    # of the Port Townsend ramp inside the fender piles.
    rot=np.radians(-35.)
    axes=np.array([[np.cos(rot),np.sin(rot)],[-np.sin(rot),np.cos(rot)]])
    dock=np.array([-5081.,10814.])
    lead=(q[::-1]-dock)@axes.T
    station=lead[18,1]
    t=np.clip((lead[:18,1]-96.)/(station-96.),0.,1.)
    slope=(lead[19,0]-lead[17,0])/(lead[19,1]-lead[17,1])
    lead[:18,0]=(3*t*t-2*t**3)*lead[18,0]+slope*(station-96.)*(t-1)*t*t
    q[-18:]=lead[:18][::-1]@axes+dock
    head=np.unwrap(np.arctan2(*np.diff(q,axis=0).T))
    assert np.max(abs(np.diff(head)))<.106
    d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(q,axis=0),axis=1))]
    assert 9490.<d[-1]<9640. and np.min(np.diff(d))>1.
    track=np.round(np.c_[d,q],4).tolist()
    verify_slips(track)
    return track


def slip(g,p,x,z,rotation,length):
    # Frame points from the shore toward the outer end of each slip.
    f=House(g,p,x,z,rotation,SEA)
    f.box([0,1.52,-length*.5],[12.,.66,length],SLATE,5)
    f.box([0,1.845,-length*.5],[10.54,.13,length],'756f63',8)
    for side in [-1.,1.]:
        a=np.array([5.76*side,2.,0.])
        f.rail(a,a-[0,0,length],.245,TRIM,.479)
        for off in (1.1,1.94):
            f.rail(a+[0,off*.53,0],a+[0,off*.53,-length],.063,TIN)
        for t in np.arange(-length,0.,5.82):
            f.rail(a+[0,-.53,t],a+[0,1.16,t],.103,IRON,end=737)
            f.rail([4.35*side,-8,t],[4.35*side,1.36,t],.571,DOCK,kind=5)
            f.rail([4.35*side,-.28,t+4],[4.35*side,1.46,t],.387,IRON,end=759)
        for at in [1.,-4.]:
            for i in [5.82,8.45]:
                f.box([side*i,3.752,at],[.258,10.7,.287],IRON)
                f.rail([side*i,1.,at],[side*i,8.716,-3.-at],.174,SLATE)
            f.rail([5.81*side,8.931,at],[8.51*side,8.931,at],.369,SLATE)
        f.box([7.14*side,9.184,-1.52],[3.031,.365,5.51],FOREST)
        f.box([7.14*side,8.131,-1.52],[2.317,.926,4.24],IRON)
        f.rail([5.896*side,9.,-1.75],[5.896*side,2.27,-length*.85],.059,BLACK,end=804)
        f.rail([6.51*side,9.12,0],[6.51*side,12.,0],.137,IRON)
        f.box([6.51*side,12.041,0],[.282,.441,.272],GOLD)
    for side in (-1,1):
        for station in (3.,49.,67.):
            center=np.array([side*(10.91 if station<10. else 15.49),0.,station])
            f.box(center+[side*1.431,1.,0],[2.88,5.62,5.81],DOCK,5)
            for i in [-2.65,-1.36,0.,1.36,2.65]:
                loc=center+[0,0,i]
                f.rail(loc+[0,-5,0],loc+[0,5,0],.61,RUBBER)
                f.box(loc+[0,5.04,0],[.61,.248,.61],TIN)
            f.box(center+[1.33*side,4.08,0],[3.39,.146,5.78],IRON,5)
            f.box(center+[1.33*side,4.34,0],[.4,.4,.4],PALE)


def terminals(g,p):
    # The through road finishes at the checkpoint. Crossing is a separate
    # part of the road trip. Never put a jumping target over deep water.
    approach(g,p,[(1345,5390),(1344,5413),(1344,5436)],11.5,'918e81')
    slip(g,p,1344,5467,0,42.4)
    barn(g,p,1311,5400,115,9.2,19.4,2.9,'babcaa',FOREST,False)
    barn(g,p,1472,5403,110,19,30,4.4,PALE,'697176')
    approach(g,p,[(1344,5412),(1322,5415),(1272,5395)],15.6,'a39a82')
    for i in range(3):
        t=House(g,p,1434,5558+i*18,103+i*7,SEA)
        t.box([0,.284,0],[2.17,.55,46.-i*6],TRIM,5)
        for j in range(-16,18,7):t.rail([0,-4,j],[0,1.82,j],.411,DOCK)
    # Port Townsend lies outside the driveable 16 km square. Use the
    # regional terrain to carry the waterfront, piers and roofs.
    slip(g,p,-5081,10814,-35,101)
    waterfront(g,p)


def waterfront(g,p):
    # The sea-dock aerial rotated onto Water Street. +X is northeast
    # along the shore. The map fixes the ferry plaza, commercial blocks,
    # roof groups and tree line. Heights and fenestration are artwork.
    from PIL import Image
    from country import FIELD,read
    from geometry import place,rgb
    from pacific import pix
    f=House(g,p,-5081,10814,-32,0.)
    rng=np.random.default_rng(918274)
    def land(x,z):
        xx,_,zz=f.loc([x,0,z])
        l,t,h=p.far
        return float(pix(h,[(xx-l)/32.],[(zz-t)/32.])[0])
    # Seawall and car lanes jog west from the transfer span.
    for x,z,w,d,h in [(-3,-59,43,85,3.27),(-9,-106,42,19,3.38),(-17,-157,36,98,4.14),
                      (107,-150,259,55,4.8),(307,-172,134,43,4.91),(-337,-179,189,36,4.8)]:
        f.box([x,h-4,z],[w,8,d],DOCK,5)
        f.box([x,h+.035,z],[w+.41,.37,d],'aaa69c',5)
    f.box([0,4.72,-196],[762.,.49,18.5],'80796b',5)
    f.box([-17,4.607,-156],[16.,.5,83.],'867f74',5)
    for x in [-18,16]:
        for z in np.arange(-77,-25,5):
            f.rail([x,-6,z],[x,3.73,z],.54,DOCK)
        f.box([x,3.74,-57],[.39,.338,62],SLATE)
    for x in (-11.,-6.,6.,11.):
        f.box([x,3.52,-64],[.128,.038,81.],WHITE)
    for x in (-4.4,4.4):
        f.rail([x,3.38,-81],[x-17,4.889,-125],.154,WHITE,.12)
        f.rail([x-17,4.889,-125],[x-17,4.956,-185],.149,TRIM,.1)
    for x,z in [(-14.4,-31),(13.1,-46),(-14.4,-75),(12.8,-93),(-29,-144),(-6,-172)]:
        f.box([x,7.02,z],[.21,7.24,.21],SLATE)
        f.box([x,10.68,z],[1.22,.208,.41],IRON)
        f.box([x,10.52,z],[.984,.164,.323],PALE)
    # Passenger waiting room, canopy, booth and stairs.
    f.box([11.,5.36,-30.1],[6.52,3.67,15.48],PALE)
    f.gable(11,-30.1,7.14,6.63,15.74,1.45,'567378',WHITE,detail=0)
    f.box([11.,5.92,-22.3],[5.64,1.62,.114],SKY)
    f.box([11.,5.94,-22.15],[.13,1.82,.12],WHITE)
    f.box([7.67,5.82,-30],[.13,1.61,14.02],SASH)
    for z in np.arange(-36,-22,2):
        f.box([7.44,5.61,z],[.165,4.29,.156],WHITE)
    for side in (-1,1):
        x=side*11.5-2
        f.box([x,5.31,-95.3],[3.15,3.68,7.01],CREAM)
        f.box([x,5.98,-91.7],[2.8,1.55,.21],SASH)
        f.box([x,7.28,-95.3],[4.41,.42,9.6],SEA_GREEN)
        f.box([x,5.21,-89],[.312,3.39,.312],GOLD)
    # Shops facing the pier, including the long low pale waterfront roof.
    def block(x,z,w,d,level,height,paint,roof,style):
        top=level+height
        f.box([x,top/2-1,z],[w,top+2,d],paint,5)
        f.box([x,top-.224,z],[w+.47,.49,d+.47],CREAM)
        if style:
            f.gable(x,z,top,w,d,min(3.86,.195*w),roof,paint,detail=0)
        else:
            f.box([x,top+.216,z],[w+.24,.376,d+.24],roof)
            f.box([x+w*.21,top+.841,z+d*.14],[3.94,1.46,2.36],TIN)
        count=max(2,round(w/3.78))
        for a in np.linspace(-w*.5+1.796,w*.5-1.796,count):
            for y in np.arange(level+2.3,top-1.,3.53):
                f.box([x+a,y,z+d*.5+.071],[2.08,1.803,.19],TRIM)
                f.box([x+a,y,z+d*.5+.209],[1.79,1.556,.16],SASH)
        if w<30:
            f.box([x,level+3.53,z+d*.5+.184],[w+.24,.21,1.78],FOREST if style else DOCK)
    for j,(x,z,w,d,h) in enumerate([
        (25,-143,11,33,5.7),(129,-148,113,34,7.84),(246,-173,34,23,9.5),(288,-172,26,28,9.22),
        (323,-174,31,29,11.26),(348,-161,13,49,7.16),(-382,-165,35,18,6.98),(-324,-162,33,16,7.41),
        (-257,-178,18,19,7.2),(-56,-216,32,16,5.3),(-9,-219,29,26,6.14),(28,-216,12,17,7.56),
        (42,-220,13,26,8.23),(66,-233,28,13,6.),(124,-226,35,33,9.34),(163,-224,18,27,11.62),
        (200,-222,32,29,10.65),(223,-221,12,28,10.64),(250,-221,17,28,11.44),(281,-220,14,28,8.09),
        (312,-223,16,30,10.91),(343,-227,20,39,10.6)]):
        c=[PALE,SLATE,'b38e6d','b3b7a3','a96450','d4c6a3','967666','aa6546'][j%8]
        block(x,z,w,d,4.88,h,c,[FOREST,PALE,'69645e','969c9b','895949'][j%5],j in (0,6,7,8,12))
    # Upper town. Sample a uniform grid of potential trees from the
    # actual image and reject pavement, roofs and open water.
    sheet=read('imagery/register.json')['sheets']['sea-dock']
    abcd=sheet['bounds']
    im=np.array(Image.open(FIELD/'imagery'/sheet['file']).convert('RGB'))
    def measure(xz):
        l,b,r,t=abcd
        i,j=(((xz-[l,t])/[r-l,b-t])*im.shape[1::-1]).astype(int).T
        return im[j.clip(0,len(im)-1),i.clip(0,im.shape[1]-1)].astype(float).T
    for iz in range(4):
        z=-269.-94*iz
        for x in np.arange(-472.,501.,25.54):
            xx=x+rng.uniform(-5.,5.)
            zz=z+rng.uniform(-5.,5.)
            if rng.random()>.74:continue
            y=land(xx,zz)+rng.uniform(4.7,9.)
            if y<9:continue
            w=rng.uniform(9.28,13.7)
            d=rng.uniform(12.,18.9)
            tint=rng.choice([PALE,'c29962','e2d3bd','8f9e91','c58e71','88a49b'])
            f.box([xx,y*.5-1,zz],[w,y+2,d],tint,5,end=2350)
            tile=rng.choice([SLATE,'95725e','726969','587465','54777e'])
            f.gable(xx,zz,y,w,d,w*.276,tile,tint,detail=0)
            f.box([xx,y-2.37,zz+d*.5],[w*.672,1.618,.186],SASH,end=980)
    X,Z=np.meshgrid(np.arange(-741.,774.,7.45),np.arange(-807.,-198.,7.45))
    q=np.c_[X.ravel(),Z.ravel()]+rng.uniform(-3.,3.,(X.size,2))
    pos=f.loc(np.c_[q[:,0],np.zeros(len(q)),q[:,1]])[:,[0,2]]
    r,k,b=measure(pos*[1.,-1.]+[523000.,5339500.])
    l,t,h=p.far
    y=pix(h,(pos[:,0]-l)/32.,(pos[:,1]-t)/32.)
    live=(k-r>2.)&(k-b>1.)&(k<151.)&(y>5.1)
    high=(q[:,1]<-325)&(rng.random(len(y))<.59)
    for key,mask,scale in [('fir',live&high,28),('sycamore',live&~high,13.5)]:
        n=mask.sum()
        height=rng.uniform(13.,26.,n) if key=='fir' else rng.uniform(8.,15.,n)
        a=height/scale
        w=a**.67*rng.uniform(.89,1.24,n)
        pts=np.c_[pos[mask,0],y[mask]-2.18,pos[mask,1]]
        tint=np.stack([rgb(v) for v in ('476837','426145','3c6546','698548','7d873e')])[rng.integers(5,size=n)]
        g.group('tree-'+key,place(pts,np.c_[w,a,w],rng.uniform(-np.pi,np.pi,n),tint,rng.random(n)))
    # Lines of shrubs at the quay, just below the upper street.
    for x in [-38.,-24.,35.,42.,165.,177.,197.,-121.,-136.,-155.]:
        q=f.loc([x,land(x,-175.)-1.94,-175.])
        g.group('tree-sycamore',place(q,(.86,1.,.86),rng.uniform(-np.pi,np.pi),'608644'))


def life_ring(f,x,y,z):
    t=np.linspace(0,2*np.pi,33)
    pts=np.c_[np.cos(t)*.336,np.sin(t)*.336,t*0]+[x,y,z]
    for ix in range(32):
        f.rail(pts[ix],pts[ix+1],.102,WHITE if ix%8 in (0,7) else LIFE,.117)


def handrail(f,a,b,step=1.48,height=1.07,base=WHITE):
    rise=np.array([0,height,0])
    a,b=np.array(a),np.array(b)
    for mid in np.linspace(a,b,max(2,int(np.ceil(np.linalg.norm(a-b)/step))+1)):
        f.rail(mid,mid+rise,.062,base)
    for s in (.28,.59,1.):
        f.rail(a+s*rise,b+s*rise,.041 if s<1. else .089,base if s<1 else SEA_GREEN)


def hull(f):
    # Flared ends. Continuous rail, rubbing strakes and inset ramp
    # aprons. Heights are above the nominal tidal surface.
    half=np.array([[0.,10.08],[18.,10.08],[27.,10.02],[32.,9.91],[36.,9.42],
                   [39.,8.31],[40.72,6.61],[41.73,5.73]])
    sections=np.vstack([half[1:][::-1]*[-1,1],half])
    for side in (-1.,1.):
        def skin(a,b,color):
            course=[]
            for lift,ratio,step in (a,b):
                x=sections[:,1]*ratio*side
                z=sections[:,0]*step
                course.append(np.c_[x,z*0+lift,z][::int(-side)])
            f.patch(course,color)
        skin((-3.34,.784,.78),(-.21,.977,.94),RUBBER)
        skin((-.21,.977,.94),(.44,.989,.97),'202e32')
        skin((.44,.989,.97),(1.26,1.,1.),FOREST)
        skin((1.26,1.,1.),(1.61,1.,1.),RUBBER)
        skin((1.61,1.,1.),(1.92,1.,1.),SEA_GREEN)
        rail=np.c_[sections[:,1]*side,np.zeros(len(sections))+1.925,sections[:,0]]
        inner=rail.copy();inner[:,0]=0
        f.patch([inner,rail[::1]] if side>0 else [rail,inner],DECK)
        for t,u in zip(rail,rail[1:]):
            f.rail(t-[0,.427,0],u-[0,.427,0],.216,RUBBER,.241)
            if abs(t[2]+u[2])>54:
                f.rail(t-[.123*side,0,0],u-[.123*side,0,0],.27,WHITE,.362)
                handrail(f,t-[.23*side,0,0],u-[.23*side,0,0])
        # Walking strips, painted lanes and rubber wheel stops.
        f.box([side*6.39,1.94,0],[1.83,.022,80.42],'428478')
        for x in (2.65,5.37,7.36):
            f.box([side*x,1.936,0],[.084,.016,80.77],GOLD if x<6 else WHITE)
        for z in np.arange(-39,40,2.7):
            f.box([side*5.01,1.935,z],[.149,.015,1.14],WHITE)
        for end in (-1,1):
            f.box([side*7.51,2.047,end*34.5],[.268,.241,8.4],GOLD)
            for z in (33.,36.):
                f.round([side*8.34,1.91,end*z],[(0,.38),(.24,.38),(.26,.19),(.63,.19),(.69,.28),(.735,.28),(.735,.01)],RUBBER,14)
    for end in (-1,1):
        f.box([0,1.18,end*41.38],[11.58,1.486,.716],RUBBER)
        f.box([0,1.874,end*41.21],[11.38,.141,1.045],GOLD)
        f.box([0,.434,end*40.14],[11.38,1.26,2.774],FOREST)
        for x in np.arange(-5.5,5.6,.471):
            f.box([x,1.969,end*41.26],[.228,.047,.849],RUBBER)
        for x in (-5.,0,5.):
            f.box([x,2.47,end*40.57],[.147,1.14,.147],GOLD)
        for lift in (2.28,2.91):
            f.box([0,lift,end*40.57],[11.061,.077,.086],GOLD)
            for x in np.arange(-5,5,.874):
                f.box([x,lift,end*40.57],[.35,.079,.091],RUBBER)


def cabin(f):
    # Full lane openings at both ends. Lower side of the continuous
    # deck beams clears the parked vehicles by 15 feet 5 inches.
    f.box([0,6.96,0],[19.72,.412,57.6],WHITE)
    for z in np.arange(-28,29,4.):
        f.box([0,6.681,z],[19.63,.117,.245],CREAM)
        for x in (-4.91,4.91):
            f.box([x,6.68,z+1.13],[.177,.16,1.84],'ffefbe')
    for side in (-1,1):
        f.box([9.08*side,4.411,0],[1.804,5.,56.84],WHITE)
        f.box([9.12*side,2.74,0],[1.848,.844,56.92],SEA_GREEN)
        f.box([8.096*side,2.29,0],[.319,.74,56.721],FOREST)
        f.box([10.*side,4.93,0],[.061,.982,51.87],SASH)
        for z in np.linspace(-25.81,25.81,28):
            f.box([10.061*side,4.93,z],[.087,1.132,.229],CREAM)
        for z in np.arange(-26.68,27.,2.):
            f.box([8.153*side,4.96,z],[.133,1.037,1.786],SKY)
            f.box([8.111*side,4.32,z],[.187,.167,1.997],TRIM)
        for z in np.arange(-28.,29.,4.):
            f.box([7.938*side,4.413,z],[.335,4.597,.269],WHITE)
            f.rail([7.934*side,5.649,z],[6.847*side,6.686,z],.23,CREAM)
            f.box([7.941*side,2.307,z],[.514,.731,.399],GOLD)
        f.box([7.873*side,3.1,0],[.124,.108,56.76],GOLD)
        for end in (-1,1):
            for j in (0,1):
                x=(7.863-j*.512)*side
                z=(28.207+j*.511)*end
                f.rail([x,3.91,z],[x-side*.517,6.671,z],.244,WHITE)
            f.box([8.587*side,5.11,28.479*end],[2.163,3.2,.233],WHITE)
            f.box([8.913*side,3.13,28.41*end],[1.461,2.438,.263],SEA_GREEN)
            f.box([8.93*side,4.35,28.648*end],[.651,.738,.127],SASH)
            life_ring(f,8.99*side,3.215,28.66*end)
            f.box([7.979*side,3.661,28.709*end],[.166,3.383,.181],GOLD)
    f.box([0,8.52,0],[18.92,3.074,55.93],WHITE)
    f.box([0,7.202,0],[19.869,.416,57.8],FOREST)
    f.box([0,10.107,0],[19.54,.451,56.83],CREAM)
    f.box([0,10.376,0],[19.63,.205,57.],SEA_GREEN)
    f.box([0,10.496,0],[18.99,.069,56.19],DECK)
    for side in (-1,1):
        f.box([9.481*side,8.801,0],[.07,1.497,55.41],SKY)
        for z in np.linspace(-27.66,27.66,32):
            f.box([9.581*side,8.781,z],[.17,1.641,.143],CREAM)
        handrail(f,[9.47*side,10.49,-28.],[9.47*side,10.49,28.])
        f.box([0,8.792,27.989*side],[18.671,1.417,.091],SASH)
        for x in np.linspace(-9.25,9.25,12):
            f.box([x,8.763,28.06*side],[.147,1.623,.085],WHITE)
        f.box([0,7.047,28.926*side],[14.86,.431,.182],GOLD)
        for x in np.arange(-6.94,7.,1.):
            f.box([x,7.051,29.026*side],[.471,.422,.046],BLACK)
        handrail(f,[-9.47,10.49,28.*side],[9.47,10.49,28.*side])


def pilot(f):
    f.box([0,11.75,0],[7.68,2.546,44.21],WHITE)
    f.box([0,13.121,0],[8.13,.241,44.63],SEA_GREEN)
    for s in (-1,1):
        # Lane lights, pilot house with raked bridge glazing and lights.
        z=22.9*s
        f.box([0,11.86,z],[9.81,2.74,6.1],WHITE)
        f.box([0,13.342,z],[14.03,.436,7.949],SEA_GREEN)
        f.box([0,13.589,z],[13.85,.126,7.763],CREAM)
        f.box([0,14.702,z],[10.361,2.209,5.938],WHITE)
        f.box([0,16.04,z],[11.389,.473,6.927],FOREST)
        f.box([0,16.331,z],[11.208,.116,6.788],PALE)
        f.box([0,14.938,z+s*3.052],[10.219,1.408,.186],SASH)
        f.box([0,11.972,z+s*3.08],[9.602,1.03,.087],SASH)
        for x in np.linspace(-5.12,5.12,9):
            f.rail([x,14.178,z+s*3.15],[x,15.799,z+s*3.383],.147,CREAM)
            f.box([x*.94,11.979,z+s*3.15],[.164,1.12,.083],WHITE)
        for dx in (-1,1):
            f.box([dx*5.232,14.94,z],[.164,1.37,5.612],SKY)
            for dz in np.linspace(-2.86,2.86,5):
                f.box([dx*5.359,14.94,z+dz],[.111,1.635,.174],WHITE)
            handrail(f,[dx*6.79,13.63,z-3.81],[dx*6.79,13.63,z+3.81],1.)
            handrail(f,[dx*6.79,13.63,z+s*3.81],[dx*5.19,13.63,z+s*3.81],1.)
            f.rail([dx*4.85,11.611,z],[dx*6.871,13.346,z],.31,WHITE)
            f.round([dx*6.71,14.72,z+s*3.1],[(0,.11),(.244,.113),(.25,.01)],SEA_GREEN if dx*s<0 else LIFE,12)
            for i in range(4):
                f.round([dx*7.64,10.53,s*(16.12-i*2.1)],[(0,.79),(.67,.79),(.85,.62),(.91,.01)],CREAM,14)
        # Radar, mast, rigging stays and searchlights.
        f.round([0,16.37,z],[(0,.217),(3.61,.091),(5.12,.083),(5.122,.01)],WHITE,10)
        for side in (-1,1):
            f.rail([3.764*side,16.377,z],[0,20.418,z],.028,IRON)
            f.rail([3.856*side,16.38,z-s*2.376],[3.856*side,19.578,z-s*2.376],.061,CREAM)
            f.round([4.48*side,16.33,z+s*2.43],[(0,.23),(.31,.23),(.42,.011)],CREAM)
        f.rail([-2.61,18.491,z],[2.61,18.491,z],.132,WHITE)
        f.box([0,19.721,z+.327],[2.145,.287,.46],WHITE)
        f.round([0,21.41,z],[(0,.131),(.229,.131),(.255,.001)],GOLD)
        # Ventilation casing, exhausts and safety stripes.
        f.box([5.34*s,12.994,3.217*s],[2.88,4.97,4.24],WHITE)
        for y,c in [(15.69,FOREST),(16.246,WHITE),(16.8,SEA_GREEN)]:
            f.box([5.34*s,y,3.217*s],[2.898,.56,4.271],c)
        for i in (-1,1):
            f.round([5.34*s,17.,3.217*s+.83*i],[(0,.704),(.86,.704),(.966,.678),(.966,.035)],RUBBER)
            for j in range(5):
                f.box([6.804*s,13.19+j*.35,3.217*s+i*.9],[.071,.195,1.61],SASH)


def vessel(g):
    # One draw per pass in boat coordinates. Never repeat this geometry
    # for terrain clusters or include it in the driveable world.
    boat=Gallery()
    f=House(boat,None,0,0,0,0.)
    hull(f)
    cabin(f)
    pilot(f)
    parts=[piece for piece,*_ in boat.views]
    for (name,_,_),poses in boat.groups.items():
        mesh=boat.models[name][0][0]
        parts.extend(transform(mesh,t[None,:]) for t in np.vstack(poses))
    v,i=join(parts)
    assert np.isfinite(v).all() and i.max()<len(v)
    # Material UVs follow the deck even while the boat is moving.
    v[:,0]*=10.0838/np.max(abs(v[:,0]))
    v[:,2]*=41.7322/np.max(abs(v[:,2]))
    v[:,10:12]=np.c_[v[:,0]+v[:,1]*.29,v[:,2]+v[:,1]*.95]
    v[:,12]=np.where(v[:,12]==8,50,v[:,12])
    g.static((v,i),mode=3)

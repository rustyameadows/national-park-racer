"""Place-specific roadside silhouettes. Coordinates from the archived colour sheets."""
import numpy as np
from bend import read, ORIGIN, ground, utm
from geometry import place, grid, rgb
from places import Frame, gable, windows, shelter
from signs import label

# Local X/Z centres from the visible roofs in basin, santa, village and
# panther. Massing, porch, sign faces and indoor light are game art.
HOUSES=[
    (6200,-9644,31,17,-.38,4.2,'e0b987','flat'),
    (6151,-9610,19,12,.06,3.2,'d1a882','flat'),
    (6159,-9584,28,6,-.45,2.8,'bd936b','shed'),
    (-2780,-3150,28,16,1.87,5.2,'c49163','gable'),
    (-2842,-3072,32,12,-.69,4.1,'c89e70','gable'),
    (-2940,-3065,26,9,.32,3.3,'c49367','gable'),
    (-2969,-3074,23,9,.27,3.3,'cca172','gable'),
    (-23534,12221,13,9,.69,3.1,'d7b387','flat'),
    (-23454,12302,24,10,.84,3.6,'f0bf87','gable'),
    (-23503,12320,13,7,-.58,3.1,'d3a36a','flat'),
    (30245,6085,22,12,1.57,3.4,'e7bd91','flat'),
]
BOARDS=[
    ('boquillasView',815,51,-1,'BOQUILLAS CANYON','RIO GRANDE'),
    ('villageTurn',65,169,1,'BOQUILLAS','SIERRA DEL CARMEN'),
    ('chisos',8190,190,1,'PANTHER PASS','CASA GRANDE'),
    ('window',205,292,1,'THE WINDOW','CHISOS BASIN'),
    ('sotolTurn',84,255.86,-1,'SOTOL VISTA','SANTA ELENA  14.6 MI'),
    ('muleTurn',130,128,-1,'MULE EARS','TWIN PEAKS'),
    ('santaTurn',65,245,1,'SANTA ELENA','MESA DE ANGUILA'),
    ('bank',197,250,1,'RIO GRANDE','TERLINGUA CREEK'),
]

def wayside(g,p,key,s,angle,sign,title,note):
    r=p.area.by[key]
    yaw=np.radians(angle)
    origin=r.pos(s)
    view=Frame(g,origin,yaw)
    centre=view.p(sign*5,0,-7)
    centre[1]=float(p.field(centre[0],centre[2]))
    f=Frame(g,centre,yaw+sign*.18)
    # A photographed mountain profile is easy to invent incorrectly.
    # Draw the visible skyline on each sign from that sign's own station.
    angles=np.linspace(yaw-.52,yaw+.52,85)
    steps=np.geomspace(28,36000,275)
    xz=origin[[0,2]]+np.c_[np.sin(angles),-np.cos(angles)][:,None,:]*steps[None,:,None]
    height=ground(utm(xz))
    top=np.nanmax(np.arctan2(height-origin[1]-ORIGIN[2]-1.62,steps),axis=1)
    top=(top-top.min())/max(.002,np.ptp(top))
    def panel(x,low,hi,color,z):
        rect=np.stack([f.p(x,low,z),f.p(x,hi,z)],axis=1)
        g.static(grid(rect,color,9,normals=np.broadcast_to(f.ez,rect.shape)),end=110)
    x=np.linspace(-1.,1.,len(top))
    for side in [-1,1]:
        f.box(.822*side,.25,0,.117,2.37,.16,'5f4937')
        f.edge(.822*side,-.5,0,.122,1.87)
    f.box(0,1.256,0,2.224,1.05,.146,'4e3725',8)
    f.box(0,1.248,.084,2.097,.931,.039,'214342',8,end=302)
    f.box(0,1.799,.033,2.3,.108,.322,'91603d',8,end=310)
    panel(x,.85,1.31,'ffdaa1',.108)
    panel(x,.85,.962+.321*top,'b25d3e',.114)
    panel(x,.85,.898+.124*np.roll(top,6),'5e6950',.120)
    label(f,title,0,1.58,.124,.139,1.89,end=126)
    label(f,note,0,1.379,.124,.082,1.85,'efb856',end=98)
    g.pads.append((centre[0],centre[2],3.96))
    # Low ashlar walls like the examples at Window View, with the
    # central gap open to the horizon and the sign to one side.
    if key in ('window','muleTurn','sotolTurn','santaTurn','villageTurn','chisos'):
        for i in (-1,1):
            pt=view.p(4.36*i,0,-9.8)
            base=float(p.field(pt[0],pt[2]))
            wall=Frame(g,np.array([pt[0],base,pt[2]]),yaw-.2*i)
            q=wall.p(np.arange(-1.55,1.56,.31),0,0)
            if p.area.gap(q[:,[0,2]]).min()<1.03:continue
            for row in range(5):
                n=5+row%2
                x=np.linspace(-1.48,1.48,n)
                for j,k in enumerate(x):
                    wall.box(k,-.661+.277*row,0,2.96/(n-1)-.018,.269,.584,
                             ['b99370','a88966','c8a573','cdaf8a'][(row*7+j)%4],5,end=349)
            wall.box(0,.643,0,3.75,.127,.675,'dcc197',5,end=364)
            g.solid(q,.327,.711,base=-1.67)
            g.pads.append((pt[0],pt[2],2.62))

def house(g,p,rec):
    x,z,w,d,yaw,h,lime,style=rec
    f=Frame(g,np.array([float(x),0.,z]),yaw)
    corners=np.array([f.p(i*w*.5,0,j*d*.5) for i in [-1,1] for j in [-1,1]])
    y=p.field(corners[:,0],corners[:,2])
    f.o[1]=np.percentile(y,73)
    depth=max(3.,float(f.o[1]-y.min()+.8))
    f.box(0,(h-depth)*.5,0,w,h+depth,d,lime,5)
    f.box(0,-.287,0,w+.5,.92,d+.5,'ab8157',5)
    if style=='flat':
        # Parapet and vigas on the adobe buildings.
        f.box(0,h,0,w+.18,.233,d+.15,'b47a4f',5)
        for side in (-1,1):
            f.box(0,h+.217,side*(d-.39)*.5,w,.454,.368,lime,5)
            f.box(side*(w-.39)*.5,h+.217,0,.368,.454,d,lime,5)
            t=np.arange(-w*.5+.86,w*.5-.54,1.72)
            f.box(t,h-.47,side*d*.5,.185,.214,.88,'6d4533',8,end=291)
    else:gable(f,w,d,h,d*.198,roof='ae5839' if style=='gable' else '81776e',wall=lime)
    for side in [-1,1]:
        for j,x0 in enumerate(np.arange(-w*.5+2,w*.5-1.1,3.15)):
            if abs(x0)<1.91:continue
            windows(f,x0,1.89,side*d*.5,1.38,1.43,(j+side)%4==1)
        f.box(0,1.37,side*d*.5,2.11,2.78,.317,'524337')
        f.box(0,1.94,side*(d*.5+.19),1.46,1.17,.083,'26424c',11)
    t=np.arange(-w*.483,w*.493,2.49)
    f.box(0,2.923,d*.5+1.46,w+.61,.206,3.34,'803f2e',8)
    f.box(t,.442,d*.5+2.77,.179,5.,.184,'654133',8,end=742)
    f.box(t,2.59,d*.5+2.77,.409,.22,.362,'a57544',8,end=302)
    f.box(0,-.463,d*.5+1.4,w+.38,1.,3.41,'c6a782',5)
    # The porch posts and the footprint are physical. Keep the measured
    # grade at the edge of the game buildings rather than a raised slab.
    for side in [-1,1]:
        for axis in [0,1]:
            coords=np.arange(-[w,d][axis]*.5,[w,d][axis]*.5+.1,.93)
            edge=side*([d,w][axis]*.5-.32)
            q=f.p(coords if not axis else edge,-depth,coords if axis else edge)
            g.solid(q,.667,h+depth+1)
    g.solid(f.p(t,-2,d*.5+2.77),.16,5.)
    g.pads.append((x,z,float(np.hypot(w,d)*.52+2.7)))

def install(g,p):
    for spec in BOARDS:wayside(g,p,*spec)
    for item in HOUSES:house(g,p,item)
    for key,at,side in [('campEnd',182,-1),('cottonEnd',245,1),('santaEnd',89,1),
                         ('boquillasEnd',29,-1),('dugout',570,1)]:
        r=p.area.by[key]
        o=r.pos(at,12.*side)
        o[1]=float(p.field(o[0],o[2]))
        f=Frame(g,o,r.bearing(at)+np.pi*side/2)
        if p.area.gap(o[[0,2]])<6:continue
        shelter(f,6.,3.68,2.9,1.03)
        g.pads.append((o[0],o[2],6.2))

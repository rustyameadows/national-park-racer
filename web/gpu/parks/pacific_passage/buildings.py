"""Authored structures registered to the field study, in local survey metres.

The 2023 pra-reserve, pra-barns and pra-casey sheets fix group locations
and approximate roof directions. Facades, details, plantings and collision
profiles are visual interpretations. No building interiors are implied.
"""
import numpy as np
from math import sin,cos,pi,ceil
from geometry import column,join,grid,place,transform
from country import smooth

PALE='e6dfc9'
TRIM='d1c598'
BLACK='252f32'
SASH='36535d'
STRAW='b6915d'
WOOD='897555'
RED='9f4131'
DARK='512f27'
PAINT='d4dad3'
SLATE='586169'
TIN='9da5a3'
RUST='a7472e'

class House:
    def __init__(self,g,p,x,z,degrees,y=None):
        self.g,self.p=g,p
        self.at=np.array([x,float(p.field(x,z)) if y is None else y,z])
        self.yaw=a=np.radians(degrees)
        self.axis=np.array([[cos(a),0,sin(a)],[0,1,0],[-sin(a),0,cos(a)]])
    def loc(self,point):
        return np.asarray(point)@self.axis+self.at
    def box(self,point,size,color,kind=8,end=0):
        self.g.box(self.loc(point),size,color,self.yaw,kind,end=end)
    def rail(self,a,b,width,col,depth=None,kind=8,end=0):
        self.g.beam(self.loc(a),self.loc(b),width,col,depth,kind,end=end)
    def patch(self,points,color,kind=8,end=0):
        self.g.static(grid(self.loc(points),color,kind),end=end)
    def round(self,pos,profile,color,sides=18,kind=8,end=0):
        shape=column(profile,sides,kind,color)
        self.g.static(transform(shape,place(self.loc(pos),angle=self.yaw)),end=end)
    def foot(self,x,z,w,d,h,margin=1.4):
        u,v=self.loc([x,0,z])[[0,2]]
        self.g.pads.append((u,v,.5*np.hypot(w,d)+margin))
        # Fill the perimeter with overlapping contacts. Individual
        # cylinders are smaller than the wall at each corner.
        r=min(w*.274,d*.274,1.57)
        dx=w*.5-r;dz=d*.5-r
        X,Z=np.meshgrid(np.linspace(-dx,dx,ceil(dx/(.72*r))+1),
                        np.linspace(-dz,dz,ceil(dz/(.72*r))+1))
        wall=(abs(X)>dx-.1)|(abs(Z)>dz-.1)
        pts=self.loc(np.stack([X,X*0,Z],-1)[wall]+[x,0,z])
        self.g.solid(pts,r,h,base=-3.6)
    def gable(self,x,z,y,width,length,rise,tile=SLATE,color=PAINT,edge=.47,detail=185):
        # The ridge runs along local Z. Fascia, rake and eaves are
        # separate so they remain legible in a grazing road view.
        d=length*.5
        w=width*.5
        a=w+edge
        b=d+edge
        low=y-edge*rise/w
        peak=y+rise
        self.rail([x,peak+.027,z-b],[x,peak+.027,z+b],.205,tile,.184)
        for u in [-1,1]:
            X=x+a*u
            self.patch([[[X,low,z-b],[x,peak,z-b]],[[X,low,z+b],[x,peak,z+b]]],tile)
            self.rail([X,low-.075,z-b],[X,low-.075,z+b],.138,color,.19)
            if detail:
                p=np.linspace(z-b+.04,z+b-.04,max(3,ceil(length/.68)))
                self.rail(np.c_[p*0+X,p*0+low+.024,p],np.c_[p*0+x,p*0+peak+.024,p],
                          .034,tile,.072,end=detail)
            Z=z+d*u
            self.patch([[[x-w,y-.21,Z],[x+w,y-.21,Z]],[[x-.01,peak,Z],[x+.01,peak,Z]]],color)
            for side in [-1,1]:
                q=Z+edge*u
                self.rail([x+a*side,low-.073,q],[x,peak-.067,q],.136,PALE,.173,end=620)
    def window(self,x,z,base,w,h):
        self.box([x,base+.5*h,z],[w+.19,h+.22,.073],BLACK,end=708)
        self.box([x,base+.5*h,z],[w,h,.113],SASH,end=694)
        self.box([x,base+.5*h,z],[w,.044,.132],BLACK,end=232)
        self.box([x,base,z],[w+.37,.135,.246],TRIM,5,end=529)
        self.box([x,base+h,z],[w+.39,.164,.223],TRIM,5,end=529)


def barn(g,p,x,z,angle,width,length,h,color,roof,doors=True):
    f=House(g,p,x,z,angle)
    f.foot(0,0,width,length,h,3.5)
    f.box([0,.5*h-1.42,0],[width,h+2.84,length],color)
    f.box([0,-1.45,0],[width+.243,3.53,length+.22],'827667',5)
    f.gable(0,0,h,width,length,.224*width,roof,color)
    w=width*.5
    d=length*.5
    for j in [-1,1]:
        for i in [-1,1]:
            f.box([w*i,h*.5-.61,d*j],[.145,h+1.22,.144],PALE,end=715)
        if doors:
            f.box([0,h*.39,j*(d+.042)],[w+.411,h*.78,.155],PALE,end=904)
            f.box([0,h*.355,j*(d+.113)],[w,h*.71,.096],DARK,end=875)
            f.box([0,h+1,j*d],[w*.32,1.37,.221],SASH,end=668)
            for i in [-1,1]:
                f.rail([-.48*w*i,.3,j*(d+.212)],[.48*w*i,h*.69,j*(d+.213)],.117,TRIM,end=395)
            n=max(4,round(length/5))
            Z=np.linspace(-d+2.3,d-2.3,n)
            f.box(np.c_[Z*0+j*w,Z*0+.687*h,Z],[.21,.221*h,1.65],SASH,end=664)
            f.box([j*w,.473*h,0],[.149,.19,length],TRIM,end=473)
        else:
            for u in [-.57,.57]:f.window(u*w,j*d,1.19,1.31,1.56)
            f.box([0,1.19,j*d],[1.27,2.49,.223],BLACK,end=510)
            f.box([w*.56,h+width*.126,-d*.26],[.611,2.79,.663],DARK)


# Approximate centres and long axes traced in the reserve and Engle
# sheets. Width, colours, heights and all secondary pieces are authored.
FARMS=[
    # Cook Road and the northeast edge of the diagonal fields
    (-220,615,126,12,42,6.1,PAINT,TIN),
    (-233,633,126,9,38,5.2,WOOD,SLATE),
    (-276,577,126,9,15,5.6,PALE,SLATE,False),
    (-311,638,126,11,17,4,PALE,DARK,False),
    (-206,687,126,19,48,7.5,RED,TIN),
    (-224,710,126,13,41,5.3,WOOD,TIN),
    (-154,753,126,23,53,7.9,RED,SLATE),
    (-253,751,126,9,42,4.9,PALE,SLATE),
    (-299,480,128,12,20,5.7,PALE,RED,False),
    (-336,454,124,10,14,5.1,'718885',SLATE,False),
    # West and east of the north-south straight
    (292,930,-1,15,38,6.5,RED,TIN),
    (389,1376,66,11,29,4.81,WOOD,'857773'),
    (389,1409,67,12,31,5.3,RED,SLATE),
    (358,1432,1,13,19,5.7,PALE,SLATE,False),
    (287,1003,0,12,18,5,WOOD,TIN,False),
    (345,1046,0,10,21,5,'84969b',SLATE,False),
    (364,1031,92,9,13,4,RED,'99a1a2'),
    # The turn at Hill Road, above the cut to the beach
    (206,2291,-1,12,30,5.8,RED,'c5cecf'),
    (230,2462,91,11,21,4.7,PALE,SLATE,False),
    (297,2478,-1,13,33,7.24,'985440','9e9482'),
    (221,2509,-1,9,15,4.63,PALE,'657777',False),
    (214,2418,92,6,9,3.04,WOOD,TIN),
    # Edge of Coupeville
    (31,77,3,23,26,6.38,PALE,TIN),
    (-72,146,92,13,25,5.4,RED,TIN),
    (283,458,93,14,26,6.8,RED,'687882'),
    (244,266,91,11,21,4.7,PALE,SLATE,False),
    (199,141,0,36,59,6.41,'9e977f',TIN),
    (268,141,0,32,43,6.75,'968e75',SLATE),
    (410,173,91,24,55,7.38,PALE,SLATE),
    (422,350,0,12,21,5.8,'83895e',TIN,False),
    (350,302,91,9,21,5.4,PAINT,SLATE,False)
]


def silo(g,p,x,z,w,h):
    f=House(g,p,x,z,0)
    f.g.pads.append((x,z,w+2.5))
    g.solid(f.at,w,h,base=-2.6)
    f.round([0,0,0],[(-3,w),(h,w),(h+.36*w,.959*w),(h+.68*w,.51*w),
                     (h+.816*w,.052)],'bab7a8')
    for level in np.arange(1.,h,2.4):
        f.round([0,0,0],[(level,w+.028),(level+.091,w+.028)],SLATE,end=746)
    f.rail([w,0,0],[w,h+.44,0],.27,'868173',end=739)


def fence(g,p,path,rails=2,pale=False):
    # A wire fence follows the land but leaves the field drives open.
    # Posts are individual contacts, spaces between the rails remain open.
    path=np.array(path)
    tint=PALE if pale else '776347'
    for i,(a,b) in enumerate(zip(path,path[1:])):
        q=np.linspace(a,b,ceil(np.linalg.norm(b-a)/(3.08 if pale else 4.17))+1)
        v=np.c_[q[:,0],p.field(*q.T),q[:,1]]
        if p.area.gap(q).min()<1.42:
            raise ValueError(('fence inside a road',a,b,p.area.gap(q).min()))
        posts=v[int(i>0):]
        g.beam(posts-[0,.41,0],posts+[0,1.297,0],.152,tint,.145,end=1104)
        g.solid(posts,.132,1.32)
        for lift in np.linspace(.451,1.06,rails):
            g.beam(v[:-1]+[0,lift,0],v[1:]+[0,lift,0],.1 if pale else .056,
                   tint,.136 if pale else .076,end=876 if pale else 446)


def farms(g,p):
    for row in FARMS:barn(g,p,*row)
    silo(g,p,-243,732,3.61,16.35)
    silo(g,p,-235,738,3.11,12.85)
    silo(g,p,277,2459,3.8,14.83)
    silo(g,p,273,933,3.67,17.2)
    for path,pale in [
        ([(308,1146),(306,970),(253,970)],False),
        ([(309,895),(307,708)],True),
        ([(335,1322),(334,1114),(478,1113)],False),
        ([(333,1456),(337,1570),(524,1570)],True),
        ([(-330,628),(-422,752),(-534,901)],True),
        ([(-548,977),(-415,1071),(-293,1160)],False),
        ([(-471,1428),(-578,1348),(-689,1267)],False),
        ([(-279,545),(-227,580),(-128,651)],True),
        ([(200,2266),(282,2266),(288,2348)],True),
        ([(202,2405),(269,2407),(364,2406)],False),
        ([(168,2360),(-80,2357),(-161,2357)],False),
        ([(121,2386),(-95,2392),(-181,2392)],False),
        ([(335,430),(335,221)],False),
        ([(302,435),(305,291),(197,288)],True)]:
        fence(g,p,path,pale=pale)


def approach(g,p,points,width,tint='a18f72',kind=6):
    """A gravel drive laid over the visible field. Stop under the through road."""
    pts=np.asarray(points,float)
    s=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
    a=np.linspace(0,s[-1],ceil(s[-1]*.8)+1)
    q=np.column_stack([np.interp(a,s,k) for k in pts.T])
    v=np.gradient(q,axis=0)
    right=v[:,::-1]*[-1,1]/np.linalg.norm(v,axis=1,keepdims=True)
    span=np.linspace(-1,1,max(4,ceil(width)))
    plane=q[:,None,:]+span[None,:,None]*right[:,None,:]*.5*width
    h=p.field(*np.moveaxis(plane,-1,0))+.068
    g.pads.extend((x,z,width*.54) for x,z in q[::max(1,round(width*.43))])
    plot=np.stack([plane[:,:,0],h,plane[:,:,1]],axis=-1)
    plot[:,[0,-1],1]-=.142
    g.static(grid(plot,tint,kind))


def windbreak(g,p,begin,end,count,seed):
    rng=np.random.default_rng(seed)
    q=np.linspace(begin,end,count)+rng.uniform(-1.493,1.493,(count,2))
    # Keep the tree line off the driving surface and out of open doors.
    q=q[p.area.gap(q)>3.7]
    if not len(q):return
    k=len(q)
    h=rng.uniform(9.13,23.51,k)
    size=np.c_[h*.038,h/13.5,h*.039]
    pts=np.c_[q[:,0],p.field(*q.T)-.23,q[:,1]]
    tint=np.c_[rng.uniform(.29,.47,k),rng.uniform(.401,.535,k),rng.uniform(.117,.267,k)]
    g.group('tree-sycamore',place(pts,size,rng.uniform(0,6.28,k),tint,rng.random(k)))
    g.pads.extend((x,z,3.04) for x,z in q)
    g.solid(pts,h*.0168,h*.93)


def yards(g,p):
    for track,w in [
        ([(-319,583),(-276,609),(-248,626),(-193,667),(-111,727)],6.7),
        ([(-337,624),(-285,666),(-270,683),(-187,746)],6.24),
        ([(-189,651),(-193,667),(-223,714),(-247,745)],9.85),
        ([(321,968),(301,968),(283,958),(269,948),(243,918)],5.83),
        ([(321,1421),(346,1414),(379,1419),(415,1397),(409,1363)],5.75),
        ([(321,1017),(293,1017),(259,996)],4.1),
        ([(321,1078),(357,1078),(379,1052)],4.85),
        ([(188,2439),(223,2442),(275,2436),(298,2446),(302,2459)],6.26),
        ([(185,2504),(202,2505),(224,2490),(222,2440)],4.8),
        ([(186,2311),(204,2315),(230,2313)],4.95),
        ([(322,483),(284,484),(245,467)],6.1),
        ([(314,226),(246,231),(221,214),(208,163)],6.05)]:
        approach(g,p,track,w)
    for i,(a,b,n) in enumerate([
        ((-320,602),(-272,639),9),((-327,636),(-305,674),7),
        ((-275,670),(-249,691),7),((-255,653),(-235,662),5),
        ((-173,604),(-107,649),10),((318,2514),(234,2525),13),
        ((218,2530),(217,2563),5),((338,1368),(395,1353),9),
        ((415,1444),(365,1451),7),((-114,123),(-109,182),10),
        ((294,175),(295,259),12),((-312,996),(-206,1072),14)]):
        windbreak(g,p,a,b,n,6703+i)


def admiralty(g,p):
    # 1903 light, out of service since 1922. No rotating beacon at night.
    # The tower and gallery use the oblique view on plate evt8 and the
    # bearing of the roof and footpath on pra-casey. Trim is interpreted.
    f=House(g,p,721,5272,-27)
    ivory='f7eee1'
    stucco='eee5d6'
    footing='aca795'
    barrel='262d38'
    tile='b04430'
    f.g.pads.append((721,5272,23.6))
    # Two-storey keeper's quarters with intersecting red tile gables.
    for x,z,w,d,h,a in [(3.41,0,6.2,9.34,8.18,.394),(-1.39,-1.11,3.46,6.86,7.31,.318)]:
        f.box([x,h*.5,z],[w,h,d],ivory,5)
        f.box([x,-.867,z],[w+.15,4.09,d+.172],footing,5)
        f.box([x,1.186,z],[w+.25,.162,d+.26],stucco,5)
        f.box([x,4.712,z],[w+.155,.157,d+.149],stucco,5)
        f.gable(x,z,h,w,d,a*w,tile,stucco)
        f.foot(x,z,w,d,h)
    for z in [-4.68,4.68]:
        for x in (2.146,4.52):
            f.window(x,z,5.35,.849,1.816)
        f.window(3.44,z,1.994,1.846,2.03)
        f.window(3.44,z,8.146,.54,.807)
    for z in (-3.,-.32,2.62):
        for h in (2.,5.38):f.box([6.51,h+.82,z],[.116,1.653,.944],SASH)
    f.box([-.959,8.06,-2.165],[.563,2.8,.84],stucco,5)
    f.box([-.959,9.44,-2.165],[.751,.235,.98],tile,5)
    f.rail([3.42,10.43,4.677],[3.42,11.42,4.677],.04,BLACK)
    # Porched connector, stair and arched entry to the tower.
    f.box([-4.23,1.41,.68],[4.8,5.1,5.09],stucco,5)
    f.box([-4.23,.41,.68],[4.863,1.66,5.16],footing,5)
    f.foot(-4.23,.68,4.8,5.09,3.95)
    f.window(-4.81,3.225,1.842,.56,1.37)
    f.box([-.88,2.489,2.336],[1.191,2.582,.163],BLACK)
    f.box([-1.84,1.105,3.557],[4.6,.228,2.493],footing,5)
    f.patch([[[-6.231,4.85,1.44],[.34,4.85,1.44]],[[-6.231,3.986,4.801],[.34,3.986,4.801]]],tile)
    f.box([-2.864,3.974,4.747],[6.813,.101,.18],DARK)
    for x in [-3.48,-1.662,.157]:
        f.box([x,2.605,4.551],[.148,2.82,.148],barrel)
    for x in [-2.572,-.75]:
        a=np.linspace(0,np.pi,12)
        q=np.c_[x+.926*np.cos(a),2.879+.846*np.sin(a),0*a+4.55]
        f.rail(q[1:],q[:-1],.112,barrel,end=513)
    for i in range(8):
        f.box([-.77,.514-.166*i,4.733+i*.287],[1.93,1.32,.306],footing,5)
    for x in [-1.73,.181]:
        f.rail([x,2.031,4.6],[x,.993,6.841],.078,BLACK)
        f.rail([x,.03,6.841],[x,.993,6.841],.071,BLACK)
    f.window(-1.28,2.323,5.041,.747,1.782)
    f.box([-.88,2.309,2.473],[.94,1.924,.12],'5d4131',end=370)
    f.box([-.88,2.811,2.554],[.687,.783,.052],SASH,end=370)
    f.rail([-1.66,1.94,4.605],[-3.48,1.94,4.605],.077,barrel,end=474)
    for x in np.linspace(-3.415,-1.76,11):
        f.rail([x,1.212,4.605],[x,1.99,4.605],.043,barrel,end=214)
    for x in [2.141,3.421,4.7]:
        f.box([x,3.074,4.775],[.069,1.924,.058],barrel,end=254)
    for sign in (-1,1):
        for j in range(4):
            a=j*.793
            q=4.695
            f.rail([3.41+sign*a,10.649-a*.784,q],
                   [3.41+sign*(a+.793),10.03-a*.784,q],.098,'656965',.181,end=537)
            f.box([3.41+sign*a,10.68-a*.784,q],[.201,.23,.24],'726d63',5,end=446)
    # Short runs of white pickets either side of the stair. Keep both
    # the public walk and the entrance between them clear.
    for left,right in [(-9.46,-2.064),(.447,7.061)]:
        u=np.linspace(left,right,ceil((right-left)/.174)+1)
        stems=np.c_[u,u*0,5.918+u*0]
        W=f.loc(stems)
        y=p.field(W[:,0],W[:,2])-f.at[1]
        yy=y.copy()
        for i in range(2):yy=np.convolve(np.pad(yy,(1,1),mode='edge'),[.25,.5,.25],mode='valid')
        stems[:,1]=yy
        f.rail(stems-[0,.14,0],stems+[0,.739,0],.104,ivory,.052,end=416)
        f.rail(stems+[0,.741,0],stems+[0,.833,0],.063,ivory,.041,end=148)
        for h in [.211,.584]:
            f.rail(stems[1:]+[0,h,0],stems[:-1]+[0,h,0],.051,stucco,.055,end=328)
        g.solid(f.loc(stems[::3]),.158,.742)
    path=f.loc([[8,0,7],[3,0,7],[-.81,0,7.3],[-7,0,7.2],[-12,0,7.35]])[:,[0,2]]
    approach(g,p,path,3.08,'c2af90')
    # White cylindrical tower and projecting iron gallery.
    tower=(-6.65,0,1.31)
    f.round(tower,[(-2.8,2.067),(1.1,2.067)],footing,32,5)
    f.round(tower,[(1.05,2.176),(1.38,2.147),(1.774,1.98),(7.46,1.895),
                   (7.66,2.015),(7.88,2.043)],ivory,32,5)
    g.solid(f.loc(tower),2.08,9.4,base=-2.)
    f.round(tower,[(7.848,2.37),(8.095,2.37),(8.174,1.638),(9.,1.578)],barrel,32)
    f.round(tower,[(8.999,1.497),(9.958,1.497)],'517181')
    f.round(tower,[(9.946,1.681),(10.125,1.681),(10.804,.262),(11.062,.21),
                   (11.27,.085),(11.86,.029)],barrel,24)
    for sides,y,h,r in [(20,8.04,1.046,2.29),(12,8.976,1.042,1.499)]:
        a=np.linspace(0,np.pi*2,sides+1)
        t=np.c_[r*np.cos(a)-6.65,0*a+y,r*np.sin(a)+1.31]
        f.rail(t[:-1],t[:-1]+[0,h,0],.055,barrel)
        for level in (.37,.96) if sides==20 else (1.,):
            q=t+[0,h*level,0]
            f.rail(q[1:],q[:-1],.056,barrel)
    for base in [2.052,5.294]:f.window(-6.65,3.277,base,.462,1.49)


def battery(g,p):
    # Footprint and semicircular emplacements visible across the open
    # parade ground. Below the grass revetment only the outside is modelled.
    for x,z,angle,bays in [(690,5329,-25,2),(922,5743,-28,5)]:
        f=House(g,p,x,z,angle)
        length=bays*29.7+9.4
        h=4.11 if bays==2 else 5.64
        # In reversed depth even a pair of perfectly flat coincident
        # triangles can trade places as the camera pans. The foundation
        # ends inside the cap. The round platform steps above both.
        f.foot(2,0,15,length,h+.12)
        f.box([2.82,h*.5-3.16,0],[12.8,h+5.68,length],'827c68',5)
        f.box([3.11,h-.27,0],[13.31,.54,length+.33],'a19983',5)
        f.box([8.97,h+.34,0],[1.16,1.18,length],'716f64',5)
        for s in np.arange(bays)*29.7-(bays-1)*14.85:
            f.round([-3.,0,s],[(-5.6,8.91),(h-.19,8.91),(h+.12,7.88),(h+.12,.01)],'aca38b',26,5)
            f.round([-3.,0,s],[(h+.06,4.2),(h+.82,4.2),(h+.87,.01)],SLATE,18)
            for k in (-1.,1.):f.box([9.35,h*.371,s+7.75*k],[.38,3.,2.6],BLACK)


def install(g,p):
    if p.area.zone=='pra':
        from village import main_street
        farms(g,p)
        yards(g,p)
        main_street(g,p)
        admiralty(g,p)
        battery(g,p)

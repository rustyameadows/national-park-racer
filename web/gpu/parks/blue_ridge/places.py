"""Landmarks for the four Blue Ridge stops.

GPS points and plan ties locate the buildings. Footprints, rooflines, colors
and furnishings are game interpretations. All solids share the render basis.
"""
import numpy as np
from scipy.spatial import cKDTree

from geometry import grid, place, poses, rgb, transform, join, sticks, plank
from survey import read, unit, rows

UP=np.array([0.,1.,0.])
PI=np.pi


class Frame:
    def __init__(self,g,center,yaw=0.):
        self.g=g
        self.o=np.asarray(center)
        self.yaw=yaw
        self.ex=np.array([np.cos(yaw),0,np.sin(yaw)])
        self.ez=np.cross(self.ex,UP)

    def p(self,x,y,z):
        return self.o+np.asarray(x)[...,None]*self.ex+np.asarray(y)[...,None]*UP+np.asarray(z)[...,None]*self.ez

    def box(self,x,y,z,w,h,d,tint,kind=8,end=0,mode=0):
        self.g.box(self.p(x,y,z),[w,h,d],tint,self.yaw,kind,end=end,mode=mode)

    def post(self,a,b,width,shade='80512f',depth=None,**opts):
        self.g.beam(self.p(*a),self.p(*b),width,shade,depth=depth,**opts)

    def edge(self,x,y,z,rad,height):
        self.g.solid(self.p(x,y,z),rad,height,base=-1.)


def gable(f,w,d,h,rise,roof='3a5450',wall='925630',eave=.56,mode=0):
    for sign in (-1,1):
        z=sign*(d*.5+eave)
        a=f.p(0,h+rise,0)
        b=f.p(0,h,z)
        normal=unit(np.cross(b-a,f.ex))*sign
        f.g.group('box20',poses((a+b)*.5,f.ex*(w+2*eave),normal*.155,b-a,roof),mode=mode)
        f.box(0,h-.056,z,w+2*eave+.07,.244,.17,'57392a',end=510,mode=mode)
        x=np.arange(-w*.5,w*.5,.78)
        f.post((x,h+rise+.087,0),(x,h+.087,z),.051,'263d3c',end=117,mode=mode)
        for end in (-1,1):
            x=end*(w*.5+eave)
            f.post((x,h+rise,0),(x,h,z),.18,'a26c36',end=380,mode=mode)
        x=sign*(w*.5-.02)
        panel=np.array([[f.p(x,h-.03,-d*.5),f.p(x,h-.03,d*.5)],
                        [f.p(x,h+rise-.04,0),f.p(x,h+rise-.04,.008)]])
        f.g.static(grid(panel,wall,8),mode=mode)
    f.box(0,h+rise+.05,0,w+2*eave+.12,.19,.28,'63412d',end=450,mode=mode)


def windows(f,x,y,z,w,h,lit=False):
    s=np.sign(z)
    f.box(x,y,z,w+.21,h+.21,.152,'e2bc81',end=465)
    f.box(x,y,z+s*.074,w,h,.07,'825029' if lit else '23373a',15 if lit else 11,end=500)
    f.box(x,y,z+s*.132,.078,h,.07,'51352a',end=224)
    f.box(x,y+.08,z+s*.132,w,.072,.07,'4d2c1d',end=224)
    f.box(x,y-h*.5-.082,z+s*.122,w+.3,.114,.295,'c68b51',end=167)


def shelter(f,w=12.,depth=5.,h=3.25,rise=1.31):
    gable(f,w,depth,h,rise,roof='5a4937')
    f.box(0,0,0,w+.78,.39,depth+.68,'aa9a7d',5)
    x=np.array([-w*.5+.19,w*.5-.19])
    for s in (-1,1):
        f.box(x,h*.5,depth*.45*s,.27,h,.27,'84442a')
        f.edge(x,0,depth*.45*s,.22,h)
        f.box(0,h-.14,depth*.45*s,w+.11,.31,.28,'764329')
        f.post((x,h-.8,depth*.45*s),(x*.78,h,depth*.45*s),.16,'956134')
    f.box(0,1.31,0,w*.59,1.85,.35,'59361f')
    f.box(0,1.48,.2,w*.52,1.25,.07,'ceac76')
    f.edge(np.linspace(-w*.265,w*.265,round(w)),0,0,.35,1.92)


def bench(f):
    for x in (-.8,.8):
        f.box(x,.2,0,.17,.68,.49,'56412d',end=180)
        f.box(x,.57,-.24,.114,1.08,.12,'68432b',end=180)
        f.edge(x,0,0,.23,.76)
    for y,z in [(.52,.124),(.52,-.112),(.80,-.24),(1.032,-.24)]:
        f.box(0,y,z,2.16,.092 if y==.52 else .208,.211 if y==.52 else .098,'ae7041',end=200)


def cabin(f,w=7.4,d=5.,stories=1,porch=1.35,country=True,chimney=True,roof='5d493a',wall='ae6d38',clear=True):
    h=.48+stories*2.86
    if clear:f.g.pads.append((f.o[0],f.o[2],max(w,d)*.51+3.))
    f.box(0,-1.59,0,w-.06,3.98,d-.18,'867461',5)
    f.box(0,h*.5,0,w-.16,h+.13,d-.18,wall)
    gable(f,w,d,h,1.5 if country else min(d*.23,2.36),roof,wall)
    x=np.arange(-w*.5+.44,w*.5,.78)
    z=np.arange(-d*.5+.34,d*.5,.67)
    for sign in (-1,1):
        f.edge(x,0,sign*(d*.5-.31),.44,h)
        f.edge(sign*(w*.5-.29),0,z,.45,h)
    if country:
        for j,h0 in enumerate(np.arange(.52,h,.242)):
            shade=['91532c','76442a','925b38','784729'][j%4]
            for sign in (-1,1):
                f.box(0,h0,sign*d*.49,w+.37,.177,.212,shade,end=175)
                f.box(sign*w*.49,h0+.091,0,.228,.184,d+.44,shade,end=175)
    else:
        for sign in (-1,1):
            f.box(x,.5*h,sign*d*.49,.06,h,.16,'734226',end=260)
        # Board and batten ends and paired lights facing the trail.
        for sign in (-1,1):
            side=Frame(f.g,f.p(sign*(w*.5-.035),0,0),f.yaw-sign*PI*.5)
            side.box(z,.5*h,0,.082,h,.13,'81482a',end=230)
            for j in range(stories):
                windows(side,np.array([-.26,.26])*d,1.86+2.86*j,.07,1.47,1.61)
            side.box(0,h-.09,.11,d+.37,.22,.19,'57392a')
            side.box(0,h+.55,.095,1.17,.54,.17,'563627',end=275)
            for y in [h+.39,h+.54,h+.69]:
                side.box(0,y,.21,1.12,.039,.09,'ad774e',end=149)
    door=-w*.268 if country else 0
    f.box(door,1.54,d*.5+.08,1.12,2.3,.17,'edc27a')
    f.box(door,1.5,d*.5+.16,.94,2.16,.11,'2b4843')
    f.box(door+.31,1.4,d*.5+.24,.087,.087,.065,'f5bf49',end=115)
    bays=max(2,round(w/3.1))
    x=np.linspace(-w*.5+w*.5/bays,w*.5-w*.5/bays,bays)
    for s in (-1,1):
        for j in range(stories):
            windows(f,x[(abs(x-door)>1.34) | (j>0) | (s==-1)],1.88+2.86*j,s*d*.5,1.16 if country else 2.15,1.24 if country else 1.76)
    if porch:
        edge=d*.5+porch
        pts=np.linspace(-w*.5+.14,w*.5-.14,bays+1)
        f.box(pts,h*.5,edge-.11,.17,h,.17,'755132')
        for j in range(stories):
            level=.42+2.86*j
            f.box(0,level,d*.5+porch*.5,w+.22,.245,porch+.44,'956035')
            rail=np.arange(-w*.5+.21,w*.5,.39)
            if j:
                f.box(0,level+1.08,edge,w,.108,.18,'a96734',end=280)
            else:
                rail=rail[abs(rail-door)>1.03]
                for a,b in [(-w*.5,door-1.03),(door+1.03,w*.5)]:
                    f.box(.5*(a+b),level+1.08,edge,b-a,.108,.18,'a96734',end=280)
            f.box(rail,level+.56,edge,.073,1.,.075,'81552e',end=195)
        f.box(0,h-.13,d*.5+porch*.5,w+.84,.21,porch+.75,roof,20)
        f.edge(pts,0,edge-.11,.18,h)
        for j in range(4):
            f.box(door,.29-.19*j,edge+.195+.29*j,1.8,.37,.38,'99704c')
    if chimney:
        f.box(w*.49,h*.5,0,1.36,h+1.1,1.72,'8f7763',5)
        f.box(w*.49,h+.62,0,.91,3.85,1.09,'8d7c68',5)
        f.box(w*.49,h+2.45,0,1.11,.26,1.32,'654e43',5)
        for i in range(10):
            f.box(w*.541,i*.409+.57,0,.75,.386,1.74,'98836b' if i%2 else '7f6857',5,end=83)

def pad(g,p,x,z,yaw=0,add=0):
    h=float(p.field([x],[z])[0])
    return Frame(g,[x,h+add,z],yaw)


def mill(f,plate):
    cabin(f,w=9.6,d=6.,stories=2,porch=.62,chimney=False,roof='51483c',wall='8f5933')
    for j in range(2):
        f.box(np.linspace(-4.76,4.76,24),1.9+j*2.86,-3.05,.087,2.78,.12,'492d1f')
    # Rim, radial spokes, paired buckets, overshot flume and axle.
    # A single rotating mesh in axle coordinates. The flume, enclosure
    # and bearings stay fixed. The shadow pass uses the same local pivot.
    t=np.linspace(0,PI*2,37)
    y,z=2.02*np.cos(t),2.02*np.sin(t)
    beam=plank(25)
    parts=[]
    for x in (-.525,.525):
        rail=np.column_stack((np.full(len(t),x),y,z))
        for p in sticks(rail[:-1],rail[1:],.186,.186,'512d20'):
            parts.append(transform(beam,p[None]))
        for p in sticks(np.array([x,0.,0.]),rail[:-1:3],.105,.105,'8c4c20'):
            parts.append(transform(beam,p[None]))
    for j,theta in enumerate(t[:-1]):
        axis=np.array([1.,0.,0.])
        radial=np.array([0.,np.cos(theta),np.sin(theta)])
        tangent=np.cross(axis,radial)
        plankpose=poses(radial*2.,axis*1.16,radial*.29,tangent*.097,'9d5321' if j%2 else 'b86e32')
        parts.append(transform(beam,plankpose))
    f.g.models['millwheel']=[(join(parts),0.,710.)]
    f.g.group('millwheel',place(f.p(5.795,2.17,-.45),angle=f.yaw))
    f.post((4.6,2.17,-.45),(6.76,2.17,-.45),.36,'5c3925')
    f.box(5.79,4.49,-9.13,1.16,.13,17.91,'91653a')
    for x in (5.21,6.36):
        f.box(x,4.76,-9.13,.13,.61,17.91,'674529')
        f.box(x,1.86,np.arange(-17.33,-1.9,2.),.22,5.3,.24,'664428')
    f.box(5.79,4.67,-9.13,.99,.07,17.92,'3e8284',11)
    f.edge(5.71,.0,np.arange(-16,1.81,1),.82,4.8)
    q=np.stack([f.p(x,np.array([4.68,4.42,2.06,.16]),np.array([-.15,.65,1.82,2.1])) for x in (5.42,6.1)])
    f.g.static(grid(q,'7ebac2',23))
    # The flume empties into a timber-lined tailrace. Grade the drain
    # below the wheel, ending before it meets the approach footpath.
    f.box(5.77,.164,3.375,1.51,.069,8.01,'465549')
    for x in (4.99,6.56):
        f.box(x,.19,3.375,.149,.487,8.22,'604329')
        f.edge(x,.1,np.arange(2.63,7.49,.74),.18,.27)
    z=np.linspace(-.62,7.41,17)
    water=np.stack([f.p(x,.296-.0091*z,z) for x in (5.04,6.51)])
    f.g.static(grid(water,'347679',7))
    rng=np.random.default_rng(1834)
    for i in range(16):
        x=rng.uniform(5.22,6.26)
        t=np.linspace(0,1,7)
        q=np.stack([f.p(x+u,.252+np.sin(t*3.17)*rng.uniform(.084,.36),2.14+.74*t+.166*np.sin(i)) for u in (-.077,.077)])
        f.g.static(grid(q,'cfe3d0',23),end=143)
    for i in range(27):
        x=rng.choice([4.8,6.85])+rng.uniform(-.19,.13)
        z=rng.uniform(2.8,7.8)
        pt=f.p(x,.01,z)
        pt[1]=float(plate.field(pt[:1],pt[2:])[0])
        f.g.group('rock',place(pt,[.72,.54,.89],i,'827362'))


def lodge(g,p):
    # AP points from plan-fit.csv. The middle link is interpolated between
    # the two fitted roof centers, retaining the gap for the spring crossing.
    for row in rows('parkway/plan-fit.csv'):
        name=row['feature']
        if name not in ('restaurant','lodge-north','lodge-south','cabin'):continue
        x=float(row['AP_E_m'])-p.area.origin[0]
        z=p.area.origin[1]-float(row['AP_N_m'])
        if name=='restaurant':
            f=pad(g,p,x,z,.35,.16)
            cabin(f,31.,12.,2,2.03,False,True,'36483d','8e4c27')
            east=Frame(g,f.p(-6.5,0,7),f.yaw+PI*.5)
            cabin(east,12.,10.,2,0,False,False,'384d44','9a5b34')
            for k in (-1,1):
                q=f.p(k*12,0,10)
                bench(pad(g,p,q[0],q[2],f.yaw))
        if name.startswith('lodge-'):
            # Retain the photo centers. Open up the elbow toward the
            # dam so the extended verandah stays off the kart shoulder.
            south=name=='lodge-south'
            width=32. if south else 48.
            f=pad(g,p,x,z,.88 if south else 1.208)
            cabin(f,width,10.,2,1.94,False,False,'403b35','a46033')
            for side in (-1,1):
                f.box((width*.5-3)*side,3.21,4.84,1.63,6.88,2.17,'786953',5)
        if name=='cabin':
            cabin(pad(g,p,x,z,1.9))
    cabin(pad(g,p,135.,-46.,1.106),49.,10.,2,1.94,False,False,'393c34','9c542d')
    # The island is visible in the lake study from the northern approach.
    for x,z,shade in [(-10,-82,'d68224'),(-7,-89,'a34317'),(-5,-96,'616d2a')]:
        q=pad(g,p,x,z)
        g.group('treeMaple',place(q.o,[.71,.83,.71],z,shade))
        g.solid(q.o,.25,4)
    # The widened viewing deck projects from the actual boardwalk.
    r=p.area.main
    d=1439.
    f=Frame(g,r.pos(d,r.half+2.08),r.bearing(d))
    f.box(0,-.104,0,4.85,.18,9.,'b27c46')
    for k in (-1,1):
        f.box(.41,.68,4.38*k,3.78,.129,.164,'90532f')
        f.box([2.22,-1.44],.12,4.38*k,.23,1.86,.22,'7f4526')
    f.box(2.26,.85,0,.21,.18,8.93,'996238')
    f.box(2.26,-.33,np.linspace(-4.32,4.32,7),.15,2.43,.15,'693621')
    g.pads.append((f.o[0],f.o[2],9.))
    f.edge(2.23,0,np.linspace(-4.37,4.37,16),.23,.9)
    for side in (-4.38,4.38):
        f.edge(np.linspace(-1.44,2.18,8),0,side,.23,.9)
    p.platform=f.p(0.,0.,np.arange(-3.5,3.55,.5))


def summit_rocks(g,p):
    # Broken granite at the end of the surveyed Sharp Top trail. Preserve a
    # north-facing gap between the flanks for the reverse view to the lake.
    from scipy.spatial import cKDTree
    r=next(r for r in p.area.roads if r.name=='Summit rocks')
    path=cKDTree(r.p)
    rng=np.random.default_rng(9172)
    slabs=[(16.6,1416.,413.5,4.42),(18.2,1415.,414.1,3.68),
           (18.1,1406.,413.3,4.64),(27.,1411.3,413.9,3.94),
           (27.2,1415.,414.6,5.73),(13.4,1403.5,413.37,6.54),
           (25.5,1407.3,412.8,3.48),(15.,1406.,413.95,4.)]
    for x,z,h,w in slabs:
        y=float(p.field([x],[z])[0])
        g.pads.append((x,z,w*.55))
        for j in range(3):
            dx,dz=rng.uniform(-.48,.48,2)
            ht=.76 if j==2 else max(1.26,(h-y)*.94)
            width=w*(1.1-.18*j)
            gap=path.query([x+dx,z+dz])[0]-r.half-.36
            radius=min(gap,width*.49)
            cy=h-.42*ht-(2-j)*.51
            q=np.array([x+dx,cy,z+dz])
            g.group('rock',place(q,[2.23*radius,ht,radius*1.89],rng.uniform(-.5,.25),
                                   ['635c54','887c69','a59b85'][j]))
            g.solid(q,radius*.94,ht*.57,base=-ht*.68)
        # Root small fans of mountain laurel in the lower seams, below
        # the sightline to the marker, and leave the outer lip bare.
        for off in (-.76,.84):
            q=np.array([x+off,h-1.16,z+.34])
            if z>1413 and path.query(q[[0,2]])[0]>r.half+1.59:
                g.group('rhodo',place(q,[.67,.41,.71],x,'72732e'))


def buildings(g,p):
    a=p.area
    if a.name=='peaks':
        lodge(g,p)
        summit_rocks(g,p)
    if a.name=='linn':
        from signs import label
        center=pad(g,p,-483,718,-2.84,.89)
        cabin(center,18.,7.4,1,1.,False,True,'5b4c3b')
        center.box(0,3.22,5.14,4.48,.73,.155,'f5c284')
        center.box(0,3.22,5.218,4.4,.65,.053,'25473b')
        label(center,'LINN COVE',0,3.22,5.255,.362,4.12,'fff0bd')
        for r in a.roads:
            if r.name not in ('Beacon Heights','Rough Ridge'):continue
            # These two NPS spurs loop back onto the Parkway at both ends.
            s=r.axis[-1]*.5
            q=r.pos(s,-5.4)
            bench(pad(g,p,q[0],q[2],r.bearing(s)+PI*.5))
            g.pads.append((q[0],q[2],3.))
    if a.code!='SMKY':return
    d=read('smokies/observations.json')
    for code,rec in d.items():
        if not code.startswith(('HO','VC')):continue
        x,z=(np.array(rec['en'])-a.origin[:2])*[1,-1]
        if not (p.x<x<p.X and p.z<z<p.Z):continue
        # The shelter's point is the entrance to the parking area. Keep
        # the spawn clear in the expanded turning bay. Two small buildings
        # are set back from their point to clear the converted trail tread.
        adjust={'VC6':(-1.6,8.25,.21+PI),'HO45':(-3.8,.62,-1.67),'HO246':(2.2,.32,1.84)}
        u,v,angle=adjust.get(code,(0,0,{'HO43':-2.4,'HO33':1.09,'HO11':-.88,'HO216':-1.41,
                'HO32':-1.24,'VC3':2.19,'VC4':1.76}.get(code,.46)))
        f=pad(g,p,x+u,z+v,angle)
        if code=='HO216':mill(f,p)
        elif code=='VC6':
            shelter(f,8.3,4.3)
            from signs import label
            label(f,'CADES COVE',0,1.77,.242,.32,3.8,'21483b')
            label(f,'LOOP ROAD',0,1.33,.242,.196,3.08,'6f3219')
            label(f,'John Oliver   •   Cable Mill',0,1.009,.242,.12,3.78,'21483b')
            g.pads.append((f.o[0],f.o[2],8.))
        elif code in ('VC3','VC4'):
            cabin(f,26.,9.,1,1.,False,True,'3f5144','9b5832')
        elif code=='HO255':
            cabin(f,10.2,7.,2,0,True,False)
        elif code=='HO246' or code=='HO254':
            cabin(f,4.8,3.9,1,0,True,False)
        else:
            cabin(f,6.05,4.55,1,.86 if code!='HO43' else 1.21)
        if code in ('HO43','HO45','HO216','HO11','HO32','HO33'):
            g.pads.append((x,z,21. if code!='HO216' else 26.))

"""Three open race stages and three independent Explore networks.

All source chains are preserved in fieldwork. Here grade corrections and
positions are in metres, x east, z south. An open stage has a measured
apron before its start and runout after the line. There is no connecting
road from a rim, dune or valley exit back to the starting grid.
"""
from dataclasses import dataclass
import numpy as np
from scipy.ndimage import gaussian_filter1d as blur
from shapely.geometry import LineString,Polygon
from desert_survey import Desert, REGIONS, SCALE

def lengths(p):
    return np.r_[0.,np.cumsum(np.hypot(*np.diff(p[:,:2],axis=0).T))]

def at(p,u):
    t=lengths(p)
    return np.stack([np.interp(u,t,c)for c in p.T],axis=-1)

def evenly(p,ds=2.5):
    d=lengths(p)[-1]
    return at(p,np.linspace(0.,d,int(np.ceil(d/ds))+1))

def fillet(p,r=3.,ds=2.5):
    p=np.asarray(p,dtype=float)
    q=evenly(p,1.)
    u=lengths(q)
    y=blur(q,r,axis=0,mode='nearest')
    y+=(q[0]-y[0])*np.clip(1-u[:,None]/(r*2.4),0,1)
    y+=(q[-1]-y[-1])*np.clip(1-(u[-1]-u[:,None])/(r*2.4),0,1)
    return evenly(y,ds)

def rights(p):
    d=np.gradient(p,axis=0)
    return d[:,::-1]*[-1,1]/np.maximum(1e-7,np.linalg.norm(d,axis=1))[:,None]

def shift(p,knots):
    # Lateral corrections from the aerial contact strips. A moving sun
    # shadow, the dark vault pad and vehicles are poor centreline proxies.
    t,u=np.array(knots).T
    return p+rights(blur(p,3.,axis=0,mode='nearest'))*np.interp(lengths(p),t,u)[:,None]

def registered(p,s,knots=None,*,spur=False):
    """Return a sliceable chain at original (inventory) stationing.

    Each control gives a displacement of the corresponding ground point.
    Apply that displacement to the intervening curve, including its bends.
    Blend only at the ends of the short measured windows, never across a
    valley between disjoint strips. The old inventory remains untouched.
    """
    source=lengths(p)
    windows=s.source('registration.json')['windows']
    groups=[np.array(w['fit']) for key,w in windows.items() if (key=='spur')==spur]
    def sample(a,b=None):
        lo=source[a]
        hi=source[-1 if b is None else b]
        u=np.linspace(lo,hi,int(np.ceil((hi-lo)/1.16))+1)
        q=at(p,u)
        move=np.zeros_like(q)
        if knots:
            x,y=np.array(knots).T
            move=rights(blur(q,4.,axis=0,mode='nearest'))*np.interp(u,x,y)[:,None]
        for marks in groups:
            t=marks[:,0]
            err=s.to_local(marks[:,2:4])-at(p,t)
            v=np.stack([np.interp(u,t,c) for c in err.T],axis=-1)
            fade=np.clip(1-np.maximum(t[0]-u,u-t[-1])/34.,0.,1.)
            move+=(v-move)*(fade*fade*(3-2*fade))[:,None]
        return q+move
    return sample

def spans(s):
    """Class 17 returns fit in a road frame. Keep the second crossing's
    skew, which is visible even at a distance looking up the wash.
    Heights here are relative to the region datum, including the wash.
    """
    if s.code!='AMBO':return []
    edges=s.source('structures.json')['features']
    result=[]
    for key in ('XA02','XA21'):
        meta=edges[key]
        q=np.array(meta['corners_ENH_m'])
        p=s.to_local(q[:,:2])
        centre=np.mean(p,axis=0)
        d=p[1]+p[2]-p[3]-p[0]
        d/=np.linalg.norm(d)
        u,v=(p-centre).dot(np.stack((d,[-d[1],d[0]]),1)).T
        height,fall,camber=np.linalg.lstsq(np.stack((np.ones(4),u,v),1),q[:,2]-s.h,rcond=None)[0]
        half=np.mean(abs(u))
        skew=np.sum(u*v)/np.dot(v,v)
        base=meta['terrainCentre_ENH_m'][2]-s.h
        result.append(np.round([*centre,*d,height,fall,camber,half,skew,np.mean(abs(v)),base],7).tolist())
    return result

def align_66(s,p):
    q=evenly(p,1.4)
    for x,z,dx,dz,top,fall,camber,half,skew,width,bed in spans(s):
        u,v=(q-[x,z]).dot(np.array([[dx,-dz],[dz,dx]])).T
        f=np.clip(1.-(np.abs(u)-half-3.)/39.,0.,1.)
        f*=abs(v)<5.
        q-=np.outer(v*f*f*(3.-2.*f),[-dz,dx])
    return q

def surface(s,p,width,filter_m):
    # Keep short swales, avoid individual shrub/ditch returns. Elevation
    # is always absolute here, including the two below-sea-level ends.
    u=lengths(p)
    h=s.sample(p[:,None]+rights(p)[:,None]*np.array([-.42,0,.42])[None,:,None]*width)
    y=np.median(h,axis=1).astype(float)
    if s.code=='AMBO':
        # Both ditch crossings on National Trails Highway have roadway
        # over bare ground. Do not propagate the ravine into the pavement.
        for x,z,dx,dz,top,fall,camber,half,skew,w,bed in spans(s):
            a,b=(p-[x,z]).dot(np.array([[dx,-dz],[dz,dx]])).T
            f=np.clip((half+10.-np.abs(a-skew*b))/5.,0.,1.)*(abs(b)<4.)
            y+=(s.h+top+fall*a+camber*b-y)*f
    assert np.isfinite(y).all()
    t=blur(y,filter_m*(len(y)-1)/u[-1],mode='nearest')
    if s.code=='AMBO':
        for x,z,dx,dz,top,fall,camber,half,skew,w,bed in spans(s):
            a,b=(p-[x,z]).dot(np.array([[dx,-dz],[dz,dx]])).T
            f=np.clip((half+7.-np.abs(a-skew*b))/4.,0.,1.)*(abs(b)<4.)
            t+=(s.h+top+fall*a+camber*b-t)*f
    return t

@dataclass
class Line:
    name:str
    kind:int
    p:np.ndarray
    h:np.ndarray
    half:float=0.
    def __post_init__(self):
        self.d=lengths(self.p)
        self.length=self.d[-1]
        assert np.isfinite(self.h).all() and np.all(np.diff(self.d)>.09),self.name
    def nearest(self,q):
        return int(np.linalg.norm(self.p-q,axis=1).argmin())

# The white asphalt/tan fan contrast on the 2024 sheets is clearest on
# the two open approaches. At the knife cut it lies in deep shadow.
PALETTE=[
 (0,0),(80,1.38),(399,1.88),(654,2.31),(820,1.98),(980,.73),
 (1250,.47),(1500,1.48),(1660,1.38),(1890,0),(2140,.31),(2350,1.77),
 (2620,2.11),(2800,1.55),(2970,1.84),(3250,1.56),(3490,1.96),(3790,1.84),
 (3910,1.65),(4070,.12),(4270,-.17),(4500,1.41),(4740,1.88),(4860,.96),
 (4980,-.25),(5110,-.15),(5300,-.51),(5410,.33),(5580,1.65),(5720,-.13),
 (5900,1.12),(6130,.1),(6470,-.12),(6650,.18),(6990,.29),(7150,.76),
 (7460,-.12),(7740,-.35),(8150,-.63),(8320,.02),(8580,-.7),(8870,-1.94),
 (8970,-1.83),(9060,-1.13),(9100,.26),(9240,1.69),(9600,1.72),(9950,1.13),
 (10170,1.44),(10440,.6),(10580,.75),(10870,-.42),(11000,-.3),(11150,.36),
 (11260,-.91),(11520,-1.49),(11760,-.54),(11980,.23),(12170,-1.02),
 (12480,-1.24),(12680,-.38),(12900,-1.17),(13140,-.78),(13440,-1.2),
 (13640,-.81),(13980,-1.06),(14100,-.93),(14193,0)]
DUNES=[(0,-1.1),(230,-1.78),(560,-1.87),(710,-2.33),(800,-2.04),
       (925,-1.67),(1150,-1.34),(1320,-1.61),(1360,-.72),(1378,0)]
NAMES={'AMBO':'The Crater','KELS':'The Dunes','ARTD':'Artists Drive'}
SUN={'AMBO':[.83,.609,.94],'KELS':[-.916,.363,.326],'ARTD':[-1.,.618,.422]}

class Itinerary:
    def __init__(self,s):
        self.s=s
        self.trace=s.to_local(s.source('stage.json')['EN_m'])
        self.records=s.source('inventory.json')['features']
        self.extent=Polygon(s.mask)
        self.lines=[]
        self.events=[]
        self.rails=[]
        getattr(self,s.name)()
    def refs(self,*ids):
        parts=[]
        for n in ids:
            line=self.s.to_local(self.records[str(abs(n))]['EN_m'])
            if n<0:line=line[::-1]
            if parts and np.linalg.norm(parts[-1][-1]-line[0])>3.0:raise ValueError(ids)
            parts.append(line)
        return np.vstack(parts)
    def clip(self,p):
        # Include a little visible approach past a game boundary.
        v=self.extent.buffer(192).intersection(LineString(p))
        if v.geom_type=='MultiLineString':v=max(v.geoms,key=lambda t:t.length)
        return np.array(v.coords)
    def add(self,name,kind,p,r=3.,ds=2.8,half=0.,stick=None):
        p=np.round(fillet(p,r,ds),1)
        h=surface(self.s,p,1.1 if kind<=2 else 2.47,1.9 if kind<2 else 4.62)
        road=Line(name,kind,p,h,half)
        if stick:
            for idx,target in stick:
                pt=p[idx]
                j=target.nearest(pt)
                if np.linalg.norm(pt-target.p[j])>4.:raise ValueError((name,target.name,pt,target.p[j]))
                # Match the exact interpolated deck at a spur or junction.
                s=LineString(target.p).project(__import__('shapely').Point(pt))
                dz=np.interp(s,target.d,target.h)-h[idx]
                h+=dz*np.maximum(0.,1.-np.abs(road.d-road.d[idx])/23.)
        self.lines.append(road)
        return road
    def stage(self,p,lead,out,splits,widths,license):
        # The stage line is also the wheel plane for the GPU renderer. The
        # one decimetre wire path is the sole horizontal quantization.
        q=np.round(evenly(p,1.6),1)
        h=surface(self.s,q,2.53,4.65)
        course=self.course=Line(NAMES[self.s.code],0,q,h)
        self.start=course.d[course.nearest(lead)]
        self.finish=course.d[course.nearest(out)]
        self.length=self.finish-self.start
        self.sections=[(0.,label)if pt is None else (float(course.d[course.nearest(pt)]-self.start),label)
                       for pt,label in splits]
        self.widths=widths
        self.scope=license
        assert self.start>31 and course.length-self.finish>19
        assert np.all(np.diff([d for d,_ in self.sections]+[self.length])>40.)
        assert self.extent.covers(LineString(q))
        assert LineString(q).is_simple
    def race_lines(self):
        line=self.course
        start=0
        sections=[]
        for seq,(pt,kind,half)in enumerate(self.widths):
            i=len(line.p)-1 if pt is None else line.nearest(pt)
            name='Stage '+str(seq+1)
            sections.append(Line(name,kind,line.p[start:i+1],line.h[start:i+1],half))
            start=i
        assert start==len(line.p)-1
        return sections
    def amboy(self):
        p=self.trace
        line=registered(p,self.s)
        # The NNL is only a small part of the surrounding basalt field.
        # Keep the through highway, village, foot approaches and crater
        # floor branches. The west breach stays open.
        route=self.refs(7613967,1746043,13231526,19754784,24111729,15912121,28856902,2000959)
        route=np.vstack([route,[5250,-1814]])
        hwy=self.add('National Trails Highway',6,align_66(self.s,self.clip(route)),5.6,3.7)
        access=self.add('Crater Road',5,np.vstack(([1412.4,-1972.0],line(14,321))),3,2.4,stick=[(0,hwy)])
        lot=self.add('Crater Trailhead',5,np.vstack([line(321,343),[797,-1604],[803,-1598],[820,-1589],[835,-1590],[846,-1604],p[310]]),
                     1.61,1.5,stick=[(0,access),(-1,access)])
        walk=np.array(self.s.source('field-controls.json')['overlookWalk']['centre_ENH_m'])
        slab=Line('Crater Overlook',2,np.round(self.s.to_local(walk[:,:2]),1),walk[:,2])
        self.lines.append(slab)
        self.add('Crater Trail',1,p[343:475],2,2.2)
        # Preserve the undercut mouth, cinch the upper trail to the measured
        # crown, then taper the new high line around the west return.
        rim=line(474)
        tail=self.refs(2487684,2487682)[15:]
        tail+=(rim[-1]-p[-1])*np.maximum(0.,1.-lengths(tail)[:,None]/29.)
        self.add('Crater Rim',1,np.vstack([rim,tail]),2.,2.1)
        self.add('Inner Cone',1,self.refs(2487685),1.56,2.15)
        self.add('Crater Floor',1,self.refs(2487683),1.1,1.9)
        town=self.add('Amboy Road',5,self.refs(23598776,30528394,32331646,603216,7867284),4,3.,stick=[(0,hwy)])
        self.add('Old Amboy Road',4,self.refs(18730850),3.,3.,stick=[(0,hwy)])
        self.add('Devers Avenue',4,self.refs(17830941),3.,3.,stick=[(0,town),(-1,hwy)])
        self.add('Reagan Avenue',4,self.refs(474056),2.,3.,stick=[(0,town)])
        self.rails.append(fillet(self.clip(self.refs(1311981,1179343)),3.,8.))
        # Retain the survey seam in Explore. In Race a single wider
        # climbing sweep reconnects either side of the tiny folded spur.
        branch=np.array([[7.,-553.],[-4.,-557.],[-18.,-560.],[-23.,-564.],
                         [-25.,-572.],[-27.,-579.],[-33.,-584.],[-40.,-584.]])
        apron=at(np.vstack([p[0],p[1]]),0.)+.074*(p[0]-p[3])*2
        runout=tail[:6]
        race=np.vstack([align_66(self.s,np.vstack([apron,line(0,12)])),line(13,423),branch,line(438),runout])
        race=fillet(race,8.9,1.18)
        self.stage(race,p[0],rim[-1],[(None,'Route 66'),(p[12],'Crater Road'),
             (p[343],'Lava Field'),([440,-889],'Basalt Narrows'),([-28,-575],'Cinder Cone'),
             ([-224,-234],'West Breach'),([-53,-369],'The Rim')],
             [(p[12],6,4.63),(p[343],5,4.42),(None,4,4.31)],
             'Route 66 and Crater Road, then a game-only adaptation of foot trails and the crater rim.')
    def kelso(self):
        p=self.trace
        j=self.s.source('field-controls.json')['kelbakerJunction']
        a,b=self.s.to_local(j['yellowDashedAxis_EN_m'])
        p0=evenly(self.clip(self.refs(34284852,34284855,34284857,34284828)),1.9)
        across=(b-a)[::-1]*[-1,1]/np.linalg.norm(b-a)
        strength=np.clip((116.-np.abs(p0[:,1]-1091.))/52.,0,1)
        p0+=np.outer(((a-p0)@across)*strength,across)
        state=self.add('Kelbaker Road',6,p0,6.8,4.)
        base=evenly(self.refs(34284854,-34284850),2.)
        rd=shift(base,[(0,0),(250,-1.33),(3230,-1.19)]+[(3300+x,y)for x,y in DUNES[:-2]]+
                   [(4710,-1.24),(5500,-.97),(6180,0)])
        rd[0]=at(state.p,LineString(state.p).project(__import__('shapely').Point(rd[0])))
        road=self.add('Kelso Dunes Road',4,rd,6.8,3.,2.99,[(0,state)])
        line=registered(p,self.s)
        self.add('Kelso Dunes Trail',1,line(20,27),2.,2.)
        # Three aerials show the south hairpin. The inventory takes the
        # straight scar over the ridge, north of the observed bend.
        detour=self.s.source('west.json')
        a,b=detour['sourceRange_m']
        path=self.refs(34284845)
        d=lengths(path)
        hairpin=self.s.to_local(detour['EN_m'])
        assert np.max(np.linalg.norm(at(path,[a,b])-hairpin[[0,-1]],axis=1))<1.
        west=np.vstack([path[d<a],hairpin,path[d>b]])
        self.add('West track',4,self.clip(np.vstack([self.refs(-34284846),west[::-1]])),5.,4.,stick=[(0,road)])
        self.rails.append(fillet(self.clip(self.refs(-1356925,1184730,1292195,1378681,1257908)),4.,9.))
        # Start on the fan approaching the bend. The full district keeps
        # all 6 km of access road. Over sand, use the leeward bowl before
        # climbing the eastern shoulder and turning back onto the apex.
        first=shift(evenly(p[:21],1.5),DUNES)
        line=np.vstack([first[385:-1],line(20),[99.,920.],[94.5,923.5],[90.5,928.5],[86.5,934.5],[83.,941.],[78.,950.]])
        race=fillet(line,8.47,1.24)
        self.stage(race,first[422],p[-1],[(None,'Dunes Road'),(p[20],'Trailhead'),
           (p[27],'Ripple Field'),([994,1524],'First Trough'),([707,1320],'Open Sand'),
           ([486,966],'High Shoulder'),([249,794],'The Saddle')],
           [(p[20],4,4.74),(p[27],4,4.57),(None,4,4.96)],
           'Dunes Road, a short foot-trail adaptation, then a fictional line over the measured dune field.')
    def artists(self):
        p=self.trace
        # Do not close the one-way road into a circuit on Badwater Road.
        # The turnout and Palette bulb are separate from the racing line.
        q=registered(p,self.s,PALETTE)(0)
        scenic=fillet(q,3.9,2.42)
        bad=self.add('Badwater Road',6,self.clip(self.refs(33641589,33640974,33640983,33640986,33641011)),6.4,3.83)
        road=self.add('Artists Drive',5,scenic,2.,2.3,stick=[(0,bad),(-1,bad)])
        spur=registered(self.refs(33640966),self.s,spur=True)(0)
        self.add('Artists Palette',5,spur,1.43,1.77,stick=[(0,road)])
        self.add('Desolation Canyon Road',4,self.refs(33640987),3.78,3.,stick=[(0,bad)])
        self.add('West Side Road',4,self.clip(self.refs(33641590)),4.,3.,stick=[(0,bad)])
        for name,index in [('First Hill',2465555),('Palette Wash',2465633)]:
            self.add(name,1,self.refs(index),2.,2.5)
        # A fourteen-vertex inventory cuts through the walls and climbs
        # 2.31 m vertically in a metre. Follow the surveyed wash including
        # both steps. These are terrain, not a graded way through the rock.
        canyon=self.s.to_local(self.s.source('canyon.json')['EN_m'])
        self.add('Desolation Canyon',1,canyon,1.18,1.21)
        race=fillet(scenic,4.35,1.21)
        self.stage(race,at(scenic,46.),at(scenic,lengths(scenic)[-1]-39.),[(None,'South Fan'),
           ([1399,3154],'First Hill'),([2389,2375],'Black Mountains'),([2541,1276],'High Cut'),
           ([2358,629],'Wash Dip'),([1425,-328],'Artists Palette'),([-305,-1068],'Hairpin'),
           ([154,-1951],'Knife Cut'),([-487,-2460],'The Esses'),([-1716,-2212],'Salt Flats')],
           [(None,5,4.45)],'An open stage on the one-way scenic drive between the two Badwater junctions.')

def report(ride):
    c=ride.course
    print(ride.s.code,'race',round(ride.length,1),'m, apron / runoff',round(ride.start,1),round(c.length-ride.finish,1))
    for x in ride.lines+ride.race_lines():
        g=np.gradient(x.h,x.d)*100
        print(' ',x.name,round(x.length,1),'m. Grade',round(g.min(),1),round(g.max(),1))
    q=blur(c.p,1.5,axis=0,mode='nearest')
    angle=np.unwrap(np.arctan2(*np.gradient(q[:,::-1],axis=0).T))
    bend=np.gradient(angle,c.d)
    i=np.argmax(abs(bend))
    print('  minimum radius',round(1/abs(bend[i]),1),'m at',round(c.d[i]-ride.start),'m')
    print(' ',[(round(d,1),name)for d,name in ride.sections])

if __name__=='__main__':
    for code in REGIONS:report(Itinerary(Desert(code)))

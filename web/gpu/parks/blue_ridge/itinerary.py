"""Hand-placed starts, turnout lanes, guides and timing across the four stops."""
import numpy as np
from scipy.spatial import cKDTree

from survey import (PARKS, POINTS, SCALE, Area, Ribbon, read, interp, distances,
                    unit, smooth, filt, measure)


def branch(area, label, keys, width=1.45, *, extra=None, material=2, trim=None):
    obs=read('smokies/observations.json')
    approaches={v['id']:v for v in read('data/approaches.geojson')['features']}
    paths=[]
    for k in keys:
        if k in obs: paths.append(np.array(obs[k]['en']))
        else: paths.append(measure.projected(approaches[k]['geometry']['coordinates']))
    if label=='Cataract Falls':
        from shapely import LineString, Point
        from shapely.ops import substring
        a,b=map(LineString,paths)
        junction=a.intersection(b)
        end=b.project(Point(obs['TS194']['en']))
        paths=[np.array(substring(a,0,a.project(junction)).coords),
               np.array(substring(b,b.project(junction),end).coords)[1:]]
    if extra is not None:paths.append(np.array(extra))
    xy=np.concatenate(paths)
    d=distances(xy)
    s=np.linspace(0,min(d[-1],trim or d[-1]),max(4,1+round(2*min(d[-1],trim or d[-1]))))
    r=Ribbon(area,label,s,interp(s,d,xy),width,material,sigma=2.6)
    return r


def tie(road,other,at=0.,target=None):
    # Ease the spur grade onto the through lane, preserving clearance on
    # stacked crossings. Keep the junction approach free of geometry seams.
    pos=road.pos(at)[[0,2]]
    if target is None: target=other.axis[np.argmin(np.linalg.norm(other.p-pos,axis=1))]
    ds=np.abs(road.axis-at)
    s=other.pos(target)
    idx=np.argmin(abs(other.axis-target))
    y=s[1]+(road.p-s[[0,2]])@other.forward[idx]*np.gradient(other.y,other.s)[idx]
    w=1-smooth(other.half+1,other.half+24,ds)
    road.y+=(y-road.y)*w
    return road


def bay(road,s,side,span,name):
    # A pullout branches and rejoins. Each has its own clearance along the
    # survey axis so a camera stop doesn't change the racing line.
    t=np.linspace(-1,1,round(2*span)+1)
    d=s+t*span*.5
    lateral=side*(1-smooth(.22,1,abs(t)))
    pts=road.pos(d,lateral)
    x,y,z=pts.T
    e,n=road.area.geo(x,z)
    a=Ribbon(road.area,name,distances(pts[:,[0,2]]),np.c_[e,n],2.95,1,
             sigma=0,heights=y+road.area.origin[2]+.027)
    a.y=y+.027
    a.kind[:]=4
    a.is_bay=True
    return a


def loops(road,station):
    if station==0:return road.between(0,road.axis[-1])
    a,b=road.between(station,road.axis[-1]),road.between(0,station)
    b[:,2]+=a[-1,2]
    a[-15:,3]=6
    return np.concatenate([a,b[1:]])


class Trip:
    def __init__(self,code):
        self.code=code
        self.title,self.park,self.origin,places=PARKS[code]
        self.areas=[Area(code,name) for name in places]
        self.stops,self.guides,self.landmarks=[],[],[]
        self.race=None
        self.seen=set()
        a=self.areas[0]
        r=a.main
        if code=='SHEN':
            r.title='Skyline Drive'
            self.race=r,8150,14940,[
                (8150,'Thornton Gap'),(9040,'Marys Rock Tunnel'),(9410,'Tunnel Overlook'),
                (10180,'Buck Hollow'),(10530,'Hazel Mountain'),(13580,'Pinnacles')],
            self.guide('Marys Rock','Climb through the tunnel to Pinnacles',r.between(8150,14940))
            for s,side,span,key,label,caption in [
                 (9434,-17.7,125,'tunnel_view','Tunnel Overlook','The first open ledge after the tunnel'),
                 (10233,-10,114,'buck_paved','Buck Hollow','Dawn across the eastern foothills'),
                 (10585,-27.3,154,'hazel_view','Hazel Mountain','Granite at the lip of the overlook'),
                 (13884,-14,116,None,'Pinnacles','The southern ridges from a stone wall')]:
                b=bay(r,s,side,span,label)
                self.arrive(label,caption,b,b.axis[-1]*.45,key)
            self.guide('Skyline link','South over the saddle to the next climb',r.between(14940,20600))
            self.guide('High crest','Thorofare and the Skyland descent',r.between(20600,27200))
            b=bay(r,22612,-32,181,'Thorofare')
            self.arrive('Thorofare','Across the valley toward Old Rag',b,b.axis[-1]*.45,'thor_camera')
            self.arrive('Skyland','The return along the spine of the mountain',r,27039)
        if code=='ABBT':
            r.title='Abbott Lake Trail'
            rd=a.roads[1]; rd.title='Blue Ridge Parkway'
            self.race=r,1250,1250,[]
            self.guide('West meadow','Clockwise around Abbott Lake',loops(r,1250),'LAK-1250')
            self.arrive('Sharp Top view','Line the island up with the summit',r,15,'LAK-15')
            self.arrive('Lodge plaza','Restaurant, timber wings and arched bridge',r,232)
            self.arrive('Across the dam','Pale gravel on the southern shore',r,606)
            self.guide('Fallingwater','Follow the Parkway down to the lake',rd.between(5560,9394))
            lodge=branch(a,'Lodge lane',['32/36530551'],2.25,
                   extra=[[623423,4145548],[623420,4145533],[623404,4145528],[623388,4145517],[623381,4145507]],material=1)
            tie(lodge,rd);tie(lodge,r,lodge.axis[-1])
            self.arrive('Lodge entry','Turn off the Parkway for a walk on the shore',lodge,4,'36530551')
            farm=branch(a,'Johnson Farm',['37/2668384'],1.3)
            tie(farm,r,farm.axis[-1])
            near=np.argmin(np.linalg.norm(farm.p-rd.pos(9438)[[0,2]],axis=1))
            y=rd.pos(9438)[1]-4.5
            farm.y[:]=np.minimum(farm.y,y+.135*np.maximum(0,abs(farm.axis-farm.axis[near])-8))
            self.arrive('Johnson Farm','Trail toward the stone underpass',farm,12)
            # NPS 2668060 covers the summit itself. There is no continuous
            # ascent in this packet and the shuttle road is not a player route.
            summit=branch(a,'Summit rocks',['37/2668060'],1.21)
            self.arrive('Sharp Top summit','Look north from the summit trail to Abbott Lake',summit,16.7)
        if code=='LINN':
            r.title='Blue Ridge Parkway'
            self.race=r,10090,13850,[(10090,'Rough Ridge'),(10700,'Wilson Creek'),
                (11580,'Grandfather Mountain'),(12090,'Linn Cove Viaduct'),(13020,'Stack Rock Creek')]
            self.guide('Linn Cove Viaduct','Ride the changing bank south over the boulder field',r.between(10090,13850))
            self.guide('Pilot Ridge','Five shorter crossings on the northern approach',r.between(8130,11600))
            rough=tie(branch(a,'Rough Ridge',['32/37720632'],2.4,material=1),r)
            self.arrive('Rough Ridge','Dismount just beyond the Parkway',rough,17,'37720632')
            walk=branch(a,'Tanawha Trail',['37/2764221'],1.05)
            # The north end is above the Parkway. Preserve the footpath grade.
            self.arrive('Looking back','The road from the Tanawha Trail',walk,100,'37/2764221-100',lead=13)
            covepath=branch(a,'Viaduct trail',['37/2761112'],1.24)
            tie(covepath,walk,0,walk.axis[-1])
            south=branch(a,'Visitor center',['32/37720629'],2.5,material=1)
            # The agency spur ends at a parking pad west of the main road.
            access=branch(a,'South turnout',[],2.3,material=1,
                extra=[list(a.geo(*r.pos(12696)[[0,2]])),[426615,3994314],[426615,3994301],[426607,3994292],[426603.64,3994283.24]])
            access.y=np.linspace(r.pos(12696)[1],access.y[-1],len(access.y))
            tie(access,r)
            tie(south,access,0,access.axis[-1])
            self.arrive('South approach','Return on foot to see the piers',south,4,'37720629')
            self.arrive('Below the deck','Walk back beneath Linn Cove',covepath,18)
            beacon=tie(branch(a,'Beacon Heights',['32/37721298'],2.5,material=1),r)
            self.arrive('Beacon Heights','A quiet exit south of Stack Rock',beacon,22,'37721298')
        if code=='SMKY':
            r.title='Fighting Creek'
            forest=branch(a,'Sugarlands',['TR86','TR281'],1.86)
            tie(forest,r,forest.axis[-1])
            falls=branch(a,'Cataract Falls',['TR546','TR43'],1.64)
            tie(falls,r)
            self.guide('Sugarlands','From the trailhead to the forest loop',forest.between(1,forest.axis[-1]),'TH1')
            self.guide('Fighting Creek','One slow turn around the nature trail',loops(r,0))
            self.arrive('John Ownby Cabin','The porch beside the wooded bend',r,528,'HO43',lead=12)
            self.guide('Cataract Falls','Through the fork toward the falls sign',falls.between(0,falls.axis[-1]))
            s=falls.axis[-1]-4
            self.pin('Falls junction','Follow the sign back to the loop',falls.pos(s),falls.bearing(s)+np.pi,'TS194')
            fork=self.areas[1]; r=fork.main; r.title='Roaring Fork Motor Nature Trail'
            self.guide('Roaring Fork','One-way road through the ravines',r.between(130,7900))
            for station,label,ident in [(718,'First overlook','PK349'),(1838,'Third marker','PK350')]:
                b=bay(r,station,-18,93,label)
                self.arrive(label,'A small turnout on the climb',b,b.axis[-1]*.5,ident)
            trillium=branch(fork,'Trillium Gap',['TR373','TR174'],1.18,trim=2117)
            tie(trillium,r)
            self.arrive('Trillium Gap','Walk into the woods toward Grotto Falls',trillium,4,'TH16')
            self.arrive('Grotto Falls','The shelf on Trillium Gap Trail',trillium,2058,lead=15)
            cove=self.areas[-1]; r=cove.main; r.title='Cades Cove Loop Road'
            self.guide('Cades Cove','An untimed lap through meadow and forest',loops(r,0))
            b=bay(r,274,-18,93,'Orientation shelter')
            self.arrive('Orientation shelter','The start of the valley visit',b,b.axis[-1]*.5,'VC6')
            oliver=branch(cove,'John Oliver',['TR289','TR95'],1.8)
            b=bay(r,1944,18,124,'Cabin approach')
            tie(oliver,b)
            self.arrive('John Oliver access','Follow the short lane to the cabin',oliver,4,'PK55')
            mill=branch(cove,'Cable Mill',[],2.2,extra=[list(cove.geo(*r.pos(9000)[[0,2]])),[242419,3941858],
                    [242435,3941810],[242456.82,3941755.37]])
            tie(mill,r)
            millpath=branch(cove,'Millrace path',[],1.24,extra=[[242456.82,3941755.37],
                [242421,3941710],[242389,3941660],[242352,3941641],[242277,3941654]])
            tie(millpath,mill,0,mill.axis[-1])
            self.arrive('Cable Mill','Millrace and timber waterwheel',millpath,174.,'P5')
        for a in self.areas:
            if not hasattr(a,'pins'):a.pins=[]
            q=cKDTree(a.main.p)
            for stop in self.stops:
                if q.query([stop['x'],stop['z']])[0]<1500:
                    a.pins.append(stop)

    def pin(self,name,sub,xyz,heading,key=None,mode=None):
        x,h,z=map(float,xyz)
        stop={'i':len(self.stops),'name':name,'sub':sub,'x':round(x,3),'z':round(z,3),
              'heading':round(float(heading),6),'elevation':round(h+self.origin[2])}
        if mode: stop.update(mode=mode)
        self.stops.append(stop)
        if key:
            self.seen.add(key)
            p=POINTS[key]
            stop['evidence']=key
            self.landmarks.append([name,round(p['E_m']-self.origin[0],2),round(self.origin[1]-p['N_m'],2),stop['elevation']])
        return stop

    def arrive(self,name,sub,road,s,key=None,lead=0):
        bearing=road.bearing(s)
        if lead:
            # Face into an immediate bend, keeping the surveyed arrival.
            dx,_,dz=road.pos(s+lead)-road.pos(s)
            bearing=np.arctan2(dx,-dz)
        self.pin(name,sub,road.pos(s),bearing,key)

    def guide(self,title,sub,samples,key=None):
        x,z=samples[0,:2]
        dx,dz=samples[5,:2]-samples[0,:2]
        _,r,i=min(((float(d),r,int(i)) for a in self.areas for r in a.roads
                    for d,i in [cKDTree(r.p).query([x,z])]),key=lambda v:v[0])
        stop=self.pin(title,sub,[x,r.y[i],z],np.arctan2(dx,-dz),key,'drive')
        stop['minutes']=max(1,round(float((np.diff(samples[:,2])/samples[:-1,3]).sum()/60)))
        self.guides.append((stop,samples))


def timing(trip,rows=None):
    road,start,end,sectors=trip.race
    loop=road.loop
    if loop:
        s=np.r_[np.arange(start,road.axis[-1],.25),np.arange(0,start,.25),float(start)]
    else:
        s=np.arange(start-60,end+61,.25)
    xyz=road.pos(s)
    station=distances(xyz)*SCALE
    plan=distances(xyz[:,[0,2]])
    y0=0 if loop else np.interp(start,s,station)
    y1=station[-1] if loop else np.interp(end,s,station)
    length=y1-y0
    count=round(length/(.5 if loop else .85))
    step=length/count
    apron=0 if loop else 64
    after=0 if loop else 56
    line=step*np.arange(-apron,count+after+int(not loop))
    p=interp(line+y0,station,xyz)*SCALE
    gps=np.interp(line+y0,station,plan)-np.interp(y0,station,plan)
    v=np.diff(p,axis=0,append=p[:1] if loop else 2*p[-1:]-p[-2:-1])[:,[0,2]]
    d=unit(filt(v,2.7,loop))
    deriv=np.gradient(d,axis=0)/step
    k=(deriv*d[:,::-1]*[-1,1]).sum(axis=1)
    turn=np.clip(k*21,-1,1)
    banks=np.interp(line+y0,station,np.interp(s,road.axis,road.bank))
    # Unlike the older circuit packs the road has its own physical bank,
    # encoded alongside the seven playback floats.
    trace=np.column_stack((p,gps,turn,k,np.full(count,length) if loop else line)).astype('<f4')
    # A staggered grid on a circuit can be anywhere on the input axis.
    # Unwrap the stations once so all sectors remain monotonic past zero.
    def sector(i):
        if loop and start:
            return float(np.interp((i-start)%road.axis[-1],np.mod(s[:-1]-start,road.axis[-1]),station[:-1]))
        return float(np.interp(i,s,station)-y0)
    metadata={'stage':not loop,'name':trip.title,'origin':list(trip.origin[:2]),'datum':trip.origin[2],
         'scale':SCALE,'length':length,'count':count,'step':step,'apron':apron,'after':after,
         'length_gps':float(plan[-1] if loop else gps[apron+count]),
         'sectors':[sector(i) for i,_ in sectors],
         'titles':[t for _,t in sectors],'shoulders':[],
         'rows':rows or {'SHEN':[.055,.265,.41,.562,.72,.889],'ABBT':[.045,.33,.635,.844],
                 'LINN':[.043,.235,.416,.729,.89]}[trip.code]}
    return trace,banks.astype('<f4'),metadata

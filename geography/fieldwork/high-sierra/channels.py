"""Water used in the three drives. Evidence for each bed is kept separately.

The hydrography line often misses the lowest rock by several metres. Use it
as a corridor. A second set of controls at two crossings comes from 2 m 3DEP
sections under the bridge inventory pins. Widths are gameplay estimates.
"""
from functools import lru_cache
from collections import defaultdict
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur
from scipy.optimize import isotonic_regression
from paths import DATA,LOCAL,ORIGINS,project,utm,write,xy,read
from heights import ground,units,follow
from plan import survey

# First two columns in NAD83 / UTM 11N. These trace the incised bed visible
# under the inventory crossing and down to the South Fork, rather than the
# eastern drainage on the fan recorded in line 27334119.
FIX={
 'granite':[(357019,4072993),(357009,4072968),(356998,4072937),(356993,4072929),
            (356983,4072920),(356982,4072908),(356977.7,4072893.1),(356974,4072873),
            (356973,4072866),(356968,4072854),(356960,4072846)],
 'lewis':[(348812,4074141),(348821,4074121),(348829,4074114),(348824,4074103),
          (348816.4,4074088.5),(348806,4074068),(348802,4074045),(348814,4074023),
          (348825,4074015),(348833,4073997)]}
# label, uncorrected water feature, game half width, maximum lateral search
NAMED={
 'seq':{'marble':('Marble Fork Kaweah River',4.1,8),
        'littleDeer':('Little Deer Creek',1.24,4),'sherman':('Sherman Creek',1.08,4),
        'crescent':('Crescent Creek',1.12,4),'moro':('Moro Creek',1.26,5)},
 'kin':{'kings':('South Fork Kings River',14.2,14),'roaring':('Roaring River',5.3,6),
        'granite':('Granite Creek',1.6,2),'lewis':('Lewis Creek',1.8,2),
        'sheep':('Sheep Creek',1.8,6),'hotel':('Hotel Creek',1.34,5)},
 'tio':{'tuolumne':('Tuolumne River',8.8,9),'dana':('Dana Fork',3.8,7),
        'budd':('Budd Creek',1.45,4),'delaney':('Delaney Creek',1.56,4),
        'parker':('Parker Pass Creek',2.26,6)}
}
PONDS=[27069,629341,2919561,3168528,4244787,4968735,5691933,6062456,6536526,6899470]
SHEETS={'seq':'seq-forest','kin':'kin-valley','tio':'tio-crest'}
SPAN={'kings':['westFork','eastFork','cedar'],'granite':['granite'],
      'lewis':['lewis'],'roaring':['roaring'],'tuolumne':['tuolumne']}
N=read('data/spans.json')['spans']

@lru_cache(None)
def context():return read('data/context.geojson')['features']

def vectors(area):
    names=defaultdict(list)
    sheets=[]
    for f in context():
        p=f['properties']
        if p['area']!=area:continue
        if p['source'] in ('seqhyd6','kinrivers','tiorivers'):
            names[p.get('gnis_name')].append((f['id'],project(f)))
        if p['source']==area+'hyd9' and p['FCODE']==46006:sheets.append((f['id'],project(f)))
    return names,sheets

def longest(geom):
    return max(sh.get_parts(geom),key=lambda g:g.length)

def limits(area):
    o=ORIGINS[area]
    return sh.box(o[0]-7990,o[1]-7990,o[0]+7990,o[1]+7990)

def line_area(name,zone,lines):
    g=sh.line_merge(sh.union_all([row[1] for row in lines]),directed=True)
    if name in FIX:
        points=np.array(FIX[name])
        # Preserve the upstream section until the mouth of the incised cut.
        parent=longest(g)
        s=parent.project(sh.Point(points[0]))
        first=follow(parent,np.arange(0,s-16,2.))
        g=sh.LineString(np.vstack([first,points]))
    elif name=='kings':
        g=sh.line_merge(sh.union_all([row[1] for row in lines]))
    elif name=='roaring':
        path=np.array(read('data/roaring.json')['path'])
        start,end=(g.project(sh.Point(x)) for x in path[[0,-1],1:3])
        g=sh.LineString(np.vstack([follow(g,np.arange(0,start-5,2.)),path[:,1:3],
                                   follow(g,np.linspace(end+5,g.length,100))]))
    g=longest(g.intersection(limits(zone)))
    if ground(zone,np.asarray(g.coords)[[0,-1]])[0]<ground(zone,np.asarray(g.coords)[[0,-1]])[1]:
        g=g.reverse()
    return g

def river(zone,key,spec,names,banks):
    name,width,radius=spec
    lines=names[name]
    axis=line_area(key,zone,lines)
    fine=key in FIX or key=='roaring'
    s=np.linspace(0,axis.length,max(20,round(axis.length/(1.2 if fine else 3.25)))+1)
    center=follow(axis,s)
    if not key in FIX:center=blur(center,1.25,axis=0,mode='nearest')
    f=units(np.gradient(center,axis=0));side=f[:,::-1]*[1,-1]
    cross=np.arange(-radius,radius+1,1.)
    x=center[:,None]+side[:,None]*cross[:,None]
    height=ground(zone,x)
    baseline=height[:,radius]
    cost=height+.32*(cross/radius)**2
    shift=blur(cross[cost.argmin(axis=1)],2.0 if fine else 3.5)
    if key in FIX:shift*=.45
    if key=='roaring':
        ref=read('data/roaring.json')
        path=np.array(ref['path'])
        a,b=(axis.project(sh.Point(p)) for p in path[[0,-1],1:3])
        keep=np.clip(np.minimum(s-a,b-s)/7+1,0,1)
        shift*=1-keep
    center+=side*shift[:,None]
    # Constrain the channel to the NBI opening. Width at these crossings
    # is a bound from the deck, not a measurement of discharge.
    sections={}
    for tag in SPAN.get(key,[]):
        v=N[tag]
        q=follow(survey()[v['key']],np.mean(v['bounds']))
        j=np.linalg.norm(center-q,axis=1).argmin()
        distance=np.linalg.norm(q-center[j])
        correction=max(0.,distance-v['length_m']*.16)/(distance+1e-6)
        center+=(q-center[j])*correction*np.exp(-((s-s[j])/17)**2)[:,None]
        sections[tag]=(j,v,q)
    bed=ground(zone,center)
    ref_width=np.full_like(s,width)
    if key in ('kings','tuolumne','dana'):
        # At each sample count the central, contiguous run inside the
        # mapped river polygon. Keep islands from joining split channels.
        outer=sh.union_all([g for _,g in banks])
        sh.prepare(outer)
        sample=center[:,None,:]+side[:,None,:]*np.arange(-32,33)[None,:,None]
        wet=sh.contains_xy(outer,sample[:,:,0],sample[:,:,1])
        w=np.minimum(np.cumprod(wet[:,32:],axis=1).sum(1),np.cumprod(wet[:,32::-1],axis=1).sum(1))
        limit=23. if key=='kings' else 16.6
        ref_width=blur(np.clip(np.where(w>2,w+.5,width),width*.52,limit),4.6)
    for tag,(j,v,q) in sections.items():
        minimum=min(v['length_m']*.367,ref_width[j])
        ref_width+=(minimum-ref_width)*np.exp(-((s-s[j])/12.)**2)
    # Reject a spike from a tree or a bank without allowing a reverse current.
    samples=np.linspace(-.77,.77,7)[None,:]*ref_width[:,None]
    low=np.quantile(ground(zone,center[:,None]+side[:,None]*samples[:,:,None]),.26,axis=1)
    h=blur(low,1.04 if fine else 1.35)+(.11 if width<2 else .255)
    if key=='roaring':
        stations=np.array([axis.project(sh.Point(p)) for p in path[:,1:3]])
        h+=keep*(np.interp(s,stations,path[:,4])-h)
        ref_width+=keep*(np.interp(s,stations,path[:,5])-ref_width)
    h=isotonic_regression(h,increasing=False).x
    heights={}
    for tag,(j,v,q) in sections.items():
        height=min(v['endLevels_m'])-h[j]
        heights[tag]=dict(at=round(float(s[j]),2),bed=round(float(bed[j]),3),water=round(float(h[j]),3),
                          headroom=round(float(height),3),offset=round(float(np.linalg.norm(q-center[j])),2))
        assert height>1.55, (tag,heights[tag])
    coords=np.c_[s,center,h,ref_width,bed,baseline]
    assert np.all(np.isfinite(coords)) and np.all(np.diff(h)<=.00001)
    print(key,len(s),int(h[0]),int(h[-1]),[(k,v['offset'],v['headroom'])for k,v in heights.items()],flush=True)
    return dict(name=name,zone=zone,ids=[s for s,_ in lines],banks=[s for s,_ in banks] if key in ('kings','tuolumne','dana')else [],
                sheet=SHEETS[zone],controls=FIX.get(key,[]),bridges=heights,points=np.round(coords,3).tolist())

def basin(f):
    g=project(f).intersection(limits('tio'))
    if g.area<125:return None
    parts=sh.get_parts(g)
    contour=np.vstack([sh.get_coordinates(piece.exterior.segmentize(4)) for piece in parts])
    inside=sh.get_coordinates(longest(g.buffer(-6)).exterior.segmentize(4))
    level=np.median(ground('tio',inside))
    return dict(id=f['id'],name=f['properties'].get('GNIS_NAME'),area=round(g.area),
                shoreline=np.round(np.quantile(ground('tio',contour),[.05,.5,.95]),3).tolist(),
                level=round(float(level),3))

def study():
    parts={}
    for zone,records in NAMED.items():
        names,shapes=vectors(zone)
        for key,spec in records.items():parts[key]=river(zone,key,spec,names,shapes)
    lakes=[basin(f) for f in context() if f['properties']['source']=='tiohyd12' and f['properties']['OBJECTID'] in PONDS]
    return dict(units='Metres • NAD83 UTM 11N and NAVD88',method='Hydrography corridor with 3DEP cross sections and a descending water profile. Game widths. Granite and Lewis use independent controls through the bridge holes. Headroom measured to the lower deck endpoint, not to the underside.',
        columns=['metres along study','east','north','water','half width','corrected bed','reference bed'],
        reaches=parts,lakes=[v for v in lakes if v])

if __name__=='__main__':write(DATA/'channels.json',study())

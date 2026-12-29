"""High Sierra • register local photo angles and measure moving sightlines.

Coordinates are grid north bearings in NAD83 / UTM 11N. Heights are relative
to NAVD88. Bare-earth visibility excludes leaves and human structures. An
optional conservative canopy test uses actual cells in the first 200 m.
An interpreted camera is distinct from the photographer's reported position.
"""
from functools import lru_cache
from pathlib import Path
import argparse
import shapely as sh
import numpy as np
from paths import HERE, AREA, read, write, TERRAIN, project
from heights import follow, units, ground, bearing
from plan import survey
from levels import wheels

TARGETS={
    'Moro Rock':'seqgnis5-38636','Round Meadow':'seqgnis5-118881','Crescent Meadow':'seqgnis5-27492',
    'Grand Sentinel':'kingnis5-153395','North Dome':'kingnis5-214257','Zumwalt Meadow':'kingnis5-18077',
    'Lembert Dome':'tiognis5-38896','Pothole Dome':'tiognis5-184105','Cathedral Peak':'tiognis5-132794',
    'Mount Dana':'tiognis5-218722','Tioga Pass':'tiognis5-57439','Dana Meadows':'tiognis7-31947',
    'Tioga Lake':'tiognis7-97883','Soda Springs':'tiognis7-132777','Tuolumne Meadows':'tiognis7-176510',
    'Half Dome':'valgnis5-153560','Yosemite Falls':'valgnis7-25477',
}
VIEWS={
 'SEQU':[
   ('Sherman from the rail','returnGiant',78,'General Sherman Tree','sq29'),
   ('Around Round Meadow','bigTrees',155,'Round Meadow','sq49'),
   ('The summit path','summit',312,'Moro Rock','sq14'),
   ('Through the trunk','giants',6891,'Tunnel Log','sq7'),
   ('From the bypass','bypass',30,'Tunnel Log','sq5'),
   ('Western light across the grass','crescent',1030,'Crescent Meadow','sq24')],
 'KICA':[
   ('Road’s End','canyon',10940,'North Dome','kr0'),
   ('Looking back to North Dome','talus',1140,'North Dome','kr0'),
   ('Footbridge over the South Fork','zumwalt',383,'South Fork','kg5'),
   ('The meadow opens','zumwalt',700,'Zumwalt Meadow','kg5'),
   ('At the river bend','canyon',8370,'Grand Sentinel','kg9'),
   ('Against the sky','north',6440,'Grand Sentinel','kg9'),
   ('Through the granite chute','falls',246,'Roaring River Falls','kg0'),
   ('The lower pool','falls',239,'Lower pool','kr9'),
   ('West Side Drive','lodge',256,'West Side bridge','kg23')],
 'YOSE':[
   ('Half Dome from Sentinel Bridge','drives',8184,'Half Dome','yv2'),
   ('Looking down the Merced','drives',8146,'Sentinel Bridge','yv5'),
   ('The meadow edge','classic',962,'Yosemite Falls',None),
   ('Across Cook’s Meadow','classic',376,'Half Dome','yv2')],
 'TIOG':[
   ('From the western road','pass',3700,'Pothole Dome',None),
   ('Grass and granite','pass',5320,'Cathedral Peak','tg29'),
   ('Lembert over the meadows','pass',5850,'Lembert Dome','tg3'),
   ('Back from Parsons','parsons',280,'Lembert Dome','tg21'),
   ('Near the river','pass',7480,'Lembert Dome','tg24'),
   ('Dana and the upper river','pass',17360,'Mount Dana','tg32'),
   ('Across the saddle','gaylor',2340,'Mount Dana','tg14'),
   ('Over the eastern shore','lake',1330,'Tioga Lake','tg55')]}

@lru_cache(None)
def fields(area):
    items=[]
    if area=='seq':
        for k,f in read('data/laser.json')['surveys'].items():
            with np.load(TERRAIN/f['file']) as src:
                items.append((f['origin'],src['canopy'],src['counts']))
    return items

def mask(area,q):
    result=np.full(q.shape[:-1],np.nan,'f')
    for orig,top,counts in fields(area):
        i,j=np.moveaxis(np.floor(q-orig).astype(int),-1,0)
        sel=(i>=0)&(i<1000)&(j>=0)&(j<1000)
        if not sel.any():continue
        a,b=j[sel],i[sel]
        result[sel]=np.where(counts[a,b],ground(area,q[sel])+top[a,b]*.1,np.nan)
    return result

@lru_cache(None)
def targets():
    v={}
    geom={x['id']:x for x in read('data/context.geojson')['features']}
    for name,key in TARGETS.items():
        a=geom[key]
        area=a['properties']['area']
        q=sh.get_coordinates(project(a)).mean(axis=0)
        # A GNIS summit pin can fall on the steep face. Seek the highest
        # terrain post within 85 m, leaving the original feature in context.
        if a['properties']['gaz_featureclass']=='Summit':
            b=np.arange(-84,85,3)
            p=np.stack(np.meshgrid(b,b),-1).reshape(-1,2)
            p=p[np.linalg.norm(p,axis=1)<85]+q
            q=p[np.nanargmax(ground(area,p))]
        v[name]=np.r_[q,float(ground(area,q[None])[0])+1.4]
    s=read('data/timber.json')
    t=s['sherman']
    v['General Sherman Tree']=np.r_[t['origin'],t['soil']+9.]
    t=s['tunnel']
    v['Tunnel Log']=np.r_[t['origin'],t['roadElevation']+1.7]
    fall=read('data/roaring.json')
    v['Roaring River Falls']=np.r_[fall['path'][fall['lipIndex']][1:3],fall['high']+.35]
    v['Lower pool']=np.array([355277,4071877,fall['low']+.61])
    for name,k in [('West Side bridge','cedar'),('Sentinel Bridge','sentinel')]:
        d=read('data/spans.json')['spans'][k]
        path=d['key'];at=d['inventoryStation']
        v[name]=np.r_[follow(survey()[path],at),np.interp(at,*wheels(path))+.75]
    p=follow(survey()['zumwalt'],411.)
    v['South Fork']=np.r_[p,np.interp(411.,*wheels('zumwalt'))+.85]
    return v

def rays(area,p,h,mark):
    aim=mark[:2];distance=np.linalg.norm(aim-p,axis=1)
    # Bound step size along a ray without building an entire landscape
    # grid. Discard the final 4 m, inside the subject itself.
    d=np.r_[np.arange(2.,160,1.),np.arange(160,800,3.),np.arange(800,10000,7.)]
    # Exclude the summit cell for a distant, 32 m horizon and the last 4 m at close range.
    inside=np.where(distance>3000,32.,4.)
    d=d[d<(distance-inside).max()]
    assert np.all(distance>7)
    q=p[:,None,:]+d[None,:,None]*units(aim-p)[:,None,:]
    y=ground(area,q)
    used=d<(distance-inside)[:,None]
    assert np.isfinite(y[used]).all()
    canopy=mask(area,q[:,d<200])
    result={}
    for eye,name in [(1.15,'low'),(3.4,'chase')]:
        origin=h+eye
        pitch=np.degrees(np.arctan2(mark[2]-origin,distance))
        a=np.degrees(np.arctan2(y-origin[:,None],d))
        a[~used]=-999
        margin=pitch-np.max(a,axis=1)
        highAt=d[np.argmax(a,axis=1)]
        env=np.degrees(np.arctan2(np.fmax(y[:,d<200],canopy)-origin[:,None],d[d<200]))
        env[~used[:,d<200]]=-999
        result[name]=dict(distance=distance,target=pitch,highAt=highAt,margin=margin,
            canopyCoverage=np.sum(used[:,d<200]&np.isfinite(canopy),axis=1)/np.maximum(1,used[:,d<200].sum(1)),
            envelopeMargin=np.minimum(margin,pitch-np.max(env,axis=1)))
    return result

def look(area,title,path,at,target,photo):
    g=survey()[path];p=follow(g,at)
    h=float(np.interp(at,*wheels(path)))
    delta=0.
    direction=bearing(follow(g,at+5)-follow(g,at-5))
    if path=='canyon':direction=(direction+180.)%360
    mark=targets()[target]
    head=bearing(mark[:2]-p)
    tests=rays(area,p[None,:],np.array([h]),mark)
    return dict(name=title,offPath=round(delta,2),path=path,station=at,utm=p.round(3).tolist(),altitude=round(h,3),
                forward=round(float(direction),2),target=target,id=TARGETS.get(target),
                photo=photo,aim=mark[:2].round(3).tolist(),aimHeight=float(mark[2]),bearing=round(float(head),3),
                turn=round(float((head-direction+180)%360-180),2),
                ridgeBeforeTarget=round(float(tests['chase']['distance'][0]-tests['chase']['highAt'][0]),2),
                **{eye:{k:round(float(v[0]),4) for k,v in row.items()} for eye,row in tests.items()})

def build(dest):
    (dest/'profiles').mkdir(exist_ok=True,parents=True)
    views={k:[look(AREA[k],*v) for v in group] for k,group in VIEWS.items()}
    write(dest/'profiles/sightlines.json',views)
    sweep={}
    for code,path,a,b,name in [
       ('SEQU','giants',6820,6908,'Tunnel Log'),
       ('SEQU','giants',3910,4140,'Round Meadow'),
       ('KICA','canyon',7560,11195,'Grand Sentinel'),
       ('KICA','canyon',10200,11200,'North Dome'),
       ('KICA','falls',136,248,'Roaring River Falls'),
       ('YOSE','classic',180,810,'Half Dome'),
       ('TIOG','pass',3620,4180,'Pothole Dome'),
       ('TIOG','pass',5660,8350,'Lembert Dome'),
       ('TIOG','pass',16100,19300,'Mount Dana')]:
        g=survey()[path];at=np.arange(a,b+1,5)
        p=follow(g,at);z=np.interp(at,*wheels(path))
        vec=follow(g,at+5)-follow(g,at-5)
        mark=targets()[name]
        if path=='canyon':vec=-vec
        turn=(bearing(mark[:2]-p)-bearing(vec)+180)%360-180
        t=rays(AREA[code],p,z,mark)
        rows=np.column_stack([at,p,z,turn]+[t[e][m] for e in ('low','chase') for m in ['margin','envelopeMargin']])
        sweep[name]=dict(path=path,direction=-1 if path=='canyon' else 1,stationCount=len(at),rows=rows.round(4).tolist())
        print(name,len(at),int((rows[:,7]>0).sum()),'above bare ground at chase height')
    write(dest/'profiles/reveal.json',dict(columns=['station','E','N','level','turn','low','lowWithCover','chase','chaseWithCover'],
         eyes=[1.15,3.4],units='metres, degrees. Positive margin clears the intervening ground. Cover uses only available returns in the first 200 m.',
         sweeps=sweep))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,default=HERE)
    build(p.parse_args().output)

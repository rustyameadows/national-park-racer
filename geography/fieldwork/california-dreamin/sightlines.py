"""Parked camera stations, source directions and the unfolding Pacific views.

Line of sight is bare earth. A second check includes the *available*
laser envelope close to the camera. Report coverage separately. A tree
crown, the underside of a bridge and a tunnel in rock all need a game
camera check. A photo's reported pin is a reference, never a camera solve.
"""
from pathlib import Path
from functools import lru_cache
import argparse
import numpy as np
from paths import HERE, AREA, features, write, read, TERRAIN
from heights import follow, units, ground, bearing
from plan import survey
from levels import wheels

# Aim heights are visual annotations in NAVD88 metres. Keep the difference
# between a named point (GNIS), a measured height and an inferred subject.
TARGETS={'Goat Island':26361,'Sequit Point':205843,'Hurricane Point':180491,'Point Sur':120102}
MARKS={
 'Grove bridge':[414742.3,4572979.,404.2],'Redwood Creek':[413687,4571904,19],
 'Lady Bird Johnson Grove':[414593,4573164,410.],'Berry Glen junction':[414140,4573570,390.],
 'Prairie Creek':[412308,4572764,9.],
 'West meadow':[430231,4351038,22.],'Sea arch':[430443,4350759,7.5],
 'Main Street':[430768,4350834,27.],'Big River mouth':[431252,4350660,1.],
 'West stacks':[430174,4351606,9.],
 'Rocky Creek Bridge':[598437,4026575,48.6],'Bixby Creek Bridge':[598499,4025729,83.6],
 'Bixby arch':[598499,4025729,66.],'Little Sur River':[599445,4021642,2.],
 'Lightstation':[598598,4018486,84.],'Keepers’ houses':[598787,4018410,108.],
 'North Beach':[320664,3768835,2.],'Arroyo Sequit':[321542,3768789,1.4],
 'Beach underpass':[321433,3768862.5,4.],'Rock window':[321410,3768709,3.6],
 'Sycamore campground':[321447,3769563,16.],'South Beach':[321781,3768880,2.]}
VIEWS={
 'BALD':[('Prairie Creek crossing','bald',53,'Prairie Creek',None),
         ('Creek bend','lower',554,'Redwood Creek',None),
         ('Across Bald Hills Road','bald',4176,'Grove bridge','red10'),
         ('First trees','approach',264,'Lady Bird Johnson Grove','red8'),
         ('On the loop','grove',583,'Berry Glen junction','red1')],
 'MEND':[('The straight','heeser',1653,'West meadow','men12'),
         ('Goat Island','heeser',1181,'Goat Island','men16'),
         ('The outcrops','bluffs',868,'West stacks','extra14'),
         ('A hole in the bluff','window',559,'Sea arch','men23'),
         ('The village edge','arch',397,'Main Street','men14'),
         ('The river mouth','window',220,'Big River mouth','men32')],
 'PSUR':[('First span','one',3120,'Rocky Creek Bridge',None),
         ('North end','castle',80,'Bixby arch','sur16'),
         ('Looking back','one',6010,'Bixby Creek Bridge','sur52'),
         ('West turn','hurricane',48,'Bixby Creek Bridge','sur68'),
         ('Above the sand','sand',44,'Little Sur River','sur126'),
         ('Southern silhouette','one',11100,'Keepers’ houses','sur102'),
         ('The station road','one',12500,'Keepers’ houses','sur96'),
         ('Lantern room','station',965,'Lightstation','sur98')],
 'LEOC':[('Canyon overlook','willow',1522,'Sycamore campground','leo36'),
         ('Under the coast road','beach',384,'Beach underpass',None),
         ('Sequit Point','north',793,'Sequit Point','leo26'),
         ('The finish','beach',1150,'North Beach','leo2'),
         ('At the creek','south',64,'Arroyo Sequit','leo34'),
         ('Shore rocks','tide',67,'Rock window','leo21'),
         ('Sun on the strand','south',491,'South Beach','leo37')]}

@lru_cache(None)
def fields(area):
    if not (HERE/'data/laser.json').exists():return []
    items=[]
    for f in read('data/laser.json')['fields'].values():
        if f['area']==area:
            with np.load(TERRAIN/f['file']) as src:items.append((f,src['high']))
    return items

def mask(area,q):
    x,y=q[...,0],q[...,1]
    result=np.full(x.shape,np.nan,'f')
    for f,z in fields(area):
        i=np.floor((x-f['west'])/f['spacing']).astype(int)
        j=np.floor((f['north']-y)/f['spacing']).astype(int)
        sel=(i>=0)&(i<z.shape[1])&(j>=0)&(j<z.shape[0])
        v=z[j[sel],i[sel]]
        result[sel]=np.where(v<0,np.nan,v*.1)
    return result

@lru_cache(None)
def targets():
    f=features()
    v={k:np.array(p,dtype=float) for k,p in MARKS.items()}
    for k,i in TARGETS.items():
        x,y=f[i].centroid.coords[0]
        v[k]=np.array([x,y,{'Goat Island':16.,'Sequit Point':5.,'Hurricane Point':12.,'Point Sur':104.}[k]])
    return v

def rays(area,p,h,mark):
    aim=mark[:2];distance=np.linalg.norm(aim-p,axis=1)
    # Bound step size along a ray without building an entire landscape
    # grid. Discard the final 4 m, inside the subject itself.
    d=np.r_[np.arange(2.,160,1.),np.arange(160,800,3.),np.arange(800,6000,7.)]
    d=d[d<distance.max()-4]
    assert np.all(distance>7)
    q=p[:,None,:]+d[None,:,None]*units(aim-p)[:,None,:]
    y=ground(area,q)
    used=d<distance[:,None]-4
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
        env=np.degrees(np.arctan2(y[:,d<200]+np.nan_to_num(canopy)-origin[:,None],d[d<200]))
        env[~used[:,d<200]]=-999
        result[name]=dict(distance=distance,target=pitch,highAt=highAt,margin=margin,
            canopyCoverage=np.sum(used[:,d<200]&np.isfinite(canopy),axis=1)/np.maximum(1,used[:,d<200].sum(1)),
            envelopeMargin=np.minimum(margin,pitch-np.max(env,axis=1)))
    return result

def look(area,title,path,at,target,photo):
    g=survey()[path];p=follow(g,at)
    h=float(np.interp(at,*wheels(path)))
    direction=bearing(follow(g,at+5)-follow(g,at-5))
    mark=targets()[target]
    head=bearing(mark[:2]-p)
    tests=rays(area,p[None,:],np.array([h]),mark)
    return dict(name=title,path=path,station=at,utm=p.round(3).tolist(),altitude=round(h,3),
                forward=round(float(direction),2),target=target,id=TARGETS.get(target),
                photo=photo,aim=mark[:2].round(3).tolist(),aimHeight=float(mark[2]),bearing=round(float(head),3),
                turn=round(float((head-direction+180)%360-180),2),
                **{eye:{k:round(float(v[0]),4) for k,v in row.items()} for eye,row in tests.items()})

def build(dest):
    views={k:[look(AREA[k],*v) for v in group] for k,group in VIEWS.items()}
    write(dest/'profiles/sightlines.json',views)
    sweep={}
    for code,path,a,b,name in [('MEND','heeser',730,1350,'Goat Island'),
       ('PSUR','one',5320,6610,'Bixby Creek Bridge'),('PSUR','one',10340,13380,'Keepers’ houses'),
       ('LEOC','beach',550,1070,'Sequit Point')]:
        g=survey()[path];at=np.arange(a,b+1,5)
        p=follow(g,at);z=np.interp(at,*wheels(path))
        vec=follow(g,at+5)-follow(g,at-5)
        mark=targets()[name]
        turn=(bearing(mark[:2]-p)-bearing(vec)+180)%360-180
        t=rays(AREA[code],p,z,mark)
        rows=np.column_stack([at,p,z,turn]+[t[e][m] for e in ('low','chase') for m in ['margin','envelopeMargin']])
        sweep[name]=dict(path=path,stationCount=len(at),rows=rows.round(4).tolist())
        print(name,len(at),int((rows[:,7]>0).sum()),'above bare ground at chase height')
    write(dest/'profiles/reveal.json',dict(columns=['station','E','N','level','turn','low','lowWithCover','chase','chaseWithCover'],
         eyes=[1.15,3.4],units='metres, degrees. Positive margin clears the intervening ground. Cover uses only available returns in the first 200 m.',
         sweeps=sweep))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,default=HERE)
    build(p.parse_args().output)

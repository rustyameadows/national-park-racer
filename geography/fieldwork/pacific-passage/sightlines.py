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
from paths import HERE, AREA, write, read, TERRAIN
from heights import follow, units, ground, bearing
from plan import survey
from levels import wheels
from bridges import measured

# Aim heights are visual annotations in NAVD88 metres. Keep the difference
# between a named point (GNIS), a measured height and an inferred subject.
TARGETS={'Pyramid Peak':'dia-235762','Colonial Peak':'dia-116801','Cranberry Lake':'pas-2883117',
  'Pass Lake':'pas-5053797','Ebey’s Prairie':'pra-25661','Diablo Lake':'dia-5420365',
  'Thunder Arm bridge':'arm','Canoe Pass':'canoe','Deception Pass':'pass'}
MARKS={
  'Pyramid Peak':(636473,5392933,2190.),'Colonial Peak':(638280,5391526,2355.),
  'Diablo Lake':(639707,5396644,368.3),'Cranberry Lake':(525622,5360203,2.75),
  'Pass Lake':(527052,5363109,37.4),'West Beach':(524683,5361055,1.1),
  'Ebey’s Prairie':(522649,5338709,39.),'Beach turn':(521689,5337711,8.8),
  'Hill Road':(522109,5337119,47.),'The strait':(520900,5337140,1.0),
  'Nurse log':(430131,5301441,190.),'Maple crown':(430219,5301620,203.),
  'Ravine':(430327,5301568,190.),'Understory':(430248,5301433,189.)
}
VIEWS={
 'DIAB':[('Cascades beyond the lake','cascade',3170,'Colonial Peak','evd10'),
  ('The low crossing','cascade',5412,'Thunder Arm bridge','evd1'),
  ('First water','cascade',7524,'Diablo Lake','evd10'),
  ('The overlook','turnout',146,'Diablo Lake','evd4'),
  ('Pyramid over Thunder Arm','turnout',138,'Pyramid Peak','evd10')],
 'DECP':[('Pass Lake','strait',1470,'Pass Lake',None),
  ('Arch approach','strait',3868,'Canoe Pass','arch460-1'),
  ('On the island','strait',4168,'Deception Pass','arch458-9'),
  ('Steel from the west','point',1050,'Deception Pass','arch460-3'),
  ('Water at the apex','beach',700,'Cranberry Lake',None),
  ('West Beach','beach',1294,'West Beach',None)],
 'EBEY':[('The fields','landing',705,'Ebey’s Prairie','eve1'),
  ('Along the edge','landing',3010,'The strait','eve2'),
  ('The shore','landing',3690,'The strait','eve12'),
  ('Above the switchback','landing',3930,'Beach turn','eve12'),
  ('Looking south','bluff',1480,'Hill Road','eve3'),
  ('Looking back','landing',5060,'Ebey’s Prairie','eve4')],
 'OLYM':[('Close to the forest floor','classic',140,'Nurse log','evh3'),
  ('Looking up','classic',362,'Maple crown','evh4'),
  ('Across the bend','classic',647,'Ravine','evh13'),
  ('On the way home','classic',840,'Understory','evh13')],
}

@lru_cache(None)
def fields(area):
    items=[]
    for file in sorted((TERRAIN/'returns').glob(area+'*.json')):
        f=read(file)
        if f['classes']:
            with np.load(TERRAIN/'returns'/f['file']) as src:items.append((f,src['high'],2))
    # Older, unclassified cells supplement the island survey. They do
    # not replace newer measured heights where the footprints overlap.
    for k,f in read('data/legacy.json')['surveys'].items():
        if k.startswith(area):
            with np.load(TERRAIN/'legacy'/f['file']) as src:items.insert(0,(f,src['high'],4))
    return items

def mask(area,q):
    x,y=q[...,0],q[...,1]
    result=np.full(x.shape,np.nan,'f')
    for f,z,step in fields(area):
        west,_,_,north=f['bounds']
        i=np.floor((x-west)/step).astype(int)
        j=np.floor((north-y)/step).astype(int)
        sel=(i>=0)&(i<z.shape[1])&(j>=0)&(j<z.shape[0])
        v=z[j[sel],i[sel]]
        result[sel]=np.where(v==-32768,result[sel],v*.05)
    return result

@lru_cache(None)
def targets():
    v={k:np.array(p,dtype=float) for k,p in MARKS.items()}
    for name,q in measured().items():
        for k,src in TARGETS.items():
            if src==name:v[k]=q[len(q)//2,:3]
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
    # Pedestrian rock platform beside the loop, read directly in dia-rim.
    # The asphalt is screened by crowns. Preserve the walk from the car.
    foot={'The overlook':(639965.,5396939.),'Pyramid over Thunder Arm':(639975.,5396943.)}
    delta=0.
    if title in foot:
        pos=np.array(foot[title])
        delta=float(np.linalg.norm(p-pos))
        p,h=pos,float(ground(area,pos[None])[0])
    direction=bearing(follow(g,at+5)-follow(g,at-5))
    mark=targets()[target]
    head=bearing(mark[:2]-p)
    tests=rays(area,p[None,:],np.array([h]),mark)
    return dict(name=title,offPath=round(delta,2),path=path,station=at,utm=p.round(3).tolist(),altitude=round(h,3),
                forward=round(float(direction),2),target=target,id=TARGETS.get(target),
                photo=photo,aim=mark[:2].round(3).tolist(),aimHeight=float(mark[2]),bearing=round(float(head),3),
                turn=round(float((head-direction+180)%360-180),2),
                **{eye:{k:round(float(v[0]),4) for k,v in row.items()} for eye,row in tests.items()})

def build(dest):
    (dest/'profiles').mkdir(exist_ok=True,parents=True)
    views={k:[look(AREA[k],*v) for v in group] for k,group in VIEWS.items()}
    write(dest/'profiles/sightlines.json',views)
    sweep={}
    for code,path,a,b,name in [
       ('DIAB','cascade',5350,5600,'Thunder Arm bridge'),
       ('DIAB','cascade',7350,8050,'Diablo Lake'),
       ('DECP','point',769,1218,'Deception Pass'),
       ('DECP','beach',455,1120,'Cranberry Lake'),
       ('EBEY','landing',2830,3910,'The strait'),
       ('EBEY','bluff',790,2180,'Hill Road'),
       ('OLYM','classic',284,348,'Maple crown')]:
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

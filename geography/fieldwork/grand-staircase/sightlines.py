"""Sightlines in the game frames. Sighted terrain only, before foliage, road shaping and rails.

Low and chase are two survey heights. The moving-kart check also pulls the
eye back along the road tangent and includes a horizontal viewing cone.
"""
import argparse
from pathlib import Path
import numpy as np
from heights import ground,follow,units,bearing
from paths import HERE,DATA,AREA,write,features
from levels import wheels
from plan import survey,timing_axes
from controls import CAMP
from water import DROPS

TARGETS={'Powell Point':150538,'Wall of Windows':144893,'Silent City':169025,
         'Queen Victoria':144535,'Mount Hillers':28766,'Mount Ellen':96231,
         'Mount Ellsworth':96232,'Mount Holmes':105911,'Mount Pennell':233048,
         'Escalante Natural Bridge':117230}
HENRY=('Mount Ellen','Mount Pennell','Mount Hillers','Mount Holmes','Mount Ellsworth')
FIXED={
 # Measured cap in bryce/landmarks.gd. GNIS puts the label on a different fin.
 'Thor’s Hammer':[397198.5,4164598.5,2401.],
 'Two Bridges':[397300.,4164389.2,2331.6],
 'Lower Calf Creek Falls':DROPS['lower']['lip'],
 'Upper Calf Creek Falls':DROPS['upper']['lip'],
 'Eastern fins':[397293.4,4164481.3,None],'Canyon lip':[498234.5,4189214.8,None],
 'Domes':[462250,4187240,None],'East rim':[465489.8,4188816.4,None],
 'White saddle':[462610.3,4188606.4,None],'Escalante bridge':[463138,4181018,1590.],
 'Gulch wall':[473229,4190108,None],'Alcove':[473230.2,4190350.5,None],
 'Sandstone cap':[475910.4,4192654.,None],'Wingate':[476501,4194570,None],
 'Exit towers':[478578.5,4196532.4,None],'Slot wall':[473491.3,4190907.6,None],
 'The east gate':[479410,4197500,None]}
VIEWS={
 'AMPH':[('The first light','rim',83,'Powell Point','bry67'),
         ('The windows','peek',646,'Wall of Windows','bry60'),
         ('From Inspiration Point','rim',2536,'Eastern fins','bry45'),
         ('The overlook','rim',3692,'Thor’s Hammer','bry285'),
         ('Beside the race','classic',207,'Thor’s Hammer','bry48'),
         ('The side cleft','navajo',1405,'Two Bridges','bry46'),
         ('Below Sunrise','queens',1518,'Queen Victoria','bry80')],
 'HOGB':[('River crossing','highway',6024,'Escalante bridge','hog197'),
         ('Across the river','escalante',2517,'Escalante Natural Bridge','hog321'),
         ('At the falls','falls',4480,'Lower Calf Creek Falls','hog100'),
         ('Above the creek','pool',1456,'Upper Calf Creek Falls','hog112'),
         ('The pale domes','highway',13530,'Domes','hog112'),
         ('The exposed crest','highway',13768,'East rim','hog116'),
         ('The next bend','highway',15105,'White saddle','hog206')],
 'LCYN':[('Below the bend','burr',15430,'Gulch wall','lng142'),
         ('A ribbon of shade','burr',17775,'Alcove','lng359'),
         ('Singing Canyon','singing',57,'Slot wall','lng360'),
         ('A seam of gold','burr',21355,'Sandstone cap','lng354'),
         ('Inside the wall','burr',22928,'Wingate','lng360'),
         ('The gap','burr',26365,'Exit towers','lng358'),
         ('Out to the bench','burr',27703,'The east gate','lng292'),
         ('From the tent','canvas',14,'Mount Pennell','lng158')],
 'BURR':[('Before the descent','fold',485,'Mount Hillers','bur182'),
         ('High ledge','fold',5380,'Mount Pennell','bur169'),
         ('Looking through the Fold','fold',5575,'Mount Hillers','bur165'),
         ('First return','fold',5854,'Lower traverse','bur289'),
         ('Two turns down','fold',6538,'The throat','bur290'),
         ('Below the grade','fold',7320,'Canyon lip','bur288'),
         ('Strike Valley Overlook','strike',711,'Mount Pennell','bur183')]}
def targets():
    data=features()
    marks={k:[*data[i].centroid.coords[0],None] for k,i in TARGETS.items()}
    marks.update(FIXED)
    for k,rec in marks.items():
        if rec[2] is None:
            area='bry' if rec[0]<445000 else 'ctr'
            rec[2]=float(ground(area,np.asarray(rec[:2])))
    for k,d in [('Lower traverse',7220.),('The throat',7150.)]:
        marks[k]=[*follow(survey()['fold'],d),np.interp(d,*wheels('fold'))+1.16]
    return {k:np.array(v) for k,v in marks.items()}

def rays(area,p,h,target,radius=4.):
    distance=np.linalg.norm(target[:2]-p)
    step=np.r_[np.arange(1.,150,.55),np.arange(150,900,2.),np.arange(900,6500,6.),np.arange(6500,70000,15.)]
    d=step[step<distance-min(radius,distance*.12)]
    q=p+d[:,None]*units(target[:2]-p)
    y=ground(area,q)
    assert np.isfinite(y).all() and len(q)>0
    for eye,key in [(1.15,'low'),(2.12,'chase')]:
        pitch=float(np.degrees(np.arctan2(target[2]-h-eye,distance)))
        terrain=np.degrees(np.arctan2(y-h-eye,d))
        j=terrain.argmax()
        yield key,dict(distance=round(float(distance),3),target=round(pitch,4),
                 highAt=round(float(d[j]),2),margin=round(float(pitch-terrain[j]),4))

def look(area,title,path,at,key,photo,subjects):
    g=survey()[path];p=follow(g,at)
    assert 0<=at<=g.length
    h=float(np.interp(at,*wheels(path)))
    direction=bearing(follow(g,at+5)-follow(g,at-5))
    mark=subjects[key]
    head=bearing(mark[:2]-p)
    # For a summit test visibility of its ridge, ignoring the very last
    # 300 m occupied by the same summit. Preserve close obstructions.
    radius=300. if key in HENRY or key=='Powell Point' else 4.
    return dict(radius=radius,name=title,path=path,station=at,utm=p.round(3).tolist(),altitude=round(h,3),
                forward=round(float(direction),2),target=key,id=TARGETS.get(key),photo=photo,
                aim=mark[:2].round(3).tolist(),aimHeight=round(float(mark[2]),3),bearing=round(float(head),3),
                turn=round(float((head-direction+180)%360-180),2),**dict(rays(area,p,h,mark,radius)))
def through_fold():
    """Pairs separated by road distance. Never assume the two road levels meet."""
    g=survey()['fold']
    s,y=wheels('fold')
    x,z=np.meshgrid(np.arange(4980.,7001.,5.),np.arange(5480.,7831.,5.))
    ok=(z>=x+380)&(z<=x+1740)
    a=x[ok];b=z[ok]
    heading=units(follow(g,a+5)-follow(g,a-5))
    eye=follow(g,a)-heading*4.38
    base=follow(g,b)
    delta=base-eye
    distance=np.linalg.norm(delta,axis=1)
    head=(units(delta)*heading).sum(1)
    visible=(head>=np.cos(np.radians(50)))&(distance<680)&(distance>=26)
    samples=np.flatnonzero(visible)
    pairs=[]
    for j in range(0,len(samples),560):
        sel=samples[j:j+560]
        start=np.interp(a[sel],s,y)+2.12
        end=np.interp(b[sel],s,y)+1.16
        t=np.linspace(0,1,384)
        q=eye[sel,None]+delta[sel,None]*t[None,:,None]
        groundY=ground('ctr',q)
        separation=start[:,None]+(end-start)[:,None]*t-groundY
        ends=(np.minimum(t,1-t)[None,:]*distance[sel,None])
        gap=np.where(ends>4,separation,np.inf).min(axis=1)
        results=np.c_[a[sel],b[sel],b[sel]-a[sel],distance[sel],start-end,np.degrees(np.arccos(head[sel])),gap]
        pairs.append(results[gap>.035])
    q=np.vstack(pairs)
    return dict(columns=['follower','leader','along','across','drop','turnFromForward','bareClearance'],pairs=int(ok.sum()),
                inCone=int(len(samples)),clear=len(q),maxAlong=float(q[:,2].max()),
                rules='5 m horizontal sampling on both arms. Eye 2.12 m over bed, 4.38 m behind, aim 1.16 m up. Half angle 50 degrees. Test inner chord excluding first and last 4 m. No vegetation or constructed roadway. These are candidate views, not guaranteed overtakes.',
                rows=q[np.lexsort((q[:,1],q[:,0]))].round(3).tolist())

def build(dest):
    subjects=targets()
    views={k:[look(AREA[k],*v,subjects) for v in group] for k,group in VIEWS.items()}
    write(dest/'profiles/sightlines.json',views)
    horizon={}
    for key,axis,a in [('bench','burr',48800.),('rim','fold',5380.),('strike','strike',711.),('camp','canvas',14.)]:
        rec=[look('ctr',key,axis,a,t,'bur182',subjects) for t in HENRY]
        horizon[key]=rec
        print(key,[v['chase']['margin'] for v in rec],flush=True)
    pairs=through_fold()
    print('through Fold',pairs['clear'],pairs['maxAlong'],flush=True)
    for k,v in views.items():print(k,[(i['name'],i['chase']['margin']) for i in v])
    write(dest/'profiles/reveal.json',dict(ridges=horizon,fold=pairs))

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--output',type=Path,default=HERE)
    build(cli.parse_args().output)

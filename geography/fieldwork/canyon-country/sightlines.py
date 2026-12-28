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
from water import river
from arches import data,world,floor
TARGETS={'Castle Butte':242437,'Battleship Rock':212643,'Alhambra Rock':14673,'Rooster Butte':4758}
FIXED={'Gooseneck':(594416,4114038),'Far bend':(594680,4112614),'East bend':(595303,4114364),
       'West of the wash':(599315,4126730),'Seven Sailors':(604205,4122477)}
ROAD={'Cedar shelf':('ascent',3285.),'Above the apex':('ascent',2680.),
      'Lower straight':('valley',24726.),'Across the apron':('valley',24515.)}
VIEWS={
  'GOOS':[
    ('Alhambra on the skyline','neck',3950.,'Alhambra Rock','go4'),
    ('Down into the bend','point',42.6,'Gooseneck','go12'),
    ('Two necks away','point',42.6,'Far bend','go0'),
    ('From the east rim','riverbend',27.6,'East bend','go47')],
  'VALL':[
    ('The sailing ships','valley',2223.,'Seven Sailors','va25'),
    ('First red tower','valley',3850.,'Rooster Butte','va17'),
    ('Broadside','valley',8570.,'Battleship Rock','va13'),
    ('The castle','valley',11595.,'Castle Butte','va19'),
    ('Beyond the wash','valley',16680.,'West of the wash','va12'),
    ('The next climb','valley',24726.,'Cedar shelf','du0'),
    ('The road across the face','valley',24515.,'Above the apex','du3')],
  'MOKI':[
    ('Above the lower turns','ascent',2680.,'Across the apron','du23'),
    ('The road just raced','ascent',3285.,'Lower straight','du21'),
    ('Across the valley','ascent',3133.,'Rooster Butte','du9'),
    ('From Muley Point','ledge',50.,'Alhambra Rock','du3')],
  'NABR':[
    ('The distant span','sipapu',92.7,'sipapu','br41'),
    ('A closer angle','upper',592.,'sipapu','br170'),
    ('The thick bridge','kachina',208.5,'kachina','br10'),
    ('Above the last span','owachomo',83.,'owachomo','br137'),
    ('Below the crown','under',390.,'owachomo','br128')]}

def targets():
    marks={}
    geom=features()
    # The name point can be off the crown. Pick a high post in a small
    # registered patch for geological features and retain the ID.
    for k,x in {**{k:geom[i].centroid.coords[0] for k,i in TARGETS.items()},**FIXED}.items():
        if 'bend' in k or k=='Gooseneck':
            w=river()
            marks[k]=w[np.linalg.norm(w[:,1:3]-x,axis=1).argmin(),1:4]
        else:
            pts=np.mgrid[-60:61:2,-60:61:2].reshape(2,-1).T+x
            h=ground('mes',pts)
            marks[k]=[*pts[h.argmax()],h.max()]
    for k,(key,s) in ROAD.items():
        marks[k]=[*follow(survey()[key],s),np.interp(s,*wheels(key))+.35]
    for k in ('sipapu','kachina','owachomo'):
        rec,rows,_=data(k)
        u,a,b,h=rows[abs(rows[:,0]-rec['centre']).argmin()]
        marks[k]=[*world(k,[u,(a+b)*.5]),h-rec['nps']['thickness']*.5]
    return {k:np.asarray(v) for k,v in marks.items()}

def rays(area,p,h,target,radius=4.,arch=None):
    distance=np.linalg.norm(target[:2]-p)
    step=np.r_[np.arange(1.,150,.55),np.arange(150,900,2.),np.arange(900,6500,6.),np.arange(6500,70000,15.)]
    d=step[step<distance-min(radius,distance*.12)]
    q=p+d[:,None]*units(target[:2]-p)
    y=ground(area,q)
    if arch:y=floor(arch,q,y)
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
    arch=key if key in ('sipapu','kachina','owachomo') else None
    radius=1. if key in ROAD else (14. if arch else (20. if key in TARGETS else 4.))
    return dict(radius=radius,name=title,path=path,station=at,utm=p.round(3).tolist(),altitude=round(h,3),
                forward=round(float(direction),2),target=key,id=TARGETS.get(key),photo=photo,
                aim=mark[:2].round(3).tolist(),aimHeight=round(float(mark[2]),3),bearing=round(float(head),3),
                turn=round(float((head-direction+180)%360-180),2),**dict(rays(area,p,h,mark,radius,arch)))
def reciprocal():
    """Use two eye heights over the centreline. Test both directions.

    In the valley take a driver's forward cone of ±34 degrees. The view
    back down is an unrestricted turn of the camera. The target is 35 cm
    above the road. Exclude the last metre from the terrain intersection.
    """
    def path(k,s):
        g=survey()[k]
        p=follow(g,s)
        t=units(follow(g,s+3.)-follow(g,s-3.))
        h=np.interp(s,*wheels(k))
        return np.c_[p,h],t
    valley=np.arange(20900.,26135.,36.)
    climb=np.arange(1430.,4710.,32.)
    a,t=path('valley',valley)
    b,f=path('ascent',climb)
    d=units(b[None,:,:2]-a[:,None,:2])
    dist=np.linalg.norm(b[None,:,:2]-a[:,None,:2],axis=2)
    toward=np.sum(d*t[:,None],axis=2)>np.cos(np.radians(34))
    i,j=np.nonzero(toward&(dist>400))
    clear=np.zeros((len(a),len(b),2),bool)
    for start in range(0,len(i),128):
        u,v=i[start:start+128],j[start:start+128]
        left=a[u];right=b[v];forward=t[u];back=f[v]
        left=left.copy();right=right.copy()
        # The chase camera pulls back 4 m. Evaluate both views even
        # where only the first direction is inside the forward cone.
        for m,(src,dst,heading) in enumerate([(left,right,forward),(right,left,back)]):
            eye=src[:,:2]-4.*heading
            dr=np.linalg.norm(dst[:,:2]-eye,axis=1)
            step=np.r_[np.arange(1.,90.,1.),np.arange(90.,max(dr),3.)]
            q=np.minimum(step[None]/dr[:,None],1.-1./dr[:,None])
            side=eye[:,None,:]+q[:,:,None]*(dst[:,:2]-eye)[:,None,:]
            h=src[:,2,None]+2.12+q*(dst[:,2]-src[:,2]-1.77)[:,None]
            clear[u,v,m]=np.all(h>ground('mes',side),axis=1)
    ok=clear.all(axis=-1)
    rows=[]
    for n,m in enumerate(ok.sum(axis=0)):
        if not m:continue
        r=valley[ok[:,n]]
        gaps=np.where(np.diff(r)>36.1)[0]+1
        rows.append(dict(ascent=climb[n],samples=int(m),
                         runs=[[x[0],x[-1]] for x in np.split(r,gaps)]))
    assert ok.any()
    return dict(valley=valley.tolist(),climb=climb.tolist(),pairs=int(toward.size),
        tested=len(i),forward=int(clear[:,:,0].sum()),back=int(clear[:,:,1].sum()),
        both=int(ok.sum()),longest=round(float(dist[ok].max()),1),visible=rows)

def build(dest):
    subjects=targets()
    views={k:[look(AREA[k],*v,subjects) for v in group] for k,group in VIEWS.items()}
    for k,v in views.items():print(k,[(i['name'],i['chase']['margin']) for i in v],flush=True)
    write(dest/'profiles/sightlines.json',views)
    pairs=reciprocal()
    print('two-way',pairs['both'],pairs['tested'],pairs['longest'])
    write(dest/'profiles/reveal.json',pairs)

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--output',type=Path,default=HERE)
    build(cli.parse_args().output)

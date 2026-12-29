"""Where does the visible edge of a mountain actually land in a frame?

A single ray at the highest point can hit a nearer shoulder of the same
mountain. Compare the apparent crest of a small disc around that point
with both the foreground and the more distant skyline. No trees or haze.
"""
from pathlib import Path
import argparse
import numpy as np
from paths import HERE,AREA,read,write
from heights import ground
from sightlines import targets

# Interpretive framing windows in metres around each summit, independent
# of the data used to build the race and of the in-game photo assignments.
RADII={'North Dome':375,'Grand Sentinel':360,'Half Dome':480,'Pothole Dome':190,
       'Cathedral Peak':310,'Lembert Dome':480,'Mount Dana':550}
COUNT=65

def measure(area,v):
    q=np.array(v['utm'])
    centre=targets()[v['target']][:2]
    radius=RADII[v['target']]
    distance=np.linalg.norm(centre-q)
    width=np.degrees(np.arcsin(radius/distance))
    offsets=np.linspace(-1.,1.,COUNT)*width*(1.-1./COUNT)
    yaw=np.radians(v['bearing']+offsets)
    rays=np.column_stack([np.sin(yaw),np.cos(yaw)])
    d=np.r_[np.arange(2.,160,1.),np.arange(160,800,3.),np.arange(800,10000,7.),np.arange(10000,16000,14.)]
    p=q+rays[:,None,:]*d[None,:,None]
    terrain=ground(area,p)
    target=np.linalg.norm(p-centre,axis=2)<=radius
    assert np.all(target.any(axis=1)) and np.isfinite(terrain).all()
    near=(d<distance)&~target
    far=(d>=distance)&~target
    study=dict(name=v['name'],path=v['path'],station=v['station'],target=v['target'],gnis=v['id'],
               radius=radius,centreBearing=v['bearing'],field=round(2*width,4))
    for eye,key in [(1.15,'low'),(3.4,'chase')]:
        a=np.degrees(np.arctan2(terrain-v['altitude']-eye,d))
        lo=np.where(near,a,-90.).max(1)
        hi=np.where(far,a,-90.).max(1)
        mark=np.where(target,a,-90.)
        rim=mark.max(1)
        depth=d[mark.argmax(1)]
        head=rim-np.maximum(lo,hi)
        # A tenth of a degree keeps marginal ties on coarse posts out.
        againstSky=head>.1
        inFront=rim>lo+.1
        i=COUNT//2
        study[key]=dict(degreesAboveSkyline=round(float(2*width*againstSky.mean()),4),
             degreesInView=round(float(2*width*inFront.mean()),4),
             centrePitch=round(float(rim[i]),4),centreDistance=float(depth[i]),
             centreMargin=round(float(head[i]),4),centreBeforeSummit=round(float(distance-depth[i]),2),
             sample=np.column_stack([v['bearing']+offsets,depth,rim,lo,hi]).round(4).tolist())
    return study

def study(views):
    frames={k:[measure(AREA[k],v) for v in group if v['target'] in RADII] for k,group in views.items()}
    return dict(columns=['grid bearing','crest distance in metres','crest pitch','near pitch','far pitch'],
        method='65 bearings, maximum angle over the selected disc. Foreground and background measured separately out to 16 km. Clearance threshold 0.1 degree. No tree or building occlusion. The radius describes a composition, not a geographic boundary.',
        frames={k:v for k,v in frames.items() if v})

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--output',type=Path,default=HERE)
    path=cli.parse_args().output/'profiles'
    result=study(read('profiles/sightlines.json'))
    write(path/'rims.json',result)
    for k,rows in result['frames'].items():
        for v in rows:
            s=v['chase']
            print(k,v['name'],v['field'],s['degreesAboveSkyline'],s['degreesInView'],s['centreBeforeSummit'],s['centrePitch'])

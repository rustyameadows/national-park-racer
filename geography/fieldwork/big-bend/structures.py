"""Independent points at the dry crossing, tunnel and four camera stations."""
from argparse import ArgumentParser
from datetime import datetime, timedelta, timezone
from pathlib import Path
import json
import numpy as np
from scipy.spatial import cKDTree
from alignment import fitted
from heights import follow, units, ground, fine
from paths import DATA, digest, write

SECTIONS={
  'creek':('santa',5440),'tunnel':('village',29860),'pass':('chisos',7840),
  'vista':('sotolTurn',90),'landing':('santaEnd',105),'ledge':('boquillasView',819)
}
def date(gps):
    # LAS adjusted standard GPS seconds. GPS was 18 seconds ahead in this survey.
    return (datetime(1980,1,6,tzinfo=timezone.utc)+timedelta(seconds=float(gps)+1e9-18)).date().isoformat()

def inspect(cache,folder):
    book=json.loads((cache/'index.json').read_text())
    lines=fitted()
    for key,(road,centre) in SECTIONS.items():
        cloud=np.load(cache/(key+'.npy'))
        spec=book['sites'][key]
        track=lines[road]
        axis=np.arange(max(0,centre-168),min(track.length,centre+168),.1)
        path=follow(track,axis)
        lateral=units(np.gradient(path,axis=0))[:,::-1]*[1,-1]
        d,i=cKDTree(path).query(cloud[:,:2])
        lane=np.sum((cloud[:,:2]-path[i])*lateral[i],axis=1)
        s=axis[i]
        y=cloud[:,2]
        spec.update(dates=sorted({date(cloud[:,7].min()),date(cloud[:,7].max())}),path=road,
                    nearest='0.10 m station on fitted path, lateral metres positive right')
        if key=='creek':
            use=(cloud[:,3]==17)&(abs(lane)<6)
            assert use.sum()>5000
            spec.update(deckCount=int(use.sum()),extent_m=[round(float(s[use].min()),2),round(float(s[use].max()),2)],
                        width_m=np.percentile(lane[use],[.1,99.9]).round(2).tolist())
            core=use&(abs(lane)<2.8)
            # Retain every 7th core point as an independent residual.
            test=core&(np.arange(len(cloud))%7==0)
            coeff=np.polyfit(s[core&~test]-centre,y[core&~test],2)
            stats=np.percentile(np.abs(y[test]-np.polyval(coeff,s[test]-centre)),[50,95,100])
            spec.update(origin=centre,polynomial=coeff.tolist(),checkCount=int(test.sum()),residual_m=stats.round(3).tolist())
            start,end=5420,5479
        elif key=='tunnel':
            use=(cloud[:,3]<=2)&(abs(lane)<3.2)&(y<622.-.061*(s-29800)+.9)
            spec.update(opening_m=[round(float(s[use&(s<centre)].max()),2),round(float(s[use&(s>centre)].min()),2)])
            start,end=29794,29936
        else:
            use=(cloud[:,3]==2)&(d<1.8)
            start,end=max(int(axis.min())+2,centre-60),min(int(axis.max())-2,centre+60)
        sections=[]
        for station in range(start,end+1,2):
            sel=use&(s>=station-1)&(s<station+1)&(abs(lane)<2)
            xyz=follow(track,station)
            z=float(ground(xyz))
            n=int(sel.sum())
            h=round(float(np.median(y[sel])),3) if n else None
            sections.append([station,n,h,round(z,3)])
        spec['samples']=sections
        spec['sampleColumns']=['station_m','returns','median_z_m','bare_earth_m']
        if key in ('pass','vista','landing','ledge'):
            errors=[abs(z-h) for _,n,h,z in sections if n]
            spec['groundResidual_m']=np.percentile(errors,[50,95,100]).round(3).tolist()
        print(key,{k:v for k,v in spec.items() if k.endswith('_m') or k=='dates'})
    write(folder/'laser.json',book)

if __name__=='__main__':
    p=ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('--output',type=Path,default=DATA)
    a=p.parse_args()
    inspect(a.cache,a.output)

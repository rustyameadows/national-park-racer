"""Channel interpretation. The water itself is not measured.

Leave intermittent washes dry. Minimise lateral changes while following the
local low ground. Hold a narrow prior through the two relief breaks, inspect
profiles, then fit a downhill water line. Widths and pool levels are design.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d as blur,minimum_filter1d
from scipy.optimize import isotonic_regression
from paths import DATA,write,digest,read
from heights import sample,units,ground,fine
from streams import reaches

# NHD station, elevation controls, game sill and lip. The lower cascade
# uses the 126 ft published by BLM. The rest of the relief is stepped.
DROPS={
 'upper':dict(source='3DEP two metre relief break',start=467.,end=475.,
             lip=[460240.,4189832.,1815.3],pool=[460244.,4189822.,1787.8],radius=[4.8,6.6]),
 'lower':dict(source='https://www.blm.gov/visit/calf-creek-recreation-area-day-use-site',
             start=5197.,end=5208.,lip=[463015.,4186954.,1711.8],pool=[463023.,4186946.,1673.4],
             radius=[10.6,14.4])}
WIDTH={'escalante':4.6,'calf':1.45,'boulder':1.24,'deer':.9}

def fit(name,g):
    s,p,t=sample(g,2)
    normal=units(blur(t,4,axis=0,mode='nearest'))[:,::-1]*[1,-1]
    r=np.arange(-28.,29.)
    probe=p[:,None]+normal[:,None]*r[None,:,None]
    z=fine('ctr',probe)
    assert np.isfinite(z).all()
    # A small bias for continuity avoids tracing gullies and dry bars
    # beside the main channel.
    cost=np.minimum(z-z.min(axis=1)[:,None],8)+.0033*r**2
    dr=r[:,None]-r[None,:]
    penalty=.17*abs(dr)+.37*dr**2
    pick=np.empty(cost.shape,'i2')
    track=cost[0]
    for j in range(1,len(s)):
        v=track[:,None]+penalty
        pick[j]=np.argmin(v,axis=0)
        track=v.min(axis=0)+cost[j]
    ids=np.zeros(len(s),'i2')
    ids[-1]=track.argmin()
    for j in range(len(s)-1,0,-1):ids[j-1]=pick[j,ids[j]]
    lateral=blur(r[ids],1.6,mode='nearest')
    q=blur(p+normal*lateral[:,None],2.4,axis=0,mode='nearest')
    # Shorten excursions around very tight loops and simplify pauses.
    for _ in range(5):
        run=units(np.gradient(q,axis=0))
        a=np.einsum('ij,ij->i',run,t)
        w=blur(np.clip((.6-a)*2.,0,1),3)
        q+=(p-q)*w[:,None]*.56
    falls=DROPS.values() if name=='calf' else []
    for item in falls:
        a,b=item['start'],item['end']
        keep=np.minimum(1,np.maximum(0,np.maximum(a-s,s-b)) / 24.)
        keep=keep**2*(3-2*keep)
        lead,back=[np.asarray(item[k])[:2] for k in ('lip','pool')]
        tilt=(back-lead)/(b-a)
        world=lead+(s-a)[:,None]*tilt
        q=world+(q-world)*keep[:,None]
    t=units(np.gradient(q,axis=0))[:,::-1]*[1,-1]
    low=ground('ctr',q[:,None]+t[:,None]*np.arange(-2.,3.)[None,:,None]).min(axis=1)
    bed=minimum_filter1d(low,7,mode='nearest')
    base=blur(bed,2.3)+(.36 if name=='escalante' else .18)
    for item in falls:
        a,b=item['start'],item['end']
        upper,lower=item['lip'][-1],item['pool'][-1]
        before=(s<a)&(s>a-36)
        after=(s>b)&(s<b+46)
        base[before]=np.maximum(base[before],upper)
        base[after]=np.minimum(base[after],lower)
        dist=np.maximum(0,np.maximum(a-s,s-b))
        w=1-np.clip((dist-5)/14,0.,1.)
        base+=w*(np.interp(s,[a,b],[upper,lower])-base)
    zfit=isotonic_regression(base,increasing=False).x
    actual=fine('ctr',q)
    zplan=fine('ctr',p)
    error=lambda u:np.round(np.percentile(u,[50,90,98,100]),2).tolist()
    return np.c_[s,q,zfit].round(3),dict(metres=round(g.length,2),designHalfWidth=WIDTH[name],
        displacement=error(np.linalg.norm(q-p,axis=1)),
        mappedAboveWater=error(zplan-zfit),fitAboveWater=error(actual-zfit),
        fall=round(float(zfit[0]-zfit[-1]),2),stations=len(s))

def build():
    fitlines={};table={}
    for k,g in reaches().items():
        if k not in WIDTH:continue
        fitlines[k],table[k]=fit(k,g)
        print(k,table[k],flush=True)
    file=DATA/'water.npz'
    np.savez_compressed(file,**{k:np.rint(v*1000).astype('<i8') for k,v in fitlines.items()})
    write(DATA/'water.json',dict(file=file.name,sha256=digest(file),bytes=file.stat().st_size,columns=['flow station','easting','northing','game surface'],units='millimetres',
                               percentiles=[50,90,98,100],stats=table,falls=DROPS))

def channels():
    with np.load(DATA/'water.npz') as data:
        return {k:data[k]/1000. for k in data.files}

if __name__=='__main__':build()

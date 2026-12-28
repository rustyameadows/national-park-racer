"""Measured plan and relief for the three natural sandstone bridges.

The DEM only gives a single height. Retain both layers of the original
3DEP observations, then infer a cross section where the rock occludes
the stream. The arch soffits and the missing bed are game geometry.
"""
from functools import lru_cache
import numpy as np
from scipy.ndimage import gaussian_filter1d, gaussian_filter, map_coordinates
from scipy.interpolate import griddata
from scipy.spatial import cKDTree
from paths import DATA, read, write, digest
from laser import samples, SITES

# U increases along the bridge, V across its width. Metres from the survey
# marks in laser.py. NPS dimensions guide the invisible arch underside.
# span centre U, crown cutoff, floor cutoff, height/span/width/thickness
FRAME={'sipapu':(-5,1819.,1782.,67.,82.,9.5,16.),
       'kachina':(-5,1776.5,1742.,64.,62.,13.,28.),
       'owachomo':(10,1834.5,1820.,32.,55.,8.,3.)}

def axes(k):
    return np.eye(2)[::-1] if k=='sipapu' else np.eye(2)

def local(k,p):
    return (np.asarray(p)-SITES[k][:2])@axes(k)

def world(k,q):
    return np.asarray(q)@axes(k)+SITES[k][:2]

def package(k):
    q=samples(k)
    u,v=local(k,q[:,:2]).T
    z=q[:,2]
    at,cut,low,height,span,width,thickness=FRAME[k]
    roof=[]
    # Select rock within the strip, removing isolated high points at
    # trees, steep shoulders or perched boulders from the crest estimate.
    for s in np.arange(np.floor(at-span/2)-10,np.ceil(at+span/2)+11):
        idx=(abs(u-s)<.95)&(abs(v)<26)&(z>cut)
        assert idx.sum()>=5,(k,s,idx.sum())
        a,b=np.percentile(v[idx],[1,99])
        inside=idx&(v>=a)&(v<=b)
        roof.append([s,a,b,np.percentile(z[inside],88)])
    roof=np.array(roof)
    roof[:,1:]=gaussian_filter1d(roof[:,1:],1.25,axis=0,mode='nearest')
    assert np.isfinite(roof).all()
    centre=roof[abs(roof[:,0]-at).argmin()]
    # Minimum per 2 m cell approximates the thalweg. Fit across the
    # occlusion inside the low layer only, never from floor to roof.
    count=69;origin=-68.
    cols=np.floor((u-origin+1)/2).astype(int)
    rows=np.floor((v-origin+1)/2).astype(int)
    active=(z<low)&(cols>=0)&(cols<count)&(rows>=0)&(rows<count)
    terrain=np.full((count,count),np.inf)
    np.minimum.at(terrain,(rows[active],cols[active]),z[active])
    ok=np.isfinite(terrain)
    vv,uu=np.indices(terrain.shape)
    interp=griddata(np.argwhere(ok),terrain[ok],(vv,uu),method='linear')
    nearest=cKDTree(np.argwhere(ok)).query(np.c_[vv.ravel(),uu.ravel()])[1].reshape(terrain.shape)
    surface=gaussian_filter(np.where(np.isfinite(interp),interp,terrain[ok][nearest]),.8)
    model=dict(centre=at,anchor=SITES[k][:2],along=axes(k)[0].tolist(),
               nps=dict(height=height,span=span,width=width,thickness=thickness),
               points=len(q),high=int((z>cut).sum()),low=int((z<low).sum()),lowCells=int(ok.sum()),
               crest_m=round(float(centre[3]),2),bed_m=round(float(surface[34,34]),2),
               panels='https://www.nps.gov/nabr/planyourvisit/'+k+'bridge.htm',
               rows=roof.round(3).tolist())
    return model,np.rint((surface-1500)*32).astype('<i2'),ok

def build():
    reports={};arrays={}
    for k in FRAME:
        reports[k],arrays[k],arrays[k+'Measured']=package(k)
        info=reports[k]
        print(k,info['points'],info['crest_m'],info['bed_m'],info['lowCells'])
    path=DATA/'openings.npz'
    np.savez_compressed(path,**arrays)
    write(DATA/'openings.json',dict(file=path.name,sha256=digest(path),bytes=path.stat().st_size,
        columns=['along m','near edge m','far edge m','roof NAVD88 m'],bridges=reports,
        floor='U columns and V rows from −68 m to 68 m at 2 m. Relative to 1500 m, 1/32 m. Measured masks distinguish observed cells from estimates.'))

@lru_cache(None)
def data(k):
    rec=read('data/openings.json')['bridges'][k]
    with np.load(DATA/'openings.npz') as sheet:
        return rec,np.asarray(rec['rows']),sheet[k].astype('f')/32+1500

def ease(x):
    t=np.clip(x,0.,1.)
    return t*t*(3-2*t)

def floor(k,p,h):
    """Remove the DEM roof only under its volume and inside the opening."""
    rec,rows,ground=data(k)
    pts=np.asarray(p)
    uv=local(k,pts.reshape(-1,2))
    u,v=uv.T
    a,b=(np.interp(u,rows[:,0],rows[:,i]) for i in (1,2))
    limit=rec['nps']['span']*.5
    extra={'sipapu':5,'kachina':16,'owachomo':4}[k]
    w=ease((limit+5-abs(u-rec['centre']))/7)
    w*=ease((v-a+extra+4)/6)*ease((b+extra+4-v)/6)
    base=map_coordinates(ground,[(v+68)*.5,(u+68)*.5],order=1,mode='nearest')
    return np.asarray(h)-w.reshape(np.shape(h))*np.maximum(0,np.asarray(h)-base.reshape(np.shape(h)))

if __name__=='__main__':build()

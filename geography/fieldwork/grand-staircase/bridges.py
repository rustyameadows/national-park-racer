"""Reconstruct the grade and cross slope from USGS class 17 deck returns.

The terrain DEM has already been cleared of these bridges. Use the
centre lanes to avoid parapets, reject outliers, then check on every
fifth return held aside. World coordinates here are east / north / up.
"""
from functools import lru_cache
import numpy as np
import shapely as sh
from laser import samples

@lru_cache(None)
def profile(key,g,a,b):
    data=samples(key)
    raw=data[data[:,3]==17]
    if len(raw)<100:raise ValueError('Missing classified bridge deck for '+key)
    start=max(0,a-24)
    import shapely.ops as ops
    axis=ops.substring(g,start,b+24.)
    s=sh.line_locate_point(axis,sh.points(raw[:,:2]))
    def q(d):return sh.get_coordinates(sh.line_interpolate_point(axis,d))
    tangent=q(s+.4)-q(s-.4)
    right=tangent[:,::-1]*[1,-1]/np.linalg.norm(tangent,axis=1)[:,None]
    v=np.sum(right*(raw[:,:2]-q(s)),axis=1)
    s+=start
    mid=(a+b)/2
    field=(abs(v)<3.36)&(s>=a)&(s<=b)
    m=np.stack([np.ones_like(s),s-mid,v],axis=1)
    y=raw[:,2]
    train=field&(np.arange(len(v))%5!=0)
    mask=train.copy()
    for _ in range(5):
        f=np.linalg.lstsq(m[mask],y[mask],rcond=None)[0]
        error=np.abs(m@f-y)
        mask=train&(error<max(.073,3.8*np.median(error[mask])))
    bias,grade,bank=f
    quality=np.percentile(error[field&~train],[50,95])
    span=sh.get_coordinates(sh.line_interpolate_point(g,[a,b]))
    if mask.sum()<264 or quality[1]>.15 or abs(grade)>.061 or abs(bank)>.064:
        raise ValueError((key,len(raw),mask.sum(),quality,grade,bank))
    z=bias+grade*(np.array([a,b])-mid)
    return dict(classified=len(raw),lane=int(field.sum()),support=int(mask.sum()),check=int((field&~train).sum()),
                fromUTM=span[0].round(3).tolist(),toUTM=span[1].round(3).tolist(),endpoints=z.round(4).tolist(),
                grade=round(float(grade),6),bank=round(float(bank),6),median95=quality.round(4).tolist())

if __name__=='__main__':
    from levels import SPANS
    from plan import survey
    for k in ('river','wash'):
        line,a,b=SPANS[k]
        print(k,profile(k,survey()[line],a,b))

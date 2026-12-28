"""Fit each measured deck to USGS LPC class 17. Keep bare ground under the bridge.

The road inventory selects a neighbourhood, never the axis of the deck.
Trace the left and right edges in the long principal frame in overlapping
windows. Smooth the midpoints and regress height and banking against them.
The little S curve over Little Sur really does have appreciable crossfall.
"""
from pathlib import Path
import argparse
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d
from paths import DATA,digest,write,read,routes,ZONE
from heights import follow,sample,units
from clouds import parts

# NBI key, transported road, *rough* station limits, laser sources.
PICKS={
 'estuary':('10 0146','bigRiver',158,402,['10SDJ303502']),
 'rocky':('44 0036','one',3050,3440,['57062034','57062029']),
 'bixby':('44 0019','one',4050,4540,['57062029']),
 'little':('44 0020','one',9520,9760,['57102016']),
 'sequit':('53 0026','pch',2100,2300,['11SLT032100376800']),
 'park':(None,'beach',239,352,['11SLT032100376800']),
 'campground':(None,'camp',1000,1160,['11SLT032100376900'])}

def collect(cache):
    roads=routes()
    out={}
    for tile in sorted({t for *_,tiles in PICKS.values() for t in tiles}):
        data=np.vstack([np.column_stack(p[:3]) for p in parts(cache,tile,[17])])
        pts=sh.points(data[:,:2])
        for k,(_,key,a,b,tiles) in PICKS.items():
            if tile not in tiles:continue
            s=sh.line_locate_point(roads[key],pts)
            match=(s>a)&(s<b)&(sh.distance(pts,roads[key])<25)
            out[k+'_'+tile]=np.rint(data[match]*1000).astype('<i8')
    np.savez_compressed(DATA/'deck-points.npz',**out)

def polynomial(x,y,degree):
    a=np.polynomial.Polynomial.fit(x,y,degree)
    for _ in range(3):
        resid=y-a(x)
        use=abs(resid)<max(.06,np.median(abs(resid))*4.)
        a=np.polynomial.Polynomial.fit(x[use],y[use],degree)
    return a

def axis(k,xyz,road,lo,hi):
    o=xyz[:,:2].mean(0)
    t=np.linalg.svd(xyz[:,:2]-o,full_matrices=False)[2][0]
    # PCH has a broad, slightly skew crossing. Use the road direction as
    # the slicing frame to avoid bias from the angle of the abutment.
    if k=='sequit':t=units(np.array([.929,.37]))
    if np.dot(t,np.diff(follow(road,[lo,hi]),axis=0)[0])<0:t=-t
    n=t[::-1]*[1,-1]
    s=(xyz[:,:2]-o)@t
    d=(xyz[:,:2]-o)@n
    h=xyz[:,2]
    # Trim the skew edges rather than moving the first and last centres.
    a,b=np.percentile(s,[.4,99.6]);trim=3 if k=='sequit' else 1.45
    mid=np.linspace(a+trim,b-trim,round((b-a-2*trim)/1.5))
    edges=np.array([np.percentile(d[abs(s-i)<3.1],[1,99]) for i in mid])
    centre=edges.mean(1)
    if k in ('bixby','rocky'):
        # A straight section with circular approaches. Estimate a low-noise
        # tangent through the crown and let both abutments turn freely.
        from scipy.optimize import least_squares
        def hinges(x,p):
            a,b,c,d,left,right=x
            return a+b*p+c*np.minimum(0,p-left)**2+d*np.maximum(0,p-right)**2
        if k=='rocky':
            offset=polynomial(mid,centre,2)
        else:
            model=least_squares(lambda x:hinges(x,mid)-centre,[-3,.04,.004,.005,-43,63],
                bounds=([-10.,-.2,0,0,-75,35],[10.,.2,.015,.015,-25,90]),loss='soft_l1',f_scale=.12)
            def offset(p):return hinges(model.x,p)
    else:offset=polynomial(mid,centre,2 if k=='little' else 1)
    g=np.linspace(a,b,round((b-a)/2)+1)
    plan=o+np.outer(g,t)+np.outer(offset(g),n)
    side=d-offset(s)
    coeff=[]
    # Fit the asphalt surface, rejecting cars, raised kerbs and outliers.
    for i in g:
        use=abs(s-i)<6
        m=np.column_stack((np.ones(len(s)),s-i,side))
        for _ in range(4):
            coeffs=np.linalg.lstsq(m[use],h[use],rcond=None)[0]
            use&=(abs(m@coeffs-h)<.14)
        coeff.append(coeffs)
    alt,_,cross=np.array(coeff).T
    level=polynomial(g,alt,2)
    bank=gaussian_filter1d(cross,3)
    # Project each return to the fitted line for residuals.
    err=h-level(s)-side*np.interp(s,g,bank)
    return np.column_stack((plan,level(g),bank)),dict(
        betweenEdges=float(np.median(np.diff(edges,axis=1)).round(3)),
        residualsMetres=np.percentile(abs(err),[50,90,98]).round(4).tolist())

def measure():
    roads=routes();inventory=read('data/banks.json')['bridges']
    f=DATA/'deck-points.npz'
    spans={}
    with np.load(f) as data:
        for k,(key,road,l,u,tiles) in PICKS.items():
            p=np.vstack([data[k+'_'+tile] for tile in tiles])/1000.
            b=inventory.get(key,{})
            plan,stats=axis(k,p,roads[road],l,u)
            span=sh.LineString(plan[:,:2])
            stats['sourceLength']=b.get('structure_len_mt_049')
            stats['classifiedLength']=round(span.length,3)
            stats['maxAxisShift']=round(sh.distance(sh.points(plan[:,:2]),roads[road]).max(),3)
            spans[k]=dict(road=road,number=key,tiles=tiles,returns=len(p),**stats,
                     samples=plan.round(5).tolist())
            print(k,len(p),round(span.length,1),
                  stats['maxAxisShift'],stats['residualsMetres'],plan[0].round(2),plan[-1].round(2))
    return dict(file=f.name,bytes=f.stat().st_size,sha256=digest(f),
         columns=['easting','northing','NAVD88','rightHandCrossfall'],
         percentiles=[50,90,98],spans=spans)

def measured():
    return {k:np.asarray(v['samples']) for k,v in read('data/spans.json')['spans'].items()}

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--collect',type=Path)
    a=p.parse_args()
    if a.collect:collect(a.collect)
    write(DATA/'spans.json',measure())

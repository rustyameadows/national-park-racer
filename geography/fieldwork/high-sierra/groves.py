"""Infer the protected stems from two independent height bands of airborne returns.

Use high, isolated crowns as a prior. Candidate trunks need an arc of tall
vertical columns, a hollow interior and support from both height ranges.
These are rendering anchors, not an inventory of species or biological sizes.
"""
from pathlib import Path
import argparse
from functools import lru_cache
import numpy as np
from scipy.ndimage import gaussian_filter,maximum_filter,minimum_filter
from scipy.spatial import cKDTree
from laser import OUTPUT,SURVEYS
from paths import read,write,DATA,digest

@lru_cache(None)
def offsets(r):
    # Quarter metre positions on the perimeter of a circle.
    t=np.arange(64)*np.pi/32
    return np.unique(np.rint(r*np.c_[np.cos(t),np.sin(t)]).astype('i'),axis=0)

def hypotheses(pts,weight,lo,hi):
    size=81
    radius=size//2
    best=[]
    candidates=tuple(range(lo,hi+1))
    ix=(pts+radius).astype('i')
    for r in candidates:
        off=offsets(r)
        votes=(ix[:,None,:]+off[None,:,:]).reshape(-1,2)
        ok=np.all((votes>=0)&(votes<size),axis=1)
        u,v=votes[ok].T
        scores=np.bincount(v*size+u,np.repeat(weight,len(off))[ok],minlength=size*size).reshape(size,size)
        scores=gaussian_filter(scores,.86)
        j,i=np.unravel_index(scores.argmax(),scores.shape)
        best.append((scores[j,i]/np.sqrt(r),i-radius,j-radius,r))
    return sorted(best,reverse=True)[:5]

def stem(point,xy,hits,lower,upper,height):
    # Fit a circle in a window beneath the crown. Restrict adjustment so a
    # neighbouring bole cannot drag a candidate across the full window.
    prior=np.subtract(xy,point)
    scale=4.
    weight=np.clip((hits.astype('f')-5.)/5.,.12,2.)**1.7
    high=int(np.clip((height-34)*.35,5,20))
    choices=[]
    for score,x,y,r in hypotheses(prior*scale,weight,2,high):
        centre=np.array([x,y])/scale
        radius=r/scale
        for step in range(4):
            d=prior-centre
            length=np.linalg.norm(d,axis=1)
            fine=(np.abs(length-radius)<(.48-.048*step))&(length>.04)
            if fine.sum()<6:break
            u=weight[fine]
            A=np.column_stack((d[fine]/length[fine,None],np.ones(len(u))))
            move=np.linalg.lstsq(A*u[:,None],(length[fine]-radius)*u,rcond=None)[0]
            centre+=np.clip(move[:2],-.17,.17)
            radius=float(np.clip(radius+move[2],r/scale-.27,r/scale+.27))
        if radius<.43 or radius>5.2 or np.linalg.norm(centre)>9.5:continue
        d=prior-centre
        length=np.linalg.norm(d,axis=1)
        arc=np.abs(length-radius)<.28
        count=int(arc.sum())
        if count<7:continue
        radii=length[arc]
        angles=(np.arctan2(d[arc,1],d[arc,0])+np.pi)*6/np.pi
        sectors=len(set(np.floor(angles).astype(int)%12))
        supported=(lower[arc]>=2)&(upper[arc]>=2)
        verified=int(supported.sum())
        interior=(length<radius-.37)
        if sectors<6 or verified<5 or (weight[interior].sum()>.21*weight[arc].sum()):continue
        robust=float(np.median(np.abs(radii-radius)))
        value=score*(1+.04*sectors)*max(.36,1.-.08*np.linalg.norm(centre))/(.15+robust)
        choices.append([value,*list(point+centre),radius,count,sectors,verified,robust])
    return max(choices) if choices else None

def study(name):
    info=read('data/laser.json')['surveys'][name]
    file=OUTPUT/(name+'.npz')
    assert digest(file)==info['sha256']
    with np.load(file) as field:
        top=field['canopy'].astype('f')*.1
        columns=field['columns']
    # Reject an unsupported highest pixel. Smooth just inside the crown.
    h=gaussian_filter(top,.76)
    mask=(h>=42)&(h==maximum_filter(h,13))
    z,x=np.nonzero(mask)
    n=np.bitwise_count(columns[:,2])
    keep=n>=6
    m=columns[keep,2]
    xy=columns[keep,:2].astype('f')*.25+.125
    count=n[keep]
    lower=np.bitwise_count(m&63);upper=np.bitwise_count(m>>6)
    tree=cKDTree(xy)
    rows=[]
    for e,north in sorted(zip(x,z),key=lambda a:-h[a[1],a[0]]):
        at=np.array([e+.5,north+.5])
        ids=np.asarray(tree.query_ball_point(at,12),int)
        if len(ids)<7:continue
        roof=top[max(0,north-3):north+4,max(0,e-3):e+4]
        ht=float(np.median(np.sort(roof.ravel())[-3:]))
        fit=stem(at,xy[ids],count[ids],lower[ids],upper[ids],ht)
        if fit is None:continue
        score,a,b,r,c,sectors,matched,error=fit
        rows.append((score,a,b,r,c,sectors,matched,error,*at,ht))
    # Where two crowns vote for a single stem retain the stronger arc.
    chosen=[]
    for score,a,b,r,c,sectors,matched,error,e,north,ht in sorted(rows,reverse=True):
        if any((a-u)**2+(b-v)**2<(radius+r+.65)**2 for u,v,radius,*_ in chosen):continue
        chosen.append([round(float(a),2),round(float(b),2),round(r,2),round(ht,1),
                       float(e),float(north),c,sectors,matched,round(error,3)])
    print(name,len(x),'crowns',len(chosen),'arcs',sum(a[2]>1.45 for a in chosen),'large',flush=True)
    return dict(origin=info['origin'],candidates=len(x),stems=chosen)

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--only',nargs='+',choices=SURVEYS)
    opt=parser.parse_args()
    if opt.only and (DATA/'groves.json').is_file():
        out=read('data/groves.json')
    else:
        out=dict(columns=['stem E','stem N','radius','top height above ground','crown E','crown N',
                          'observed columns','occupied sectors of 12','both bands','median radial error'],
             units='Metres relative to southwest tile corner. Radius is a fit to lower columns above 1.25 m, not diameter at breast height.',
             caveat='Common species not assigned. This method misses obscured stems and can mistake foliage for wood. Inspect individual large anchors.',
             areas={})
    for k in opt.only or SURVEYS:
        out['areas'][k]=study(k)
        out['areas']={n:out['areas'][n] for n in SURVEYS if n in out['areas']}
        write(DATA/'groves.json',out)
if __name__=='__main__':main()

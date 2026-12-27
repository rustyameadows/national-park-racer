"""A repeatable lava surface and the larger blocks that break its silhouette.

The survey sets ground elevation and the boundaries between exposed flows and
older vegetated areas. These sub-metre textures are authored and do not imply
that the source rasters resolve individual folds, cracks or blocks.
"""
from functools import lru_cache

import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

from survey import smooth,unit

SIDE=1024


@lru_cache
def material():
    """Periodic metre-scale pahoehoe lobes cut by a second joint network.

    RG are the horizontal components of the relief normal. B is valley
    occlusion and A marks light-catching crests. Every octave wraps, including
    the derivatives at pixel zero. The GPU builds the remaining mip levels.
    """
    n=SIDE
    rng=np.random.default_rng(4082)
    y,x=np.mgrid[:n,:n].astype('f')

    def roll(pitch):
        field=rng.standard_normal((n//pitch,)*2,dtype='f')
        v=map_coordinates(field,[y/pitch,x/pitch],order=3,mode='grid-wrap')
        return v/np.std(v)

    def cells(u,v,count):
        sites=rng.random((count,2))*n
        # Repeat both axes even if the domain warp passes the seam twice.
        d,idx=cKDTree(sites,boxsize=n).query(np.c_[u.ravel(),v.ravel()]%n,k=2)
        dx,dy=((sites[idx[:,0]]-sites[idx[:,1]]+n*.5)%n-n*.5).T
        sep=np.maximum(.1,np.hypot(dx,dy))
        boundary=(d[:,1]**2-d[:,0]**2)/(2*sep)
        return boundary.reshape(n,n).astype('f'),d[:,0].reshape(n,n).astype('f'),idx[:,0].reshape(n,n)

    def diffusion(v,size):
        return gaussian_filter(v,size,mode='wrap')

    # The larger curved cooling fronts, then folds aligned with each
    # advancing lobe. A second, harder joint network cuts across the folds.
    u=x+roll(128)*15+roll(32)*3.4+roll(8)*.61
    v=y+roll(128)*23+roll(32)*3.1+roll(8)*.44
    seam,radius,plate=cells(u,v,95)
    low=roll(64)
    scale=rng.uniform(.56,1.18,95).astype('f')[plate]
    crown=scale*(1.-np.exp(-.071*seam))
    ridge=smooth(0,22,seam)*(.54+.19*low)
    phase=.55*radius+.19*roll(4)+.6*roll(16)
    fold=(1.-np.abs(np.cos(phase*.5))**.71)*ridge
    fold+=.31*ridge*np.sin(.51*phase+.64*low)
    lip=diffusion(crown,2.61)-.3*fold
    crack,_,rock=cells(x+2.36*roll(32)+.88*roll(8)+.56*roll(2),
                       y+3.1*roll(32)+1.2*roll(8)+.41*roll(2),202)
    hardness=smooth(-.84,1.24,roll(128)+.51*roll(32))
    opening=(.72+.46*roll(32)+.21*roll(4)).clip(.42,2.7)
    joint=1.-smooth(0.,opening*2.69,crack)
    crust=rng.uniform(-.074,.156,202).astype('f')[rock]*smooth(0.,5.,crack)
    relief=lip+.15*low+.096*roll(32)+.056*roll(8)+.023*roll(2)
    relief+=hardness*(crust-.37*joint-.176*np.exp(-.192*crack))
    relief=diffusion(relief,.64)
    def fall(dim):
        return (np.roll(relief,1,axis=dim)-np.roll(relief,-1,axis=dim))*6.71
    slope=unit(np.stack([fall(1),np.ones_like(x),fall(0)],axis=-1))
    occlusion=.88+.62*(relief-diffusion(relief,7))+.29*(relief-diffusion(relief,19))
    occlusion-=.36*hardness*joint+.63*np.exp(-.52*seam)
    crest=.37+.37*relief+.164*slope[:,:,1]-.19*hardness*joint-.035*roll(2)
    data=np.stack([.5+.5*slope[:,:,0],.5+.5*slope[:,:,2],occlusion,crest],axis=-1)
    return np.clip(np.rint(data*255),0,255).astype('u1').reshape(-1,4)

# A few well-defined crater windows need to keep their forests and their
# floors distinct even where the source averages both into one pixel.
def crater_mask(pts,y):
    x,z=pts.T
    iki=((x+5129)/942)**2+((z+7150)/494)**2
    floor=(iki<1.064)&(y<440)
    pit=((x+5181)/129)**2+((z+4873)/109)**2
    scar=(pit<1.08)&(y<445)
    return floor|scar


def plates(seed,div,slab):
    """Two lobes on one flow front, or a slab broken into offset faces."""
    from geometry import column, join, transform, place, unit
    items=[]
    for j in range(3 if div>4 else 2):
        spec=([(-.76,.177),(-.19,.461),(.28,.53),(.44,.466),(.47,.17),(.53,.015)] if slab
              else [(-.72,.16),(-.07,.51),(.19,.444),(.44,.28),(.55,.044)])
        # Spin by a fraction of a facet, including at the distant LOD.
        # Twisting past the next facet folds a ring back through itself.
        v,i=column(spec,div,31,phase=(.14+.065*j)*2*np.pi/div,
                   ruffle=.27 if slab else .29,seed=seed*97+j)
        # Close the crest. An open last ring leaves pinholes that flash in
        # both the sunlight and shadow passes when the camera moves.
        rim=len(v)-div-1
        arc=np.arange(rim,len(v)-1,dtype='<u4')
        peak=v[-1].copy()
        peak[:6]=[0,spec[-1][0]+.011,0,0,1,0]
        v[rim:,1]=spec[-1][0]
        v[rim:,3:6]=[0,1,0]
        fan=np.stack([arc,arc+1,np.full_like(arc,len(v))],axis=-1)
        i=np.concatenate((i,fan.ravel()))
        v=np.vstack((v,peak))
        tilt=.32 if slab else .075
        v[:,1]+=tilt*v[:,0]
        v[:,3]-=tilt*v[:,4]
        v[:,3:6]=unit(v[:,3:6])
        v[:,6:9]*=np.clip(.69+.67*v[:,1:2],.37,1.)
        q=[[0.,0.,0.],[.13,-.023,.27],[-.36,-.061,.016]][j]
        size=[[1.,.84,1.],[.56,.84,.51],[.39,.6,.68]][j]
        items.append(transform((v,i),place(q,size,(j*2.11 if slab else j*.63))))
    return join(items)


def floes(g,p,garden):
    from geometry import poses
    from forest import tint
    rng=np.random.default_rng(612)
    # Tilt the long axes to the local terrain. Slightly overlap successive
    # lobes in bands. Leave the full driving width, bridges and paths clear.
    for k in range(2):
        g.models['flow'+str(k)]=[(plates(k+101,10,k),0,72),
                                 (plates(k+101,5,k),72,227),
                                 (plates(k+101,4,k),227,545)]
    for pitch,dist in [(2.67,52),(7.23,172)]:
        pts,gap,i=garden.samples(pitch,dist)
        x,z=pts.T
        y=p.field(x,z)
        green,_=garden.bio.at(pts)
        near=pitch<4
        valid=(gap>(.81 if near else 36))&(green<.464)&(p.kind[p.index(x,z)]<80)
        valid&=garden.reserve(pts,.92)
        slopeX=(p.field(x+2,z)-p.field(x-2,z))*.25
        slopeZ=(p.field(x,z+2)-p.field(x,z-2))*.25
        grade=np.hypot(slopeX,slopeZ)
        valid&=grade<.85
        band=.46+.23*np.sin(.061*x+.036*z)+.166*np.cos(.21*z-.047*x)+.1*np.sin(.76*x+.21*z)
        floor=crater_mask(pts,y)
        amount=(.92-.76*smooth(.112,.397,green))*(.065+1.37*band)*np.where(floor,.46,1.)
        amount*=smooth(52 if near else 172,32 if near else 106,gap)
        ok=valid&(rng.random(len(x))<amount)
        size=np.minimum(rng.uniform(.79,2.31,sum(ok))*pitch,gap[ok]*1.08)
        width=size*rng.uniform(.39,.94,len(size))
        high=np.minimum(rng.uniform(.067,.36,len(size))*width,.57+grade[ok]*2.6)
        high[~floor[ok]]*=1.29
        if not near:high*=1.21
        up=unit(np.c_[-slopeX[ok],np.ones(sum(ok)),-slopeZ[ok]])
        theta=.54+.35*np.sin(x[ok]*.011+z[ok]*.027)+rng.normal(0,.33,len(size))
        v=np.c_[np.cos(theta),np.zeros(sum(ok)),np.sin(theta)]
        side=unit(np.cross(v,up))
        along=unit(np.cross(up,side))
        palette=['3b3941','48454a','524c4d','4b4847','464348','55535c','4b494a','5c5550']
        hsv=tint(palette,rng.random(len(size)),rng.uniform(.78,1.1,len(size)))
        at=np.c_[x[ok],y[ok]-.013,z[ok]]
        items=poses(at,along*size[:,None],up*high[:,None],side*width[:,None],hsv,rng.random(len(size)))
        angular=rng.random(sum(ok))<np.clip(.28+grade[ok]*1.67,.08,.94)
        # At Kealakomo, leave room for the grass bands to root between
        # lobes. Thin after generating the poses so the rest of both
        # districts keeps exactly the same geometry and contact patches.
        from caldera import shelf
        bands=shelf(x[ok],z[ok])*smooth(.147,.304,green[ok])
        visible=np.random.default_rng(4143+int(pitch)).random(len(size))>=bands*1.49
        for k in range(2):g.group('flow'+str(k),items[visible&(angular==k)])
        # The driving contact uses both complete meshes and their exact
        # transforms. A cylinder here would repel karts from the centre
        # of an otherwise driveable shoulder and miss its raised edges.


def hills(g,p,garden):
    """Dense crowns on the walls, a sharp edge at the frozen lava lake."""
    from geometry import place
    from forest import tint
    rng=np.random.default_rng(5052)
    # Sample both sides of the cone and the pit at the turnoff. In plan,
    # steep slopes occupy very little surface even though they fill the view.
    for bounds,n in [((-6079,-7781,-4080,-6557),74590),
                     ((-5554,-5135,-4850,-4564),9752)]:
        x0,z0,x1,z1=bounds
        pts=rng.uniform([x0,z0],[x1,z1],(n,2))
        x,z=pts.T
        y=p.field(x,z)
        cover,density=garden.bio.at(pts)
        d,i=garden.lanes.query(pts)
        grade=np.hypot(p.field(x+2,z)-p.field(x-2,z),p.field(x,z+2)-p.field(x,z-2))*.25
        valid=(d>garden.width[i]+5.)&~crater_mask(pts,y)
        if z0>-5500:
            # The sheer pit face carries moss and isolated shrubs only.
            valid&=(grade<.76)&(y>459)
        valid&=(cover>.47)&(rng.random(n)<smooth(.14,.86,grade)*smooth(.48,.72,cover)*.89)
        valid[valid]&=garden.sight(pts[valid],.42)|(grade[valid]>.82)
        size=rng.uniform(3.6,11.,sum(valid))
        shade=tint(['343e2c','4c573b','394833','575e37','384532','465236','3d4c31'],
                   rng.random(len(size)),rng.uniform(.78,1.17,len(size)))
        angle=rng.random(len(size))*6.28
        # Keep the broad canopy silhouettes on the far walls. On the
        # western stair a lower crown can otherwise appear to sit on the
        # upper road. Test the full spread of each tree on both banks.
        gap=(d-garden.width[i])[valid]
        near=gap<22.+size
        scale=np.minimum(size,.74*gap)
        from rimwoods import retain
        regular=retain(pts[valid],angle/6.28)
        back=~near&regular
        near&=regular
        g.group('hillside',place(np.c_[x[valid],y[valid]-scale*.19,z[valid]][back],
                      np.c_[scale,scale*.914,scale][back],angle[back],shade[back]))
        # In the near band the driver can see beneath the foliage. Replace
        # the simplified masses with rooted trees and individual fronds.
        # Use a separate sequence to preserve both surveys and the far rim.
        stalk=np.minimum(scale*.103,.11*gap)
        if np.any(near):
            g.group('treeLehua',place(np.c_[x[valid],y[valid]-.26,z[valid]][near],
                        np.c_[stalk,.92*stalk,stalk][near],angle[near],shade[near]))
    rim_bank(g,p,garden)


def rim_bank(g,p,garden):
    """Ferns and young growth on the cut banks above the 1959 lake."""
    from geometry import place
    from forest import tint
    rng=np.random.default_rng(612384)
    r=p.area.by['iki']
    count=25462
    s=rng.random(count)*r.axis[-1]
    side=rng.choice([-1.,1.],count)
    q=r.pos(s,side*(r.half+rng.uniform(.81,15.,count)))
    pts=q[:,[0,2]]
    x,z=pts.T
    y=p.field(x,z)
    d,i=garden.lanes.query(pts)
    gap=d-garden.width[i]
    cover,woods=garden.bio.at(pts)
    steep=np.hypot(p.field(x+1,z)-p.field(x-1,z),p.field(x,z+1)-p.field(x,z-1))*.5
    damp=(.46+.27*np.sin(.77*x+.38*z)+.23*np.cos(.39*x-.46*z))
    # Maintain the open shoreline of the old lake. Small roots hold in
    # cracks on the face, large ferns grow on the benches.
    keep=~crater_mask(pts,y)&(gap>1.03)&(y>435)&(cover>.453)
    keep&=garden.reserve(pts,.85)&garden.sight(pts,.18)
    keep&=rng.random(count)<damp*smooth(.15,.9,steep)*smooth(.43,.74,cover)*1.52
    shade=tint(['3c7731','739534','649141','4f891f','407e39','6e9539'],
               rng.random(count),rng.uniform(.82,1.07,count))
    size=np.minimum(rng.uniform(.54,1.44,count),gap*.47)
    yaw=rng.random(count)*np.pi*2
    fern=keep&(gap>2.98)&(steep<1.13)&(rng.random(count)<.24)
    spray=keep&~fern&(rng.random(count)<.58)
    for mask,key,w,h in [(fern,'treeFern',.81,.85),(spray,'ti',.86,.84),
                          (keep&~(fern|spray),'treeSprout',1.06,1.03)]:
        g.group(key,place(np.c_[x[mask],y[mask]-.094,z[mask]],
                     size[mask,None]*[w,h,w],yaw[mask],shade[mask],rng.random(sum(mask))))

"""Broken talus, grass and reeds around the roads, viewpoints and river corridor.

These are deterministic game silhouettes. The bank, cover, slope, building
keep-outs and access paths follow the same sheet as the wheel probes.
"""
import numpy as np
from scipy.spatial import cKDTree
from geometry import place, grid, column, join, rgb
from bend import smooth, unit

def tussock(n,reed,seed):
    rng=np.random.default_rng(seed)
    pieces=[]
    for i in range(n):
        angle=i*2.39996
        d=np.array([np.cos(angle),0.,np.sin(angle)])
        t=np.array([d[2],0.,-d[0]])
        tip=1.59 if reed else .586
        o=d*rng.uniform(.023,.29)-[0,.126,0.]
        w=rng.uniform(.013,.035) if reed else rng.uniform(.028,.062)
        scale=rng.uniform(.68,1.32)
        p=np.array([o,o+[0,tip*.656,0]+d*.092,o+d*(.173 if reed else .295)+[.179,tip*scale,0]])
        f=np.array([1.,.79,.071])[:,None]*w
        if n<10:f*=2.44
        tint=rgb(['7c944b','95a555','acb269'][i%3] if reed else ['d0a85a','b58a46','a29b54'][i%3])
        c=tint*np.array([.386,.834,1.047])[:,None]
        verts,ix=grid(np.stack([p-f*t,p+f*t],axis=1),c[:,None,:],12)
        verts[:,3:6]=unit(verts[:,3:6]*.24+d*.64+[0,.68,0])
        pieces.append((verts,ix))
    return join(pieces)

def scatter(g,p):
    rng=np.random.default_rng(435891)
    area=p.area
    pad=np.array(g.pads)
    away=cKDTree(pad[:,:2])
    g.models['reeds']=[(tussock(28,True,51),0,72),(tussock(9,True,51),72,347)]
    g.models['bunch']=[(tussock(17,False,17),0,54),(tussock(6,False,17),54,246)]
    # Irregular, low branches read at the scale of a hillside where an
    # individual leaf would cover a tiny fraction of a pixel.
    brush=column([(-.61,.059),(-.021,.517),(.322,.406),(.59,.025)],7,19,phase=.31,ruffle=.392,seed=48)
    nub=column([(-.56,.041),(.089,.536),(.516,.027)],5,19,phase=.58,ruffle=.37,seed=23)
    g.models['brush']=[(brush,0,318),(nub,318,1157)]
    g.spacing.update(reeds=45,bunch=47,brush=134)
    def emit(model,xyz,scale,tint):
        if not len(xyz):return
        g.group(model,place(xyz,scale,rng.uniform(0,6.283,len(xyz)),tint,rng.random(len(xyz))))
    def sample(q):
        x,z=q.T
        h=p.field(x,z)
        d,j=away.query(q)
        gap=np.minimum(area.gap(q),d-pad[j,2])
        wet,water=p.basin.river(x,z)
        slope=np.hypot(p.field(x+2,z)-p.field(x-2,z),p.field(x,z+2)-p.field(x,z-2))*.25
        return h,gap,wet,slope
    # Alluvial fans and islands of cane. Keep a sightline across the river
    # from both low-angle camera stations, with loose gravel at the foot.
    for key,at,radius,count in [('bank',197,274,5404),('canyonWalk',745,282,6182),('landing',220,136,1395),
                               ('cottonEnd',182,240,1739),('boquillasView',815,332,3985)]:
        root=area.by[key].pos(at)[[0,2]]
        seeds=root+rng.uniform(-radius,radius,(count,2))
        q=np.repeat(seeds,7,axis=0)+rng.normal(0,1.58,(7*count,2))
        h,gap,wet,slope=sample(q)
        r=np.linalg.norm(q-root,axis=1)
        dry=(gap>.54)&(slope<.44)&(wet>.279)
        cane=dry&(wet<rng.uniform(3,12,len(q)))&(r>24)
        size=rng.uniform(.56,1.23,(cane.sum(),1))
        emit('reeds',np.c_[q[:,0],h-.034,q[:,1]][cane],size*[.91,1.12,.96],
             rng.uniform(.81,1.18,(len(size),1))*[1.,1.,1.])
        grass=dry&(wet<82)&(r>6)&(rng.random(len(q))<.44)
        size=rng.uniform(.77,1.6,(grass.sum(),1))
        emit('bunch',np.c_[q[:,0],h-.024,q[:,1]][grass],size*[1.12,.97,1.13],
             rng.uniform(.78,1.13,(len(size),1))*[.97,1.,.93])
        # A granulated shoreline continues through the last few steps
        # of both footpaths, without a hard ribbon at the waterline.
        q=root+rng.uniform(-41,41,(11482,2))
        h,gap,wet,slope=sample(q)
        use=(gap>.065)&(wet>-.08)&(wet<44)&(slope<.61)
        size=.054+rng.power(.53,(use.sum(),1))*.27
        emit('scree0',np.c_[q[:,0],h-.012,q[:,1]][use],size*[1.33,.57,.85],
             rng.uniform(.6,1.07,(len(size),1))*rgb('e8cca6'))
    # Distinct belts over Panther Pass and on the flanks below Window View.
    # Fill the interval between the modelled foreground and the mipped
    # canopy using the actual greenness, thinning at cliffs and roads.
    for key,at,span,count in [
        ('chisos',8250,1695,46500),('window',205,1630,49200),('chisos',4580,1430,23800),
        ('sotolTurn',84,703,9307),('muleTurn',130,721,8602),
        ('santaTurn',65,1190,16804),('boquillasView',815,907,13422),
        ('villageTurn',65,889,9745),('lostMine',3080,861,12304)]:
        origin=area.by[key].pos(at)[[0,2]]
        q=np.repeat(origin+rng.uniform(-span,span,(count,2)),4,axis=0)
        q+=rng.normal(0,4.61,q.shape)
        x,z=q.T
        h,gap,wet,slope=sample(q)
        cover=p.basin.growth(x,z,h)
        high=smooth(385,819,h)
        d=np.hypot(x-origin[0],z-origin[1])
        s=(.15+.84*smooth(.107,.61,cover))*smooth(1.17,.43,slope)
        use=(d>37)&(gap>3.1)&(wet>3.8)&(rng.random(len(q))<s)
        base=.48+.66*high[use]+1.38*cover[use]
        size=base[:,None]*rng.uniform(.56,1.45,(len(base),1))
        plant=np.c_[x[use],h[use]-.073*base,z[use]]
        color=np.where((high[use]>.52)[:,None],rgb('829869'),rgb('b4b976'))
        emit('brush',plant,size*[1.45,1.12,1.37],color*rng.uniform(.68,1.05,(len(size),1)))
    # Warm grass hummocks, especially on the wide bare shoulders below
    # Sotol Vista. Several centred runs give a broken edge along the road.
    for key,s,extent in [('sotolTurn',84,184),('muleTurn',130,132),('boquillasView',815,137),
                         ('santaTurn',65,112),('window',205,105),('villageTurn',65,106)]:
        origin=area.by[key].pos(s)[[0,2]]
        q=origin+np.repeat(rng.uniform(-extent,extent,(2618,2)),5,axis=0)+rng.normal(0,.86,(13090,2))
        h,gap,wet,slope=sample(q)
        ok=(wet>1)&(gap>.65)&(slope<.56)
        size=rng.uniform(.681,1.521,(ok.sum(),1))
        emit('bunch',np.c_[q[:,0],h-.019,q[:,1]][ok],size*[1.54,1.,1.46],
             rng.uniform(.76,1.09,(len(size),1))*[.99,1.,.87])

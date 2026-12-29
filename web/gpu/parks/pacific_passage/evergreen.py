"""Pacific Northwest crowns. Keep the same leader, tilt and whorls across LODs."""
import sys
import numpy as np
from country import ROOT
from geometry import column,join,transform,place,grid,rgb
from forest import twig,spray,UP,PI
from survey import unit
# Reuse the fern curls, meadows and wind-exposed broadleaf toolkit,
# preserving the same shader inputs as the coast farther south.
sys.path.append(str(ROOT/'web/gpu/parks/california'))
from flora import scales,windtree,fern,meadow,groundcover

def fir(tier,hemlock):
    rng=np.random.default_rng(1251 if hemlock else 177)
    buds=np.random.default_rng(18371 if hemlock else 9185)
    stem=[]
    pitch=.49 if hemlock else .35
    foot=4.5 if hemlock else 7.
    curve=np.array([.36,0.,-.6]) if hemlock else np.array([-.32,0.,.43])
    def centre(y):
        return UP*y+curve*(y/28)**2
    # Crown projection and stem height are invariant in the four mesh tiers.
    bole=[(-3.21,.5),(.16,.471),(1.1,.35),(7.2,.268),(17.,.173),(24.,.081),(28.,.016)]
    if tier>1:bole=bole[::3]
    n=(12,8,5,4)[tier]
    v,i=column(bole,n,1,'755c40',ruffle=.088,seed=7828)
    v[:,:3]+=curve*(v[:,1:2]/28.)**2
    stem.append((v,i))
    # Flared root fingers, bark seams and short broken branches.
    if tier==0:
        for a in np.arange(0,PI*2,.865):
            step=np.array([np.cos(a),0.,np.sin(a)])
            stem.append(twig(step*.24+UP*1.17,step*1.18-UP*.44,.354,.31,'655239',6))
        for j in range(13):
            a=j*2.054
            h=foot-2.65+j*.3
            stem.append(twig(centre(h),centre(h)+[np.cos(a)*.99,.23,np.sin(a)*.99],.073,.29,'614931',4))
    levels=13
    for row,h in enumerate(np.linspace(foot,27.2,levels)):
        angle=row*2.367+rng.uniform(0,.91)
        u=row/(levels-1)
        reach=((1.-u)**.736*3.24+.48)*(1.13 if hemlock else 1.)*rng.uniform(.91,1.12)
        if tier==3 and row not in (1,4,7,10,12):continue
        if tier==2 and row in (0,3,6,9,11):continue
        wings=(9,8,6,4)[tier]
        n=wings*2
        a=np.linspace(0,PI*2,n+1)+angle
        v=np.sin(a*3+row)*.091+np.sin(a*7-row*.52)*.1
        teeth=np.clip(.84+v-.17*np.cos(a*wings-angle*wings),.51,1.18)
        lengths=teeth*reach
        side=np.stack([np.cos(a),np.zeros_like(a),np.sin(a)],axis=-1)
        skirt=centre(h)+side*lengths[:,None]-UP*(lengths*pitch)[:,None]+v[:,None]*UP*3.
        ring=centre(h+.48)+side*(lengths*.72)[:,None]+v[:,None]*UP*1.39
        cap=min(h+3.82+1.44*(tier>=2),28.5)
        point=centre(cap)+side*.04
        frame=np.stack((centre(max(h-.95,.33))+side*.121,skirt,ring,point))
        if tier>=2:frame=frame[1::2]
        v,ix=grid(frame,'ffffff',0)
        v[:,3:6]=unit(v[:,3:6]+[0,.46,0])
        v[:,6:9]*=.55+.28*u+.135*np.cos(v[:,1:2]*1.42+row)+.17*v[:,4:5]
        stem.append((v,ix))
        if tier<2:
            for j in range(1,n,2):
                branch=skirt[j]
                mid=centre(h+.35)
                if tier==0 and row<9:stem.append(twig(mid,branch,.132-u*.069,.255,'65513b',4))
                if tier==0:
                    ends=branch+side[j]*.155+UP*.16
                    perp=np.cross(side[j],UP)
                    q=mid+(ends-mid)*np.array([.57,.79,.91,1.05])[:,None]
                    q[1:3]+=np.array([.42,-.35])[:,None]*perp
                    stem.append(spray(q,min(.79,reach*.45)*np.array([1.,1.08,.95,.78]),buds,0,
                                      (.591+.358*u)*np.array([1.04,1.09,.84])))
    return join(stem)

def timber():
    # An uneven stand, not a round crown. Four neighbouring firs share
    # one draw in the 400–4000 m band. Bury roots into sloping ridges.
    pieces=[]
    for j,(x,z,h,w) in enumerate(((0,0,.981,.36),(.397,.23,.71,.273),(-.39,.21,.821,.309),(-.115,-.39,.654,.272))):
        v,i=column([(-.63,.02),(.19,w),(h,.004)],4,0,phase=.26,ruffle=.138,seed=42+j)
        v[:,0]+=x;v[:,2]+=z
        v[:,6:9]*=(.481+.347*v[:,1:2])*(1.-.041*j)
        pieces.append((v,i))
    return join(pieces)

def ledge(tier,seed):
    """Broken banks with a buried heel and a broad, inclined top.

    All tiers keep the leading corners fixed. The long axis follows the
    contours and local +Z looks out of the slope across the road or water.
    """
    rng=np.random.default_rng(seed)
    pieces=[]
    for i,(x,z,width,depth,top) in enumerate([(0.,-.031,.88,.71,.58),
                  (.308,.128,.39,.64,.369),(-.357,.07,.318,.52,.249)]):
        if tier and i>0:break
        incline=rng.uniform(-.25,.25)
        yaw=rng.uniform(-.18,.18)
        ring=np.array([[-.48,-.48],[.31,-.46],[.51,-.21],[.46,.294],
                       [.227,.518],[-.371,.45],[-.53,.26],[-.48,-.48]])
        ring[1:-1]+=rng.uniform(-.103,.103,(len(ring)-2,2))
        profile=[(-1.346,1.138,.02),(-.091,1.044,.091),(top-.155,.86,-.058),
                 (top,.594,-.173),(top+.031,.002,-.235)]
        if tier:profile=[profile[0],profile[2],profile[3],profile[4]]
        rows=[]
        for level,t,shift in profile:
            u=ring[:,0]*width*t
            v=(ring[:,1]*t+shift)*depth
            height=level+u*incline-v*.694
            rows.append(np.c_[x+u+v*yaw,height,z+v-u*yaw])
        rock=np.array(rows)
        for j in range(len(ring)-1):
            # Split at the corners. Leave the gradual slope across a
            # face smooth, even with a hard change of direction above it.
            slab=rock[:,j:j+2]
            verts,ix=grid(slab[:,::-1],'ffffff',18)
            verts[:,6:9]*=(.855+.27*np.maximum(0.,verts[:,4:5])+
                           .146*np.clip(verts[:,1:2],-.86,.57))
            pieces.append((verts,ix))
    return join(pieces)

def install(g):
    def add(key,make,spacing,reach):
        g.models[key]=scales(make,reach)
        g.spacing[key]=spacing
    for k,h in [('fir',False),('hemlock',True)]:
        add('tree-'+k,lambda i:fir(i,h),45,(0,49,154,421,1850))
    for k,seed in [('sycamore',486),('cypress',517),('brush',945)]:
        add('brush' if k=='brush' else 'tree-'+k,lambda i:windtree(seed,i,k),47,
             (0,23,77,238) if k=='brush' else (0,58,169,1025))
    add('fern',fern,36,(0,25,81))
    add('grass',meadow,43,(0,16,37,99))
    add('flowers',lambda i:meadow(i,True),40,(0,17,34,79))
    for key,seed in [('bedrock-a',12),('bedrock-b',26)]:
        add(key,lambda i:ledge(i,seed),91,(0,237,2280))
    add('ledge',lambda i:column([(-.72,.19),(-.4,.53),(.13,.54),(.382,.38),(.53,.09),(.555,.017)],
             (11,6)[i],18,phase=.27,ruffle=.23,seed=172),65,(0,136,1450))
    g.models['bank']=[(timber(),0.,4590.)]
    g.spacing['bank']=119

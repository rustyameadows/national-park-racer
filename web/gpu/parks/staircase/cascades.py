"""Calf Creek, Escalante, Boulder and Deer. Game levels, flow and spray."""
import numpy as np
from scipy.spatial import cKDTree
from country import unit,xy,smooth
from geometry import grid,rgb,join,transform,place
from stone import mass
from water import DROPS,WIDTH

def course(g,p,arm,flow):
    # End at the lip and resume inside the pool, always downstream.
    s=flow[:,4]
    points=flow[:,:2].copy()
    normal=unit(np.gradient(points,axis=0))[:,::-1]*[-1.,1.]
    half=flow[:,3]*(1.+.089*np.sin(.21*s)+.066*np.sin(s*.438))
    across=np.array([-1.44,-1.08,-.78,-.44,0.,.44,.78,1.08,1.44])
    loc=points[:,None,:]+normal[:,None,:]*(half[:,None]*across)[:,:,None]
    floor=p.field(*np.moveaxis(loc,-1,0))
    h=flow[:,2,None]-.017*across**2
    h-=smooth(.81,1.44,abs(across))*.65
    # Hide the top surface under the rims of the culverts and below
    # paved sections. The signed fords on the footpath stay shallow.
    d,idx=p.area.tree.query(loc.reshape(-1,2),distance_upper_bound=11.)
    idx=idx.clip(0,len(p.area.points)-1)
    roof=np.concatenate([r.y for r in p.area.roads])[idx]
    structure=np.concatenate([r.structure for r in p.area.roads])[idx]
    contact=np.concatenate([r.kind for r in p.area.roads])[idx]
    paved=contact!=2
    inside=d<=p.area.widths[idx]+np.where(paved,.31,0)
    cap=np.where(inside,roof-np.where(structure==1,1.,np.where(paved,.76,-.17)),np.inf)
    h=np.minimum(h,cap.reshape(h.shape))
    v=np.stack((loc[...,0],h,loc[...,1]),-1)
    uv=np.stack(np.broadcast_arrays(across,s[:,None]),axis=-1)
    keep=(h>=floor-.03)
    radius=np.max(np.where(keep,abs(across),0.),axis=1)*half
    use=radius>0
    for lo in range(0,len(v)-1,112):
        sl=slice(lo,lo+113)
        if keep[sl].any():g.static(grid(v[sl],'488882' if arm!='escalante' else '678870',42,uv[sl]),end=1780)
    return np.c_[points[use],radius[use]]

def plunge(g,p,f,upper):
    mouth=xy('ctr',f['lip'][:2])
    pool=xy('ctr',f['pool'][:2])
    ax=unit(pool-mouth);nx=ax[::-1]*[-1,1]
    h=f['lip'][2]-1850;base=f['pool'][2]-1850
    length=np.linalg.norm(pool-mouth)
    width,deep=f['radius']
    seed=71 if upper else 176
    rng=np.random.default_rng(seed)
    def xyz(s,v,y):
        return np.stack(np.broadcast_arrays(mouth[0]+s*ax[0]+v*nx[0],y,mouth[1]+s*ax[1]+v*nx[1]),axis=-1)
    # Sandstone underhangs and dark streaks on either side of the curtain.
    # Grade these along the long axis of each pool so the overhead shelf
    # projects in front of the wall. The walkway stays on the dry rim.
    levels=[(-2.,2.1,'663c2d'),(.04,1.3,'693728'),(.13,-.16,'805038'),
            (.25,-1.02,'956044'),(.43,-1.54,'844328'),(.48,-.75,'c27644'),
            (.5,-1.22,'894329'),(.74,-1.12,'c88652'),(.8,-.57,'a05833'),
            (.86,.26,'d69760'),(.946,.36,'8a4828'),(.977,1.18,'a3582d'),(1.,1.56,'ecb46f')]
    t=np.linspace(-1.,1.,111)
    x=t*(width+4.)
    groove=.61*np.sin(x*.81)+.16*np.sin(3.81*x)+rng.uniform(-.098,.098,len(x))
    tint=np.clip(.83+.16*np.sin(x*2.43)+.13*np.sin(3.26*x)+.13*np.cos(.48*x),.41,1.16)
    wet=1.-.473*smooth(4.38,1.03,abs(x))
    rows=[];colors=[]
    for hgt,forward,tone in levels:
        y=base-3. if hgt<0 else base+(h-base)*hgt
        # Terrace the lower wall. The fall brushes the projecting
        # second ledge before leaving the iron-stained face.
        step=0. if upper else 4.8*np.exp(-((hgt-.57)/.17)**2)
        r=forward+step+(1.-.36*float(upper))*groove+t**2*4.83
        rows.append(xyz(r,x,y+.39*t*t+.119*np.sin(2.94*x)))
        color=rgb(tone)[None,:]*(tint*wet*rng.uniform(.92,1.07,len(t)))[:,None]
        fern=smooth(.3,.87,np.sin(3.05*x)+.43*np.cos(1.131*x))*smooth(.54,.128,hgt)
        colors.append(color+(rgb('527330')-color)*fern[:,None]*.86)
    for back,y in [(-1.8,h+.07),(-4.6,h+.05),(-7.8,h-3.9)]:
        rows.append(xyz(back,x,y+.61*t*t))
        colors.append(rgb('b57649')[None,:]*tint[:,None])
    q=np.array(rows)
    q[-4:,:,1]-=.48*smooth(3.1,.87,abs(x))[None,:]
    # Ease the back edge down into the bank. At the upper falls the
    # bare-earth grid dips behind the ledge. A flat strip would hang
    # over the hollow when seen from the rim opposite.
    face=p.field(q[...,0],q[...,2])-1.36
    slope=smooth(.58,1.,abs(t))[None,:]
    rear=smooth(-5.29,-7.8,np.array([2.]*len(levels)+[-1.8,-4.6,-7.8]))[:,None]
    q[...,1]+=np.maximum(slope,rear)*np.minimum(0.,face-q[...,1])
    g.static(grid(q,np.array(colors),33),end=1700)
    # Broad basin with an irregular toe. Use a separate depth skirt for
    # every spoke so no rectangular plane can stick out beyond the bank.
    ang=np.linspace(0,2*np.pi,111)[None,:]
    radius=np.linspace(.001,1.35,26)[:,None]
    rim=radius*(1.+.031*np.sin(5*ang)+.014*np.cos(9*ang))
    a=length+deep*rim*np.cos(ang)
    b=width*rim*np.sin(ang)
    a=np.maximum(.1,a)
    toe=base-.014-.842*smooth(.96,1.34,radius)-.009*np.minimum(1,radius)
    uv=np.stack(np.broadcast_arrays(b/width,(a-length)/deep),axis=-1)
    g.static(grid(xyz(a,b,toe),'348e84',7,uv),end=1420)
    # Interlock narrow iron-stained ribs on both banks with the spillway.
    # The summit follows the streambed. Tangents and crown offsets vary
    # so the outlet does not read as one flat rectangle when seen above.
    banks=np.random.default_rng(seed*3)
    for side in (-1.,1.):
        for i in range(10):
            u=-5.28+i*.661+banks.uniform(-.16,.16)
            b=side*(2.18+.18*np.cos(1.1*u)+banks.uniform(-.11,.218))
            cap=h+banks.uniform(.15,.62)
            w=banks.uniform(.73,1.15)
            # Sweep the underside back into the projecting face,
            # so the last ribs are supported even from directly below.
            lip=mass([(-5.93,.461,.653,.13,2.85,.82,'653625'),
                      (-2.86,.914,1.05,.08,1.473,.79,'915331'),
                      (-1.6,1.14,1.5,.08,.594,.79,'a5663e'),
                      (-.73,.817,1.42,.13,.082,.74,'76422a'),(-.531,.97,1.381,.11,.061,.73,'a36540'),
                      (-.12,.841,1.29,-.03,.07,.69,'c08549'),(0,.367,.61,.139,.06,.66,'e6b978'),
                      (.026,.013,.025,.069,.06,.84,'eac382')],16,seed+31*i+int(side)*42,weather=.121)
            # Local long axis follows the channel.
            angle=np.arctan2(nx[1],nx[0])
            g.static(transform(lip,place(xyz(u,b,cap),[w,1.,1.],angle)),end=671)
    lead=np.linspace(-4.7,1.59,35)[:,None]
    band=np.linspace(-1.,1.,11)[None,:]
    v=band*(1.8-.046*lead+.044*np.sin(lead*6.14))
    q=xyz(lead,v,h+.038-.074*band**2-.12*smooth(.8,1.8,lead))
    q[...,1]-=.54*smooth(.72,1.,abs(band))
    q[...,1]-=.359*smooth(-2.3,-4.65,lead)
    q[...,1]+=.024*np.sin(13*band+lead*5.1)
    g.static(grid(q,'538a86',42,np.stack(np.broadcast_arrays(band,f['start']+lead),axis=-1)),end=1270)
    # A forward velocity, then gravitational fall. The stream separates
    # into narrow runs with more wind drift and air toward the bottom.
    sheets=[]
    t=np.r_[np.linspace(-.146,0.,15,endpoint=False),np.linspace(0.,1.,104)][:,None]
    enter=smooth(-.142,.018,t)
    k=np.linspace(-1.,1.,5)[None,:]
    size=.91 if upper else 1.04
    for j in range(41):
        x=0 if j==0 else rng.uniform(-1.62,1.62)
        w=1.05 if not j else rng.uniform(.039,.245)
        force=rng.uniform(-1.,1.)
        fringe=abs(x)>1.
        v=(x+k*w)*size*(1.-.18*np.sin(t*3.15)+t**3*(.22+.71*fringe))
        v+=.72*t*t*force+.226*np.sin(8*t)*t
        v+=t**2*(.33+.33*fringe)*np.sin(34*t+.24*j)
        u=1.39+k*.055+t*(length-1.66+1.49*force)
        u+=.043*np.sin(4.74*v)+.049*np.cos(8.13*v)
        u+=.88*np.sin(np.pi*t)+.12*t*np.sin(49*t+j*.78)
        y=h-.012-(h-base+.8)*np.maximum(t,0.)**2
        y=y+.026*np.sin(k*2.07+j)*np.exp(-11.*abs(t))
        y-=.26*(1.-enter)+.073*smooth(.86,1.72,np.abs(v))*(1.-smooth(.0,.13,t))
        uv=np.stack(np.broadcast_arrays((k+1)*.5+j*1.46,t),axis=-1)
        sheets.append(grid(xyz(u,v,y),'d5ece8' if not j else 'f4fbfe',26,uv))
    g.static(join(sheets),end=1670)
    splash=[]
    for j in range(213):
        angle=rng.uniform(-np.pi,np.pi)
        d=rng.uniform(.27,3.58)*size
        w=rng.uniform(.084,.476)*size
        rise=rng.uniform(.14,1.)*w+.076
        rings=np.array([[0.,1.66],[.39,.927],[.793,.471],[1.,.005]])
        theta=np.linspace(0,2*np.pi,8)+.25*rings[:,0:1]
        r=rings[:,1:2]*w
        f=d+.676*rings[:,0:1]*w
        a=length+f*np.cos(angle)+r*np.cos(theta)
        b=f*np.sin(angle)+r*np.sin(theta)
        lift=rings[:,0:1]*rise
        uv=np.stack(np.broadcast_arrays(0*theta+angle+d*3.2,lift),axis=-1)
        splash.append(grid(xyz(a,b,base-.38*rise+lift),'fff7de',28,uv))
    g.static(join(splash),end=430)
    g.pads.append((*pool,width+6.7))
    g.pads.append((*mouth,6.71))

def install(g,p):
    parts=[]
    p.riparian=None
    for name,flow in p.basin.flows.items():
        if name=='calf':
            a,b=DROPS.values()
            for subset in (flow[:,4]<a['start'],(flow[:,4]>a['end'])&(flow[:,4]<b['start']),flow[:,4]>b['end']):
                parts.append(course(g,p,name,flow[subset]))
            for k,f in DROPS.items():plunge(g,p,f,k=='upper')
        else:parts.append(course(g,p,name,flow))
    if parts:
        import boulder
        boulder.install(g)
        points=np.vstack(parts)
        p.riparian=(cKDTree(points[:,:2]),points[:,2])

def contacts(g):
    spans=[];first=0
    for (v,ix),*rest in g.views:
        k=int(v[0,12])
        if k in (7,33,42) or k==18 and id(v) in g.openings:
            assert np.all(v[:,12]==k)
            assert np.max(np.ptp(v[ix.reshape(-1,3),:3:2],axis=1))<32
            spans.append([first,len(ix),k])
        first+=len(ix)
    assert spans
    return spans

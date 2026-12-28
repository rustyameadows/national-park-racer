"""Replace short DEM-covered throats with hollow coastal rock.

Aerial surveys give the height of the crown only. Keep the approach and
the rim and model the thickness, springings and inside by eye from the
study plates. Cross-sections run from the outer lip to the photo side.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.interpolate import PchipInterpolator
from country import smooth,ground,utm
from geometry import grid,place


def cut(k,x,z,y,kind,cover):
    if k not in ('men','leo'):return
    if k=='men':
        v=z-231.
        u=x+555.-.192*v-.015*v*v
        f=smooth(9.2,5.35,abs(u))*smooth(23,19,abs(v+2))
        floor=-2.45
    else:
        v=x+589.68
        u=2291.-z
        # Open both mouths to the tide. Leave the base of the north
        # headland intact, but drain the low pocket seaward of the rock.
        f=smooth(14.7,7.1,abs(v))*smooth(9.3,5.42,u)*smooth(-17.,-4.4,u)
        floor=.36+.136*np.cos(x+z)+.13*np.sin(.77*x-1.31*z)
    y+=f*np.minimum(0,floor-y)
    cover*=1-f
    kind[f>.8]=80


def reefs(g,p,x,z,rng):
    """Toes of the broken shelves in leo21/26. Keep the two passages
    clear. The apparent layers dip shoreward across the entire outcrop.
    """
    def tooth(x,y,z,w,h,d,angle):
        ring=np.arange(14)*np.pi/7
        rise=np.array([-.51,-.34,-.21,.032,.114,.214,.43,.517])[:,None]
        radius=np.array([.32,.53,.56,.524,.449,.472,.312,.018])[:,None]
        edge=1.+rng.uniform(-.24,.21,len(ring))+.12*np.sin(4*ring)
        q=radius*edge*(1.+rng.uniform(-.132,.142,(len(rise),len(ring))))
        a,b=q*np.cos(ring)*w+rise*.13*h,q*np.sin(ring)*d
        u=a*np.cos(angle)-b*np.sin(angle)
        v=a*np.sin(angle)+b*np.cos(angle)
        p=np.stack([x+u,y+h*(rise+rng.uniform(-.043,.043,q.shape))-.24*v+.134*u,z+v],axis=-1)
        v=np.concatenate((p,p[:,:1]),axis=1)
        tint=rng.uniform(.72,1.1,v.shape[:2])[...,None]*np.array([.38,.295,.223])
        g.static(grid(v,tint,18),end=475)
        if y+.41*h>1.73:
            g.solid(np.array([x,y,z]),.39*min(w,d),.42*h,base=-.41*h)
    # Lower forms pile up at the landward shoe and dip beneath the wash.
    for a,b,h,w,d in [(-2.,-3.2,4.,2.43,3.5),(1.4,-3.7,3.7,3.,3.8),(-1.3,-5.36,2.9,3.8,2.5),
                      (-1.99,2.31,2.99,2.55,1.09),(3.,2.24,2.42,1.7,1.05),
                      (-2.,7.01,4.26,3.4,2.33),(2.28,7.5,4.4,3.6,2.6)]:
        tooth(x+a,h*.37,z-b,w,h,d,-.09)
        for _ in range(7):
            u=a+rng.uniform(-1.,1.)*w*.79
            v=b+rng.uniform(-.28,.28)*d
            ht=rng.uniform(.62,1.46)*h*.39
            tooth(x+u,.33+ht*.29,z-v,rng.uniform(.45,.9)*w,ht,.53*d,rng.uniform(-.24,.24))
    # Stitch the dark tidal ledges into the landward slope. The tops
    # overlap, but their toes stay north of the second opening.
    for u in [-1,1]:
        for j in range(19):
            a=u*rng.uniform(2.,9.9)
            b=rng.uniform(6.63,10.93)+.1*abs(a)
            ht=np.clip(6.86-.78*abs(a)+.75*(b-8.),1.56,7.48)
            tooth(x+a,ht*.41,z-b,rng.uniform(1.1,3.4),ht,rng.uniform(1.1,2.7),-.35)
        for j in range(34):
            # Low skin of partly submerged stones around both mouths.
            a=u*rng.uniform(3.3,8.6)
            b=(6.47 if j%3==0 else 2.32 if j%3==1 else -3.37)+rng.uniform(-.682,.61)
            size=rng.uniform(.37,1.6)
            tooth(x+a,.43,z-b,size*1.37,size*1.02,size*.76,.175)
    # Join the high-resolution finger to the two-metre hillside. Cast
    # each block onto the *final* slope after the throat has been dug.
    # Stones in the far wall and foreground must meet the same tide.
    for j in range(9):
        u=np.arange(-12.,12.,.59)+rng.uniform(-.33,.33)
        v=5.69+.82*j+.405*np.sin(1.39*u+j*.3)+rng.uniform(-.29,.3,len(u))
        y=p.field(x+u,z-v)
        for a,b,h in zip(u,v,y):
            if h>8.96 or (b<6.46 and abs(a)<2.73):continue
            size=rng.uniform(.582,2.06)*smooth(13.,9.,abs(a))*smooth(9.1,6.8,h)
            if size<.19:continue
            tooth(x+a,h-.109*size,z-b,size*1.16,size*1.09,size*.806,-.33)
    # Outlying low reefs exposed on the beach side of the point.
    for _ in range(41):
        a,b=rng.uniform(-9.5,9.),rng.uniform(-14.77,-5.4)
        w,h,l=rng.uniform(.54,2.19),rng.uniform(.45,1.94),rng.uniform(.77,1.94)
        tooth(x+a,.38,z-b,w,h,l,rng.uniform(-.38,.39))


def wear(p,base,x,z,rng):
    """Use short ribs in the side walls. Corner columns are shared
    exactly, including the angled bedding, where two sides meet.
    """
    along,far=p
    h=np.linspace(0.,1.,33)[:,None]
    q=along+(far-along)*h[:,:,None]
    a,b,c=q[...,0]-x,q[...,1],q[...,2]-z
    t=np.linspace(0.,1.,len(along))[None,:]
    # Set the same ledge direction on the northern and southern piers.
    y=b+.24*c-.134*a+.044*np.sin(16*c-12*b)+.023*np.cos(31*c)
    joint=.5-.5*np.cos(11.14*y+np.sin(2*c+3*b))
    toe=.5+.5*np.cos(2.67*y-.693*c)
    # The top and bottom rings stay bit-identical to the camera mesh.
    fall=np.sin(h*np.pi)**.56
    fall[0]=fall[-1]=0.
    edge=smooth(0.,.185,np.minimum(t,1.-t))
    fold=(.23+.262*toe+.222*joint+.17*np.cos(2.21*c-3.15*b)+
          rng.uniform(-.067,.067,b.shape))*fall*edge
    dx,dz=base
    q[...,0]+=dx*fold
    q[...,2]+=dz*fold
    q[...,1]+=fall*edge*(rng.uniform(-.083,.083,b.shape)+.037*np.sin(c*11.65))
    hue=np.array([.426,.359,.287])*(.716+.324*h[...,None])
    shade=.56+.22*joint+.291*toe+rng.uniform(-.105,.105,b.shape)
    return q,hue*shade[...,None]


def rock(g,p):
    k=p.area.zone
    if k not in ('men','leo'):return
    rng=np.random.default_rng(2065)
    men=k=='men'
    if men:
        x,z=-555.,231.
        # The opening at the lip is about half the bluff height. Retain
        # a small tooth inside the sea room and a broken southern edge.
        u=np.array([-12,-10,-8,-6.1,-5.5,-5.15,-4.7,-4.2,-3.5,-2.6,-1,0,1.5,
                    2.,3.1,3.8,4.35,4.7,4.85,5.4,6.,7.3,8.,10.,12.])
        arch=np.array([-3,-3,-3,-3,-1,.6,3.9,5.,6.45,7.1,7.24,7.3,7.1,7.26,6.4,
                       6.,4.8,2.9,1.,.3,-1.3,-2,-3,-3,-3])
        start,end=-18.53,10.87
        basal='746559';ledge='9a8769'
        scale=1.
    else:
        x,z=-589.68,2291.
        u=np.array([-6.3,-5,-4,-3.5,-2.3,-1.83,-1.57,-1.4,-1.18,-.8,-.3,.33,.7,1.14,
                    1.43,1.61,1.84,2.35,2.91,3.18,3.49,3.94,4.47,4.98,5.37,5.71,
                    5.84,6.1,6.5,7.1,8,9,10])
        arch=np.array([0,0,.1,.12,.12,.25,1.14,1.61,2.39,2.78,3.37,3.1,3.13,2.76,
                       2.22,1.16,.16,.07,0.,.34,1.24,2.91,3.41,3.27,3.09,2.18,
                       1.92,.92,0.,0.,0.,0.,0.])
        start,end=-2.16,2.89
        basal='604636';ledge='826346'
        scale=.33
    t=np.linspace(0,1,15)[:,None]
    a=np.broadcast_to(u,(len(t),len(u))).copy()
    b=(1-t)*start+t*end+scale*(.61*np.sin(a*.73)+rng.uniform(-.52,.52,a.shape))
    bottom=arch+rng.uniform(-.27,.27,a.shape)*scale
    a+=np.sin(t*np.pi)*np.cos(a)*scale*.34+rng.uniform(-.093,.093,a.shape)*scale
    if men:
        # The dark opening on the aerial is just north of the lip.
        # The unseen inside of the throat is an interpretation.
        X,Z=x+a+.192*b+.015*b*b,z+b
    else:
        # A thin broken southern rib and a thicker buttress to the north.
        X=x+b*(.66+.34*smooth(-5.6,6.63,a))+.28*np.sin(a*1.27)+.21*np.sin(3.408*a)
        X+=.27*(2*t-1)*np.cos(a*.5)
        Z=z-a
        bottom+=.103*np.cos(4*t+3.9*a)+.064*np.sin(t*7.6-2.31*a)
    surface=ground(k,utm(k,np.stack((X,Z),axis=-1)))
    # The lip extends a little beyond the measured two-metre post.
    roof=np.maximum(bottom+scale*(2.75+.92*np.sin(t*5+a*.7)),surface+scale*.38)
    roof+=rng.normal(0,.25*scale,a.shape)
    if not men:
        # DEM records the upper envelope, with no distinction between
        # solid ledge and void. Hold the shoulders, break the central rim.
        neck=smooth(-5.,-.35,a)*smooth(8.7,2.,a)
        roof-=neck*(1.32+.34*np.cos(1.33*a))
        roof+=.38*np.sin(a*1.219-t)+.26*np.cos(3.71*a+t*3.49)
        roof-=smooth(-3.,-6.4,a)*(2.32+.67*np.cos(t*5.))
        roof+=rng.uniform(-.17,.17,a.shape)
        # The southern block leans seaward. A shallow saddle links
        # the two piers, rather than two identical pointed summits.
        roof-=1.36*smooth(-.93,-3.66,a)+.76*smooth(3.1,7.,a)
        roof=gaussian_filter1d(gaussian_filter1d(roof,1.58,axis=1),1.19,axis=0)
    roof=np.maximum(roof,bottom+1.4*scale)
    lo=np.stack([X,bottom,Z],axis=-1)
    hi=np.stack([X,roof,Z],axis=-1)
    # Increase the number of sections across each finger without
    # changing the survey stations used for the solid contacts.
    bottom_ring,top_ring=lo,hi
    if not men:
        samples=np.linspace(0,len(u)-1,4*(len(u)-1)+1)
        bottom_ring,top_ring=[PchipInterpolator(np.arange(len(u)),ring,axis=1)(samples)
                              for ring in (lo,hi)]
        top_ring[...,1]+=rng.uniform(-.048,.048,top_ring.shape[:2])
        top_ring[...,1]=np.maximum(top_ring[...,1],bottom_ring[...,1]+.47)
        for ring in (bottom_ring,top_ring):
            a=x-ring[...,0];c=z-ring[...,2]
            ring[...,1]+=.052*np.sin(9.41*a+6.19*c)+.034*np.cos(17.*a-8.*c)
    for layer,tone in [(bottom_ring,basal),(top_ring[::-1],ledge)]:
        mesh=grid(layer,tone,18)
        g.openings.add(id(mesh[0]))
        g.static(mesh)
    for index in [0,-1]:
        if not men:
            sign=-1 if index==0 else 1
            for A,B,normal,forward in (
                    (bottom_ring[:,index],top_ring[:,index],(0,-sign),index==0),
                    (bottom_ring[index],top_ring[index],(sign,0),index!=0)):
                q,tint=wear((A,B),normal,x,z,rng)
                if not forward:q,tint=q[:,::-1],tint[:,::-1]
                g.static(grid(q,tint,18))
            continue
        for A,B,forward in [(lo[:,index],hi[:,index],index==0),(lo[index],hi[index],index!=0)]:
            h=np.array([0,.19,.41,.59,.83,1.])[:,None,None]
            q=A+(B-A)*h
            q[1:-1,1:-1]+=rng.normal(0,.32*scale,q[1:-1].shape)[:,1:-1]
            tone=np.array([[.32,.257,.19],[.4,.32,.24],[.33,.286,.246],[.49,.405,.33],
                           [.54,.47,.358],[.58,.5,.38]])[:,None,:]
            tint=tone*rng.uniform(.88,1.1,(*q.shape[:2],1))
            g.static(grid(q if forward else q[:,::-1],tint,18))
    # Retain collision at the two lips. The passage carries surf. Free camera and the two photo walks see real openings.
    for i in range(len(u)):
        if arch[i]>.85:continue
        for v in [0,-1]:
            g.solid(lo[v,i],.83*scale,roof[v,i]-bottom[v,i],base=-1)
    g.pads.append((x,z,25 if men else 17))
    if not men:reefs(g,p,x,z,rng)
    # Jagged talus into the water at both ends.
    for side in [0,-1]:
        for m in np.flatnonzero(arch<.32):
            pt=lo[side,m].copy()
            pt[1]=.3+rng.uniform(-.23,.46)
            dims=rng.uniform(1.5,4.2,3)*scale
            g.group('rock',place(pt,dims,rng.uniform(-3,3),basal))

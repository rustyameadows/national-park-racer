"""Fluted Kaibab ledges and the small cap seen from Duck on a Rock.

The turnout's register fixes the column's location and height. See the
section, and the public NPS photograph np45 for the breaks in profile.
"""
import numpy as np
from country import unit,read,xy
from geometry import grid,join,rgb,place,transform,column

def bedding(profile,n,seed,weather=.095,phase=0.):
    """Each course shares vertical joints. Edge wear varies by shelf."""
    rng=np.random.default_rng(seed)
    theta=np.arange(n)*(2*np.pi/n)+phase
    crack=rng.uniform(-1,1,n)
    theta+=crack*(.23*np.pi/n)
    joint=.31*np.sin(theta*3)+.22*np.cos(theta*7)+.47*crack
    taper=rng.uniform(.62,1.04,n)
    tints=[]
    rows=[]
    for i,(y,w,x,c) in enumerate(profile):
        r=w*(1+weather*(joint+.5*rng.uniform(-1,1,n)))
        vertical=np.minimum(.11,w*.055)*(.81*joint+.38*rng.uniform(-.81,.82,n))
        rows.append(np.c_[x+r*np.cos(theta),y+vertical,r*np.sin(theta)*.895])
        tints.append(rgb(c)*(taper*rng.uniform(.81,1.12,n))[:,None])
    v=np.array(rows)
    normal=unit(np.cross(np.gradient(v,axis=0),np.roll(v,-1,axis=1)-np.roll(v,1,axis=1)))
    loop=np.r_[0:n,0]
    return grid(v[:,loop],np.array(tints)[:,loop],18,normals=normal[:,loop])

def quarried(piece,amount=.69):
    """Retain the silhouette and let adjacent fracture planes catch different light."""
    v,index=piece
    a=v[index].reshape(-1,3,v.shape[1])
    e=a[:,1:,:3]-a[:,:1,:3]
    n=unit(np.cross(e[:,1],e[:,0]))
    n*=np.where((n*a[:,0,3:6]).sum(1)<0,-1,1)[:,None]
    a[:,:,3:6]=unit((1.-amount)*a[:,:,3:6]+amount*n[:,None,:])
    return a.reshape(-1,v.shape[1]),np.arange(len(index),dtype='<u4')

def spire(g):
    sample=read('data/outcrop.json')
    e,n,h=sample['capEastingNorthingHeight']
    x,z=xy('rim',[e,n])
    base=[x,h-2100,z]
    # The two horizontal clusters are about 2.8 m apart in height.
    # The narrow waist is an interpretation of the shadows on np45.
    ochre,red,shadow,buff,pale='c19c78','a97d5b','80503d','d7b996','f2d9b1'
    profile=[
       (-16.3,3.75,.5,red),(-13.,4.1,.34,ochre),(-11.2,3.83,.33,shadow),
       (-10.8,4.29,.32,buff),(-10.5,4.12,.32,red),(-10.43,3.71,.42,shadow),
       (-9.34,3.47,.28,ochre),(-8.65,3.64,.12,red),(-8.28,4.02,.1,buff),
       (-8.16,3.39,.13,shadow),(-7.41,3.29,.29,red),(-7.03,3.71,.18,buff),
       (-6.48,3.39,.21,ochre),(-6.33,3.84,.2,buff),(-6.01,3.52,.16,ochre),
       (-5.78,2.52,.15,shadow),(-5.08,2.63,.23,ochre),(-4.72,2.59,.29,red),
       (-4.61,2.95,.19,shadow),(-4.36,3.18,.09,buff),(-4.23,3.23,.12,ochre),
       (-3.80,3.11,.06,buff),(-3.67,2.87,.05,shadow),(-3.54,3.09,.09,ochre),
       (-3.31,3.04,.13,buff),(-3.14,2.89,.08,pale),(-2.93,2.47,.01,buff),
       (-2.76,1.80,.27,pale),(-2.66,1.31,.46,ochre),(-2.35,1.19,.39,shadow),
       (-2.16,1.075,.281,shadow),(-1.74,.917,.021,shadow),(-1.63,1.18,.18,shadow),
       (-1.52,1.48,.151,red),(-1.43,1.395,.138,pale),(-1.34,1.17,.004,ochre),
       (-1.24,1.1,-.16,ochre),(-1.17,1.16,-.26,buff),(-1.02,1.123,-.261,red),
       (-.96,1.081,-.253,buff),(-.816,1.054,-.21,buff),(-.65,1.002,-.176,pale),
       (-.51,.877,-.142,buff),(-.42,.73,-.092,shadow),(-.36,.721,-.074,shadow),
       (-.33,.81,-.049,ochre),(-.072,.79,-.026,pale),(.018,.663,.041,pale),(.04,.003,-.023,pale)]
    rock=quarried(bedding(profile,61,1515,.166,.02))
    pieces=[rock]
    rng=np.random.default_rng(7209)
    # Fragments are seated behind the edge of their own bed. An
    # occasional cap projects far enough to cast a broken shadow below.
    for j in range(437):
        i=rng.integers(1,len(profile)-2)
        y,r,s,c=profile[i]
        a=rng.uniform(-np.pi,np.pi)
        k=rng.uniform(.044,.143)*r
        b=column([(-.71,.31),(-.58,.79),(.082,1.),(.585,.87),(.61,.37)],
                 6,18,c,phase=.058,ruffle=.23,seed=530+j)
        pieces.append(transform(quarried(b),place([s+.923*r*np.cos(a),y,.837*r*np.sin(a)],
                         [k,k*rng.uniform(.54,1.373),k*1.17],a)))
    # A wind-shaped juniper on the west shoulder is conspicuous in np45.
    from botany import juniper
    pieces.append(transform(juniper(7721,0),place([-1.695,-2.984,.54],[.239,.254,.157],.3,'5b7139')))
    g.models['duck']=[(join(pieces),0,345),(bedding(profile,13,1515),345,1831)]
    g.group('duck',place(base,angle=.725))
    g.pads.append((x,z,5.7))

def bench(level):
    # Vertical fractures and overhanging beds replace regular flat slabs.
    # Match the silhouette between detailed and distant ledges.
    p=[(-.68,.29,0,'815f4b'),(-.46,.41,-.03,'c6ad94'),(-.25,.537,-.027,'f7dec4'),
       (-.142,.428,-.016,'947159'),(-.048,.514,.01,'c4a785'),(.098,.48,.014,'eee1da'),
       (.118,.45,.016,'937f6b'),(.205,.478,.02,'d9c2a9'),(.258,.398,.027,'fff4d9'),
       (.327,.389,.062,'fffaf4'),(.386,.257,.051,'efe5d1'),(.417,.02,0,'ede5d5')]
    if level==1:p=[p[i] for i in [0,2,3,4,7,9,11]]
    return bedding(p,[14,9][level],732,.303)

def walnut_bed(tier):
    """Pale cap, recessed joint and an undercut rooted in the hillside.

    X follows the measured contour, positive Z faces into the hill. Use
    shared corners from top to bottom so vertical cracks meet across courses.
    The detailed mesh adds chips without moving the distant silhouette.
    """
    rng=np.random.default_rng(4473)
    profile=[(-1.62,.23,'675951'),(-.93,.465,'8b7660'),(-.77,.49,'bcac97'),
             (-.643,.469,'cfc6a9'),(-.57,.39,'665444'),(-.53,.38,'645642'),
             (-.451,.504,'aba18c'),(-.326,.51,'d9ccb9'),(-.24,.47,'b7ad9e'),
             (-.183,.523,'f6eedd'),(.04,.519,'e2d3be'),(.055,.47,'ab9880'),
             (.11,.543,'e9d8c6'),(.19,.552,'eadac3'),(.286,.521,'f7edd4'),
             (.347,.424,'e2cfb6'),(.33,.21,'e1d2b8'),(.312,.01,'dbc3a2')]
    theta=np.arange(16)*np.pi/8+.127
    ring=np.stack((np.cos(theta),np.sin(theta)),axis=-1)
    ring=np.sign(ring)*abs(ring)**.657
    ring*=rng.uniform(.86,1.11,(16,2))
    ring[12]*=[1,.839]
    bend=rng.uniform(-.123,.086,16)+ring[:,0]*.09
    shade=rng.uniform(.78,1.04,16)
    strips=[]
    for h,r,base in profile:
        u,v=(r*ring*rng.uniform(.94,1.06,(16,1))).T
        y=h+bend+rng.uniform(-.031,.031,16)
        strips.append(np.c_[u,y,v,rgb(base)*(shade*rng.uniform(.90,1.06,16))[:,None]])
    data=np.stack(strips)
    if tier:
        data=data[[0,2,4,6,9,12,14,15,17]][:,[0,2,4,6,8,10,11,12,13,14,15]]
    v=data[:,:,:3]
    normal=unit(np.cross(np.gradient(v,axis=0),np.roll(v,-1,axis=1)-np.roll(v,1,axis=1)))
    wrap=np.r_[0:v.shape[1],0]
    return quarried(grid(v[:,wrap],data[:,wrap,3:],18,normals=normal[:,wrap]),.76)

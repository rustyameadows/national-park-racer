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

def cliff_tree():
    """The low juniper on the west shoulder of np45 leans into the neck."""
    from forest import twig,UP
    from botany import needle_sprays
    tree=[]
    rng=np.random.default_rng(7721)
    root=np.array([-1.869,-3.161,.533])
    fork=root+[.086,.417,.012]
    tree.append(twig(root,fork,.156,.798,'544132',5))
    # Perched above a broken shelf in a very long lens. These are short
    # branchlets and woody fans, all fixed to the branch in world space.
    for x,y in [(-.58,.27),(-.347,.54),(-.186,.19),(.129,.58),(.338,.774),
                (.306,.406),(.617,.636),(.591,.244),(.036,.333)]:
        tip=fork+[.909*x,.913*y,rng.uniform(-.276,.207)]
        elbow=tip*.563+fork*.437+np.array([-.06,-.095,.032])
        tree.extend((twig(fork,elbow,.073,.659,'61513e',4),
                     twig(elbow,tip,.049,.474,'745239',4)))
        for k in range(8):
            a=k*2.4+x*7
            aim=np.array([np.cos(a),0,np.sin(a)])
            start=elbow*(1-k/8)+tip*(k/8)
            stop=start+aim*rng.uniform(.101,.213)+UP*rng.uniform(.057,.216)
            tree.append(twig(start,stop,.023,.314,'755f47',3))
            light=rgb('363925')*rng.uniform(.689,1.232)
            crown=column([(-.53,.071),(-.16,.49),(.16,.434),(.61,.108)],5,0,light,
                         phase=.41,ruffle=.36,seed=rng.integers(1<<27))
            tree.append(transform(crown,place(stop,[.173,.201,.147],a)))
            theta=np.arange(8)*.785+a
            tips=stop+np.c_[.078*np.cos(theta),rng.uniform(-.061,.101,8),.075*np.sin(theta)]
            tree.append(needle_sprays(light*1.353,theta,tips,rng.uniform(.044,.104,8)))
    return join(tree)


def cap_beds(profile,count):
    """Continuous shelves, deeper behind the brow and broken at the eastern tip."""
    v,i=bedding(profile,count,1515,.092,.02)
    rows=v.reshape(len(profile),count+1,-1)[:,:-1]
    x,y,z=rows[:,:,0],rows[:,:,1],rows[:,:,2]
    beak=np.clip(1.-abs(y+1.16)*1.78,0,1)*np.clip((x-.09)*.863,0,1)
    # From the turnout, the underside is nearly level and the top bed slopes.
    y-=.145*beak
    x-=.149*beak
    x+=np.clip((x+.16)*.91,0,1)*np.clip(1.-abs(y+1.51)*5.7,0,1)*.058
    # A small outward dip above the projecting edge, on the east only.
    y+=.065*np.clip(-x,0,1)*np.clip(1.-abs(y+1.3)*1.47,0,1)
    z*=1+.622*np.clip((y+1.86)/1.57,0.,1.)
    # Narrow joints in the main ledge. The seams follow the same cracks
    # down the face so they read as one fractured mass.
    t=np.arange(count)*(2*np.pi/count)
    y+=.039*np.sin(9*t+1.3*y)+.021*np.sin(11*t+.436)+.055*np.sin(4*t-1.03*y)
    x+=.023*np.sin(29*t+3.23*y)+.045*np.sin(6*t-5.73*y)
    z+=.034*np.sin(17*t+1.33*y)+.065*np.sin(4*t+4.72*y)
    x*=1.-.036*np.clip(y+3.29,0.,1.)
    # Keep the cap closed and level where the two sides meet.
    rows[-1,:,:3]=np.c_[.001*np.cos(t)-.023,np.full(count,.041),.001*np.sin(t)]
    y[-2,:]=np.clip(y[-2,:],-.04,.03)
    y[-3,:]=np.minimum(y[-3,:],y[-2,:]-.036)
    pts=rows[:,:,:3]
    n=unit(np.cross(np.gradient(pts,axis=0),np.roll(pts,-1,axis=1)-np.roll(pts,1,axis=1)))
    rows[:,:,3:6]=n
    under=np.clip((y+2.831)*6,0,1)*np.clip((-1.358-y)*4.21,0,1)
    crevice=np.clip(.086-n[:,:,1],0,1)
    rows[:,:,6:9]*=(1-.204*crevice)[:,:,None]*(1-under[:,:,None]*[.314,.217,.126])
    facets=.37*np.sin(9.6*x+2.06*y)+.371*np.cos(5.15*z+3.318*y)+.26*np.cos(37.312*y+2.97*z)
    rows[:,:,6:9]*=np.array([.965,1.004,1.066])*(.993+.261*facets[:,:,None])
    v.reshape(len(profile),count+1,-1)[:,-1]=rows[:,0]
    return v,i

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
       (-4.61,2.96,.19,shadow),(-4.42,3.17,.09,ochre),(-4.27,3.21,.12,buff),
       (-4.19,3.13,.12,shadow),(-4.12,3.17,.11,ochre),(-3.99,3.14,.08,buff),
       (-3.91,3.02,.09,shadow),(-3.84,3.12,.09,'564136'),(-3.785,3.23,.08,pale),
       (-3.56,3.16,.11,buff),(-3.48,3.045,.07,buff),(-3.44,3.15,.1,ochre),
       (-3.27,3.09,.12,buff),(-3.14,2.92,.08,pale),(-2.96,2.64,.06,buff),
       (-2.846,2.39,.137,'ebd3ae'),(-2.764,1.83,.373,pale),
       # Dark alcove. The eastern side runs into the foot of the lip.
       (-2.75,1.71,.476,'73513c'),(-2.59,1.552,.464,'947158'),
       (-2.375,1.428,.474,'765646'),(-2.31,1.443,.481,ochre),
       (-2.25,1.365,.521,'775343'),(-2.12,1.27,.456,'815c42'),
       (-1.929,1.16,.32,'6a4e40'),(-1.775,1.092,.281,'503b36'),
       # The beak only reaches the right edge in the last two beds.
       (-1.706,1.074,.213,'492f24'),(-1.656,1.276,.303,'7e513b'),
       (-1.574,1.382,.296,'957855'),(-1.491,1.383,.245,pale),
       (-1.389,1.393,.148,pale),(-1.328,1.303,-.089,buff),
       (-1.304,1.213,-.126,ochre),(-1.117,1.235,-.142,pale),
       (-1.037,1.259,-.158,buff),(-.96,1.216,-.169,ochre),
       (-.873,1.243,-.142,buff),(-.837,1.135,-.18,pale),
       (-.598,1.116,-.219,'ddc4a5'),(-.482,1.032,-.19,ochre),
       (-.383,.944,-.173,'715040'),(-.317,.918,-.16,buff),
       (-.259,.812,-.077,'735746'),(-.208,.786,-.061,buff),
       (-.061,.695,-.009,'e6ceb2'),(.018,.617,.007,pale),(.04,.001,-.023,pale)]
    sheet=cap_beds(profile,103)
    rock=quarried(sheet,.81)
    pieces=[rock]
    rng=np.random.default_rng(7209)
    # Seat each chip directly on a joint in the face. Erosion breaks a
    # run of hard limestone into smaller plates at several scales.
    points=sheet[0].reshape(len(profile),104,-1)
    for j in range(589):
        i=rng.integers(1 if j<111 else 19,len(profile)-3)
        y,r,_,_=profile[i]
        sector=rng.integers(103)
        a=2*np.pi*sector/103
        center=points[i,sector]
        mixed=rng.uniform(.023,.491)
        pos=center[:3]*(1-mixed)+mixed*points[i+1,sector,:3]
        k=rng.uniform(.021,.104)*min(r,1.292)
        c=center[6:9]
        b=column([(-.67,.03),(-.33,.95),(.163,.78),(.477,.013)],
                 5,18,c,phase=.321,ruffle=.415,seed=530+j)
        tone=rng.uniform(.83,1.247)*np.ones(3)
        pieces.append(transform(quarried(b),place(pos,[k*.847,k*rng.uniform(.533,1.67),
                                                        k*rng.uniform(.63,1.29)],a,tone)))
    pieces.append(cliff_tree())
    g.models['duck']=[(join(pieces),0,345),(cap_beds(profile,19),345,1831)]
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

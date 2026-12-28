"""Ponderosa tiers, multi-stem juniper, grama seedheads and islanded basalt.

World-space deterministic meshes. Every resolution uses the same leaning
trunk, crown positions, heights and footprint. No rotating billboards.
"""
import numpy as np
from scipy.ndimage import gaussian_filter
from geometry import place, column, transform, grid, lump, join, rgb, sticks
from limestone import bench
from forest import twig, spray, UP
from survey import unit, smooth

def stand():
    """A broken spire with raised lower boughs for the far side of the canyon."""
    joints=[(-3.82,.187),(3.6,.28),(4.98,3.854),(6.14,2.14),
            (8.192,3.62),(9.237,1.987),(11.073,2.74),(12.871,1.239),
            (14.07,1.947),(16.653,.086)]
    v,i=column(joints,4,0,phase=.658,ruffle=.31,seed=21981)
    v[:,1]+=.311*v[:,2]
    v[:,0]+=v[:,1]*.047
    v[:,6:9]*=np.repeat(np.array([.39,.40,.552,.534,.738,.71,.837,.654,.841,.846]),5)[:,None]
    return v,i


def needle_sprays(tint,theta,tips,radius):
    """The same outer buds as the close branches, with three tapered
    folds in each. All positions come from the shoot instead of the eye.
    """
    rows=np.repeat(theta,3)
    spokes=rows+np.tile([-.983,.135,1.118],len(theta))
    aim=np.c_[np.cos(spokes),np.zeros(len(spokes)),np.sin(spokes)]
    axis=np.c_[np.cos(rows),np.zeros(len(rows)),np.sin(rows)]
    span=np.repeat(radius,3)[:,None]
    lift=np.tile([.17,.68,.48],len(theta))[:,None]
    center=np.repeat(tips,3,axis=0)
    root=center-span*(axis*.253+UP*.24)
    point=center+span*(aim*.92+lift*UP)
    side=np.cross(aim,UP)*span*.319
    peak=.525*point+.475*root+UP*span*.19
    v=np.zeros((len(point),4,13),'f')
    v[:,:,:3]=np.stack([root,peak+side,point,peak-side],axis=1)
    v[:,:,3:6]=unit(UP+.62*aim)[:,None,:]
    v[:,:,6:9]=np.array([.604,1.,1.087,.86])[None,:,None]*tint
    v[:,:,9]=1
    # k = 0 is opaque canopy throughout. Empty space is geometry.
    i=np.arange(len(v),dtype='<u4')[:,None]*4+[0,1,3,1,2,3]
    return v.reshape(-1,13),i.ravel().astype('<u4')

def ponderosa(seed,tier):
    random=np.random.default_rng(seed)
    tilt=random.uniform(-.62,.62,3)*[1,0,1]
    age=(seed%5)*.046
    h=17.8
    def stem(y):return y*UP+tilt*(y/h)**2
    branch=[]
    if tier<2:
        trunk=column([(-2,.51),(.53,.398),(4.26,.34),(9.53,.284),(14.6,.173),(17.6,.05)],
                     11 if tier==0 else 6,1,'9a5a3b',phase=.048,ruffle=.11,seed=seed)
        trunk[0][:,:3]+=tilt*(trunk[0][:,1:2]/h)**2
        for j in range(5):
            a=j*2.4
            p=np.array([np.sin(a),0.,np.cos(a)])
            branch.append(twig(p*[.84,0,.84]-UP*.39,UP*.86,.386,.81,'8e472b',5))
        branch.append(trunk)
    else:branch=[twig(-UP*3.45,stem(14.),.53,.44,'654131',4)]
    crown=[]
    for j in range(16):
        t=j/16
        a=seed*1.702+j*2.39+random.uniform(-.33,.33)
        d=np.array([np.cos(a),0,np.sin(a)])
        w=2.8+t*.6-2.67*t*t
        y=5.36+11.4*t+random.uniform(-.25,.35)+age*h*(1.-t)
        length=(w*.92)*random.uniform(.723,1.043)
        start=stem(y-.52)
        elbow=stem(y-.69)+d*length*.67
        tip=stem(y+.63)+d*length
        # Match the scaffold in plan and elevation at each distance.
        shade=.60+.46*t+random.uniform(-.08,.06)
        crown.append((tip,w,y,a,shade))
        if tier==0:
            branch.extend([twig(start,elbow,.135,.71,'8d4f30',5),twig(elbow,tip,.096,.47,'763d21',4)])
        elif tier==1:
            branch.append(twig(start,tip,.13,.5,'854732',4))
    crown.append((stem(h-.44),1.46,h,1.,1.))
    if tier>=2:
        # Keep the branch tips against the far wall. Broad clumps and a
        # hollow between the lower branches read from the opposite rim.
        for j,(tip,w,y,a,shade) in enumerate(crown):
            q=tip*.829+.171*stem(y)
            if j%3==0:
                branch.append(twig(stem(y-1.),q,.142,.57,'654131',3))
            col=np.array([shade*.99,shade,shade*.95])
            bulb=column([(-1.13,.063),(-.58,.65),(.06,.554),(.999,.034)],4,
                        0,phase=.381,ruffle=.33,seed=seed*17+j)
            bulb[0][:,6:9]*=np.clip(.82+.236*bulb[0][:,1:2],.46,1.126)
            branch.append(transform(bulb,place(q,[w*1.448,1.226,w*1.25],a,col)))
        return join(branch)
    detail=np.random.default_rng(seed+317)
    foliage=np.random.default_rng(seed+474)
    for j,(tip,w,y,a,shade) in enumerate(crown):
        q=tip*.83+.17*stem(y)
        tint=np.array([shade*.96,shade,shade*.91])
        clump=column([(-.53,.032),(-.279,.48),(-.064,.585),(.35,.327),(.676,.031)],9 if tier==0 else 6,
                     0,phase=.24,ruffle=.292,seed=seed*47+j)
        clump[0][:,6:9]*=np.clip(.88+clump[0][:,1:2]*.6,.515,1.19)
        branch.append(transform(clump,place(q,[w*1.217,1.655,w*1.064],a,tint)))
        # A single broad tip and two smaller lobes to either side.
        for k,v in enumerate([a+.56,a-.65,a]):
            d=np.array([np.cos(v),0.,np.sin(v)])
            loc=q+d*w*(.436 if k!=2 else .24)+UP*(.51 if k==2 else .03)
            bud=lump(5,0,seed+j+k,.29) if not tier else column(
                [(-.52,.04),(-.29,.44),(.21,.492),(.51,.03)],4,0,phase=.22,ruffle=.242,seed=seed+j+k)
            branch.append(transform(bud,place(loc,[w*.51,1.28,w*.48],v,tint)))
        theta=detail.uniform(0,2*np.pi,14)
        tips=q+np.c_[np.cos(theta)*w*.484,detail.uniform(-.27,.53,14),np.sin(theta)*w*.489]
        radii=detail.uniform(.42,.94,len(tips))
        if tier:
            branch.append(needle_sprays(tint,theta,tips,radii))
        else:
            branch.append(spray(tips,radii,foliage,color=tint))
    return join(branch)

def leaf_envelope(fans,center,rise,tint,tier,brush):
    """Retain the outside of the actual fans in the lower detail tiers.

    Sample a sphere of directions. Add the vertex furthest beyond the
    current supports until the triangle budget is spent. A few fronds
    reaching past a fan shouldn't inflate the whole branch.
    """
    from scipy.spatial import ConvexHull
    count=(17 if brush else 18) if tier==1 else 8
    a=np.arange(144)
    w=1-2*a/143
    r=np.sqrt(np.clip(1-w*w,0.,1.))
    angle=a*2.399963
    directions=np.c_[r*np.cos(angle),w,r*np.sin(angle)]
    pts=np.vstack([v[:,:3] for v,i in fans])
    projections=(pts-center)@directions.T
    best=np.max(projections,axis=0)
    chosen=[np.argmax(projections[:,0])]
    current=projections[chosen[0]]
    for _ in range(count-1):
        i=np.argmax(best-current)
        chosen.append(np.argmax(projections[:,i]))
        current=np.maximum(current,projections[chosen[-1]])
    top=pts[chosen].astype(float)
    spread=(1.016,1.113) if brush else (.972,1.062)
    p=(top-center)*spread[tier-1]
    # Give the packed buffers a stable winding and traversal order.
    triangles=ConvexHull(p).simplices.copy()
    q=p[triangles]
    normals=np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])
    flip=(normals*(q[:,0]-p.mean(0))).sum(-1)>0
    triangles[flip]=triangles[flip,::-1]
    triangles=np.take_along_axis(triangles,(np.argmin(triangles,axis=1)[:,None]+np.arange(3))%3,axis=1)
    triangles=triangles[np.lexsort(triangles.T[::-1])]
    v=np.zeros((len(p),13),'f')
    v[:,:3]=center+p
    v[:,3:6]=unit(p*[1,1.45 if brush else .94,1])
    h=np.clip(p[:,1:2]/rise+.53,0,1)
    # The envelope fills the gaps between fronds. Match their aggregate
    # brightness in the sun and in shadow on the Grandview approach.
    cover=np.array([.917,.915,.913] if brush else [.876,.849 if tier==1 else .88,.861])
    v[:,6:9]=tint*cover*(.646+.501*h)*np.column_stack((.87+.246*h,1.03+.13*h,1.215-.28*h))
    v[:,9]=1
    return v,triangles.ravel().astype('<u4')

def juniper(seed,tier,brush=False):
    """Low, spreading stems with upright fans of blue-green scale leaves.

    Keep the dominant forks and seven branch tips at every distance.
    Only the near tree splits a bough into its individual fans. On a
    distant slope the same pattern makes low clumps of sage.
    """
    rng=np.random.default_rng(seed)
    parts=[]
    if not brush:
        foot=-1.73*UP
        fork=.64*UP+[.068,0.,-.076]
        stem=.509
        if tier<2:
            parts.append(twig(foot,fork,stem,.83,'845538',6 if tier==0 else 4))
        else:
            stump=column([(-.5,.53),(.5,.283)],4,1,'845538')
            parts.append(transform(stump,sticks(foot,1.69*UP,stem,stem,'ffffff')))

    spur=column([(-.537,.49),(.51,.113)],3,1,'76462d')
    bent=column([(-.57,.53),(.566,.31)],3,1,'8c5439')
    def fan(at,angle,width,height,tint,index,small=False):
        # The low skirt is longest on the outside. Short inward-facing
        # tufts leave narrow slots of sky above the fork.
        if small:
            profile=[(-.404,.057),(-.207,.491),(.154,.405),(.487,.064)]
            n=4
        else:
            profile=[(-.401,.102),(-.319,.386),(-.127,.495),(.049,.316),(.268,.359),(.477,.11)]
            n=5
        v,i=column(profile,n,0,phase=.391,ruffle=.337,seed=index)
        v[:,0]+=.089*v[:,1]+.066*np.sin(5*v[:,1])
        v[:,1]+=.096*v[:,0]-.116*abs(v[:,2])
        h=np.clip(v[:,1:2]+.5,0,1)
        v[:,6:9]*=.961+.145*np.cos(16*v[:,0:1]+11*v[:,2:3]+index)
        v[:,6:9]*=tint*(.623+.41*h)*np.column_stack((.846+.243*h,.934+.197*h,1.24-.276*h))
        parts.append(transform((v,i),place(at,[width,height,width*.931],angle)))

    for j in range(7):
        a=j*2.399963+.2*seed
        aim=np.array([np.cos(a),0.,np.sin(a)])
        span=rng.uniform(.986,1.527) if j<6 else .26
        level=(1.762,2.53,1.847,2.81,2.329,2.023,3.415)[j]
        center=span*aim+UP*(level+rng.uniform(-.142,.145))
        size=rng.uniform(.922,1.075)
        width,depth=(1.423*size,1.858*size)
        tint=np.array([.657,.991,.847])*rng.uniform(.903,1.054)
        if brush:
            center=center*[.608,.281,.611]-.048*UP
            width*=.842
            depth*=.593
            tint=np.array([.883,.952,.994])*size
        else:
            shoulder=np.cross(aim,UP)*(.18*np.sin(7.41*j+.91))
            knuckle=.55*center+.45*fork+.174*aim+shoulder+(.41*np.cos(4.11*j)-.104)*UP
            base=fork-.144*UP*(1+np.cos(9*j))
            if tier==0:
                parts.append(twig(base,knuckle+.061*unit(knuckle-base),.291,.612,'935539',5))
                parts.append(twig(knuckle-.06*unit(center-knuckle),center,.183,.516,'804d36',4))
            elif tier==1:
                parts.append(transform(bent,sticks(base,knuckle,.297,.297,'ffffff')))
                parts.append(transform(bent,sticks(knuckle,center,.195,.195,'eaa789')))
            elif j in (0,2,5):
                parts.append(transform(bent,sticks(base,center,.294,.294,'ffffff')))
        begin=len(parts)
        fan(center,a,width*.713,depth*.962,tint,seed+j)
        angles=a+np.arange(4)*1.571+rng.uniform(-.282,.282,4)
        for k,b in enumerate(angles):
            turn=np.array([np.cos(b),0.,np.sin(b)])
            scale=(.419,.373,.391,.444)[k]
            shoot=center+turn*width*rng.uniform(.31,.474)+UP*depth*(-.203,-.116,.291,.095)[k]
            if not brush and tier==0:
                start=knuckle if k<2 else .234*knuckle+.766*center
                parts.append(transform(spur,sticks(start,shoot,.096,.109,'ffffff')))
            light=tint*np.array([1.136,1.18,.958])*rng.uniform(.924,1.111)
            fan(shoot,b,width*.689,depth*scale,light,seed+93+5*j+k,True)
            if tier:continue
            theta=b+np.array([-.88,.52])
            tips=shoot+width*.253*np.c_[np.cos(theta),[.25,.427],np.sin(theta)]
            parts.append(needle_sprays(light,theta,tips,width*np.array([.201,.253])))
        if tier:
            parts[begin:]=[leaf_envelope(parts[begin:],center,depth,tint,tier,brush)]
            continue
        parts.append(needle_sprays(tint,angles,center+UP*depth*.298+width*.239*
                                   np.c_[np.cos(angles),[.143,.02,.087,.027],np.sin(angles)],
                                   np.full(4,.187*width)))
    return join(parts)

def grama(seed,tier):
    blades=[]
    for j in range([19,9,5][tier]):
        a=2.4*j+seed+.295*np.sin(j*2.71)
        d=np.array([np.sin(a),0.,np.cos(a)])
        side=np.cross(d,UP)
        base=d*.098-UP*.127
        w=np.array([.031,.022,.005])[:,None]*(1.+.4*tier)
        h=.57+.14*np.cos(seed+j*1.24)
        path=np.array([base,d*.19+UP*h*.56,d*.388+UP*h])
        tint=np.array([.567,.898,1.07])[:,None,None]*rgb(['e3b961','d0a25c','e2ca89'][j%3])
        v,i=grid(np.stack([path-side*w,path+side*w],axis=1),tint,12)
        v[:,3:6]=unit(v[:,3:6]*.41+[0.,.71,0.]+.33*d)
        blades.append((v,i))
        if j in (1,6) and tier==0:
            tip=d*.143+UP*.86
            blades.append(twig(base,tip,.023,.41,'b59143',4))
            blades.append(twig(tip,tip+side*.22+UP*.033,.043,.32,'e7b16d',4))
    return join(blades)

def install(g):
    for name,plant,seed,spacing,reach in [
            ('tree-pine',ponderosa,613,51,(0,59,188,1270)),('tree-young',ponderosa,197,54,(0,53,161,1140)),
            ('tree-cedar',juniper,666,65,(0,57,167,761)),
            ('sage',lambda k,i:juniper(k,i,True),256,45,(0,27,76,218)),
            ('grass',grama,971,43,(0,19,57,154))]:
        g.models[name]=[(plant(seed,i),lo,hi)
                        for i,(lo,hi) in enumerate(zip(reach,reach[1:]))]
        g.spacing[name]=spacing
    shape=[(-.63,.15),(-.39,.48),(.22,.475),(.36,.255),(.4,.087)]
    g.models['talus']=[(column(shape,k,18,phase=.057,ruffle=.184,seed=679),lo,hi)
                       for k,lo,hi in [(11,0,95),(6,95,681)]]
    g.spacing['talus']=g.spacing['bench']=58
    g.models["bench"]=[(bench(0),0,161),(bench(1),161,745)]

def groundcover():
    """Mipmapped 92 m repeat. Use staggered clusters along uneven edges."""
    n=512
    rng=np.random.default_rng(735711)
    dark=np.zeros((n,n),'f')
    bud=dark.copy()
    fine=dark.copy()
    for radius,count in [(17,119),(7,872),(3,4821)]:
        z,x=np.mgrid[-radius:radius+1,-radius:radius+1]
        for _ in range(count):
            theta=rng.uniform(-np.pi,np.pi)
            u=(x*np.cos(theta)+z*np.sin(theta))/radius
            v=(z*np.cos(theta)-x*np.sin(theta))/(radius*rng.uniform(.45,.93))
            a=np.arctan2(v,u)
            r=np.hypot(u,v)+.13*np.sin(a*5+theta)+.07*np.sin(a*11)
            i,j=rng.integers(0,n,2)
            s=((z+j)%n,(x+i)%n)
            dark[s]=np.maximum(dark[s],1.-r*.879)
            surface=(1.-smooth(.35,.806,r))*rng.uniform(.61,1)
            dest=bud if radius>4 else fine
            dest[s]=np.maximum(dest[s],surface)
    dz,dx=np.gradient(gaussian_filter(bud,.9,mode='wrap'))
    return np.clip(np.rint(np.stack([bud,.48+.72*dx-.56*dz,dark,fine],-1)*255),0,255).astype('u1').reshape(-1,4)

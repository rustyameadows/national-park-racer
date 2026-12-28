"""Coast redwood, wind-sheared cypress, western sycamore and cliff plants.

Meshes share scaffold points across resolutions. Trunk height and crown
width have independent units so a measured 70 m tree is not 70 m wide.
"""
import numpy as np
from scipy.ndimage import gaussian_filter
from geometry import column,grid,join,lump,place,transform,rgb
from forest import UP,PI,twig,spray,roundel
from survey import unit,smooth


def radial(a):return np.array([np.cos(a),0.,np.sin(a)])


def scales(make,reach):
    return [(make(i),a,b) for i,(a,b) in enumerate(zip(reach,reach[1:]))]


def redwood(seed,tier,old):
    # Flared foot, long clear bole, broken lateral leaders. One unit in
    # scatter is 58 metres high. The older form has broad buttress roots.
    rng=np.random.default_rng(seed)
    r=1.48 if old else .847
    lean=radial(seed)*(.69 if old else 1.8)
    wood='8b502e' if old else '79462c'
    count=[30,15,7,4][tier]
    profile=[(-4.73,1.43),(.18,1.38),(1.41,1.19),(4.6,1.02),(11,.938),(24,.81),
             (37,.58),(46,.36),(53,.164),(56,.043)]
    if tier>=2:profile=profile[::3]
    angle=np.linspace(0,PI*2,count+1)
    folds=1.+.095*np.sin(7*angle+seed)+.061*np.cos(9*angle)+.037*np.sin(13*angle)
    y,mag=np.asarray(profile).T
    taper=mag[:,None]*r*(1.+(folds-1.)*np.clip(mag[:,None],.28,1.42))
    t=angle+.023*np.sin(y[:,None]*.47)
    stem=np.stack([np.cos(t)*taper,np.broadcast_to(y[:,None],t.shape),np.sin(t)*taper],axis=-1)
    stem+=lean*np.square(y[:,None,None]/56.)
    n=unit(np.cross(np.gradient(stem,axis=0),np.gradient(stem,axis=1)))
    n[:,0]=n[:,-1]=unit(n[:,0]+n[:,-1])
    grain=rgb(wood)*(.91+.82*(folds[None,:,None]-1.)+.13*np.sin(angle*5)[None,:,None])
    grain=np.clip(grain*(.78+.22*smooth(-.25,3.7,y)[:,None,None]),.01,.696)
    oak=[grid(stem,grain,1,normals=n)]
    # Keep RNG streams separate from the detail level.
    for j in range(9 if old else 6):
        a=radial(j*2.392+seed)
        high=rng.uniform(2.41,5.8)*r
        mid=a*r*rng.uniform(1.37,1.86)
        end=a*r*rng.uniform(2.41,3.55)
        if tier>1:continue
        s=4 if tier else 8
        oak.append(twig(a*r*.57+UP*high,mid+UP*.27,r*.64,1.34,'834122',sides=s))
        oak.append(twig(mid+UP*.36,end-UP*.68,r*.923,.125,'753821',sides=s))
    for i in range(18):
        k=rng.uniform(4.,33.)
        l=rng.uniform(.6,2.7)
        d=radial(i*2.34)
        pos=k*UP+lean*(k/56)**2+d*(1.1-k*.012)*r
        b=pos+d*l+UP*rng.uniform(-.82,1.86)
        if tier==0:oak.append(twig(pos-d*.6,b,.37,.42,'814528',sides=6))
    sprays=np.random.default_rng(seed+756)
    base=25. if old else 16.8
    for i in range(40):
        frac=i/40
        h=base+(55.-base)*frac
        a=i*2.397+seed+rng.uniform(-.21,.21)
        v=radial(a)
        length=(.73+(1-frac)**.62*5.)*rng.uniform(.64,1.24)
        joint=h*UP+lean*(h/56.)**2
        tip=joint+v*length+UP*rng.uniform(-1.02,1.92)
        center=.27*joint+.73*tip
        color=np.array([.976,1.01,.954])*(.63+.42*frac)*rng.uniform(.81,1.09)
        if tier<2:
            knee=.5*(joint+tip)-.76*UP
            oak.append(twig(joint,knee,.392,.69,wood,sides=5))
            oak.append(twig(knee,tip,.27,.28,wood,sides=5))
            poly=roundel(length*1.12+1.96,2.83,7 if not tier else 4,seed+i,1)
            oak.append(transform(poly,place(center,[1,.88,.63],a,color)))
        if not tier:
            # Small folded fans at and below the tips catch back light.
            b=radial(a+PI*.5)
            tips=np.array([tip,tip-b*.93-UP*.45,tip+b*1.1,center+1.3*b,center-1.64*b,center-UP])
            oak.append(spray(tips,[1.6,1.25,1.7,1.64,1.3,1.36],sprays,0,color))
    # This persistent core stops the tree hollowing out between detail tiers.
    rings=[(base-2.1,.75),(base+1.2,3.96),(base+4.,2.32),(base+6.,4.11),
           (base+10.,2.62),(base+13.,4.2),(base+16.,2.75),(45.,3.89),(49.,2.27),
           (52.,3.06),(56.,1.47),(58.,.07)]
    crown,ix=column(rings,[9,7,6,4][tier],0,phase=.63,ruffle=.31,seed=seed)
    crown[:,:3]+=lean*np.square(crown[:,1:2]/56.)
    crown[:,6:9]*=.61+.35*smooth(base,58,crown[:,1:2])
    oak.append((crown,ix))
    return join(oak)


def windtree(seed,i,form):
    brush=form=='brush'
    cypress=form=='cypress'
    sycamore=form=='sycamore'
    wood='ad9873' if sycamore else '67462e'
    rng=np.random.default_rng(seed)
    buds=np.random.default_rng(seed+342)
    w,h={'brush':(1.03,.79),'cypress':(4.77,10.54),'sycamore':(4.34,13.14),'oak':(3.9,7.56)}[form]
    trees=[]
    start=-.21*h*UP
    fork=UP*h*.32+radial(.72)*w*.21
    bend=UP*h*.59+radial(1.63)*w*.18
    if not brush:
        trees.append(twig(start,fork,w*.229,.71,wood,[9,7,4][i]))
        if i<2:trees.append(twig(fork,bend,w*.173,.59,wood,[7,5][i]))
    # A broad, windward table for the coastal cypress. Sycamore breaks
    # into divergent, peeling branches supporting loose deciduous crowns.
    count={'brush':5,'cypress':11,'sycamore':10,'oak':8}[form]
    for j in range(count):
        a=2.399*j+seed
        along=radial(a)
        rise=.45+.45*j/count
        dist=rng.uniform(.49,1.12)*w*(1.-.41*j/count)
        pos=(bend if j>count*.47 else fork)
        if cypress:
            cap=UP*(.553+.32*j/count)*h+along*dist+np.array([2.,0.,.41])
        else:cap=UP*rise*h+along*dist
        elbow=pos+(cap-pos)*np.array([.59,.43,.64])
        if i<2:
            trees.append(twig(pos,elbow,w*.12,.65,wood,5))
            trees.append(twig(elbow,cap,w*.084,.27,wood,5))
        shade=np.array([1.01,.986,.922])*rng.uniform(.66,.97)*(.77+.28*rise)
        width=w*rng.uniform(.83,1.42)
        height=width*(.397 if cypress else .61 if brush else .853)
        if i==2 and j%2:continue
        factor=1.17 if i==2 else 1
        bud=roundel(width*factor,height*factor,[8,6,4][i],seed*987+j,1 if i else 2)
        trees.append(transform(bud,place(cap,angle=a,tint=shade)))
        if i==0:
            b=buds.normal(0,1.,(14 if brush else 27,3))
            q=cap+.453*unit(b)*[width,height,width]
            trees.append(spray(q, (.247 if brush else .925)*buds.uniform(.72,1.31,len(q)),buds,0,shade*1.096))
    return join(trees)


def fern(i):
    rng=np.random.default_rng(882)
    clusters=[]
    # A radial whorl of arched fronds, with paired leaflets on each rib.
    for j in range(13 if i==0 else 7):
        u=radial(2.4*j)
        v=np.cross(UP,u)
        t=np.linspace(0.,1.,12 if not i else 5)
        radius=rng.uniform(.66,1.38)
        reach=rng.uniform(.69,1.35)
        mid=u*((t**1.39)*radius)[:,None]+UP*(t*(1.77*reach-reach*t)-.136)[:,None]
        lobe=np.sqrt(np.maximum(0,np.sin(np.pi*t)))[:,None]
        light=rgb('d5d26c')*(.34+.64*t[:,None])
        q=np.stack([mid-lobe*v*.091,mid+.047*lobe*UP,mid+lobe*v*.091],axis=1)
        clusters.append(grid(q,light[:,None,:],12))
        if i:continue
        for side in (-1.,1.):
            tips=mid+lobe*(u*.12+v*.235*side+UP*.023)
            points=np.stack([mid[:-1],tips[:-1],mid[:-1]+(mid[1:]-mid[:-1])*.72],axis=1)
            # Independent blade faces avoid a ribbon connecting the tips.
            count=len(points)
            vv=np.zeros((count,3,13),'f')
            vv[:,:,:3]=points
            vv[:,:,3:6]=unit(UP-u*.26)
            vv[:,:,6:9]=light[:-1,None,:]
            vv[:,:,9]=1.
            vv[:,:,12]=12
            clusters.append((vv.reshape(-1,13),np.arange(count*3,dtype='<u4')))
    return join(clusters)


def flower(c,v,r,tilt,tier):
    """A folded cup with a bright pollen centre seen from above."""
    b=np.cross(v,UP)
    crown=unit(UP+tilt*v+.23*b)
    cross=np.cross(b,crown)
    heads=[]
    for a in np.arange(4)*PI*.5:
        stem=cross*np.cos(a)+b*np.sin(a)
        across=np.cross(crown,stem)
        root=c+r*(stem*.18-crown*.12)
        tip=c+r*(stem+crown*.47)
        if tier:
            xyz=np.array([[root-across*r*.09,root+across*r*.09],
                          [tip-across*r*.58,tip+across*r*.58]])
            color=np.array([[.69,.65,.596],[1.,.983,.885]])
        else:
            mid=c+r*(stem*.61+crown*.133)
            xyz=np.array([[root-r*.11*across,root,root+r*.11*across],
                          [mid-r*.55*across,mid-crown*r*.134,mid+r*.55*across],
                          [tip-r*.51*across,tip+r*(stem*.088+crown*.112),tip+r*.51*across]])
            color=np.array([[.694,.575,.56],[.994,.97,.92],[1.,1.,1.]])
        heads.append(grid(xyz,color[:,None,:],44))
    if not tier:
        core=column([(-.12,.16),(.21,.29),(.34,.055)],6,44)
        heads.append(transform(core,place(c,r,tint=rgb('ffd13b'))))
    return join(heads)


def meadow(i,bloom=False):
    # Preserve every seed through the LODs. Springy bent blades taper to
    # thin tips and catch light against the darker lower fold.
    rng=np.random.default_rng(4392)
    bunch=[]
    for j in range([19,9,4][i]):
        v=radial(j*2.4)
        b=np.cross(v,UP)
        height=rng.uniform(.37,.83)
        radius=rng.uniform(.02,.38)
        long=j%4==1
        flowered=bloom and long
        a=v*radius-UP*.171
        drift=v*(.132 if flowered else rng.uniform(.157,.369))
        tilt=rng.uniform(-.154,.154)
        c=a+UP*(height+(.211 if long else .0))+drift+b*tilt
        mid=a+.49*(c-a)+UP*(.06 if long else .14)-drift*.32
        blade=np.array([a,mid,c])
        t=rgb('769146') if bloom else np.ones(3)
        scale=rng.uniform(.019,.046)*[1.,1.3,1.57][i]
        if flowered:scale*=.52
        q=np.stack([blade-b*scale,blade+v*.018,blade+b*scale],1)
        q[-1]=c+np.outer([-.003,0,.003],b)
        tint=t*rng.uniform(.767,1.083)
        if i:q=q[:,::2,:]
        bunch.append(grid(q,np.stack([tint*.41,tint*.81,tint])[:,None,:],12))
        size=rng.uniform(.093,.151)
        if flowered:
            bunch.append(flower(c,v,size*(1.22 if i else 1.),.31+j*.017,i))
        elif long and not i:
            heading=unit(c-mid)
            edge=c+.154*heading
            pale=np.array([1.,.97,.916])
            tips=np.array([[c-.008*b,c+.008*b],
                           [c+.089*heading-.021*b,c+.089*heading+.021*b],
                           [edge-.003*b,edge+.003*b]])
            bunch.append(grid(tips,pale,12))
    return join(bunch)


def install(g,k):
    def add(key,make,spacing,reach):
        g.models[key]=scales(make,reach)
        g.spacing[key]=spacing
    if k=='red':
        for name,old,seed in [('grove',True,371),('coast',False,921)]:
            add('tree-'+name,lambda i:redwood(seed,i,old),48,(0,62,148,434,1930))
    for name,seed in [('sycamore',823),('cypress',691),('oak',293),('brush',841)]:
        if name=='sycamore' and k not in ('red','leo'):continue
        if name=='cypress' and k not in ('men','sur'):continue
        shrub=name=='brush'
        add('brush' if shrub else 'tree-'+name,lambda i:windtree(seed,i,name),50,
            (0,26,88,286) if shrub else (0,62,182,934))
    if k=='red':add('fern',fern,36,(0,22,91))
    add('grass',meadow,43,(0,17,38,98))
    add('flowers',lambda i:meadow(i,True),41,(0,16,31,87))
    add('ledge',lambda i:column([(-.91,.18),(-.44,.47),(-.18,.61),(.32,.49),(.47,.35),(.54,.026)],
                (10,6)[i],18,phase=.14,ruffle=.25,seed=318),65,(0,121,1330))
    # A single rough crown per distant stand. Ground shading carries
    # the forest colour beyond the last individual silhouette.
    v,j=column([(-.52,.11),(-.19,.39),(.137,.51),(.26,.34),(.49,.098)],5,0,
               phase=.28,ruffle=.37,seed=531)
    v[:,6:9]*=.77+.51*v[:,1:2]
    g.models['bank']=[((v,j),0.,4270.)]
    g.spacing['bank']=184


def groundcover():
    """Four independent repeating masks for clumps, leaf shade and scree."""
    rng=np.random.default_rng(43933)
    n=512
    def noise(s):
        x=gaussian_filter(rng.standard_normal((n,n)),s,mode='wrap')
        return x/x.std()
    patches=noise(6.8)*.64+noise(14.9)*.48+noise(3.12)*.42
    bud=smooth(-.61,.81,patches)
    dz,dx=np.gradient(bud)
    fine=smooth(-.16,1.12,noise(1.49)+patches*.53)
    return np.clip(np.rint(np.stack([bud,.48+dx-.61*dz,smooth(-1.1,1.14,noise(3.6)),fine],-1)*255),
                   0,255).astype('u1').reshape(-1,4)

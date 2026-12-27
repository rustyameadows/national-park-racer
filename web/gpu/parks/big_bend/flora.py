"""Folded leaves and branched silhouettes, placed from the measured route habitat."""
import numpy as np
from scipy.spatial import cKDTree
from bend import smooth, unit
from geometry import rgb, column, lump, grid, join, place, poses, sticks, transform, plank

UP=np.array([0.,1.,0.])
def ray(angle):
    return np.array([np.sin(angle),0,np.cos(angle)])

def stick(a,b,width,c):
    return transform(plank(1),sticks(a,b,width,width,c))

def tuft(kind,seed,lod):
    rng=np.random.default_rng(seed)
    pieces=[]
    grass=kind=='grama'
    sotol=kind=='sotol'
    leaves=([53,20,9] if grass else [98,42,14] if sotol else [38,19,8])[lod]
    # Use the same phyllotaxis in the close and middle versions.
    for i in range(leaves):
        d=ray(i*2.39996+rng.normal(0,.17))
        side=np.cross(UP,d)
        f=(i+.5)/leaves
        if grass:
            height=rng.uniform(.26,.56)
            spread=rng.uniform(.12,.46)
            sag=f*.29
            start=.034
            w=[.016,.033,.058][lod]
            c=rgb(['edc579','c6ae5a','d8b05a','ac964f'][i%4])
        else:
            height=(1.07-f*.91)*rng.uniform(.8,1.13)
            spread=np.sqrt(f)*rng.uniform(.57,.91)
            sag=f*(.31 if sotol else .16)
            start=.075
            w=([.023,.047,.079] if sotol else [.111,.146,.163])[lod]
            c=rgb((['9bac57','9da760','87a265','bfc267'] if sotol else
                  ['7ba681','659786','8eb398','709476'])[i%4])
        t=np.linspace(0,1,4 if lod==0 else 3 if lod==1 else 2)[:,None]
        centre=d*(start+t*spread)+UP*(-.088+height*t**.78-sag*t*t)
        width=(.54+.58*np.sin(t*np.pi))*(1.-t**3)*w
        if lod==2:width[0]*=2.15
        blade=np.stack([centre-side*width,centre+side*width],axis=1)
        if lod==0 and not grass:
            ridge=centre+UP*(width*.53)
            blade=np.stack([centre-side*width,ridge,centre+side*width],axis=1)
        tint=c*(.43+.57*t**.45)
        if i%5==0 and not grass:tint[-1]=rgb('dfb669')
        piece=grid(blade,tint[:,None,:],12)
        v,ix=piece
        v[:,3:6]=unit(v[:,3:6]*.43+UP*.72+d*.42)
        pieces.append((v,ix))
    if seed%2==0 and sotol:
        h=2.56 if sotol else 3.02
        tip=UP*h+[.195,0,.125]
        pieces.append(stick(UP*.17,tip,.036,'b29046'))
        blossom=column([(-.58,.013),(-.36,.071),(.088,.042),(.26,.011)],5,12,'e5bb68')
        pieces.append(transform(blossom,place(tip)))
    return join(pieces)

def pear(seed,lod):
    rng=np.random.default_rng(seed)
    leaf=column([(-.142,.024),(-.066,.088),(.031,.11),(.109,.085),(.16,.028)],(10,6,4)[lod],12)
    fruit=lump(5,12,seed)
    pieces=[]
    for i in range(7 if lod<2 else 5):
        theta=i*2.39996
        o=ray(theta)*.09-UP*.083
        for j in range(4-i%3):
            angle=theta+rng.uniform(-.81,.81)
            d=unit(UP*rng.uniform(.51,1.15)+ray(angle)*rng.uniform(.26,1.03))
            side=unit(np.cross(d,ray(angle+.94)))
            l=rng.uniform(.85,1.46)
            tint=('7c9b49','95a948','719355','849d52')[(i+j)%4]
            t=poses(o+d*.13*l,side*l,d*l,np.cross(side,d)*.242*l,tint)
            pieces.append(transform(leaf,t))
            o=o+d*.243*l
            if i%2==0 and j==3-i%3 and lod<2:
                for a in [-1,1]:
                    pieces.append(transform(fruit,place(o+d*.069+side*.047*a,[.067,.105,.063],angle,'bb3050')))
    return join(pieces)

def ocotillo(seed,lod):
    rng=np.random.default_rng(seed)
    pieces=[]
    for i in range((14,10,7)[lod]):
        d=ray(2.39996*i)
        y=rng.uniform(1.43,3.06)
        p=UP*-.24
        n=(5,3,2)[lod]
        lean=rng.uniform(.2,.99)
        for j in range(n):
            s=(j+1)/n
            q=d*(s**.89*lean)+UP*(s*y)+ray(i)*np.sin(s*5)*.055
            pieces.append(stick(p,q,.042-.022*s+.009*lod,'7e8346' if j else '765434'))
            if not lod and j:
                for k in [1,2,3]:
                    a=p+(q-p)*k*.25
                    pieces.append(stick(a,a+UP*.06+(-1)**k*.048*d,.026,'80933b'))
            p=q
        if i%4:
            flower=column([(-.066,.031),(.036,.053),(.162,.041),(.212,.009)],(6,4,3)[lod],12,'fd552f')
            pieces.append(transform(flower,place(p)))
    return join(pieces)

def shrub(seed,lod,tree=False):
    """Use the same forks and crown centres at all distances.

    Chisos pinyons have short crooked arms. Cottonwood limbs spread over
    the river. Creosote fans out at the ground between the bunchgrasses.
    """
    rng=np.random.default_rng(seed)
    pieces=[]
    elm=tree=='cottonwood'
    high=tree=='pinyon'
    crown=0 if tree else 19
    height=6.83 if elm else 5.1 if high else 3.77 if tree else .815
    width=2.81 if elm else 1.32 if high else 1.97 if tree else .82
    fork=height*(.29 if elm else .19 if high else .124 if tree else .01)
    start=UP*fork+ray(seed)*.078
    if tree:
        pieces.append(stick(-UP*.56,start,.35 if elm else .25,'583a2c'))
        pieces.append(stick(start,start+UP*(height-fork)*.81,.17 if elm else .135,'654334'))
    count=15 if tree else 9
    leaf=rgb('aeb96b' if elm else '779677' if high else '92a964' if tree else '9ba660')
    for i in range(count):
        f=(i+.28)/count
        theta=2.399963*i+rng.uniform(-.3,.3)+.47*seed
        d=ray(theta)
        y=height*(.129+.81*f if high else .3+.65*f)
        radius=width*rng.uniform(.63,1.14)*(1-f**(1.18 if high else 2.5))**.57
        at=start+UP*y*(1-fork/height)+d*radius
        side=np.cross(d,UP)
        branch=start+UP*(y*.623 if high else .179*y)+d*radius*.49
        root=start+UP*y*(.436 if high else .037)
        scale=np.array([1.,.67 if high else .81 if tree else .72,1.09])
        scale*=rng.uniform(.93,1.31)*(2.17 if elm else 1.33 if high else 1.81 if tree else .563)
        tint=leaf*(.69+.289*f)*rng.uniform(.856,1.13)
        if lod<2:
            b=.112 if elm else .086 if tree else .035
            pieces.extend([stick(root,branch,b,'6c4932'),stick(branch,at,.72*b,'77503a')])
        if lod==2 and i%2==1:continue
        # A low ring, a deep mid crown and an uneven crest.
        clump=column([(-.47,.026),(-.12,.54),(.22,.428),(.56,.019)],
                     [7,5,4][lod],crown,phase=.41,ruffle=.43,seed=seed+i)
        pieces.append(transform(clump,place(at,scale*[.89,1.16,1.39][lod],theta,tint)))
        if lod==0:
            # Offset branch tips and a few bright sprays break the outer
            # silhouette. They occupy the same envelope as the far crown.
            shrublet=lump(4,crown,seed+i,.449)
            for j in range(6 if tree else 4):
                twig=ray(j*1.773+i)*.385+UP*(.33*np.sin(i+j*.9)-.064)
                tip=at+twig*scale
                if j in (0,2) and tree:
                    pieces.append(stick(branch,tip,.046,'765238'))
                pieces.append(transform(shrublet,place(tip,scale*.469,j,tint*(1+.105*np.cos(j*2.65)))))
    return join(pieces)

SPECIES=['grama','sotol','agave','ocotillo','pear','creosote','cottonwood','oak','pinyon']
def library(g):
    for i,key in enumerate(SPECIES):
        for serial in range(2):
            seed=i*19+serial+107
            model=key+str(serial)
            tree=key if i>=6 else False
            cuts=[0,72,237,1340] if tree else [0,31,79,198] if i==0 else [0,48,129,318]
            g.spacing[model]=89 if tree else 51 if not i else 64
            models=[]
            for lod in range(3):
                if i<3:piece=tuft(key,seed,lod)
                elif key=='pear':piece=pear(seed,lod)
                elif key=='ocotillo':piece=ocotillo(seed,lod)
                else:piece=shrub(seed,lod,tree)
                models.append((piece,cuts[lod],cuts[lod+1]))
            g.models[model]=models

def scatter(g,p):
    library(g)
    area=p.area
    rng=np.random.default_rng(605411)
    pads=np.array(g.pads)
    limits=cKDTree(pads[:,:2])
    mix={}
    def place_at(x,z,layer):
        xz=np.column_stack((x,z))
        gap=area.gap(xz)
        dist,slot=limits.query(xz)
        h=p.field(x,z)
        growth=p.basin.growth(x,z,h)
        water,floor=p.basin.river(x,z)
        grade=np.hypot(p.field(x+2,z)-p.field(x-2,z),p.field(x,z+2)-p.field(x,z-2))*.25
        keep=(gap>1.19)&(dist>pads[slot,2])&(water>2.6)&(grade<.91)
        size=rng.uniform(.57,1.32,len(h))
        shoulder=smooth(1.25,2.77,gap)
        # River groves stay in the alluvium. The Chisos road changes
        # from low desert through juniper and oak into higher pinyon.
        high=smooth(362,847,h)
        shade=smooth(.23,.71,growth)
        stream=smooth(294,48,water)*smooth(18,3,h-floor)
        tree=shade*(.06+high*.39+stream*.71)*smooth(.71,.17,grade)
        # Leave open desert and low river grass as scrub even near the
        # greener banks. The clusters are tied to observed foliage.
        tree*=smooth(4.26,10.71,gap)*(1.52 if layer==2 else 1.)
        forest=(growth>.236)&(rng.random(len(h))<tree)&(grade<.66)
        chance=rng.random(len(h))
        cover=np.where(chance<.59,0,np.where(chance<.766,5,np.where(chance<.838,1,
                np.where(chance<.901,2,np.where(chance<.967,4,3)))))
        cover=np.where((high>.58)&(cover!=0),5,cover)
        cover=np.where(forest,np.where((stream>.14)&(h<0),6,np.where(rng.random(len(h))<.69*high,8,7)),cover)
        if layer==2:keep&=forest|((cover==5)&(rng.random(len(h))<.61))
        if layer==1:keep&=(forest|(chance>.55)|(rng.random(len(h))<.42))
        # Keep an uninterrupted view from the overlook at the end of the
        # Sotol loop, the Boquillas bluff and the west-facing Window shelf.
        for key,s,heading,radius in [('sotolTurn',84,255.86,52),('window',205,292,42),
                                      ('santaTurn',65,245,77),('santaEnd',108,257,58),('boquillasView',815,51,44),
                                      ('muleTurn',130,128,53),('bank',197,250,54),('farm',290,64,34)]:
            q=area.by[key].pos(s)[[0,2]]
            a=np.radians(heading)
            dx,dz=x-q[0],z-q[1]
            forward=dx*np.sin(a)-dz*np.cos(a)
            off=abs(dx*np.cos(a)+dz*np.sin(a))
            fan=(forward>0)&(forward<radius)&(off<7+.8*forward)
            keep&=~(fan&((cover>=5)|(cover==3)))
            size[fan]*=.62
        keep&=(h>-480)&(x>p.limit[0])&(x<p.limit[2])&(z>p.limit[1])&(z<p.limit[3])
        for ix,key in enumerate(SPECIES):
            use=keep&(cover==ix)
            if not use.any():continue
            n=int(use.sum())
            mix[key]=mix.get(key,0)+n
            tree=ix>=6
            scale=size[use]*([1.14,1.1,1.,.87,1.025,1.24,1.026,.97,.967][ix])
            if not tree:scale*=.79+.367*shoulder[use]
            if tree:scale=np.minimum(scale,(gap[use]-1.6)/(5.2 if ix==6 else 4.1))
            height=h[use]-(.042 if not tree else .06)
            pts=np.c_[x[use],height,z[use]]
            value=place(pts,scale[:,None]*rng.uniform([.84,.86,.87],[1.18,1.22,1.17],(n,3)),
                 rng.uniform(0,6.283,n),rng.uniform([.759,.764,.706],[1.104,1.064,1.068],(n,3)),rng.uniform(0,1,n))
            # Fewer than one in seven sotols bears a flowering stalk.
            g.group(key+'0',value[::7] if ix==1 else value[::2])
            g.group(key+'1',value[np.arange(n)%7!=0] if ix==1 else value[1::2])
            if tree:g.solid(pts,.187*scale,3.1)
    # Fixed densities in metres, independent of render frustum and view ID.
    for layer,count,radius in [(0,571000,14.),(1,459000,58.),(2,283000,123.)]:
        for start in range(0,count,115000):
            n=min(count-start,115000)
            pick=rng.integers(len(area.points),size=n)
            distance=area.widths[pick]+1.15+rng.uniform(0,radius,n)
            pos=area.points[pick]
            if start==0:right=np.vstack([r.right for r in area.roads])
            candidate=pos+right[pick]*(distance*rng.choice([-1,1],n))[:,None]
            place_at(*candidate.T,layer)
    # Dense stands remain recognizable from the other riverbank and from
    # the overlook even where there is no road on the visible slope.
    for j in range(6):
        ids=rng.integers(len(p.xz),size=66000)
        pts=p.xz[ids]+rng.uniform(0,128,(len(ids),2))
        place_at(*pts.T,2)
    print('plants',mix,flush=True)

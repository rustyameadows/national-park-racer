"""Cedar Mesa buttes, exposed sandstone beds and talus fans."""
import numpy as np
from scipy.ndimage import maximum_filter,minimum_filter

from country import unit, smooth
from heights import pages
from geometry import place,grid,join,rgb
from stone import signed,skin,mass
from arches import SITES
from country import xy,SCALE
import assetio

def block(kind,seed,detail):
    """One stratified mass per draw. Normalized axes run along the rim,
    from foot to crown and from the supporting wall to the exposed face.
    All resolutions keep the same bedding planes, split and cap."""
    rng=np.random.default_rng(seed+3803)
    if kind=='shelf':
        # The Utah rims are stacks of different beds. Keep a broad
        # apron, a cut joint and a projecting shoulder. Break the crown
        # on a different plane in each variant, including at distance.
        joint=rng.uniform(.382,.592)
        ledge=rng.uniform(.703,.876)
        cap=rng.uniform(.38,.77)
        beds=[(-.41,1.67),(.074,1.425),(.244,1.132),(joint-.106,1.012),
              (joint-.031,.851),(joint,.933),(joint+.041,1.051),
              (ledge,.876),(ledge+.037,.941),(.945,.686),(.982,cap*.72),(1.,.012)]
        square=rng.uniform(.357,.791);lean=rng.uniform(-.311,.334)
    else:
        beds=[(-.77,.73),(-.04,1.),(.41,.98),(.58,.97),(.948,.776),(1.,.019)]
        square=rng.uniform(.33,.849);lean=rng.uniform(-.193,.221)
    phases=rng.uniform(-np.pi,np.pi,5)
    count=(7,13,21)[detail] if kind=='shelf' else (6,10,18)[detail]
    angle=np.arange(count)*2*np.pi/count
    flute=.119*np.sin(3.*angle+phases[0])+.066*np.sin(5.*angle+phases[2])+.059*np.sin(8.*angle+phases[1])
    edge=.166*np.sin(6.*angle+phases[4])+.067*np.cos(3.*angle+phases[0])
    lift=np.cos(angle)*rng.uniform(-.101,.11)+np.sin(angle)*rng.uniform(-.136,.187)
    shape=[];colors=[]
    for j,(h,size) in enumerate(beds):
        if detail==0:
            coarse=[0,2,4,6,8,10,11] if kind=='shelf' else [0,2,len(beds)-5,len(beds)-3,len(beds)-1]
            if j not in coarse:continue
        if detail==1 and j in [5,7] and len(beds)>9:continue
        crack=flute+.04*np.cos(j+angle*4.2)
        face=signed(np.sin(angle),square)
        x=size*(1.+crack)*signed(np.cos(angle),square)+lean*h
        y=h+.026*size*edge+lift*(size if kind=='scree' else .175)
        z=size*face*(1.+crack*.92)-.09*h+.05*np.sin(h*6.21+phases[4])
        if kind=='shelf':
            ledge_cut=np.sin(3.67*h+2.13*angle+phases[3])
            sag=.054*(np.cos(angle+phases[3])+.38*ledge_cut+.214*np.sin(angle*5+phases[4]))
            y+=size*sag+.022*edge
            x+=.074*ledge_cut*size
            z+=.091*np.sin(h*7.61+3*angle+phases[1])*size
        tone=.786+.172*h+edge+.082*np.sin(phases[3]+j*3.)
        colors.append(np.clip(tone,.22,1.)[:,None]*[1.,.971,.929])
        shape.append(np.c_[x,y,z])
    return skin(np.asarray(shape),np.asarray(colors),46 if kind!='scree' else 18)

def palette(g,kind,n):
    limits={'shelf':(118,519,2070),'scree':(65,142,413)}
    first,second,third=limits[kind]
    for i in range(n):
        k=i+{'shelf':433,'scree':954}[kind]
        g.models[kind+str(i)]=[(block(kind,k,2),0.,first),(block(kind,k,1),first,second),
                               (block(kind,k,0),second,third)]

def groups(g,kind,rng,points,size,angle,color=(1.,1.,1.),variants=19):
    palette(g,kind,variants)
    keys=rng.integers(0,variants,len(points))
    for i in range(variants):
        m=keys==i
        if not m.any():continue
        g.group(kind+str(i),place(points[m],size[m],angle[m],color[m] if np.ndim(color)>1 else color))

def candidates(p):
    k=p.area.zone
    xz,height,_=pages(k)
    pick=[]
    for start in range(0,len(height),140):
        # Nine metre shoulders on either side of the local crown.
        # Compare opposite samples too, to include narrow arêtes.
        src=height[start:start+140]
        h=np.nan_to_num(src,nan=-1.e5)
        crest=maximum_filter(h,(1,5,5))
        low=minimum_filter(h,(1,11,11))
        ridge=(h==crest)&(h-low>4.45)
        safe=(low>0)
        concave=np.zeros_like(h)
        for axis in (1,2):
            opp=(h-np.roll(h,3,axis))+(h-np.roll(h,-3,axis))
            concave=np.maximum(concave,opp)
        ridge|=(concave>4.2)&(h-low>6.)&(concave==maximum_filter(concave,(1,4,4)))
        # Do not generate a line of stones along an inset seam.
        tile,j,i=np.nonzero(ridge&safe)
        use=(i>=3)&(j>=3)&(i<=61)&(j<=61)
        pick.append(xz[start+tile[use]]+np.c_[i[use],j[use]]*2.)
    return np.vstack(pick)

def exposures(g,p,rng):
    q=candidates(p)
    d=p.area.gap(q)
    x,z=q.T
    # The San Juan cuts through continuous thin beds. Keep columns
    # out of these canyon walls and resolve their faces in the DEM.
    keep=(d>6.3)&(d<811.)&(z<8700.)
    for k in SITES:
        a,b=xy('mes',SITES[k][:2])
        keep&=np.hypot(x-a,z-b)>238.
    for block in towers():
        a,b,w,h,foot,skirt=block['box']
        keep&=(abs(x-a)>w+8)|(abs(z-b)>h+8)
    q=q[keep];d=d[keep]
    angle=np.arange(12)*(np.pi/6.)
    axes=np.c_[np.cos(angle),np.sin(angle)]
    height=p.field(*q.T)
    sample=q[:,None,:]+axes[None,:,:]*12.4
    relief=height[:,None]-p.field(*np.moveaxis(sample,-1,0))
    exposed=np.minimum(relief[:,:6],relief[:,6:])
    strongest=relief.argmax(axis=1)
    front=axes[strongest]
    drop=np.max(relief,axis=1)
    prominence=np.max(exposed,axis=1)
    chance=.38+.277*smooth(3.,12.,prominence)
    chance*=1.-.80*smooth(181.,940.,d)
    # A broad undercut belongs to the measured wall. A narrow cluster
    # projecting far beyond a steep face can read as a floating pinnacle.
    use=(drop>7.81)&(drop<43.)&(rng.random(len(q))<chance)
    # Only exposed beds receive a column. Do not replace earth mounds
    # under a canopy, or add trees on top of newly exposed stone.
    green,_,wood,_=p.basin.detail(*q.T)
    use&=(green<.54)&(wood<.335)
    if use.any():
        mask=use;kind='shelf'
        n=mask.sum()
        dz=drop[mask]
        a=front[mask]
        # Soil over a rounded DEM crown blends into the pedestal.
        reach=np.clip(2.66+.127*dz,2.94,10.3)
        reach=np.minimum(reach*rng.uniform(.79,1.13,n),.418*(d[mask]-1.3))
        radius=reach*rng.uniform(.723,1.26,n)
        yaw=np.arctan2(-a[:,0],a[:,1])+rng.uniform(-.281,.28,n)
        loc=q[mask]+a*(reach*rng.uniform(.16,.701,n))[:,None]
        extension=rng.uniform(.145,1.42,n)
        tall=np.clip(1.23*dz+extension,6.,73.)
        top=height[mask]+extension
        # Place each pedestal across the full cut instead of trusting a
        # single upslope post. The maximum outer radius includes flute,
        # angular corner and lean. Keep the same cap at all three LODs.
        angle=np.arange(20)*(.1*np.pi)
        a=np.c_[np.cos(yaw),np.sin(yaw)]
        b=a[:,::-1]*[-1.,1.]
        xz=loc[:,None,:]+2.28*(a[:,None,:]*(radius[:,None]*np.cos(angle))[:,:,None]
                             +b[:,None,:]*(reach[:,None]*np.sin(angle))[:,:,None])
        foot=np.min(p.field(xz[:,:,0],xz[:,:,1]),axis=1)
        tall=np.maximum(tall,(top-foot+2.28)/1.245)
        root=top-tall
        color=rng.uniform(.51,1.,(n,1))*np.array([1.,.953,.92])
        groups(g,kind,rng,np.c_[loc[:,0],root,loc[:,1]],np.c_[radius,tall,reach],yaw,color)
        print(kind,n,'crowns',round(float(tall.max()),1),'m',flush=True)

def scree(g,p,rng):
    # Erosion fans develop below high scarps. Use the uphill sample,
    # tangent, and slope of the underlying face to set the size and lie.
    road=np.vstack([r.p[::8] for r in p.area.roads if r.name in (
        'neck','valley','ascent','muley','drive','under','upper','sipapu','point','ledge',
        'kachina','riverbend','high','owachomo')])
    seeds=np.repeat(road,5,axis=0)
    q=seeds+rng.normal(0.,34.7,seeds.shape)
    gap=p.area.gap(q)
    q=q[gap>3.06];x,z=q.T
    y=p.field(x,z)
    grad=np.c_[p.field(x+2.2,z)-p.field(x-2.2,z),p.field(x,z+2.2)-p.field(x,z-2.2)]
    axis=unit(grad)
    slope=np.linalg.norm(grad,axis=1)/4.4
    cliff=p.field(*(q+axis*19.4).T)-y
    use=(slope<1.19)&(cliff>3.)&(rng.random(len(q))<.068+.311*smooth(4.,17.,cliff))
    if not use.any():return
    count=use.sum()
    n=np.repeat(np.flatnonzero(use),rng.integers(2,6,count))
    bank=axis[n]
    hit=q[n]+rng.normal(0.,1.318,(len(n),2))+bank*rng.uniform(-1.,1.,(len(n),1))
    weight=smooth(4.,16.,cliff[n])
    size=np.exp(rng.uniform(-1.52,.631,len(n)))*(.701+.512*weight)
    gap=p.area.gap(hit)
    valid=(gap>size*1.56+.33)
    if p.riparian is not None:
        tree,radius=p.riparian
        dist,i=tree.query(hit,distance_upper_bound=38.)
        valid&=dist>radius[np.minimum(i,len(radius)-1)]+.74
    # Test the *final* location. A fragment kicked a metre sideways
    # from a flat site may land halfway up the wall of a narrow gully.
    # Reject unstable sites where the next LOD drops out under a stone.
    x,z=hit.T
    h=p.field(x,z)
    drop=np.zeros_like(h)
    for ax,az in [(1.,0.),(-1.,0.),(0.,1.),(0.,-1.)]:
        step=np.maximum(1.16,size)
        drop=np.maximum(drop,np.abs(h-p.field(x+ax*step,z+az*step))/step)
    u=x/4.;v=z/4.
    i=np.floor(u);j=np.floor(v)
    a,b,c,d=(p.field(4*(i+du),4*(j+dv)) for du,dv in ((0,0),(1,0),(0,1),(1,1)))
    u-=i;v-=j
    lod=np.where(u+v<=1,a+(b-a)*u+(c-a)*v,d+(c-d)*(1-u)+(b-d)*(1-v))
    valid&=(drop<.943)&(h-lod<.186*size+.084)
    q=hit[valid];n=n[valid];bank=bank[valid];size=size[valid]
    h=p.field(*q.T)
    yaw=np.arctan2(bank[:,0],-bank[:,1])+rng.uniform(-.65,.65,len(n))
    y=h-.206*size*(1.+drop[valid])
    angle=bank[:,0]*.182+bank[:,1]*.361
    pale=np.clip(.68+.26*np.cos(q[:,0]*.00431+q[:,1]*.00373)+angle,.1,1.)
    x,z=q.T
    pale=np.where((z<-6700)|(z>7880),.71*pale+.27,pale*.52)
    color=rgb('a95034')+pale[:,None]*(rgb('e4cbaa')-rgb('af522c'))
    color*=rng.uniform(.51,.971,(len(n),1))
    at=np.c_[q[:,0],y,q[:,1]]
    dims=size[:,None]*rng.uniform([.61,.423,.487],[1.16,1.27,.971],(len(n),3))
    groups(g,'scree',rng,at,dims,yaw,color,variants=7)
    solid=(size>.73)&(p.area.gap(q)>size*1.54+.76)
    g.solid(at[solid],.73*size[solid],.79*dims[solid,1])
    print(len(n),'fragments',flush=True)


def towers():
    return [tower for tower in assetio.catalogue('VOGS-kit')['towers']
            if tower['name'] not in ('skyline','muley','dugway')]

def red_rock(g,p):
    # The original Cedar Mesa sculpt and cut lines already belong to this
    # datum. Preserve its vertex positions, curvature and both detail meshes.
    # The larger Muley and Dugway cuts are carried by the playable DEM.
    for tower in towers():
        pair=[]
        for tag in ['near','far']:
            rec=tower[tag]
            a=np.frombuffer(assetio.read_block(rec['vb'],assetio.BUNDLES),'u1').reshape(-1,32)
            idx=np.frombuffer(assetio.read_block(rec['ib'],assetio.BUNDLES),'<u4')
            assert len(idx)==rec['count'] and np.all(a[:,28]==33)
            v=np.zeros((len(a),13),'f')
            v[:,:3]=a[:,:12].copy().view('<f4')/SCALE
            v[:,3:6]=unit(a[:,12:15].view('i1').astype('f')/127.)
            v[:,6:9]=np.minimum(1.,a[:,16:17]/220.)*[1.,.971,.942]
            v[:,9]=1.
            v[:,10:12]=a[:,16:18]/255.
            v[:,12]=46
            pair.append((v,idx))
        pts=pair[0][0][:,:3]
        # The manifest top is measured before reducing the export mesh.
        assert abs(np.max(pts[:,1])+1500.-tower['top'])<.08,tower['name']
        lo,hi=pts.min(0),pts.max(0)
        for piece,start,end in [(pair[0],0.,1507.),(pair[1],1507.,16400.)]:
            g.views.append((piece,place([0.,0.,0.]),lo,hi,0,start,end))
    print(len(towers()),'original Cedar Mesa reliefs',flush=True)

def install(g,p):
    rng=np.random.default_rng(180164)
    red_rock(g,p)
    exposures(g,p,rng)
    scree(g,p,rng)

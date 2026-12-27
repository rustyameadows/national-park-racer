"""Background shoreline across Hilo Bay.

Bright, weakly vegetated patches suggest roof groups, dark high-greenness
patches suggest canopy. A second check against the local height envelope
keeps the nearest gaps open. These are distant masses, not traced parcels.
"""
import numpy as np
import rasterio as rio
from scipy.ndimage import map_coordinates

from geometry import grid, column, plank, transform, join, place
from forest import tint
from voyage import FIELD,read,smooth
from crownsight import Crowns


def roofs(long,hip=False):
    near=[]
    def box(x,y,z,w,h,d,c,kind=5):
        return transform(plank(kind),place([x,y,z],[w,h,d],tint=c))
    main=box(0,.27,0,.95,1.36,.94,'cac7bb')
    eave=box(0,.94,0,1.,.092,1.,'ffffff' if long else 'ccbdb2')
    near.extend([main,eave])
    if long:
        near.append(box(.03,.988,.19,.37,.068,.16,'95908a'))
        near.append(box(-.26,.994,.19,.15,.086,.16,'787577'))
        for side in (-1,1):
            near.append(box(.13,.62,side*.475,.64,.25,.011,'4d686a',11))
            near.append(box(.13,.781,side*.483,.72,.03,.06,'f2eed7'))
            for x in (-.164,.041,.243,.43):
                near.append(box(x,.584,side*.484,.014,.318,.015,'eee7d4'))
            near.append(box(-.34,.32,side*.479,.18,.77,.014,'988d7e'))
            near.append(box(side*.477,.642,.0,.02,.25,.73,'5a797c',11))
        near.append(box(.18,1.,-.25,.26,.18,.27,'bbb9ac'))
    else:
        for s in (-1,1):
            near.append(box(0,.59,s*.472,.71,.37,.019,'496570',11))
            near.append(box(0,.788,s*.475,.79,.05,.102,'f7efd7'))
            near.append(box(-.17,.44,s*.48,.13,.85,.042,'9d8e7d'))
            near.append(box(.18,.58,s*.487,.021,.43,.029,'f6f1de'))
            near.append(box(s*.477,.581,0,.013,.35,.58,'45585c',11))
        pos=np.array([[[-.51,.98,-.51],[-.51,1.19,0],[-.51,.98,.51]],
                      [[.51,.98,-.51],[.51,1.19,0],[.51,.98,.51]]])
        if hip:
            pos[:,1,0]*=.47
            pos[:,1,1]=1.27
        roof=[grid(pos,'e2e7e6' if hip else 'faf5ef',20)]
        for side in (-1,1):
            roof.append(grid(np.array([[[side*.502,.971,-.499],[side*.502,.971,.499]],
                                       [[side*pos[1,1,0],pos[1,1,1],0],[side*pos[1,1,0],pos[1,1,1],0]]]),'807d78' if hip else 'ded3c2',20 if hip else 5))
        near.append(join(roof))
    # Small roof silhouettes still cover tens of pixels in a 4K photograph
    # across the bay. Keep the ridge, overhang and a local frame for the
    # recessed windows even after individual mullions stop contributing.
    shell=box(0,.27,0,.95,1.36,.94,'e5dfcb',37 if long else 38)
    wall=shell[0]
    wall[:,10]=np.where(abs(wall[:,3])>.5,wall[:,2],wall[:,0])+.5
    wall[:,11]=wall[:,1]
    far=[shell,eave]
    if long:
        far.append(near[2])
    else:
        far.append(near[-1])
    return [(join(near),0,1180),(join(far),1180,6102)]


def skyline_tree():
    # Grouped crowns on the far shore. A narrow bole leaves a gap for
    # glimpses of the roofs behind. Close the apex against high cameras.
    bole=column([(-.24,.036),(.68,.022)],4,8,'796447',phase=.14)
    head=column([(.18,.002),(.32,.412),(.63,.491),(.889,.383),(1.,.0)],
                6,0,phase=.68,ruffle=.31,seed=620)
    v=head[0]
    v[:,6:9]*=np.clip(.319+.723*v[:,1:2],.34,1.04)
    v[-7:,1]=1.031
    v[-7:,3:6]=[0,1,0]
    v[:,0]+=(v[:,1]-.46)*.224
    # Break the row of repeated round crowns. The stem and main lobe
    # continue through the outer tier. Satellite stems and seed clusters
    # share each instance's rotation, height and attachment point.
    from leafage import fringe
    near=[bole,head]
    outer=[bole,head]
    for j in range(3):
        angle=j*2.398+.46
        center=np.array([np.cos(angle)*.287,.482+.092*j,np.sin(angle)*.292])
        rings=[(-.39,.0),(-.16,.385),(.09,.496),(.271,.347),(.371,.0)]
        v,idx=column(rings,5,0,phase=.43,ruffle=.36,seed=395+j)
        v[:,6:9]*=np.clip(.71+.81*v[:,1:2]+.034*j,.32,1.056)
        v[-6:,1]=.376
        v[-6:,3:6]=[0,1,0]
        crown=(v,idx)
        loc=place(center,[.718,.79,.664],angle)
        core=transform(crown,loc)
        tips=fringe(v.reshape(-1,6,13)[2:4,:5,:3].reshape(-1,3),.146,891+j,count=2)
        near.extend([core,transform(tips,loc)])
        if j!=1:outer.append(core)
    return [(join(near),0,1220),(join(outer),1220,6102)]


def altitude(p,x,z):
    x0,z0,y=p.far
    coarse=map_coordinates(y,[(z-z0)/32,(x-x0)/32],order=1,mode='nearest')
    edge=np.minimum(np.minimum(x-p.x,p.X-x),np.minimum(z-p.z,p.Z-z))
    return coarse+(p.field(x,z)-coarse)*smooth(3.,64.,edge)


def city(g,p,nursery):
    g.models['district']=roofs(True)
    g.models['eaves']=roofs(False)
    g.models['bayside']=skyline_tree()
    g.models['pavilionRoof']=roofs(False,True)
    g.spacing['pavilionRoof']=177
    g.spacing.update({'district':193,'eaves':174,'bayside':274})
    survey=Crowns(p.area)
    rng=np.random.default_rng(248)
    with rio.open(FIELD/'imagery/Bay.tif') as src:
        image=src.read().astype('f')
        dx,dz=read('cover/inventory.json')['Bay']['to_26905_m']
        top=p.area.origin[1]-src.bounds.top-dz
        left=src.bounds.left+dx-p.area.origin[0]
    def fields(step):
        u,v=np.mgrid[-3480:2970:step,-3450:3480:step]
        pts=np.stack([u,v],axis=2).reshape(-1,2)
        pts=pts+rng.uniform(-.389,.389,pts.shape)*step
        x,z=pts.T
        y=altitude(p,x,z)
        land=y>1.05
        dist,idx=nursery.lanes.query(pts,distance_upper_bound=254.)
        land&=dist>171.
        # Respect the open airfield and bay. No buildings over runways
        # even where bare pavement is bright in all three bands.
        air=(x>946)&(z>434)&(z<1510)&(x+z>2060)
        land&=~air
        x,z=pts[land].T;y=y[land];dist=dist[land]
        ij=[(z-top)/10-.5,(x-left)/10-.5]
        r,gc,b=[map_coordinates(channel,ij,order=1,mode='nearest') for channel in image]
        tone=(r+gc+b)/3
        height,known=survey.at(pts[land])
        return x,y,z,tone,gc-r,height,known,dist
    for key,step in [('district',37),('eaves',22),('bayside',16)]:
        x,y,z,luma,leaf,h,known,dist=fields(step)
        near=(x>-810)&(x<1820)&(z>-773)&(z<807)
        if key=='bayside':
            prob=smooth(2,19,leaf)*smooth(93,42,luma)*.92
            # Leave the fine-grained, reflective western street blocks
            # readable through the belt of trees. Retain larger groups in
            # dark green pixels and the measured heights on the peninsula.
            grove=smooth(7,26,leaf)*smooth(92,39,luma)
            prob=np.where(near,prob,prob*(.418+.607*grove))
            prob=np.where(known,np.where(h<5,0.,np.maximum(prob,.79)),prob)
            select=(rng.random(len(x))<prob)&(dist>197)
            h=np.where(known,np.clip(h,4,28.),rng.uniform(9,23,len(h)))
            h=np.where(near|known,h,h*(.61+.55*grove))
            wide=rng.uniform(.79,1.29,len(h))*h
            size=np.c_[wide,h,wide*(.76+.207*grove)]
            yaw=rng.uniform(0,np.pi*2,len(x))
            color=tint(['294a35','38653b','55723b','667b37','435830','24452d'],rng.random(len(h)),
                       rng.uniform(.79,1.14,len(h)))
        else:
            long=key=='district'
            select=(luma>(89 if long else 61))&(leaf<11)
            if not long:
                # The port is an orthogonal series of long sheds. Leave
                # clearance between them, never overlay the smaller houses.
                select&=((luma<89)&~near)|(x<-1000)
            else:select&=(~near)|(z>205)
            select&=(~known)|((h>2.5)&(h<21.3))
            select&=(x>815)|(z>556)|(x<-112)
            h=np.where(known,np.clip(h,3.2,17.),rng.uniform(5.2,12.91,len(h)) if long else rng.uniform(3.45,7.8,len(h)))
            size=np.c_[rng.uniform(.74,1.04,len(h))*step,h,rng.uniform(.41,.76,len(h))*step]
            if long:
                size[near,0]*=.83
                size[near,2]*=.86
            yaw=np.where(x<-986,-.464,np.where((x>667)&(z<355),-.576,.004))+rng.uniform(-.068,.068,len(h))
            color=tint(['fff4e2','d0cfbe','dcdbd9','eaf1ed','b1bcbe','f1ddbe','e0b195'],rng.random(len(h)),
                       rng.uniform(.83,1.05,len(h)))
        pts=np.c_[x,y,z]
        seed=np.mod(.081*x+.137*z,1.)
        if key=='eaves':
            # Some hipped and some gabled roofs. Keep height evidence
            # and surveyed gaps independent of the roof treatment.
            hip=np.mod(.271*x-.139*z,1.)<.47
            # Aerial blue-gray metal, pale tin and oxide roofs.
            warm=np.mod(.047*x+.093*z,1.)
            angles=np.where(warm<.183,np.pi/2,0.)
            # Keep both nominal wall dimensions and the solid footprint
            # when turning the gable across a short building.
            swap=angles!=0.
            size[swap]=size[swap][:,[2,1,0]]
            yaw+=angles
            oxide=warm>.917
            color[oxide]*=[.914,.647,.498]
            color[hip&~oxide]*=[.848,.932,.971]
            for k,mask in [('eaves',select&~hip),('pavilionRoof',select&hip)]:
                g.group(k,place(pts[mask],size[mask],yaw[mask],color[mask],seed[mask]))
        else:
            g.group(key,place(pts[select],size[select],yaw[select],color[select],seed[select]))
        # Beyond the drivable sheet the city only contributes to the skyline.
        # Inside it match the solid footprint including off-road approaches.
        rows=np.flatnonzero(select&near)
        if key=='bayside':g.solid(pts[rows],.69,5.)
        else:
            for j in rows:
                a=.46*size[j,0];b=.454*size[j,2]
                tx=np.linspace(-a,a,max(2,round(1.27*a)))
                tz=np.linspace(-b,b,max(2,round(1.27*b)))
                corners=np.vstack([np.c_[tx,tx*0+b],np.c_[tx,tx*0-b],
                                   np.c_[tz*0+a,tz],np.c_[tz*0-a,tz]])
                u,v=np.cos(yaw[j]),np.sin(yaw[j])
                xx,zz=(corners@[[u,v],[-v,u]]).T
                g.solid(np.c_[x[j]+xx,xx*0+y[j],z[j]+zz],1.06,h[j],base=-3.)
    uplands(g,p,nursery.bio)


def uplands(g,p,bio):
    """Smaller roof groups continue up the open strips behind the west shore.

    The Bay texture ends 3.5 km west of the origin, close enough for the
    houses to end abruptly in the view from Mokuʻola. Use the adjoining
    September observation. Only the far silhouettes are needed up here.
    """
    rng=np.random.default_rng(381)
    x,z=np.mgrid[-7720:-3500:22,-4130:4420:22].reshape(2,-1)
    x=x+rng.uniform(-8.,8.,len(x))
    z=z+rng.uniform(-8.,8.,len(z))
    q=np.c_[x,z]
    green,dense=bio.at(q)
    tone=map_coordinates(bio.data[:,:,3],[z/10+.5*bio.side-.5,
                         (x-bio.offset)/10+.5*bio.side-.5],order=1,mode='nearest')/252.
    y=altitude(p,x,z)
    field=smooth(305,157,y)*smooth(7900,5820,np.hypot(x,z))*smooth(1,18,y)
    bright=smooth(.14,.73,tone)
    houses=(rng.random(len(x))<field*smooth(.696,.26,green)*(.23+.77*bright))
    woods=(~houses)&(rng.random(len(x))<field*(.05+dense*.39+green*.124))
    # At most one crown or one roof per cell. Use only the distant
    # models, letting the textured terrain carry the last few kilometres.
    for key,mask in [('eaves',houses),('bayside',woods)]:
        n=mask.sum()
        name='upland-'+key
        mesh=g.models[key][-1][0]
        g.models[name]=[(mesh,0,11400)]
        g.spacing[name]=394
        pos=np.c_[x[mask],y[mask]-.77,z[mask]]
        if key=='eaves':
            size=rng.uniform([11,5,9],[21,11,16],(n,3))
            yaw=np.where(z[mask]>0,-.424,.16)+rng.uniform(-.2,.2,n)
            palette=['dadaba','ccc1b2','d8b792','939797','f4ece4','e4ddd5']
        else:
            h=rng.uniform(10,24,n)*(1.-.48*bright[mask])
            size=np.c_[h*1.41,h,h*1.14]
            yaw=rng.uniform(0,2*np.pi,n)
            palette=['2e5233','2a492f','3a6633','658136']
        color=tint(palette,rng.random(n),rng.uniform(.77,1.09,n))
        g.group(name,place(pos,size,yaw,color,rng.random(n)))

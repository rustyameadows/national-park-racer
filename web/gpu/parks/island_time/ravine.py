"""A locally reconstructed wall where the 10 m ground model loses both falls.

Height, lip, approach and photo direction are retained. Fine ledges, vines,
shelter, plunge and spray are modelled forms, not resolved elevation data.
"""
import numpy as np

from earth import DROPS, rim, cascade
from geometry import column, join, grid, transform, place
from forest import spray,tint
from survey import smooth

MOSS=['567632','506b2c','688539','28562b','377041','26492a','5d853d','3d612d']


def plant_model():
    """Irregular trailing clumps with leaves, no vertical billboard planes."""
    from leafage import fringe
    random=np.random.default_rng(1038)
    near=[];far=[]
    for i in range(6):
        ang=i*2.4
        x,z=random.uniform(.07,.342)*np.array([np.cos(ang),np.sin(ang)])
        size=random.uniform(.235,.68)
        h=random.uniform(.53,1.24)
        centre=np.array([x,(.81-h)*.46,z])
        profile=[(-.61,.025),(-.29,.29),(-.04,.47),(.245,.49),(.45,.23),(.51,.05)]
        v,j=column(profile,6,0,phase=ang,ruffle=.42,seed=384+i)
        v[:,6:9]*=np.clip(.78+.59*v[:,1:2],.46,1.12)
        near.append(transform((v,j),place(centre,[size,h,size],ang)))
        if i%2:
            piece=column([(-.585,.012),(-.21,.413),(.195,.481),(.41,.32),(.53,.021)],6,0,
                         phase=.42,ruffle=.31,seed=601+i)
            piece[0][:,6:9]*=np.clip(.798+.614*piece[0][:,1:2],.45,1.025)
            lobe=transform(piece,place(centre,[size*1.61,h*1.06,size*1.69],ang))
            far.append(lobe)
            out=lobe[0].reshape(5,7,13)[:4,:6,:3].reshape(-1,3)
            far.append(fringe(out[1::3],.138,603+i,drape=.76,count=2))
        q=random.uniform(-.42,.42,(8,3))*[size,h,size]+centre
        near.append(spray(q,random.uniform(.087,.24,len(q)),random))
    outer=column([(-.62,.058),(-.39,.409),(-.13,.48),(.24,.495),(.51,.326),(.62,.033)],
                 6,0,phase=.78,ruffle=.377,seed=88)
    outer[0][:,6:9]*=np.clip(.81+.37*outer[0][:,1:2],.53,1.13)
    return [(join(near),0,54),(join(far),54,282),(outer,282,548)]


def hangers(g,number,radius,pos,u0,t,ground):
    """Run the damp roots in related vertical streaks across the ledges.

    Keep the water clear down the centre, with a greener right bank. Each
    root starts on a vertex of this cliff, including on an undercut.
    """
    rng=np.random.default_rng(2954+number)
    row,col=np.indices(u0.shape)
    s=(col-(u0.shape[1]-1)*.5)*.465/radius
    y=pos[:,:,1]
    axis=s+1.19*np.sin(.083*y+.29*s)+1.08*np.sin(.042*y+.8)
    m=np.sin(.366*axis+2.23)+.617*np.cos(.991*axis-.172*y)+.57*np.sin(.364*y+axis*.161)
    streak=np.cos(axis*1.77-.078*y)
    channel=abs(axis-2.63*np.sin(t*3.4))
    wet=smooth(4.68,11.38,channel)*smooth(37,17,abs(s))
    forest=smooth(.152,.642,t+.078*m-.096*(axis>0)-.054*np.sin(s*.294))
    growth=wet*forest*smooth(-1.15,1.14,.643*m+.55*streak+.83*t)
    mask=(y>ground-.263)&(t<.987)&(rng.random(y.shape)<.369*growth)
    i,j=np.nonzero(mask)
    n=len(i)
    size=rng.uniform(.36,1.37,n)*radius*(.42+1.27*smooth(5.59,19,channel[i,j]))
    depth=size*rng.uniform(.85,3.06,n)
    tone=tint(MOSS,.31+.231*m[i,j]+rng.normal(0,.31,n),rng.uniform(.726,1.18,n))
    g.group('vines',place(pos[i,j],np.c_[size,depth,size],rng.uniform(0,6.28,n),tone,rng.random(n)))
    # The highest, longest runners hang forward from the edge, irregular
    # at the tips. Repeat small groups along a common axis of growth.
    for col in np.where((abs(s[0])>6.6)&(abs(s[0])<34.))[0][::4]:
        i=y[:,col].argmax()
        if rng.random()>.794:continue
        count=rng.integers(7,24)
        h=rng.uniform(2.76,15.8)*radius
        start=pos[i,col]
        along=np.linspace(0.,1.,count)
        centers=start+np.c_[.31*np.sin(1.26*along),-h*along,.27*np.sin(5.12*along)]
        centers+=rng.normal(0,.216,centers.shape)
        w=(1.-along*.68)*rng.uniform(.593,2.15,count)*radius
        colors=tint(MOSS,rng.random(count),rng.uniform(.744,1.06,count))
        g.group('vines',place(centers,np.c_[w,w+h*3/count,w],rng.random(count)*6.28,colors,rng.random(count)))


def cliff(g,p,number,rng):
    _,__,f,lip,base=DROPS[number]
    radius=1. if not number else .60
    drop=(lip-base)
    # Sweep the concavity from the bed to the projecting sill. Depth noise
    # is continuous in world metres. The horizontal joints break and resume
    # independently of either sampled grid or viewing distance.
    height,span=np.meshgrid(np.linspace(-6,drop+1.7,int(drop*2+20)),
                          np.linspace(-80*radius,80*radius,int(344*radius+1)),indexing='ij')
    v=span
    y=height+base-355
    u0=np.abs(v/radius)
    t=height/drop
    w=smooth(58,5,u0)
    inset=-2.23+8.*smooth(.01,.27,t)*smooth(1.,.78,t)
    outer=smooth(7.,87.,u0)
    axis=outer*(64+8*np.cos(.161*v)+2.1*np.sin(.34*height+.04*v))
    wrap=1.-.14*np.sin(t*3.83)+.18*np.sin(.124*v)
    coarse=.82*np.sin(v*.207+t*7.31)+1.26*np.sin(v*.045-t*4.88)+.35*np.cos(v*.766)
    bed=.83*np.sin(y*.32+v*.055)+.32*np.cos(y*1.65-v*.131)
    bed+=.41*np.tanh(3.2*np.cos(y*.638+1.62*np.sin(v*.119)))
    bed+=1.44*smooth(.95,.81,t)*smooth(5.,18.,u0)*np.cos(v*.583+t*3.2)*np.sin(.143*y+.071*v)
    bed+=2.57*smooth(.95,.81,t)*smooth(4.,12.,u0)*np.sin(v*.184+.026*y)*np.cos(v*.241-.081*y)
    # Retain the wet lip and let the irregular island rim mask the very
    # outer edge. Suppress any back faces showing above the bank.
    u=(.27+inset*w+axis*wrap+coarse*1.29+bed+rng.normal(0,.126,y.shape))*radius
    u+=(1-smooth(.86,1.,t))*.94
    u*=1-.90*smooth(.92,1.,t)*smooth(14.,0.,u0)
    # The wet face stays in front of the coarser support wherever its
    # interior is exposed. Otherwise little islands of meadow poke through.
    u=np.maximum(u,-.42*radius)
    if number==1:
        # At the right side of Kahūnā the recorded tributary turns below
        # the wall. Keep the return behind the stream, with space for a
        # planted bank between the two. Retain the original water lip.
        upper=np.maximum(.17,.924*abs(v)-11.35)
        u+=smooth(-12.,-20.,v)*(np.minimum(u,upper)-u)
    x,z=rim(number,u,v)
    ground=p.field(x,z)
    roll=smooth(58,80,u0)
    y+=np.minimum(0,ground-y-4)*roll
    y-=smooth(7,56,u0)*smooth(.81,1.,t)*(3+np.maximum(u0-22,0)*.245)
    y-=4*smooth(.99,1.012,t)
    pos=np.stack((x,y,z),axis=-1)
    # q.x is lateral distance from the wet chute. q.y rises from the pool.
    uv=np.stack([v/radius,t],axis=-1)
    g.static(grid(pos,'ffffff',30,uv))
    hangers(g,number,radius,pos,u0,t,ground)
    # Close the recessed gorge at the top, without stretching the low
    # forest floor across the fall. Each return shares the highest vertex
    # of its own wall column. Taper into the surveyed top behind the cut.
    column_ids=np.arange(pos.shape[1])
    top=y.argmax(axis=0)
    peak=pos[top,column_ids]
    line=v[0]
    side=np.abs(line)/radius
    edge=u[top,column_ids]
    retreat=smooth(72,54,side)
    start=np.minimum(edge-1.5,-15.4)*retreat+edge*(1.-retreat)
    q=np.linspace(0,1,72)[:,None]
    grain=.163*np.sin(line*.637)+.102*np.sin(2.76*line+q*25.)
    overlap=(.39+.27*np.cos(line*1.57)+grain)*retreat
    a=start+(edge-start)*q
    a+=overlap*np.sin(q*np.pi)*smooth(.71,.91,q)
    x1,z1=rim(number,a,line)
    tx,tz=rim(number,start,line)
    back=p.field(tx,tz)-.78
    rim_height=lip-355-.43+smooth(3,8,side)*(.89+grain)
    # Keep each course of the ledge rooted on a different shelf. Outside
    # the recess the underlying hillside already carries the load.
    bed=back+(rim_height-back)*smooth(0,.37,q)
    bed+=.16*np.sin(a*1.42+line*.51)*smooth(0,.53,q)
    exposure=smooth(.866,1.,q)
    tile=bed+(peak[:,1]-bed)*exposure
    tile=np.minimum(tile,peak[:,1]+1.41+1.46*(1-exposure))
    tile=tile*retreat+(1-retreat)*np.minimum(bed,p.field(x1,z1)-1.6)
    shelf=np.stack((x1,tile,z1),axis=-1)
    shelf[-1]=peak
    uv1=np.stack(np.broadcast_arrays(line/radius,(tile+355-base)/drop),axis=-1)
    g.static(grid(shelf,'ffffff',30,uv1))
    # Different growth on wet and dry parts. Clusters and their associated
    # loose stones share the same position on the *mesh*, never on the
    # smoothed survey grid behind it.
    def project(n):
        i=rng.integers(1,len(y)-4,n)
        j=rng.integers(1,y.shape[1]-1,n)
        h=y[i,j]
        dist=u0[i,j]
        wet=np.cos(v[i,j]*.2+.07*h)+np.sin(h*.16+.062*v[i,j])+.63*np.sin(.46*v[i,j]+.08*h)
        body=smooth(12 if not number else 7,39 if not number else 25,dist)
        prob=(.16+.39*wet+1.3*body)*smooth(6.,17.,dist)*smooth(.15,.62,t[i,j])
        if not number:prob*=smooth(5.45,23.1,dist+.49*wet)
        keep=(rng.random(n)<prob)&(h>ground[i,j]-.47)
        return pos[i[keep],j[keep]],body[keep],wet[keep]
    pts,band,key=project(round(8534*radius))
    count=len(pts)
    size=(rng.uniform(.46,2.138,count)+1.79*band)*radius
    shade=tint(MOSS,.47+.19*key+rng.normal(0,.19,count),rng.uniform(.72,1.23,count))
    g.group('vines',place(pts,np.c_[size,size*rng.uniform(.69,2.39,count),size],
                              rng.uniform(0,6.28,count),shade,rng.random(count)))
    pts,band,key=project(round(515*radius))
    count=len(pts)
    size=(rng.uniform(1.4,3.78,count)+band)*radius
    shade=tint(['473f37','34352f','47473a','485438','2d302a'],rng.random(count),rng.uniform(.77,1.09,count))
    g.group('rock',place(pts,np.c_[size,size*rng.uniform(.23,.74,count),size*.92],
                         rng.uniform(-.53,.53,count),shade,rng.random(count)))
    # Overhanging vegetation extends to the crest of the chute. Do not lay
    # any solid colliders in the river or the plunge water.
    v=rng.uniform(-46*radius,46*radius,650)
    v=v[abs(v)>5.4*radius]
    u=rng.uniform(-6.6,.55,len(v))
    x,z=rim(number,u,v)
    y=np.maximum(p.field(x,z),lip-355-2.27)
    size=rng.uniform(.92,4.61,len(y))
    g.group('vines',place(np.c_[x,y,z],np.c_[size,size*rng.uniform(.88,2.14,len(y)),size],
                                  v,tint(MOSS,rng.random(len(y)),rng.uniform(.79,1.12,len(y)))))


def plant_walls(g,p,nursery):
    g.models['vines']=plant_model()
    rng=np.random.default_rng(1537)
    for k in range(2):cliff(g,p,k,rng)
    # Extending the grade on near-vertical banks rejects trunks, as it
    # should. Fill those banks with short rooted crowns. Protect the gorge
    # views in three dimensions so the clearing stops at the facing wall.
    pts=rng.uniform([-967,-247],[-366,451],(14742,2))
    x,z=pts.T
    y=p.field(x,z)
    d,i=nursery.lanes.query(pts)
    grade=np.hypot(p.field(x-1,z)-p.field(x+1,z),p.field(x,z-1)-p.field(x,z+1))
    keep=(d>nursery.width[i]+11.)&(p.kind[p.index(x,z)]<80)
    needed=(grade>1.85)|((grade>1.1)&(x<-605)&(z>54)&(z<288))
    for k,(_,__,f,lip,base) in enumerate(DROPS):
        u,v=cascade(x,z,k)
        shoulder=1 if not k else .61
        behind=(u<-.66)&(u>-76)&(abs(v)<46)
        needed|=behind&((abs(v)>5)|(u<-19))
        keep&=(u<-.66)|(u>236)|(abs(v)>np.where(u<65,36.*shoulder,13.+.096*u))
        keep&=(u<-19)|(u>13)|(abs(v)>5.6)
        keep&=(abs(v)>36*shoulder)|(u<-13)|(u>37)|(y>base-355+23)
    ok=keep&needed
    scale=rng.uniform(5.6,15.3,sum(ok))
    g.group('hillside',place(np.c_[x[ok],y[ok]-scale*.17,z[ok]],
                            np.c_[scale,scale*.96,scale],rng.uniform(0,6.28,len(scale)),
                            tint(MOSS,rng.random(len(scale)),rng.uniform(.77,1.27,len(scale)))))
    # Fill the adjacent forest vertically by surface area. Uniform planting
    # in plan view alone leaves the steep banks almost totally bare.
    for k,(cx,cz,f,lip,base) in enumerate(DROPS):
        pts=rng.uniform([-115,-113],[163,146],(48200,2))+[cx,cz]
        x,z=pts.T
        u,v=cascade(x,z,k)
        d,i=nursery.lanes.query(pts)
        ok=(u>-69)&(d>nursery.width[i]+4.)&(u<254)
        ok&=(abs(v)>np.where(u<-8,7.,20.)*(1. if not k else .55))
        y=p.field(x,z)
        slope=np.hypot(p.field(x+1,z)-y,p.field(x,z-1)-y)
        ok&=(slope>.32)&(p.kind[p.index(x,z)]<80)
        ok&=(abs(v)>(28. if not k else 17.))|(u<-12)|(u>39)|(y>base-355+11)
        ok&=rng.random(len(y))<np.minimum(.88,.116*slope)
        # Preserve a narrower, more veiled gap at the small waterfall.
        ok&=nursery.sight(pts,.49)|(slope>1.38)|(u<-6.)
        pts=np.c_[x[ok],y[ok],z[ok]]
        n=len(pts)
        size=rng.uniform(1.3,5.6,n)
        g.group('vines',place(pts,np.c_[size,size*rng.uniform(.86,1.79,n),size],rng.uniform(0,6.28,n),
                            tint(MOSS,rng.random(n),rng.uniform(.71,1.25,n)),rng.random(n)))

    from broadleaf import bank_tree
    g.models['bankTree']=bank_tree()
    # Foreground at Kahūnā. A smaller tributary seen in parts, with
    # foliage breaking the view towards the bottom of the cataract. Keep
    # the root of every stem on the lower slope, beyond the balcony and
    # below the road. Compare the Kahūnā and ʻAkaka plates independently.
    for i,(x,z,spread,h,angle,leaf) in enumerate([
            (-437.9,35.,.855,1.083,.37,'375936'),
            (-427.4,31.2,.854,1.06,1.12,'316331'),
            (-437.,29.1,1.06,1.268,2.91,'294c35'),
            (-431.6,32.9,.677,.744,1.49,'427338'),
            (-605.4,214.8,.85,.929,.16,'365923')]):
        y=p.field(np.array([x]),np.array([z]))[0]
        g.group('bankTree',place([x,y-.16,z],[spread,h,spread],angle,leaf,.27*i))
    for angle,(x,z,s) in enumerate([(-436.6,40.,.997),(-427.7,36.1,1.39),
                                    (-425.,37.44,1.54),(-438.,36.8,1.51)]):
        y=p.field(np.array([x]),np.array([z]))[0]
        g.group('treeFern',place([x,y-.18,z],[s,s,s],angle,'538132'))

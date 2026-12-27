"""Island broadleaves in relief and silhouette.

The layer beneath a folded spray consists of overlapping, veined leaves.
The tile's edges are periodic. No source photo, masked card or screen-space
dither is needed when a crown passes in front of the sky.
"""
from functools import lru_cache
import numpy as np
from scipy.ndimage import gaussian_filter
from geometry import join,place,transform,column
from survey import unit


@lru_cache
def blades():
    """RG is tangent normal, B reflects local light and A varies leaf age."""
    n=1024
    rng=np.random.default_rng(62951)
    # Base tone, two local slopes, freshness. Paint a dark substrate first,
    # then grow groups from each fork. Upper leaves cast short shadows.
    tone=np.full((n,n),.16,'f')
    freshness=np.full_like(tone,.35)
    nx=np.zeros_like(tone)
    ny=np.zeros_like(tone)
    for repeat,radius,start,finish in [(480,40,.19,.49),(704,34,.27,.66),(755,28,.37,.85)]:
        y,x=np.mgrid[-radius:radius+1,-radius:radius+1].astype('f')
        for g in range(repeat):
            node=rng.uniform(0,n,2)
            direction=rng.uniform(0,2*np.pi)
            length=rng.uniform(radius*.62,radius*.99)
            breadth=length*rng.uniform(.287,.536)
            value=rng.uniform(start,finish)
            age=rng.uniform(.07,.85)
            for k in range(5):
                rad=direction+np.array([1.19,-1.47,.60,-.72,0.])[k]+rng.uniform(-.26,.26)
                a,b=np.cos(rad),np.sin(rad)
                w=length*rng.uniform(.63,.968)
                spread=breadth*rng.uniform(.66,1.)
                cx,cy=np.rint(node+[a*w*.872,b*w*.872]).astype(int)
                u=(x*a+y*b)/w
                v=(-x*b+y*a)/spread
                bow=rng.uniform(-.45,.45)
                v+=bow*(1.-u*u)
                shape=1.-u*u
                edge=shape-np.abs(v)**1.44*(1.+.38*u)
                live=edge>0.
                i=((y[live]+cy).astype(int))%n
                j=((x[live]+cx).astype(int))%n
                q=u[live];s=v[live]
                # Each leaf covers its own cut edge, with a small darker
                # contact on the lower layer. Keep the rib raised in relief.
                dist=np.abs(s)
                mid=np.exp(-310.*s*s)
                veins=(q-.3*dist+.063*dist*dist)*4.68
                line=np.cos(veins*6.283185)
                vein=np.maximum(0.,line)**5
                dx=.328*q+.103*line+.076*vein+rng.uniform(-.234,.19)
                dy=.62*s+.239*np.tanh(14*s)+.081*line*np.sign(s)
                nx[i,j]=dx*a-dy*b
                ny[i,j]=dx*b+dy*a
                warmth=np.clip(age+.136*q+.162*mid+.052*vein+.054*k,0.,1.)
                scale=value*rng.uniform(.89,1.13)
                level=scale*(.894+.166*q+.126*s+.262*mid+.093*vein+.158*edge[live])
                tone[(i+3)%n,(j+2)%n]*=.60
                tone[i,j]=level
                freshness[i,j]=warmth
    droop=gaussian_filter(tone,1.72,mode='wrap')
    tone=1.05*tone+.16*(tone-droop)
    rgb=np.stack([.5+nx*.443,.5+ny*.443,tone,freshness],axis=-1)
    return np.rint(255*np.clip(rgb,0,1)).astype('u1').reshape(-1,4)


def scallop(crown,k,seed,droop=.23,amount=1.):
    """Small attached folds on an existing parallel of a crown.

    The middle of every tapered spray is raised. Tips vary in length and
    pitch. These are outward, radial leaves that silhouette from above and
    below, including reflection passes. Each root lies on the parent mesh.
    """
    rng=np.random.default_rng(seed+1138009)
    v,ix=crown
    grid=v.reshape(-1,k+1,13)
    active=grid[1:-1,:k]
    # Alternate between vertices and points on an actual edge.
    u=rng.uniform(.0,.76,(*active.shape[:2],1))
    parent=active*(1-u)+grid[1:-1,1:]*u
    count=len(parent)*k
    parent=parent.reshape(-1,13)
    axis=unit(parent[:,3:6])
    origin=parent[:,:3]
    # Outline and surface roughness come from related but different scales.
    spin=rng.uniform(-.82,.82,count)
    yaw=np.arctan2(axis[:,2],axis[:,0])+spin
    forward=np.stack([np.cos(yaw),np.zeros(count),np.sin(yaw)],axis=1)
    side=np.stack([-np.sin(yaw),np.zeros(count),np.cos(yaw)],axis=1)
    up=np.array([.0,1.,.0])
    length=rng.uniform(.075,.206,(count,1))*amount
    tilt=(axis[:,1:2]*.7+rng.uniform(-.56,.51,(count,1)))-droop
    # Fold the lower edge out from the shell to cast a short shadow.
    base=origin-axis*.031
    lift=(.38+tilt*.4)*length
    middle=origin+forward*.52*length+up*lift
    tip=origin+length*(forward+up*tilt)
    shoulder=side*length*rng.uniform(.334,.835,(count,1))
    crease=middle-up*.21*length
    p=np.stack([base,crease+shoulder,tip,crease-shoulder,middle],axis=1)
    out=np.zeros((count,5,13),'f')
    out[:,:,:3]=p
    normal=unit(up-forward*tilt+axis*.63)
    out[:,:,3:6]=unit(normal[:,None,:]+side[:,None,:]*np.array([0,.56,0,-.53,0])[None,:,None])
    shade=np.array([.68,.821,1.162,.946,1.05])[None,:,None]*rng.uniform(.76,1.12,(count,1,1))
    out[:,:,6:9]=parent[:,None,6:9]*shade
    out[:,:,9]=1.
    out[:,:,10:12]=[[.5,0],[0,.5],[.5,1],[1,.5],[.5,.48]]
    out[:,:,12]=12
    triangles=np.arange(count,dtype=np.uint32)[:,None]*5+np.array([0,1,4,1,2,4,2,3,4,3,0,4],dtype='u4')
    return join([(v,ix),(out.reshape(-1,13),triangles.ravel())])


def crown(width,height,k,seed,detail,droop=.27):
    """Overlapping leaf fans wrap a compact core. Root, apex and primary
    branches share the same seed across resolutions of each individual."""
    profile=[(-.453,.046),(-.348,.31),(-.21,.426),(.033,.473),(.217,.423),(.363,.277),(.471,.03)]
    if detail==1:profile=[profile[i] for i in (0,2,4,6)]
    v,ix=column(profile,k,0,phase=.37,ruffle=.275,seed=seed)
    v[:,6:9]*=np.clip(.823+v[:,1:2]*.51,.53,1.027)*np.array([.97,.981,.926])
    # Each side of the crown has a different outline. Distort before
    # generating folded tips so none detach as the core changes shape.
    x,y,z=v[:,:3].T
    y+=.057*np.sin(seed*.17+9.12*x+3.95*z)+.035*np.cos(10.84*z-3.*x)
    x+=.153*y
    body=scallop((v,ix),k,seed,droop=droop,amount=1.08 if detail==1 else .91)
    return transform(body,place([0,0,0],[width,height,width]))


def branchlets(points,directions,tone,rng):
    """Forked sprays, alternating paired leaves on either side of the shoot."""
    count=len(points)
    up=np.array([0.,1.,0.])
    axis=unit(directions)
    across=unit(np.cross(up,axis))
    n=11
    station=np.repeat(np.linspace(.13,.86,n//2),2).tolist()+[1.]
    side=np.array([-1.,1.]*(n//2)+[0.])[None,:,None]
    t=np.array(station)[None,:,None]
    stem=points[:,None,:]+directions[:,None,:]*t
    origin=stem+np.zeros((count,n,3))
    width=rng.uniform(.23,.49,(count,n,1))
    yaw=unit(axis[:,None,:]*(.414+.59*t)+across[:,None,:]*side*rng.uniform(.48,1.11,(count,n,1)))
    tilt=up*rng.uniform(-.533,.878,(count,n,1))
    tangent=unit(yaw+tilt)
    length=rng.uniform(.219,.57,(count,n,1))*(1.18-.264*t)
    next_=origin+length*tangent
    wing=unit(np.cross(tangent,up))*(width*length*.59)
    rib=.53*origin+.47*next_+up*(.147*length)
    corner=rib-up*(length*.093)
    p=np.stack([origin,corner+wing,next_,corner-wing,rib],axis=2)
    normal=unit(np.cross(unit(wing),tangent))
    v=np.zeros((count,n,5,13),'f')
    v[:,:,:,:3]=p
    v[:,:,:,3:6]=unit(normal[:,:,None,:]+unit(wing)[:,:,None,:]*np.array([0.,.51,0.,-.52,0.])[None,None,:,None])
    shade=rng.uniform(.68,1.19,(count,n,1))*(.775+.33*t)
    v[:,:,:,6:9]=tone[:,None,None,:]*shade[:,:,None,:]*np.array([.634,.876,1.147,.914,1.07])[None,None,:,None]
    v[:,:,:,9]=1.
    v[:,:,:,10:12]=[[.5,0],[1,.47],[.5,1],[0,.47],[.5,.47]]
    v[:,:,:,12]=12
    tri=(5*np.arange(count*n)[:,None]+np.array([0,1,4,1,2,4,2,3,4,3,0,4])).ravel().astype('u4')
    # The small rib connects every pair to the parent fork. It is narrower
    # than a leaf and continues behind the terminal point.
    spine=np.zeros((count,4,13),'f')
    spine[:,:,:3]=np.stack([points+across*.015,points-across*.015,
                             points+directions+across*.007,points+directions-across*.007],axis=1)
    spine[:,:,3:6]=unit(up+axis*.15)[:,None,:]
    spine[:,:,6:9]=[.499,.512,.212]
    spine[:,:,9]=1.
    spine[:,:,12]=12
    k=(4*np.arange(count)[:,None]+np.array([0,1,2,2,1,3])).ravel().astype('u4')
    return join([(v.reshape(-1,13),tri),(spine.reshape(-1,13),k)])


def bank_tree():
    """Overlook tree. Open forks between the deck and Kahūnā Falls."""
    from forest import UP,twig
    rng=np.random.default_rng(13739)
    trunk=twig(-.63*UP,14.94*UP,.442,.18,'5d4a35',9)
    detail=[trunk]
    far=[trunk]
    shoots=[]
    tips=[]
    tints=[]
    for j in range(19):
        phase=2.399*j
        d=np.array([np.cos(phase),0.,np.sin(phase)])
        tip=d*rng.uniform(1.4,4.66)*(1.-.54*(j/19)**3)+UP*(8.12+j*.399)
        base=UP*(tip[1]*rng.uniform(.42,.8))
        stem=twig(base,tip,.187,.18,'645138',5)
        detail.append(stem)
        far.append(stem)
        tone=np.array([1.07,.977,.806])*rng.uniform(.713,1.09)
        radius=rng.uniform(2.75,4.15)
        volume=transform(crown(radius,radius*.802,7,j+12481,1),place(tip,tint=tone))
        far.append(volume)
        # Leave the near foliage open at the tips for the smaller fall.
        size=.652 if j%2 else .875
        core=transform(crown(size*radius,.477*radius,8,j+12481,2),place(tip,tint=tone))
        detail.append(core)
        for k in range(7):
            phi=k*2.399+j
            limb=tip+unit(np.array([np.cos(phi),rng.uniform(-.47,.49),np.sin(phi)]))*radius*.397
            detail.append(twig(tip,limb,.079,.18,'735836',4))
            for m in range(8):
                u=rng.uniform(.49,1.)
                start=tip*(1-u)+limb*u
                axis=unit((limb-tip)*.56+rng.normal(size=3)*.61)
                length=rng.uniform(.51,1.26)
                shoots.append(start)
                tips.append(axis*length)
                tints.append(tone*rng.uniform(.72,1.24)*[1.,1.,.88])
    detail.append(branchlets(np.array(shoots),np.array(tips),np.array(tints),rng))
    return [(join(detail),0,63),(join(far),63,542)]

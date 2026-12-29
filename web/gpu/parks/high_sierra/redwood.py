"""Crescent Meadow Road. Sweep the 3DEP sections and cut the opening.

The visible top and changing radius are sampled along the trunk. Keep the
two sawn faces, the ceiling and the underside separate so the grain can run
along the fibres outside and across the rings inside. Model the upslope
root plate on the north side. The hole follows the grade of the pavement.
"""
import numpy as np
from country import smooth,unit,LOG,ARCH,xy
from geometry import grid,place,join,column,lump,transform,sticks,rgb

WOOD=51
CUT=52
HALF=LOG['width']*.5
CLEAR=LOG['clearance']

def bore(a,u):
    # The last 42 cm round into the edge of the jamb. Preserve the
    # published centre opening across both directions of travel.
    return CLEAR-.395*(1-np.sqrt(np.maximum(0.,1.-np.maximum(0.,(np.abs(a)-HALF+.42)/.42)**2)))

def global_frame(road,along,across):
    a,b=np.broadcast_arrays(along,across)
    centre=xy('seq',LOG['origin'])
    left=np.array(LOG['axis'])*[1.,-1.]
    travel=left[::-1]*[-1.,1.]
    world=centre+a[...,None]*left+b[...,None]*travel
    # At the cut account for the slight skew to the trunk. Match the
    # 5.18 m opening perpendicular to the lane, even on the uphill side.
    patch=road.pos(ARCH+b,-a)
    blend=smooth(HALF+4.,HALF,np.abs(a))
    return world+(patch[...,[0,2]]-world)*blend[...,None],patch[...,1]

def sections(a):
    axis,u,h,r,_=np.array(LOG['sections']).T
    return (np.interp(a,axis,col) for col in (u,h,r))

def slice_angle(road,a,side):
    x,y,r=sections(a)
    y+=LOG['roadElevation']-road.area.origin[2]
    theta=np.zeros_like(a)
    for _ in range(7):
        b=x+side*r*np.sin(theta)
        _,level=global_frame(road,a,b)
        theta=np.arccos(np.clip(1.-(y-level-bore(a,b))/r,-1,1))
    return side*theta

def shell(road,a,t):
    a,t=np.broadcast_arrays(a,t)
    x,y,r=sections(a)
    # Real fibres run along the stem. Keep the same low grooves from
    # end to end. Leave the cut edges exact to prevent pinholes.
    raw=.036*np.sin(t*12+.53*a)+.021*np.sin(t*19.+.106*a)+.014*np.sin(37*t-1.27*a)
    bark=smooth(HALF,HALF+1.,np.abs(a))*raw
    b=x+(r+bark)*np.sin(t)
    q,_=global_frame(road,a,b)
    h=y-r+(r+bark)*np.cos(t)+LOG['roadElevation']-road.area.origin[2]
    return np.stack([q[...,0],h,q[...,1]],axis=-1)

def exterior(road,a,angles):
    a,t=np.broadcast_arrays(a,angles)
    v=shell(road,a,t)
    grad=np.clip(.5+.63*np.cos(t),0,1)
    bright=np.array([.68,.602,.511])
    dark=np.array([.269,.146,.072])
    track=.937+.074*np.cos(t*37+np.sin(.5*a))+.032*np.sin(t*98+.172*a)
    rgb=(dark+grad[...,None]*(bright-dark))*track[...,None]
    return grid(v,rgb,WOOD,np.stack([a,t],axis=-1))

def install(g,p):
    if p.area.zone!='seq':return
    r=p.area.by['giants']
    mid=r.pos(ARCH)
    pieces=[]
    for l,u,step in [(-21.,-HALF,.393),(-HALF,HALF,.089),(HALF,8.,.17)]:
        a=np.linspace(l,u,1+round((u-l)/step))[:,None]
        # Use the same subdivision on the shared ring at each side.
        c=np.clip(a,-HALF,HALF)
        low=slice_angle(r,c,-1)
        high=slice_angle(r,c,1)
        t=np.linspace(0,1,39)
        arc=low+(high-low)*t
        pieces.append(exterior(r,a,arc))
        if l==-HALF:
            x=shell(r,a,low);y=shell(r,a,high)
            v=x+(y-x)*t[:,None]
            uv=np.stack(np.broadcast_arrays(a,t*2.65),axis=-1)
            light=.72+.29*(t-.5)**2
            pieces.append(grid(v[:,::-1],rgb('513020')*light[None,:,None],CUT,uv[:,::-1]))
            continue
        lower=high+(2*np.pi+low-high)*np.linspace(0.,1.,76)
        pieces.append(exterior(r,a,lower))
        # Close both cut ends, including the root flare. Reuse the exact
        # two perimeter rings so the near camera cannot see into the log.
        end=l if l<0 else u
        i=0 if l<0 else -1
        t=np.r_[arc[i],lower[i,1:]]
        edge=shell(r,end,t)
        centre=np.mean(edge[:-1],axis=0)
        v=np.vstack((centre,edge))
        normal=unit(np.mean(shell(r,end,t)-shell(r,end-np.sign(end)*.15,t),axis=0))
        normal[1]=0.
        normal=unit(normal)
        tri=np.arange(1,len(v)-1)
        ix=np.c_[0*tri,tri,tri+1].astype('u4')
        if np.dot(np.cross(v[1]-centre,v[2]-centre),normal)<0:ix=ix[:,::-1]
        table=np.tile([*normal,*rgb('77442d' if l<0 else '533629'),1,0,0,CUT],(len(v),1))
        table[:,7:9]=np.c_[(v-centre)@np.array([normal[2],0,-normal[0]]),v[:,1]-centre[1]]
        pieces.append((np.c_[v,table].astype('f'),ix.ravel()))
        direction=1 if l>0 else -1
        station=HALF*direction
        # Triangulate the sawn side as a fan against the straight chord.
        # Using one arc subdivision for both avoids a slit at the lip.
        angles=lower[0 if direction==1 else -1]
        edge=shell(r,station,angles)
        centre=(np.mean(edge,axis=0)+.5*(edge[0]+edge[-1]))*.5
        profile=np.vstack((edge,edge[0]))
        if direction<0:profile=profile[::-1]
        v=np.vstack((centre,profile))
        i=np.arange(1,len(v)-1)
        ix=np.c_[0*i,i,i+1].astype('u4')
        inward=np.r_[r.right[np.argmin(abs(r.axis-ARCH))]*direction]
        normal=np.array([inward[0],0,inward[1]])
        if np.dot(np.cross(v[1]-centre,v[2]-centre),normal)<0:ix=ix[:,::-1]
        u=(v-centre)@np.array([normal[2],0,-normal[0]])
        uv=np.c_[u,v[:,1]-centre[1]]
        table=np.tile([*normal,*rgb('845637'),1,0,0,CUT],(len(v),1))
        table[:,7:9]=uv
        pieces.append((np.c_[v,table].astype('f'),ix.ravel()))
    g.static(join(pieces),end=2050)
    # Rim cylinders constrain both horizontal approaches. The corresponding
    # overhead limit is computed from this same lane station at runtime.
    for direction in (-1.,1.):
        b=np.linspace(-1.47,1.43,12)
        v=r.pos(ARCH+b,direction*(HALF+.159))
        g.solid(v,.176,2.72,-.32)
        a=np.arange(HALF+.42,7.86 if direction>0 else 18.91,.38)*direction
        c,h,rad=sections(a)
        q,z=global_frame(r,a,c)
        q=np.c_[q[:,0],h+mid[1],q[:,1]]
        # At the sawn face the bore wall already has a line of contacts.
        # Trim only the rings intersecting that wall, preserving a flat cut.
        radii=np.minimum(.78*rad,np.abs(a)-HALF)
        g.solid(q,radii,0.,-2.*rad)
    # Broad roots follow the upslope end of the bole.
    rng=np.random.default_rng(2548)
    strands=[]
    for k in range(23):
        angle=2*np.pi*k/23.
        far=rng.uniform(2.4,4.64)
        along=np.linspace(6.4,10.1+rng.uniform(-.85,1.96),6)
        thickness=np.linspace(.63,.135,6)*rng.uniform(.65,1.37)
        base=np.linspace(.95,far,6)
        b=-.86+base*np.cos(angle)+rng.uniform(-.25,.25,len(along))
        q,_=global_frame(r,along,b)
        y=mid[1]+2.12+base*np.sin(angle)+.3*np.sin(base*2.53+k)
        loc=np.stack((q[:,0],y,q[:,1]),axis=1)
        for j in range(5):
            shape=column([(-.58,thickness[j]),(.06,thickness[j]*.98),(.59,thickness[j+1])],
                         7,1,'ffffff',ruffle=.12,seed=k*17+j)
            strands.append(transform(shape,sticks(loc[j],loc[j+1],1.,1.,'765036')))
    # The measured upper surface rises as the root end leaves the cut.
    # The broken lower fibres and soil that support it are under the crown
    # in the aerial. Keep them outside the perpendicular clearance envelope.
    a=np.array([2.96,3.25,3.72,4.34,5.26,6.09,6.68,7.45,8.26,8.92])
    c,h,rad=sections(a)
    q,_=global_frame(r,a,c)
    y=p.field(*q.T)
    top=np.c_[q[:,0],h+mid[1]-rad*.93,q[:,1]]
    base=np.c_[q[:,0],y-.18,q[:,1]]
    v=base+[0,-.5,0]
    for j in range(len(v)):
        scale=min(.85+j*.116,a[j]-HALF-.021)
        root=column([(-.61,.81),(-.39,.82),(-.12,.73),(.22,.89),(.57,1.)],
                    13,1,'ffffff',ruffle=.129,seed=j+27)
        strands.append(transform(root,sticks(v[j],top[j],scale*.95,scale*1.21,'603c26')))
    g.solid(base,np.minimum(.86*rad,a-HALF),np.maximum(.22,top[:,1]-y),-.474)
    for j in range(28):
        start=rng.uniform(3.4,8.4)
        b=rng.uniform(-1.14,.51)
        end=max(HALF+.421,start+rng.uniform(-.69,2.65))
        top=shell(r,start,4.55+rng.uniform(-.81,-.04))
        q,_=global_frame(r,end,b-rng.uniform(1.74,2.92))
        toe=np.array([q[0],p.field(q[0],q[1])-.09,q[1]])
        middle=(top+toe)*.5+np.array([.06*rng.normal(),rng.uniform(-.39,.27),.1*rng.normal()])
        for i,(a,b) in enumerate([(top,middle),(middle,toe)]):
            shape=column([(-.66,.264),(-.19,.267),(.69,.15)],7,1,'ffffff',ruffle=.135,seed=100+j)
            rad=.94-.28*i
            strands.append(transform(shape,sticks(a,b,rad,rad,'795238' if j%3 else '62422a')))
    g.static(join(strands),end=487)
    for i,(pos,angle) in enumerate([(-9.4,.65),(-4.68,-.17),(3.97,-.89),(6.36,-.45)]):
        q=shell(r,np.array([pos,pos+.19]),np.array([angle,angle+.006]))
        base=q.mean(0)-[0,.15,0]
        tip=q[0]+[.167,rng.uniform(.24,.6),-.086]
        g.beam(base,tip,.19,'6b4b36',kind=1,end=271)
    # Reserve the wood on both sides from random planting.
    a=np.linspace(-21,11,100)
    c,h,rad=sections(a)
    path,_=global_frame(r,a,c)
    p.log=(path,rad)

"""Scenery along the Washington lakes and road cuts.

Use the two docks in dia-arm, the campground loops in the fitted source
lines and the edge of each graded shoulder. Aerials establish groups, not
individual occupied spaces. Tents, boats, rail spans and picnic furniture
are visual interpretation. They never redefine a public path or guide.
"""
import numpy as np
from scipy.ndimage import maximum_filter1d
from buildings import House,TRIM,WOOD,PALE,BLACK,SLATE,SASH,TIN
from pacific import BODIES,SEA

BARK='674634'
RUST='c4582a'
SKY='418095'
LAKE='2f685a'
BEAM='a37a54'

def picnic(f,x,z):
    for side in (-1,1):
        f.box([x,.45,z+.764*side],[2.34,.074,.261],BEAM,end=200)
        f.box([x,.771,z+.256*side],[2.41,.08,.235],BEAM,end=203)
        for u in (-1,1):
            f.rail([x+.81*u,-.34,z+.771*side],[x+.81*u,.72,z+.169*side],.094,BARK,.087,end=203)
    for u in (-1,1):
        f.box([x+.81*u,.368,z],[.089,.123,1.727],WOOD,end=204)
    f.box([x,.771,z],[2.41,.08,.237],WOOD,end=202)
    f.box([x,.636,z],[1.84,.163,.153],BARK,end=196)
    f.g.solid(f.loc([[x-.53,0,z],[x+.53,0,z]]),.66,.809)


def canvas(f,color,trim):
    # Separate canvas, mosquito door, rain fly and arched poles.
    u=np.linspace(-1.5,1.5,13)
    z=np.linspace(-1.38,1.38,11)
    xx,zz=np.meshgrid(u,z)
    y=1.52-.329*xx**2-.225*zz**2-.082*xx**2*zz**2
    f.patch(np.stack([xx,y,zz],-1),color,end=289)
    for side in (-1.,1.):
        rim=y[:,0]
        f.patch(np.stack([np.c_[u,y[0],u*0+1.38*side],
                          np.c_[u,u*0-.14,u*0+1.40*side]]),trim,end=285)
        f.patch(np.stack([np.c_[rim*0+1.5*side,rim,z],
                          np.c_[rim*0+1.521*side,z*0-.13,z]]),color,end=289)
        f.rail([-1.49,.267,1.4*side],[1.49,.267,1.4*side],.077,trim)
        f.rail([1.45*side,.218,-1.27],[1.56*side,-.13,-1.488],.036,TRIM,end=67)
    f.box([0,-.376,0],[3.076,.837,2.862],'495454',end=281)
    v=np.linspace(0,np.pi,11)
    door=np.c_[.68*np.cos(v),.93*np.sin(v)+.081,v*0+1.41]
    f.patch(np.stack([door,door*[1,0,1]+[0,.047,0]]),SASH,end=239)
    f.rail(door[:-1],door[1:],.043,PALE,end=128)
    a=np.linspace(-1.53,1.53,19)
    for side in (-1.,1.):
        z=a*side*.927
        hoop=np.c_[a,1.55-.329*a**2-.225*z**2-.082*a**2*z**2,z]
        f.rail(hoop[:-1],hoop[1:],.043,trim,end=144)
    f.g.solid(f.loc([0,0,0]),1.52,1.55)


def camps(g,p,names):
    # Select small, firm pads off the lanes, without cutting paths into
    # steep hillsides. Provide clear pull-offs and ground the tent skirt.
    rng=np.random.default_rng(2357)
    markers=list(g.pads)
    installed=[]
    for name in names:
        r=p.area.by[name]
        length=r.axis[-1]
        for start in np.arange(12.,length-7.,44.):
            s=np.linspace(start,min(start+32.,length-4.),14)
            off=(r.half+6.41)*rng.choice([-1,1])
            q=r.pos(s,off)[:,[0,2]]
            diff=np.stack([p.field(*(q+[x,z]).T) for x in [-3.,0,3.] for z in [-3.,0,3.]])
            good=(np.ptp(diff,axis=0)<.892)&(p.area.gap(q)>5.15)
            good&=diff.min(axis=0)>(-271. if p.area.zone=='dia' else 3.18)
            if markers:
                pts=np.array(markers)
                good&=(np.linalg.norm(q[:,None]-pts[None,:,:2],axis=-1)>pts[:,2]+5.12).all(axis=1)
            if not good.any():continue
            i=int(np.argmin(np.where(good,np.ptp(diff,axis=0),np.inf)))
            x,z=q[i]
            angle=np.degrees(r.bearing(s[i]))+float(rng.uniform(-8,8))
            origin=House(g,p,x,z,angle)
            # Place individually, so a slope never buries a tabletop.
            a,b=origin.loc([2.12,0,0])[[0,2]],origin.loc([-2.17,0,0])[[0,2]]
            if np.min(p.area.gap(np.stack([a,b])))<2.52:continue
            h,t=House(g,p,*a,angle),House(g,p,*b,angle)
            if h.at[1]<t.at[1]-.69:continue
            markers.append((x,z,7.))
            g.pads.append((x,z,6.63))
            installed.append((name,int(s[i]),*np.round(q[i],1).tolist()))
            picnic(h,0.,0.)
            if name!='picnic':
                tilt=np.sign(off)
                camp=House(g,p,*b,angle-tilt*90)
                fabric=[(RUST,'8c3925'),(LAKE,TRIM),('d3952f',BARK),(SKY,'225163'),('e37b36','6f4732')]
                canvas(camp,*fabric[len(installed)%len(fabric)])
            # Bear-resistant storage box and low gravel ring.
            middle=House(g,p,x,z,angle)
            middle.box([0,.486,-1.42],[.936,.99,.777],BARK,end=232)
            middle.box([0,.93,-1.42],[.953,.177,.802],SLATE,end=198)
            middle.box([0,.71,-1.018],[.212,.064,.056],TRIM,end=91)
            middle.g.solid(middle.loc([0,0,-1.42]),.58,1.02)
    print('camp groups',len(installed),flush=True)


def skiff(f,x,z,tint):
    t=np.linspace(-1.,1.,25)
    w=.429*np.sqrt(np.maximum(.001,1-t*t))*(1-.642*t*t)
    h=.294+.27*t**6
    c=x+2.61*t
    for s in (-1.,1.):
        lip=np.c_[c,h,z+s*w]
        f.patch(np.stack([lip,np.c_[c,h*.28,z+s*w*.70],np.c_[c,h*0-.061,t*0+z]]),tint,end=556)
        f.rail(lip[:-1],lip[1:],.03,BLACK,end=187)
    f.patch(np.stack([np.c_[c,h-.07,z+w],np.c_[c,h-.07,z-w]]),'71523a',end=462)
    for place in (-1.,.67):
        f.box([x+place,.317,z],[.178,.059,.76],TRIM,end=257)


def moorage(g,p):
    # Two narrow floating docks below the Colonial Creek campground.
    # They meet the shore beside, not across, the boat ramp.
    lake=BODIES['dia'][0][0]-p.area.origin[2]
    for i,(x,z,angle,span) in enumerate([(1158.,1743.,-25.,23.4),(1257.,1813.,24.,15.9)]):
        f=House(g,p,x,z,angle,lake)
        width=2.79 if not i else 2.09
        f.box([0,.136,0],[span,.46,width],'544138',5)
        f.box([0,.433,0],[span+.15,.159,width+.145],BEAM)
        for at in np.arange(-span*.5+.21,span*.5,.372):
            f.box([at,.511,0],[.018,.021,width],BARK,end=93)
        for side in (-1,1):
            for at in np.linspace(-span*.5+.28,span*.5-.28,5):
                f.round([at,0,(width*.5+.05)*side],[(-3.74,.112),(.977,.114),(1.073,.043)],SLATE,10,end=403)
            f.box([0,.28,width*.5*side],[span,.154,.164],TIN)
        if i==0:
            for j,(at,side,col) in enumerate([(-2.,1,RUST),(6.,1,'e9ac36'),(5.,-1,SKY)]):
                skiff(f,at,side*(width*.5+.692),col)
                f.rail([at-2.54,.48,side*(width*.5+.692)],[at-2.,.504,width*.5*side],.025,BLACK,end=89)
            joiner=f.loc([-span*.5,0,0])
            foot=np.array([1139.,-271.16,1749.8])
            g.beam(foot,joiner+[0,.458,0],1.82,WOOD,.266,5)
            for side in (-1,1):
                g.beam(foot+[.429*side,.197,.863*side],joiner+[.429*side,.602,.863*side],.14,PALE,.131)
        g.pads.append((x,z,span*.54))


def shoulders(g,p,name):
    # Use the shoulder, not an offset of the national centreline. Keep
    # crossings, turnoffs and the decks themselves free of new objects.
    r=p.area.by[name]
    step=2.84
    s=np.arange(9.,r.axis[-1]-7.,step)
    active=0
    for sign in (-1.,1.):
        x=(r.half+.735)*sign
        pin=r.pos(s,x)
        edge=r.pos(s,x+sign*4.25)
        far=r.pos(s,x+sign*8.73)
        h=p.field(pin[:,0],pin[:,2])
        drop=pin[:,1]-p.field(edge[:,0],edge[:,2])
        low=pin[:,1]-p.field(far[:,0],far[:,2])
        high=(drop>2.14)|(low>4.75)
        wet=(pin[:,1]<(-262 if name=='cascade' else 6.8))&(low>1.84)
        if name=='strait':
            for a,b,_ in r.spans:
                high|=(s>=a-62.)&(s<b+52.)
        high=maximum_filter1d(high|wet,size=7)
        high&=(pin[:,1]-h>-.38)&(pin[:,1]-h<2.1)
        high&=p.area.gap(pin[:,[0,2]])>.571
        for a,b,_ in r.spans:high&=(s<a-1.)|(s>b+1.)
        # Leave a visible opening across any trail or side road.
        gap=p.area.gap(r.pos(s,x+sign*1.87)[:,[0,2]])<2.
        high&=~maximum_filter1d(gap,size=4)
        for l,u in np.flatnonzero(np.diff(np.r_[0,high,0])).reshape(-1,2):
            if u-l<6:continue
            t=s[l:u]
            taper=np.ones(len(t))
            taper[[0,-1]]=.14
            taper[[1,-2]]=.68
            post=r.pos(t,x+sign*.128)
            cap=post+np.c_[t*0,.77*taper,t*0]
            toe=post.copy()
            toe[:,1]=np.minimum(toe[:,1]-.448,h[l:u]-.373)
            g.beam(toe,cap,.179,'835f41',.158,end=519)
            g.beam(cap,cap+[0,.036,0],.179,'d1b889',.158,end=131)
            for lift,w,d,c in [(.648,.142,.241,'949388'),(.791,.18,.069,'c0bfac'),(.518,.165,.063,'777365')]:
                q=r.pos(t,x-sign*.028,taper*lift)
                delta=.01*(q[1:]-q[:-1])
                g.beam(q[:-1]-delta,q[1:]+delta,w,c,d,end=562)
            n=np.arange(1,len(t)-1,4)
            mark=r.pos(t[n],x-sign*.141,taper[n]*.704)
            yaw=np.arctan2(r.forward[:,0],-r.forward[:,1])
            g.box(mark,[.078,.108,.181],'f9dfa6',np.interp(t[n],r.axis,np.unwrap(yaw)),9,end=178)
            contact=r.pos(np.linspace(t[0],t[-1],4*len(t)),x,.0)
            clear=p.area.gap(contact[:,[0,2]])>.49
            g.solid(contact[clear],.365,.807,base=-.764)
            active+=len(t)
    print(name,'shoulder posts',active,flush=True)


def rim(g,p):
    # Low two-bar fence and the granite edging visible in evd4.
    # Open the foreground towards the lake at the walking arrival.
    r=p.area.by['shelf']
    for side in [-1,1]:
        x=(r.half+.424)*side
        t=np.linspace(9.,r.axis[-1]-.26,15)
        if side==1:t=t[4:-2]
        q=r.pos(t,x)
        cap=q+[0,.904,0]
        g.beam(q-[0,1.8,0],cap,.097,'553e32',.098,end=334)
        for h in [.396,.878]:
            g.beam(q[:-1]+[0,h,0],q[1:]+[0,h,0],.093,'624636',.101,end=335)
        g.solid(q,.304,.936)
    from geometry import place
    for j,t in enumerate([5.,9.,18.2,24.,26.3,30.]):
        for sign in (-1.,1.):
            if j>1 and sign<0:continue
            x=(2.62+.79*np.cos(t))*sign
            q=r.pos(t,x)
            amt=.71+.31*np.sin(t*8)
            g.group('rock',place(q,[1.274,amt,1.439],t,'c3b9a3'))
            g.solid(q,.602,amt*.63)
    picnic(House(g,p,985,-459,22),0,0)


def install(g,p):
    if p.area.zone=='dia':
        camps(g,p,('camp','bay','lakeside','upper','middle'))
        moorage(g,p)
        shoulders(g,p,"cascade")
        rim(g,p)
    if p.area.zone=='pas':
        camps(g,p,('cranberry','picnic'))
        shoulders(g,p,'strait')

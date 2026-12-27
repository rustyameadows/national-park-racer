"""Plant silhouettes for the wet slopes, coastal gardens and Kīlauea.

All resolutions of a plant share its skeleton. The fronds are folded meshes
with ribs and tips, so they silhouette from the ground and from a drone.
"""
import numpy as np
from geometry import column, grid, join, lump, place, rgb, transform
from forest import PI, UP, roundel, spray, twig, tussock
from survey import unit
from broadleaf import crown, branchlets


def bearing(angle):
    return np.array([np.cos(angle),0.,np.sin(angle)])


def frond(center,theta,length,lift,bow,width,count,col,split=.0):
    """Curved rachis with two planes of descending pinnae."""
    axis=bearing(theta)
    transverse=np.cross(UP,axis)
    t=np.linspace(0,1,count+1)
    rank=np.arange(len(t))
    fan=np.sin(t*PI)**.64
    gap=split*(rank%2==1)
    fold=width*fan*(1-gap)+.0021
    # The small forward shift at each notch catches the sun along
    # the individual leaflets. Keep the blade connected down its spine.
    stem=center+length*(axis*t[:,None]+UP*(lift*t+4*bow*t*(1-t))[:,None])
    shift=length*.036*fan+fold*.47
    q=stem+shift[:,None]*axis
    right=q+fold[:,None]*(transverse-UP*.43)
    left=q-fold[:,None]*(transverse+UP*.54)
    p=np.stack((left,stem,right),axis=1)
    # Upturned outer planes suggest the translucent part of the blade.
    normal=unit(UP-axis*(lift+4*bow*(1-2*t))[:,None])
    norm=unit(normal[:,None,:]+np.array([-.44,0,.44])[None,:,None]*transverse)
    shade=(.64+.33*np.sin(t*1.87)-.048*gap)
    colors=rgb(col)*shade[:,None,None]*np.array([.92,1.22,.81])[None,:,None]
    return grid(p,colors,12,normals=norm)


def feathered(center,angle,length,rise,curve,width,color,count,rng):
    """Individual tapered leaflets on both sides of one flexible stem.

    A continuous narrow blade remains along the rib. The canopy breaks up
    against the bright bay without any noise, masks or animated geometry.
    """
    axis=bearing(angle)
    across=np.cross(UP,axis)
    def at(t):
        bend=rise*t+4.*curve*t*(1.-t)
        return center+length*(axis*t[:,None]+UP*bend[:,None])
    pieces=[frond(center,angle,length,rise,curve,width*.185,count,color,.11)]
    for sign in (-1,1):
        t=np.linspace(.13,.966,count)+rng.uniform(-.23,.23,count)/count
        base=at(t)
        slope=unit(axis+UP*(rise+4*curve*(1-2*t))[:,None])
        half=length*(.66/count)
        reach=width*np.sin(t*PI)**.612*rng.uniform(.77,1.21,count)
        fall=.56+rng.uniform(-.24,.31,count)
        stem=at(t+.033)
        tip=stem+reach[:,None]*(sign*across-UP*fall[:,None]+axis*.46)
        mid=(base+tip)*.5+UP*.125*reach[:,None]
        points=np.stack((base-half*slope,base+half*slope,mid-.745*half*slope,
                         mid+.745*half*slope,tip),axis=1)
        surface=unit(UP+sign*across*fall[:,None]-axis*(rise+4*curve*(1-2*t))[:,None])
        vert=np.zeros((count,5,13),'f')
        vert[:,:,:3]=points
        vert[:,:,3:6]=surface[:,None,:]
        shade=rng.uniform(.72,1.14,count)*(.74+.26*t)
        vert[:,:,6:9]=rgb(color)*shade[:,None,None]*np.array([.895,1.11,.813])
        vert[:,0:2,6:9]*=.72
        vert[:,4,6:9]*=1.13
        vert[:,:,9]=1.
        vert[:,:,12]=12
        triangles=np.arange(count)[:,None]*5+[0,1,2,2,1,3,2,3,4]
        pieces.append((vert.reshape(-1,13),triangles.ravel().astype('<u4')))
    return join(pieces)


def rosette(form):
    palm=form=='coconut'
    fern=form=='fern'
    broad=form=='ti'
    seed={'coconut':138,'fern':239,'ti':35,'ginger':244}[form]
    rng=np.random.default_rng(seed)
    near=[];middle=[];far=[]
    if fern or palm:
        detail=np.random.default_rng(3137)
        height=10.7 if palm else 3.45
        rings=20 if palm else 8
        t=np.linspace(-.13,1,rings+1)
        x=height*(.59*t-.38*t*t) if palm else .31*t
        z=.39*t*t if palm else -.125*t
        width=(.262 if palm else .31)*(.87+.51*abs(1-t)**2)
        stem=np.c_[x,height*t,z]
        tip=stem[-1]
        for count,side,parts in [(1,7,near),(4,6,middle),(rings//2,5,far)]:
            for i in range(0,rings,count):
                end=min(i+count,rings)
                piece=twig(stem[i],stem[end],width[i]*1.08,.82,'988371' if palm else '56402e',side)
                if count==1:
                    v=piece[0]
                    v[:side+1,6:9]*=.46
                parts.append(piece)
        if palm:
            for j in range(7):
                p=tip-.35*UP+.27*bearing(1.32*j)
                near.append(transform(lump(5,1,j),place(p,[.275,.369,.273],tint='8b632d')))
        else:
            for j in range(14):
                near.append(frond(tip-UP*.04,2.4*j,rng.uniform(.44,.91),-1.93,.39,.137,10,'98783d',.59))
    else:tip=-UP*.09
    count=17 if palm else 16 if fern else 13
    for j in range(count):
        phase=j*2.3999+rng.normal(0,.13)
        layer=(j+.5)/count
        length=(4.81 if palm else 2.26 if fern else 1.17)*rng.uniform(.88,1.12)
        if broad or form=='ginger':
            length*=1.-.72*layer**2
            lift=.26+layer*layer*2.13
            bow=.148
            width=.192 if broad else .126
            cut=.04
            center=tip+UP*(layer*.52)
        else:
            length*=1-.64*layer**3
            lift=-.57+layer*1.11+1.11*layer**5
            bow=.279-.091*layer
            width=.63 if palm else .289
            cut=.805 if palm else .777
            center=tip+UP*(layer*.183)
        col=np.array([1.,1.,.91])*rng.uniform(.84,1.08)*(.83+.26*layer)
        if palm:
            near.append(feathered(center,phase,length,lift,bow,width,col,26,detail))
            middle.append(feathered(center,phase,length,lift,bow,width,col,12,detail))
            far.append(frond(center,phase,length,lift,bow,width,8,col,.635))
        else:
            near.append(frond(center,phase,length,lift,bow,width,32 if fern else 10,col,cut))
            middle.append(frond(center,phase,length,lift,bow,width*.97,10 if fern else 4,col,cut*.55))
            if j%3!=1:far.append(frond(center,phase,length,lift,bow,width*1.21,3,col,.0))
    if form=='ginger':
        for k in range(3):
            at=tip+UP*(1.43+k*.26)+bearing(2.39*k)*.28
            near.append(twig(tip,at,.038,.45,'5c7535',4))
            for i in range(6):
                offset=.036*bearing(2.39*i)+.057*i*UP
                col=rgb('ec392a') if i<4 else rgb('ff7141')
                near.append(transform(lump(4,29,30+i),place(at+offset,[.135,.16,.143],i,col)))
            middle.append(transform(lump(4,29,394),place(at+.12*UP,[.146,.36,.148],k,'ed4437')))
    if palm:return [(join(near),0,131),(join(middle),131,335),(join(far),335,1360)]
    if fern:return [(join(near),0,34),(join(middle),34,101),(join(far),101,212)]
    return [(join(near),0,43),(join(middle),43,102)]


def shoot_tip(a,b,width,bark):
    """Three-sided distant stem. The tip ends inside the actual crown."""
    from geometry import sticks
    mesh=column([(-.5,.5),(.5,.16)],3,1,bark)
    return transform(mesh,sticks(a,b,width,width,'ffffff'))


def tree(form,seed):
    """Low spreading figs, layered gorge forest and wind-shaped ʻōhiʻa."""
    rng=np.random.default_rng(seed)
    fig=form=='banyan'
    bloom=form=='lehua'
    height,width,girth,nodes={'banyan':(13.4,10.8,1.36,16),
                              'rain':(15.7,5.56,.67,11),
                              'lehua':(8.9,4.15,.472,8)}[form]
    bark='796249' if fig else '655343' if bloom else '66533a'
    near=[];mid=[];far=[]
    forest=form=="rain"
    base=-UP*1.2
    trunk=[base,UP*height*.23,UP*height*.41+width*bearing(.52+seed)*.077,UP*height*.71]
    for i,(a,b) in enumerate(zip(trunk,trunk[1:])):
        stem=twig(a,b,girth*(1.31-.332*i),.68,bark,9)
        near.append(stem);mid.append(stem)
    far.append(twig(base,UP*height*.75,girth,.54,bark,5))
    # Flared feet and buttresses.
    for i in range(7):
        a=i*2.399
        w=girth*rng.uniform(.42,.79)
        collar=bearing(a)*girth
        left=collar*[1.34,1.,1.43]-UP*rng.uniform(.28,.92)
        branch=twig(left,girth*UP*1.83+collar*.23,w,.44,bark,6)
        near.append(branch)
        if fig:mid.append(branch)
    crowns=[]
    for j in range(nodes):
        phase=j*2.399+seed
        d=bearing(phase)
        level=j/nodes
        radius=(.57 if not fig else .793)*(1-.87*level**3)*width*rng.uniform(.67,1.14)
        end=d*radius+UP*height*((.61 if fig else .48)+(.29 if fig else .45)*level+rng.uniform(-.04,.04))
        fork=trunk[1 if j<nodes*.52 else 2]
        bend=fork+(end-fork)*rng.uniform(.38,.57)+d*girth*.74
        if bloom:bend+=bearing(phase+.99)*.43
        size=girth*(.62-.33*level)
        stem=twig(fork,bend,size,.62,bark)
        shoot=twig(bend,end,.66*size,.31,bark)
        near.extend([stem,shoot])
        if forest:mid.append(twig(fork,end,size,.37,bark,4))
        else:mid.extend([stem,shoot])
        if fig and j<10:
            # Hanging aerial roots and a few trunks that have reached soil.
            for i in range(4):
                q=1-rng.uniform(.18,.94)
                a=bend*q+end*(1-q)+bearing(i*2.39)*.21
                # Aerial roots at the perimeter stop over the cartway.
                # Only the close inner branches trail right into the soil.
                inner=i==0 and np.linalg.norm(a[[0,2]])<3.25
                b=a-UP*(a[1]+.82 if inner else max(.22,min(a[1]-4.23,rng.uniform(.42,.74)*a[1])))
                root=twig(a,b,.138 if i==0 else .038,.49,bark,5)
                near.append(root)
                if i==0:mid.append(root)
        if not fig and j%2==0:
            shoot=twig(bend-UP*.046,end+d*.41+UP*.33,.44*size,.17,bark,5)
            near.append(shoot)
        w=rng.uniform(.69,1.17)*width*(.71 if fig else 1.04)
        h=w*(.60 if fig else .74 if bloom else .83)
        crowns.append((end,w,h))
    for j,(p,w,h) in enumerate(crowns):
        key=seed*381+j
        value=(.74+.26*j/nodes)*rng.uniform(.91,1.11)
        color=np.array([value,value,value*.927])
        near.append(transform(crown(w,h,10,key,2),place(p,tint=color)))
        mid.append(transform(crown(w,h,6 if forest else 8,key,1),place(p,tint=color)))
        # A broken silhouette at both the crown edge and the canopy gap.
        phi=rng.uniform(0,2*PI,22 if fig else 15)
        up=rng.uniform(-.96,.87,len(phi))
        span=np.sqrt(1.-up*up)
        a=p+np.c_[np.cos(phi)*span,up,np.sin(phi)*span]*np.array([w,h,w])*.475
        # Keep the outer accents fastened to a shoot. Broad sprays placed
        # directly on an ellipsoid can hang over a valley in a rough crown.
        start=p+(a-p)*.47
        near.append(branchlets(start,(a-start)*1.18,np.broadcast_to(color,a.shape),rng))
        for i in range(7):
            mid.append(shoot_tip(start[i],a[i],.023*w,bark))
        for i in range(3):
            near.append(transform(lump(5,0,key+i,.31),place(a[i],np.array([w,h,w])*.27,phi[i],color)))
        # Keep some of the irregular outer limbs across both LOD seams.
        # A single regular polygon per distant crown is too conspicuous
        # against the water or the open sky.
        for i in range(3,7):
            sz=np.array([w,h,w])*rng.uniform(.275,.426)
            clump=transform(lump(5,0,key+i,.23),place(a[i],sz,phi[i],color*rng.uniform(.72,1.19)))
            near.append(clump)
            if i<6 and (not forest or i==3):mid.append(clump)
        if bloom:
            for i in range(3,6):
                near.append(transform(lump(5,29,key+i,.35),place(a[i],[.211,.152,.218],phi[i],'e03526')))
        if j%2==0 or j==nodes-1:
            fork=trunk[1 if j<nodes*.52 else 2]*[0,1,0]
            far.append(shoot_tip(fork,p,girth*(.71-.33*j/nodes),bark))
            if forest:
                # Keep the anchor of each alternate crown. These and the
                # trunk account for the silhouette of a distant tree.
                far.append(transform(crown(w*1.21,h*1.14,5,key,1),place(p,tint=color)))
            else:
                far.append(transform(crown(1.09*w,h*1.02,7,key,1),place(p,tint=color)))
            if fig:
                for i in [3,6,8]:
                    far.append(transform(lump(4,0,key+i,.28),
                        place(a[i],[.57*w,.58*h,.51*w],phi[i],color*(.76+i*.046))))
    # Continue the canopy above the detailed belt of trunks when a photo
    # drone rises. Keep the same height, width, placement and seed at this
    # last boundary. Dropping all the near trees opens a strip around roads.
    outer=[shoot_tip(base,UP*height*.736,1.19*girth,bark)]
    for j in (0,nodes//2,nodes-1):
        pos,w,h=crowns[j]
        outer.append(shoot_tip(UP*height*.29,pos,girth*.63,bark))
        top=roundel(1.,1.,4,seed*381+j,1) if forest else lump(4,0,seed*381+j,.31)
        outer.append(transform(top,place(pos,[w*1.6,h*1.48,w*1.6],phase+j,[.93,.96,.84])))
    if forest:
        return [(join(near),0,45),(join(mid),45,152),
                (join(far),152,530),(join(outer),530,1480)]
    split=780 if fig else 562
    return [(join(near),0,77 if fig else 66),(join(mid),77 if fig else 66,197),
            (join(far),197,split),(join(outer),split,1480)]


def seaward():
    """Slender branching trees alongside the coconut palms on Mokuʻola.
    A tall open trunk at the lawn, heavier lateral crowns above the seawall.
    """
    rng=np.random.default_rng(1024)
    near=[]
    mid=[]
    far=[]
    base=-UP*.52
    for j in range(4):
        d=bearing(2.39*j)
        end=d*rng.uniform(.76,2.4)+UP*(15.6-1.64*j)
        joint=base+(end-base)*.44+d*rng.uniform(-.84,.29)
        wood=twig(base,joint,.51 if not j else .33,.52,'716151',7)
        tip=twig(joint,end,.269,.103,'745c4a',6)
        near.extend([wood,tip])
        mid.extend([wood,tip])
        far.append(twig(base,joint,.51 if not j else .33,.52,'716151',4))
        far.append(twig(joint,end,.269,.103,'745c4a',4))
        for k in range(7):
            axis=bearing(j*.96+k*2.39)
            h=k/6.
            start=joint*(1-h)+end*h
            reach=3.6-2.16*h+rng.uniform(-.53,.41)
            center=start+axis*reach+UP*rng.uniform(.87,1.62)
            limb=twig(start,center,.136,.125,'695643',5)
            near.append(limb);mid.append(limb)
            tone=np.array([.94,1.1,.864])*(.692+.33*h)*rng.uniform(.81,1.09)
            w=rng.uniform(3.11,4.49)*(1.-.342*h)
            shade=transform(crown(w,w*.918,9,j*17+k,2,droop=.55),place(center,tint=tone))
            near.append(shade)
            mid.append(transform(crown(w,w*.939,7,j*17+k,1,droop=.59),place(center,tint=tone)))
            # Attach every bud to a fork within the crown's silhouette.
            # Gaussian positions alone produced detached balls over the bay.
            radial=rng.normal(size=(14,3))
            radial/=np.linalg.norm(radial,axis=1,keepdims=True)
            cluster=center+radial*[w*.445,w*.396,w*.445]
            for i,pos in enumerate(cluster):
                fork=twig(center+(pos-center)*.53,pos+UP*.072,.042,.366,'675842',4)
                near.append(fork)
                if i<5:mid.append(fork)
            near.append(spray(cluster,.582,rng,color=tone))
            mid.append(spray(cluster[:5],.675,rng,color=tone))
            for i,pos in enumerate(cluster[:6]):
                a=rng.uniform(.23,.419)*w
                branch=transform(lump(6,0,43+k*7+i,.272),place(pos,[a*1.19,a*.94,a],i*1.7,tone))
                near.append(branch)
                if i%2:mid.append(branch)
            if k%2==0:
                far.append(shoot_tip(start,center,.173,'695643'))
                far.append(transform(crown(w*1.21,w*1.14,6,j*17+k,1,droop=.623),place(center,tint=tone)))
    return [(join(near),0,73),(join(mid),73,219),(join(far),219,920)]


def hanging():
    """Pale soft crowns over the garden bank and long falling branches."""
    from leafage import fringe
    rnd=np.random.default_rng(628)
    bark='856854'
    main=twig(-UP*.8,UP*4.9,.71,.56,bark,9)
    near,mid,far=[main],[main],[main]
    for j in range(10):
        a=2.4*j
        d=bearing(a)
        end=d*rnd.uniform(2.7,4.28)+UP*rnd.uniform(5.4,9.5)
        stem=twig(UP*rnd.uniform(2.7,4.56),end,.281,.46,bark)
        near.append(stem);mid.append(stem)
        far.append(stem)
        color=np.array([.94,1,1.09])*rnd.uniform(.83,1.16)
        head=transform(crown(4.16,3.21,10,621+j,2,.874),place(end,tint=color*.871))
        near.append(head);mid.append(head);far.append(head)
        for i in range(9):
            p=end+bearing(a+i*.702)*rnd.uniform(1.2,2.2)
            p+=UP*rnd.uniform(-1.3,.8)
            h=rnd.uniform(1.21,4.96)
            tilt=p-UP*h+d*rnd.uniform(.26,1.2)
            limb=shoot_tip(end,p,.091,bark)
            stem=shoot_tip(p,tilt,.062,'656134')
            for tier in (near,mid,far):
                tier.extend([limb,stem])
            off=np.linspace(0,1,14)[:,None]
            q=p+off*(tilt-p)+rnd.normal(0,.162,(14,3))
            near.append(spray(q,rnd.uniform(.25,.52,len(q)),rnd,color=color))
            # Continue the seam of each spray along the natural lean
            # instead of inflating the entire hanging branch to a cone.
            bough=column([(-.54,.016),(-.29,.146),(.01,.311),(.29,.365),(.47,.229),(.521,.023)],
                         6,0,phase=.37,ruffle=.27,seed=i+22*j)
            v,idx=bough
            v[:,6:9]*=np.clip(.84+.428*v[:,1:2],.53,1.053)
            v[:,0]+=(v[:,1]-.5)*.21
            foliage=transform((v,idx),place((p+tilt)*.5,[.65,h,.741],a+i,color*.917))
            near.append(foliage);mid.append(foliage)
            far.append(foliage)
            veil=fringe(q,.32,180+i+22*j,drape=1.38,tint=color)
            near.append(veil)
            mid.append(veil)
            if i%2==1:far.append(veil)
    return [(join(near),0,84),(join(mid),84,197),(join(far),197,528)]


def shrub():
    """Overlapping sprays on the bank. Leave gaps below the young tips."""
    rng=np.random.default_rng(271)
    near,mid,far=[],[],[]
    for j in range(7):
        theta=2.3999*j
        stem=bearing(theta)
        r=.497 if j else 0.
        h=rng.uniform(.331,.706) if j else .839
        p=stem*r+h*UP
        color=np.array([.863,.924,.797])*rng.uniform(.74,.961)*(.72+.294*h)
        wood=shoot_tip(-.18*UP,p,.095,'6b5134')
        size=rng.uniform(.794,1.133)
        for tier in (near,mid,far):
            tier.append(wood)
        near.append(transform(crown(size,size*.844,7,1300+j,2),place(p,tint=color)))
        mid.append(transform(crown(size,size*.909,6,1300+j,1),place(p,tint=color)))
        far.append(transform(lump(5,0,1300+j,.31),place(p,[size,.913*size,size],theta,color)))
        axes=unit(rng.normal(size=(9,3))*[1.,.48,1.]+stem*.69+[0,.379,0])
        near.append(branchlets(p+axes*(size*.216),axes*(size*.44),
                    np.broadcast_to(color*1.24,axes.shape),rng))
    return [(join(near),0.,36.),(join(mid),36.,92.),(join(far),92.,252.)]


def install(g,code):
    # Avoid marking hundreds of leaves in front of (or behind) the camera
    # as near-camera cutouts when only one edge of the patch is nearby.
    g.spacing.update(treeRain=27,vines=33,treeFern=17,ti=20,ginger=20)
    g.models['treeRain']=tree('rain',64)
    g.models['treeFern']=rosette('fern')
    g.models['ti']=rosette('ti')
    g.models['tuft']=[(tussock(),0,107)]
    if code=='HILO':
        g.models['treeBanyan']=tree('banyan',47)
        g.models['treePalm']=rosette('coconut')
        g.models['treeBough']=hanging()
        g.models['treeShore']=seaward()
        g.models['hedge']=shrub()
    if code=='AKAK':g.models['ginger']=rosette('ginger')
    if code=='HAVO':g.models['treeLehua']=tree('lehua',120)
    if code=='AKAK':
        from leafage import rim_forest
        g.models['hillside']=rim_forest()
        return
    # Outlying crowns emerge from the same slope as the closer stems.
    crowns=[]
    for i in range(4):
        shift=bearing(2.4*i)*.30 if i else np.zeros(3)
        if code=='HAVO':
            # Short, spreading crowns above the grassed crater rim. A
            # pointed silhouette repeated across the skyline reads as fir.
            part=column([(-.47,.18),(.01,.46),(.244,.413),(.332,.302),(.39,.04)],
                        7,0,phase=.278,ruffle=.18,seed=330+i)
        else:
            part=column([(-.54,.16),(-.01,.42),(.23,.34),(.41,.06)],5,0,phase=.35,ruffle=.27,seed=330+i)
        crowns.append(transform(part,place(shift+UP*(.54 if i==0 else .36),[.82,1.,.82],2.33*i)))
    high=join(crowns)
    g.models['hillside']=[(high,0,1480)]

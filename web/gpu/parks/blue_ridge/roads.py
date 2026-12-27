"""Joined pavements, raised decks, tunnel shell and race furniture."""
import numpy as np
from geometry import grid, rgb, place, poses
from survey import smooth, rows, unit, interp


def strip(road,s,side,lift):
    side=np.broadcast_to(side,(len(s),))
    return road.pos(s,side,lift)


def band(g,r,start,end,sides,levels,tint,mat,spacing=2.,uv=None,mode=0,limit=0):
    if end<=start:return
    n=max(1,round((end-start)/spacing))
    s=np.linspace(start,end,n+1)
    p=np.stack([strip(r,s,c(s) if callable(c) else c,h(s) if callable(h) else h)
               for c,h in zip(sides,levels)],axis=1)
    normal=unit(np.cross(np.gradient(p,axis=1),np.gradient(p,axis=0)))
    # Material UV.x is signed distance in metres. UV.y is continuous
    # chainage for edge stitching, grain and seasonal road scatter.
    u=np.stack([np.broadcast_to(c(s) if callable(c) else c,s.shape) for c in (sides if uv is None else uv)],axis=1)
    tex=np.stack([u,np.broadcast_to(s[:,None],u.shape)],axis=-1)
    for k in range(0,n,80):
        part=slice(k,k+81)
        g.static(grid(p[part],tint,mat,tex[part],normal[part]),mode,limit)


def bollards(g,r,a,b,side,width,rise,spacing,shade,material=8,solid=True):
    count=max(2,round((b-a)/spacing)+1)
    s=np.linspace(a,b,count)
    foot=r.pos(s,side,-.24)
    top=r.pos(s,side,rise)
    g.beam(foot,top,width,shade,kind=material,end=310)
    if solid:
        q=np.linspace(a,b,max(2,round((b-a)/.8)))
        g.solid(r.pos(q,side),.29,rise)


def railing(g,r,a,b,side,concrete):
    if concrete:
        band(g,r,a,b,[side-.19,side+.19],[.99,.99],'e0c7a0',5)
        for lip in [side-.17,side+.17]:
            band(g,r,a,b,[lip,lip],[.34,.99],'ad9580',5)
        bollards(g,r,a,b,side,.30,.94,2.62,'957e69',5)
    else:
        band(g,r,a,b,[side-.09,side+.09],[1.01,1.01],'d8b07b',8)
        for height in [.84,.39]:
            band(g,r,a,b,[side,side],[height,height+.15],'825134',8)
        bollards(g,r,a,b,side,.132,1.1,2.06,'935938')


def bridge(g,r,a,b,kind,plate):
    concrete=kind in ('concrete','linn')
    w=5.42 if kind=='linn' else r.half
    farm=r.name=='descent' and kind=='concrete'
    bottom=.93 if farm else 2.0 if concrete else .43
    band(g,r,a,b,[w,-w],[-.32,-.32],'77604f',5 if concrete else 8)
    for side in (-1,1):
        if kind=='boardwalk' and side==1:
            railing(g,r,a,1434.6,side*(w-.18),concrete)
            railing(g,r,1443.4,b,side*(w-.18),concrete)
        else:
            railing(g,r,a,b,side*(w-.18),concrete)
        if concrete:
            band(g,r,a,b,[side*w,side*w,side*2.7,side*2.12],
                 [.01,-.44,-.80,-bottom],'b5a18b',5)
            band(g,r,a,b,[side*2.15,side*2.15],[-bottom+.25,-bottom],'735e52',5)
        else:
            band(g,r,a,b,[side*w]*2,[0,-.55],'805438',8)
    if concrete:
        band(g,r,a,b,[2.12,-2.12],[-bottom,-bottom],'867566',5)
    if farm:
        # Short Parkway underpass. A generic middle pier would stand on
        # Johnson Farm Trail. Carry the deck on two masonry abutments.
        for side in (-1,1):
            s=9438+side*6.3
            for j in range(9):
                q=np.arange(-w+.43,w,.97)
                mid=r.pos(s,q,-.94-.53*j)
                g.box(mid,[1.01,.526,1.67],'847366' if j%2 else '9a8974',r.bearing(s),5)
            g.solid(r.pos(s,np.arange(-w+.16,w,.67),-5.4),.84,4.52)
        return
    if kind=='linn':
        # Seven piers at the documented unequal span lengths. Fit the end
        # bearings inside the returns instead of stretching the pier pitch.
        spans=np.array([float(v['cumulative_m']) for v in rows('parkway/linn-spans.csv')])
        posts=(a+b-spans[-1])/2+spans[1:-1]
    else:
        posts=np.linspace(a,b,max(3,round((b-a)/(39 if concrete else 5))+1))[1:-1]
    for s in posts:
        p=r.pos(s)
        floor=float(plate.field(p[0:1],p[2:3])[0])
        yaw=r.bearing(s)
        if concrete:
            height=max(2,p[1]-floor-bottom+3)
            g.box(p-[0,bottom+height*.5-.23,0],[3.2,height,2.55],'ab947f',yaw,5)
            g.box(p-[0,bottom+.22,0],[4.4,.92,3.5],'b8a088',yaw,5)
            g.box([p[0],floor-.3,p[2]],[5.,2.3,4.6],'928271',yaw,5)
            if floor<p[1]-bottom:
                g.solid([p[0],floor-1,p[2]],1.91,p[1]-bottom-floor+1)
        else:
            for i in [-1,1]:
                q=r.pos(s,i*w*.82)
                g.beam(q-[0,.2,0],q-[0,abs(p[1]-floor)+2.6,0],.3,'6c412c',end=275)
    if kind=='arch':
        s=np.linspace(a,b,25)
        for i in [-1,1]:
            arc=r.pos(s,i*(w+.04),.43+.89*np.sin(np.pi*(s-a)/(b-a)))
            g.beam(arc[:-1],arc[1:],.14,'d28b4c')


def tunnel(g,r,a,b):
    # 194 m chord from the portal survey. Leave the opening large enough for
    # chase cameras. Rock and lining have distinct inner and outer surfaces.
    half=5.18
    s=np.linspace(a-1,b+1,113)
    t=np.linspace(0.,np.pi,23)
    side=np.r_[-half,-np.cos(t)*half,half]
    up=np.r_[-.44,2.76+np.sin(t)*4.35,-.44]
    p=np.stack([r.pos(s,x,y) for x,y in zip(side,up)],axis=1)
    uv=np.stack(np.meshgrid(np.linspace(0,19,len(side)),s),axis=-1)
    g.static(grid(p,'786657',14,uv))
    for sign in [-1,1]:
        band(g,r,a-1,b+1,[5.05*sign]*2,[.05,.64],'b6a389',5)
        band(g,r,a-1,b+1,[4.43*sign,5.14*sign],[.05,.08],'857065',5)
        pts=np.arange(a+6,b,14)
        g.box(r.pos(pts,sign*4.66,3.72),[.41,.125,1.24],'ffd78f',np.array([r.bearing(i) for i in pts]),15)
        g.solid(r.pos(np.arange(a-1,b+2,.6),sign*4.62),.29,4.2)
    for start,sign in [(a,-1),(b,1)]:
        yaw=r.bearing(start)
        for i in (-1,1):
            # Sink a bottom course beneath both portal cheeks. A punched
            # earth triangle otherwise exposes the sky below the stonework.
            g.box(r.pos(start,(half+1.21)*i,-1.34),[3.76,2.72,4.23],'6b5a47',yaw,5)
            g.box(r.pos(start+sign*.58,(half+.77)*i,1.49),[1.43,3.12,2.69],'685846',yaw,5)
            for k in range(6):
                g.box(r.pos(start+sign*1.19,(half+.73)*i,.24+k*.45),
                      [1.43,.44,2.3],'a38b72' if k%2 else 'bda285',yaw,5)
            for k in range(9):
                stone=r.pos(start+sign*.26,(7.93+k*.73)*i,.2)
                g.group('rock',place(stone,[4,9.4+np.sin(k*2.4)*2,6.5],yaw,'928471'))
        mortar=np.stack([r.pos(np.full(len(t),start+sign*1.207),
                     -np.cos(t)*(half+j),2.745+np.sin(t)*(4.35+j)) for j in (-.026,1.439)])
        g.static(grid(mortar,'573f2b',5))
        for k in range(22):
            angles=t[k:k+2]+np.array([.0015,-.0015])
            points=np.stack([r.pos(np.full(2,start+sign*1.25),
                     -np.cos(angles)*(half+j),2.76+np.sin(angles)*(4.35+j)) for j in (-.04,1.43)])
            g.static(grid(points,'c2a68b' if k%2 else 'aa9079',5))
            arc=t[k:k+2]
            lower=r.pos(np.full(2,start+sign*1.253),-np.cos(arc)*(half-.04),2.76+np.sin(arc)*4.31)
            back=r.pos(np.full(2,start-sign*1.9),-np.cos(arc)*half,2.76+np.sin(arc)*4.35)
            g.static(grid(np.stack([lower,back]),'73604d',14))
            outer=r.pos(np.full(2,start+sign*1.249),-np.cos(arc)*(half+1.43),2.76+np.sin(arc)*5.78)
            back=r.pos(np.full(2,start-sign*8),-np.cos(arc)*10,3.25+np.sin(arc)*10)
            g.static(grid(np.stack([outer,back]),'887361',18))
        s=np.full(32,start-sign*3.)
        angle=np.linspace(0.,np.pi,32)
        upper=r.pos(s,-np.cos(angle)*8,3.2+np.sin(angle)*7.2)
        limit=r.pos(s,-np.cos(angle)*12,10.5+np.sin(angle)*2.6)
        g.static(grid(np.stack([upper,limit]),'7f725d',18))
        for ix in range(17):
            offset=ix-8
            h=10.85+1.04*np.cos(ix*3.88)-.031*offset**2
            g.group('rock',place(r.pos(start-sign*4,offset*1.16,h),[4.7,3.7,5.6],yaw,'88735e'))


def pavement(g,r,plate):
    # Forcing a cut at each change of material avoids bleeding boardwalk
    # timbers into the approaches. Half-width stays in survey metres.
    borders=np.r_[0,np.flatnonzero((np.diff(r.kind)!=0)|(np.diff(r.structure)!=0))+1,len(r.axis)-1]
    for lo,hi in zip(borders,borders[1:]):
        if hi<=lo:continue
        a,b=r.axis[lo],r.axis[hi]
        w=r.width[lo];kind=r.kind[lo]
        mat={1:2,2:3,3:4,4:2}[kind]
        color={1:'887f78',2:'d9ad72',3:'c18552',4:'988c7c'}[kind]
        if r.name=='lake' and kind==2: color='deb57b'
        if r.name in ('fighting','Cataract Falls','Sugarlands'):color='b2774d'
        pitch=.85 if r.half<3.9 else 1.65
        # Top of the ribbon and tire path have the same centre and bank.
        band(g,r,a,b,[-w,0,w],[0,0,0],color,mat,pitch,[-w,0,w])
        for sign in (-1,1):
            if r.structure[lo]!=1:
                band(g,r,a,b,[sign*w,sign*(w+.24),sign*(w+.67),sign*(w+1.46)],
                     [-.004,-.065,-.33,-1.26],'ad8052' if kind==2 else 'a99875',6,pitch)
            if mat==2 and r.half>=3 and kind!=4:
                edge=sign*(w-.26)
                band(g,r,a,b,[edge-.058,edge+.058],[.018,.018],'e8ddc1',16,pitch)
            if mat==2 and r.name in ('tunnel','viaduct','descent'):
                band(g,r,a,b,[sign*.065,sign*.166],[.021,.021],'ecb33c',16,pitch)
    for a,b,k in r.spans:
        if k=='tunnel':tunnel(g,r,a,b)
        else:bridge(g,r,a,b,k,plate)

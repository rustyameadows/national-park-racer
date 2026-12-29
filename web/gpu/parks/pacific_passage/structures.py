"""Two Washington steel profiles and two low continuous concrete crossings.

See the registered WA-103, WA-104, field photographs and classified returns
in geography/fieldwork/pacific-passage. Dimensions of secondary members,
deck walks, parapets, tapered arm shapes and all colours are for the game.
"""
import numpy as np
from geometry import grid
from country import DECK_WIDTH,read,smooth

FT=.3048
STEEL='486353'
SUN='7f9673'
IRON='334d47'
RIM='9ba986'
SAND='b5a990'
LIGHT='d9ccb0'
SHADOW='827a6d'

def reach(g,r,stations,x,y,w,h,color,*,end=0,kind=5):
    # A run of beams. Cover seams on the outside of a curved deck.
    v=r.pos(stations,x,y)
    pad=.004*(v[1:]-v[:-1])
    g.beam(v[:-1]-pad,v[1:]+pad,w,color,h,kind,end=end)


def below(p,r,s,x):
    v=r.pos(s,x)
    return p.field(v[...,0],v[...,2])-v[...,1]


def base(g,r,l,u,w,d,color,kind):
    # Skew each section down the deck camber. Keep the wearing surface as
    # the only top face. Rail curbs cover the outside two centimetres.
    s=np.linspace(l,u,2+int((u-l)/2))
    profile=[(-w,-.015),(-w,-d),(w,-d),(w,-.015)]
    for a,b in zip(profile,profile[1:]):
        g.static(grid(np.stack([r.pos(s,*b),r.pos(s,*a)],axis=1),color,kind))
    for at in [l,u]:
        h=.5*d
        g.box(r.pos(at,0,-h-.095),(w*2,d,.24),color,r.bearing(at),kind)


def bent(g,p,r,s,width,dx,depth,cap,limit=0):
    for x in [-width,width]:
        foot=min(cap-1.82,below(p,r,s,x)-1.75)
        ang=r.bearing(s)
        g.box(r.pos(s,x,(foot+cap)*.5),(dx,cap-foot,depth),SAND,ang,5,end=limit)
        g.box(r.pos(s,x,cap-.69),(dx+.28,1.41,depth+.5),LIGHT,ang,5,end=limit)
        g.solid(r.pos(s,x,foot),dx*.54,cap-foot)
    g.beam(r.pos(s,-width-.3,cap),r.pos(s,width+.3,cap),depth+.33,'c2b79f',.78,5,end=limit)
    h=below(p,r,s,0)
    if h<-11:
        g.beam(r.pos(s,-width,h*.54),r.pos(s,width,h*.54),depth*.8,SHADOW,.68,5,end=limit)


def footway(g,r,a,b,half):
    for sign in (-1,1):
        left=(half+.02)*sign
        right=(half+1.08)*sign
        s=np.linspace(a,b,1+int(np.ceil((b-a)/1.89)))
        reach(g,r,s,left,.103,.215,.212,'c8b99d')
        reach(g,r,s,(left+right)*.5,.086,1.12,.172,'b8ac97')
        reach(g,r,s,right,.161,.23,.34,SAND)
        for h,w,color,limit in [(1.24,.099,RIM,1200),(.77,.071,SUN,570),(.39,.074,STEEL,470)]:
            reach(g,r,s,right,h,w,w,color,end=limit,kind=8)
        g.beam(r.pos(s,right,.24),r.pos(s,right,1.28),.088,STEEL,kind=8,end=840)
        g.beam(r.pos(s,left,.22),r.pos(s,right+.05*sign,-.25),.076,IRON,kind=8,end=610)
        for start,direction in ((a,1),(b,-1)):
            st=np.linspace(start,start+direction*6.95,7)
            reach(g,r,st,right,1.21,.33,.2,LIGHT)
            g.beam(r.pos(st,right,.316),r.pos(st,right,1.21),.217,SAND,kind=5,end=742)
            cap=st[[0,-1]]
            g.beam(r.pos(cap,right,-.18),r.pos(cap,right,1.607),.57,SAND,.564,5)
            g.beam(r.pos(cap,right,1.55),r.pos(cap,right,1.704),.635,LIGHT,.637,5,end=928)
            # Blue-green cap and cast trim at either end of the walkway.
            g.beam(r.pos(cap,right,1.704),r.pos(cap,right,1.79),.44,STEEL,.44,8,end=467)

def lower(feet,arch):
    if arch:
        # The 350 foot arch rises from two U-shaped bents over Canoe Pass.
        t=abs(feet-175.)/175.
        return -(16+45*t**2)*FT
    # The span has five *separate* sections. The bottom line climbs
    # back toward the deck at the ends of the two anchor arms.
    d=np.abs(feet-450.)
    middle=np.maximum(0,d-100.)/175.
    arm=25.+60.*middle**1.78
    anchor=85.-66.*np.maximum(0,d-275.)/175.
    return -np.where(d>275,anchor,arm)*FT

def steel(g,p,r,a,b,half,arch):
    w=half+1.27
    base(g,r,a,b,w,.424,'b3a993',5)
    footway(g,r,a,b,half)
    top=-.97
    # In southbound order. End beams sit outside these stations.
    start=a+FT*(73 if arch else 38)
    ft=25.*np.arange(15 if arch else 37)
    s=start+ft*FT
    h=lower(ft,arch)+top
    web=3.53
    for side in [-1,1]:
        x=side*web
        upper=r.pos(s,x,top)
        low=r.pos(s,x,h)
        reach(g,r,s,x,top,.61,.78,STEEL,kind=8)
        reach(g,r,s,x+side*.33,top+.26,.081,.154,SUN,kind=8,end=1860)
        g.beam(low[:-1],low[1:],.61,STEEL,.67,kind=8)
        g.beam(low[:-1]+[side*.25,0,0],low[1:]+[side*.25,0,0],.093,SUN,.199,kind=8,end=1320)
        g.beam(low,upper,.39,SUN,.41,8)
        # Diagonal members point toward the piers. The suspended
        # Warren panels alternate across the short centre section.
        for i in range(len(s)-1):
            mid=ft[i]+12.5
            if arch:lean=(i%2)==0
            elif 350<mid<550:lean=(i%2)==0
            else:lean=(mid<175) or (450<mid<725)
            k=i if lean else i+1
            j=i+int(lean)
            g.beam(low[k],upper[j],.286,STEEL,.297,8)
            rise=abs(h[k])-1
            if rise>13:
                node=(low[k]+upper[j])*.5
                g.beam(node,(low[j]+upper[j])*.5,.172,IRON,.19,8,end=1430)
                g.beam(node,upper[k],.173,SUN,.17,8,end=1430)
            g.box(low[i],[.71,.9,.69],IRON,r.bearing(s[i]),8,end=895)
        # Inset paired flanges leave a thin highlight on the truss edge.
        g.beam(low+[0,.24,0],low-[0,.22,0],.697,STEEL,.709,8,end=1110)
        for start2,stop2 in [(a,s[0]),(s[-1],b)]:
            st=np.linspace(start2,stop2,7)
            reach(g,r,st,x,-1.3,.44,2.,STEEL,kind=8)
            reach(g,r,st,x,-2.29,.64,.16,SUN,kind=8)
    across=web+.17
    g.beam(r.pos(s,-across,top),r.pos(s,across,top),.487,IRON,.63,8)
    g.beam(r.pos(s,-web,h),r.pos(s,web,h),.37,STEEL,.32,8)
    for side in [-web,web]:
        g.beam(r.pos(s[:-1],side,h[:-1]),r.pos(s[1:],-side,h[1:]),.145,IRON,.171,8,end=1290)
        g.beam(r.pos(s[:-1],side,top),r.pos(s[1:],-side,top),.139,IRON,.176,8,end=611)
    for k in ([0,-1] if arch else [7,-8]):
        bent(g,p,r,float(s[k]),web,2.18,3.2,float(h[k])-.27)
    if not arch:
        for k in [0,-1]:bent(g,p,r,float(s[k]),web,1.25,1.41,float(h[k])-.13)
    else:
        for v in [s[0]-50*FT,s[-1]+50*FT]:bent(g,p,r,v,web,1.18,1.16,-2.45)

def concrete(g,p,r,a,b,half,key):
    w=half+.29
    base(g,r,a,b,w,.72,'a39b8a',5)
    st=np.linspace(a,b,1+int(np.ceil((b-a)/2.42)))
    for x in [-w+.152,w-.152]:
        reach(g,r,st,x,.174,.36,.408,'b3aea0')
        reach(g,r,st,x,.966,.193,.157,'e5dfcb')
        reach(g,r,st,x,.73,.096,.107,'a49e84',kind=8,end=580)
        g.beam(r.pos(st,x,.334),r.pos(st,x,1.04),.151,'807b6a',.165,8,end=840)
        reach(g,r,st,x,-.204,.294,.295,LIGHT)
    for x in [-3.17,0.,3.17]:reach(g,r,st,x,-.958,.44,.772,'776e63')
    if key=='horsetail':
        record=read('data/spans.json')['spans'][key]
        stations=a+np.array(record['piers_m'])
    else:stations=np.linspace(a,b,4)[1:-1]
    for s in stations:
        bent(g,p,r,s,3.35 if key=='horsetail' else 2.3,1.26,1.29,-1.32)

def dam(g,p,r,a,b):
    # Follow HAER WA-24-F sheet 1 (plates/loc332plan.webp), looking
    # downstream to the west. The ribbon runs from south to north.
    # The crest is 40 cm wider in game. Positions along it are estimated.
    w=DECK_WIDTH['wall']
    base(g,r,a,b,w+.27,.782,'887e6e',5)
    pitch=25*FT
    centre=a+151.
    left,right=centre-270*FT,centre+270*FT
    angle=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    def yaw(q):return np.interp(q,r.axis,angle)
    s=np.linspace(a,b,251)
    # Course lines follow the face, including its changing batter where
    # the thin arch meets the wide gravity sections at either shoulder.
    x=np.clip((s-centre)/(270*FT),-1,1)
    heavy=smooth(.83,1.,abs(x))
    foot=np.minimum(below(p,r,s,-9.)-6.,below(p,r,s,-20.)-10.)
    foot=np.minimum(foot,-38.-81.*(1.-x*x))
    for side in (-1,1):
        u=(w+.24)*side
        ramp=.056+.097*x*x+.32*heavy if side<0 else .053+.116*heavy
        t=np.linspace(0,1,9)
        high=-.68+(foot[:,None]+.68)*t
        wall=np.stack([r.pos(s,u-side*ramp*level,level) for level in high.T],axis=1)
        uv=np.stack([np.broadcast_to(s[:,None]-b-16.,high.shape),-high],axis=2)
        if side>0:wall,uv=wall[:,::-1],uv[:,::-1]
        g.static(grid(wall,'9f9787' if side<0 else '847a6b',5,uv=uv))
        reach(g,r,s,u,.395,.396,.891,'c3b79f')
        reach(g,r,s,u,.886,.454,.167,'e1d4ba')
        reach(g,r,s,u,-.625,.617,.23,'d2c1a2')
        reach(g,r,s,u,-.437,.542,.096,'765e4d',end=870)
        g.solid(r.pos(s,u,.011),.51,1.022)
    # Lighter scalloped cornice. A dark reveal is continuous behind it.
    g.pads.extend((pt[0],pt[2],9.6) for pt in r.pos(s[::5],-w-1.9))
    m=np.linspace(left,right,17)
    for l,h in zip(m,m[1:]):
        at=np.linspace(l,h,20)
        y=-3.65+1.97*np.sqrt(np.maximum(0.,1-((at-(l+h)*.5)/((h-l)*.503))**2))
        edge=r.pos(at,-w-.949,y)
        seam=r.pos(at,-w-.21,y-.09)
        top=r.pos(at,-w-.949,-.56)
        g.static(grid(np.stack([top,edge],axis=1),'c6b698',5))
        g.static(grid(np.stack([edge,seam],axis=1),'645949',5))
        g.static(grid(np.stack([r.pos(at,-w-.36,-.68),seam],axis=1),'4f493f',5))
        g.beam(edge[:-1],edge[1:],.111,'ead8bb',.186,5,end=818)
    g.box(r.pos(m,-w-.49,-1.96),[1.47,3.42,.54],'c6baa4',yaw(m),5)
    # Tainter panels and reinforced sloping return channels. The game
    # shows closed gates. The lake and gorge remain at different heights.
    for low,count in [(a+1.86,7),(b-pitch*12-12.4,12)]:
        t=low+np.arange(count+1)*pitch
        v=t[:-1]+pitch*.5
        g.box(r.pos(t,0,-4.7),[2*w+4.38,9.3,1.47],'bbaa91',yaw(t),5)
        g.box(r.pos(t,-w-1.38,-.47),[2.313,2.184,1.38],'cdbfa3',yaw(t),5)
        g.box(r.pos(v,-w-.733,-3.766),[1.78,5.608,6.436],'3d4a4a',yaw(v),8)
        for lift in [-1.37,-2.694,-4.02,-5.35,-6.667]:
            g.box(r.pos(v,-w-1.65,lift),[.288,.168,6.126],'849387',yaw(v),8,end=1806)
        for shift in [-2.22,0,2.22]:
            g.box(r.pos(v+shift,-w-1.693,-3.967),[.156,5.482,.159],'718174',yaw(v+shift),8,end=959)
        steps=np.linspace(.02,1,14)
        apron=[(-w-1.37-29*q,-6.84-35*q+12*q**4) for q in steps]
        ss=np.linspace(t[0],t[-1],count*5+1)
        section=np.stack([r.pos(ss,x,h) for x,h in apron],axis=1)
        # Close the toe against the relief even where the bed drops
        # below the cantilever. Leave no unsupported ramp at a bench.
        apronBottom=section.copy()
        apronBottom[:,:,1]=np.minimum(section[:,:,1]-1.68,
              p.field(section[:,:,0],section[:,:,2])-4.5)
        g.static(grid(section,'aa9f89',5))
        g.static(grid(np.stack([section[:,-1],apronBottom[:,-1]],axis=1),'8d8474',5))
        for row in (0,-1):
            pos=section[row]
            g.static(grid(np.stack([pos,apronBottom[row]]),'82796b',5))
            g.beam(pos[:-1],pos[1:],2.15,'958875',4.84,5)
        for x in (-3.,-16.,-29.):
            g.pads.extend((pt[0],pt[2],12.) for pt in r.pos(ss[::4],x))
        # The hoist track runs level with the wearing course.
        for side in (-1.,1.):
            reach(g,r,ss,side*1.32,.017,.081,.051,'66655c',end=377)
    # Valve house, vertical service chase and its corbels on the
    # downstream elevation, 1044 feet above sea level (HAER WA-24-F-3).
    at=centre-9.8
    y=1044*FT-(p.area.origin[2]+r.pos(at)[1])
    def room(u,h,width,height,length,col,z=0):
        g.box(r.pos(at+z,-w-u,y+h),[width,height,length],col,yaw(at+z),5)
    room(6.41,2.82,7.6,7.44,18.53,'aca28d')
    room(6.65,6.81,8.1,.676,19.44,'574f48')
    room(6.51,7.33,6.67,.64,17.86,'716659')
    room(6.4,0,8.11,.86,19.73,'d1c0a2')
    for i in range(-4,5):
        room(10.24,3.69,.19,2.51,1.36,'414d49',i*1.95)
        room(10.28,2.44,.24,.189,1.58,'e0d0b3',i*1.95)
    for j in np.arange(-7,8,3.5):
        g.beam(r.pos(at+j,-w-9.,y),r.pos(at+j,-w-3.15,y-8.),1.41,'867966',2.,5)
    g.beam(r.pos(at+6,-w-1.4,-.57),r.pos(at+6,-w-4.44,y+7.),1.98,'d4cbb5',2.13,5)
    # Paired ornamental standards on the crest. Never occupy the road.
    lamps=np.linspace(a+6.,b-6.,18)
    for u in [-w-.23,w+.23]:
        for lift,width,height,color in [(.77,.79,1.72,'aa9d82'),(1.54,.69,.32,LIGHT),(2.03,.362,1.66,SAND),
                                         (2.83,.594,.18,IRON),(3.16,.351,.51,'fbe4b1'),(3.47,.494,.14,IRON),
                                         (3.6,.198,.22,IRON)]:
            g.box(r.pos(lamps,u,lift),[width,height,width],color,yaw(lamps),5,end=1878)


def crossings(g,p):
    for key,(r,a,b) in p.area.spans.items():
        if key in ('canoe','pass'):steel(g,p,r,a,b,DECK_WIDTH[key],key=='canoe')
        elif key in ('horsetail','arm'):concrete(g,p,r,a,b,DECK_WIDTH[key],key)
        if key=='wall':
            dam(g,p,r,a,b)
            continue
        # Keep the rail visible in the chase view. A separate row
        # of overlapping contacts keeps a kart from leaving either edge.
        ss=np.linspace(a,b,int(b-a)+2)
        for sign in (-1,1):
            q=r.pos(ss,(DECK_WIDTH[key]+.46)*sign,.02)
            g.solid(q,.53,1.12)

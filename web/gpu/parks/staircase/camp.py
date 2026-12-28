"""The little Utah campsite. The spur, tent and furnishings are fiction.
Furniture uses the same local metre and morning light as the drive in.
"""
import numpy as np
from geometry import grid,join,rgb,place,column,transform
from places import Frame
from controls import CAMP
from country import xy

def panel(g,points,color,kind=47,end=612):
    q=np.array(points)
    u,v=q.shape[:2]
    uv=np.stack(np.meshgrid(np.linspace(0.,1.,v),np.linspace(0.,1.,u)),axis=-1)
    g.static(grid(q,color,kind,uv),end=end)

def canvas(f):
    g=f.g
    # Double-wall wedge tent with staked fly, rolled door and sewn edging.
    f.box(0,-.12,0,2.89,.47,3.26,'49342c',8,end=593)
    f.box(0,.156,0,2.98,.091,3.36,'284449',9,end=586)
    f.box(0,.193,.14,2.84,.027,3.18,'63452d',8,end=176)
    t=np.linspace(0.,1.,16)[:,None]
    z=np.linspace(-1.86,2.07,13)[None,:]
    for sign in (-1,1):
        x=sign*(.004+1.66*t-.084*np.sin(t*np.pi))
        y=2.194-1.71*t-.119*np.sin(t*np.pi)
        sag=.072*np.sin((z+1.86)*np.pi/3.93)*(.67+np.sin(t*np.pi))
        q=f.p(x+0*z,y-sag,z+0*t)
        panel(g,q,'e8842d')
        for span in [q[0],q[-1],q[:,0],q[:,-1],q[:,6]]:
            g.beam(span[:-1],span[1:],.035,'7d4224',kind=9,end=341)
        panel(g,[[f.p(sign*1.433,.191,d) for d in (-1.617,1.647)],
                 [f.p(sign*1.447,.68,d) for d in (-1.617,1.647)]],'cb5924')
        # Front door is open on both sides. Keep a dark strip above
        # the ridge pole to separate the canvas from the fly.
        panel(g,[[f.p(sign*a,h,-1.601) for sign in (-1,1)]
                 for a,h in [(1.435,.189),(1.437,.612),(.01,2.16)]],'e59f47')
        panel(g,[[f.p(sign*a,h,1.608) for a in xs]
                 for h,xs in [(.212,[1.18,1.441]),(.61,[.903,1.447]),(1.99,[.046,.103])]],'eab968')
        f.post((sign*1.156,.216,1.638),(sign*.038,1.98,1.651),.131,'f2b45d',kind=9,end=409)
        for y in (.45,1.37):
            f.post((sign*(1.298-.63*y),y,1.554),(sign*(1.298-.63*y),y,1.731),.052,'46564c',kind=9,end=150)
        for side in [-1.57,1.53]:
            f.post((sign*1.424,.11,side),(sign*1.441,.72,side),.053,'58503a',kind=9,end=352)
            f.post((sign*1.44,.65,side),(0,2.19,side),.058,'473d28',kind=9,end=343)
            f.post((sign*1.628,.476,side),(sign*2.27,.007,side*1.076),.018,'f7d27a',kind=9,end=112)
            f.post((sign*2.345,-.49,side*1.076),(sign*2.274,.086,side*1.076),.049,'613125',kind=9,end=183)
    f.post((0,2.188,-1.88),(0,2.188,2.099),.071,'753c2b',end=308)
    f.post((0,.16,1.647),(0,2.219,1.647),.06,'49382a',end=394)
    # Bedroll and a woven blanket tucked just inside the door.
    f.box(-.48,.266,.33,.76,.12,1.92,'2a5950',9,end=154)
    f.box(-.48,.352,-.397,.6,.064,.371,'e9c99c',9,end=138)
    for i,c in enumerate(['a53c29','dfbe7a','933929','bc5b35','d59b59','cb7741']):
        f.box(-.48,.345,.68+.106*i,.798,.045,.108,c,9,end=129)
    for x in (-.72,.72):
        for z in (-.822,.822):
            f.edge(x,0,z,.811,1.38)

def chair(f):
    for sign in (-1,1):
        x=sign*.321
        f.post((x,-.094,-.361),(x,.526,.306),.045,'c48548',end=180)
        f.post((x,-.094,.322),(x,.726,-.363),.048,'ce914d',end=162)
        f.post((x,.276,-.16),(x,1.014,-.418),.044,'dc9a66',end=190)
        f.post((x,.635,-.363),(x,.635,.318),.076,'f1aa67',.048,end=202)
        f.post((x,.472,.235),(x,.621,.232),.035,'a0582f',end=148)
        f.box(x,.296,.017,.061,.071,.052,'474c50',9,end=122)
    panel(f.g,[[f.p(x,y,z) for x in (-.318,.318)]
            for z,y in [(.328,.447),(.276,.376),(.035,.318),(-.176,.334),(-.248,.458)]],'335c59',9,230)
    for j,c in enumerate(('224f4e','296b65','d98f35','f8d491','d98f35','296b65','224f4e')):
        panel(f.g,[[f.p(x,.67+t,-.329-.231*t) for x in np.linspace(-.32,.32,4)]
                     for t in (.046*j,.046*(j+1))],c,9,232)
    f.edge(0,0,0,.346,.82)

def lantern(f,x,y,z):
    piece=column([(0,.061),(.038,.092),(.086,.073),(.105,.046),(.225,.054),
                  (.246,.099),(.263,.102),(.286,.051),(.319,.038),(.322,.01)],13,9,'334940')
    f.g.static(transform(piece,place(f.p(x,y,z))),end=293)
    piece=column([(.092,.022),(.122,.066),(.217,.06),(.242,.031)],13,15,'ffe085')
    f.g.static(transform(piece,place(f.p(x,y,z))),end=531)
    for sign in [-1,1]:
        f.post((x+sign*.062,y+.047,z),(x+sign*.076,y+.252,z),.014,'763f23',kind=9,end=160)
        f.post((x+sign*.063,y+.243,z),(x+sign*.04,y+.39,z),.011,'463425',kind=9,end=115)
    f.post((x-.041,y+.393,z),(x+.041,y+.393,z),.012,'432923',kind=9,end=115)
    print('lantern',np.round(f.p(x,y+.169,z),3).tolist(),flush=True)

def bench(f):
    for u in [-.67,.67]:
        for v in [-1,1]:
            f.post((u,-.305,v*.695),(u,.776,v*.203),.089,'69381f',.097,end=229)
        f.post((u,.326,-.883),(u,.326,.883),.084,'643c27',.137,end=332)
    for v in [-.705,.705]:
        for i in [-.093,.093]:f.box(0,.437,v+i,2.07,.074,.178,'c0793b',end=327)
        f.g.solid([f.p(u,.02,v) for u in (-.732,0,.732)],.272,.446)
    for i in range(5):f.box(0,.77,(i-2)*.176,2.09,.062,.164,'bb703d' if i%2 else 'cd8a4d',end=326)

def base(g,p,x,z,yaw):
    h=float(p.field(np.array([x]),np.array([z]))[0])
    return Frame(g,[x,h,z],yaw)

def slickrock(g,p):
    x,z=xy('ctr',CAMP)
    g.pads.append((x+1.4,z+.35,7.85))
    tent=base(g,p,x,z,-1.196)
    canvas(tent)
    # Folding chair facing the massif with the lamp just off its arm.
    q=tent.p(1.802,0.,2.731)
    seat=base(g,p,q[0],q[2],-1.721)
    chair(seat)
    q=seat.p(-.724,0.,.291)
    chest=base(g,p,q[0],q[2],-1.532)
    chest.box(0,.15,0,.646,.455,.437,'b63b22',9,end=321)
    chest.box(0,.391,0,.691,.077,.469,'ffe1a8',9,end=295)
    chest.box(0,.244,.23,.189,.073,.037,'f9d9a6',9,end=160)
    chest.box(0,.363,.244,.07,.118,.033,'3d4337',9,end=160)
    chest.edge(0,0,0,.333,.42)
    lantern(chest,-.153,.432,.025)
    q=chest.p(.155,.429,-.033)
    cup=column([(0,.039),(.097,.048),(.106,.051),(.106,.046),(.093,.041),(.032,.038)],13,9,'579f9b')
    g.static(transform(cup,place(q)),end=129)
    chest.box(.215,.485,-.034,.043,.029,.025,'579f9b',9,end=111)
    # The bed of the spur is out of frame from the chair.
    pt=tent.p(-1.791,0.,3.2)
    mat=base(g,p,pt[0],pt[2],-1.1)
    for i,c in enumerate(['32413f','d3a25a','b84825','e6ae63','f3cf95','215557','edc791','b34428','e6ac54','32413f']):
        mat.box(0,-.023,(i-4.5)*.107,1.51,.09,.109,c,9,end=245)

def install(g,p):
    if p.area.zone=='ctr':slickrock(g,p)

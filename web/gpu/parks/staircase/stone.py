"""Hand-shaped overhangs the 2 m ground survey cannot show.

Use the original Bryce modeller's bed sections, the heights at the two
sides of each opening, and the plates in the study. Arch interiors and
lower contacts are sculptural interpretations. Units are survey metres.
"""
import ast,re
import numpy as np
from country import ROOT,unit,xy,smooth
from geometry import grid,join,rgb,place,transform
from sightlines import targets

def signed(x,exponent):return np.sign(x)*np.abs(x)**exponent

def skin(q,c,kind=18):
    n=unit(np.cross(np.gradient(q,axis=0),np.roll(q,-1,axis=1)-np.roll(q,1,axis=1)))
    ring=np.r_[0:q.shape[1],0]
    return grid(q[:,ring],c[:,ring],kind,normals=n[:,ring])

def mass(beds,count,seed,angle=.0,weather=.081):
    """A superellipse with fractures carried across adjacent beds."""
    rng=np.random.default_rng(seed)
    theta=np.arange(count)*(2*np.pi/count)+angle+rng.uniform(-.43,.43,count)*np.pi/count
    flute=.36*np.sin(theta*5.0)+.24*np.sin(theta*9+2.2)+.54*rng.uniform(-1,1,count)
    light=rng.uniform(.89,1.056,count)
    rings=[];colour=[]
    for i,(h,a,b,x,z,p,c) in enumerate(beds):
        r=1+weather*(flute+.486*rng.uniform(-1,1,count))
        dy=min(a*.042,.104)*(.68*flute+rng.uniform(-.35,.35,count))
        if i==len(beds)-1:dy[:]=0.
        rings.append(np.c_[x+r*a*signed(np.cos(theta),p),h+dy,z+r*b*signed(np.sin(theta),p)])
        colour.append(rgb(c)[None,:]*(light*rng.uniform(.94,1.085,count))[:,None])
    return skin(np.array(rings),np.array(colour))

def hammer(g):
    # Read the two profile tables, never the game script itself as code.
    source=(ROOT/'bryce/landmarks.gd').read_text().split('func _hammer()')[1].split('_store(')[0]
    beds=re.findall(r'_pillar\(top[^\[]*(\[\s+\[.*?\],?\s*\]),(\d+),([.0-9]+)\)',source,re.S)
    assert len(beds)==2
    for j,(shape,n,a) in enumerate(beds):
        piece=mass(ast.literal_eval(shape),int(n),230+j,float(a),.082)
        top=np.array([98.5,101.,-98.5])+([-4.95,0.,.82] if j else [0.,0.,0.])
        g.static(transform(piece,place(top)),end=4200)
        g.solid(top[None],2.9 if j else 4.31,0 if not j else -17.72,-44)
    g.pads.append((98.5,-98.5,13.))
    # Queen Victoria. The GNIS mark is on the side of the fluted crown.
    # The local high return lies three metres northwest of the pin.
    q=mass([(-33,6.4,7.6,-.4,.7,.73,'b05535'),(-24,5.6,7,0,.6,.55,'e58a4a'),
            (-21.6,5.2,6.3,.2,.4,.66,'c36136'),(-21.3,5.8,6.53,.1,.1,.59,'efa35c'),
            (-15.4,5.,6.,0.,-.2,.59,'d5733f'),(-14.6,4.,4.74,.15,-.4,.61,'cc5d33'),
            (-13.8,4.6,4.96,.3,-.42,.63,'f2aa66'),(-11.1,4,4.02,.78,-.7,.74,'ec9856'),
            (-10.,3.35,3.48,1,-1,.81,'efaa69'),(-8.,2.89,2.94,1.3,-1.31,.9,'efa965'),
            (-7.35,2.57,2.32,1.88,-1.51,.87,'df8b55'),(-6.4,2.6,2.41,1.93,-1.57,.75,'ffcd88'),
            (-5.61,2.16,2.29,2.22,-1.74,.75,'ffc676'),(-4.8,1.51,1.63,2.38,-1.89,.59,'ffc77d'),
            (-3.8,1.05,1.28,2.36,-1.76,.73,'da7545'),(-2.84,1.72,1.56,2.63,-1.5,.71,'f3b066'),
            (-1.72,1.51,1.42,2.4,-1.33,.71,'ec9a5c'),(-1.13,1.81,1.67,2.47,-1.2,.74,'fbba72'),
            (-.65,1.34,1.28,2.7,-1,.66,'ffcd89'),(0,.12,.1,2.98,-.86,.63,'ffe0a3')],42,344)
    g.static(transform(q,place([611.5,23.73,-248.55])),end=3350)
    g.pads.append((614.,-249.,10.8))
    g.solid([[612.,8.,-249.]],4.63,14.9,-14.6)
    g.solid([[613.,5.,-249.]],4.57,18.6,-19)

def lintel(g,mid,axis,width,depth,thick,spring,seed,palette,rough=.08):
    """Open rock span along an arbitrary horizontal chord. Return the same
    surface to the camera probe so flight can distinguish lip and opening."""
    rng=np.random.default_rng(seed)
    s=np.linspace(-1.,1.,69)
    t=np.linspace(0,2*np.pi,32,endpoint=False)
    x,z=axis=unit(np.array(axis))
    forward=np.array([x,0.,z]);side=np.array([-z,0.,x])
    up=np.array([0.,1.,0.])
    stretch=np.abs(s)**2.91
    lift=.22*np.sin(s*5.41)+.153*np.sin(s*9.3)
    centre=mid+s[:,None]*width*.5*forward+(.088*np.sin(6*s)*depth)[:,None]*side
    # Arch springs thicken downwards into the measured rock feet.
    centre+=(-spring*stretch+lift*thick*.53)[:,None]*up
    noise=1.+rough*(.27*np.sin(t*6)+.29*np.sin(t*3)+rng.uniform(-.65,.65,(len(s),len(t))))
    y=noise*(thick+stretch[:,None]*spring*1.34)*signed(np.cos(t),.62)
    b=noise*depth*(1.+stretch[:,None]*1.02)*signed(np.sin(t),.68)
    q=centre[:,None]+y[:,:,None]*up+b[:,:,None]*side
    c=np.stack(list(map(rgb,palette)))[np.clip(np.floor(1.72+1.74*y/thick),0,3).astype(int)]
    color=c*rng.uniform(.92,1.085,(len(s),len(t),1))
    piece=skin(q,color)
    g.openings.add(id(piece[0]))
    g.static(piece,end=3400)
    for end in (0,-1):
        pt=centre[end]
        g.pads.append((*pt[[0,2]],depth*1.79))
    return q

def amphitheater(g,p):
    hammer(g)
    rose=['963e27','bd5838','dd7240','ea9552']
    for j,(a,b,z,y,w) in enumerate([(194.1,206.7,110.8,31.6,1.),(193.2,207.4,101.6,27.15,.72)]):
        lintel(g,np.array([.5*(a+b),y,z]),[1.,0.],b-a,1.57*w,.91*w,1.12,418+j,rose)
        for x in (a,b):
            stem=[(-23.,4.65,5.6,.6,.1,.71,'a34b30'),(-6.,3.1,4.,0.,0.,.66,'bd5731'),
                   (-3.5,2.22,3.3,.0,.17,.82,'ad4726'),(-1.26,2.74,3.4,.0,.1,.76,'d26b42'),
                   (.88,2.2,3.,0.,0.,.76,'c55a34'),(5.,1.64,2.,.3,-.4,.79,'ea8855'),
                   (6.1,.15,.16,.2,.1,.63,'eda15c')]
            g.static(transform(mass(stem,24,int(x*9)),place([x,y,z])),end=1290)
            g.solid([[x,y,z]],1.93,5.9,-17.)
        g.pads.append((200.,z,8.8))
    for j,(z,y,w) in enumerate([(1504.,186.2,20.4),(1487.,184.73,14.9)]):
        lintel(g,np.array([101.,y,z]),[.02,1.],w,6.6,3.5,4.36,849+j,
               ['a6432c','d47645','ea9e5f','ffce86'])
    for j,z in enumerate([1478.,1494.3,1514.2]):
        beds=[(-39,12,8.1,0.,.1,.54,'b55734'),(-14,9.4,6.5,.3,.5,.59,'df8453'),
              (-9,7.1,4.21,.4,.35,.64,'c05739'),(-4,7.45,3.54,.5,.65,.72,'efa168'),
              (1.4,6.7,3.79,0.,.3,.64,'de8052'),(4.,6.,3.,0.,.3,.64,'ffc579'),
              (4.7,4.5,2.43,.24,.76,.66,'fbb779'),(5.24,.04,.05,.2,.5,.58,'ffd987')]
        g.static(transform(mass(beds,32,325+j),place([101.,186.37,z])),end=3540)
        g.solid([[101.,186.,z]],4.,5.,-30.)
        g.pads.append((101.,z,14.7))

def esc_span(g,mid,axis):
    # Escalante Natural Bridge. Trace the asymmetric intrados, thin
    # brow and heavier eastern spring in HOG321. The open passage must
    # stay visible through both faces, including on the flight camera.
    s=np.linspace(-1.,1.,109)
    t=np.linspace(0.,2.*np.pi,38,endpoint=False)
    theta=t[None,:]
    x,z=axis
    u=np.array([x,0.,z])
    v=np.array([-z,0.,x])
    l=24.63*s
    # The opening is cut into the lower half of a continuous bed. An
    # uneven drip line projects in front of the darker underside.
    d=np.minimum(1.,np.abs(s+.086)*1.32)
    root=smooth(.422,.943,d)
    seam=1.68*np.cos(s*3.91)+.26*np.sin(7.43*s)-1.68
    belly=1.38+.78*s+1.99*d**2+.58*root
    crest=-210.34+seam+.469*np.sin(13.*s)-1.17*s+root*6.39
    low=-213.14-6.39*d**1.682-1.79*s-.36*np.sin(9.*s+.48)
    thickness=.5*(crest-low)
    profile=signed(np.cos(theta),.639)
    cuts=(.083*np.sin(6.3*theta+2.7*s[:,None])+.05*np.cos(12.3*theta)
         +.115*np.sin(17.*s[:,None]+.36*np.cos(2.8*theta)))
    y=.5*(crest+low)[:,None]+profile*thickness[:,None]+cuts
    width=(3.47+belly)[:,None]*signed(np.sin(theta),.51)
    width*=1.-.091*np.sin(7.*theta+5.*s[:,None])-.042*np.cos(21.*s[:,None])
    width+=.35*np.sin(l[:,None]*1.07)+.139*np.cos(s[:,None]*39.14+1.8*theta)
    q=np.array([mid[0],0.,mid[1]])+l[:,None,None]*u+width[:,:,None]*v
    q[...,1]=y
    grain=.149*np.cos(6.4*theta+.514*s[:,None])+.076*np.sin(4.03*theta)
    streak=np.sin(l[:,None]*3.81+.17*y)+.87*np.sin(1.93*l[:,None]-.038*y)
    shade=(.796+.179*profile+grain)*(1.-.421*smooth(.816,1.516,streak))
    tint=rgb('c18860')[None,None,:]*shade[...,None]
    piece=skin(q,tint)
    g.openings.add(id(piece[0]))
    g.static(piece,end=3700)

def bridge(g,p):
    # The GNIS point sits on the gully floor. Move back eight metres
    # along the ray from the walking path to meet both opposing walls.
    centre=xy('ctr',targets()['Escalante Natural Bridge'][:2])
    axis=np.array([-.8747,-.4846])
    mid=centre+[-3.88,7.]
    esc_span(g,mid,axis)
    # The taller shoulder is to the east. Both feet run below the talus.
    for i in [-1,1]:
        q=mid+axis*(i*24.1)
        pier=mass([(-48,13.1,18.,0.,0.,.67,'9f4728'),(-25,11.1,14.7,.56,.4,.76,'ac4823'),
                   (-19,9.75,14.2,.69,.2,.64,'87432c'),(-12,8.47,13.21,.1,.6,.7,'8c4026'),
                   (-8.3,10.1,13.9,.2,.25,.74,'ae5934'),(-1,7.7,12.,0.,0.,.61,'be6137'),
                   (3.1,7.,10.2,0.,0.,.62,'bc5c36'),(5.5,5.66,9.31,0.,0.,.65,'d78b51'),
                   (6.8,.16,.14,0.,0.,.65,'e1995f')],36,i+333)
        pier[0][:,6:9]*=np.array([.969,1.184,1.265])
        g.static(transform(pier,place([q[0],-207.,q[1]],angle=.51)),end=3700)
        g.solid([[q[0],-207.,q[1]]],8.,6.6,-43.)
        g.pads.append((*q,15.))

def install(g,p):
    g.openings=set()
    if p.area.zone=='bry':amphitheater(g,p)
    else:bridge(g,p)

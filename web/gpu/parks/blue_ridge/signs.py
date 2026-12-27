"""Timber park signage and race-only festival dressing.
Lato outlines come from the licensed Black face in the game repository.
"""
from functools import lru_cache
import numpy as np
from fontTools.ttLib import TTFont
from fontTools.pens.basePen import BasePen
import shapely as sh

from geometry import grid, place, rgb
from survey import ROOT, unit
from places import Frame, UP, PI, gable, bench, pad
from roads import band, bollards

FACE=TTFont(ROOT/'Lato-Black.ttf')
GLYPHS=FACE.getGlyphSet()
CMAP=FACE.getBestCmap()
HEIGHT=FACE['OS/2'].sCapHeight


class Ink(BasePen):
    def __init__(self):
        super().__init__(GLYPHS)
        self.rings=[]

    def _moveTo(self,p): self.ink=[np.array(p)]
    def _lineTo(self,p): self.ink.append(np.array(p))
    def _qCurveToOne(self,q,b):
        p=self.ink[-1]
        for t in [.25,.5,.75,1.]:
            self.ink.append(p*(1-t)**2+2*t*(1-t)*np.array(q)+t*t*np.array(b))
    def _closePath(self):
        if len(self.ink)>2:self.rings.append(sh.Polygon(self.ink))


@lru_cache
def letter(c):
    glyph=GLYPHS[CMAP[ord(c)]]
    pen=Ink()
    glyph.draw(pen)
    shape=sh.Polygon()
    for ring in pen.rings:shape=shape.symmetric_difference(ring.buffer(0))
    piece=sh.constrained_delaunay_triangles(shape)
    return sh.get_coordinates(piece).reshape(-1,4,2)[:,:3].reshape(-1,2)/HEIGHT,glyph.width/HEIGHT


def label(f,text,x,y,z,height,limit,shade='ffdf9c',mode=0,end=208):
    shapes=[]
    length=0
    for c in text:
        p,w=letter(c)
        shapes.append(p+[length,0])
        length+=w+.049
    px=np.vstack(shapes)
    h=min(height,limit/length)
    pos=f.p((px[:,0]-length*.5)*h+x,(px[:,1]-.5)*h+y,z)
    v=np.ones((len(px),13),'f')
    v[:,:3]=pos
    v[:,3:6]=f.ez
    v[:,6:9]=rgb(shade)
    v[:,12]=10
    f.g.static((v,np.arange(len(px),dtype='<u4')),mode=mode,end=end)


def plaque(f,name,note='',rise=1.48,width=3.97):
    w=width
    h=1.15 if note else .81
    for x in (-w*.33,w*.33):
        f.box(x,rise*.41,0,.168,rise+1.4,.178,'754320',end=426)
        f.box(x,rise+h*.5+.061,0,.24,.113,.252,'bf8c59',end=142)
        f.edge(x,0,0,.17,rise+.37)
    f.box(0,rise,0,w+.08,h,.193,'5b321d',end=530)
    f.box(0,rise,.11,w-.136,h-.132,.059,'224840',end=493)
    for sign in [-1,1]:
        f.box(0,rise+sign*(h*.5-.068),.145,w-.08,.047,.031,'d7ac68',end=291)
        f.box(sign*(w*.5-.062),rise,.145,.037,h-.102,.031,'d7ac68',end=290)
    label(f,name.upper(),0,rise+.143*bool(note),.159,.324,w-.52)
    if note:label(f,note,0,rise-.249,.16,.163,w-.66,'e5bf7e')
    f.g.pads.append((f.o[0],f.o[2],w*.72+.75))


def flags(f,width,h):
    # Seven scalloped felt pennants with a folded hem.
    a=np.linspace(-1,1,65)
    y=h-.61*(1-a*a)
    f.post((a[:-1]*width,y[:-1],0),(a[1:]*width,y[1:],0),.052,'55331f',end=186,mode=1)
    for i,shade in enumerate(['c94321','137572','efb72b','f2dcad','ab331d','23605d','e8ac21']):
        center=(i-3)*.242
        x=np.linspace(center-.097,center+.097,7)
        y=h-.61*(1-x*x)
        panels=[]
        for t in (0,.08,.88,.998):
            w=(x*(1-t)+center*t)*width
            panels.append(f.p(w,y-.84*t,.05*np.cos(np.arange(7)+i)+t*.24))
        f.g.static(grid(np.array(panels),shade,9),mode=1,end=243)
        f.post((x[0]*width,y[0]-.035,.09),(x[-1]*width,y[-1]-.035,.09),.038,'ffcb78',end=125,mode=1)

def arch(g,r,d,finish,venue):
    f=Frame(g,r.pos(d),r.bearing(d))
    w=r.half+.48
    for sign in (-1,1):
        x=sign*w
        f.box(x,1.96,0,.59,6.79,.67,'6c3c22',mode=1)
        f.box(x,.14,0,.98,1.78,1.03,'7b6250',5,mode=1)
        for y in (.88,1.16,4.28,4.89,5.22):
            f.box(x,y,0,.694,.139,.761,'c98e4a',mode=1)
        f.post((x,3.25,0),(x-sign*1.31,4.82,0),.256,'965227',mode=1)
        x-=.78*sign
        f.box(x,4.56,.62,.087,1.46,.099,'63381f',mode=1)
        f.box(x,3.89,.62,.36,.56,.384,'ffba42',15,mode=1)
        for h in (3.57,4.18):f.box(x,h,.62,.451,.099,.461,'354131',mode=1)
        for dx in (-.16,.16):f.box(x+dx,3.87,.822,.04,.56,.043,'49301d',mode=1)
    f.box(0,5.13,0,2*w+1.16,1.36,.744,'9a552b',mode=1)
    f.box(0,5.16,.381,w*1.77,1.138,.12,'173d38',mode=1)
    for h in (4.596,5.73):f.box(0,h,.476,w*1.78,.052,.057,'e3b064',mode=1)
    label(f,'PARKBOUND',0,5.289,.472,.568,w*1.52,'ffe6a0',mode=1)
    label(f,venue.upper(),0,4.788,.472,.165,2*w-.83,'f8b44b',mode=1)
    gable(f,w*2+.8,1.07,5.83,.36,'2c5a50',eave=.3,mode=1)
    # Wood-carved sunrise and three forest peaks.
    a=np.linspace(0,PI,41)
    edge=f.p(np.cos(a)*1.09,6.01+np.sin(a)*1.05,.89)
    g.static(grid(np.stack([f.p(np.cos(a)*1.09,6.01,.89),edge]),'fa9d32',9),mode=1)
    for off,h,tone,z in [(.36,.59,'16524e',.92),(-.33,.74,'245f53',.961),(.17,.42,'39836b',.985)]:
        t=f.p(np.linspace(-.72,.72,7)+off,5.91,z)
        u=t.copy()
        u[:,1]+=np.array([.005,.16,.54,1,.62,.28,.005])*h
        g.static(grid(np.stack([t,u]),tone,9),mode=1)
    if finish or r.loop:
        for col in range(2):
            xs=np.linspace(-r.half,r.half,27)
            for j in range(26):
                band(g,r,d+(col-1)*.32,d+col*.32,xs[j:j+2],[.044,.044],
                     'f7d9aa' if (j+col)%2 else '252933',16,mode=1,limit=231)
    else:band(g,r,d-.17,d+.17,[-r.half,r.half],[.044,.044],'ffe3b2',16,mode=1)
    g.pads.append((f.o[0],f.o[2],w+2.))


def raceway(g,t):
    if not t.race:return
    r,start,finish,_=t.race
    arch(g,r,start,False,t.title)
    if not r.loop:arch(g,r,finish,True,t.title)
    span=r.axis[-1] if r.loop else finish-start
    # Use fixed spacing in survey metres. Keep the tunnel and the viaduct
    # open overhead so the two signature vistas still read during a race.
    for s in np.arange(62,span,221):
        d=(start+s)%r.axis[-1]
        i=np.searchsorted(r.axis,d)
        if np.any(r.structure[max(0,i-24):i+24]):continue
        f=Frame(g,r.pos(d),r.bearing(d))
        w=r.half+.55
        f.box([-w,w],1.72,0,.149,6.65,.151,'754222',mode=1,end=240)
        for y in (3.36,4.32,4.94):
            f.box([-w,w],y,0,.176,.163,.176,'e39e44',mode=1,end=239)
        flags(f,w,4.79)
    yaw=np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1]))
    for s in np.arange(9,span-16,9.6):
        d=(start+s)%r.axis[-1]
        i=np.searchsorted(r.axis,d)
        if i<35 or i>=len(r.axis)-35 or r.structure[i]==2:continue
        delta=yaw[i+34]-yaw[i-34]
        if abs(delta)<(.17 if r.loop else .157):continue
        turn=np.sign(delta)
        f=Frame(g,r.pos(d,-turn*(r.width[i]+.22)),r.bearing(d)-.25*turn)
        f.box(0,.39,0,.143,2.67,.132,'603519',mode=1,end=163)
        f.box(0,1.48,0,1.37,.92,.13,'223836',mode=1,end=182)
        for sign in (-1,1):
            x=sign*.309
            for k in (-1,1):
                f.post((x-.169*turn,.338*k+1.48,.09),(x+.156*turn,1.48,.09),.157,
                        'ffb532',kind=9,mode=1,end=174)


GUIDES={
 'ridge':[
    (8194,1,'Skyline Drive','SHENANDOAH'),
    (8986,1,'Marys Rock Tunnel','Keep your line'),
    (9336,-1,'Tunnel Overlook','Turnout ahead'),
    (10141,-1,'Buck Hollow','Overlook'),
    (10467,-1,'Hazel Mountain','Overlook'),
    (13795,-1,'Pinnacles','Overlook'),
    (14900,1,'Skyline Drive','South to Skyland'),
    (22464,-1,'Thorofare','Overlook'),(26917,1,'Skyland','South ridge')],
 'peaks':[(63,-1,'Peaks of Otter','Lodge and restaurant'),(191,-1,'Abbott Lake','Lodge plaza'),
          (528,-1,'Flat Top','Trail junction'),(673,-1,'Campground','Woodland trail'),
          (1200,-1,'Abbott Lake','West meadow')],
 'linn':[(8200,1,'Pilot Ridge','BLUE RIDGE PARKWAY'),(10020,1,'Rough Ridge','Trailhead'),
         (10724,-1,'Wilson Creek','Blue Ridge Parkway'),(12033,1,'Linn Cove Viaduct','Grandfather Mountain'),
         (12604,1,'Visitor Center','Linn Cove'),(13111,-1,'Stack Rock Creek','Blue Ridge Parkway'),
         (14093,1,'Beacon Heights','Trailhead')],
 'sugar':[(96,1,'Fighting Creek','Nature Trail'),(506,1,'John Ownby','Historic cabin'),(1157,1,'Sugarlands','Visitor Center')],
 'fork':[(187,1,'Roaring Fork','Motor Nature Trail'),(642,1,'Overlook 1','Turnout ahead'),
         (1768,1,'Overlook 3','Turnout ahead'),(2570,1,'Trillium Gap','Grotto Falls trail'),
         (4668,1,'Jim Bales Place','Historic area'),(5120,-1,'Ephraim Bales','Historic area'),
         (5824,1,'Reagan Place','Tub mill')],
 'cove':[(71,1,'Cades Cove','Loop Road'),(171,1,'Orientation','Information shelter'),
         (1864,1,'John Oliver','Cabin trail'),(4648,1,'Hyatt Lane','Valley crossing'),
         (5980,-1,'Native Plant','Overlook'),(8935,1,'Cable Mill','Historic area'),
         (12920,1,'Bunting Branch','Overlook'),(14555,1,'Lone Grove','Overlook')]}


def guideposts(g,p):
    r=p.area.main
    for d,sgn,text,detail in GUIDES[p.area.name]:
        if d>r.axis[-1]:continue
        angle=r.bearing(d)
        size=2.4 if r.half<3. else 3.58
        q=r.pos(d,(r.half+size*.54)*sgn)
        f=Frame(g,q,angle+.18*sgn)
        plaque(f,text,detail,1.29 if size<3 else 1.57,size)
    for r in p.area.roads:
        if getattr(r,'is_bay',False):
            if r.name in ('Orientation shelter','Cabin approach'):continue
            s=r.axis[-1]*.50
            q=r.pos(s,-r.half-.8)
            f=Frame(g,q,r.bearing(s)+PI*.5)
            bench(f)
            g.pads.append((q[0],q[2],3.4))
        if r.name=='Summit rocks':
            # A low summit marker ahead of the visitor, clear of the
            # northward lake sightline. Keep its posts outside the trail.
            s=22.7
            q=r.pos(s,2.54)
            plaque(Frame(g,q,-.24),'Sharp Top','Abbott Lake   •   N',1.11,1.86)
            continue
        if r.name=='Cataract Falls':
            # TS194 is a junction. The recorded Cataract path stops here.
            s=r.axis[-1]-18.
            q=r.pos(s,-r.half-1.92)
            plaque(Frame(g,q,r.bearing(s)+PI+.15),'Fighting Creek','Back to the loop',1.28,2.84)
        name={'Cataract Falls':'Cataract Falls','Trillium Gap':'Grotto Falls','Johnson Farm':'Johnson Farm',
              'Tanawha Trail':'Tanawha Trail','Viaduct trail':'Linn Cove','John Oliver':'John Oliver Cabin',
              'Cable Mill':'Cable Mill','Millrace path':'Millrace','Sugarlands':'Fighting Creek',
              'Visitor center':'Linn Cove','Lodge lane':'Abbott Lake','descent':'Fallingwater'}.get(r.name)
        if name:
            s=12. if r.name!='descent' else 5620.
            q=r.pos(s,r.half+1.72)
            plaque(Frame(g,q,r.bearing(s)+.24),name,'',1.24,2.66)


def parapets(g,p):
    """Leave turnout openings, trail ties and bridge abutments accessible."""
    from scipy.spatial import cKDTree
    for r in p.area.roads:
        bay=getattr(r,'is_bay',False)
        if r.name not in ('tunnel','viaduct','fork','descent') and not bay:continue
        if r.name in ('Cabin approach','Orientation shelter'):continue
        others=[x for x in p.area.roads if x!=r]
        joins=cKDTree(np.vstack([o.p for o in others]))
        for side in ([-1] if bay else [-1,1]):
            s=np.arange(r.axis[0]+1,r.axis[-1],2.6)
            x=side*(r.half+.53)
            lip=r.pos(s,x)
            ground=r.pos(s,x+side*7.5)
            drop=lip[:,1]-p.field(ground[:,0],ground[:,2])
            allowed=(np.interp(s,r.axis,r.structure)==0)&(joins.query(lip[:,[0,2]])[0]>6.85)
            for start,end,kind in r.spans:
                allowed&=(s<start-2)|(s>end+2)
            if bay:allowed&=(s>18)&(s<r.axis[-1]-18)
            else:
                from scipy.ndimage import uniform_filter1d
                allowed&=uniform_filter1d(drop,7)>(1.34 if r.name=='viaduct' else 1.62)
            breaks=np.diff(np.r_[0,allowed,0].astype(int))
            for start,end in zip(np.flatnonzero(breaks==1),np.flatnonzero(breaks==-1)):
                if end-start<5:continue
                a,b=s[start],s[end-1]
                stone=r.name=='tunnel' or bay
                if stone:
                    h=.61 if bay else .72
                    for sign in (-1,1):
                        lip=x+sign*.233
                        band(g,r,a,b,[lip,lip],[-1.72,h],'817763',5,limit=460)
                    band(g,r,a,b,[x-.237,x+.237],[h,h],'c3ae84',5,limit=460)
                    q=np.linspace(a,b,max(3,int((b-a)/1.25)))
                    yaw=np.interp(q,r.axis,np.unwrap(np.arctan2(r.forward[:,0],-r.forward[:,1])))
                    g.box(r.pos(q,x,h+.056),[.56,.11,1.221],'b5a582',yaw,5,end=188)
                    g.box(r.pos(q[::4],x,.36),[.65,1.1,.73],'93856b',yaw[::4],5,end=199)
                    g.solid(r.pos(np.arange(a,b,.65),x),.33,h)
                else:
                    band(g,r,a,b,[x-.1,x+.1],[.743,.743],'b48252',8,limit=468)
                    for sign in (-1,1):
                        lip=x+sign*.099
                        band(g,r,a,b,[lip,lip],[.52,.747],'764525',8,limit=428)
                    bollards(g,r,a,b,x,.166,.826,3.14,'66381f',8)

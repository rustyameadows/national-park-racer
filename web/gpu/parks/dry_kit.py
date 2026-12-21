"""Shared miniature kit packaging, native grasses and dry brush.
Use the Skull Rock atlas for leaf groups, with separate metre-scale stems.
"""
import sys,random
from pathlib import Path
import numpy as np
from blocks import vertex
SKULL=Path(__file__).resolve().parent/'skull'
sys.path.insert(0,str(SKULL/'src'))
from craft import Model,face,norm,tangent,cross,X,Y,Z,O,rgb,sin,cos,pi
from canopy import card,plant


class Kit:
    def __init__(self):
        self.meshes,self.lods={},{}
        self.v,self.f=[],[]
        self.vertex,self.offset=0,0
    def add(self,name,kind,shapes,ends):
        assert name not in self.meshes
        records=[]
        for (p,t,n,c,uv) in shapes:
            a,f=vertex((p,n,c,uv,t),kind)
            assert int(f.max())<len(a) and np.isfinite(p).all()
            records.append([len(f),self.offset,self.vertex])
            self.offset+=len(f);self.vertex+=len(a)
            self.v.append(a);self.f.append(f)
        self.meshes[name]=records
        self.lods[name]=ends
        assert len(records)==len(ends),name
    def family(self,key,kind,factory,n,ends):
        for i in range(n):self.add(key+str(i),kind,(factory(i,l)for l in range(len(ends))),ends)

def stem(m,a,b,w,c):
    along=b-a
    q,d=tangent(along)
    for tangent0 in (q,d):
        m.quad([a-w*tangent0,a+w*tangent0,b+w*.44*tangent0,b-w*.44*tangent0],
               norm(cross(tangent0,along)),c,.15)

def blade(m,a,axis,w,high,bend,col,shade=.76):
    side=norm(cross(Y,axis))*w
    up=norm(axis*high+Y*.59)
    b=a+axis*bend*.38+Y*high*.75
    t=a+axis*bend+Y*high
    k=len(m.p)
    for pt,c in [(a-side,.4),(a+side,.4),(b-side*.8,shade),(b+side*.8,shade),(t,1.)]:
        m.point(pt,up,col*c,.52,(0.,c))
    m.strip(k,k+1,k+3,k+2)
    m.f.append((k+2,k+3,k+4))

def grasses(seed,lod):
    m=Model()
    u=random.Random(7211+seed*683).uniform
    for j in range([64,20,6][lod]):
        d=face(j*2.399+u(-.2,.2))
        c=rgb(['dec179','f5d88d','b1b26a','da9949'][(j+seed)%4])
        reach=u(.026,.438)
        height=u(.39,.753)-.47*reach
        o=d*reach*.262-Y*.06
        blade(m,o,d,[.009,.019,.044][lod],height,reach,c*u(.78,1.16))
        if not lod and j%5==0:
            # The airy seed heads are attached to the long culms.
            a=o+Y*height+d*reach
            for v in (-1,0,1):
                delta=norm(d+face(j+v)*v*.49+Y*1.43)*u(.065,.14)
                stem(m,a,a+delta,.0036,rgb('d1b064'))
                m.oval(a+delta,[.005,.019,.005],rgb('f4d186'),.55,sides=4,segments=3)
    return m.output()

# Order follows the instance catalogue. Branch angles produce different
# low, open, silvery and woody profiles even at the same nominal size.
BRUSH=[
    ('a29e68','79804a','5e593c','eccc7c'),('9bb09a','828c77','586849','cbd3a4'),
    ('706e39','9b953c','43452e','e8c86f'),('cab778','b69859','967043','ffdc88')]
def sprig(seed,lod):
    m=Model()
    r=random.Random(54+seed*773)
    u=r.uniform
    colors=list(map(rgb,BRUSH[seed]))
    n=[22,12,8,4][lod]
    for j in range(n):
        a=j*2.39996+seed*.36
        d=face(a)
        w=face(a+pi/2)
        level=(j+.7)/n
        h=1.-level*.624
        c=colors[j%3]*u(.84,1.16)
        base=-Y*.084+d*.04
        tip=d*(.727*level)+Y*(h*u(.82,.94))
        if lod<2:
            mid=(base+tip)*.412+d*.06
            if lod==0:
                m.tube([base,mid,tip],[.018,.012,.002],rgb('684731'),.083,4)
            else:stem(m,base,tip,.024,rgb('72523c'))
        for k in range([4,2,1,1][lod]):
            c0=c*u(.89,1.13)
            start=.26+u(.016,.37) if lod<2 else .1 if lod==2 else .0
            q=base+(tip-base)*start
            scale=[.49,.56,.745,.791][lod]
            angle=a+u(-.8,.8)
            side=face(angle+pi*.5)*scale*[.32,.485,.526,.714][lod]
            height=tip-q+d*.17+w*(.11*k-.117)+Y*(.03+.12*(seed==1))
            card(m,q,side,height,c0,u(-.47,.47),r.choice((0,2,4,6) if seed>1 else (1,3,5,7)),.42)
            if lod==0 and k==0 and seed in (0,2,3):
                for t in (0.,1.,-1.):
                    b=tip+w*t*u(.01,.065)+d*.043
                    top=b+Y*.076
                    stem(m,tip,top,.004,c0)
                    for g in range(4):
                        f=face(g*pi*.5)
                        m.plate(top+f*.011,f*.013,norm(cross(f,Y)+Y*.65)*.009,colors[3],.72)
    return m.output()

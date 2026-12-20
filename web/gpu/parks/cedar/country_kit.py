"""The canyon road kit. Metre assets, local +Y up.

The miniature uses the same leaf atlas, chamfer tools and three herb meshes
as the other desert, but a separate plant community, talus, and road kit.
"""
import sys, os, random, json, math
from pathlib import Path
import numpy as np
from measure import HERE,CACHE
from outcrops import index,PARTS
from blocks import store,save,vertex,bytes_on_disk
SKULL=HERE.parent/'skull'
sys.path.insert(0,str(SKULL/'src'))
from craft import Model,face,norm,tangent,cross,X,Y,Z,O,rgb,sin,cos,pi
from canopy import card,plant
import mesa_signs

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

def juniper(seed,lod):
    # Twisted split trunk, burnished dead limbs above the live crown,
    # low asymmetric limbs undercut by the wind on Cedar Mesa.
    m=Model()
    r=random.Random(312+seed*561)
    u=r.uniform
    bark=rgb('78503b')
    twig=rgb('b29976')
    fresh=rgb(['526838','46593c','597147'][seed])
    shadow=rgb('394632')
    if lod==3:
        for i in range(7):
            d=face(2.399*i)
            card(m,-Y*.209+d*.16,face(2.399*i+1.57)*1.23,d*1.08+Y*(3.3-.242*i),fresh,0.,1+(i%2)*4,.366)
        return m.output()
    axis=face(seed*1.83+.38)
    root=-Y*.32
    knot=axis*.166+Y*.63
    middle=knot-.3*axis+Y*.488
    if lod<=1:
        m.tube([root,axis*.05,knot,middle,middle+.21*axis+Y*1.2],[.228,.183,.155,.094,.026],bark,.087,[10,6][lod],True)
        if not lod:
            for j in range(7):
                d=face(j*2.399)
                m.tube([knot+d*.084,Y*.11+d*.171,d*.514-Y*.061,d*.83-Y*.113],
                      [.055,.089,.034,.009],bark*u(.82,1.44),.083,5)
    ends=[]
    for j in range(12):
        p=j/12
        d=face(2.399*j+.46*seed+u(-.13,.13))
        side=face(2.399*j+1.57+.46*seed)
        start=knot if j>5 else middle
        tip=Y*(2.94-1.8*p+u(-.15,.22))+d*(.36+p*1.29)+axis*(.1+seed*.125)
        knee=(start+tip)*.5-Y*.287+side*u(-.14,.13)
        bent=.49*knee+.51*tip+d*.101
        dead=seed==2 and j in (0,3,9) or seed==0 and j==7
        if lod<2:
            m.tube([start,knee,bent,tip],[.085,.06,.037,.014],twig if dead else bark,.083,[7,4][lod])
        for k in (-1,1,0):
            o=tip if k==0 else bent+side*.4*k+d*.172+Y*u(.016,.331)
            if not lod:
                fork=tip+side*(k*.287)+Y*u(.174,.621)
                m.tube([knee,bent,o,fork],[.049,.033,.02,.004],twig if dead else bark,.097,4)
            ends.append((o,dead,d))
    for idx,(tip,dead,d) in enumerate(ends):
        if dead or lod==2 and idx%3:continue
        tint=(fresh if tip[1]>1.21 else shadow)*u(.76,1.23)
        for j in range([14,6,3][lod]):
            a=2.399*j+idx
            f=face(a)
            s=[.48,.56,.82][lod]
            o=tip-Y*s*.65+f*u(.013,.34)
            h=Y*s*u(1.06,1.81)+f*.297+d*.102
            card(m,o,face(a+1.57)*.879*s,h,tint*u(.87,1.22),u(-.38,.38),r.choice([1,2,4,5,7]),.417)
    return m.output()

def block(seed,lod):
    """Split, jointed sandstone plates, with a lower shadow ledge."""
    m=Model()
    r=random.Random(seed*7001+425)
    u=r.uniform
    outline=[(-.47,-.32),(-.32,-.5),(.264,-.489),(.484,-.353),(.476,.243),(.35,.481),(-.276,.482),(-.5,.367)]
    c=rgb(['aa4e34','ad543b','9c452e','ba6242','c77049','b75834','da7e52','953f2c'][seed%8])
    slope=u(-.49,.49)
    q=[(x+u(-.119,.119),z+u(-.096,.096))for x,z in outline]
    knobs=[u(-.119,.092)for _ in q]
    if lod==0:profile=[(-.969,.629),(-.061,.983),(.28,1.),(.35,.909),(.398,.989),(.752,.938),(.898,.78),(1.,.51)]
    elif lod==1:profile=[(-.938,.7),(.13,.994),(.76,.93),(.955,.59)]
    elif lod==2:profile=[(-.917,.685),(.583,.98),(.93,.64)]
    else:profile=[(-.84,.853),(.182,1.),(.784,.559)]
    sides=[0,2,3,5,6]if lod>1 else list(range(8))
    n=len(sides)
    layers=[]
    for y,d in profile:
        row=[]
        for k in sides:
            x,z=q[k]
            offset=u(-.024,.024)
            point=np.array([x*d+offset+.102*y*(seed%2-.5),y+knobs[k]+slope*z+.099*x,z*d+offset])
            row.append(point)
        layers.append(row)
    for j in range(len(profile)-1):
        front,back=layers[j:j+2]
        for k in range(n):
            a,b,t,d=front[k-1],front[k],back[k],back[k-1]
            axis=norm(cross(d-a,b-a))
            shade=(.67+profile[j][0]*.392)*u(.846,1.225)
            if j==2 and lod==0:shade*=.621
            start=len(m.p)
            for p in [a,d,t,b]:
                m.point(p,norm(.77*axis+.23*norm(p-Y*.35)),c*shade,.133,(p[0],p[2]))
            m.strip(start,start+1,start+2,start+3)
    cap=layers[-1]
    o=sum(cap)/n+Y*.008
    for k in range(n):
        p,q0=cap[k],cap[k-1]
        start=len(m.p);normal=norm(cross(p-o,q0-o))
        for pt in [o,p,q0]:m.point(pt,normal,c*u(1.01,1.18),.1,(pt[0],pt[2]))
        m.f.append((start,start+1,start+2))
    return m.output()

def gravel(seed,lod):
    m=Model()
    u=random.Random(1723+seed).uniform
    for j in range([16,6,3][lod]):
        o=face(j*2.4)*u(0,.382)-Y*.012
        a=face(u(0,pi))
        b=cross(a,Y)
        r=u(.021,.085)
        tint=rgb(['e49f75','be764e','ae583a','86412f','f7c39b'][j%5])
        q=[o+a*r*.72,o+b*r*.539,o-a*r*.69,o-b*r*.51]
        tip=o+b*r*.16+Y*r*.568
        start=len(m.p)
        for p in q:m.point(p,norm(p-o+Y*r*.34),tint*.66,.47,(0,0))
        m.point(tip,Y,tint*1.18,.47,(0,0))
        for k in range(4):m.f.append((start+4,start+k,start+(k-1)%4))
    return m.output()

def build():
    kit=Kit()
    kit.family('ledge',58,block,8,[26,93,206,506])
    kit.family('shingle',41,gravel,4,[9,21,51])
    kit.family('rice',35,grasses,3,[9,28,76])
    kit.family('scrub',35,sprig,4,[14,42,116,239])
    kit.family('cedar',35,juniper,3,[28,79,198,516])
    for key,ends in (('yucca',[19,51,129]),('pear',[13,34,91]),('bloom',[13,27,68])):
        kit.add(key,35,[plant(key,l)for l in range(3)],ends)
    print_sheet=mesa_signs.library(kit)
    files=dict(inscriptions=store(print_sheet),vb=store(np.vstack(kit.v),predict=True),ib=store(np.hstack(kit.f),predict=True),
               leaves=store(np.fromfile(SKULL/'paint/leaves.png','u1')))
    print('Library',len(kit.meshes),kit.vertex,kit.offset//3,round(bytes_on_disk(files)/1e6,2),'MB')
    return dict(version=1,code='VOGS',meshes=kit.meshes,lods=kit.lods,files=files)

def sky():
    import io
    from PIL import Image
    width=4608
    light=np.fromfile(CACHE/'cumulus.bin','u1').reshape(width//4,width,3)
    out=io.BytesIO()
    Image.fromarray(light).save(out,format='PNG')
    return store(np.frombuffer(out.getvalue(),'u1'))

def write(quick=False):
    f=CACHE/'kit.json'
    if not f.is_file()or not quick:f.write_text(json.dumps(build(),separators=(',',':')))
    kit=json.loads(f.read_text())
    kit['files']['sky']=sky()
    kit['files']['fractures']=store(np.fromfile(CACHE/'flake.png','u1'))
    kit['files']['landform']=store(np.fromfile(CACHE/'landform.webp','u1'))
    kit['heights']=json.loads((CACHE/'sheets.json').read_text())
    kit['towers']=index()
    for name in ('dugway','muley','skyline'):
        slab=PARTS/(name+'.json')
        if slab.is_file():kit['towers'].append(json.loads(slab.read_text()))
    save('VOGS-kit',kit)
    save('VOGS-stands',dict(version=1,code='VOGS',sites=[],
                            fixtures=mesa_signs.anchors(),
                            clasts=store(np.load(CACHE/'clasts.npy'),predict=True),
                            crowns=store(np.load(CACHE/'brush.npy'),predict=True)))
    print('Published',len(kit['heights']),'cuts',len(kit['towers']),'landmarks')
if __name__=='__main__':write('--pack' in sys.argv)

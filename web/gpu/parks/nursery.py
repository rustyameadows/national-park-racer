"""The regional kit. Metre meshes with a common pivot and nested detail levels.

Reuse the trail scenes' woodland floor, the hand-shaped rocks and Skull Rock
plants. Trees have new crowns with persistent branch silhouettes. All poses are supplied by the streaming terrain worker.
"""
import os,sys,math,json,random
from pathlib import Path
import numpy as np
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parent/'build'))
from blocks import store,save,vertex,bytes_on_disk
from scene_data import Scene
sys.path.insert(0,str(HERE/'skull'/'src'))
from craft import Model,face,tangent,unit,norm,X,Y,Z,O,rgb,cos,sin,pi,cross,rot
from granite import Stone
from form import normals, surface_details
from quartz import geology
import stone_caps,mission,spring,quarters,gables,waysides
import faces as granite_faces
import cottonwood
import grama,monoliths,tors,ranch,intersection,hidden_valley,queen,campgrounds,facilities,programs,desks,park_signs,blackrock,blackrock_signs,blackrock_loop,blackrock_yard,blackrock_plants
import sequoia,solduc,span,twin,dickey,entrance,glacier,ridge,teddybear,canopy,forest,yucca,wilds,arroyo,headlands,wawona,prospect
# 34 granite, 35 Mojave plant, 36 conifer / maple, 37 herb layer,
# 38 log or timber, 39 distant canopy, 40 low rock and gravel, 41 succulent

def tufts(seed,detail,palette):
    m=Model();r=random.Random(seed*823);u=r.uniform
    colors=[rgb(stone) for stone in palette]
    for i in range([58,19,5][detail]):
        d=face(i*2.399)
        side=face(i*2.399+1.571)
        o=d*u(.0,.321)-Y*.051
        a=o+Y*u(.152,.471)+d*u(.036,.191)
        b=a+d*u(.04,.186)+Y*u(-.09,.16)
        c=colors[i%len(colors)]*u(.78,1.21)
        w=side*u(.009,.021)*(1+detail*.66)
        start=len(m.p)
        for p,t,h in [(o-w,.316,0),(o+w,.426,0),(a-w*.48,.921,1),(a+w*.48,.92,1),(b,1.17,1)]:
            m.point(p,norm(d*.417+Y),c*t,.271,(.5,h))
        m.strip(start,start+1,start+3,start+2)
        m.f.append([start+2,start+3,start+4])
        if detail==0 and i%7==0:
            m.tube([b,b+Y*.049+d*.111],[.012,.0012],rgb('f7d496'),.59,4)
    return m.output()

def stump(lod,prone):
    m=Model();r=random.Random(1207);u=r.uniform
    sides=[21,12,6][lod];w=.429 if prone else .383
    tilt=.365*X if prone else .034*Z
    height=4.38 if prone else 1.21
    origin=-Y*.31
    trunk=rgb('6e442b')
    m.tube([origin,O,Y*.57,Y*(height*.65),Y*height],[w*1.4,w*1.18,w,w*.919,w*.802],trunk,.083,sides,True)
    for i in range(4 if lod else 8):
        d=face(i*2.399);tip=d*u(.54,.72)-Y*u(.12,.34)
        m.tube([Y*u(.29,.71),d*.44+Y*.13,tip],[.18,.135,.057],trunk*u(.74,1.16),.079,6-lod)
    if prone:
        for i in range(3,11):
            a=Y*i*.365
            d=face(i*2.7)
            m.tube([a,a+d*u(.51,.694)+Y*.28],[.113,.052],trunk,.091,5-lod,True)
    else:
        for i in range(13):
            d=face(i*2.413)
            p=Y*height+d*w*.72
            m.tube([p-Y*.09,p+d*.055+Y*u(.04,.248)],[.087,.012],rgb('916241'),.122,4)
    moss=rgb('798728')
    if lod!=2:
        for i in range(16):
            d=face(i*2.039)
            p=Y*u(.083,height)+d*w
            m.oval(p,[.185,.311,.194] if prone else [.147,.103,.166],moss*u(.66,1.25),.364,None,7-lod*3,5-lod*2)
    if not lod:
        for i in range(9):
            d=face(.17*i+1.8);h=.427+i*.055
            m.oval(Y*h+d*.437,[.114,.018,.093],rgb('d29964')*u(.84,1.23),.44,None,8,4)
    p,f,n,c,t=m.output()
    if prone:
        p=p[:,[1,0,2]]*[1,-1,1]+[-2.17,.365,0]
        n=n[:,[1,0,2]]*[1,-1,1]
    return p,f,n,c,t

def flotsam(shape,lod):
    """Bleached spruces on the cobble berm. Local X follows the grain."""
    m=Model();r=random.Random(7219+shape*31);u=r.uniform
    ivory=rgb(('c2ae8e','ad9c89','b8aa9a')[shape])
    core=rgb('866a55')
    w=(.286,.339,.237)[shape]
    def center(t):
        return X*t+Y*(w+.064+.079*cos(1.42*t+shape))+Z*(.093*sin(1.73*t+shape))
    def ray(t):
        return Y*cos(t)+Z*sin(t)
    def size(t):
        return w*(1.-.079*t+.079*sin(2.2*t+shape)+.38*max(0.,-1.68-t))
    # Taper with a ragged, delaminated end. Kinds share the same support
    # and collision model as the rain forest logs.
    ts=[-2.28,-2.04,-1.67,-1.,-.31,.54,1.11,1.81,2.04]
    edge=ts if lod==0 else [-2.28,-1.73,-.45,.82,2.04] if lod==1 else [-2.28,-1.57,2.04]
    m.tube([center(t)for t in edge],[size(t)for t in edge],ivory,.156,[19,11,6][lod],True)
    for j in range(14):
        theta=2.399*j+shape;d=ray(theta)
        a=-1.84+.239*j+u(-.097,.097)
        h=size(a)
        b=center(a)+d*h*.73
        v=u(.073,.217)
        length=u(.085,.46)
        if j%4 or shape==1:
            if lod<2:
                e=u(1.032,1.37)
                m.tube([b,b+d*(h*.33)+X*.09,b+d*h*.72+X*length],[h*.284,h*.203,.02],ivory*e,.134,6-lod,True)
        else:
            path=[b,b+d*h*.57+X*.16,b+d*h*(1+v)+X*length]
            m.tube(path,[h*.476,h*.369,h*.224],ivory*.9,.158,7-2*lod,True)
    # Splayed root plate and split tips. Keep the same dominant hooks
    # as the camera retreats.
    for i in range([9,5,3][lod]):
        angle=2.397*i+shape
        d=ray(angle);b=center(-2.04)+.254*d
        p=b+d*(.24+.144*cos(i*3.11))-.136*X
        t=p+d*.11+ray(angle+.93)*.156-X*(.2+.113*sin(i*4.12))
        m.tube([b,p,t],[.145,.114,.034],core*(1.14+.21*cos(angle)),.145,7-2*lod,True)
    for i in range([13,6,0][lod]):
        d=ray(2.399*i)
        a=center(2.01)+d*size(2.04)*.79
        m.tube([a,a+d*.027+X*u(.055,.211),a+d*.039+X*u(.22,.424)],
               [.051,.034,.009],ivory*u(.73,1.19),.17,5-lod,True)
    if not lod:
        for i in range(25):
            angle=2.399*i
            a=u(-2.14,1.07);b=min(a+u(.44,2.66),2.)
            path=[center(t)+ray(angle+.056*sin(t+angle))*size(t)*.996 for t in np.linspace(a,b,6)]
            m.tube(path,[.003,.011,.013,.018,.011,.002],ivory*u(.45,1.32),.143,4)
    return m.output()

# Large forms unique to the jointed beds at Indian Cove. The signed incision
# is a manifold cut through a tilted plane. A few hard dikes stand proud.
# Shape, yaw, pitch, roll, iron content, plane, offset, half-width, relief.
JOINTS=[
    ('dike', -15,  9, 6,.33,(.94,.17,.12), .109,.011,-.038),
    ('wedge', 28, -4,-2,.64,(.11,1.,.28), .238,.019,-.026),
    ('corner',-8, -5,-3,.48,(.35,-.14,.91),-.145,.017,-.027),
    ('blade', 15,  6, 1,.44,(.98,-.24,.06),-.182,.009,-.018),
    ('sill', -13,  3, 6,.72,(.04,.98,-.23),.201,.021,-.033),
    ('foot',  30,-11,-5,.82,(-.27,.95,.07),.053,.016,.012),
    ('quoin', 24,  5, 6,.48,(.25,.06,.93), .093,.012,-.022),
    ('stack',-27,  2,-4,.51,(-.18,.98,.23),.356,.014,-.021),
    ('bank',  -3, 12,-7,.38,(.93,.24,-.19),.139,.012,-.021),
    ('table',-32,  8, 8,.69,(-.15,.98,.14),.212,.014,.006),
    ('bread',  6, -6,-5,.63,(.22,.09,1.), .046,.015,-.023),
    ('corner',11, -5, 3,.49,(.97,-.12,.23),-.087,.013,-.026),
    ('wedge', 61, -4, 6,.68,(.03,.96,-.12),.343,.016,-.016),
    ('foot',  72,  4, 1,.39,(-.14,.12,1.), .071,.011,-.018)]
def jointed(i,n):
    shape,yaw,tilt,roll,tone,plane,offset,width,cut=JOINTS[i]
    rock=Stone(shape,0,0,.634,.94,.89,1.,yaw,tilt,roll,tone,2857+i*581)
    direction=np.asarray(plane,dtype='f')
    direction/=np.linalg.norm(direction)
    p,f,normal,ink,uv=rock.faces(n)
    # Knock the same planes off all three densities. These are long breaks in
    # the bed, visible in profile along the road. Don't round off their edges.
    p[:,1]-=.13
    for j in range(4):
        a=1.775*j+2.401*i
        axis=np.array([cos(a),.35+sin(i*3.03+j*1.29)*.88,sin(a)])
        axis/=np.linalg.norm(axis)
        depth=(.327,.389,.462,.41)[(j+i)%4]
        excess=np.maximum(0,p@axis-depth)
        p-=np.outer(excess*.923,axis)
    p[:,1]+=.13+.136*sin(i*8.84)*p[:,0]+.131*cos(i*.97)*p[:,2]
    # Larger chips survive as geometry. At distance the mineral shader
    # carries the fine surface in place of the small chips.
    if n>4:
        p=surface_details(p,f,.347,9231+112*i)
    normal=normals(p,f)
    if n>4 and i in (0,1,2,5,6,8,10,12):
        p,f,normal,ink,uv=geology((p,f,normal,ink,uv),direction,direction*offset,width*.73,cut*.74)
    if cut<0:
        ink[:,1]=np.maximum(ink[:,1],np.minimum(uv[:,1]*1.29,1.))
        uv[:,1]=0
    # Correct for the angled shoulders and maintain the same tyre support.
    extent=np.ptp(p,axis=0)
    dims=np.array([1.,1.,1.])/extent
    p=(p-p.min(0))*dims-np.array([.5,.366,.5])
    normal=normal/dims
    normal/=np.maximum(1.e-6,np.linalg.norm(normal,axis=1,keepdims=True))
    return p,f,normal,ink,uv

class Library:
    def __init__(self):
        self.mesh={};self.v=[];self.f=[];self.index=0;self.offset=0
    def add(self,k,kind,shapes):
        if k in self.mesh:
            raise ValueError('Duplicate landscape mesh '+k)
        records=[]
        for p,t,n,c,uv in shapes:
            a,f=vertex((p,n,c,uv,t),kind)
            records.append([len(f),self.offset,self.index])
            self.offset+=len(f);self.index+=len(p)
            self.v.append(a);self.f.append(f)
        self.mesh[k]=records
    def shade(self,key):
        # Scene mesh indices may change when new art is added. Select by
        # shape, order and dimensions within that park, not absolute IDs.
        scene=Scene(key+'-walk')
        herbs=[];seen=set()
        for (i,j,kind),rec,t,col,(v,n,c,uv,idx) in scene.iter(True):
            if i in seen or kind!=9:continue
            seen.add(i)
            herbs.append((v,idx,n,c,uv))
        for k,make in [('pine',forest.evergreen),('maple',forest.hardwood)]:
            for i in range(6 if k=='pine' else 3):
                self.add(k+str(i),36,[make(i,lod,key=='OLYM') for lod in range(4)])
        for i,a in enumerate(herbs[:6]):self.add('fern'+str(i),37,[a])
        for i in range(2):self.add('log'+str(i),38,[stump(level,i==1) for level in range(3)])
        if key=='OLYM':
            for i in range(3):self.add('log'+str(2+i),38,[flotsam(i,l) for l in range(3)])
        for k,n,build in [('sword',2,wilds.swords),('salal',2,wilds.thicket),
                          ('petals',3,wilds.meadow),('litter',1,wilds.litter)]:
            for i in range(n):
                self.add(k+str(i),37,[build(i,lod) for lod in range(3)])
    def build(self,key):
        desert=key=='JOTR'
        if desert:
            for i in range(5):
                self.add('joshua'+str(i),35,[yucca.tree(i,j) for j in range(3)])
            for species in ('sage','broom','juniper','claw','yucca','pear','straw','bloom','phacelia','shadeFork'):
                self.add(species,35,[canopy.plant(species,j) for j in range(3)])
            for i,name in enumerate(('silver','thicket','oldbrush')):
                self.add(name,35,[arroyo.thicket(i,j) for j in range(3)])
            self.add('skirt',35,[arroyo.skirt(j) for j in range(3)])
            self.add('creosote',35,[arroyo.larrea(j)for j in range(3)])
            for i,name in enumerate(('bursage','blackbrush')):
                self.add(name,35,[arroyo.bursage(i,j) for j in range(3)])
            for i,name in enumerate(('verde','smoke')):
                self.add(name,35,[arroyo.wash_tree(i,j)for j in range(3)])
            for i in range(2):
                self.add('ocotillo'+str(i),35,[arroyo.ocotillo(i,j) for j in range(3)])
            for i in range(3):
                self.add('crossing'+str(i),46,[teddybear.crossing(i)])
            for i in range(len(teddybear.HABITS)):
                self.add('cholla'+(str(i) if i else ''),41,[teddybear.cactus(i,j) for j in range(3)])
        else:self.shade(key)
        for i,name in enumerate(('heel','crown','blade','shelf','quoin','round','mitten','corner','heel','crown','shelf','round')):
            s=Stone(name,0,0,.63,1.08,.92,1.,i*27,i%5*3-6,(i%4-2)*6,.53+.126*(i%3),3441+i*73)
            self.add('rock'+str(i),34,[s.faces(n) for n in (13,6,2)])
            self.add('pebble'+str(i),40,[s.faces(n) for n in ((3,2) if desert else (2,1))])
        if desert:
            crowns=[]
            for i in range(len(JOINTS)):
                lods=[jointed(i,n) for n in (21,10,4)]
                crowns.append(stone_caps.roof(*lods[0][:2]))
                self.add('rock'+str(i+12),34,lods)
            for i in range(2):
                lods=[monoliths.carve(i,n) for n in range(3)]
                crowns.append(stone_caps.roof(*lods[0][:2]))
                self.add('rock'+str(i+26),34,lods)
            lods=[intersection.build(n) for n in range(3)]
            crowns.append(stone_caps.roof(*lods[0][:2]))
            self.add('rock28',34,lods)
            for i in range(len(tors.CUTS)):
                lods=[tors.carve(i,n) for n in (20,10,5)]
                crowns.append(stone_caps.roof(*lods[0][:2]))
                self.add('rock'+str(i+29),34,lods)
            lods=[tors.belle(n) for n in (30,14,6)]
            crowns.append(stone_caps.roof(*lods[0][:2]))
            self.add('rock39',34,lods)
            for i in range(len(tors.FINS)):
                lods=[tors.fluted(i,n) for n in range(3)]
                crowns.append(stone_caps.roof(*lods[0][:2]))
                self.add('rock'+str(i+40),34,lods)
            for i in range(len(tors.CAPS)):
                lods=[tors.cove_blocks(i,n) for n in range(3)]
                crowns.append(stone_caps.roof(*lods[0][:2]))
                self.add('rock'+str(i+47),34,lods)
            for i,wall in enumerate(tors.WALLS):
                lods=[tors.fluted(i+7,n,wall) for n in range(3)]
                crowns.append(stone_caps.roof(*lods[0][:2]))
                self.add('rock'+str(i+53),34,lods)
        palette=['976d37','b9884f','c99055','dfb669','ccba5b'] if desert else ['517b2c','84842a','84923c','9a9b36','c5a64f']
        for i in range(3):self.add('tuft'+str(i),37,[tufts(i,j,palette) for j in range(3)])
        # The distant silhouettes always travel with their park. Fine cliff
        # geometry has separate pages and streams only on approach.
        focus=None
        if key=='YOSE':
            wawona.build(self)
            entrance.build(self)
            glacier.build(self)
            full=Library()
            sequoia.build(self,full)
            focus=dict(x=-1968,z=26809,range=1000,meshes=full.mesh,
                       files=dict(vb=store(np.vstack(full.v),predict=True),ib=store(np.hstack(full.f),predict=True)))
        if desert:
            grama.build(self)
            prospect.architecture(self)
            twin.fixtures(self)
            entrance_stencil,arms=mission.build(self)
            spring.build(self)
            quarters.build(self)
            gables.build(self)
            waysides.build(self)
            hidden_valley.build(self)
            queen.build(self)
            campgrounds.build(self)
            cottonwood.build(self)
            facilities.build(self)
            programs.build(self)
            desks.build(self)
            blackrock.build(self)
            blackrock_signs.build(self)
            blackrock_loop.build(self)
            blackrock_yard.build(self)
            blackrock_plants.build(self)
            park_signs.build(self)
            ranch.build(self)
            full=Library()
            tunnel=span.build(self,full)
            cottonwood.loops(self)
            focus=dict(x=14522,z=2930,range=1222,meshes=full.mesh,
                       files=dict(vb=store(np.vstack(full.v),predict=True),ib=store(np.hstack(full.f),predict=True)))
        if key=='OLYM':
            solduc.build(self)
            dickey.build(self)
            ridge.build(self)
            full=Library()
            for i in range(4):
                self.add('blade'+str(i),42,[headlands.blade(i,2)])
                full.add('blade'+str(i),42,[headlands.blade(i,lod) for lod in (0,1)])
            focus=dict(x=-53440,z=-9430,range=1152,meshes=full.mesh,
                       files=dict(vb=store(np.vstack(full.v),predict=True),ib=store(np.hstack(full.f),predict=True)))
        files={'vb':store(np.vstack(self.v),predict=True),'ib':store(np.hstack(self.f),predict=True)}
        if desert:
            files['inscriptions']=store(entrance_stencil)
            files['waysides']=store(np.fromfile(HERE/'skull/paint/field-notes.jpg','u1'))
            files['scree']=store(granite_faces.bake(crowns))
            files['stoneCaps']=store(np.vstack(crowns).ravel())
            files['arches']=store(tunnel)
        files['sky']=store(np.fromfile(HERE/'skull/paint/sky.png','u1'))
        if desert:files['leaves']=store(np.fromfile(HERE/'skull/paint/leaves.png','u1'))
        print(key,len(self.mesh),'species and shapes',self.index,'vertices',self.offset//3,'triangles',round(bytes_on_disk(files)*1.e-6,2),'MB')
        kit=dict(version=1,code=key,meshes=self.mesh,files=files,focus=focus)
        if desert:kit['arms']=arms
        if key in prospect.SURVEYS:kit['heights']=prospect.layers(store,key)
        save(key+'-kit',kit)
if __name__=='__main__':
    for k in sys.argv[1:] or ['JOTR','OLYM','YOSE']:Library().build(k)

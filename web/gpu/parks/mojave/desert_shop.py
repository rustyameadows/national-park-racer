"""Construction stock for desert districts. Distances in local ground
metres, Y up, +Z faces the visitor. Surveyed anchors keep their vertical
datum. A short post that needs to follow the grade uses a null height.
"""
import numpy as np
from math import atan2,pi,sin,cos,ceil
from dry_kit import Model,face,norm,cross,tangent,X,Y,Z,O,rgb
from road_shop import Sheet,highway
from desert_lines import Itinerary

WOOD=.116
STEEL=.36
ENAMEL=.504
WINDOW=.597
CANVAS=.677
PRINT=.813
BULB=.92
BASALT=.729
PEWTER='a7a59e'
HEMP='c68b4f'
FIR='99562e'
TAR='393431'
PARCHMENT='f8e8c9'
V=np.array
def v(x,y,z):
    return np.array((x,y,z),float)

def direction(d):
    """Yaw of +Z pointing along horizontal d."""
    return float(atan2(-d[0],d[-1]))

def turn(yaw):
    c,s=cos(yaw),sin(yaw)
    return np.array([[c,0,-s],[0,1,0],[s,0,c]])

def tint(c):return rgb(c)if isinstance(c,str)else c
def fit(box,width,depth,pitch=0.):
    a=turn(pitch)
    return box@a.T

class Signs(Sheet):
    size=3072
    def __init__(self):
        super().__init__()
        self.rows=[]
    def new(self,name,width,height,fill,ink,*args,**opt):
        if name in self.rects:return False
        for row in self.rows:
            if row[2]>=height and self.size-row[0]>=width+5:break
        else:
            y=5 if not self.rows else self.rows[-1][1]+self.rows[-1][2]+8
            row=[5,y,height]
            self.rows.append(row)
        x,y,_=row;row[0]+=width+8
        self.panel(name,(x,y,width,height),fill,ink,*args,**opt)
        return True
    def uv(self,key,points):
        u,v,du,dv=self.rects[key]
        return [((u+2+(du-4)*x)/self.size,(v+2+(dv-4)*z)/self.size) for x,z in points]
    def disc(self,x,y,r,color):
        self.pen.ellipse([self.ss*d for d in (x-r,y-r,x+r,y+r)],fill=color)

class Shop:
    def __init__(self,s,kit):
        self.kit=kit
        self.sheet=Signs()
        self.s=s
        self.controls=s.source('field-controls.json')
        self.measures=s.source('structures.json')['features']
        self.fixtures=[]
        self.itinerary=Itinerary(s)
    def mark(self,en):
        a=np.array(en)
        q=self.s.to_local(a[...,:2])
        return np.stack((q[...,0],a[...,2]-self.s.h,q[...,1]),axis=-1)
    def ref(self,key):
        return self.mark(self.measures[key]['terrainCentre_ENH_m'])
    def shape(self,key,feature='corners'):
        return self.mark(self.measures[key][feature+'_ENH_m'])-self.ref(key)
    def location(self,key,offset=O):
        p=self.ref(key)+offset
        return p[0],p[2],p[1]
    def model(self,name,ends,make):
        if name not in self.kit.meshes:
            def edition(i):
                m=Bench(i,self.sheet)
                make(m)
                return m.output()
            self.kit.add(name,59,[edition(i)for i in range(len(ends))],list(ends))
    def place(self,name,site,yaw=0.,posts=(),shade=(),range_m=None,layer=0):
        x,z,*height=site
        y=height[0]if height else None
        if range_m is None:range_m=self.kit.lods[name][-1]
        self.fixtures.append([name,x,z,float(yaw),y,range_m,posts,shade,layer])
    def snap(self,name,point,yaw=0.,**kw):
        self.place(name,[point[0],point[2],point[1]],yaw,**kw)

def pads(width,depth,h,spacing=.69):
    # Tile the interior of a rectangular footprint with round contacts.
    nx=max(1,ceil(width/spacing));nz=max(1,ceil(depth/spacing))
    dx=width/nx;dz=depth/nz
    return [[(i+.5)*dx-width/2,(j+.5)*dz-depth/2,.51*max(dx,dz),h,0]
             for i in range(nx)for j in range(nz)]

class Bench(Model):
    def __init__(self,lod,sheet):
        super().__init__()
        self.lod=lod
        self.close=lod==0
        self.detail=lod<=1
        self.sheet=sheet
    def face(self,a,b,c,d,color,material=ENAMEL,uv=None,flip=False):
        p=[a,b,c,d];n=norm(cross(b-a,d-a))
        if flip:p=p[::-1];n=-n
        self.quad(p,n,tint(color),material,uv)
    def tile(self,center,x,y,color,material=ENAMEL):
        self.plate(center,x,y,tint(color),material)
    def art(self,key,center,x,y,uv=((0,1),(1,1),(1,0),(0,0))):
        self.plate(center,x,y,np.ones(3),PRINT,self.sheet.uv(key,uv))
    def panel(self,key,center,x,y,depth=.04,back=PEWTER,material=STEEL):
        n=norm(cross(x,y))
        self.box(center-n*depth*.53,x,y,n*depth*.5,back,material)
        self.art(key,center,x,y)
    def tri(self,a,b,c,color,material=ENAMEL,invert=False):
        if invert:b,c=c,b
        i=len(self.p);n=norm(cross(b-a,c-a))
        for p,uv in zip((a,b,c),((0.,0.),(1.,0.),(.5,1.))):self.point(p,n,tint(color),material,uv)
        self.f.append([i,i+1,i+2])
    def box(self,o,a,b,c,color,material=ENAMEL):
        # Half-axis vectors. Keep winding correct for mirrored canopy bays.
        if np.dot(cross(a,b),c)<0:c=-c
        rgb0=tint(color)
        self.plate(o+c,a,b,rgb0,material)
        self.plate(o-c,-a,b,rgb0,material)
        self.plate(o+b,c,a,rgb0,material)
        self.plate(o-b,-c,a,rgb0*.79,material)
        self.plate(o+a,b,c,rgb0,material)
        self.plate(o-a,-b,c,rgb0,material)
    def block(self,o,w,h,d,c,material=ENAMEL,angle=0.):
        x=face(angle)
        self.box(o,x*w*.5,Y*h*.5,cross(x,Y)*d*.5,c,material)
    def span(self,start,end,w,d,c,mat=STEEL,guide=Y,edge=.084):
        a=norm(end-start)
        if abs(np.dot(a,guide))>.98:guide=X
        if self.close and edge>0.:
            self.beam(start,end,w,d,tint(c),mat,guide,edge)
        else:
            z=norm(cross(a,guide))
            self.box((start+end)/2,cross(z,a)*w*.5,z*d*.5,(end-start)*.5,c,mat)
    def pipe(self,a,b,r,c,mat=STEEL,sides=9,caps=True):
        self.tube([a,b],r,tint(c),mat,max(4,sides//(1+self.lod)),caps)
    def knob(self,o,r,c,mat=STEEL):
        self.oval(o,r*np.ones(3)if np.isscalar(r)else r,tint(c),mat,sides=8 if self.close else 6,segments=5 if self.close else 3)
    def insert(self,m,origin,angle=0.,matrix=None):
        a=turn(angle)if matrix is None else matrix
        p,f,n,c,uv=m.output()if isinstance(m,Model)else m
        self.f.extend(f+len(self.p))
        self.p.extend(p@a.T+origin)
        self.n.extend(n@a.T)
        self.ink.extend(c)
        self.uv.extend(uv)
    def rib(self,a,b,surface,tint0,lip=.037,width=.021):
        self.span(a,b,lip,width,tint0,STEEL,surface,.0)
    def slats(self,o,x,z,n,h,rgb0,material=WOOD,duty=.875):
        color=tint(rgb0)
        for i in range(n):
            at=o+z*((i+.5)/n-.5)
            self.span(at-x*.5,at+x*.5,h,float(np.linalg.norm(z))*duty/n,color*(.959+.053*cos(3.793*i)),
                      material,norm(cross(z,x)),.074)

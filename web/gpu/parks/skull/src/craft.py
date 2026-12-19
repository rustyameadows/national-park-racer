"""Small modelling vocabulary for PARKBOUND. Grain UVs run along the length of each stick."""
import numpy as np, math,functools
from form import normals,unit
from granite import rot
sin,cos,pi=math.sin,math.cos,math.pi
X=np.array([1.,0.,0.]);Y=np.array([0.,1.,0.]);Z=np.array([0.,0.,1.]);O=np.zeros(3)
def norm(v):return v/max(1e-8,math.sqrt(np.dot(v,v)))
def cross(a,b):return np.array([a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0]])
def face(a):return np.array([cos(a),0.,sin(a)])
def tangent(d):
 q=norm(d)
 t=norm(cross(q,Z if abs(q[2])<.825 else X))
 return t,cross(q,t)
def rgb(s):
 if isinstance(s,str):return np.array([int(s[i:i+2],16) for i in range(0,6,2)])/255
 return np.array(s)
def swapped(m,A,b):
 p,f,n,ink,uv=m
 return (p@A.T+b,f,unit(n@np.linalg.inv(A)),ink,uv)
class Model:
 def __init__(self):
  self.p=[];self.f=[];self.n=[];self.ink=[];self.uv=[]
 def point(self,p,n,tint,mix,st):
  self.p.append(p);self.n.append(n)
  self.ink.append((*tint,mix));self.uv.append(st)
 def quad(self,p,n,tint,mix,uv=None):
  if uv is None:uv=[[0,1],[1,1],[1,0],[0,0]]
  a=len(self.p)
  for i,v in enumerate(p):self.point(v,n,tint,mix,uv[i])
  self.f.extend([(a,a+1,a+2),(a,a+2,a+3)])
 def plate(self,o,t,b,tint,mix,uv=None):
  self.quad([o-t-b,o+t-b,o+t+b,o-t+b],norm(cross(t,b)),tint,mix,uv)
 def strip(self,a,b,c,d):self.f.extend([[a,b,c],[c,d,a]])
 def tube(self,path,width,tint,mix=.13,sides=6,caps=False,shade=(.81,1.04),seg=.42):
  path=np.array(path)
  if np.isscalar(width):width=[width]*len(path)
  t=path[-1]-path[0];hand,_=tangent(t)
  step=min(1.,width[0]*2.9)
  along=0.
  for j,o in enumerate(path):
   if j:along+=math.dist(path[j],path[j-1])
   axis=norm(path[min(j+1,len(path)-1)]-path[max(0,j-1)])
   v=norm(cross(axis,hand));u=cross(v,axis)
   ink=tint*(shade[0]+(shade[1]-shade[0])*j/(len(path)-1))
   a=len(self.p)
   for k in range(sides):
    phi=2*pi*k/sides
    n=u*cos(phi)+v*sin(phi)
    self.point(o+width[j]*n,n,ink,mix,(step*k/sides,along*seg))
    if j:
     x=a+k;y=a+(k+1)%sides
     self.strip(x-sides,y-sides,y,x)
   if caps and j in (0,len(path)-1):
    top=-axis if j==0 else axis
    base=len(self.p)
    for k in range(sides):
     p=self.p[a+k];self.point(p,top,ink,mix,(np.dot(p-o,u),np.dot(p-o,v)))
    for k in range(1,sides-1):self.f.append([base,base+k+(j==0),base+k+(j!=0)])
 def beam(self,a,b,w,d,tint,mix=.1,guide=None,chamfer=.11):
  axis=norm(b-a)
  if guide is None:t,z=tangent(axis)
  else:z=norm(cross(axis,guide));t=cross(z,axis)
  ratio=1.-chamfer
  profile=[[-1,-ratio],[-ratio,-1],[ratio,-1],[1,-ratio],[1,ratio],[ratio,1],[-ratio,1],[-1,ratio]]
  uv0=.067*(a[0]+b[2])
  points=[t*(w*.5*x)+z*(d*.5*y) for x,y in profile]
  for j,v in enumerate(points):
   side=points[(j+1)%len(points)]
   dw=math.dist(v,side);s=math.dist(a,b)
   self.quad([a+v,a+side,b+side,b+v],norm(cross(side-v,axis)),tint,mix,[(uv0,0),(uv0+dw,0),(uv0+dw,s),(uv0,s)])
  for sign,org in ((-1,a),(1,b)):
   i=len(self.p)
   for p in points:self.point(org+p,axis*sign,tint*.9,.972 if mix<.35 else mix,(np.dot(t,p),np.dot(z,p)))
   for j in range(1,7):self.f.append([i,i+j+(sign<0),i+j+(sign>0)])
 def oval(self,o,r,tint,mix,A=None,sides=7,segments=5,grain=0):
  if A is None:A=np.eye(3)
  first=len(self.p)
  for j in range(segments+1):
   beta=pi*(j/segments-.5)
   for i in range(sides):
    u=2*pi*i/sides
    pos=cos(beta)*face(u)+sin(beta)*Y
    h=1+grain*cos(u*3+beta*5)*cos(beta)
    self.point(o+A@(pos*r*h),norm(A@(pos/r)),tint*(.68+.36*j/segments),mix,(i/sides,j/segments))
    if j:
     a=first+j*sides+i;b=first+j*sides+(i+1)%sides
     self.strip(a-sides,a,b,b-sides)
 def output(self):
  out=tuple(np.ascontiguousarray(x,'i'if i==1 else'f')for i,x in enumerate((self.p,self.f,self.n,self.ink,self.uv)))
  assert len(out[0]) and len(out[1]) and np.isfinite(out[0]).all()
  return out
def row(p,angle,x,y,z,ink=(1,1,1,1)):
 a=cos(angle);s=sin(angle)
 return [a*x,0,-s*z,p[0]*1.62,0,y,0,p[1]*1.62,s*x,0,a*z,p[2]*1.62,*ink]

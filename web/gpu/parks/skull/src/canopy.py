"""Plants for the exposed wash and sheltered cracks. All branches are in metres.
A cluster of spoon leaves has coverage at distance from a self-authored cutout atlas.
"""
from craft import *
import cairo,random
from pathlib import Path
def atlas():
 size=1024
 png=cairo.ImageSurface(cairo.FORMAT_ARGB32,size,size)
 c=cairo.Context(png)
 for i in range(4):
  for j in range(2):
   rd=random.Random(441+i*989+j);u=rd.uniform
   c.save();c.translate(i*256,j*512);c.rectangle(3,3,250,506);c.clip()
   c.translate(128,478)
   def stem(x,y,end,theta,r,d):
    dx=sin(theta);dy=-cos(theta)
    tx=x+dx*end;ty=y+dy*end
    kink=end*u(-.147,.166)
    shade=u(.16,.396) if d>0 else u(.341,.531)
    c.set_source_rgba(shade,shade,shade,1)
    c.set_line_width(r);c.set_line_cap(cairo.LINE_CAP_ROUND);c.move_to(x,y)
    c.curve_to(x+dx*end*.36,y+dy*end*.36,x+dx*end*.61+kink,y+dy*end*.61,tx,ty)
    c.stroke()
    if d:
     for dir in [-1,1]:
      for step in range(1+(1 if d==2 else 0)):
       t=(.54 if step==0 and d==2 else .93)+u(-.05,.054)
       s=theta*.56+dir*u(.27,.783)
       stem(x+end*t*dx,y+end*t*dy,end*u(.5,.795),s,r*.663,d-1)
    else:
     for k in range([6,9,5,3][i]):
      base=u(.093,1.1)
      c.save();c.translate(x+dx*base*end,y+dy*base*end)
      c.rotate(theta+(1 if k%2 else-1)*u(.23,1.29))
      width=u(.46,1.42)*[4.2,8.5,6.7,2.1][i];length=u(.68,1.33)*[23.,31.,44.,51.][i]
      v=u(.33,.881);c.set_source_rgba(v,v,v,1)
      c.move_to(0,1);c.curve_to(-width,-length*.21,-width,-length*.93,0,-length)
      c.curve_to(width,-length*.72,width,-length*.16,0,1);c.fill()
      c.restore()
   for k in [-1,0,1]:
    stem(u(-11,11),u(-8,16),u(141,176) if k==0 else u(90,149),k*u(.221,.457),u(3.46,5.22),2)
   c.restore()
 png.write_to_png('web/leaves.png')
def card(m,o,w,h,tint,t,kind,shade=.64):
 # Small pairs of ribboned branches. A bowed middle gives a real silhouette on a glancing angle.
 l=kind%4;s=int(kind//4)
 a=.25*l;b=.5*s
 p0=o-w;p1=o+w;d=norm(cross(w,h))
 c=len(m.p)
 for j,alpha in enumerate([.0,.511,1.]):
  q=o+h*alpha+w*t*alpha*alpha+d*(.0 if j!=1 else .074)*np.linalg.norm(h)
  n=norm(d+.29*Y+.074*norm(h)+(.37-.32*j)*norm(w))
  v=b+.496-alpha*.491
  m.point(q-w,n,tint*(shade+(1.052-shade)*alpha),.935,(a+.002,v))
  m.point(q+w,n,tint*(shade+(1.052-shade)*alpha),.935,(a+.248,v))
  if j:m.strip(c+2*j-2,c+2*j-1,c+2*j+1,c+2*j)
def yuca(m,r,detail,tree=False):
 u=r.uniform
 bark=rgb("886442")
 def rosette(o,s,green):
  n=[104,44,18][detail]
  for k in range(n):
   az=k*2.39996+u(-.26,.26)
   turn=face(az);side=face(az+1.571)
   age=(k+.25)/n
   angle=.053+age*1.61+u(-.154,.143)
   height=s*u(.721,1.122)*(.71+.39*sin(angle*1.103))
   width=s*u(.017,.041)*(1. if detail<2 else 1.51)
   shift=u(-.089,.152)
   tip=turn*sin(angle)+Y*cos(angle)
   mid=norm(Y*.371+tip)
   ortho=norm(Y*sin(angle)-turn*cos(angle))
   blade=green*u(.76,1.24) if age<.85 else rgb("c19561")*u(.57,1.1)
   a=o+turn*(.083*s*age);b=a+mid*(height*.48);end=a+tip*height+side*(s*shift)
   m.point(a,ortho,blade*.442,.68,(.5,0.))
   m.point(b-side*width,ortho,blade*.96,.68,(0.,.5))
   m.point(end,norm(ortho+Y*.116),blade*1.34,.68,(.5,1.))
   m.point(b+side*width,ortho,blade*.87,.68,(1.,.5))
   j=len(m.p)-4;m.strip(j,j+3,j+2,j+1)
 def clump(o,s):
  if not detail:
   for k in range(54):
    angle=k*2.39996;turn=face(angle);side=face(angle+1.571)
    top=o+turn*(.08*s)
    low=top+s*(turn*u(.21,.43)-Y*u(.38,1.01))
    c=bark*u(.61,1.38)
    j=len(m.p);m.point(top+side*.04*s,turn,c,.15,(0,0));m.point(low,turn,c,.15,(.5,.96));m.point(top-side*.04*s,turn,c*.64,.15,(1.,0));m.f.append((j,j+1,j+2))
  rosette(o,s,rgb("919050")*u(.71,1.15))
 if tree:
  a=Y*1.097+X*.13
  b=a+Y*.641-X*.231
  m.tube([-Y*.21,a,b],[.241,.173,.137],bark*.77,.14,7)
  for k in range(4):
   d=face(k*2.217)
   org=b if k in (1,3)else a
   l=org+d*u(.42,1.06)+Y*.13
   top=l+Y*u(.761,1.72)+d*u(-.095,.326)
   m.tube([org,l,l*.82+top*.18+d*.11,top],[.157,.129,.114,.076],bark,.11,7-detail)
   clump(top,u(.63,.883))
  clump(b+Y*.181,.64)
 else:
  base=Y*.276
  m.tube([-Y*.16,base],[.102,.064],bark,.17,7-detail)
  clump(base,.86)
  if detail!=2:
   a=X*.52+Y*.12+Z*.27
   rosette(a,.42,rgb("868553"));rosette(-X*.221+Y*.12-Z*.34,.33,rgb("798757"))
   if r.random()<.64:
    m.tube([base,base+Y*.93,base+Y*1.47+X*.091],[.037,.022,.008],rgb("ddc678"),.61,4)
    for i in range(17 if not detail else 7):
     q=face(i*2.3999);p=base+Y*u(.951,1.41)+X*.068+q*u(.063,.111)
     m.oval(p,np.array([.028,.067,.029]),rgb("e0d7b3"),.79,rot(i*11,-18,4),4,2)
def brush(m,r,detail,style):
 u=r.uniform
 a,spread,depth,arms,sprigs,twig,bark,leaf,tile={
   'sage':(.96,1.11,.76,12,4,.014,'8c6e58','a7a08f',2),
   'oak':(2.46,2.18,1.85,9,7,.068,'664f3d','686744',1),
   'claw':(1.48,1.41,1.16,9,6,.033,'8d7561','918255',0),
   'almond':(1.1,1.07,.91,11,5,.021,'816e5d','767746',1),
   'broom':(.66,.77,.6,11,4,.008,'a58a61','b89a66',3),
   'juniper':(2.27,1.38,1.56,12,5,.072,'6b574a','637456',2)
 }[style]
 bark=rgb(bark);green=rgb(leaf)
 o=-Y*.126
 num=arms if not detail else 7 if detail==1 else 5
 for j in range(num):
  angle=j*2.39996+u(-.32,.321)
  x=face(angle)
  z=face(angle+pi*.5)
  outer=u(.37,.84) if j else .221
  base=o+z*u(-.189,.189)*spread+x*.081
  y=(.95-outer*.366)*u(.61,1.03)
  tip=o+outer*x*spread+Y*a*y
  elbow=base*.418+tip*.582+Y*.097*a-x*.126*spread+z*spread*u(-.136,.134)
  if detail<2:
   m.tube([base-Y*.185,elbow,tip],[1.238*twig,.862*twig,.346*twig],bark*u(.562,1.36),.083,5-detail)
  if detail==0:
   for l in range(sprigs):
    U=face(l*2.39996+angle)
    end=tip+U*spread*u(.084,.296)+Y*a*u(.065,.274)
    joint=elbow*.281+tip*.719
    m.tube([joint,tip*.81+end*.19,end],[.469*twig,.265*twig,max(.0021,.087*twig)],bark*u(.64,1.23),.083,3)
    if style in ('broom','sage','claw','almond'):
     m.tube([tip,tip*.3+end*.7+.091*z,end+.064*z+.11*U],[.0054,.0031,.0011],rgb("ae8c66"),.08,3)
    # Stagger leaves along the branch, interleave fans and wisps.
    width=u(.195,.466)*depth
    b=U*width*.68+Y*width*u(1.17,1.84)
    cart=int((l+j)%2)*4+tile
    tint=green*u(.79,1.26)
    card(m,end-b*.49,face(l*1.913+angle)*width*.534,b,tint,u(-.73,.718),cart)
    if l%2==0:
     card(m,joint-U*.051,face(l*1.432+angle)*width*.7,U*.16+Y*width*1.384,tint*.743,.18,tile,.329)
    if style in ('oak','juniper','claw'):
     card(m,end-b*.64,face(l*1.911+angle+1.57)*width*.599,1.16*b,tint*.938,-.183,cart,.52)
  else:
   nf=4 if detail==1 else 2
   for l in range(nf):
    tilt=face(angle+1.74*l)
    center=.61*tip+.39*elbow if detail<2 else tip*.48
    size=u(.45,.641)*depth
    b=Y*size*(1.49 if detail<2 else 1.878)+x*size*.49
    card(m,center,tilt*size*(.639 if detail==1 else .974),b,green*u(.73,1.18),.23,tile+4*(l%2),.425)

def bunch(m,r,detail,style):
 u=r.uniform
 num=[86,26,12][detail]
 straw=rgb('ca995b'if style=='straw'else '909539')
 for i in range(num):
  phi=i*2.39996+u(-.11,.11);x=face(phi);z=face(phi+1.57)
  p=-Y*.091+x*u(.02,.192)
  y=u(.272,.592)*(.853 if style!='straw'else 1.)
  end=p+x*u(.062,.328)+y*Y
  q=end*.476+p*.524+Y*.093
  col=straw*u(.46,1.18);n=norm(.662*Y+x)
  w=z*u(.004,.014)*(1.+detail*.67)
  j=len(m.p)
  if not detail:
   m.point(p-w,n,col*.41,.53,(0,0));m.point(p+w,n,col*.41,.53,(1,0))
   m.point(q+w,n,col*.89,.53,(1,.59));m.point(q-w,n,col,.53,(0,.59))
   m.point(end,n,col*1.14,.53,(.5,1))
   m.strip(j,j+1,j+2,j+3);m.f.append((j+3,j+2,j+4))
  else:
   m.point(p-w,n,col*.48,.53,(0,0));m.point(p+w,n,col*.52,.53,(1,0));m.point(end,n,col*1.12,.53,(.5,1));m.f.append((j,j+1,j+2))
  if style!='straw'and i%3==0:
   tone=rgb({'bloom':'ffb228','buckwheat':'f4dcb9','phacelia':'ac88ef'}[style])
   if detail==0:
    m.oval(end,[.016,.016,.016],rgb('cd6a13'),.72,None,4,2)
    for k in range(6):
     d=face(k*pi/3);mid=end+d*.017
     m.plate(mid,face(k*pi/3+1.571)*.009,d*.013+Y*u(-.008,.017),tone*u(.89,1.09),.76)
   else:m.plate(end,z*.033,x*.019+Y*.008,tone,.72)
def pads(m,r,detail):
 u=r.uniform
 for j in range(7 if detail==0 else 5):
  d=face(j*2.39996);c=rgb('92a14e')*u(.717,1.12)
  o=-Y*.045+d*u(.013,.204)
  for k in range(r.randint(2,4)):
   a=np.column_stack([d,Y+u(.11,.87)*d,face(j*2.39996+1.571)])
   v=o+Y*.135+d*u(.025,.119)
   m.oval(v,np.array([.121,.157,.051]),c,.49,a,8-detail*2,5-detail)
   if not detail:
    for i in range(15):
     b=i*2.39996
     direc=np.array([cos(b)*.71,sin(b)*.82,1 if i%2 else -1])
     p=v+a@(direc*np.array([.111,.151,.028]))
     t=p+a@(direc*.039)
     m.tube([p,t],[.0051,.0001],rgb("e7c77f"),.71,3)
   o=v+Y*.11+d*.055
  if j%2==1:
   m.oval(o,[.044,.051,.037],rgb('b02937'),.81,None,6,4)
   for k in range(6-detail*2):
    d=face(k*pi/3)
    m.plate(o+d*.036+Y*.063,face(k*pi/3+pi/2)*.026,d*.017+Y*.032,rgb('ff5a36'),.78)
def shade_fork(m,r,detail):
 # Hidden Valley, western turnaround. The opening under the north
 # bough is just high enough that the table reads through it from
 # the road. Keep the V in silhouette at every distance.
 bark=rgb("735440")
 def knot(points,radii,tint=1):
  ps=[np.array(p,dtype=float) for p in points]
  m.tube(ps,radii,bark*tint,.112,[9,6,4][detail])
  return ps
 knee=(.07,.59,-.02);fork=(-.12,1.23,-.04)
 knot([(-.08,-.27,.02),(.02,.16,0),knee,(-.106,.89,-.08),fork,
       (-.21,1.67,-.02),(-.23,2.24,-.12),(.026,3.18,0)],
      [.234,.178,.156,.152,.137,.108,.071,.029],.94)
 if not detail:
  for j in range(6):
   d=face(j*2.4)
   knot([np.array(knee)*.66,d*.23+Y*.066,d*r.uniform(.42,.68)-.072*Y],
        [.097,.077,.024],r.uniform(.75,1.08))
 # Position each major crook, then twigs fan out from the elbows.
 arms=[
  (knee,(.51,.82,-.04),(1.17,1.47,-.15),(1.54,2.48,-.21),(1.98,3.13,-.142),.126),
  (knee,(.46,.87,.26),(.96,1.35,.85),(1.26,1.78,1.13),(1.53,2.09,1.41),.077),
  (fork,(.24,1.69,-.29),(.54,2.33,-.28),(.48,2.78,-.47),(.89,3.42,-.67),.086),
  (fork,(-.43,1.61,.04),(-1.06,1.96,-.03),(-1.24,2.47,-.15),(-1.76,2.94,-.18),.097),
  ((-.12,.83,-.06),(-.69,1.02,-.24),(-1.16,1.23,-.39),(-1.74,1.29,-.59),(-2.21,1.17,-.63),.087),
  ((-.21,1.67,-.02),(-.62,2.33,.04),(-.61,3.05,.11),(-.89,3.39,.28),(-1.27,3.65,.31),.076),
  ((-.23,2.24,-.12),(-.27,2.72,.13),(.016,3.13,.06),(.09,3.52,-.14),(-.21,3.94,.04),.077),
  (fork,(.11,1.53,.44),(-.03,1.87,.89),(-.56,2.36,1.21),(-.82,2.68,1.53),.085),
  ((.07,.59,-.02),(-.14,.94,-.51),(-.43,1.22,-.92),(-.29,1.41,-1.45),(.04,1.64,-1.89),.073),
  ((1.17,1.47,-.15),(1.36,1.73,-.71),(1.57,1.94,-.96),(1.68,2.12,-.91),(1.97,2.06,-1.17),.062),
  ((-.21,1.67,-.02),(-.16,1.93,-.74),(-.4,2.25,-1.03),(-.73,2.55,-1.3),(-.72,2.94,-1.68),.072),
  ((.026,3.18,0),(.13,3.39,.15),(.36,3.49,.51),(.39,3.76,.73),(.57,3.88,.98),.045)
 ]
 for i,(a,b,c,e,f,w) in enumerate(arms):
  _,_,c,e,f=knot([a,b,c,e,f],[w,.89*w,.644*w,.39*w,.127*w],.81+.12*(i%4))
  for j in range((9,5,2)[detail]):
   phi=i*.636+j*2.39996
   d=face(phi)
   q=(c*.73+e*.27 if j%3==1 else e)
   p=(q*.13+f*.87 if not j%3 else .28*q+.72*e)
   tip=p+d*r.uniform(.18,.65)+Y*r.uniform(-.03,.44)
   bend=(tip+q)*.5+d*.12-Y*.049
   if detail<2:
    m.tube([q,bend,tip],[w*.33,w*.161,w*.052],bark*.85,.09,4-detail)
   for k in range([7,5,4][detail]):
    az=phi+k*2.39996
    side=face(az)
    scale=r.uniform(.476,.78)*(1.,1.49,2.21)[detail]
    start=(tip*.81+bend*.19 if k%3 else bend)+side*r.uniform(.013,.162)
    tilt=side*r.uniform(.31,.63)+Y*r.uniform(.671,1.131)
    tint=rgb(('686c42','858353','656d43')[k%3])*r.uniform(.79,1.16)
    card(m,start-Y*scale*.24,face(az+1.51)*scale*.437,tilt*scale,
         tint,r.uniform(-.51,.57),1+4*(k%2),.38 if not k%3 else .58)
def plant(species,detail=0):
 r=random.Random(63751+sum(ord(c)*(i+7)for i,c in enumerate(species)))
 m=Model()
 if species in ('sage','broom','oak','claw','almond','juniper'):brush(m,r,detail,species)
 elif species in ('yucca','joshua'):yuca(m,r,detail,species=='joshua')
 elif species=='shadeFork':shade_fork(m,r,detail)
 elif species=='pear':pads(m,r,detail)
 else:bunch(m,r,detail,species)
 return m.output()
if __name__=='__main__':
 atlas()
 for name in ('sage','broom','oak','claw','juniper','yucca','pear','straw','joshua','bloom'):print(name,[len(plant(name,j)[0])for j in range(3)])

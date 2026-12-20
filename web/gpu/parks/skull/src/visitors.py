"""Small, removable visitor layer. The pullouts are permanent, the choice of period gear is artistic."""
from fittings import *
from functools import lru_cache
def wheel(m,x,y,z,r=.337,tracks=True):
 d=X*np.sign(x);p=vec(x,y,z)
 m.tube([p+d*-.116,p-d*.091,p+d*.076,p+d*.114],[r*.862,r,r,r*.882],rgb('2a2626'),.811,23,True,shade=(.71,1.08))
 m.tube([p+d*.088,p+d*.116],.218,rgb('4b3a31'),.65,23,True)
 m.tube([p+d*.113,p+d*.127],.187,rgb('d0b785'),.65,23,True)
 m.tube([p+d*.129,p+d*.136],.141,rgb('a09e8c'),.74,18,True)
 m.tube([p+d*.136,p+d*.171],[.119,.093],rgb('c8c3b2'),.74,18,True)
 for i in range(6):
  a=i*pi/3.;o=p+Y*(sin(a)*.151)+Z*(cos(a)*.151)
  m.tube([o+d*.112,o+d*.145],.014,rgb('675548'),.74,6,True)
 if tracks:
  for t in range(23):
   a=t*2.*pi/23
   c=p+(-Y*sin(a)+Z*cos(a))*r
   m.beam(c-d*.102,c+d*.103,.027,.04,rgb('312d2a'),.8,norm(c-p))
def shell(m,layers,rgb0,kind=.417,expo=.39):
 # Rounded shoulders in plan with real, gently rolled stampings.
 sides=72
 ring=[]
 for h,x,z,*q in layers:
  row=[]
  for i in range(sides):
   a=i*2*pi/sides
   u,v=cos(a),sin(a)
   row.append(vec(x*(1 if u>0 else -1)*abs(u)**expo,h,(q[0] if q else 0.)+z*(1 if v>0 else -1)*abs(v)**expo))
  ring.append(np.array(row))
 mesh=np.stack(ring)
 vertical=np.gradient(mesh,axis=0)
 across=np.roll(mesh,-1,axis=1)-np.roll(mesh,1,axis=1)
 rows=np.cross(vertical,across)
 origin=len(m.p)
 for j,row in enumerate(ring):
  for i,c in enumerate(row):
   m.point(c,norm(rows[j,i]),rgb(rgb0)*(.852+.159*j/(len(layers)-1)),kind,(i/8.,c[1]))
   if j:
    a=origin+j*sides+i;b=origin+j*sides+(i+1)%sides
    m.strip(a-sides,a,b,b-sides)
 for j in (0,-1):
  i0=len(m.p)
  for p in ring[j]:m.point(p,-Y if j==0 else Y,rgb(rgb0),kind,(p[0],p[2]))
  for i in range(1,sides-1):m.f.append([i0,i0+i+(j==-1),i0+i+(j==0)])
def lamp(m,x,y,z,r,letter=0):
 # Retaining ring, rolled bead and a convex lens, inlaid flutes over a silvered bulb.
 pivot=vec(x,y,z)
 axis=1. if z>0 else -1.
 def lens(front,radii,c,material=.74):
  m.tube([pivot+Z*axis*r*f for f in front],[r*t for t in radii],rgb(c),material,26,True)
 lens([-1.1,-.15,.0,.09],[.814,1.,.985,.935],'aa977e')
 lens([.03,.096],[.862,.883],'433428',.65)
 lens([.09,.146,.229,.251],[.81,.759,.467,.031],['fce4b2','c83b2d','da8c33'][letter],.575)
 for q in range(-4,5):
  u=r*q*.161
  w=math.sqrt((.73*r)**2-u*u)
  m.tube([pivot+X*u+Y*w*t+Z*axis*r*(.261-.193*((u/r)**2+(w*t/r)**2))for t in (-1.,-.54,0.,.54,1.)],r*.013,rgb(['c2a976','913322','a15b25'][letter]),.65,4)
 for j in range(3):
  a=j*pi*2/3
  dot(m,x+r*cos(a)*.919,y+r*sin(a)*.919,z+axis*r*.088,r*.051,iron)
def grip(m,x,y,z):
 s=1. if x>0 else -1.
 a=vec(x,y,z)
 m.tube([a-X*s*.02,a+X*s*.02],.032,rgb(heart),.65,10,True)
 m.tube([a+X*s*.011+Z*.013,a+X*s*.048,a+X*s*.047-Z*.089,a+X*s*.038-Z*.117],[.014,.019,.016,.009],rgb('bdb4a3'),.74,7,True)
 m.tube([a+X*s*.019,a+X*s*.023],.019,rgb(zinc),.74,8,True)
def rucksack(m,p,c):
 # Cross-section of folded wool with a raised spiral and a turned edge.
 m.tube([p+Z*d for d in (-.632,-.59,-.05,.336,.697,.75)],[.153,.174,.184,.181,.174,.158],rgb(c),.537,25,True)
 for z in (-.47,.56):
  m.tube([p+Z*z,p+Z*(z+.042)],.188,rgb('583319'),.129,21,True)
  rail(m,p[0],p[1]+.187,z+.023,.069,.013,.056,'c99b53',.74)
 for end in (-.635,.752):
  tail=p+Z*end
  for shade,shift in [(rgb(c)*1.19,0.),(rgb(c)*.49,.021)]:
   spiral=[]
   for i in range(87):
    a=i*7*pi/86
    spiral.append(tail+(X*cos(a)+Y*sin(a))*(.025+.13*i/86.-shift))
   m.tube(spiral,.012,shade,.537,5,False,(.88,1.04))
def gear(m,h,type0):
 for i in (-1,1):
  for z in [-1.21,1.07]:
   panel(m,i*.74,h+.095,z,.047,.194,.063,'84745b',.74)
  panel(m,i*.74,h+.201,-.12,.034,.04,2.941,'c6b9a8',.74)
 for i in range(6):rail(m,0,h+.13,-1.289+i*.473,1.53,.045,.161,pale)
 if type0==1:
  rail(m,-.33,h+.356,-.24,.685,.376,1.117,'9c602e')
  rail(m,-.33,h+.56,-.24,.691,.056,1.128,'75422a')
  for z in (-.613,.106):panel(m,-.33,h+.379,z,.711,.435,.042,'3b2e26',.537)
  for x in [.124,.49]:
   p=vec(x,h+.346,.0)
   rucksack(m,p,'8a8a63'if x<.4 else 'a4542f')
 if type0==2:
  for j in range(15):
   z=(j-7)*.254;t=z/1.84
   w=.547*(1.-.92*t*t)
   tilt=.236*t*t
   rail(m,0,h+.274+tilt,z,w*2,.241,.257,'a5602c'if j%2 else 'a96c37')
   for s in (-1,1):m.tube([vec(w*s,h+.178+tilt,z-.136),vec(w*s,h+.178+tilt,z+.135)],.024,rgb(heart),.091,5)
  for z in (-1.13,1.13):rail(m,0,h+.335,z,.746,.334,.051,'735031',.53)
def interior(m,high):
 y=1.16 if high else .994
 z=.782 if high else .249
 for sign in (-1.,1.):
  panel(m,sign*.427,y+.031,z,.583,.63,.155,'734432',.537,-.122,.22)
  panel(m,sign*.427,y+.382,z-.113,.419,.156,.119,'7b513a',.537,-.027,.19)
  panel(m,sign*.427,y-.172,z+.29,.512,.175,.643,'684838',.537)
 rail(m,0,y*.83,-.908,1.534,.157,.607,'36342f',.537)
 panel(m,0,y+.011,-1.323,1.534,.512,.181,'6a4e3c',.537)
 rail(m,0,y-.018,z+.81,1.592,.136,.331,'4f3d2e',.81)
 for sign in (-1.,1.):
  for i in range(4):
   x=sign*.731;v=-1.75+i*.094
   panel(m,x,y+(.354 if high else .261),v,.051,.681 if high else .516,.084,'c99867'if i%2 else '966849',.537)
 p=vec(-.416,y+.163,z+.58)
 m.tube([p-Y*.23+Z*.076,p],.041,rgb(iron),.65,8)
 m.tube([p+X*cos(a)*.184+(Y*.142+Z*.096)*sin(a)for a in np.linspace(0.,pi*2,19)],.021,rgb('403630'),.1,6)
def windows(m):
 # Each pillar tracks the slanted superellipse that shapes the windows.
 # The varnished lip rolls onto an inset rubber gasket front and back.
 def pos(a,t,r=0.):
  x=(.941-.06*t+r)*math.copysign(abs(cos(a))**.335,cos(a))
  z=(2.164-.209*t+r)*math.copysign(abs(sin(a))**.335,sin(a))-.054*t
  return vec(x,1.236+.713*t,z)
 for t,r,c in [(-.023,.011,'543f33'),(.965,.008,'513d30'),(.999,.036,'f1d792')]:
  m.tube([pos(a,t,r)for a in np.linspace(0.,6.283,89)],.016,rgb(c),.65,6)
 for sign in (-1,1):
  for side in (0.,pi):
   a=side+.338*sign;b=side+1.215*sign
   for tr,col,r in [([0.,1.],'433432',.019),([.076,.924],'d5c5a9',.034)]:
    for i in range(13):
     u=tr[0]+i/12*(tr[-1]-tr[0]);ang=a*(1.-u)+b*u
     t=1. if i not in (0,12) else .88
     for v in (-.071,1.014):
      x=pos(ang,v,r*t)
      m.point(x,norm(vec(x[0]/.943,0.,x[2]/2.016)),rgb(col),.417,(i/12,v))
     if i:
      q=len(m.p)-1;m.strip(q-3,q-2,q,q-1)
   for f in (.19,.453,.711):
    # Place the vertical frames at a fraction of the full belt length.
    a=side+sign*math.asin(f**(1./.335))
    m.beam(pos(a,-.059,.004),pos(a,1.014,.004),.078,.044,rgb('483d37'),.65,Z,.34)
    m.beam(pos(a,-.061,.019),pos(a,1.014,.018),.049,.031,rgb('e3cea5'),.417,Z,.27)
def bus(c,v):
 m=Model()
 panel(m,0,.384,0,1.61,.232,3.87,'302923',.8)
 shell(m,[(.401,.883,2.127),(.459,.944,2.207),(.816,.961,2.228),(1.143,.972,2.189),(1.197,.938,2.154)],c)
 interior(m,True)
 shell(m,[(1.164,.956,2.19),(1.236,.941,2.164),(1.949,.881,1.955,-.054),(2.014,.846,1.947,-.056)],'313939',.377,.335)
 shell(m,[(1.137,.948,2.198),(1.152,.981,2.23),(1.188,.985,2.229),(1.213,.96,2.21)],'e6d5b3',.65)
 shell(m,[(1.924,.902,1.978,-.057),(1.94,.951,2.019,-.066),(2.085,.881,1.977,-.071),(2.124,.829,1.881,-.068)],'dfd1b5',.417)
 # divided windshield, paint scallops, belt, rear lights and hinged side doors
 m.beam(vec(0,1.169,2.228),vec(0,1.963,1.896),.041,.061,rgb('d1c2ac'),.65,X)
 windows(m)
 for s in [-1,1]:
  for z in [-1.22,-.063,.742]:
   panel(m,s*.974,.839,z,.014,.602,.017,'524334',.65)
  for i in range(6):
   panel(m,s*.96,.937+i*.026,-1.497,.017,.016,.327,'493a2d',.65)
  for i in [-1.,1.]:
   z0=i*1.41
   m.tube([vec(1.001*s,.335+.379*sin(a),z0+.384*cos(a))for a in np.linspace(0.,pi,13)],.028,rgb(c),.417,7,True)
  panel(m,1.11*s,1.605,1.406,.089,.193,.026,'6f8592',.74)
  m.beam(vec(.944*s,1.21,1.52),vec(1.108*s,1.543,1.451),.041,.032,rgb(zinc),.74)
  panel(m,1.109*s,1.61,1.445,.104,.215,.078,iron,.65)
  panel(m,.975*s,.864,.687,.013,.548,.016,'5f5147',.83)
  for z in (.81,.4,-1.03):grip(m,.97*s,1.011,z)
  for z in (-1.22,-.063,.742):
   for y in (.622,1.049):
    panel(m,.975*s,y,z,.021,.055,.067,'ac9674',.74)
    m.tube([vec(.99*s,y-.03,z),vec(.99*s,y+.03,z)],.013,rgb(edge),.74,6)
  panel(m,.973*s,.514,0,.046,.046,2.031,c,.417)
  panel(m,.972*s,1.116,0,.032,.024,2.753,zinc,.74)
  for z in [-1.41,1.41]:
   wheel(m,s*.91,.337,z,.344)
  # chalk stripe
  panel(m,.953*s,.631,0,.018,.032,2.991,'e4cea9',.65)
  for z in (-2.207,2.207):
   if s<0.:rail(m,0,.437,z,1.819,.141,.201,'ccc6af',.74)
   panel(m,.579*s,.44,z,.071,.198,.244,'463c33',.8)
  x=.639*s
  lamp(m,x,.848,2.208,.149)
  lamp(m,x+.026*s,1.055,2.169,.051,2)
  panel(m,s*.689,.82,-2.168,.142,.274,.068,'a7371e',.65)
  panel(m,s*.689,1.021,-2.158,.131,.09,.063,'d57b31',.65)
  for x0 in [.37,.681]:
   dot(m,x0*s,.44,2.308,.018,iron)
   dot(m,x0*s,.44,2.31,.013,zinc)
  m.tube([vec(x*s,.481,2.317-.271*max(.0,x-.829))for x in (.001,.75,.827,.878,.923)],.015,rgb('eee0c5'),.74,7)
  if s<0.:
   rail(m,0,.903,2.226,.56,.159,.012,'352c27',.65)
   for i in range(4):rail(m,0,.838+i*.043,2.241,.547,.013,.022,'c8b59c',.74)
   for i in (-2.,-1.,0.,1.,2.):panel(m,i*.11,.9,2.249,.006,.146,.013,iron,.65)
  m.tube([vec(s*.143,1.227,2.209),vec(s*.718,1.368,2.077)],.008,rgb(iron),.68,6)
  m.tube([vec(s*.342,1.279,2.182),vec(s*.654,1.45,2.095)],.014,rgb(iron),.68,5)
 for j in range(5):rail(m,0,.858+.055*j,-2.238,.79,.016,.012,'39302c',.65)
 for z in [-2.236,2.236]:
  rail(m,0,.613,z,.384,.173,.023,'6a604c',.65)
  rail(m,0,.614,z*1.009,.315,.132,.026,'b49c6b',.65)
 if v:gear(m,2.077,v)
 return m.output()
def wagon(c,rack):
 m=Model()
 panel(m,0,.393,-.024,1.642,.269,3.96,'342e29',.81)
 shell(m,[(.367,.805,2.041),(.431,.876,2.068),(.793,.909,2.109),(.94,.883,2.05),(1.011,.839,1.982)],c,.417,.243)
 interior(m,False)
 shell(m,[(.966,.863,1.571,-.487),(1.51,.759,1.231,-.588),(1.594,.721,1.177,-.587)],'28333b',.377,.241)
 shell(m,[(1.477,.772,1.221,-.576),(1.53,.802,1.283,-.603),(1.592,.758,1.234,-.601),(1.62,.693,1.177,-.621)],c,.417,.314)
 for s in (-1,1):
  for t,y,w in [(-1.91,-1.776,.17),(-1.16,-1.172,.062),(-.206,-.214,.079),(.989,.55,.095)]:
   m.beam(vec(.857*s,.962,t),vec(.757*s,1.552,y),w,.083,rgb(c),.417,Z)
  for z in (-1.324,1.331):wheel(m,s*.863,.322,z,.33)
  panel(m,s*.894,.733,0,.041,.204,3.612,'865436',.103)
  panel(m,s*.914,.843,0,.026,.018,3.423,'c9b899',.74)
  panel(m,s*.91,.648,0,.021,.021,3.621,'b2987e',.74)
  for z in (-.948,.017):grip(m,s*.908,.891,z)
  for x in (.506,.697):
   lamp(m,x*s,.754,2.116,.098)
  panel(m,s*.654,.791,-2.118,.286,.132,.033,'982c23',.65)
  panel(m,s*.487,.797,-2.132,.074,.116,.031,'dc9e3d',.65)
 for z in (-2.119,2.119):rail(m,0,.468,z,1.923,.138,.164,'a79985',.74)
 rail(m,0,.776,2.113,.806,.208,.021,'332d2b',.65)
 for i in range(5):rail(m,0,.694+i*.04,2.135,.811,.014,.019,zinc,.74)
 if rack:gear(m,1.587,1)
 return m.output()
def tent(c):
 m=Model()
 panel(m,0,.056,0,2.354,.134,2.801,'594232',.537)
 # Slightly unequal edge tensions, dipped ridge. Mesh has a separate fly and rolled door.
 for s in (-1,1):
  # Hand-tensioned canvas on three sets of tie points. Small ridges run
  # out from the eyelets, broad scallops hang below the ridge line.
  def fly(t,u):
   z=(2.*u-1.)*1.557
   a=abs(sin(u*2*pi))
   x=t*(1.359-.053*a)
   ripple=.031*sin(7.6*pi*t+1.68*sin(u*pi))*sin(pi*t)*a
   tuck=.043*sin(u*11.*pi+1.7*t+.273*s)*t*t*(.61+.39*cos(u*4.*pi))
   y=.178+1.535*(1.-t)-.137*sin(pi*t)-.125*sin(pi*u)*(1.-t)-.048*t*a+ripple+tuck
   return vec(s*x,y,z)
  H,W=25,14
  for j in range(H+1):
   u=j/H
   for i in range(W+1):
    t=i/W;p=fly(t,u)
    n=norm(s*cross(fly(t,u+.002)-fly(t,u-.002),fly(t+.002,u)-fly(t-.002,u)))
    g=.864+.039*cos(u*4*pi)+.141*(1.-t)+.023*sin(t*5.+u*5.)
    m.point(p,n,rgb(c)*g,.537,(t,u))
    if i and j:
     a=len(m.p)-1;b=a-W-1
     if s==1:m.strip(b-1,a-1,a,b)
     else:m.strip(b-1,b,a,a-1)
  for t in (.011,.987):
   m.tube([fly(t,j/H)+Y*.003 for j in range(H+1)],.015,rgb('d9b372'),.537,6)
  for u in (1/3.,2/3.):
   m.tube([fly(i/W,u)+Y*.005 for i in range(W+1)],.011,rgb(c)*.656,.537,5)
   m.tube([fly(i/W,u+.005)+Y*.007 for i in range(W+1)],.006,rgb(c)*1.091,.537,5)
  for u in (0.,.5,1.):
   a=fly(.975,u)
   m.beam(a-X*s*.061+Y*.094,a+X*s*.041-Y*.039,.091,.024,rgb('a68251'),.537,Z)
   m.tube([a-Y*.017,a+Y*.028],.023,rgb('a4793e'),.74,9,True)
  for d in [-1,1]:
   a=vec(0,1.718,d*1.56);b=vec(s*1.36,.181,d*1.563)
   m.tube([a,b],.022,rgb('cbb381'),.537,6)
   m.tube([a+vec(0,-.102,0),vec(1.47*s,-.042,d*1.995)],.008,rgb('dabe85'),.537,5)
   v=vec(1.46*s,0,d*1.937)
   m.tube([v-.201*Y,v+.137*Y],.019,rgb(cedar),.1,6,True)
  for j in range(3):
   v=Z*((j-1)*1.523)+X*s*1.49
   m.tube([v-X*s*.162+Y*.193,v-Y*.006],.011,rgb('ddca91'),.537,5)
 m.tube([vec(0,1.646,-1.612),vec(0,1.647,1.652)],.039,rgb(cedar),.12,8,True)
 m.tube([vec(0,0,1.631),vec(0,1.766,1.631)],.034,rgb(pale),.12,8,True)
 for s in [-1.,1.]:
  n=Z*s
  v=1.396*s
  m.quad([vec(-1.26,.061,v),vec(1.26,.061,v),vec(0,1.663,v),vec(0,1.659,v)],n,rgb('584436'),.537)
  if s>0:
   for i in [-1,1]:
    m.quad([vec(i*1.279,.08,v+.021),vec(i*.64,.075,v+.037),vec(0,1.663,v+.024),vec(0,1.66,v+.029)],Z,rgb('bf854b'),.537)
    m.tube([vec(i*.678,.094,v+.066),vec(0.,1.665,v+.066)],[.057,.023],rgb('edca7c'),.537,7)
 panel(m,1.604,.183,.675,.648,.372,.37,'b74427',.417)
 rail(m,1.604,.392,.675,.667,.089,.409,'ece0bb',.417)
 panel(m,1.604,.311,.877,.083,.111,.028,zinc,.74)
 return m.output()
def settle(put):
 # Parked outside the through lanes. The amber wagon and fern-coloured camper
 # frame the crosswalk without masking the formation from the road.
 for model,p,a in [
  (wagon('b95631',False),[-25.48,-13.42],51.3),
  (bus('487467',1),[-18.26,-18.97],52.52),
  (wagon('728a88',True),[-26.52,.86],-127.2),
  (wagon('e6d5b0',True),[9.18,-40.21],51.4),
  (bus('bc7d36',0),[16.66,-45.7],52.8),
  (wagon('58766e',False),[31.67,-43.62],-128.3),
  (bus('517f86',1),[-604.42,679.11],-43.2),
  (wagon('be6632',False),[-590.75,670.61],-54),
  (bus('954334',0),[-471.35,642.42],-173),
  (wagon('bd8f36',True),[-382.47,674.64],-11.8),
  (wagon('735343',True),[-444.55,616.68],23.),
  (bus('d48842',2),[-248.82,566.72],-120.),
  (wagon('427271',False),[-119.76,642.6],-52.)]:
  axis=rot(a)
  def lift(v):
   d=(axis@v)[[0,2]]
   return (alt(*(p+d))-alt(*(p-d)))/2
  lean=np.degrees(np.arctan(lift(X)))
  roll=-np.degrees(np.arctan(lift(Z*1.43)/1.43))
  body=swapped(model,rot(0.,lean,roll),O)
  put(body,p,a,4,161,.002)
 for p,a,c in [
  ((-649.64,694.64),137.,'b86a36'),((-619.69,694.13),189.,'7f8454'),
  ((-604.53,698.49),171.,'c88137'),((-567.51,674.26),158.,'627c79'),
  ((-547.28,650.28),48.,'416c75'),((-484.24,665.9),191.,'a66031'),
  ((-553.59,593.37),-117.,'4f9973'),
  ((-431.21,618.21),34.,'617165'),((-255.37,578.94),187.,'b38949'),
  ((-190.85,573.91),135.,'bb6439'),((-166.18,604.5),149.,'678b87')]:
  put(tent(c),p,a,4,121)

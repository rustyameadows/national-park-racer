"""Details of Jumbo Rocks and the trailhead, modelled from the park photographs.
The map locates the sites. The individual fixtures within them are an interpretation.
Local X/Y/Z are right, up and toward the viewer. One unit = one metre."""
from craft import *
import ground as land, courtyard, wayfinding, collections
from plots import art
from scipy.spatial import cKDTree
from functools import cache
from pathlib import Path
cedar='936042'; heart='845439'; pale='c39763';rust='674131';iron='463a33';zinc='c4b9a2';edge='9d8c72';black='282423';paper='e5dace';brass='b59054';concrete='ad9d89'
g=land.load()
def vec(x,y,z):return np.array([x,y,z],float)
def alt(x,z):return float(land.grade(g[:,:,0],np.array([[x,z]]))[0])
def coord(x,z,dy=0):return vec(x,alt(x,z)+dy,z)
def facing(d):return math.degrees(math.atan2(-d[0],d[-1]))
def panel(m,x,y,z,w,h,d,c,kind=.12,slant=0,ch=.1):
 a=vec(x,y,z);b=Y*h/2+Z*slant/2
 m.beam(a-b,a+b,w,d,rgb(c),kind,X,ch)
def rail(m,x,y,z,w,h,d,c,kind=.12,tilt=0):
 a=vec(x,y,z);b=X*w/2+Y*tilt/2
 m.beam(a-b,a+b,h,d,rgb(c),kind,Y,.09)
def badge(m,k,x,y,z,w,h,tilt=0):
 m.plate(vec(x,y,z),X*w/2,(Y*cos(tilt)-Z*sin(tilt))*h/2,rgb('deb997'),.466,wayfinding.uv(k))
def dot(m,x,y,z,r=.014,t=brass):
 o=vec(x,y,z);m.tube([o-Z*.002,o+Z*.008],r,rgb(t),.88,6,True)
def peg(m,x,y,z,h=.83):
 panel(m,x,y+h*.5-.15,z,.117,h+.3,.101,cedar,.12)
 panel(m,x,y+h,z,.106,.028,.087,pale,.12)
def notice(k,w=1.08,h=.59,top=1.83,post=.087,two=True):
 m=Model()
 for s in (-1,1) if two else (0,):
  x=s*w*.365
  panel(m,x,(top-.392)*.5,-.035,post,top+.212,post,'47312a',.1)
  panel(m,x,top-.148,.018,.032,h*.32,.022,iron,.65)
 rail(m,0,top-h*.5,.046,w,h,.052,'664233',.17)
 badge(m,k,0,top-h*.5,.073,w-.01,h-.01)
 for s in (-1,1) if two else (0,):
  for p in (.094,.88):
   dot(m,s*w*.365,top-h*p,.073,.012,'9a8573')
 return m.output()
def pedestal(k):
 m=Model();panel(m,0,.245,0,.124,1.196,.139,heart)
 y=.924;r=.911
 m.beam(Y*y,Y*y+.035*(Z*cos(r)+Y*sin(r)),.58,.343,rgb('56362a'),.13,X)
 badge(m,k,0,y+.037*sin(r),.037*cos(r),.554,.32,r)
 dot(m,0,.763,.068,.022,edge)
 return m.output()
def seat(m,z=0,y=.461,w=2.02,color=concrete):
 # Rounded precast lip over a darker cast underside, then embedded feet.
 rail(m,0,y-.028,z,w-.036,.062,.324,'847769',.8)
 rail(m,0,y+.011,z,w,.081,.351,color,.8)
 for sx in (-1,1):
  x=sx*w*.347
  panel(m,x,(y-.16)*.5,z,.159,y+.091,.294,'968573',.8)
  panel(m,x,y-.078,z,.202,.052,.311,'89786a',.8)
  panel(m,x,.015,z,.198,.161,.332,'806b57',.8)
  # Small countersunk fasteners. Keep the clear seat plane.
  for k in (-1,1):
   p=vec(x,y+.051,z+.109*k)
   m.tube([p,p+Y*.0021],.013,rgb('64554d'),.65,7,True)
   m.tube([p+Y*.002,p+Y*.004],.0085,rgb('c0afa1'),.74,6,True)
def camp_table():
 m=Model()
 for z in [-.729,.729]:seat(m,z,y=.451,w=2.318)
 for x in [-.802,.802]:
  panel(m,x,.322,0,.126,.8,.437,'9c8569',.8)
  panel(m,x,.171,0,.144,.167,1.638,'a48b6e',.8)
 rail(m,0,.756,0,2.337,.11,.805,'b5a289',.8)
 rail(m,0,.711,0,2.253,.086,.734,'b69f83',.8)
 for x in [-.8,.8]:
  for r in [-1.,1.]:
   dot(m,x,.273,.151+.67*r,.019,edge)
 return m.output()
def cook():
 m=Model()
 m.tube([-Y*.19,Y*.704],.056,rgb('483430'),.65,11,True)
 m.tube([Y*.652,Y*.69],.103,rgb(rust),.65,13,True)
 rail(m,0,.711,0,.556,.042,.47,'5c392a',.65)
 for s in (-1,1):panel(m,s*.268,.815,0,.023,.248,.47,'6a3927',.65)
 rail(m,0,.828,-.22,.545,.252,.026,'744533',.65)
 for i in range(10):
  x=(i-4.5)*.048
  m.tube([vec(x,.844,-.192),vec(x,.844,.256)],.0088,rgb('4c443e'),.74,5)
 for z in (-.19,.095,.248):
  rail(m,0,.838,z,.533,.016,.011,'454242',.74)
 for i in [-1,1]:
  x=.201*i
  m.tube([vec(x,.84,.225),vec(x,.874,.313),vec(x,.962,.341),vec(x,1.01,.302),vec(x,1.01,.234)],.011,rgb('544d44'),.74,7,True)
  for s in range(4):m.tube([vec(x,1.01,.229+s*.02),vec(x,1.01,.239+s*.02)],.018,rgb(zinc),.74,6)
 return m.output()
def ring():
 m=Model();c=rgb('653826')
 m.tube([-Y*.061,Y*.229],.397,c,.65,23)
 m.tube([Y*.227,Y*.241],.403,rgb('423329'),.65,23)
 m.tube([-.04*Y,Y*.071],.386,rgb('393534'),.81,21,True)
 for i in range(8):
  v=face(i*pi*.25)
  m.tube([v*.39+Y*.069,v*.402+Y*.069],.023,rgb('242220'),.82,7,True)
 for i in range(5):
  v=face(i*2.1);a=.177*v+Y*.077
  m.tube([a-.155*cross(v,Y),a+.155*cross(v,Y)],.043,rgb(['403736','2e2825'][i%2]),.08,6,True)
 return m.output()
def sitepost(number):
 m=Model()
 peg(m,0.,0.,0.,.829)
 rail(m,0,.693,.061,.182,.136,.03,heart)
 badge(m,23+number,0,.693,.077,.178,.121)
 if number%4!=0:
  m.plate(vec(0,.447,.056),X*.064,Y*.091,rgb(['e3c9a0','ebe4d5','f5db95'][number%3]),.82)
 m.tube([vec(-.033,.539,.056),vec(.034,.539,.056)],.011,rgb(zinc),.88,7,True)
 panel(m,0,.524,.062,.039,.044,.01,edge,.74)
 return m.output()
def stone_border(i,wide=.63):
 m=Model();a=(i*.682%1)
 m.oval(O+Y*.109,np.array([wide,.266+.098*a,.354+a*.142]),rgb(['b38e71','a98063','c69e7f','a37a60'][i%4]),.8,rot(15.-a*30,15.-21*a,3.),sides=9,segments=5,grain=.155)
 return m.output()
def convenience(board=False):
 m=Model()
 panel(m,0,-.037,0,2.78,.181,3.68,'959188',.8)
 panel(m,0,1.175,-.705,2.49,2.341,2.09,'716d64',.8,ch=.041)
 # Recessed shaded porch and clerestory.
 for side in (-1,1):
  panel(m,1.164*side,.913,1.037,.174,1.834,1.465,'6a685e',.8)
  panel(m,1.164*side,2.277,1.037,.174,.279,1.465,'6d685f',.8)
  for z in (.46,1.685):panel(m,1.164*side,1.984,z,.174,.63,.205,'736c62',.8)
  rail(m,.746*side,2.589,0,1.605,.154,3.931,'807c74',.8,-.381*side)
  rail(m,.745*side,2.68,0,1.593,.041,3.908,'807a6e',.8,-.381*side)
 for x in np.arange(-1.221,1.24,.195):
  panel(m,x,2.408-abs(x)*.096,-.719,.199,.649-abs(x)*.213,2.098,'70695e',.8)
 rail(m,0,2.777,0,.172,.101,3.954,'736f68',.8)
 panel(m,0,1.08,.364,1.151,2.139,.066,black,.65)
 panel(m,0,1.079,.412,.979,2.025,.041,'4c4134',.65)
 for y in (.34,1.014,1.754):panel(m,-.501,y,.44,.04,.151,.02,zinc,.73)
 panel(m,.366,1.09,.477,.043,.242,.081,zinc,.74)
 badge(m,6,0,1.529,.436,.446,.21)
 m.tube([vec(-.63,2.31,-1.349),vec(-.63,3.26,-1.349)],.161,rgb(black),.65,13,True)
 m.tube([vec(-.63,3.23,-1.349),vec(-.63,3.29,-1.349)],.175,rgb(iron),.65,13,True)
 if board:
  panel(m,1.271,1.433,-.54,.11,.968,.784,'3e3029')
  panel(m,1.316,1.433,-.54,.04,.847,.683,'dbcbbc',.8)
  for i in range(7):panel(m,1.341,1.76-i*.06,-.54,.014,.014,.51-i%2*.05,'685143',.8)
 return m.output()
def recycle(k):
 m=Model()
 if k:
  for i,s in enumerate([-.72,0,.72]):
   panel(m,s,.552,0,.645,1.22,.661,['465252','454441','374948'][i],.65)
   panel(m,s,1.136,0,.706,.104,.734,'30302b',.65)
   panel(m,s,.941,.337,.49,.173,.027,'202322',.65)
   badge(m,19,s,.744,.335,.417,.18)
 else:
  panel(m,0,.587,0,1.763,1.127,1.039,'485148',.65,ch=.057)
  rail(m,0,1.126,0,1.847,.063,1.123,'252826',.65)
  for s in (-1,1):
   panel(m,s*.868,.464,0,.211,.156,1.098,iron,.65)
   panel(m,s*.462,1.208,0,.889,.118,1.113,'3b3932',.65,-.066)
   for x in (.256,.65):panel(m,x*s,.652,.51,.044,.747,.062,'404336',.65)
  badge(m,19,0,.755,.536,.431,.199)
 return m.output()
def desk(station=0):
 m=Model()
 for s in (-1,1):
  panel(m,s*1.194,1.09,0,.193,2.74,.215,heart)
  rail(m,0,1.28+s*.641,0,2.343,.153,.18,cedar)
  for v in (1.923,.638,2.317):dot(m,1.193*s,v,.108,.03,edge)
  panel(m,s*1.192,.162,0,.227,.349,.259,'51483d',.71)
 panel(m,0,1.274,0,2.267,1.267,.11,'674536')
 if station==0:
  badge(m,12,0,1.284,.065,2.049,1.025)
  rail(m,0,2.23,0,3.107,.296,.271,'56372a')
  rail(m,0,2.456,0,3.056,.116,.281,cedar)
  for i in range(2):
   sx=1 if i else -1
   for k in range(15):
    x=(k-7)*.203
    m.beam(vec(x,2.747,0),vec(x,2.434,sx*.952),.206,.115,rgb(['6a5445','604839','705445'][k%3]),.113,X)
   rail(m,0,2.391,sx*.959,3.16,.145,.122,cedar)
   for s in (-1,1):m.beam(vec(s*1.13,1.881,0),vec(s*1.13,2.399,sx*.744),.112,.105,rgb(heart),.1,X)
  rail(m,0,2.793,0,3.169,.15,.219,heart)
  badge(m,4,0,2.231,.145,1.828,.277)
 else:
  badge(m,13 if station==1 else 12,-.447,1.281,.069,1.195,.932)
  rail(m,0,2.433,0,2.723,.145,.315,cedar)
  for i in range(4):
   x=.423+.431*(i%2);y=1.548-.518*(i//2)
   m.plate(vec(x,y,.069),X*.193,Y*.237,rgb([paper,'e4c77a','d3be90','e7e1d6'][i]),.81)
   badge(m,[15,17,16,14][i],x,y+.043,.076,.349,.238)
   dot(m,x,y+.21,.068,.013,iron)
 return m.output()
def payment():
 m=Model();panel(m,0,.418,0,.167,1.36,.171,'614633')
 panel(m,0,1.049,.012,.511,.462,.371,'68514a',.65)
 rail(m,0,1.297,.023,.582,.056,.48,iron,.65,-.013)
 panel(m,0,1.174,.203,.317,.051,.034,'1f1712',.65)
 badge(m,18,0,.996,.206,.415,.201)
 dot(m,.192,.822,.203,.021,edge)
 return m.output()
def stage():
 m=Model()
 panel(m,0,-.087,0,6.54,.286,5.068,'aaa390',.8)
 panel(m,0,1.604,0,6.096,3.208,4.572,'c1b59f',.855,ch=.023)
 panel(m,0,.075,0,6.119,.164,4.588,'a89578',.8,ch=.017)
 rail(m,0,3.139,0,6.179,.045,4.702,'584838',.65)
 for z in (-1.79,1.19):
  panel(m,3.063,2.874,z,.046,.216,.312,iron,.65)
  for j in range(5):
   panel(m,3.08,2.801+.038*j,z,.033,.019,.305,'7b7264',.65)
 panel(m,3.103,2.446,.56,.11,.176,.293,iron,.65)
 panel(m,3.174,2.419,.56,.047,.098,.201,'c9c2aa',.65)
 rail(m,0,3.225,0,6.286,.143,4.814,'4b4442',.74)
 rail(m,0,3.296,0,6.012,.079,4.627,'544f42',.65)
 panel(m,0,1.28,2.31,4.397,2.51,.116,'6a6256',.65)
 for x in (-2.18,2.18):panel(m,x,1.271,2.417,.11,2.62,.108,'8b8173',.65)
 # Rolled steel shutter with turned back hems and the recessed guide channels.
 for k in range(23):
  y=.137+k*.105
  rail(m,0,y,2.386,4.274,.097,.038,('988e82','9b9187','9d9284','9b9288')[k%4],.65)
  rail(m,0,y-.044,2.404,4.238,.012,.017,'827362',.65)
 for x in (-2.105,2.105):
  panel(m,x,1.274,2.419,.061,2.487,.037,'564f48',.65)
  for y in (.293,.935,1.527,2.271):dot(m,x,y,2.443,.017,zinc)
 rail(m,0,2.537,2.419,4.518,.143,.189,'735e46',.65)
 rail(m,0,2.62,2.44,4.61,.046,.218,'a89884',.65)
 rail(m,0,.11,2.424,4.213,.083,.043,'51473e',.65)
 for x in (-1.59,1.59):
  rail(m,x,.267,2.415,.207,.069,.021,'726555',.65)
  m.tube([vec(x+r,.267,2.42+b) for r,b in ((-.079,0.),(-.067,.051),(.067,.051),(.079,0.))],.011,rgb(iron),.74,6)
  for s in (-1,1):dot(m,x+s*.087,.267,2.423,.008,zinc)
 panel(m,3.072,1.093,.56,.097,2.18,1.09,'877b64',.65)
 panel(m,3.121,1.071,.56,.028,2.11,.996,'aca49b',.65)
 panel(m,3.174,1.064,.904,.042,.177,.05,brass,.74)
 for z in (-.871,.77):
  for x in (-1.771,0,1.771):
   rail(m,x,3.488,z,1.753,.09,1.181,'6c6758',.65,-.17)
   for k in range(4):
    t=(k-1.5)*.426
    rail(m,x+t,3.542-t*.097,z,.418,.032,1.135,'343843',.74,-.041)
    rail(m,x+t,3.565-t*.097,z,.421,.012,.02,'969589',.65,-.041)
 return m.output()
def light():
 m=Model()
 m.tube([Y*-.25,Y*.187],.154,rgb('b8a88d'),.8,11,True)
 panel(m,0,.317,0,.155,.308,.17,iron,.65)
 m.tube([Y*.423,Y*.524],.089,rgb('fcc678'),.61,9,True)
 m.tube([Y*.519,Y*.583],(.101,.081),rgb('6a4331'),.65,9,True)
 return m.output()
def auditorium():
 m=Model();seat(m,0,.421,3.357,'aa9f91')
 return m.output()
def railrun(stakes,wire=True):
 m=Model()
 points=[coord(*p)for p in stakes]
 for j,b in enumerate(points):
  m.beam(b-Y*.29,b+Y*.937,.126,.135,rgb(cedar),.11,X)
  if not j:continue
  a=points[j-1]
  right=norm(cross(a-b,Y))
  for y in (.236,.772):
   m.beam(a+Y*y+right*.079,b+Y*y+right*.079,.122,.067,rgb('b89162'),.1,Y)
   for p in (a,b):
    v=p+Y*y+right*.105
    m.tube([v,v+right*.018],.013,rgb(iron),.71,6,True)
  if wire:
   for y in np.arange(.31,.729,.099):m.tube([a+Y*y,b+Y*y],.0043,rgb('917959'),.74,4)
   for u in np.arange(.07,.95,.065):
    v=a+(b-a)*u;m.tube([v+Y*.262,v+Y*.774],.0038,rgb('8c7357'),.74,4)
 return m.output()
def stop():
 m=Model()
 panel(m,0,.901,0,.115,2.509,.113,heart)
 for r,d,s in [(.415,.06,'b5a793'),(.409,.067,'fff2de'),(.385,.073,'b42f21')]:
  m.tube([vec(0,1.857,d),vec(0,1.857,d+.004)],r,rgb(s),.65,8,True,shade=(1.,1.))
 badge(m,8,0,1.857,.085,.587,.297)
 return m.output()
def build(w):
 from supply import combine
 from courtyard import path,front,court,strips,yaw
 bins=collections.defaultdict(list)
 crop=w.rect
 # group by position, with low-cost visibility cutoffs for very small hardware
 def world(mesh,solid=4,limit=193):
  p=mesh[0];x,y,z=(p.min(0)+p.max(0))*.5
  if crop and not (crop[0]-5<x<crop[2]+5 and crop[1]-5<z<crop[3]+5):return
  bins[int(x//29),int(z//29),solid,limit].append(mesh)
 def put(mesh,p,a,solid=4,limit=193,adjust=.0):
  obj=swapped(mesh,rot(a),coord(*p,adjust))
  if not crop and np.any(np.abs(obj[3][:,3]-.377)<.005):
   # Glass goes into the clearcoat pass once everything behind it has depth.
   v,f,n,t,h=obj
   mask=np.abs(t[f[:,0],3]-.377)<.005
   def selected(select):
    used,local=np.unique(f[select],return_inverse=True)
    return v[used],local.reshape(-1,3),n[used],t[used],h[used]
   w.put(selected(mask),11,'details',lod=(0,limit))
   obj=selected(~mask)
  world(obj,solid,limit)
 # At the crosswalk, the signs sit clear of the main path, left and right.
 put(notice(0,1.143,.671,2.086,.106),[3.51,-19.63],145,4)
 m=Model();peg(m,0,0,0,1.14);rail(m,0,1.024,.05,.146,.179,.038,'653325')
 put(m.output(),[.684,-15.03],145,None,72)
 put(notice(1,1.125,.682,1.71),[11.2,-15.32],103,4)
 put(notice(2,2.23,.787,2.36),[75.64,-92.73],-126,4,239)
 put(notice(9,.931,.504,1.49),[-24.011,-30.26],-21,4)
 put(notice(0,.94,.55,1.63),[-8.68,-32.72],-27,4)
 put(notice(4,1.68,.84,2.07),[-783.89,627.52],-139,4,227)
 put(notice(3,1.18,.569,1.625),[-781.92,620.485],-38,4)
 world(railrun([(-7.76,-33.3),(-6.12,-34.03),(-4.653,-34.91),(-3.24,-35.93)]),4,88)
 world(railrun([(-17.5,-23.97),(-19.149,-23.15),(-20.78,-22.61),(-22.56,-22.42)]),4,88)
 # Small waysides in the spirit of the botanical panels documented along the path.
 for d,t,k in [(104,-2.47,17),(165,2.57,14),(324,-2.51,16),(515,2.51,17),(718,-2.49,15),(1521,-2.73,15),(1776,2.51,17),(2054,-2.46,16),(2203,2.44,14),(2315,2.44,15),(2588,-2.74,16)]:
  p=land.pose(d,t)[[0,2]]
  put(pedestal(k),p,facing(land.at(d-1.7)[[0,2]]-p),None,61)
 if not crop:
  # A small, sloping amphitheater. Twenty-six precast benches in six rows,
  # separated at the centre by an aisle.
  put(stage(),court,yaw,4,315)
  put(cook(),court+[ -4.16,4.41],172,4,75)
  bench=auditorium()
  n=0
  for i,row in enumerate([4,4,4,4,4,6]):
   R=10.52+1.77*i
   for j in range(row):
    s=((j-(row-1)*.5)*3.87+(1.05 if j>=row/2 else -1.05))/R
    q=court+np.array([[cos(s),-sin(s)],[sin(s),cos(s)]])@front*R
    put(bench,q,yaw+180+math.degrees(s),4,126)
    n+=1
  assert n==26
  bulb=light()
  for i in range(19,len(path)-62,21):
   t=path[i+1]-path[i-1];q=path[i]+1.623*norm(np.array([t[1],-t[0]]))
   put(bulb,q,facing(q-path[i]),None,65)
  put(notice(5,1.372,.484,1.41),[-216.93,572.37],-154,4)
  put(notice(3,1.286,.62,1.735),[-199.02,554.41],17,4)
  put(notice(7,.753,.419,1.369,.071,False),[-226.321,569.93],-157,4)
  put(notice(7,.819,.483,1.612,.071,False),[-608.56,658.32],-28,4)
  for x,z,l,h,a in strips:
   if l<7:continue
   # Each stripe follows the same surface grid that carries the wheels.
   m=Model();n=max(2,int(l/3.07));A=rot(a)
   for i in range(n+1):
    u=l*(i/n-.5)*.891
    for r in range(9):
     t=(r/9-.44)*h*.83
     points=np.array([A@vec(u+du,0.,t+dv)+vec(x,0,z)for du,dv in [(-.041,0),(-.041,h*.83/9),(.041,h*.83/9),(.041,0)]])
     if max(land.grade(g[:,:,2],points[:,[0,2]]))>-.12:continue
     points[:,1]=land.grade(g[:,:,0],points[:,[0,2]])+.014
     m.quad(points,Y,rgb('d0c8ac'),.8)
   if m.p:world(m.output(),None,85)
  access=np.concatenate([a[:,:2]for a in land.camp_roads]);ct=cKDTree(access)
  table,stove,fire=camp_table(),cook(),ring();signs=0
  for title,p,a,_ in art():
   near=access[int(ct.query(p)[1])]
   direction=norm(near-p);side=np.array([-direction[1],direction[0]])
   if title.isdigit():
    i=int(title);turn=1. if i%2 else -1.
    put(table,p,a,4,117)
    offset=2.41 if i%3 else 2.79
    put(stove,p+direction*offset+side*turn*.98,facing(direction*-.61-side*turn),4,81)
    put(fire,p+direction*(1.56 if i%3 else -.842)-side*turn*2.412,a,4,63)
    p1=p+direction*min(np.linalg.norm(near-p)-4.475,3.22)+side*turn*2.066
    put(sitepost(i),p1,facing(direction),None,72)
    signs+=1
    for j in [0,1,2]:
     p2=p1+side*(j-1)*1.658+direction*.842
     if land.grade(g[:,:,2],p2[None])[0]>.984:
      put(stone_border(i+j,[.53,.419,.691][j]),p2,facing(direction)+i%16-6,4,99)
   elif title.startswith('JR'):
    put(convenience(title=='JR10'),p,facing(direction),4,223)
   elif title in ('bins','litter'):
    put(recycle(title=='bins'),p,facing(direction),4,123)
   elif title in ('info','board'):
    put(desk(0 if title=='info' else 1),p,facing(direction),4,194)
   elif title=='nature':put(pedestal(15),p,facing(direction),None,71)
   elif title=='pay':put(payment(),p,facing(direction),4,126)
   elif title=='stop':put(stop(),p,55.,4)
  assert signs==124
  put(desk(2),[-711.873,672.03],169,4)
  put(bench,[-723.19,671.52],-1.,4,104)
  world(railrun([(-730,676),(-728,676.1),(-726,675.91),(-724.,675.61),(-722,675.4),(-720,675.14),(-718,674.94),(-716,674.704),(-714,674.472),(-712,674.113),(-710,673.741)],False),4)
  if Path('src/visitors.py').exists():
   import visitors
   visitors.settle(put)
 for (_,_,solid,limit),meshes in bins.items():
  mm=combine(meshes)
  w.put(mm,5,'details',lod=(0,limit),fence=solid)
 w.log('fixtures',len(bins),sum(len(t)for t in bins.values()))

"""Details of Jumbo Rocks and the trailhead, modelled from the park photographs.
The map locates the sites. The individual fixtures within them are an interpretation.
Local X/Y/Z are right, up and toward the viewer. One unit = one metre."""
from craft import *
import ground as land, courtyard, wayfinding, collections
from plots import art,fittings,plan,point,records,origin,tables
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
def camp_table(number):
 m=Model()
 # Four slender planks of cast aggregate and two cantilevered seats.
 # The front of the tabletop carries the little number plate.
 for z in (-.668,.668):
  rail(m,0,.417,z,2.267,.085,.303,'ab977f',.825)
  rail(m,0,.375,z,2.198,.061,.282,'8d7862',.83)
 for x in (-.646,.646):
  for side in (-1,1):
   m.beam(vec(x,-.087,.492*side),vec(x,.702,.201*side),.147,.164,rgb('997961'),.816,X,.13)
   panel(m,x,.301,.637*side,.145,.106,.345,'9b7967',.82)
  panel(m,x,.246,0,.154,.117,1.45,'967659',.82)
  panel(m,x,.653,0,.168,.105,.821,'886c59',.82)
  for z in (-.61,.61):
   m.tube([vec(x,.453,z),vec(x,.46,z)],.014,rgb('604332'),.67,6,True)
 for j in range(4):
  z=(j-1.5)*.192
  rail(m,0,.721,z,2.279,.078,.184,['b39f84','b7a084','bca88c','b7a48c'][j],.815)
  for x in (-.645,.645):
   m.tube([vec(x,.757,z),vec(x,.762,z)],.011,rgb('726454'),.73,6,True)
 if number:
  rail(m,-.893,.721,.38,.133,.074,.014,'594330',.65)
  badge(m,number+23,-.893,.721,.389,.121,.066)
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
def ring(raised=False):
 m=Model()
 lip=.292 if raised else 0.
 radius=.482 if raised else .397
 if raised:
  m.tube([-.132*Y,Y*.263,Y*.296],(.61,.609,.574),rgb('aa8975'),.84,32,True)
 m.tube([Y*(lip-.048),Y*(lip+.252)],radius,rgb('55362a'),.65,22)
 m.tube([Y*(lip+.251),Y*(lip+.266)],radius+.008,rgb('342c27'),.65,22)
 m.tube([Y*(lip-.018),Y*(lip+.06)],radius-.011,rgb('2a2724'),.81,20,True)
 for i in range(8):
  v=face(i*pi*.25)
  m.tube([v*(radius-.009)+Y*(lip+.082),v*(radius+.007)+Y*(lip+.082)],.027,rgb('272324'),.81,7,True)
 # Swing-out grate on a pivot post, soot-darkened rim and lifting eye.
 dx=radius*.877
 for z in (-.144,.136):
  m.tube([vec(-dx,lip+.276,z),vec(dx,lip+.276,z)],.012,rgb('382d24'),.69,6)
 for i in range(-5,6):
  x=dx*.194*i
  m.tube([vec(x,lip+.289,-.182),vec(x,lip+.289,.173)],.0089,rgb('483b32'),.68,5)
 m.tube([vec(dx,lip+.103,-.145),vec(dx,lip+.391,-.145)],.021,rgb('392c2a'),.66,7,True)
 m.tube([vec(dx-.01,lip+.276,.133),vec(dx+.162,lip+.272,.133),vec(dx+.17,lip+.312,.133)],.011,rgb('493f37'),.65,6)
 return m.output()
def sitepost(number):
 m=Model()
 peg(m,0.,0.,0.,.829)
 rail(m,0,.693,.061,.182,.136,.03,heart)
 badge(m,23+number,0,.693,.077,.178,.121)
 if number==93:
  rail(m,0,.459,.061,.244,.156,.023,'7d3520',.155)
  badge(m,20,0,.459,.074,.242,.154)
  for x in (-.101,.101):dot(m,x,.457,.075,.006,zinc)
  return swapped(m.output(),rot(0,8),O)
 if number%4!=0:
  m.plate(vec(0,.447,.056),X*.064,Y*.091,rgb(['e3c9a0','ebe4d5','f5db95'][number%3]),.82)
 m.tube([vec(-.033,.539,.056),vec(.034,.539,.056)],.011,rgb(zinc),.88,7,True)
 panel(m,0,.524,.062,.039,.044,.01,edge,.74)
 return m.output()
def stone_border(i,wide=.63):
 m=Model();a=(i*.682%1)
 m.oval(O+Y*.109,np.array([wide,.266+.098*a,.354+a*.142]),rgb(['b38e71','a98063','c69e7f','a37a60'][i%4]),.8,rot(15.-a*30,15.-21*a,3.),sides=9,segments=5,grain=.155)
 return m.output()
# Architectural studies. The coordinate origin is the surveyed roof
# centre. Local +x is across the gable and +z faces the lane.
def convenience(number):
 m=Model()
 v=records('vaults')[number]
 slope=float(v['slope'])
 def sign(face,x,y,z,w,h,key):
  m.plate(vec(x,y,z),-Z*(face*w*.5),Y*h*.5,rgb('e0ddc5'),.466,wayfinding.uv(key))
 panel(m,0,-.083,0,4.64,.198,2.923,'b4a693',.8)
 # The roof falls 0.51 m over each HALF of the 4.44 m facade.
 # The front gable opens onto the porch, with a privacy screen
 # across the back under the high slot.
 peak=float(v['Yapex'])-float(v['floorApprox'])
 def roof(x):return peak-slope*abs(x)
 panel(m,-.782,1.086,0,2.613,2.172,2.587,'7e7e74',.84,ch=.019)
 panel(m,1.27,.87,-1.205,1.555,1.76,.175,'7e7e74',.83,ch=.023)
 panel(m,1.969,.862,0,.172,1.77,2.58,'7c7c70',.84,ch=.033)
 for z in (-1.205,1.205):
  panel(m,1.976,1.93,z,.166,.514,.173,'79776f',.84,ch=.025)
  panel(m,.469,2.162,z,.174,.776,.176,'79776f',.84,ch=.024)
 for side in (-1,1):
  x=side*2.225
  for t,w,b,color in [(-.118,2.947,.165,'62625e'),(-.044,3.014,.088,'85847d')]:
   m.beam(vec(0,peak+t,0),vec(x,roof(x)+t,0),w,b,rgb(color),.83,Z,.03)
  panel(m,x,roof(x)-.116,0,.063,.203,3.041,'585754',.79,ch=.03)
  for z in (-1.477,1.477):
   m.beam(vec(0,peak-.096,z),vec(x,roof(x)-.096,z),.066,.192,rgb('555654'),.78,Z,.033)
  for z in (-1.192,-.037,1.192):
   m.beam(vec(0,peak-.201,z),vec(x*.91,roof(x*.91)-.201,z),.122,.119,rgb('534e48'),.8,Z)
  # Stepped infill sits inside the fascia. Slot glazing only over cubicle.
  for i in range(14 if side<0 else 4):
   x=side*(i+.5)*.148
   y=roof(x)-.134
   panel(m,x,(2.07+y)*.5,0,.155,y-2.07,2.575,'77766c',.83,ch=.016)
  rail(m,-1.021,2.063,side*1.3,1.273,.209,.04,'48433c',.65)
  rail(m,-1.021,2.068,side*1.328,1.186,.147,.022,'424543',.77)
  rail(m,-1.021,1.962,side*1.334,1.284,.021,.095,'a29b8b',.77)
  panel(m,-.052,1.372,side*1.306,.339,.647,.051,'302e29',.65)
  # Two stacked symbols with the access mark above the restroom sign.
  m.plate(vec(-.052,1.372,side*1.335),X*.153*side,Y*.304,rgb('dfcba4'),.466,wayfinding.uv(149))
 panel(m,0,peak-.022,0,.125,.061,3.041,'87877f',.78,ch=.08)
 panel(m,1.969,2.098,0,.165,.121,2.55,'656158',.82,ch=.02)
 # The steel door and recessed fittings are on the porch side.
 panel(m,.527,1.073,0,.081,2.158,1.103,'35312e',.75)
 panel(m,.589,1.05,0,.044,2.061,.972,'50443a',.65)
 for y in (.33,.943,1.777):panel(m,.621,y,-.478,.024,.142,.04,'827765',.73)
 for y in (.926,1.102):
  m.tube([vec(.621,y,.312),vec(.735,y,.312)],.02,rgb(zinc),.76,7,True)
 panel(m,.73,1.015,.312,.034,.226,.046,zinc,.71)
 sign(1,.614,1.56,0,.413,.218,6)
 # Pipe position is registered independently of the nominal gable end.
 a=float(v['degCwEast'])+(180 if int(v['ventEnd'])>0 else 0)
 d=rot(-a)@vec(float(v['ventX'])-float(v['x']),0,float(v['ventZ'])-float(v['z']))
 m.tube([d,d+Y*3.644],.158,rgb('292826'),.69,15,True)
 for h in (.085,1.656,2.61,3.629):
  m.tube([d+Y*h,d+Y*(h+.041)],.174,rgb('322e2a'),.65,14,True)
 if not number:
  panel(m,-1.046,1.489,1.316,.724,.962,.063,'342e28',.78)
  panel(m,-1.046,1.489,1.351,.599,.85,.034,'ded5bf',.81)
  for k in range(8):rail(m,-1.081,1.811-k*.034,1.374,.401-.057*(k%3),.008,.009,'776c58',.8)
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
def reserved():
 m=Model()
 panel(m,0,.603,0,.074,1.65,.075,'403b36',.65)
 for y,w,h,k in [(1.341,.456,.254,148),(.878,.332,.348,150)]:
  panel(m,0,y,.045,w,h,.025,'335888',.67)
  badge(m,k,0,y,.061,w-.005,h-.004)
  for s in (1,-1):dot(m,0,y+s*(h*.5-.018),.064,.007,'848687')
 return m.output()

def station():
 # Three exposed timbers carry two faces. The two-sided hip roof
 # points over the payment apron. J0, 2020 inventory, references K and N.
 m=Model()
 for x,z in [(-1,.722),(1,.722),(-1,-.722)]:
  panel(m,x,.989,z,.129,2.672,.139,'564134',.117)
  panel(m,x,.098,z,.167,.265,.177,'39322b',.67)
  for v in (.684,1.88,2.12):dot(m,x,v,z+.071,.023,edge)
 for z in (-.737,.737):
  rail(m,0,2.079,z,2.434,.158,.139,'4d3931')
 for x in (-1,1):
  m.beam(vec(x,2.087,-.883),vec(x,2.087,.883),.158,.161,rgb('4b342c'),.115,X)
 for side in (-1.,1.):
  for j in range(13):
   x=.195*(j-6)
   m.beam(vec(x,2.629,0),vec(x,2.169,side*1.14),.197,.097,rgb(['604c3f','665043','574337'][j%3]),.13,X)
  rail(m,0,2.143,side*1.14,2.616,.11,.106,'382c27',.11)
  for x in (-1.,1.):
   m.beam(vec(x,1.91,side*.71),vec(x,2.112,side*.974),.081,.079,rgb('5e4531'),.11,X)
 rail(m,0,2.678,0,2.607,.056,.199,'4c3b31',.11)
 rail(m,0,1.334,.729,1.932,1.355,.096,'443a2e')
 badge(m,12,0,1.375,.784,1.756,1.093)
 panel(m,-1.,1.33,0,.079,1.35,1.398,'503a2d')
 m.plate(vec(-1.043,1.43,0),Z*.609,Y*.457,rgb('deb997'),.466,wayfinding.uv(13))
 for x in (-.915,.92):panel(m,x,1.309,.78,.039,1.349,.055,'3c3025')
 return m.output()

def information():
 m=Model()
 for s in (-1,1):panel(m,.672*s,.816,0,.139,2.174,.124,'4b3529')
 rail(m,0,1.39,0,1.546,.969,.136,'514231')
 rail(m,0,1.892,0,1.662,.062,.195,'39291e')
 badge(m,151,0,1.755,.088,.924,.196)
 for i,c in enumerate(['dbd4b8','d0a567','91a5b7','efeee4','d4c4a4']):
  x=.278*(i-2);y=1.372+.038*(i%2)
  rail(m,x,y,.082,.255,.384,.021,c,.82)
  for j in range(7):rail(m,x,y+.126-j*.039,.095,.178 if j%3 else .152,.008,.004,'807a70',.8)
  dot(m,x,y+.163,.106,.009,iron)
 return m.output()

def payment():
 m=Model()
 panel(m,0,.39,0,.303,.999,.287,'777d78',.68)
 panel(m,0,.864,.006,.339,.104,.331,'c0ad88',.71)
 panel(m,0,.741,.147,.218,.083,.037,'292220',.67)
 panel(m,0,.46,.15,.225,.406,.019,'626865',.68)
 panel(m,0,.465,.165,.193,.378,.014,'7f8680',.65)
 dot(m,.061,.464,.171,.017,iron)
 panel(m,0,.021,0,.391,.069,.372,'ae9c85',.84)
 return m.output()

def stripe(coords,w=.087,color='e0d9bd',high=.019):
 # A short strip follows the same triangles as the wheels. Vertices
 # stay on the ground at the high end of a sloping parking place.
 m=Model();p=land.sample(np.asarray(coords)-origin,.26,.18)
 for a,b in zip(p,p[1:]):
  dx,dz=b-a;t=norm(np.array([-dz,dx]))*w/2
  q=np.array([coord(x,z,high)for x,z in [a-t,a+t,b+t,b-t]])
  m.quad(q,Y,rgb(color),.829)
 return m.output()

def curb(coords):
 m=Model()
 for a,b in zip(coords,coords[1:]):
  seg=land.sample(np.asarray([a,b])-origin,.74,.13)
  for u,v in zip(seg,seg[1:]):
   m.beam(coord(*u,.027),coord(*v,.027),.155,.197,rgb('854b39'),.82,Y)
 return m.output()

def stage():
 # 13ST. Stage fronts WNW. The roll-up, sconce, vents and side door
 # are visible together looking across the central aisle.
 m=Model()
 panel(m,0,-.13,0,5.97,.327,4.187,'aaa290',.813,ch=.02)
 panel(m,0,1.85,0,5.45,3.77,3.398,'cec0a6',.84,ch=.018)
 panel(m,0,.079,0,5.498,.17,3.427,'b9a786',.82,ch=.03)
 for x in (-2.725,2.725):
  for z in (-1.099,1.005):
   panel(m,x,3.467,z,.082,.266,.326,'3e3936',.68)
   for j in range(6):panel(m,x*1.013,3.37+.038*j,z,.034,.017,.327,'635744',.69)
 panel(m,2.792,2.681,.175,.125,.195,.297,'3b302a',.69)
 panel(m,2.865,2.649,.175,.045,.107,.227,'c9c2aa',.65)
 for z in (-1.746,1.74):rail(m,0,3.68+z*.039,z,5.664,.148,.142,'574b44',.79)
 for x in np.arange(-3.09,3.15,.48):
  m.beam(vec(x,3.648,-2.147),vec(x,3.826,2.147),.07,.112,rgb('54483c'),.11,X)
 m.beam(vec(0,3.732,-2.234),vec(0,3.91,2.234),6.69,.126,rgb('423e3b'),.65,X,.028)
 m.beam(vec(0,3.817,-2.21),vec(0,3.989,2.21),6.641,.063,rgb('777262'),.78,X,.031)
 panel(m,0,1.483,1.716,4.33,2.913,.107,'51483c',.65)
 for x in (-2.127,2.127):
  panel(m,x,1.481,1.783,.113,2.894,.102,'88745f',.65)
  panel(m,x*.962,1.489,1.825,.062,2.898,.027,'473d34',.65)
  for y in (.321,1.017,1.738,2.553):dot(m,x,y,1.835,.017,zinc)
 for k in range(27):
  y=.151+k*.101
  rail(m,0,y,1.788,4.112,.096,.038,('a8967e','ab9a82','ad9d86','ac9b80')[k%4],.65)
  rail(m,0,y-.044,1.802,4.107,.011,.022,'8b7b64',.65)
 rail(m,0,2.882,1.819,4.43,.16,.192,'785c45',.65)
 rail(m,0,2.965,1.827,4.515,.056,.207,'998970',.65)
 rail(m,0,.081,1.836,4.171,.08,.039,'463c34',.65)
 for x in (-1.59,1.59):
  rail(m,x,.236,1.83,.207,.069,.021,'726555',.65)
  m.tube([vec(x+r,.233,1.847+b) for r,b in ((-.079,0.),(-.067,.051),(.067,.051),(.079,0.))],.011,rgb(iron),.74,6,True)
 panel(m,2.759,1.116,.151,.097,2.23,1.077,'877b64',.65)
 panel(m,2.814,1.09,.151,.028,2.144,1.004,'b9ac93',.65)
 panel(m,2.851,1.046,-.193,.054,.196,.047,brass,.74)
 # The arrays run east–west, independently of the rotation of the walls.
 A=rot(-103.)
 for index,key in enumerate(['north','south']):
  corners=np.array(plan('stage')['solar'][key])
  u,v=corners.mean(0)-origin-courtyard.court
  W,D=np.ptp(corners,axis=0)
  center=A@vec(u,4.445 if index==0 else 4.298,v)
  def vertex(x,z):return center+A@vec(x,-.204*z,z)
  for side in (-1,1):
   x=W*.417*side
   m.beam(vertex(x,-D*.44),vertex(x,-D*.44)-Y*.717,.079,.077,rgb('676055'),.69,X)
  n=5 if index==0 else 3
  for j in range(n):
   x=W*((j+.5)/n-.5)
   m.beam(vertex(x,-D/2),vertex(x,D/2),W/n-.024,.083,rgb('333b40'),.75,A@X)
   for z in (-.5,0,.5):
    c=vertex(x,z*D)+.042*Y;arm=A@X*W/(2*n)
    m.beam(c-arm,c+arm,.021,.019,rgb('979181'),.67,Y)
 return m.output()

def auditorium(length=2.08):
 m=Model()
 rail(m,0,.342,0,length,.096,.348,'b5a693',.81)
 rail(m,0,.301,0,length-.029,.039,.325,'897662',.81)
 count=2 if length<3 else 3 if length<5 else 4
 for x in np.linspace(-length*.5+.43,length*.5-.43,count):
  panel(m,x,-.116,0,.196,.845,.31,'9c8d7c',.81)
  panel(m,x,.25,0,.234,.076,.328,'958573',.81)
  for z in (-.093,.093):
   p=vec(x,.39,z)
   m.tube([p,p+Y*.004],.012,rgb('6e6255'),.68,6,True)
 return m.output()

def light():
 m=Model()
 m.tube([Y*-.25,Y*.127],.178,rgb('b8a88d'),.81,12,True)
 panel(m,0,.237,0,.205,.282,.204,'815239',.12)
 panel(m,0,.441,0,.181,.146,.128,'443831',.67)
 panel(m,0,.447,.062,.167,.104,.051,'302924',.69)
 panel(m,0,.461,.094,.149,.025,.046,'edd7ae',.68)
 panel(m,0,.513,0,.229,.058,.225,'704631',.12)
 dot(m,0,.315,.113,.016,iron)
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
 from courtyard import court,yaw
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
  # Each slab has its own length, orientation, and surveyed top.
  put(stage(),court,yaw,4,315,14.89-alt(*court))
  def pos(x,z):return np.array([x,z])-origin
  put(ring(),pos(10062.75,2429.6),169,4,85)
  for slab in records('26-benches'):
   p=point(slab)
   h=float(slab['topY'])-1316.39-alt(*p)
   put(auditorium(float(slab['length'])),p,float(slab['cwFromEast']),4,149,h)
  bulb=light()
  for x,z,a in [(10053.88,2432.16,148),(10068.18,2407.1,-25),(10074.23,2405.98,-16)]:
   put(bulb,pos(x,z),a,None,65)
  put(notice(5,1.372,.484,1.41),pos(10102.17,2370.82),-173,4)
  put(notice(3,1.66,.818,1.78),pos(10123.44,2353.81),40.5,4)
  put(notice(7,.753,.419,1.369,.071,False),pos(10096.2,2366.29),-160,4)
  m=Model()
  panel(m,0,.817,0,.058,2.271,.049,'675f51',.67)
  panel(m,0,1.711,-.034,.325,.45,.023,'e7e0ca',.78)
  for i in range(6):
   rail(m,0,1.863-.054*i,-.049,.213 if i!=2 else .157,.012,.01,'934632',.73)
  put(m.output(),pos(10107.59,2371.4),-4,4,95)
  for u,v in [(10100.0,2366.1),(10103.4,2366.26),(10106.8,2366.14)]:
   world(stripe([[u,v],[u-.12,2370.16]],.094),None,93)
  control=plan('roads-final')['station']['controls']
  put(station(),pos(9612.98,2469.35),137,4,196)
  put(information(),pos(9598.18,2475.7),173,4,136)
  for x,z in [(9596.44,2474.33),(9595.25,2474.36)]:put(payment(),pos(x,z),181,4,98)
  put(auditorium(),pos(9606.43,2471.43),117,4,107)
  put(notice(18,.419,1.151,2.292,.095,False),pos(9596.06,2475.91),158,4,136)
  world(railrun(np.array(control['hostFence'])-origin,False),4,163)
  for run in [control['asphaltRightEdge'][:7],control['asphaltRightEdge'][7:14]]:world(curb(run),None,125)
  world(stripe(control['inboundWhiteStripe'],.122),None,145)
  world(stripe(control['stopStripe'],.34),None,105)
  for segment in control['crossingEdges']:world(stripe(segment,.146),None,113)
  for key in ('apron','fan','fin'):
   data=plan(key+'-stripes')
   for segment in data.get('stripes',data.get('segments')):world(stripe(segment),None,113)
  m=Model()
  tangent=rot(-31)
  corner=pos(9718.19,2461.77)
  # Drape across the curved lip so the blue paint does not sink below grade.
  for row in range(5):
   for col in range(6):
    coords=[];tex=[]
    for i,j in ((0,0),(1,0),(1,1),(0,1)):
     u,v=(col+i)/6,(row+j)/5
     x,z=corner+(tangent@vec(1.46*(u-.5),0,1.19*(.5-v)))[[0,2]]
     coords.append(coord(x,z,.029))
     t=wayfinding.uv(150)
     tex.append([t[0][0]*(1-u)+t[1][0]*u,t[0][1]*(1-v)+t[3][1]*v])
    m.quad(coords,Y,rgb('deb997'),.466,tex)
  world(m.output(),None,89)
  access=np.concatenate([a[:,:2]for a in land.camp_roads]);ct=cKDTree(access)
  stove,fire=cook(),ring()
  count=0
  for title,p,a,_ in art():
   near=access[int(ct.query(p)[1])]
   direction=norm(near-p)
   if title.isdigit():
    i=int(title)
    marker,grill,pit=fittings(title,p)
    # Only the lettering varies. Reuse the topology and plank UVs.
    put(camp_table(i),p,a,4,128)
    put(stove,grill,51 if i==122 else facing(norm(p-grill)),4,89)
    put(ring(True) if i==122 else fire,pit,a,4,71)
    if i==122:put(reserved(),marker,-29,4,118)
    else:
     towards=access[int(ct.query(marker)[1])]-marker
     put(sitepost(i),marker,facing(towards),None,85)
    count+=1
   elif title.startswith('JR'):
    put(convenience(int(title[2:])),p,a,4,223)
   elif title in ('bins','litter'):
    put(recycle(title=='bins'),p,facing(direction),4,123)
   elif title=='stop':put(stop(),p,55.,4)
  assert count==124
  if Path('src/visitors.py').exists():
   import visitors
   visitors.settle(put)
 for (_,_,solid,limit),meshes in bins.items():
  mm=combine(meshes)
  w.put(mm,5,'details',lod=(0,limit),fence=solid)
 w.log('fixtures',len(bins),sum(len(t)for t in bins.values()))

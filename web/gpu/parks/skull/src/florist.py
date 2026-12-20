"""Planting and ground dressing for an authored desert trail.
*.flora names individual plants. *.garden describes companion brush patches,
gravel, annuals and road verges. All layout operates on the artist's ground.
"""
from craft import *
import canopy,collections,ctypes as c
from ground import grade,load,x0,z0,ZH,XW,base,walks,camp_roads,boulevard,L,half,leng
from granite import box
from pathlib import Path
S=1.62
def chip(key,lod):
 p,f=box((3 if key in (1,3) else 2) if lod==0 else 1)
 n=p.copy()
 p=p*np.array([.67,.54,.48])
 p*=1+np.sin(p*[7.3,8.4,6.1]+key*.76)*.144
 p[:,1]=p[:,1]*.85+.022+.065*p[:,2]-.043*p[:,0]
 p[:,0]+=.07*np.sin(p[:,2]*7.4+key*.982)
 p[:,1]=np.minimum(p[:,1],.413-p[:,2]*(.082 if key in (1,2)else -.033))
 tint=rgb(['b7957f','d1ae8c','a27758','ceb299'][key%4])
 ink=np.column_stack([(n[:,1:2]*.243+.873)*tint,np.full(len(n),.07)])
 return p.astype('f'),f,n,ink,p[:,[0,2]]
def stock(k):
 if k.startswith('grit'):
  reach={'grit0':29,'grit1':49,'grit2':34,'grit3':87}[k]
  return [(chip(int(k[-1]),0),(0,reach))]
 models=[canopy.plant(k,j)for j in range(3)]
 if k in ('oak','juniper','joshua'):steps=(0,42,91,307)
 elif k in ('almond','sage','broom','claw'):steps=(0,28,63,182)
 elif k in ('pear','yucca'):steps=(0,32,77,151 if k=='yucca' else 69)
 else:steps=(0,17,42,69)
 return [(m,(a,b))for m,a,b in zip(models,steps,steps[1:]) if b>a]
def plant_site(w):
 g=load();rng=np.random.default_rng(11863)
 # Test crowns and feet against all rock collision meshes.
 rock=np.empty((ZH,XW),'f')
 w.scene.height_grid(XW,ZH,x0,z0,.5,rock.ctypes.data)
 raw=collections.defaultdict(list)
 table=[]
 def bunch(species,x,z,s,theta,priority=False):
  if w.rect:
   a,b,c_,d=w.rect
   if x<a-8 or z<b-8 or x>c_+8 or z>d+8:return
  if not priority:
   s*={'oak':.692,'claw':.874,'juniper':.87,'yucca':.922,'sage':.91,'grit3':.86}.get(species,1.)
  raw[species].append((x,z,s,theta,priority))
 for name in sorted(Path("art").glob("*.flora")):
  for ln in name.read_text().splitlines():
   values=ln.split('#')[0].strip().split()
   if values:bunch(values[0],*map(float,values[1:]),{"porch":2,"jumbo":3}.get(name.stem,1))
 crop_count=sum(len(a)for a in raw.values())
 # Garden plans are small overlapping drifts. Irregular gaps are as important as density.
 for name in sorted(Path("art").glob("*.garden")):
  source=rng
  if name.stem not in ('shoulder','upland'):rng=np.random.default_rng(1127135)
  for ln in name.read_text().splitlines():
   values=ln.split('#')[0].strip().split()
   if not values:continue
   crop=values[0]
   x,z,width,depth,direction,count,factor=map(float,values[1:])
   a=math.radians(direction)
   palette={
    'sand':['broom','straw','broom','sage','almond','straw','broom','yucca','claw','straw'],
    'oasis':['oak','juniper','claw','oak','almond','almond','yucca','sage','claw','broom'],
    'bench':['sage','straw','broom','yucca','almond','broom','bloom','claw','sage','pear','straw'],
    'creek':['almond','almond','sage','sage','oak','broom','broom','claw','sage','claw'],
    'grass':['buckwheat','bloom','straw','straw','bloom','straw','phacelia'],
    'tan':['sage','straw','broom','sage','straw','sage','almond','yucca','broom','broom'],
    'distant':['sage','almond','juniper','claw','oak','sage','broom','sage','broom','yucca']
   }[crop]
   for j in range(int(count)):
    phi=rng.random()*pi*2;r=math.sqrt(rng.random())
    dx=width*r*cos(phi);dz=depth*r*sin(phi)
    t=x+dx*cos(a)-dz*sin(a);v=z+dx*sin(a)+dz*cos(a)
    roll=int(rng.random()*len(palette))
    spec=palette[roll]
    sz=rng.uniform(.46,1.4)*factor
    bunch(spec,t,v,sz,rng.uniform(0,360))
  rng=source
 # Distinctive low lines of stones edge stretches of the wash. Gaps keep it walkable.
 def run(line,d,width,kind,rates):
  a=np.gradient(line,axis=0);a/=np.maximum(np.linalg.norm(a,axis=1,keepdims=True),.00001)
  z=np.stack([-a[:,1],a[:,0]],axis=1)
  sz=len(d)
  for key,count,lo,hi,rad,hiRad in rates:
   n=int(d[-1]*count)
   idx=rng.integers(0,sz,n)
   offset=rng.uniform(lo,hi,n)+width[idx]
   P=line[idx]+z[idx]*(offset*rng.choice([-1.,1.],n))[:,None]+a[idx]*rng.uniform(-.2,.2,n)[:,None]
   for j in range(n):
    k=key
    if key=='brush':k=['sage','broom','claw','almond','yucca','sage','broom','straw'][int(rng.random()*8)]
    if key=='flowers':k=['straw','straw','buckwheat','bloom','phacelia'][int(rng.random()*5)]
    if key=='edging':
     u=d[idx[j]];k='grit3'
     if not any(s<u<t for s,t in [(76,114),(232,287),(398,438),(542,659),(1525,1557),(1664,1722),(1795,1895),(2020,2068),(2167,2346),(2430,2638)]):continue
    if kind==0 and 804<d[idx[j]]<1429:continue
    bunch(k,*P[j],rng.uniform(rad,hiRad),rng.uniform(0.,360.))
  # Windblown clusters on the rim, with a little scatter on the tread itself.
  for _ in range(int(d[-1]*.8)):
   i=rng.integers(0,sz);v=line[i]+z[i]*(width[i]+rng.uniform(-.46,1.64))*rng.choice([-1.,1.])
   if kind==0 and 804<d[i]<1429:continue
   for j in range(9):
    q=v+rng.normal(0,.276,2)
    bunch('grit0' if j%2 else 'grit2',*q,rng.uniform(.026,.174),rng.uniform(0,360))
 run(base,L,half(L),0,[
  ('grit0',2.6,-1.9,.59,.017,.078),('grit1',2.91,-.31,.92,.081,.241),
  ('edging',3.6,-.08,.238,.19,.49),('grit3',1.15,.218,1.76,.212,.52),
  ('straw',1.49,-.21,2.56,.244,1.38),('flowers',.457,.084,2.73,.316,1.19),
  ('brush',.44,.25,2.81,.536,1.11),('brush',.85,2.456,7.99,.68,1.52),('brush',.731,8.021,15.62,.79,1.52)])
 for line in walks[1:]:
  run(line[:,:2],leng(line[:,:2]),np.full(len(line),1.39),1,[
   ('grit1',2.9,-.28,.91,.063,.22),('straw',2.1,-.14,1.6,.513,1.27),('brush',.79,.653,6.61,.59,1.16)])
 for ix,line in enumerate([boulevard,*camp_roads]):
  width=np.full(len(line),3.88 if ix==0 else (3.18 if ix<=12 else 2.46))
  if ix==0:width+=np.clip((63.-np.linalg.norm(line[:,:2]-[-4.,-23.],axis=1))*.056,0,1)*3.
  run(line[:,:2],leng(line[:,:2]),width,2,[
   ('grit1',1.08,.014,.88,.054,.146),('grit3',.32,.441,2.86,.271,.54),
   ('straw',1.13,.346,3.22,.395,1.41),('flowers',.328,.443,2.66,.62,1.14),
   ('brush',.38,1.84,6.26,.521,1.24),('brush',.535,5.54,15.61,.578,1.19)])
 save=0;stats={};lobes=[];w.canopy_shade=np.ones((ZH,XW),'f4')
 # Keep furnishings and the sightlines to the kiosks legible. Retain
 # individually placed trees where they shade their own tables.
 from plots import art,fittings
 from scipy.spatial import cKDTree
 fixtures=[]
 for title,p,angle,_ in art():
  if title.isdigit():fixtures.extend(fittings(title,p))
 guard=cKDTree(fixtures)
 # Submit a palette once, sorted into patches small enough for close culling.
 for k in sorted(raw):
  mm=np.array(raw[k])
  xz=mm[:,:2]
  height=grade(g[:,:,0],xz);cliff=grade(rock,xz);water=grade(g[:,:,1],xz);lane=grade(g[:,:,2],xz)
  elevated=cliff-height
  x=mm[:,0];z=mm[:,1];s=mm[:,2];a=mm[:,3]*pi/180
  chips=k.startswith('grit');big=k in ('claw','almond','oak','juniper','joshua')
  ok=(x>x0+1)&(x<286)&(z>z0+1)&(z<892)
  overlay=mm[:,4]>.5
  if chips:ok&=(elevated<.087)&(lane>-.09)
  else:ok&=(elevated<.23*s+.067)&(lane>.38+(s*.36 if big else 0))&(water>(s*(.625 if big else .38 if k in ('broom','sage','yucca')else .048)-np.where(overlay,.351,.142)))
  if not chips:
   ok&=(np.hypot(x+759.3,z-625.6)>1.286+s*.714)&(np.hypot(x-75.64,z+92.73)>1.47+s*.688)
   ok&=(np.hypot(x+711.9,z-672.0)>1.79+s*.631)
   # Give the camera boom room on tight turns. Leave the staged silhouettes where the player
   # encounters a cluster. Narrow the understorey along the sightline to the eyes.
   broad={'oak':2.21,'juniper':1.34,'claw':1.18,'almond':1.08,'joshua':.81}.get(k,.0)
   if broad:
    ok&=(water>np.maximum(.34,broad*s-.249))&(lane>np.maximum(.69,.921*broad*s))
    def vista(x1,z1,x2,z2,wide,deep):
     t=np.clip(((x-x1)*(x2-x1)+(z-z1)*(z2-z1))/((x2-x1)**2+(z2-z1)**2),0.,1.)
     return np.hypot(x-(x1+(x2-x1)*t),z-(z1+(z2-z1)*t))>(wide*(1.-t)+deep*t+.53*broad*s)
    clear=ok.copy()
    ok&=vista(-752.0,650.3,-759.3,625.6,1.37,1.494)
    ok&=vista(1.12,-17.2,39.4,-14.31,1.51,2.77)&vista(1.7,-14.5,36.17,-9.94,1.09,1.72)
    ok&=vista(-4.4,-22.9,38.57,-15.61,.81,2.21)&vista(14.83,-31.77,38.94,-16.47,1.41,2.16)
    ok&=vista(-571.67,372.95,-574.53,340.82,1.13,2.66)&vista(-569.5,384.2,-565,340.7,.62,1.45)
    # Individually placed framing shrubs have their own camera clearance checks.
    ok|=clear&(mm[:,4]==2.)
   if k in ("sage","broom","yucca"):
    ok&=(water>np.maximum(.16,s*.56-.284))
  # An opening by the pale dike, from the curve to the foot of the band.
  # Make room for Maple and a camera turn. Keep the original random
  # sequence elsewhere, so edits affect this handful of plants only.
  accents_here=mm[:,4]==3
  if not chips:
   authored=accents_here&(elevated<.238*s+.079)&(lane>.02)
   ok|=authored
  before=ok.copy()
  if not chips:
   # Clear all asphalt aprons to the first wheel track. Include the
   # foliage radius, not only the trunk (notably by the blue bay at 122).
   verge={'broom':.58,'yucca':.65,'sage':.86,'straw':.22,'pear':.37}.get(k,.18)
   ok&=(z<493)|(lane>.32+np.maximum(broad*.64,verge)*s)
  if not chips and k not in ('bloom','phacelia','straw','buckwheat'):
   def room(x1,z1,x2,z2,r):
    t=np.clip(((x-x1)*(x2-x1)+(z-z1)*(z2-z1))/((x2-x1)**2+(z2-z1)**2),0.,1.)
    return np.hypot(x-(x1+(x2-x1)*t),z-(z1+(z2-z1)*t))>(r+max(.26,broad*.55)*s)
   ok&=room(-269.36,317.5,-266.57,313.29,1.17)&room(-266.57,313.29,-260.34,313.14,1.33)
   auto=~accents_here
   ok&=(~auto)|(guard.query(xz)[0]>.44+max(.67,broad)*s)
   ok&=(~auto)|room(-740,661,-723.8,675.46,1.67)
   ok&=(~auto)|room(-738,661,-707,669.42,2.34)
   ok&=(~auto)|room(-726,674.71,-704,670.56,2.23)
   ok&=(~auto)|room(-271.11,634.41,-261.4,627.26,1.8)
   ok&=(~auto)|room(-218,557.01,-217.7,570.83,1.83)
   ok&=(~auto)|room(-220.2,568.81,-211.65,572.53,1.32)
   ok&=(~auto)|room(-200.9,558.24,-196.81,554.3,1.114)
   ok&=(~auto)|room(-556,636,-554.56,649.65,2.23)
   ok&=(~auto)|room(-610,667.38,-603.86,668.19,2.64)
   ok&=(~auto)|room(-605.58,657.21,-608.33,646.39,2.)
   ok&=(~auto)|room(-558.84,646.73,-555.06,649.16,1.016)
   ok&=(~auto)|room(-137.43,629.35,-134.94,630.72,1.07)
   ok&=(~auto)|room(-136.58,638.81,-135.85,632.5,1.56)
   ok&=(~auto)|room(-254.82,614.6,-246.89,607.03,1.21)
   ok&=(~auto)|room(-226.87,567.81,-219.76,566.21,1.04)
   ok&=(~auto)|room(-599.82,667.13,-608.19,656.58,1.08)
   ok&=(~auto)|room(-242.73,537,-232,517,1.51)
  # Keep fragile brush on the ground rather than emerging midway through a granite wall.
  height+=np.clip(elevated,0,.145)
  if k=='straw':height+=.02
  stats[k]=int(np.sum(ok))
  if not stats[k]:continue
  spread={'oak':2.48,'almond':1.12,'claw':1.38,'juniper':1.8,'yucca':.821,'sage':.924,'broom':.633,'joshua':1.87,'straw':.311,'pear':.46}.get(k,.181)
  if not chips:
   # Soft sky occlusion from leaves grounded in the same half-metre grid as the crowns.
   for q in np.where(ok)[0]:
    a1=(x[q]-x0)*2;b1=(z[q]-z0)*2
    size=max(.61,s[q]*spread*2.0)
    wide=int(size*1.5+1)
    i0=max(0,int(a1)-wide);j0=max(0,int(b1)-wide)
    col=np.arange(i0,min(XW,int(a1)+wide+1))-a1
    val=np.arange(j0,min(ZH,int(b1)+wide+1))-b1
    kernel=np.exp((-1.89/size**2)*(val[:,None]**2+col[None,:]**2))
    w.canopy_shade[j0:j0+len(val),i0:i0+len(col)]*=1.-(.539 if big else .363)*kernel
  levels=stock(k)
  grids=collections.defaultdict(list)
  accents=np.random.default_rng(323809)
  for q in np.where(before)[0]:
   size=s[q];angle=a[q]
   pick=accents if mm[q,4]>=2 else rng
   stretch=pick.uniform(.78,1.12);ratio=pick.uniform(.84,1.14)
   lift=pick.uniform(.827,1.145) if not chips else pick.uniform(.45,.91)
   drift=pick.uniform(-.054,.051);exposure=pick.uniform(.772,1.216)
   if not ok[q]:continue
   p=[x[q],height[q]-(0 if chips else .084*size if big else .038*size),z[q]]
   color=[exposure+drift,exposure,exposure-drift,1]
   obj=row(p,angle,size*stretch,size*lift,size*ratio,color)
   pitch=32. if chips or not big else 48.
   grids[int(x[q]//pitch),int(z[q]//pitch)].append((p,obj))
   save+=1
  for key,points in grids.items():
   ps=np.array([p for p,o in points]);mi=ps.min(0);ma=ps.max(0);center=.5*(mi+ma)
   cover=5.48 if big else (1.6 if chips else 3.32)
   w.clone(7 if chips else 4,levels,[o for p,o in points],[center,(ma-mi)*.5+cover])
 w.log('understory',crop_count,save,stats)
if __name__=='__main__':canopy.atlas()

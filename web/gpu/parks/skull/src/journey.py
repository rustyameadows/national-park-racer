"""Plan the winding Skull Rock Nature Trail, both road crossings, and driveable side approaches.
USGS transportation and NPS public trail polylines are combined here in a site-specific edit.
The SVG and measurement plots let the artist check the trace in the same survey coordinates.
Neither GIS photos nor a raster of the landscape is used as render geometry."""
from atlas import *
from scipy.interpolate import CubicSpline,PchipInterpolator
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter1d
import math
def interp(x,xp,coords):
 return np.stack([np.interp(x,xp,a)for a in np.asarray(coords).T],-1)
def sample(P,step=.44,blur=.75,closed=False):
 P=np.asarray(P,dtype=float)
 coord=leng(P)
 xs=np.linspace(0,coord[-1],int(coord[-1]/.22)+1)
 q=interp(xs,coord,P)
 if closed:
  # Preserve exact closure while softening the trail's surveyed corners.
  q=gaussian_filter1d(q[:-1],blur/.22,axis=0,mode='wrap');q=np.vstack([q,q[0]])
 else:
  f=gaussian_filter1d(q,blur/.22,axis=0,mode='nearest')
  f[0]=q[0];f[-1]=q[-1];q=f
 L=leng(q)
 return interp(np.linspace(0,L[-1],round(L[-1]/step)+1),L,q)
# Clockwise circuit. At both returns from footpath to pavement we join the actual road line.
# The shortest registration spur t[4] repeats the same gap twice, t[1] is only 14 cm long.
# The original survey and the reviewed campground overlay share their
# endpoints at Park Boulevard. Short branches narrow between the aprons.
from plots import origin,plan
survey=plan('roads-final')
r={**r,**{entry['id']-34073900:np.asarray(entry['trace'])-origin for entry in survey['features']}}
camp=[66,64,60,54,51,53,59,58,57,49,62]
entrance=([-4.3,-23.3])
# ease sharp survey jogs into a kart-sized switchback at the foot of the landmark
inside=np.array([[3.8,-16.37],[7.1,-14.1],[11.9,-11.4],[14.4,-10.6],[15.31,-8.47],[14.4,-6.13],[10.74,-5.43],[7.,-3.74]])
# Keep the trail registration with part 6 on both sides of the steps.
# Rejoin the surveyed line above the two knobs. Use the wider sandy
# shoulder on approach rather than the 28 cm GNSS reversal at the mouth.
foot=plan('skull')
tread=np.asarray(foot['walkInterpretation'])[:,:2]-origin
throat=np.argmin(np.linalg.norm(r[67]-tread[0],axis=1))
access=np.concatenate([r[67][throat::-1]]+[r[k][::-1]for k in camp])
loop0=np.concatenate([
 inside,t[3][8:],t[5],t[6][:19:-1],tread[::-1],access[:-1],
 [[-771.52,625.43],[-775.39,624.38],[-779.26,621.17]],
 t[7][-2::-1],t[2],t[0][:-1],
 [[-17.65,-27.58],[-12.53,-29.2],[-9.25,-29.28],entrance,[.64,-17.62],inside[0]]])
base=sample(loop0,.4,1.315,True)
L=leng(base)
length=L[-1]
ctree=cKDTree(base)
def closest(p):return int(ctree.query(p)[1])
def chain(p):return L[closest(p)]
camp0=chain(r[67][throat]);camp1=chain(r[62][0])
# Upper terrain reference from one-metre NAVD88 survey.
def grade_line(line,blur=4.7):
 Y=height(line)-1316
 return gaussian_filter1d(Y,blur/np.mean(np.diff(leng(line))),mode='nearest')
def region(p,a,b):
 return (p[:,0]>=a[0])&(p[:,0]<=b[0])&(p[:,1]>=a[1])&(p[:,1]<=b[1])
mainraw=np.concatenate([r[76],r[78][1:]])
road=sample(mainraw[region(mainraw,(-1210,-515),(565,1120))],.45,4.21)
# Carry the surveyed line beyond the western grid edge (-1056 m).
# The grading and shoulder filters need a full curb width on both sides.
road=road[region(road,(-1080,-411),(396,934))]
# Sparse, hand-fitted driving grades for the ridge steps. Flatten individual foot treads,
# never the general climb. Coordinates are local to the real survey.
def drive_y(p,closed=False):
 y=grade_line(p,2.9);lp=leng(p)
 if not closed:return y
 small=gaussian_filter1d(height(p)-1316,5.21,mode='wrap')
 broad=gaussian_filter1d(height(p)-1316,11.87,mode='wrap')
 # Clamp sharp isolated changes from vertical facets before making a drivable crown.
 y=gaussian_filter1d(np.clip(small,broad-.72,broad+.72),3,mode='wrap')
 for lim,low,high in [(1,.04,.34),(11,-.16,.36),(23,-.14,.43),(39,.28,.79)]:
  q=(np.abs(lp-lim)<5.5)
  y[q]=np.maximum(low,np.minimum(y[q],high))
 y=gaussian_filter1d(y,1.655,mode='wrap');y[-1]=y[0]
 return y
line_h=drive_y(base,True)
def at(d):
 t=np.remainder(d,length)
 return interp(t,L,np.column_stack([base[:,0],line_h,base[:,1]]))
def pose(d,side=0.,up=0.):
 p=at(d);a=at(d+1)-at(d-1)
 f=np.array([a[0],0.,a[2]]);f/=np.linalg.norm(f)
 return p+np.array([-f[2]*side,up,f[0]*side])
trail_mask=(L<=camp0-1.15)|(L>=camp1+6.1)
# Small arc at the foot of the face, adapted for wheel clearance. Main footpath continues west at its mouth.
walks=[np.column_stack([base[trail_mask],line_h[trail_mask]])]
viewpath=sample([[8,-13.3],[13.92,-12.1],[19.72,-11.44],[23.78,-11.13],[27.42,-10.24],[30.12,-9.41],[34.09,-10.69],[37.01,-12.61],[39.62,-14.12],[42.,-16.61],[44.17,-19.13],[43.51,-22.94],[41.91,-26.26],[38.03,-27.99],[30.14,-29.47],[23.47,-31.41],[18.54,-35.74]],.37,.93)
walks.append(np.column_stack([viewpath,np.interp(leng(viewpath),[0,8,19,25,31,36,40,49,62,leng(viewpath)[-1]],[.028,.05,.38,.82,1.31,.64,.47,.13,-.23,-.31])]))
# Both ends of the Discovery Trail remain identifiable, ending at this study's outer boundary.
for path in [line(32648)[2][::-1],line(32648)[3][::-1]]:
 p=sample(path,.52,1.22);p=p[leng(p)<99]
 walks.append(np.column_stack([p,drive_y(p)]))
# Make every campground road stub visible and returnable.
boulevard=np.column_stack([road,grade_line(road,9.)])
street_order=[*camp,67,52,65,63,55,68,61,56,44,45,46,47,50,48]
# Half width controls in metres in increasing source order. Preserve the
# narrow returns with a minimum 3.55 m drivable strip at the tightest turn.
widths={
 44:[2.33,1.89,1.83,1.78,1.79,1.84,2.05,2.26],45:[2.89],46:[2.71],
 47:[1.96],48:[2.07,1.97,1.88,2.44,2.51],49:[3.05,2.91,2.86,3.01],
 50:[2.21,1.82,1.82,1.93],51:[2.5],52:[2.1,1.98,2.04],53:[2.65],
 54:[2.66],55:[1.98,1.78,1.91,1.96,2.22],56:[2.88],
 57:[3.08,2.91,2.82,2.95,3.01],58:[2.87],59:[2.53],60:[2.58],
 61:[2.10,1.84,1.78,1.86,1.79,1.87,2.04],62:[3.13,3.0,3.01],
 63:[1.95,1.82,1.78,1.92,2.11],64:[2.54,2.77,2.83],
 65:[2.48,2.54,2.31,1.87,1.79,1.82,2.39],66:[2.84],
 67:[2.5,2.53,2.43,2.09,2.19,2.37],68:[1.91,1.79,1.81,1.91,1.83]}
def margins(i,n):
 a=widths[street_order[i]]
 return np.interp(np.linspace(0.,len(a)-1,n),np.arange(len(a)),a)
def streets():
 result=[]
 for k in street_order:
  p=sample(r[k],.38,1.32)
  u=drive_y(p)
  # Pin roadway heights to shared junction samples.
  w=np.abs(leng(p)[:,None]-np.array([0,leng(p)[-1]]))
  t0,t1=height(p[[0,-1]])-1316
  u+=np.dot(np.exp(-w*.25),[t0-u[0],t1-u[-1]])
  result.append(np.column_stack([p,u]))
 return result
camp_roads=streets()
spur=[q for q in camp_roads]

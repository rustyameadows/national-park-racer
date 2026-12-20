"""Individual rock studies in local metres.

Read sections from bottom to top with the direction of the light face.
Each section gives elevation, left and right bounds, near and far depth,
and an optional shear across the face. Plates checked against profiles of
the 2017 airborne returns. The lower overhangs come from photographs.
"""
from math import pi
import numpy as np
from scipy.interpolate import PchipInterpolator
from form import normals, surface_details


# From the small campground path, looking 66 degrees east of grid north.
# Two separate seats. The tall one leans to the left as it rises and
# the underside is narrower than the broad bevel at 1338 m.
HEAD=[
 (1334.84, .2,4.1,-4.3,-.8,-.73),
 (1335.63,-1.26,4.77,-5.46,.06,-.56),
 (1336.8,-2.31,5.77,-7.37,.79,-.48),
 (1337.47,-2.59,6.46,-7.86,1.27,-.28),
 (1338.72,-2.86,6.31,-7.61,1.34,-.23),
 (1340.44,-2.99,5.82,-7.04,1.51,-.22),
 (1342.28,-3.11,4.74,-6.87,1.63,-.28),
 (1343.73,-3.28,3.91,-6.25,2.11,-.32),
 (1345.61,-3.36,2.97,-5.39,2.99,-.41),
 (1346.79,-3.36,2.28,-4.61,3.31,-.52),
 (1347.63,-3.26,1.614,-3.37,2.82,-.38),
 (1348.18,-3.11,.833,-1.86,1.87,-.1),
 (1348.4,-2.78,-.64,-.67,1.42,-.06),
 (1348.43,-2.31,-2.24,.81,.88,0)
]
# Reference point 1801,3359. The west face is a short straight pitch,
# the sunlit top is rounder and descends in a series of shelves.
PARTNER=[
 (1332.36,-3.46,3.36,-3.49,4.26,.04),
 (1334.3,-4.711,3.954,-4.71,4.83,.37),
 (1335.106,-4.82,4.36,-5.83,5.36,.42),
 (1336.27,-4.79,4.31,-6.1,5.79,.53),
 (1338.17,-4.22,3.66,-5.61,5.95,.68),
 (1339.78,-3.32,2.51,-5.12,5.39,.83),
 (1340.66,-2.901,1.76,-3.98,4.75,1.01),
 (1341.65,-2.04,.86,-2.29,3.68,.98),
 (1341.96,-.41,.13,-.31,1.53,.09)
]


def loop(t,y,extra):
    # A narrow, weathered southwest face. Crossfall and the broken western
    # margin are part of the silhouette and remain in the horizon mesh.
    curve=lambda p:np.sign(p)*np.power(np.abs(p),extra)
    x,z=curve(np.cos(t)),curve(np.sin(t))
    r=.978+.028*np.cos(5*t+.48*y)+.032*np.sin(3*t+.12*y)
    return x*r,z*(r+.047*np.cos(4*t+.21*y))


def carve(num,lod):
    section=(HEAD,PARTNER)[num]
    points=np.array(section)
    bottom,top=points[0,0],points[-1,0]
    row=(10,4,1)[lod]
    samples=(92,40,18)[lod]
    slices=np.r_[np.array([np.linspace(a,b,row,endpoint=False)
                     for a,b in zip(points[:,0],points[1:,0])]).ravel(),top]
    y=np.repeat(slices,samples)
    l,r,n,f,s=PchipInterpolator(points[:,0],points[:,1:])(y).T
    t=np.tile((np.arange(samples)+.017)*2*pi/samples,len(slices))
    x,z=loop(t,y-bottom,(.721,.863)[num])
    u=.5*(l+r+(r-l)*x)+s*z
    v=.5*(n+f-(f-n)*z)
    foot=(y-bottom)/(top-bottom)
    # The chip at the nose and the worn fissures turning over the cap use
    # the same material controls as the boulders that surround the base.
    line=u*.24+v*.052-y+bottom+(7.5 if num else 3.09)
    check=np.exp(-np.square((line+.138*np.sin(2.43*u+.51*v))/.136))*.78
    crease=np.exp(-np.square((u+.147*v-.294*(y-bottom)+1.38)/.23))*np.maximum(0.,z)
    seam=np.clip(.54*check+.66*crease,0,.93)
    u-=.148*seam*x
    v+=.189*seam*z
    y+=np.sin(foot*np.pi)*(.184*np.sin(3*t+.22*y)-.083*z)
    p=np.c_[u,y,-v]
    i=np.arange(len(y)-samples)
    j=i+1-((i+1)%samples==0)*samples
    # Normals face out. Opposite triangle order on the bottom and top.
    faces=np.concatenate((np.c_[i,i+samples,j],np.c_[j,i+samples,j+samples]))
    edge=np.arange(1,samples-1)
    lid=np.c_[edge*0,edge,edge+1]
    faces=np.concatenate((faces,lid,lid[:,::-1]+len(y)-samples)).astype('int32')
    if lod<2:
        p=surface_details(p,faces,(1.47,1.13)[num],seed=10424+num)
    normal=normals(p,faces)
    size=np.ptp(p,axis=0)
    p=(p-p.min(0))/size-np.array([.5,.366,.5])
    normal*=size
    normal/=np.maximum(1.e-6,np.linalg.norm(normal,axis=1,keepdims=True))
    grain=.612+.079*np.cos(t*3.16+foot*6.)+.067*np.sin(foot*11.8+t*1.8)
    ink=np.c_[grain,seam,np.full_like(x,.209),np.ones_like(x)]
    uv=np.c_[foot,np.zeros_like(x)]
    return p,faces,normal,ink,uv

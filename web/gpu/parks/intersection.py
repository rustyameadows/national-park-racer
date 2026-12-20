"""Intersection Rock. Hand-cut horizontal profiles through the crag.

The drawing looks 203 degrees across the parking loop. Positions are in
survey metres from (758, -43). Positive V goes into the picture. Each row
holds the two arrises, with nine offsets along the near and far faces.
Pinch the sections at the ends. Keep the shelf on the right at 1315 m and
the step down to the lower east face below the head. The fine jointing is
drawn after the sections so the cracks do not follow the triangulation.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from form import normals, surface_details

#           left, right   V at the arris and at seven stations across
CUTS=[
 (1276., -33,41, [5,-15,-24,-26,-23,-23,-22,-19,-7],[5,32,36,35,29,21,11,4,-7]),
 (1282., -32,40, [4,-17,-22,-24,-23,-22,-20,-17,-7],[4,30,37,34,27,19,9,3,-7]),
 (1287., -31,39, [5,-16,-21,-23,-22,-21,-19,-17,-7],[5,31,34,33,26,18,10,6,-7]),
 (1291., -30,38, [5,-14,-20,-22,-22,-21,-18,-17,-8],[5,29,32,30,22,17,12,3,-8]),
 (1294., -28,36, [3,-13,-19,-22,-22,-21,-20,-15,-7],[3,26,29,28,22,16,12,3,-7]),
 (1297., -27,33, [1,-13,-18,-22,-21,-21,-20,-14,-6],[1,17,22,23,20,16,12,5,-6]),
 (1301., -27,30, [1,-11,-17,-21,-21,-20,-18,-15,-5],[1,13,19,21,19,14,12,4,-5]),
 (1304., -26,28, [2,-11,-18,-21,-20,-19,-17,-14,-5],[2,9,15,19,16,13,9,4,-5]),
 (1307., -22,26, [1,-14,-20,-21,-20,-19,-18,-15,-5],[1,11,15,16,14,12,9,2,-5]),
 (1309., -20,25, [0,-13,-20,-20,-19,-19,-18,-15,-5],[0,9,14,14,12,12,9,2,-5]),
 (1312., -16.5,24.5,[0,-14,-17,-18,-17,-17,-16,-14,-6],[0,10,11,10,11,10,6,0,-6]),
 (1315., -14.3,24,[1,-8,-15,-16,-16,-15,-14,-12,-7],[1,8,9,9,9,8,3,-2,-7]),
 (1316., -13,22.6,[1,-7,-14,-15,-15,-13,-13,-10,-7],[1,7,8,8,7,7,1,-2,-7]),
 (1317., -12.85,17.98,[-1,-8,-13,-13,-12,-10,-10,-10,-8],[-1,7,8,6,4,4,1,-3,-8]),
 (1318., -12.48,4.6,[-3,-10,-12,-13,-12,-12,-10,-8,-4],[-3,.7,3,5,5,3,2,2,-4]),
 (1319., -11.4,2.2,[-4,-9,-11,-12,-11,-11,-10,-7,-3],[-4,-1,1,3,4,3,2,1,-3]),
 (1320., -9.82,-2.4,[-6,-8,-9,-9.5,-9,-9,-8,-7,-5],[-6,-1,1,2,2,1,-3,-4,-5]),
 (1320.6,-5.6,-5.48,[-3.9,-3.95,-4,-4,-4,-4,-4,-3.95,-3.9],
                      [-3.9,-3.88,-3.84,-3.84,-3.84,-3.84,-3.84,-3.88,-3.9])
]


def profiles(lod):
    h,left,right,near,far=zip(*CUTS)
    sample=(.32,.72,2.8)[lod]
    ys=np.r_[np.concatenate([np.linspace(a,b,max(1,int(np.ceil((b-a)/sample))),endpoint=False)
                            for a,b in zip(h,h[1:])]),h[-1]]
    # The two arrises are shared between front and back, including UVs.
    cols=(156,72,28)[lod]
    s=.5-.5*np.cos(np.linspace(0,np.pi,cols+1))
    v=[]
    for bank in (near,far):
        # Closer stations at the outer edges make rounded ends.
        curve=PchipInterpolator([0,.083,.212,.358,.5,.65,.81,.93,1],np.array(bank),axis=1)
        v.append(PchipInterpolator(h,curve(s),axis=0)(ys))
    v=np.concatenate((v[0][:,:-1],v[1][:,:0:-1]),axis=1)
    u0,u1=PchipInterpolator(h,np.array([left,right]),axis=1)(ys)
    u=u0[:,None]+(u1-u0)[:,None]*np.r_[s[:-1],s[:0:-1]]
    ring=2*cols
    i=np.arange(len(ys)*ring-ring)
    j=i+1-(i%ring==ring-1)*ring
    front=np.r_[np.c_[i,j,i+ring],np.c_[j,j+ring,i+ring]]
    k=np.arange(1,ring-1)
    lid=np.c_[k*0,k,k+1]
    f=np.r_[front,lid[:,::-1],lid+len(i)].astype('i')
    return u.ravel(),np.repeat(ys,ring),v.ravel(),f


def build(lod):
    u,h,v,faces=profiles(lod)
    z=h-1280.
    end=np.clip((1320.22-h)*.64,0,1)
    def soft(p):return np.clip(p,0.,1.)
    def channel(d,w):return np.exp(-np.abs(d/w)**1.39)
    def joint(d,w,depth,active):
        # Broad edge roll and dark, narrow central slot.
        cut=channel(d,w)
        roll=channel(d,2.9*w)
        return active*(.671*cut+.329*roll)*depth,active*(cut+.27*roll)
    face=soft((-v+4.)*.116)
    fwd=np.where(v<1.,-1.,1.)
    jitter=.21*np.sin(z*1.59+u*.684)+.208*np.sin(z*.79-u*.53)+.068*np.sin(v*2.43)
    run=.59*np.sin(u*.34+z*.12)+.51*np.sin(z*.39+u*.043)
    # Main fault, from the upper shoulder to the split at the base.
    a=u+.553*z-20.1+.386*np.sin(z*.34)+jitter
    b=u+.372*z-32.16-.52*run+.5*jitter
    c=u+.387*z-5.882+.74*run+.58*jitter
    seam=np.zeros_like(v)
    depth=np.zeros_like(v)
    def mark(d,w,amount,active=1.):
        fold,ink=joint(d,w,amount,active)
        depth[:]+=fold
        seam[:]=np.maximum(seam,ink)
    mark(a,.398,2.69,.52+.48*face)
    mark(b,.301,1.45,(.63+.35*run)*soft(.23*(z-2)))
    mark(c,.281,1.34,soft((20-z)*.244)*soft((u+10)*.2))
    mark(u+.27*z+8.785+.42*run,.298,2.31,soft((z-18)*.34))
    mark(z-.216*u-26.7-.53*run,.198,.82,soft((u-3.)*.37)*face)
    mark(u-.477*z+24.66+.637*run,.231,1.78,soft((z-15)*.35)*face)
    mark(u+.178*z-17.9+run,.267,.49,soft((z-23)*.38)*face)
    # The lip above the east traverse and the shallow offset at its
    # corner. They die out differently on either side of the fault.
    lip=z+.067*u-22.24-.361*run-.339*jitter
    edge=soft((.62-a)*.61)*face
    mark(lip,.389,2.31,edge)
    depth-=.69*channel(lip-1.1,2.44)*edge
    mark(z+.297*(u+7.78)-17.4+run,.307,1.28,edge*soft((u+18.)*.25))
    mark(z-.167*(u+2)-12.18+.83*run,.275,1.77,edge*soft((-u+1)*.323))
    mark(z-.436*u-22.6+.463*run,.273,.95,edge*soft((-u-13)*.27))
    mark(z+.228*u-6.4+.498*run,.311,.712,edge*soft((u-1.)*.381))
    mark(z+.04*u-35.14-.16*run,.232,1.32,edge*soft((u+15.)*.224))
    mark(u-.583*z+17.5+.712*run,.276,.49,edge*soft((19.-z)*.245))
    mark(u-.12*z+16.37+.295*run,.258,.85,edge*soft((12.-z)*.53))
    # Joints on the road face run across the surficial grain.
    mark(v-.29*z-2.89+.635*run,.231,.97,soft((v+2)*.27))
    mark(v+.42*z-14.04+.627*jitter,.326,1.42,soft((v-9.)*.17))
    mark(v-.421*z-9.6+.3*run,.294,2.8,soft((v-10)*.3))
    mark(z-.363*u-16.5+.58*run,.285,1.51,soft((v-8.)*.31)*soft((u+21.)*.243))
    mark(z+.71*u-13.43+.488*run,.25,1.63,soft((v-13.)*.314)*soft((23.-z)*.24))
    # Roll each adjoining face separately. The toe of the main slab
    # stands proud of a narrow, darker recess, high on its east side.
    def bulge(x,y,w,t,lean=.0):
        return np.exp(-(((u-x+(z-y)*lean)/w)**2+((z-y)/t)**2)**1.4)
    depth+=face*(2.35*bulge(-18,18,4,8,-.18)+2.52*bulge(13,8.3,2.7,6,.41)
          +1.48*bulge(6,15,4,4)-2.65*bulge(-6,27,6.6,6.22,.476)
          -2.78*bulge(8.94,22,5.6,13,.559)-1.68*bulge(16,29,4.6,7,-.19)
          -2.86*bulge(-8,10,7,5,-.25)-1.81*bulge(-18,15,7.52,3.3,.16)
          -1.65*bulge(-16.225,24.2,3.42,6,-.245))
    rough=.561*np.sin(.47*z+.245*u)+.217*np.sin(.84*u-.62*v)+.382*run
    v-=fwd*(depth+rough+.47*jitter)*end
    u+=((.673*np.cos(.156*z+.57*v)+.391*np.cos(.723*u-.334*v))-np.sign(u-2.)*depth*.26)*end
    h+=(.329*np.sin(.286*u-.226*v)+.211*run+jitter*.326-.167*depth)*end
    p=np.c_[u,h,-v]
    if lod<2:
        for scale,amt,seed in [(6.9,1.79,75843),(2.81,1.617,4326),(.82,1.196,577)]:
            p+=amt*end[:,None]*(surface_details(p,faces,scale,seed=seed)-p)
    p[:,1]=np.clip(p[:,1],1276.,1320.6)
    normal=normals(p,faces)
    dims=np.array([78.,44.6,68.])
    # Same origin and scale for the tyre surface and the two horizon
    # meshes. Save the drawing axes at U=3 and V=5 in runtime/boulevard.
    p=(p-np.array([3.,1276.,-5.]))/dims-np.array([0.,.366,0.])
    normal*=dims
    normal/=np.maximum(np.linalg.norm(normal,axis=1,keepdims=True),1.e-8)
    warmth=np.clip(.753+.086*run+.046*jitter+.06*np.cos(a*.36)+.113*(c<0),0.,1.)
    ink=np.c_[warmth,soft(seam*(.691+.161*run+.12*jitter)),.09+.267*soft((u+7.)*.125),np.ones_like(u)]
    uv=np.c_[soft((z+3.6)/33.),np.zeros_like(u)]
    return p,faces,normal,ink,uv

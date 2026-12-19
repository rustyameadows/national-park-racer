"""Granite on the Arch Rock loop and Heart Rock spur.

Hand-drawn cross sections in metres, reading the top and sides from the
2017 survey and the underside from trail photographs. Neither the lidar
nor the ground elevation mosaic can see all the way beneath the stone.
The opening, the slab behind it, and the low ledge are separate solids.
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from form import normals, surface_details, reduce

# Left to right when viewed looking east from the trail. Origin is
# 14431 E, 3037.5 S, 1168.5 m. Each section gives the lateral distance,
# lower and upper edge, near and far faces, and shear across the section.
BRIDGE=[
    (-9.6,-.81,-.81,-.25,-.25,0),
    (-9.39,-1.94,.65,-.82,1.43,.21),
    (-8.25,-2.27,2.51,-1.27,2.08,.48),
    (-7.34,-2.19,3.36,-1.43,2.6,.31),
    (-6.06,-2.05,4.21,-1.66,3.14,.38),
    (-5.06,-1.88,4.6,-1.97,3.55,.43),
    (-4.22,-1.29,4.71,-2.12,3.29,.45),
    (-3.44,-.52,4.74,-2.01,2.84,.46),
    (-2.97,.198,4.82,-1.97,2.03,.32),
    (-2.34,1.35,4.91,-1.8,1.47,.33),
    (-1.71,2.2,5.18,-1.68,1.211,.25),
    (-1.14,2.55,5.31,-1.54,1.03,.221),
    (-.436,2.861,5.4,-1.41,1.012,.18),
    (.077,3.181,5.424,-1.4,1.08,.142),
    (.452,3.237,5.376,-1.406,1.228,.13),
    (.83,3.144,5.245,-1.394,1.31,.135),
    (1.28,2.99,4.935,-1.362,1.415,.17),
    (1.91,2.709,4.622,-1.297,1.513,.22),
    (2.55,2.283,4.314,-1.27,1.78,.227),
    (3.21,1.471,4.015,-1.21,1.911,.27),
    (3.93,.663,3.74,-1.16,2.01,.238),
    (5.2,-.032,3.541,-.964,2.12,.37),
    (6.77,-.861,3.235,-.9,2.778,.4),
    (7.98,-1.034,2.481,-.65,2.69,.5),
    (8.52,.526,.526,1.312,1.312,0)]
SPUR=[
    (.07,2.39,2.39,2.45,2.45,0),
    (.18,2.14,2.65,2.13,2.89,.053),
    (.365,1.92,2.778,1.924,3.094,.072),
    (.673,1.638,2.811,1.808,3.26,.139),
    (1.31,1.208,2.732,1.706,3.377,.178),
    (2.34,.546,2.637,1.56,3.437,.198),
    (3.32,.189,2.726,1.42,3.623,.21),
    (4.292,-.417,2.614,1.101,3.621,.32),
    (5.14,-.565,2.582,.906,3.353,.31),
    (6.6,.226,2.37,1.11,3.222,.2),
    (7.1,1.98,1.98,1.97,1.97,0)]

# Origin 14623.25 E, 2818.75 S, 1175.2 m. The dome is slightly
# tilted. Keep the foot wide enough to rest on its pedestal.
HEART=[
    (-2.46,1.99,1.99,.224,.224,0),
    (-2.39,1.768,2.28,-.163,.54,-.126),
    (-2.21,1.524,2.574,-.58,.834,-.156),
    (-1.956,1.222,2.812,-.912,1.083,-.146),
    (-1.58,.827,2.971,-1.141,1.224,-.095),
    (-1.32,.58,3.021,-1.203,1.314,-.035),
    (-1.01,.268,3.028,-1.221,1.39,.069),
    (-.801,.115,3.024,-1.227,1.452,.099),
    (-.56,.017,2.98,-1.247,1.481,.107),
    (-.191,-.089,2.785,-1.268,1.396,.087),
    (.055,-.136,2.599,-1.29,1.332,.056),
    (.16,-.138,2.553,-1.314,1.372,.025),
    (.326,-.139,2.678,-1.313,1.43,0),
    (.586,-.114,2.861,-1.329,1.479,-.033),
    (.819,-.027,2.955,-1.315,1.466,-.056),
    (1.03,.189,2.957,-1.243,1.381,-.079),
    (1.28,.293,2.907,-1.229,1.269,-.142),
    (1.72,.468,2.818,-1.098,1.043,-.165),
    (2.04,.58,2.599,-.893,.737,-.205),
    (2.26,.86,2.289,-.622,.439,-.203),
    (2.395,1.187,1.914,-.453,.249,-.126),
    (2.48,1.415,1.415,-.072,-.072,0)]

def gauss(v):return np.exp(-v*v)

def loft(rows, seed, length, ring, scale):
    shape=np.asarray(rows)
    u=np.linspace(shape[0,0],shape[-1,0],length+1)
    # The end sections carry almost as much character as the crown.
    u=np.unique(np.r_[u,shape[:,0]])
    n=len(u)-2
    q=PchipInterpolator(shape[:,0],shape[:,1:])(u[1:-1])
    low,high,near,far,shear=np.repeat(q,ring,axis=0).T
    angle=np.tile(np.arange(ring)*(np.pi*2/ring),n)
    u=np.repeat(u[1:-1],ring)
    def bevel(v,p):return np.sign(v)*np.abs(v)**p
    t=bevel(np.sin(angle),.804+.06*np.sin(u*1.42))
    lateral=bevel(np.cos(angle),.85+.065*np.cos(u+seed))
    depth=(near+far)*.5+lateral*(far-near)*.5+shear*t
    y=(low+high)*.5+t*(high-low)*.5
    def point(a):return (a[3],a[1],a[0])
    p=np.vstack([point(rows[0]),np.stack([depth,y,u],axis=1),point(rows[-1])])
    j=np.arange(n*ring)
    k=j+1-(j%ring==ring-1)*ring
    a,b=j[:ring],k[:ring]
    j,k=j[:-ring]+1,k[:-ring]+1
    f=np.vstack([np.stack([j,k,j+ring],1),np.stack([k,k+ring,j+ring],1),
                 np.stack([a*0,b+1,a+1],1),np.stack([a*0+n*ring+1,a+1+(n-1)*ring,b+1+(n-1)*ring],1)]).astype('i4')
    # Planar breaks, a lip curling up into the throat and shallow hollows.
    x,y,z=p.T
    if rows is BRIDGE:
        x+=.503*gauss((y-2.07+.36*z)/.55)*gauss((z+1.74)/1.76)*gauss((x+1.46)/.81)
        y+=.377*gauss((x+.82)/.57)*gauss((z-.94)/.863)*gauss((y-3.4)/.545)
        y+=.296*gauss((x-1.12)/.734)*gauss((z+.57)/1.438)*gauss((y-2.62)/.77)
        x+=.195*gauss((x+1.86)/.563)*gauss((y+1.355)/.426)*gauss((z+4.23)/.554)
        y+=.412*gauss((z+4.213)/1.226)*gauss((x-.463)/2.193)*gauss((y-4.571)/1.117)
        y-=.069*gauss((z+2.92-.227*x)/.117)*gauss((y-4.65)/.9)
    elif rows is HEART:
        y+=.07*x-.02*z
        x+=.23*gauss((z+.7)/.71)*gauss((y-.42)/.68)
        x+=.055*gauss((z-.24)/.155)*gauss((y-2.5)/.662)
        z-=.049*gauss((z-.105)/.073)*gauss((y-2.614)/.395)
    elif rows is SPUR:
        x-=.101*gauss((z-2.15)/.203)
        y-=.08*gauss((z-1.76)/.214)
    p=surface_details(p,f,scale,seed)
    if rows is HEART:
        u=p[:,2].copy()
        p[:,2]=.391*u-.921*p[:,0]
        p[:,0]=.921*u+.391*p[:,0]
    return p.astype('<f4'),f

def faces(g,heart,target):
    p,f=reduce(*g,target)
    n=normals(p,f)
    x,y,z=p.T
    # The mineral shader supplies grains in world space, these channels
    # describe larger warm streaks, fissures and sheltered pockets.
    if heart:
        u=.921*x+.391*z
        v=.391*x-.921*z
        line=1.52-.115*y+.041*np.sin(4.2*y+2.87*v)
        split=.55*gauss((u-line)/.037)*gauss((y-1.875)/.545)
        split+=.36*gauss((u-2.18+.134*y)/.029)*gauss((y-1.53)/.739)
        split+=.43*gauss((u-.43+.098*y)/.031)*gauss((y-2.751)/.28)
        stain=.672*gauss((u+.362)/.411)*gauss((y-.64)/.489)
        stain+=.257*gauss((y-.584-.323*u-.027*np.sin(17*u))/.084)
        shade=np.clip(.552+.45*y,.2,1.)*(1.-stain*.456)
    else:
        split=.72*gauss((z+2.8+.228*y-.403*x+.069*np.sin(4*y))/.056)*gauss((y-2.63)/1.795)
        split+=.64*gauss((y-2.33-.57*z+.201*x+.04*np.sin(5.*z))/.057)*gauss((z+1.74)/1.15)
        split+=.63*gauss((y-3.414+.375*z+.427*x+.064*np.sin(3.34*z))/.072)*gauss((z-1.47)/1.96)
        stain=.514*gauss((y-1.13)/.94)*gauss((z+4.481)/1.037)+.285*gauss((z-1.431)/1.635)*gauss((y-2.4)/1.046)
        shade=np.clip(.832+.38*n[:,1]+.05*y,.3,1.)*(1.-stain*.315)
    stain*=.92+.15*np.sin(18.19*x+3.*z)*np.sin(11.41*y)
    ink=np.ones((len(p),4),'f')
    ink[:,0]=.545+.092*n[:,1]+.066*np.sin(x*2.39-.811*y+.716*z)-stain*.91
    ink[:,1]=split+stain*.32
    ink[:,2]=0
    uv=np.zeros((len(p),2),'f')
    uv[:,0]=shade
    return p,f,n,ink,uv

def envelope(g,size):
    # Top and underside from the same faces. Zero is open air. Positive
    # samples are signed heights above the anchor + 16 m, in centimetres.
    p,f=g
    triangles=p[f].astype('float64')
    triangles[:,:,[0,2]]=triangles[:,:,[0,2]]*4+(size//2)
    top=np.zeros((size,size),np.uint16)
    base=top.copy()+65535
    a,b,c=triangles.transpose(1,0,2)
    u,v=b-a,c-a
    det=u[:,0]*v[:,2]-v[:,0]*u[:,2]
    mins=np.ceil(triangles.min(axis=1)).astype(int)
    maxs=np.floor(triangles.max(axis=1)).astype(int)
    steps=np.maximum(0,maxs-mins+1)
    counts=np.where(abs(det)>1.e-10,steps[:,0]*steps[:,2],0)
    k=np.repeat(np.arange(len(f)),counts)
    offset=np.arange(len(k))-np.repeat(counts.cumsum()-counts,counts)
    x=mins[k,0]+offset%steps[k,0]
    z=mins[k,2]+offset//steps[k,0]
    dx,dz=x-a[k,0],z-a[k,2]
    r=(dx*v[k,2]-dz*v[k,0])/det[k]
    s=(dz*u[k,0]-dx*u[k,2])/det[k]
    keep=(r>=-1.e-7)&(s>=-1.e-7)&(r+s<=1.0000001)
    h=(a[k,1]+r*u[k,1]+s*v[k,1])[keep]
    cm=np.around(1600+100*h).astype('uint16')
    np.maximum.at(top,(z[keep],x[keep]),cm)
    np.minimum.at(base,(z[keep],x[keep]),cm)
    base[top==0]=0
    assert np.count_nonzero(top)>100 and not np.any(top<base)
    return np.stack([top,base]).astype('<u2').ravel()

def build(kit,detail):
    caps=[]
    for name,rows,seed,length,ring,scale in [
        ('arch',BRIDGE,131,211,92,1.027),
        ('spur',SPUR,233,92,62,.797),
        ('heart',HEART,278,103,76,.48)]:
        geo=loft(rows,seed,length,ring,scale)
        heart=rows is HEART
        caps.append(envelope(geo,49 if heart else 97))
        kit.add(name,34,[faces(geo,heart,562)])
        detail.add(name,34,[faces(geo,heart,j) for j in (36400 if rows is BRIDGE else 11600,3116)])
    return np.hstack(caps)

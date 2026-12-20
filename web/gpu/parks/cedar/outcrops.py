"""The red towers. Hand-cut profiles against the 1 m survey.

Keep one scale for the road, foot of a talus fan and summit. In particular,
don't enlarge a pinnacle to prevent it disappearing in a coarse grid. Split
out its entire top into a persistent surveyed shell instead. The close shell
gets independent joints, undercuts and a baked sun/sky estimate. Heights and
course breaks below are artist measurements in metres, not a stratigraphic
column. The west exposure and narrow end must agree in three dimensions.
"""
from dataclasses import dataclass
import argparse, json, os
from pathlib import Path
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter, minimum_filter
from skimage.measure import marching_cubes
import fast_simplification
from measure import X,Z,CACHE,ground
from blocks import store,save,bytes_on_disk

SCALE=1.62
DATUM=1500.
SUN=np.array([.88,.825,.72])
SUN/=np.linalg.norm(SUN)
PARTS=CACHE/'relief'
PARTS.mkdir(exist_ok=True)

@dataclass
class Face:
    key: str
    x: int
    z: int
    rx: int
    rz: int
    foot: int
    breaks: tuple
    # Outward movement, in metres, sampled from the foot upwards.
    cut: tuple=()
    course: float=1.
    grit: float=1.
    detail: int=66000
    light: int=3700
    pitch: float=1.
    skirt: float=22.

# Edges chosen in the plan view, then the courses in the side views. The
# height of a ledge is allowed to change across the tilted face.
FACES=[
    Face('castle',7541,-4368,202,176,1562,(1571,1582,1588,1595,1605,1613,1623,1630,1636,1642,1650,1662,1686,1694,1707,1713,1718),
      ((1562,0),(1584,.3),(1588,2.7),(1590,2.1),(1596,-.3),(1599,1.6),
       (1606,1.9),(1609,.3),(1613,2.4),(1617,.62),(1622,2.1),(1625,1.8),
       (1631,.75),(1635,2.6),(1642,1.6),(1649,.8),(1657,2.38),(1662,1.97),
       (1666,.4),(1681,.81),(1693,1.9),(1699,.35),(1707,1.4),(1713,2.04),(1722,.71)),
       grit=.93,detail=118000,light=6200,pitch=.75),
    # Narrow bedding neck under two offset lobes, with a block out to
    # the east above the flare. See also the opposite silhouette from Hen.
    Face('rooster',11402,-174,168,172,1461,(1469,1476,1484,1492,1499,1503,1509,1515,1524,1529,1532,1543,1552,1559,1565,1573),
      ((1461,.21),(1480,1.06),(1489,.25),(1493,1.42),(1502,1.5),(1506,.3),
       (1510,1.47),(1518,.89),(1525,1.9),(1530,2.04),(1534,.63),(1541,1.5),
       (1546,.16),(1550,-.12),(1553,1.42),(1559,3.38),(1562,2.59),
       (1564,-.44),(1566,.37),(1569,1.08),(1573,1.8),(1577,.42)),
       .74,.86,101000,5520,.75),
    Face('hen',11759,342,155,172,1447,(1455,1468,1479,1485,1490,1495,1501,1508,1513,1521,1526,1534,1542,1551),
      ((1449,0),(1465,.6),(1475,.2),(1481,2.7),(1483,2.5),(1487,.8),
       (1491,1.74),(1496,2.73),(1499,.54),(1505,1.36),(1510,1.98),(1514,.71),
       (1521,2.9),(1524,2.76),(1529,.7),(1535,1.69),(1539,.95),(1545,2.),
       (1552,2.47),(1555,1.2)),.85,.89,105000,5600,.75),
    Face('sailors',10261,3497,178,193,1390,(1399,1406,1418,1425,1431,1436,1444,1452,1462,1469,1475),
       ((1392,.4),(1416,2),(1419,.6),(1427,2.1),(1438,.45),(1444,2.65),
        (1452,2.73),(1456,1.),(1461,1.54),(1470,2.3),(1476,1.92)),.92,.96,68000,4370),
    Face('lady',5315,-730,144,246,1551,(1563,1578,1583,1592,1605,1611,1621,1632,1640,1657,1668,1681,1689),
        ((1551,.15),(1584,.93),(1603,1.57),(1614,1.),(1625,1.48),(1634,.79),
         (1641,1.32),(1654,.53),(1665,.57),(1673,.34),(1680,-.68),(1682,-.23),
         (1686,1.74),(1690,2.02),(1694,.91)),.65,.85,91000,4600,.75),
    Face('castleWest',7168,-3848,158,145,1560,(1571,1584,1591,1599,1614,1620,1628,1639,1647,1661,1675,1692,1706)),
    Face('castleNorth',7034,-4698,209,157,1570,(1581,1586,1598,1612,1628,1637,1651,1659,1672,1688,1694,1710,1722)),
    Face('northFin',6934,-2859,172,165,1533,(1542,1551,1564,1583,1589,1597,1607,1616,1632,1645,1664,1677)),
    Face('saddle',7134,-1518,227,171,1532,(1540,1547,1552,1567,1575,1581,1593,1605,1617,1631,1643,1651)),
    Face('battleship',8784,-2105,456,271,1526,(1530,1541,1555,1561,1573,1580,1587,1595,1604,1618,1632,1641),
      ((1527,.3),(1545,1.6),(1577,2.41),(1596,.93),(1611,2.8),(1624,1.4),(1637,2.5)),1.3,1.23,136000,9800,1.5),
    Face('eastWall',9876,-2999,238,175,1504,(1514,1524,1539,1547,1554,1569,1582,1591,1601,1614,1627)),
    Face('eastSpur',11127,-2485,160,217,1484,(1498,1508,1513,1522,1534,1547,1553,1569,1581,1596))
]

def ramp(a,b,x):
    v=np.clip((x-a)/(b-a),0.,1.)
    return v*v*(3.-2.*v)
def norm(x):
    return x/np.maximum(1.e-8,np.linalg.norm(x,axis=1,keepdims=True))
def summed(f,t,n):
    k=f.reshape(-1)
    if t.ndim==1:return np.bincount(k,t.repeat(3),minlength=n)
    return np.column_stack([np.bincount(k,u.repeat(3),minlength=n)for u in t.T])
def vertex_normals(v,f):
    a,b,c=v[f.T]
    raw=np.cross(b-a,c-a)
    if raw[:,1].sum()<0:raw*=-1
    return norm(summed(f,raw/np.maximum(1.e-5,np.linalg.norm(raw,axis=1,keepdims=True)**.62),len(v)))

def relax(v,f,count):
    weights=np.maximum(1,np.bincount(f.ravel(),minlength=len(v)))[:,None]*3
    for i in range(count):
        v+=(summed(f,v[f].sum(axis=1),len(v))/weights-v)*.67
    return v

def blocks(v,s,rng):
    """Random-access trilinear noise in local metres, stable across LODs."""
    t=(v-v.min(axis=0))/np.asarray(s)
    g=rng.uniform(-1,1,np.ceil(t.max(axis=0)).astype(int)+3).astype('f4')
    return map_coordinates(g,t.T,order=1,mode='nearest')

def exposure(v,n,face):
    # Rasterize a parallel-sun shadow map for this solid and retain the
    # visibility at each vertex for the ranges outside the real-time map.
    a=norm(np.cross([0,1,0],SUN)[None])[0]
    b=np.cross(SUN,a)
    t=v@np.stack((a,b,SUN),axis=1)
    u,w=(t[:,:2]-t[:,:2].min(axis=0)).T
    x,z=np.rint(np.array([u,w])/face.pitch).astype(int)+3
    res=np.full((z.max()+4,x.max()+4),-1.e6,'f4')
    np.maximum.at(res,(z,x),t[:,2])
    sun=maximum_filter(res,3)
    bias=.84+1.55*(1-np.clip(n@SUN,.0,1.))
    gap=sun[z,x]-t[:,2]-bias*face.pitch
    return 1.-.9*ramp(.04,2.46,gap)

def sculpt(face):
    x0,z0=face.x-face.rx,face.z-face.rz
    sub=ground()[z0-Z:z0-Z+2*face.rz+1,x0-X:x0-X+2*face.rx+1]
    p=face.pitch
    # Trace a stack of equal-altitude sections, rather than stretching a
    # handful of upper survey vertices over a ninety metre vertical face.
    z,x=np.mgrid[0:2*face.rz+.012:p,0:2*face.rx+.012:p].astype('f4')
    glyph=map_coordinates(sub,[z,x],order=1,mode='nearest')
    foot=face.foot-4
    h=np.arange(foot,np.ceil(glyph.max())+p*2,p,dtype='f4')
    vol=glyph[None]-h[:,None,None]
    v,f,_,_=marching_cubes(vol,0,allow_degenerate=False,method='lorensen')
    del vol
    v=v[:,[2,0,1]].astype('f8')*p+[x0,foot,z0]
    v=relax(v,f,4)
    n=vertex_normals(v,f)
    soft=norm(relax(n.copy(),f,4))
    rng=np.random.default_rng(int(face.x+face.z*23)%2**31)
    base=v-np.array([face.x,face.foot,face.z])
    dx,y,dz=base.T
    ledge=blocks(base,[26,10,24],rng)
    plate=blocks(base,[8,4.7,8],rng)
    chip=blocks(base,[1.7,1.,1.54],rng)
    fissure=blocks(base,[3.5,17.,4.3],rng)
    hair=blocks(base,[9.72,37.,8.86],rng)
    rugged=face.grit
    # Keep a modest dip across each fold. Slabs flare at their outer lip
    # and recess below it. Chisel the joints through multiple thin courses.
    dip=.026 if face.key in ('castle','hen','rooster') else .014
    t=v[:,1]+dip*dx-.013*dz+.29*ledge+.12*plate+.044*chip
    log=np.array(face.breaks)
    steps=np.interp(t,[face.foot-15,*log,log[-1]+12],np.arange(len(log)+2))
    phase=steps%1.
    s=face.course
    breaks=ramp(.015,.162,phase)*(1-ramp(.39,1.03,phase))
    band=s*(-1.33*np.exp(-((phase-.88)/.088)**2)+.618*breaks-.295)
    groove=np.maximum(0.,1.-abs(fissure+.45*hair)*7.2)
    fracture=groove*(.75+.72*s)+1.37*np.maximum(0.,-hair-.38)
    slip=blocks(base,[6.,.92,6.],rng)
    chips=chip*.37+plate*.565+ledge*.84+.29*slip+.345*hair+.26*fissure
    outward=np.interp(t,*np.array(face.cut).T) if face.cut else 1.16+.25*ledge
    angle=.42+.58*ramp(.03,.71,1-soft[:,1])
    strength=ramp(.024,.31,1.-soft[:,1])
    edge=np.minimum(face.rx-abs(dx),face.rz-abs(dz))
    weight=ramp(.0,face.skirt,edge)*ramp(-2.,17.,y)
    extrude=(outward+(band+chips*rugged-fracture)*angle)*weight
    # Move material sideways. An undercut can extend past a lower course,
    # while the meeting between the walkable cap and the survey stays put.
    v[:,0]+=soft[:,0]*extrude
    v[:,2]+=soft[:,2]*extrude
    v[:,1]+=weight*(.055+strength*(.29*chip+.309*plate+.131*slip+.116))
    if face.key=='castle':
        # A broad, straight western cut and two lower blocks on its nose.
        nose=ramp(1647,1681,t)*ramp(0,21,dx)*ramp(1718,1692,t)
        v[:,0]+=nose*(1.61+.52*plate)
    if face.key=='rooster':
        v[:,0]-=ramp(1559,1576,t)*2.65
        v[:,2]+=.68*ramp(1561,1575,t)
    if face.key=='hen':
        v[:,2]+=2.7*ramp(1537,1553,t)
    v[:,1]-=np.maximum(0.,1.-weight)**2*21
    # Value in shadowed creases survives when a relief page is simplified.
    curvature=1.+angle*(band*.083+.076*chips-.124*fracture)
    shade=exposure(v,vertex_normals(v,f),face)
    packed=np.stack([curvature.clip(.43,1.14),shade],axis=1)
    return v,f,packed

def lod(v,f,attr,number,face):
    from scipy.spatial import cKDTree
    points,tri=fast_simplification.simplify(v.copy(),f.copy(),target_count=min(number,len(f)),agg=6.)
    tri=tri.astype('<i4',copy=False)
    n=vertex_normals(points,tri)
    tree=cKDTree(v)
    ds,idx=tree.query(points,k=4)
    mix=1/(.11+ds**2)
    light=(mix[:,:,None]*attr[idx]).sum(axis=1)/mix.sum(axis=1,keepdims=True)
    # The public renderer's ordinary 32-byte terrain vertex. No scripting
    # language is needed to unpack or pose a landmark in another client.
    a=np.zeros((len(points),32),'u1')
    a[:,:12].view('<f4')[:]=(points-[0,DATUM,0])*SCALE
    a[:,12:15].view('i1')[:]=np.rint(n*127).astype('i1')
    a[:,15]=127
    a[:,16:18]=np.rint(light*[220,255]).clip(0,255)
    a[:,19]=255
    a[:,28]=33
    return a,tri.astype('<u4').ravel()

def one(face):
    v,f,attrs=sculpt(face)
    print(face.key, len(v),len(f),flush=True)
    data=[]
    for n in (face.light,face.detail):
        a,tri=lod(v,f,attrs,n,face)
        data.append(dict(vb=store(a,predict=True),ib=store(tri,predict=True),count=len(tri)))
    info=dict(name=face.key,box=[face.x,face.z,face.rx,face.rz,face.foot,face.skirt],
              top=round(float(v[:,1].max()),2),near=data[1],far=data[0])
    (PARTS/(face.key+'.json')).write_text(json.dumps(info,separators=(',',':')))
    print('baked',face.key,*(a['count']//3 for a in data),flush=True)
    return info

def index():
    return [json.loads((PARTS/(face.key+'.json')).read_text())for face in FACES if (PARTS/(face.key+'.json')).is_file()]

if __name__=='__main__':
    args=argparse.ArgumentParser()
    args.add_argument('keys',nargs='*')
    query=args.parse_args()
    for face in FACES:
        if not query.keys or face.key in query.keys:one(face)

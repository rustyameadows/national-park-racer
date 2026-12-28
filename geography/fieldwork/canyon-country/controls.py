"""Small design connections over the aerial windows and measured cross sections.

The route inventoried round the visitor lot duplicates a highway lane.
Join after that overlap. Extend a few paces onto the stone at the public
viewpoints and use the low shelf on the upper Sipapu approach.
"""
import numpy as np
import shapely as sh
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d
from heights import follow,ground,units

TIES={'point':('neck',None),'ledge':('muley',None),'riverbend':('neck',None)}

def curve(points):
    p=np.array(points)
    d=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    c=CubicSpline(d,p,bc_type='natural')
    return c(np.linspace(0,d[-1],round(d[-1]*2)+1))

def station(p):
    return np.r_[0.,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]

def deck(p):
    # The trail disappears into deep shade under the wall. Fit it to a
    # reachable contour north of the roof. No claim of a surveyed ladder.
    s=station(p)
    guide=np.interp(s,[195,216,232,245,268,289,300,314,329,344,361,389,408,426],
                      [1869,1869,1868,1864,1857,1855,1853,1850,1846,1843,1841,1841,1840,1841])
    mask=np.where((s>=179)&(s<444))[0]
    offsets=np.arange(-3,13,.25)
    test=p[mask,None]+offsets[None,:,None]*[0,1]
    h=ground('mes',test)
    near=np.abs(h-guide[mask,None])+.115*offsets**2/5
    near+=.5*abs(np.gradient(h,axis=1))
    pick=offsets[near.argmin(axis=1)]
    taper=np.clip(np.minimum(s[mask]-185,430-s[mask])/25,0,1)
    p[mask,1]+=gaussian_filter1d(pick*taper,3.6)
    # A second short shelf runs just east of the return to the rim.
    p[:,0]+=np.interp(s,[525,540,557,567,577,584,597],[0.,.9,1.4,1.8,2.55,1.9,0.])
    return p

def lot(p):
    # Finish the forecourt turn once, outside the area shared with the
    # through lane. Fit the entrance against mes-center.
    return curve([(590390,4162936),(590372,4162929),(590361,4162926),
                  (590347,4162925),(590336,4162927),(590321,4162922),
                  (590304,4162915),(590282,4162906),(590265,4162899),
                  (590255,4162893),(590256,4162886),p[-1]])

def overlook(p):
    # Use the open paved turning area on mes-rim. Round the turn for two
    # karts before the dirt road leaves towards the east arm.
    g=sh.LineString(p)
    u=g.project(sh.Point(595262,4114806))
    v=g.project(sh.Point(595293,4114780))
    d=station(p)
    a=p[d<u];b=p[d>v]
    bend=curve([a[-1],follow(g,u+8),[595249,4114784],[595242,4114770],
        [595245,4114762],[595254,4114760],[595268,4114766],follow(g,v-9),b[0]])
    return np.vstack((a,bend[1:-1],b))

def local(planes):
    planes['neck']=overlook(planes['neck'])
    planes['upper']=deck(planes['upper'])
    planes['nature']=planes['nature'][5:]
    planes['lotEast']=planes['lotEast'][:-9]
    def spur(parent,points):
        g=sh.LineString(planes[parent])
        d=g.project(sh.Point(points[0]))
        return curve([follow(g,d),*points])
    planes['point']=spur('neck',[(595236,4114755),(595225,4114749),
                                  (595219,4114741),(595217,4114732)])
    planes['riverbend']=spur('neck',[(595898,4113744),(595888,4113739),
                                      (595883,4113735),(595878,4113732)])
    planes['ledge']=spur('muley',[(589284,4121207),(589267,4121201),
                                  (589250,4121198),(589236,4121189),(589233,4121177)])

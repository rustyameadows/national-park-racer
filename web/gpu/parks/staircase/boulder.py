"""Pond on the outside of the byway bend, north of the turn into Burr Trail.

Trace of the waterline in ctr-boulder.webp (USDA NAIP, July 2024).
The elevation is the local 3DEP flat. Game depth and ripple are invented.
"""
import numpy as np
import shapely as sh
from scipy.interpolate import CubicSpline
from geometry import grid
from country import smooth

# Easting minus 462480, south from 4195310. These metre offsets keep the
# lettering in the survey notebook independent of the game's origin.
outline=np.array([
 (298,40),(321,25),(356,42),(352,63),(339,82),(343,111),
 (355,132),(349,157),(332,164),(321,183),(294,194),(270,188),
 (249,179),(221,175),(213,151),(228,133),(249,125),(263,132),
 (290,126),(306,109),(303,81),(295,65),(298,40)
],dtype=float)+[-17520,-3310]
at=np.r_[0,np.cumsum(np.linalg.norm(np.diff(outline,axis=0),axis=1))]
bank=CubicSpline(at,outline,bc_type="periodic")(np.arange(0,at[-1],1.57))
lake=sh.Polygon(bank)
sh.prepare(lake)
level=177.05
assert lake.is_valid and 11000<lake.area<20000

def margin(x,z):
    # Skip the other 26 million samples in the relief and habitat sheets.
    low,top,high,bottom=lake.bounds
    return (x>low-11)&(x<high+11)&(z>top-11)&(z<bottom+11)

def pool(x,z):
    d=sh.distance(sh.points(x,z),lake.exterior)
    return np.where(sh.contains_xy(lake,x,z),-d,d)

def bed(x,z,y,wet):
    keep=margin(x,z)
    if not keep.any():return
    d=pool(x[keep],z[keep])
    floor=level+.377-1.588*smooth(2.41,-6.2,d)
    y[keep]+=smooth(9.6,2.8,d)*(floor-y[keep])
    wet[keep]|=d<0.

def install(g):
    x,z=np.meshgrid(np.arange(-17325,-17143,2.),np.arange(-3303,-3097,2.))
    d=pool(x,z)
    y=level-3.87*smooth(1.8,5.4,d)
    q=np.stack((x,y,z),axis=-1)
    uv=np.stack((smooth(-14.2,1.,d),x+z),axis=-1)
    v,i=grid(q,'397d70',7,uv)
    keep=np.min(d.ravel()[i.reshape(-1,3)],axis=1)<4.8
    g.static((v,i.reshape(-1,3)[keep].ravel()),end=2750)
    # Keep the clearances on the polygon rather than the bounding
    # rectangle. The low pasture wraps around a hook of water.
    for k in range(0,len(bank),4):
        g.pads.append((*bank[k],6.1))
    for pt in q[d < -4][::6]:
        g.pads.append((pt[0],pt[2],7.))

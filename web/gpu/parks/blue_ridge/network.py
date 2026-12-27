"""Half-metre junction fit and sightseeing guidance shared by the regional exports."""
import numpy as np
import shapely as sh
from survey import smooth, interp, unit, distances, filt

def attach(road,other,end=False,at=None):
    """Extend the tangent plane of a through lane across the side-road apron."""
    index=-1 if end else 0
    if at is None:
        at=sh.LineString(other.p).project(sh.Point(road.p[index]))
    centre=other.pos(at)
    assert np.linalg.norm(road.p[index]-centre[[0,2]])<.14,(road.name,other.name,at)
    delta=road.p-centre[[0,2]]
    g=np.interp(at,other.axis,np.gradient(other.y,other.axis))
    f=interp(at,other.axis,other.forward)
    side=f[::-1]*[-1,1]
    b=np.interp(at,other.axis,other.bank)
    plane=g*f+b*side
    w=smooth(19 if road.material!=2 else 23,other.half+.3,abs(road.axis-road.axis[index]))
    road.y+=w*(centre[1]+delta@plane-road.y)
    road.bank+=w*(road.right@plane-road.bank)

class RoadNetwork:
    def geo(self,x,z):
        return x+self.origin[0],self.origin[1]-z

    def gap(self,xz):
        d,i=self.tree.query(xz)
        return d-self.widths[i]

    def guide(self,steps):
        """Join only at real intersections. Ease the steering over an apron."""
        portions=[]
        for name,lo,hi in steps:
            road=self.by[name]
            a=lo if lo is not None else road.axis[-1]
            b=hi if hi is not None else road.axis[-1]
            t=np.linspace(a,b,round(abs(a-b)*2)+1)
            piece=interp(t,road.axis,road.p)
            if portions:
                assert np.linalg.norm(portions[-1][-1]-piece[0])<.24,(name,lo,hi)
                piece=piece[1:]
            portions.append(piece)
        p=filt(np.vstack(portions),4.1)
        d=distances(p)
        s=np.linspace(0,d[-1],round(d[-1]/.42)+1)
        xz=interp(s,d,p)
        return pace(xz,s)

def pace(xz,s):
    # Match the 12 m/s sightseeing cruise used by Blue Ridge. Rear
    # approach, steering and braking are specific to each direction.
    facing=unit(np.gradient(xz,axis=0))
    k=np.linalg.norm(facing[14:]-facing[:-14],axis=1)/5.88
    target=np.clip(np.sqrt(3.3/np.maximum(.001,np.pad(k,7,mode='edge'))),3.6,12.)
    # Begin coasting before each tight bend.
    speed=np.minimum.accumulate((target**2+3.6*s)[::-1])[::-1]-3.6*s
    v=np.minimum(np.sqrt(speed),3+.5*(s[-1]-s))
    return np.c_[xz,s,v].astype('<f4')

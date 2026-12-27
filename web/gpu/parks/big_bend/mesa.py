"""16 m continuous relief, 2 m inset sheets and a 32 m border-to-border skyline."""
import numpy as np

from bend import ORIGIN, smooth, TUNNEL, BRIDGE, MAIN, xy, utm
from capture import LOCAL, OUTER
from heights import posts, pages, coarse
from sparse import SparseRelief
from riparian import Basin

class Mesa(SparseRelief):
    pitch=16
    bounds=list(LOCAL)
    x,z,X,Z=LOCAL
    limit=[x+160,z+160,X-160,Z-160]
    def __init__(self,area,basin=None):
        self.area=area
        self.basin=basin or Basin()
        self.far=(OUTER[0],OUTER[1],posts('skyline')-ORIGIN[2])
        self.y=posts('regional')-ORIGIN[2]
        self.grid=self.y.shape
        assert max(np.abs(self.far[2].min()),self.far[2].max())<2048
        self.kind=np.zeros(self.grid,'u1')
        self.cover=np.zeros(self.grid,'u1')
        self.xz,src,self.idx=pages()
        self.inset=np.empty(src.shape,'f')
        self.attrs=np.empty(src.shape,'<u2')
        print('Rio Grande and foothills',flush=True)
        self.wide()
        self.rows=np.vstack([np.c_[r.y,r.width,r.axis,r.structure,r.kind,
                              np.full(len(r.y),r.name=='village'),np.full(len(r.y),r.name=='santa')]
                             for r in area.roads])
        self.fine(src)
        del self.rows

    def grade(self,x,z,h,kinds,green):
        # Use the same 0.5 m ribbon samples for shoulders, tyre support
        # and paving. The bridges keep their riverbed. The portals punch
        # a small outer lip while the ridge stays overhead in flight.
        d,i=self.area.tree.query(np.c_[x.ravel(),z.ravel()],distance_upper_bound=19.,workers=5)
        sel=np.flatnonzero(np.isfinite(d))
        level,w,s,structure,kind,east,west=self.rows[i[sel]].T
        gap=d[sel]-w
        terrain=h.ravel()[sel].astype(float)
        lane=kind!=2
        under=level-np.where(lane,.134,.167)
        blend=smooth(np.where(lane,9.,6.5),1.96,gap)
        deck=structure==1
        inside=np.where(east>0,np.minimum(s-TUNNEL[0],TUNNEL[1]-s),-999)
        tunnel=inside>=0
        under=np.where(deck,np.minimum(terrain,level-.57),under)
        roof=np.maximum(terrain,level+9.12)
        cut=smooth(.75,5.6,inside)
        under=np.where(tunnel,under+cut*(roof-under),under)
        blend=np.where(tunnel,smooth(9.6,1.75,gap),blend)
        terrain+=blend*(under-terrain)
        h.ravel()[sel]=terrain
        green.ravel()[sel]*=smooth(1.,7,gap)
        shade=(gap<=2.6)&~deck&~tunnel
        kinds.ravel()[sel[shade]]=4
        kinds.ravel()[sel[(inside>-.5)&(inside<8)&(gap<2.65)]]=70

    @classmethod
    def restore(cls,path,area):
        self=cls.__new__(cls)
        self.area=area
        self.basin=Basin()
        self.xz,_,self.idx=pages()
        self.far=(OUTER[0],OUTER[1],posts('skyline')-ORIGIN[2])
        with np.load(path) as d:
            for k in d.files:setattr(self,k,d[k])
        self.grid=self.y.shape
        return self

"""16 m continuous relief, 2 m inset sheets and a 32 m border-to-border skyline."""
import numpy as np
from scipy.ndimage import gaussian_filter

from bend import ORIGIN, smooth, TUNNEL, BRIDGE, MAIN, xy, utm
from capture import LOCAL, OUTER
from heights import posts, pages, coarse
from land import pack_h
from riparian import Basin

def triangle(y,u,v):
    j=np.clip(u.astype(np.int32),0,y.shape[1]-2)
    i=np.clip(v.astype(np.int32),0,y.shape[0]-2)
    # Subtraction must be signed even for the five-bit occlusion layer.
    # Unsigned wrap would turn a small downhill step into a tree or water.
    a,b,c,d=(y[ii,jj].astype('f',copy=False) for ii,jj in ((i,j),(i,j+1),(i+1,j),(i+1,j+1)))
    s,t=u-j,v-i
    return np.where(s+t<=1,a+(b-a)*s+(c-a)*t,d+(c-d)*(1-s)+(b-d)*(1-t))

def envelope(idx,xz):
    """At a missing neighbour the shared posts must have zero residual.

    Use all eight neighbours. Checking just edges would split a corner
    post shared by three sheets touching the same empty square.
    """
    x,z=xz.T
    ox,oz=(x-LOCAL[0])//128+1,(z-LOCAL[1])//128+1
    has=np.pad(idx>=0,1)
    a=np.arange(65)*2
    d=np.full((len(x),65,65),128,'f')
    for i in (-1,0,1):
        for j in (-1,0,1):
            if i==j==0:continue
            mask=~has[oz+j,ox+i]
            dx=np.maximum(np.abs(a-64-128*i)-64,0)
            dz=np.maximum(np.abs(a-64-128*j)-64,0)
            d[mask]=np.minimum(d[mask],np.hypot(dx[None,:],dz[:,None]))
    return smooth(0,29,d)

class Mesa:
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

    def wide(self):
        # Retain exact 32 m posts at the far seam, including a coarse
        # diagonal split in each interval. Blend the two DEMs over 180 m.
        shadow=gaussian_filter(self.y,1.2)-self.y
        for i in range(0,len(self.y),96):
            block=self.y[i:i+96]
            x,z=np.meshgrid(self.x+np.arange(self.grid[1])*16,self.z+np.arange(i,i+len(block))*16)
            shaped,wet,gap=self.basin.shape(x,z,block)
            green=self.basin.growth(x,z,shaped)
            shade=np.rint(3+np.clip(shadow[i:i+96]*1.7,-3,24))
            self.cover[i:i+96]=(np.rint(7*green).astype('u1')<<5)+shade.astype('u1')
            self.kind[i:i+96]=np.where(wet,80,0)
            dist=np.minimum.reduce((x-self.x,z-self.z,self.X-x,self.Z-z))
            edge=dist<192
            base=triangle(self.far[2],(x[edge]-OUTER[0])/32,(z[edge]-OUTER[1])/32)
            shaped[edge]=base+smooth(0,192,dist[edge])*(shaped[edge]-base)
            block[:]=np.round(shaped*16)/16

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

    def fine(self,src):
        # Fit the 16 m vertices first so that every coarser LOD shares
        # every coincident vertex, then subtract that exact triangle.
        a=np.arange(65)*2
        width=72
        occlusion=self.cover&31
        for lo in range(0,len(src),width):
            slice_=slice(lo,lo+width)
            pts=self.xz[slice_]
            x,z=np.broadcast_arrays(pts[:,0,None,None]+a[None,None,:],pts[:,1,None,None]+a[None,:,None])
            u,v=(x-self.x)/16,(z-self.z)/16
            y=src[slice_]-ORIGIN[2]
            weight=envelope(self.idx,pts)
            # Neighbour rows on sheets already processed share the same
            # measured elevations. Always blend against the original wide grid.
            if lo==0:reference=self.y.copy()
            base=triangle(reference,u,v)
            y=np.where(np.isfinite(y),y,base)
            y,wet,gap=self.basin.shape(x,z,y)
            green=self.basin.growth(x,z,y)
            kinds=np.where(wet,80,0).astype('u1')
            self.grade(x,z,y,kinds,green)
            y=base+(y-base)*weight
            self.inset[slice_]=y
            # Carry only the seven measured green levels and wide-scale AO.
            # Read AO on the same two 16 m triangles as height to avoid
            # any edge discontinuity between relief tiles.
            shade=triangle(occlusion,u,v)
            assert shade.min()>=0 and shade.max()<=31 and green.min()>=0 and green.max()<=1
            attr=np.rint(shade).astype('<u2')+(np.rint(7*green).astype('<u2')<<5)
            assert np.all(attr<=255)
            self.attrs[slice_]=attr+(kinds.astype('<u2')<<8)
            every=np.s_[:,::8,::8]
            iz,ix=v[every].astype(int),u[every].astype(int)
            self.y[iz,ix]=np.rint(y[every]*16)/16
            # Trigger the portal pipeline conservatively for every patch
            # which can contain one corner of a detailed opening.
            at=kinds==70
            if at.any():
                for i in [0,1]:
                    for j in [0,1]:self.kind[v[at].astype(int)+i,u[at].astype(int)+j]=70
            if lo%(width*12)==0:print('shoulders',lo,'/',len(src),flush=True)
        self.offset=np.empty(self.inset.shape,'<i2')
        for lo in range(0,len(src),width):
            s=slice(lo,lo+width)
            x,z=self.xz[s].T
            u,v=np.broadcast_arrays((x[:,None,None]-self.x+a[None,None,:])/16,
                                     (z[:,None,None]-self.z+a[None,:,None])/16)
            base=triangle(self.y,u,v)
            delta=np.rint((self.inset[s]-base)*64)
            delta[:,::8,::8]=0
            assert np.max(np.abs(delta))<32768
            self.offset[s]=delta.astype('<i2')
            self.inset[s]=base+delta/64
        self.clearance()
        self.joints()
        print('sparse relief',self.inset.shape,'residual',self.offset.min()/64,self.offset.max()/64,flush=True)

    def clearance(self):
        # Around a hairpin the nearest centre can be on the upper lane.
        # Measure the actual triangles across the full lower lane. Share a
        # correction by *world post*, including all duplicated inset edges.
        for step in range(3):
            cuts={}
            for r in self.area.roads:
                for side in (-1.,-.7,-.38,0.,.38,.7,1.):
                    pos=r.pos(r.axis,side*r.width)
                    dy=self.field(pos[:,0],pos[:,2])-pos[:,1]+.048
                    which=(dy>.004)&(r.structure==0)
                    for (x,h,z),amount in zip(pos[which],dy[which]):
                        j,i=int((x-self.x)//2),int((z-self.z)//2)
                        for col,row in ((j,i),(j+1,i),(j,i+1),(j+1,i+1)):
                            cuts[col,row]=max(cuts.get((col,row),0),amount)
            if not cuts:break
            print('lowering',len(cuts),'posts by up to',round(max(cuts.values()),3),flush=True)
            for (col,row),amount in cuts.items():
                lowering=np.ceil(amount*16)/16
                if col%8==0 and row%8==0:
                    self.y[row//8,col//8]-=lowering
                for i in range((row-1)//64,row//64+1):
                    for j in range((col-1)//64,col//64+1):
                        at=self.idx[i,j]
                        assert at>=0
                        self.inset[at,row-64*i,col-64*j]-=lowering
            # Update the affected residuals after adjusting parent vertices.
            for lo in range(0,len(self.xz),96):
                s=slice(lo,lo+96)
                x,z=self.xz[s].T
                a=np.arange(65)*2
                u,v=np.broadcast_arrays((x[:,None,None]-self.x+a[None,None,:])/16,
                                         (z[:,None,None]-self.z+a[None,:,None])/16)
                base=triangle(self.y,u,v)
                self.offset[s]=np.rint((self.inset[s]-base)*64).astype('<i2')

    def joints(self):
        x,z=self.xz.T
        for a in range(4):
            dx,dz=((1,0),(0,1),(-1,0),(0,-1))[a]
            i=self.idx[(z-self.z)//128+dz,(x-self.x)//128+dx]
            edge=np.take(self.offset,-1 if a<2 else 0,2 if dx else 1)
            other=np.take(self.offset,0 if a<2 else -1,2 if dx else 1)
            assert not np.any(edge[i<0])
            assert (edge[i>=0]==other[i[i>=0]]).all(),a

    def field(self,x,z):
        x,z=np.broadcast_arrays(x,z)
        u,v=(x-self.x),(z-self.z)
        h=triangle(self.y,u/16,v/16)
        page=self.idx[np.clip((v//128).astype(int),0,self.idx.shape[0]-1),
                      np.clip((u//128).astype(int),0,self.idx.shape[1]-1)]
        sx,sz=u%128*.5,v%128*.5
        j,i=sx.astype(int),sz.astype(int)
        s,t=sx-j,sz-i
        q=self.offset
        a,b,c,d=(q[page,i+dz,j+dx].astype(float) for dx,dz in ((0,0),(1,0),(0,1),(1,1)))
        delta=np.where(s+t<=1,a+(b-a)*s+(c-a)*t,d+(c-d)*(1-s)+(b-d)*(1-t))
        return h+np.where(page<0,0,delta/64)

    def bytes(self):
        out=np.zeros((*self.grid,4),'u1')
        out[:,:,:2].view('<u2')[:,:,0]=pack_h(self.y)
        out[:,:,2]=self.cover
        out[:,:,3]=self.kind
        return out.reshape(-1,4)

    def relief(self):
        return np.r_[(self.idx.ravel()+1).astype('<i2'),self.offset.ravel(),self.attrs.ravel().view('<i2')]

    def save(self,path):
        np.savez(path,offset=self.offset,attrs=self.attrs,cover=self.cover,y=self.y,kind=self.kind)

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

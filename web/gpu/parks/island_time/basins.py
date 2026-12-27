"""Kolekole and the stream below Kahūnā Falls.

The plan follows five NHD reaches. Their junction is a recorded coordinate.
The ten-metre elevations include tree cover, cliffs and uphill steps. Set the
vertical grade from the two game sills and a downhill fit through the valley.
The low-flow width, boulders, ledges and pool shapes are art direction.
"""
import numpy as np
from scipy.ndimage import gaussian_filter1d
from scipy.optimize import isotonic_regression
from scipy.spatial import cKDTree
from shapely import get_coordinates

from voyage import smooth
from paths import axes
from landform import surface
from survey import unit
from earth import DROPS, cascade, rim
from geometry import place
from forest import tint

ROCK=['524940','4d4b3d','494236','626048','43413d','626354']


def valley(line):
    return (get_coordinates(line)-[275000,2197000])*[1.,-1.]


def length(xz):
    return np.r_[0.,np.cumsum(np.linalg.norm(np.diff(xz,axis=0),axis=1))]


def even(path):
    d=length(path)
    s=np.linspace(0,d[-1],round(d[-1]*2)+1)
    p=np.column_stack([np.interp(s,d,q) for q in path.T])
    # Round intermediate vertices, pin both ends to the selected record.
    w=smooth(0,9,np.minimum(s,s[-1]-s))[:,None]
    return s,p+w*(gaussian_filter1d(p,7,axis=0)-p)


def fit(path,upper,lower):
    s,p=even(path)
    tr=unit(np.gradient(p,axis=0))
    across=tr[:,[1,0]]*[1,-1]
    # Sample the valley, not a single pixel of scar or canopy.
    band=p[:,None,:]+across[:,None,:]*np.arange(-10.,11.,2.)[None,:,None]
    h=surface('AKAK',275000+band[:,:,0],2197000-band[:,:,1])
    low=np.percentile(h,16,axis=1)
    support=gaussian_filter1d(low,10)
    # A gentle lower bound keeps water moving through a horizontal
    # quantization band. Do not infer discharge or navigability.
    h=isotonic_regression(support+.004*s,increasing=False).x-.004*s
    h=gaussian_filter1d(h,17)
    if upper is not None:
        h=np.minimum(h,upper-.004*s)
        h=upper+(h-upper)*smooth(8.,43.,s)
    if lower is not None:
        u=s[-1]-s
        h=np.maximum(h,lower+.004*u)
        h=lower+(h-lower)*smooth(0.,31.,u)
    return s,p,h


def reaches():
    data=axes()
    kole=valley(data['kolekole'])
    side=valley(data['tributary'])
    crow=np.argmin(np.linalg.norm(kole-DROPS[0][:2],axis=1))
    fall=np.argmin(np.linalg.norm(side-DROPS[1][:2],axis=1))
    join=int(np.argmin(np.linalg.norm(kole-side[-1],axis=1)))
    if (not 0<crow<join<len(kole)-1 or not 0<fall<len(side)-1 or
            np.linalg.norm(kole[join]-side[-1])>.005):raise ValueError('Check NHD joins')
    for raw,j in [(kole[crow:join+1],0),(side[fall:],1)]:
        s,p=even(raw)
        # Below the two pools the branches approach one common level.
        # Preserve the straight drop in the short steep tributary.
        level=DROPS[j][-1]+.045
        if j==0:
            t=[0.,52.,153.,292.,416.,482.,523.,552.,566.,s[-1]]
            y=[level,level,237.61,236.18,233.48,231.72,225.85,217.04,214.92,214.71]
        else:
            t=[0.,33.,49.,69.,87.,106.,118.,s[-1]]
            y=[level,level,246.62,241.11,233.07,219.24,214.92,214.71]
        from scipy.interpolate import PchipInterpolator
        yield j,s,p,PchipInterpolator(t,y)(s),5.49 if not j else 3.78
    s,p,h=fit(kole[join:],214.71,None)
    yield 2,s,p,h,6.41
    for raw,j in [(kole[:crow+1],0),(side[:fall+1],1)]:
        # Join each stream to the upstream end of the corresponding
        # fine-scale headwater. The short east bank at Kahūnā bends more
        # tightly than the coarse survey of the tributary.
        u=-45. if not j else -28.
        x,z=rim(j,u,1.7*np.sin(u/17.))
        level=DROPS[j][-2]+.34+smooth(-3,-56,u)*3.5
        path=np.vstack([raw[length(raw)<length(raw)[-1]+u-9.],[x,z]])
        s,p,h=fit(path,None,level)
        yield j+3,s,p,h,3.18 if not j else 2.34


class Rivers:
    """Sample both the terrain cut and a continuous water surface on one grid."""
    def __init__(self,earth):
        self.streams=list(reaches())
        pts=np.concatenate([r[2] for r in self.streams])
        self.center=cKDTree(pts)
        self.altitude=np.concatenate([r[3] for r in self.streams])-355.
        # Evaluate only near a bank. The curved river is a few metres
        # wide in a forest sheet of nearly thirty square kilometres.
        cells=np.zeros(earth.grid,bool)
        cells[earth.index(*pts.T)]=True
        from scipy.ndimage import maximum_filter
        cells=maximum_filter(cells,51)
        self.sl=np.nonzero(cells)
        x,z=earth.xs[self.sl[1]],earth.zs[self.sl[0]]
        self.point=np.stack((x,z),axis=1)
        self.edge=np.full(x.shape,1e5)
        self.level=np.zeros(x.shape)
        self.uv=np.zeros((len(x),2))
        self.force=np.zeros(x.shape)
        self.pool=np.zeros(x.shape,'u1')
        self.width=np.zeros(x.shape)
        self.end=np.ones(x.shape)
        for key,s,p,h,width in self.streams:
            if np.max(np.diff(h))>1.e-5:raise ValueError('Water uphill')
            v=unit(np.gradient(p,axis=0))
            flow=gaussian_filter1d(-np.gradient(h,s),4)
            dist,i=cKDTree(p).query(self.point,distance_upper_bound=48.)
            here=np.flatnonzero(np.isfinite(dist))
            i=i[here]
            t=s[i]
            dx,dz=(self.point[here]-p[i]).T
            across=dx*v[i,1]-dz*v[i,0]
            size=width*(1.+.133*np.sin(.111*t+key)+.137*np.sin(.341*t+key*3)+.053*np.cos(.542*t))
            size+=.243*np.cos(dx*.627+dz*.417+t*.243)
            # The steep run seaward of the junction narrows and breaks
            # over ledges. Each shore has its own sequence of outcrops.
            rapids=smooth(.32,1.17,flow[i])
            size*=1.+rapids*(.169*np.sin(.72*t+.96*across)-.31)
            size=np.maximum(1.96,size)
            margin=dist[here]-size
            valid=margin<self.edge[here]
            if key<2:
                # A very steep drop begins behind the pool. Do not cut
                # through the overhang back to the high stream above it.
                u,_=cascade(x[here],z[here],key)
                valid&=(u>1.32)|(t>60)
            ix=here[valid]
            self.edge[ix]=margin[valid]
            self.width[ix]=size[valid]
            self.level[ix]=h[i[valid]]-355.
            self.uv[ix]=np.c_[across,t][valid]
            self.force[ix]=smooth(.022,.256,flow[i[valid]])
            if key==2:
                self.end[ix]=smooth(0.,31.,s[-1]-t[valid])
            elif key>=3:
                # Stop before the edge of the underlying data. Bury the
                # far end under the existing uncut canopy.
                limit=93 if key==4 else 0
                self.end[ix]=smooth(limit,limit+35,t[valid])
            else:self.end[ix]=1.
        # Fit the two confluences at the bottom of the drops. A single
        # vertex belongs to one water elevation, including at the outlet.
        for j,(_,__,f,lip,base) in enumerate(DROPS):
            u,v=cascade(x,z,j)
            scale=1. if not j else .56
            radial=np.hypot((u/scale-19.)*.86,v/scale)
            ang=np.arctan2(v,u-19*scale)
            size=22.+1.73*np.sin(3*ang)+1.52*np.cos(5*ang+.5)+.98*np.cos(9*ang)
            margin=(radial-size)*scale+.44*np.cos(.85*v+.26*u)+.42*np.cos(.49*u-.38*v)
            basin=(margin<17.)&(u>-.04)
            take=basin&(margin<self.edge)
            self.edge[take]=margin[take]
            self.width[take]=18.*scale
            self.level[take]=base-355+.045
            self.force[take]=0.
            self.end[take]=1.
            mask=basin&(radial<21.7)
            self.pool[mask]=j+1
            self.level[mask]=base-355+.045
        # Fade the ends into solid ground. Keep the whole visible span
        # (including a small underwater margin) inside the new sheet.
        self.edge+=13.*(1.-self.end)
        self.level-=2.*(1.-self.end)

    def carve(self,earth):
        x,z=self.point.T
        h=earth.y[self.sl]
        d=self.edge
        rough=.42*np.sin(.637*x-.38*z)+.271*np.cos(.264*x+.71*z)
        rough+=.34*np.sin(.96*z+.446*x)*np.sin(.516*x-.23*z)
        rise=.72+.46*rough
        # Leave high banks intact except for a small channel section.
        target=self.level+np.clip(d*.58,-1.22,rise)
        gentle=self.level+np.maximum(.67,d*.193)
        target+=smooth(.834,10.4,d+1.88*rough)*np.maximum(0,np.minimum(h,gentle+16)-target)
        target+=smooth(-2.2,1.,d)*(.66+.69*self.force)*rough
        w=smooth(13.4,1.42,d)
        # Keep the upstream end below its own fine shelf. Bleeding onto
        # that shelf would move the camera's highest static support.
        for j in range(2):
            u,v=cascade(x,z,j)
            w*=1.-smooth(23.,14.,abs(v))*smooth(-25. if j==0 else -23.,-17.,u)*smooth(0.,-3.1,u)
        # Do not turn the high lip into a second gap beneath the drop.
        for j in range(2):
            u,v=cascade(x,z,j)
            w*=1.-smooth(44.,21.,np.hypot(u,v))*smooth(3.73,.0,u)*smooth(-13.,-3.,u)
        h=h+(target-h)*w
        earth.y[self.sl]=h
        wet=(d<0)&(h<self.level)
        idx=tuple(i[wet] for i in self.sl)
        earth.kind[idx]=np.where(self.pool[wet]>0,80,81)
        earth.cover[idx]=0.

    def water(self,g,earth):
        """One triangulation for both pools, both forks and the stream.

        The signed height on every common edge is identical. The material
        can change at a face, while the bed, map and camera agree on where
        the surface lies. No flat disks end in the middle of the gorge.
        """
        actual=earth.kind[self.sl]
        wet=(self.edge<0)&(actual>=80)&(earth.y[self.sl]<self.level)
        verts=np.zeros(earth.grid,'i4')
        verts[self.sl]=np.arange(len(wet))
        row,col=(i[wet] for i in self.sl)
        # Emit only quads sharing a point with water, including the narrow
        # underwater apron on the dry side. Use the same diagonal as soil.
        water=np.zeros(earth.grid,bool)
        water[row,col]=True
        mask=(water[:-1,:-1]|water[:-1,1:]|water[1:,:-1]|water[1:,1:])
        z,x=np.nonzero(mask)
        quad=np.stack([verts[z,x],verts[z,x+1],verts[z+1,x],verts[z+1,x+1]],axis=1)
        keys=quad[:,[0,1,2,2,1,3]].reshape(-1,3)
        keys=keys[np.any(wet[keys],axis=1)]
        ids,local=np.unique(keys,return_inverse=True)
        local=local.reshape(-1,3)
        xy=self.point[ids]
        # For a dry vertex beyond a cut continue its nearest wet level
        # just into the bank. In particular do not span a 134 m drop.
        _,k=cKDTree(self.point[wet]).query(xy)
        near=np.flatnonzero(wet)[k]
        under=earth.y[self.sl][ids]-.118
        level=np.where(wet[ids],self.level[ids],np.minimum(under,self.level[near]))
        same=wet[ids]|((abs(self.level[ids]-self.level[near])<8.61)&(self.edge[ids]<5.))
        level=np.where(same&~wet[ids],np.minimum(under,self.level[ids]),level)
        points=np.column_stack([xy[:,0],level,xy[:,1]])
        if np.max(np.ptp(level[local],axis=1))>11:raise ValueError('Disconnected water')
        key=self.pool[near]
        pools=key[local].max(axis=1)
        for j in (0,1,2):
            group=local[pools==j]
            if not len(group):raise ValueError('Empty water section')
            subset,triangles=np.unique(group,return_inverse=True)
            use=ids[subset]
            pos=points[subset]
            if j:
                a,b=cascade(pos[:,0],pos[:,2],j-1)
                scale=1 if j==1 else .56
                uv=np.c_[a/scale-19.,b/scale]
                tone=np.broadcast_to([.02,.137,.18],(len(pos),3))
            else:
                uv=self.uv[use]
                force=self.force[use]
                across=np.clip(abs(uv[:,0])/np.maximum(1.,self.width[use]),0,1)
                turbulence=.5+.5*np.sin(.791*uv[:,1]+.94*uv[:,0])
                # Encode a frothy but broken stream over the steepest
                # step. Carry phase at a local scale in the half-float UVs.
                x,z=pos[:,0],pos[:,2]
                broken=.49+.256*np.sin(.817*x+1.129*z)+.246*np.cos(.91*z-.42*x)
                tone=np.c_[force*(.44+.53*broken),.28*force+turbulence*(.119+force*.34),.627*across**2]
                uv=uv.copy()
                uv[:,1]-=1330.
            v=np.zeros((len(pos),13),'f')
            v[:,:3]=pos
            v[:,9]=1.
            # A single up normal reverses across the camera horizon on
            # steep runs. Accumulate face normals on this very surface.
            ix=triangles.reshape(-1,3)
            a,b,c=pos[ix].transpose(1,0,2)
            normal=np.cross(c-a,b-a)
            weighted=np.zeros_like(pos)
            for col in ix.T:np.add.at(weighted,col,normal)
            v[:,3:6]=unit(weighted)
            if j:v[:,3:6]=[0,1,0]
            v[:,6:9]=tone
            v[:,10:12]=uv
            v[:,12]=7 if j else 32
            g.static((v,triangles.ravel().astype('u4')))
        self.banks(g,earth)
        print('Kolekole branches',len(row),'wet nodes',len(keys),'triangles')

    def banks(self,g,earth):
        """Damp banks with loose, rounded rock, fern and low cover."""
        rng=np.random.default_rng(1843)
        h=earth.y[self.sl]
        x,z=self.point.T
        slope=np.hypot(earth.field(x+1,z)-earth.field(x-1,z),earth.field(x,z+1)-earth.field(x,z-1))*.5
        inside=(self.edge>-2.39)&(self.edge<4.3)&(abs(h-self.level)<1.8)&(self.end>.86)
        inside&=slope<1.26
        apron=(self.pool>0)|(self.width>9.)
        weight=.218+.124*np.sin(x*.249+z*.341)+.34*apron+.151*self.force
        selected=inside&(rng.random(len(x))<weight)
        c=np.c_[x[selected],h[selected],z[selected]]
        c[:,[0,2]]+=rng.normal(0,.288,(len(c),2))
        c[:,1]=earth.field(c[:,0],c[:,2])
        size=rng.uniform(.62,2.98,len(c))*(1.+.388*apron[selected]+.382*self.force[selected])
        c[:,1]-=(.135+.14*self.force[selected])*size
        color=tint(ROCK,rng.random(len(c)),rng.uniform(.62,1.067,len(c)))
        g.group('streamstone',place(c,np.c_[1.13*size,size*rng.uniform(.52,1.02,len(c)),size],
                rng.uniform(0,6.28,len(c)),color,rng.random(len(c))),end=415)
        plants=(self.edge[selected]>.15)&(self.force[selected]<.51)&(rng.random(len(c))<.756)
        n=plants.sum()
        pos=c[plants].copy()
        pos[:,1]+=.216*size[plants]
        scale=rng.uniform(.86,2.75,n)*(1.+.28*apron[selected][plants])
        g.group('bankfern',place(pos,scale[:,None],rng.uniform(0,6.28,n)),end=154)

    def woods(self,g,p,habitat):
        """Continue the forest along the gorge beyond the race corridor."""
        from ravine import MOSS
        rng=np.random.default_rng(157)
        h=p.y[self.sl]
        x,z=self.point.T
        slope=np.hypot(p.field(x+1,z)-p.field(x-1,z),p.field(x,z-1)-p.field(x,z+1))*.5
        # Clefts hold ferns and wet rock, not the same trees as flat fields.
        depth=self.edge
        wet=(depth<19.)&(depth>.27)&(self.width>0)
        keep=wet&(rng.random(len(x))<.14+.17*np.clip(slope,0.,1.))
        for j,(cx,cz,*_) in enumerate(DROPS):
            downstream,side=cascade(x,z,j)
            keep&=(np.hypot(x-cx,z-cz)>60.)|(downstream>3.1)
        idx=np.flatnonzero(keep)
        n=len(idx)
        color=tint(MOSS,rng.random(n),rng.uniform(.76,1.04,n))
        at=np.c_[x[idx],h[idx]-.174,z[idx]]
        scale=rng.uniform(.89,3.96,n)*(.81+.43*smooth(.7,2.47,slope[idx]))
        angle=rng.random(n)*6.28
        vines=(depth[idx]>1.39)|(slope[idx]>.526)
        g.group('vines',place(at[vines],np.c_[scale,scale*1.33,scale][vines],angle[vines],
                              color[vines],rng.random(sum(vines))),end=377)
        fern=(slope[idx]<.69)&(depth[idx]>1.36)&(rng.random(n)<.241)
        g.group('treeFern',place(at[fern],rng.uniform(.41,1.38,(sum(fern),1)),
                    angle[fern],color[fern]*1.11,rng.random(sum(fern))),end=197)
        # Add no solid cover over the banks of the main drops. Select a
        # broader swath around the more distant river with enough overlap
        # to blend into the trees planted along the approach and the road.
        base=rng.uniform([-1820,-1716],[2100,440],(131000,2))
        rivers=cKDTree(np.concatenate([r[2][::4] for r in self.streams]))
        d,_=rivers.query(base,distance_upper_bound=339.)
        keep=(d>13.5)&(d<339.)
        base=base[keep];d=d[keep]
        road,_=habitat.lanes.query(base,distance_upper_bound=882.)
        green,dense=habitat.bio.at(base)
        x,z=base.T
        ok=(road>341.)&(green>.34)&(p.kind[p.index(x,z)]<80)
        # On a steep waterfall a distant cluster can project out with
        # its underside visible. Give near banks real woody roots and
        # let the rock and creepers take the steeper grades.
        rooted=(d<66.)&(road>215.)&(green>.36)&(p.kind[p.index(x,z)]<80)
        rooted&=rng.random(len(x))<.36+.54*dense
        i=np.flatnonzero(rooted)
        u,v=x[i],z[i]
        slope=np.hypot(p.field(u+1,v)-p.field(u-1,v),p.field(u,v+1)-p.field(u,v-1))*.5
        i=i[slope<1.12]
        habitat.sprinkle('treeRain',base[i],rng.uniform(.58,1.19,len(i)),MOSS,-.256,radius=.4,height=5.)
        ok&=d>41.
        weight=(.24+.77*dense)*smooth(339.,114.,d)*smooth(350.,596.,road)
        ok&=(rng.random(len(base))<weight)
        x=x[ok];z=z[ok]
        y=p.field(x,z)
        height=rng.uniform(8,19,len(x))*(.633+.42*green[ok])
        color=tint(MOSS,rng.random(len(x)),rng.uniform(.73,1.09,len(x)))
        g.group('hillside',place(np.c_[x,y-.166*height,z],height[:,None],rng.random(len(x))*6.28,color))
        # Protect an open passage above each reach in free flight.
        # Filter only foliage without collision. Tangible trunks are
        # selected before the solid list is filled in vegetation.py.
        for (name,_,__),groups in g.groups.items():
            if name not in ('hillside','vines'):continue
            for index,items in enumerate(groups):
                x,y,z=items[:,[3,7,11]].T
                span=np.linalg.norm(items[:,[0,8]],axis=1)
                dist,node=self.center.query(np.c_[x,z])
                radius=(.694 if name=='hillside' else .39)*span+2.74
                trim=(dist<radius)&(abs(y-self.altitude[node])<31.)
                if trim.any():groups[index]=items[~trim]

"""Keep forest and field edges registered in the dry aerial image.
Foliage and clumps are invented. Laser envelopes are bounds, not species.
"""
from math import pi
import numpy as np
from scipy.spatial import cKDTree
from country import AREA,xy,utm,unit,smooth,read
from geometry import place,rgb
from sightlines import mask
import evergreen
from pacific import pix,SEA

FOREST={'dia':['376555','36614b','305c47','3e7356','507b4f'],'pas':['345e50','38634f','486639','597644','438066'],
        'pra':['3c603d','49744d','366444','598451','687f3f']}
BRUSH={'dia':['448449','568142','5d873d','408965'],'pas':['687a43','597833','646531','858844'],
       'pra':['75894a','7c8f3f','8d9439','7f873e']}
BLOOM={'dia':['d8c9b8','efb52a','b282d2','d198de'],'pas':['eba91c','eeb930','f6dda3','ce5a76'],
       'pra':['f5b827','fae3b3','aca0eb','da7566']}
DRY={'dia':['81a453','538035','779548','729a42'],'pas':['6c893d','80a153','ab9a41','bfac53'],
     'pra':['cf9e48','dfaa49','d2a552','b7a64b']}
CLIFF={'dia':['706e64','857e6f','615a4b','857364'],'pas':['635949','836551','5c594c','816f53'],
       'pra':['98856a','cb986e','83776a','ba8a62']}

class Nursery:
    def __init__(self,g,p):
        self.g,self.p=g,p
        self.area=a=p.area
        self.k=k=a.zone
        self.rng=np.random.default_rng(dict(dia=4589,pas=3239,pra=778)[k])
        self.road=cKDTree(a.points[::6])
        pad=np.asarray(g.pads)
        self.pads=cKDTree(pad[:,:2])
        self.radii=pad[:,2]
        self.frames=[]
        code=next(key for key in AREA if AREA[key]==k)
        for rec in read('profiles/sightlines.json')[code]:
            base=xy(k,rec['utm'])
            q=xy(k,rec['aim'])-base
            self.frames.append((base,unit(q),min(167.,np.linalg.norm(q))))
        # Preserve the actual view from the walking trail. The bow
        # of Lighthouse Point reaches a clear view of both bridges.
        if k=='dia':
            self.frames.append((np.array([968.,-440.]),unit(np.array([-.35,.94])),136.))
        if k=='pra':
            self.frames.append((np.array([700.,5313.]),unit(np.array([.41,-.92])),68.))
        if k=='pas':
            for key,at,aim,radius in [('point',1050,[-708,-568],143),('goose',863,[-680,-499],122),
                                      ('tideline',115,[-702,-516],47),('cliffs',310,[-2255,-1786],27)]:
                origin=a.by[key].pos(at)[[0,2]]
                self.frames.append((origin,unit(aim-origin),radius))

    def open(self,q,margin=0.):
        d,i=self.pads.query(q,k=min(len(self.radii),4))
        gap=np.min(d-self.radii[i],axis=-1) if len(self.radii)>1 else d-self.radii[i]
        return gap>margin

    def lens(self,q):
        clear=np.ones(len(q),bool)
        for origin,v,reach in self.frames:
            d=q-origin
            i=np.flatnonzero(np.max(abs(d),axis=1)<reach+18)
            if not len(i):continue
            dx=d[i]@v
            across=abs(d[i]@np.array([-v[1],v[0]]))
            clear[i]&=~((dx>-5.)&(dx<reach+6.)&(across<5.76+dx*.196))
        return clear

    def sample(self,q):
        x,z=q.T;p=self.p
        y=p.field(x,z)
        dx=p.field(x+1.29,z)-p.field(x-1.29,z)
        dz=p.field(x,z+1.29)-p.field(x,z-1.29)
        slope=np.hypot(dx,dz)/2.58
        veg,light,wood=p.basin.detail(x,z)
        return y,slope,veg,light,wood

    def colors(self,table,n):
        palette=np.array([rgb(s) for s in table[self.k]])
        return palette[self.rng.integers(0,len(palette),n)]*self.rng.uniform(.84,1.14,(n,1))

    def plan(self,extent,spacing):
        # Select blocks by distance to any travelled lane. Use a shared
        # lattice within a block instead of planting overlapping corridors.
        rng=self.rng
        tile=128
        width=round(tile/spacing)
        stride=tile/width
        e=np.arange(-1-(extent//tile),2+(extent//tile))
        gx,gz=np.meshgrid(e,e)
        ids=np.unique(np.floor(self.area.points[::54]/tile).astype(int),axis=0)
        coords=ids[:,None,:]+np.c_[gx.ravel(),gz.ravel()]
        use=np.unique(coords.reshape(-1,2),axis=0)*tile
        near,_=self.road.query(use+tile*.5,distance_upper_bound=extent+93)
        use=use[np.isfinite(near)]
        v=np.arange(width)
        a,b=np.meshgrid(v,v)
        plane=np.c_[a.ravel(),b.ravel()]
        for s in range(0,len(use),68):
            batch=use[s:s+68]
            jitter=rng.uniform(.07,.93,(len(batch),len(plane),2))
            pts=(batch[:,None,:]+(plane+jitter)*stride).reshape(-1,2)
            d,i=self.road.query(pts,distance_upper_bound=extent,workers=4)
            take=np.flatnonzero(d<extent)
            if not len(take):continue
            yield pts[take],d[take]

    def dry(self,q,y):
        b=self.p.basin
        i=(q[:,0]-b.x)/16-.5;j=(q[:,1]-b.z)/16-.5
        keep=np.ones(len(y),bool)
        if self.k!='dia':keep&=(y>SEA+.56)
        for level,chart in b.planes:
            keep&=(pix(chart,i,j)<-1.25)|(y>level+.74)
        return keep

    def forest(self):
        k=self.k;g=self.g;rng=self.rng
        for q,near in self.plan(418.,5.8 if k!='pra' else 6.6):
            y,slope,leaf,b,wood=self.sample(q)
            gap=self.area.gap(q)
            # Remove the terrain elevation, since the source envelope
            # stores heights in metres NAVD88 and uses multiple vintages.
            measured=mask(k,utm(k,q))-y-self.area.origin[2]
            measured=np.where((measured>-2)&(measured<87.),measured,np.nan)
            have=np.isfinite(measured)
            chance=(.094+.868*wood)*smooth(.057,.51,leaf)
            if k=='pra':chance*=smooth(.72,.38,b)
            seaedge=k!='dia'
            chance=np.where(have,(.26+wood*.71)*smooth(4.,18.,measured),chance)
            guess=9.04+wood*20.2+rng.uniform(-4.,7.6,len(y))
            height=np.where(have,measured*rng.uniform(.91,1.072,len(y)),guess)
            height=np.clip(height,5.1,56.)
            if k=='pas':
                # The south face of Pass Island is rock, with trees
                # above the bridge. Shadow in the orthophoto hides the crowns.
                island=((q[:,0]+717)/112)**2+((q[:,1]+715)/109)**2<1
                edge=island & (y>26)&(gap>2.9)
                height[edge]=np.maximum(height[edge],rng.uniform(15.,26.,edge.sum()))
                chance[edge]=np.maximum(chance[edge],.87)
            chance*=smooth(1.23,.48,slope)*(.75+.15*smooth(9.,39.,near))
            chance*=(1.-.93*smooth(131.,445.,near))
            if k=='pra':
                # A hedgerow can be only one 4 m cell across. Leave a
                # break along a ploughed field even on a high return.
                chance*=smooth(.751,.389,b)
            ids=np.flatnonzero((rng.random(len(y))<chance)&self.dry(q,y)&
                  (gap>1.52)&self.open(q,1.78)&self.lens(q))
            if not len(ids):continue
            u=q[ids];t=height[ids];length=len(t)
            shore=(y[ids]<19.) if seaedge else np.zeros(length,bool)
            species=np.where(rng.random(length)<.38,'hemlock','fir')
            species=np.where((t<13.3)&(rng.random(length)<.68),'sycamore',species)
            species=np.where(shore&(t<14.),'cypress',species)
            colors=self.colors(FOREST,length)
            for kind,model,radius in [('fir',28.,.52),('hemlock',28.,.54),('cypress',10.8,.59),('sycamore',13.5,.55)]:
                pick=species==kind
                if not pick.any():continue
                ii=ids[pick]
                Y=t[pick]/model
                fat=np.clip((Y**.68)*rng.uniform(.85,1.24,len(ii)),.51,1.68)
                fat=np.minimum(fat,(gap[ii]-.75)/(radius*1.72))
                pts=np.c_[u[pick,0],y[ii]-.084,u[pick,1]]
                pose=place(pts,np.c_[fat,Y,fat],rng.uniform(-pi,pi,len(ii)),colors[pick],rng.random(len(ii)))
                g.group('tree-'+kind,pose)
                g.solid(pts,radius*fat,t[pick]*.87,base=-.77)

    def banks(self):
        k=self.k;g=self.g;rng=self.rng
        for q,near in self.plan(123.,3.38):
            y,slope,leaf,b,wood=self.sample(q)
            gap=self.area.gap(q)
            dry=self.dry(q,y)
            valid=(gap>.87)&self.open(q,.94)&dry
            roll=rng.random(len(q))
            cliff=smooth(.23,1.49,slope)
            water=self.p.basin
            beach=pix(water.maps[:,:,2],(q[:,0]-water.x)/16-.5,(q[:,1]-water.z)/16-.5)
            shoal=smooth(.35,.55,beach)
            # Small cobbles collect at the foot. On the actual cliff,
            # key the long edge of interlocking slabs into the contour.
            coast=(q[:,0]<-469.)&(q[:,0]>-1850.)&(q[:,1]<-105.)&(q[:,1]>-954.) if k=='pas' else np.zeros(len(q),bool)
            rock=valid&(cliff>.157)&(gap>1.67)&(roll<(.052+.137*cliff)*smooth(103.,41.,near))
            spine=.53*np.sin(q[:,0]*.093+q[:,1]*.145)+.42*np.cos(q[:,0]*.217-q[:,1]*.335)
            rock&=self.lens(q)&(spine>-.285)
            if k=='pas':
                rock&=np.linalg.norm(q-[-1374,-728],axis=1)>28.
            if k=='dia':
                rock&=(np.linalg.norm(q-[968,-440],axis=1)>18.)
                rock&=(np.linalg.norm(q-[-1548,-806],axis=1)>196.)
            blocks=valid&~rock&(slope<.539)&(roll<(.016+shoal*.142)*smooth(73.,22.,near))
            blocks&=(gap>1.02)&self.lens(q)
            ids=np.flatnonzero(rock)
            if len(ids):
                nr=len(ids)
                u=q[ids];x,z=u.T;steep=cliff[ids]
                dx=self.p.field(x+2,z)-self.p.field(x-2,z)
                dz=self.p.field(x,z+2)-self.p.field(x,z-2)
                a=np.arctan2(dx,-dz)+rng.uniform(-.259,.259,nr)
                surf=coast[ids]
                w=np.minimum(gap[ids]*1.1,rng.uniform(3.02,12.78,nr)*(1+.596*steep+.174*surf))
                h=w*(.291+.351*steep)*rng.uniform(.77,1.215,nr)
                size=np.c_[w,h,w*rng.uniform(.337,.526,nr)]
                pts=np.c_[x,y[ids]-.36*h,z]
                colors=self.colors(CLIFF,nr)
                colors=colors*.27+np.array([.464,.455,.438])*.73
                colors*=np.clip(.79+.45*b[ids,None],.86,1.14)
                phase=rng.random(nr)
                for name,idx in [('bedrock-a',phase<.565),('bedrock-b',phase>=.565)]:
                    if idx.any():g.group(name,place(pts[idx],size[idx],a[idx],colors[idx],phase[idx]))
                j=(w>1.431)&(gap[ids]>.766*w+.323)
                if j.any():g.solid(pts[j],w[j]*.387,h[j]*.574,base=-.51)
            chance=.12 if k=='pra' else .31
            brush=valid&~rock&~blocks&(rng.random(len(q))<chance*leaf*smooth(69.,14.,near)*smooth(1.,.26,slope))
            brush&=(gap>2.24)&self.lens(q)
            for group,sel in [('brush',brush),('ledge',blocks)]:
                ids=np.flatnonzero(sel)
                if not len(ids):continue
                n=len(ids);u=q[ids]
                if group=='brush':
                    h=rng.uniform(.36,1.27 if k=='pra' else 1.66,n)
                    w=np.minimum(h*1.23,(gap[ids]-.53)*.632)
                    colors=self.colors(BRUSH,n);H=y[ids]-.16
                else:
                    r=rng.random(n)**2
                    w=np.minimum(gap[ids]*1.05,.28+r*(1.817+cliff[ids]*1.8))
                    h=w*rng.uniform(.64,1.53,n)
                    colors=self.colors(CLIFF,n);H=y[ids]-.22*h
                size=np.c_[w,h,w*rng.uniform(.77,1.17,n)]
                pts=np.c_[u[:,0],H,u[:,1]]
                g.group(group,place(pts,size,rng.uniform(-pi,pi,n),colors,rng.random(n)))
                if group=='ledge':
                    j=(w>1.2)&(gap[ids]>.7*w+.21)
                    if j.any():g.solid(pts[j],w[j]*.46,h[j]*.53,base=-.31)

    def verges(self):
        g=self.g;k=self.k;rng=self.rng
        for q,near in self.plan(17.,1.197):
            y,slope,leaf,b,wood=self.sample(q)
            gap=self.area.gap(q)
            use=self.open(q,-.14)&self.dry(q,y)&(slope<.89)&(gap>.78)
            use&=rng.random(len(q))<(.32+.378*leaf)*smooth(14.8,5.3,gap)
            patch=np.sin(q[:,0]*.479+np.sin(q[:,1]*.38))+np.cos(q[:,1]*.356+q[:,0]*.127)
            if k!='pra':
                fern=use&(leaf>.23)&(rng.random(len(y))<.47)&(gap>1.89)
                flowers=use&~fern&(patch>1.66)&(b>.402)
            else:
                fern=np.zeros(len(q),bool)
                flowers=use&(patch>.62)&(y>2.6)&(slope<.56)
            for grp,sel,colors in [('fern',fern,BRUSH),('flowers',flowers,BLOOM),('grass',use&~fern&~flowers,DRY)]:
                ids=np.flatnonzero(sel)
                if not len(ids):continue
                n=len(ids)
                h=rng.uniform(.356,1.164,n)
                if grp=='fern':h+=.169
                loc=np.c_[q[ids,0],y[ids]-.073,q[ids,1]]
                tint=self.colors(colors,n)
                if grp=='fern':tint=.61+.44*tint
                g.group(grp,place(loc,np.c_[np.sqrt(h),h,np.sqrt(h)],rng.uniform(-pi,pi,n),tint,rng.random(n)))

    def skyline(self):
        # A less dense band follows the *regional* canopy beyond the last
        # planting. Keep water and ridgelines visible from the upper road.
        p=self.p;g=self.g;rng=self.rng
        j,i=np.nonzero(p.basin.maps[:,:,3]>.24)
        take=rng.random(len(i))<(.56 if self.k=='dia' else .293)*p.basin.maps[j,i,3]
        i,j=i[take],j[take]
        q=np.c_[i*16+p.x,j*16+p.z]+rng.uniform(0,16,(len(i),2))
        d=self.road.query(q,distance_upper_bound=2634.,workers=4)[0]
        y=p.field(*q.T)
        ids=np.flatnonzero((d>348.)&(d<2634.)&self.dry(q,y))
        if not len(ids):return
        n=len(ids)
        h=rng.uniform(12.,29.,n)
        width=h*rng.uniform(.51,.849,n)
        g.group('bank',place(np.c_[q[ids,0],y[ids]-h*.019,q[ids,1]],np.c_[width,h,width],
                rng.uniform(-pi,pi,n),self.colors(FOREST,n),rng.random(n)))


def install(g,p):
    evergreen.install(g)
    field=Nursery(g,p)
    field.forest()
    field.banks()
    field.verges()
    field.skyline()
    print('stands',[(key,sum(map(len,rows))) for (key,mode,end),rows in g.groups.items() if key in
                    ('brush','bedrock-a','bedrock-b','ledge','fern','grass','flowers','bank') or key.startswith('tree-')],flush=True)

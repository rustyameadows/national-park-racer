"""Respect measured trunks, canopy, grass openings, bare stone and water."""
import sys
from math import pi
import numpy as np
from scipy.spatial import cKDTree
from country import AREA,ROOT,xy,utm,unit,smooth,read,ARCH
from geometry import place,rgb
from sightlines import mask
from footprints import footprints
from sierra import pix
import grove,optics
sys.path.append(str(ROOT/'web/gpu/parks'))
from pacific_passage import evergreen

FOREST={'seq':['426443','436742','3e5d37','516f40','476740'],
        'kin':['48653b','405d3d','4b6e35','51743d','395740'],
        'tio':['3d6644','39614b','507447','4e713e','44664a']}
BRUSH={'seq':['697c30','65852d','507835','819646'],
       'kin':['97a34b','75983d','698238','669549'],
       'tio':['8d9c35','628840','899342','68823e']}
BLOOM={'seq':['c27484','e1c49d','8d89c7','fac756'],
       'kin':['db8265','f0af38','edc8ce','bbb4dc'],
       'tio':['ebbe4b','d599b7','8c88c8','ffffff','fedf55']}
DRY={'seq':['959347','578638','9a863d','85a542'],
     'kin':['879236','baa44c','84aa3c','daaa5d'],
     'tio':['bd9b4a','a4974d','789045','a58d45','8e983c']}
CLIFF={'seq':['9a8a71','8a765e','706352','ad9170'],
       'kin':['928675','776f63','b09b80','928e84'],
       'tio':['b4a896','b7af9d','7e827c','988d7e']}

class Nursery:
    def __init__(self,g,p):
        self.g,self.p=g,p
        self.area=a=p.area
        self.k=k=a.zone
        self.watch=optics.corridor(a)
        self.reserved=0
        self.rng=np.random.default_rng(dict(seq=169,kin=167,tio=293)[k])
        self.road=cKDTree(a.points[::6])
        pad=np.asarray(g.pads or [(20000.,20000.,0.)])
        self.pads=cKDTree(pad[:,:2])
        self.radii=pad[:,2]
        self.frames=[]
        code=next(key for key in AREA if AREA[key]==k)
        for rec in read('profiles/sightlines.json')[code]:
            base=xy(k,rec['utm'])
            q=xy(k,rec['aim'])-base
            self.frames.append((base,unit(q),min(167.,np.linalg.norm(q))))
        if k=='seq':
            path=a.by['giants']
            self.frames.append((path.pos(ARCH-59.)[::2],unit(path.pos(ARCH)[::2]-path.pos(ARCH-59.)[::2]),86.))
            self.log=cKDTree(p.log[0])
        self.stream,widths,_=p.riparian
        self.riverWidths=widths
        self.stems=None

    def open(self,q,margin=0.):
        d,i=self.pads.query(q,k=min(len(self.radii),4))
        gap=np.min(d-self.radii[i],axis=-1) if len(self.radii)>1 else d-self.radii[i]
        if self.k=='seq':
            dist,j=self.log.query(q,distance_upper_bound=10.)
            gap=np.minimum(gap,dist-self.p.log[1][j.clip(0,len(self.p.log[1])-1)]-.36)
        return gap>margin

    def lens(self,q):
        clear=np.ones(len(q),bool)
        for origin,v,reach in self.frames:
            d=q-origin
            i=np.flatnonzero(np.max(abs(d),axis=1)<reach+18)
            if not len(i):continue
            dx=d[i]@v
            across=abs(d[i]@np.array([-v[1],v[0]]))
            clear[i]&=~((dx>-5.)&(dx<reach+6.)&(across<3.74+dx*.143))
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
        valid=np.ones(len(q),bool)
        d,i=self.stream.query(q,distance_upper_bound=29.,workers=3)
        valid[d<29]=d[d<29]>self.riverWidths[i[d<29]]+.86
        for level,_,l,t,mask in self.p.basin.lakes:
            local=q-[l,t]
            use=(local[:,0]>0)&(local[:,0]<mask.shape[1]*2)&(local[:,1]>0)&(local[:,1]<mask.shape[0]*2)
            if use.any():valid[use]&=pix(mask,local[use,0]*.5,local[use,1]*.5)<-1.04
        return valid

    def trees(self,q,y,height,rad,elder,edge):
        n=len(y)
        if not n:return
        g=self.g;rng=self.rng
        t=self.colors(FOREST,n)
        typ=np.where(rng.uniform(size=n)>.361,'fir','hemlock').astype('<U10')
        wet=self.k!='seq'
        if wet:
            d,_=self.stream.query(q,distance_upper_bound=31.)
            typ[(d<28.)&(rng.random(n)<.35)&(height<21)]=('cypress' if self.k=='tio' else 'sycamore')
        if elder.any():
            typ=typ.astype('<U10')
            typ[elder]=np.where(rng.random(elder.sum())>.49,'red','gold')
        for name,h,model,cap in [('red',60.,1.72,1.63),('gold',60.,1.72,1.59),
                ('fir',28.,.39,2.24),('hemlock',28.,.412,2.19),
                ('cypress',10.8,.58,1.46),('sycamore',13.5,.56,1.69)]:
            j=typ==name
            if not j.any():continue
            giant=name in ('red','gold')
            w=np.minimum(np.clip(rad[j]/model,.52,cap),(edge[j]-.73)/(model*(1.72 if giant else 1.56)))
            hgt=height[j]/h
            loc=np.c_[q[j,0],y[j]-.23,q[j,1]]
            shade=t[j]
            if name=='sycamore':shade=shade*[1.29,1.32,.93]
            good=optics.visible(self.watch,q[j],y[j],height[j],w,giant)
            # The crown of Moro Rock is exposed. A tall fir rooted on
            # the southern slab used to poke across the summit rail.
            if self.k=='seq':
                summit=q[j]-[-187.,1895.]
                bare=(np.sum(summit**2,axis=1)<66.**2)&(y[j]>-16.3)
                good&=~bare
            self.reserved+=int((~good).sum())
            poses=place(loc,np.c_[w,hgt,w],rng.uniform(-pi,pi,len(w)),shade,rng.random(len(w)))
            g.group('tree-'+name,poses[good])
            radius=w*model
            g.solid(loc[good],radius[good],height[j][good]*.765,base=-1.6)

    def anchors(self):
        if self.k!='seq':return
        q=grove.candidates()
        right=q[:,:2]
        base,slope,leaf,light,wood=self.sample(right)
        gap=self.area.gap(right)
        use=(gap>q[:,2]*1.35+1.09)&(q[:,3]>9.)&self.open(right,2.)&self.dry(right,base)&(slope<1.4)
        # These are inferred stems directly under a high crown, so avoid
        # removing all of them in a composition window. Leave a sightline
        # to the Sherman bole and to each of the road portals.
        for start,vec,length in self.frames:
            if length>118:continue
            delta=right-start
            along=delta@vec
            inside=(np.abs(delta@np.array([-vec[1],vec[0]]))<q[:,2]+1.64)
            use&=~(inside&(along>-.65)&(along<length))
        points=right[use]
        radius=q[use,2]
        height=np.clip(q[use,3],12.,77.)
        elder=(radius>1.11)&(height>34.)
        self.trees(points,base[use],height,radius,elder,gap[use])
        self.stems=cKDTree(points)
        self.spacing=3.91+radius*1.43
        print('Giant Forest',len(points),'fitted stems used,',elder.sum(),'broad crowns')

    def forest(self):
        k=self.k;rng=self.rng
        for q,near in self.plan(416.,6.57 if k=='tio' else 6.2):
            y,slope,leaf,b,wood=self.sample(q)
            n=len(q)
            heightAbove=y+self.area.origin[2]
            chance=(.014+.876*smooth(.058,.78,wood))*smooth(1.04,.37,slope)
            chance*=smooth(3320.,2830.,heightAbove)*.956*(1.-.903*smooth(145.,426.,near))
            steep=smooth(.38,1.14,slope)
            quality=(.72+.392*wood)*(1.-.54*steep)
            typical={'tio':16.,'seq':36.2,'kin':25.6}[k]
            height=typical*quality*rng.uniform(.49,1.32,n)
            if self.stems is not None:
                measured=mask(k,utm(k,q))-heightAbove
                # Cover in the active scan can constrain the infill even
                # where the returns do not resolve individual stems.
                ix=np.isfinite(measured)
                chance[ix]*=smooth(4.5,19.,measured[ix])*.631
                height[ix]=.67*np.minimum(height[ix]*1.45,measured[ix])+.33*height[ix]
                dist,index=self.stems.query(q)
                chance[dist<self.spacing[index]]=0.
            height=np.clip(height,5.,52.)
            radius=.367*(height/28.)**.836*rng.uniform(.647,1.376,n)
            elder=(k=='seq')&(height>40.)&(wood>.47)&(rng.random(n)<.089)
            radius[elder]=rng.uniform(1.28,2.14,elder.sum())
            height[elder]+=rng.uniform(5.,17.,elder.sum())
            use=rng.random(n)<chance
            ids=np.flatnonzero(use)
            if not len(ids):continue
            subset=q[ids]
            gap=self.area.gap(subset)
            good=(gap>1.48+radius[ids])&self.open(subset,1.33)&self.lens(subset)&self.dry(subset,y[ids])
            i=ids[good]
            self.trees(q[i],y[i],height[i],radius[i],elder[i],gap[good])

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
            margin=pix(water.maps[:,:,2],(q[:,0]-water.x)/16-.5,(q[:,1]-water.z)/16-.5)
            shoal=smooth(.35,.55,margin)
            # Small cobbles collect at the foot. On the actual cliff,
            # key the long edge of interlocking slabs into the contour.
            rock=valid&(cliff>.157)&(gap>1.67)&(roll<(.052+.137*cliff)*smooth(103.,41.,near))
            spine=.53*np.sin(q[:,0]*.093+q[:,1]*.145)+.42*np.cos(q[:,0]*.217-q[:,1]*.335)
            rock&=self.lens(q)&(spine>-.285)
            if k=='kin':
                blocks_avoid=np.linalg.norm(q-[1526.,1017.],axis=1)<28.
                valid&=~blocks_avoid
                rock&=np.linalg.norm(q-[1524.,1031.],axis=1)>39.
            if k=='seq':
                rock&=np.linalg.norm(q-[-184.,1882.],axis=1)>22.
            blocks=valid&~rock&(slope<.539)&(roll<(.016+shoal*.142)*smooth(73.,22.,near))
            blocks&=(gap>1.02)&self.lens(q)
            ids=np.flatnonzero(rock)
            if len(ids):
                nr=len(ids)
                u=q[ids];x,z=u.T;steep=cliff[ids]
                dx=self.p.field(x+2,z)-self.p.field(x-2,z)
                dz=self.p.field(x,z+2)-self.p.field(x,z-2)
                a=np.arctan2(dx,-dz)+rng.uniform(-.259,.259,nr)
                surf=1.-leaf[ids]
                w=np.minimum(gap[ids]*1.1,rng.uniform(3.02,12.78,nr)*(1+.596*steep+.174*surf))
                h=w*(.291+.351*steep)*rng.uniform(.77,1.215,nr)
                size=np.c_[w,h,w*rng.uniform(.337,.526,nr)]
                pts=np.c_[x,y[ids]-.36*h,z]
                colors=self.colors(CLIFF,nr)
                colors=colors*.51+np.array([.585,.565,.522])*.49
                colors*=np.clip(.79+.45*b[ids,None],.86,1.14)
                phase=rng.random(nr)
                for name,idx in [('bedrock-a',phase<.565),('bedrock-b',phase>=.565)]:
                    if idx.any():g.group(name,place(pts[idx],size[idx],a[idx],colors[idx],phase[idx]))
                j=(w>1.431)&(gap[ids]>.766*w+.323)
                if j.any():g.solid(pts[j],w[j]*.387,h[j]*.574,base=-.51)
            chance=.22 if k=='tio' else .31
            brush=valid&~rock&~blocks&(rng.random(len(q))<chance*leaf*smooth(69.,14.,near)*smooth(1.,.26,slope))
            brush&=(gap>2.24)&self.lens(q)
            for group,sel in [('brush',brush),('ledge',blocks)]:
                ids=np.flatnonzero(sel)
                if not len(ids):continue
                n=len(ids);u=q[ids]
                if group=='brush':
                    h=rng.uniform(.36,1.16 if k=='tio' else 1.69,n)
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
            if k!='tio':
                fern=use&(leaf>.23)&(rng.random(len(y))<(.281 if self.k=="seq" else .118))&(gap>2.1)&(slope<.53)
                flowers=use&~fern&(patch>1.66)&(b>.402)
            else:
                fern=np.zeros(len(q),bool)
                flowers=use&(patch>.62)&(leaf>.472)&(slope<.45)
            for grp,sel,colors in [('fern',fern,BRUSH),('flowers',flowers,BLOOM),('grass',use&~fern&~flowers,DRY)]:
                ids=np.flatnonzero(sel)
                if not len(ids):continue
                n=len(ids)
                h=rng.uniform(.356,1.164,n)
                if grp=='fern':h*=.81
                loc=np.c_[q[ids,0],y[ids]-.073,q[ids,1]]
                tint=self.colors(colors,n)
                if grp=='fern':tint=.61+.44*tint
                g.group(grp,place(loc,np.c_[np.sqrt(h),h,np.sqrt(h)],rng.uniform(-pi,pi,n),tint,rng.random(n)))

    def meadows(self):
        # Warm straw, short sedges and tiny flower patches beyond the normal
        # verge. Vary swath direction and mass, keeping the paths clear.
        rng=np.random.default_rng(8663)
        sites={
            'seq':[(-486,-659,123.,99.),(1380.,281.,104.,69.)],
            'kin':[(3705.,-26.,144.,76.),(2103.,362.,78.,61.)],
            'tio':[(-3943.,1188.,317.,119.),(-4937.,1188.,178.,104.),
                   (-3823.,701.,76.,51.),(5460.,-573.,106.,94.)]
        }
        for x0,z0,a,b in sites[self.k]:
            n=int(a*b*.66)
            q=rng.uniform(-1,1,(n,2))*[a,b]+[x0,z0]
            x,z=q.T
            y,slope,leaf,_,wood=self.sample(q)
            wave=.53*np.cos(z*.389+.51*np.sin(x*.445)+x*.119)+.422*np.sin(x*.155-z*.08)
            gap=self.area.gap(q)
            base=(self.dry(q,y)&self.open(q,.19)&(gap>.48)&(wood<.41)&(leaf>.169)&(slope<.27))
            use=base&(rng.random(n)<.671+.58*wave)
            for grp,sel,colors in [('grass',use&(wave<.876),DRY),('flowers',use&(wave>=.876),BLOOM)]:
                i=np.flatnonzero(sel)
                if not len(i):continue
                size=rng.uniform(.314,.762,len(i))+.133*wave[i]
                tint=self.colors(colors,len(i))
                loc=np.c_[x[i],y[i]-.057,z[i]]
                self.g.group(grp,place(loc,np.c_[size+.36,size,size+.22],rng.uniform(-pi,pi,len(i)),
                                      tint,rng.random(len(i))))

    def riparian(self):
        # Work from the banks of the actual bends. Place short sedges at
        # the wet edge, groups of rounded stones in shallow, rocky stretches
        # and dry seed heads on the higher bank. Avoid the paths and decks.
        if self.k=='seq':return
        rng=np.random.default_rng(6739)
        for name in (['kings','roaring'] if self.k=='kin' else ['tuolumne','dana']):
            r=self.p.basin.reaches[name]
            r=r[self.road.query(r[:,:2],distance_upper_bound=116.)[0]<116.]
            if not len(r):continue
            if name=='roaring':r=r[np.abs(r[:,1]-1032.)>38.]
            ds=np.minimum(4.,np.linalg.norm(np.diff(r[:,:2],axis=0),axis=1)).mean()
            for sign in [-1,1]:
                u=rng.random(int(len(r)*ds*4.21))*(len(r)-1)
                i=u.astype(int)
                q=r[i]
                tangent=q[:,4:6]
                offset=(u-i-.5)*ds
                d=q[:,3]*rng.uniform(.73,1.08,len(q))+rng.exponential(1.33,len(q))
                pos=q[:,:2]+offset[:,None]*tangent+sign*d[:,None]*tangent[:,::-1]*[-1.,1.]
                x,z=pos.T
                h=self.p.field(x,z)
                rel=h-q[:,2]
                swath=np.sin(x*.148+z*.21)+.79*np.cos(z*.471-.115*x)+.71*np.cos(x*.066)
                base=(self.area.gap(pos)>1.46)&self.open(pos,.36)&(rel<1.61)&(rel>-.47)
                for grp,mask in [('rock',base&(rel<.31)&(swath<-.82)),
                                 ('grass',base&(rel>-.056)&(swath>-.73)),
                                 ('flowers',base&(rel>.071)&(swath>.732))]:
                    i=np.flatnonzero(mask)
                    i=i[rng.random(len(i))<{'rock':.43,'grass':.86,'flowers':.116}[grp]]
                    if not len(i):continue
                    if grp=='rock':
                        # Low exposed cobbles, never tall enough to block a rider.
                        scale=rng.uniform(.27,1.54,len(i))
                        size=np.c_[scale,.62*scale,.84*scale]
                        y=h[i]-.158*scale
                        shade=rgb('928572')*rng.uniform(.71,1.21,(len(i),1))
                    else:
                        scale=rng.uniform(.25,.72,len(i))
                        size=np.c_[scale+.32,scale,scale+.38]
                        y=h[i]-.05
                        shade=self.colors(BLOOM if grp=='flowers' else DRY,len(i))
                        if grp=='grass':shade*=[.64,.912,.647]
                    self.g.group(grp,place(np.c_[x[i],y,z[i]],size,rng.uniform(-pi,pi,len(i)),shade,rng.random(len(i))))

    def skyline(self):
        # A less dense band follows the *regional* canopy beyond the last
        # planting. Keep water and ridgelines visible from the upper road.
        p=self.p;g=self.g;rng=self.rng
        j,i=np.nonzero(p.basin.maps[:,:,3]>.24)
        take=rng.random(len(i))<(.53 if self.k=='seq' else .437)*p.basin.maps[j,i,3]
        i,j=i[take],j[take]
        q=np.c_[i*16+p.x,j*16+p.z]+rng.uniform(0,16,(len(i),2))
        d=self.road.query(q,distance_upper_bound=2634.,workers=4)[0]
        y=p.field(*q.T)
        ids=np.flatnonzero((d>348.)&(d<2634.)&self.dry(q,y))
        if not len(ids):return
        n=len(ids)
        h=rng.uniform(15.,38.,n) if self.k=='seq' else rng.uniform(11.,24.,n)*(.72+.28*smooth(3175.,2680.,y[ids]+p.area.origin[2]))
        width=h*rng.uniform(.51,.849,n)
        g.group('bank',place(np.c_[q[ids,0],y[ids]-h*.019,q[ids,1]],np.c_[width,h,width],
                rng.uniform(-pi,pi,n),self.colors(FOREST,n),rng.random(n)))



SHAPES={'tree-fir':(4.5,4.5,21),'tree-hemlock':(4.9,4.9,22),
        'tree-red':(6.8,6.8,24),'tree-gold':(7.,7.,24),'general-sherman':(9.,9.,26),
        'tree-cypress':(4.4,4.4,18),'tree-sycamore':(4.9,4.5,21),
        'brush':(1.46,1.49,13),'bedrock-a':(.73,.62,15),'bedrock-b':(.73,.62,15),
        'ledge':(.81,.71,15),'rock':(.94,.91,11),'fern':(.84,.84,10)}
def install(g,p):
    evergreen.install(g)
    if p.area.zone=='seq':
        grove.stands(g)
        grove.general(g,p)
    field=Nursery(g,p)
    field.anchors()
    field.forest()
    print('Watch corridor',field.reserved,'trees excluded')
    field.banks()
    field.verges()
    field.meadows()
    field.skyline()
    field.riparian()
    footprints(p,g,SHAPES)
    print('stands',[(key,sum(map(len,rows))) for (key,mode,end),rows in g.groups.items() if key in
                    ('brush','bedrock-a','bedrock-b','ledge','fern','grass','flowers','bank') or key.startswith('tree-')],flush=True)

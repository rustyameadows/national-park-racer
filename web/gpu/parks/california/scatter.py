"""One deterministic planting for all cameras, modes and players."""
from math import pi
import numpy as np
from scipy.spatial import cKDTree

from country import AREA,xy,utm,unit,smooth
from geometry import place,rgb
from sightlines import mask,targets,VIEWS
import flora

FOREST={'red':['366855','456948','4d7050','447566','4e825d'],
        'men':['425f3a','405c3a','3e653d','396957','627137'],
        'sur':['537043','526746','4a5f3f','44663d','696b3c'],
        'leo':['709049','8b933e','597939','838031','798448']}
BRUSH={'red':['43824e','5a934b','3b6447','418e4b'],
       'men':['66713b','5a693f','7e9442','787441','5e7038'],
       'sur':['666e37','677d4c','696535','778034','848343'],
       'leo':['779253','5d7432','76863f','847237','71693b']}
BLOOM={'red':['f1ddb5','f2c041','e4d699'],
       'men':['eec152','f7bc25','ce5282','b25696','f0d99e'],
       'sur':['f5b82c','f3a419','d77324','b595ed','efe4ba'],
       'leo':['e99621','edb531','e1bf30','b897eb','f6d291']}
DRY={'red':['7c993e','5b8945','6c9647','4f863a'],
     'men':['8c9a4a','ab9f4f','b09a54','ceaa54'],
     'sur':['b6984f','ceae58','b9a959','c7b872'],
     'leo':['c8a051','dfa453','b2954b','ccb85f']}
CLIFF={'red':['6f6658','706047','67685e'],
       'men':['705946','857260','9a7c62','574739'],
       'sur':['6e625d','a37e5d','776555','a4957b'],
       'leo':['665445','8a644b','926f54','635041']}


class Nursery:
    def __init__(self,g,p):
        self.g,self.p=g,p
        self.area=a=p.area
        self.k=k=a.zone
        self.rng=np.random.default_rng(dict(red=24702,men=57319,sur=1048,leo=9286)[k])
        self.road=cKDTree(a.points[::6])
        pad=np.asarray(g.pads)
        self.pads=cKDTree(pad[:,:2])
        self.radii=pad[:,2]
        self.frames=[]
        land=targets()
        code=next(key for key in AREA if AREA[key]==k)
        for _,path,s,name,_ in VIEWS[code]:
            base=a.by[path].pos(s)[[0,2]]
            q=xy(k,np.asarray(land[name][:2]))-base
            self.frames.append((base,unit(q),min(213.,np.linalg.norm(q))))
        self.background=[(cKDTree(r.p),r.half) for r in a.backdrop]

    def open(self,q,margin=0.):
        d,i=self.pads.query(q,k=min(len(self.radii),4))
        gap=np.min(d-self.radii[i],axis=-1) if len(self.radii)>1 else d-self.radii[i]
        for tree,half in self.background:
            gap=np.minimum(gap,tree.query(q,distance_upper_bound=half+15.)[0]-half)
        if self.p.mouth:
            gap=np.minimum(gap,-self.p.mouth.gap(*q.T)-2.03)
        if self.p.riparian:
            tree,radius=self.p.riparian
            d,j=tree.query(q,distance_upper_bound=24)
            near=np.flatnonzero(d<24)
            gap[near]=np.minimum(gap[near],d[near]-radius[j[near]]-1.06)
        return gap>margin

    def lens(self,q):
        clear=np.ones(len(q),bool)
        for origin,v,reach in self.frames:
            d=q-origin
            i=np.flatnonzero(np.max(abs(d),axis=1)<reach+18)
            if not len(i):continue
            dx=d[i]@v
            across=abs(d[i]@np.array([-v[1],v[0]]))
            clear[i]&=~((dx>-5.)&(dx<reach+6.)&(across<3.11+dx*.12))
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

    def forest(self):
        k=self.k;g=self.g;rng=self.rng
        tall=k=='red'
        for q,near in self.plan(454. if tall else 368.,6.75 if tall else 6.1):
            h,slope,leaf,b,wood=self.sample(q)
            measured=mask(k,utm(k,q))
            grounded=np.isfinite(measured)
            if tall:
                chance=np.clip(.16+wood*.92,.0,.85)*smooth(.16,.49,leaf)
                guess=19.+wood*31+rng.uniform(-9,14,len(q))
                # Redwoods dominate the high grove; low measured patches
                # are shrubs and breaks regardless of aerial greenness.
                chance=np.where(grounded,np.minimum(.92,.33+wood*.77)*smooth(5.,19.,measured),chance)
                tree=np.where(grounded,measured*rng.uniform(.92,1.05,len(q)),guess)
                tree=np.clip(tree,5.2,103.)
            else:
                scale={'men':.65,'sur':.32,'leo':.53}[k]
                chance=scale*smooth(.16,.78,wood)*smooth(.69,.35,b)
                guess=5.1+wood*5.32+rng.uniform(-2.1,3.6,len(q))
                chance=np.where(grounded,smooth(3.6,12.,measured)*(.34+wood*.6),chance)
                tree=np.where(grounded,np.clip(measured,3.,37.),guess)
            chance*=smooth(1.08,.43,slope)*smooth(1.53,6.21,h)
            if tall:
                # Isolated boles lie in the open road cuts. Let sunlight
                # reach the trails at the edges of the old-growth stands.
                chance*=.69+.17*smooth(3.,18.,near)
            chance*=1.-.89*smooth(70.,394.,near)
            gap=self.area.gap(q)
            density=rng.random(len(q))
            ids=np.flatnonzero((density<chance)&(gap>1.39)&self.open(q,1.62)&self.lens(q))
            if not ids.size:continue
            u=q[ids];t=tree[ids];length=len(t)
            if k=='red':
                # Broader, older trees in the studied grove and scattered
                # giants below. Never infer a tree's age from a survey.
                grove=(u[:,0]>-1040)&(u[:,0]<165)&(u[:,1]<-688)
                old=(rng.random(length)<np.where(grove,.76,.24))&(t>33.)
                species=np.where(old,'grove',np.where(t>23.,'coast','sycamore'))
            elif k=='leo':species=np.where(t>8.6,'sycamore','oak')
            else:species=np.where(t>7.3,'cypress','oak')
            colors=self.colors(FOREST,length)
            for kind,model,radius in [('grove',58.,2.49),('coast',58.,1.41),
                                      ('cypress',10.8,.59),('sycamore',13.5,.55),('oak',7.64,.52)]:
                pick=species==kind
                if not pick.any():continue
                iii=ids[pick]
                Y=t[pick]/model
                fat=np.clip((Y**.66)*rng.uniform(.75,1.18,len(iii)),.52,1.69)
                root=1.94 if kind in ('coast','grove') else 1.43
                fat=np.minimum(fat,(gap[iii]-.68)/(radius*root))
                pts=np.c_[u[pick,0],h[iii]-.087,u[pick,1]]
                pose=place(pts,np.c_[fat,Y,fat],rng.uniform(-1.1,.67,len(Y)) if kind=='cypress'
                        else rng.uniform(-pi,pi,len(Y)),colors[pick],rng.random(len(Y)))
                g.group('tree-'+kind,pose)
                g.solid(pts,radius*fat,t[pick]*.78,base=-.95)

    def garden(self):
        k=self.k;g=self.g;rng=self.rng
        for q,near in self.plan(95.,2.62):
            y,slope,leaf,b,wood=self.sample(q)
            gap=self.area.gap(q)
            roll=rng.random(len(q))
            clear=self.open(q,.27)
            # Folded stone on the exposed cliff and scree at sea level.
            facing=smooth(.36,.99,slope)
            bank=smooth(6.,1.43,y)
            # Broad seams of exposed stone. Give the faces a common strike
            # and leave the green parts of the flank uninterrupted.
            u,v=q.T
            rake=u*.079+v*.053
            seam=np.cos(rake+.81*np.sin(v*.16)+y*.157)+.67*np.sin(u*.282-v*.191)
            fold=smooth(.32,1.3,seam)
            chance=(.013+.154*facing*fold+.19*bank)*(.63-.42*leaf)
            scale=(rng.power(.76,len(q))*2.1+.42)*(1+.62*facing+.22*bank)
            ids=np.flatnonzero((roll<chance)&clear&(gap>scale*1.43+.56)&(y>-.9)&(slope>.075)&(slope<1.11)&self.lens(q))
            if len(ids):
                big=scale[ids]
                n=len(ids)
                loc=np.c_[q[ids,0],y[ids]-big*.293,q[ids,1]]
                turn=.51+.38*np.cos(v[ids]*.047)+rng.uniform(-.23,.28,n)
                g.group('ledge',place(loc,big[:,None]*rng.uniform([1.16,.7,.76],[2.19,1.25,1.21],(n,3)),
                        turn,self.colors(CLIFF,n),rng.random(n)))
                sel=big>1.2
                if sel.any():g.solid(loc[sel],big[sel]*.473,big[sel]*.42,base=-.55)
            # Bush and scrub use measured low cover. A canopy top from
            # a building, a camper or a bridge must never grow a tree.
            patch=smooth(-1.,1.,np.sin(.246*u+.124*v)+np.cos(.21*v-.039*u))
            spread=(.086+leaf*.59+wood*.14)*smooth(1.1,.31,slope)*(.23+patch*1.23)
            spread*=1-.65*smooth(28.,87.,near)
            hit=(roll>.985-spread)&(roll>=chance)&(gap>2.31)&(y>1.68)&clear&self.lens(q)
            ids=np.flatnonzero(hit)
            if len(ids):
                n=len(ids)
                size=rng.uniform(.52,1.24,n)
                loc=np.c_[q[ids,0],y[ids]-.14,q[ids,1]]
                g.group('brush',place(loc,np.c_[size,size*rng.uniform(.77,1.32,n),size],
                          rng.uniform(-pi,pi,n),self.colors(BRUSH,n),rng.random(n)))

    def verges(self):
        g=self.g;k=self.k;rng=self.rng
        for q,near in self.plan(17.,1.046):
            y,slope,leaf,b,wood=self.sample(q)
            gap=self.area.gap(q)
            use=self.open(q,-.14)&(y>1.47)&(slope<.89)&(gap>.78)
            use&=rng.random(len(q))<(.32+.378*leaf)*smooth(14.8,5.3,gap)
            patch=np.sin(q[:,0]*.479+np.sin(q[:,1]*.38))+np.cos(q[:,1]*.356+q[:,0]*.127)
            if k=='red':
                fern=use&(leaf>.23)&(rng.random(len(y))<.47)&(gap>1.89)
                flowers=use&~fern&(patch>1.66)&(b>.402)
            else:
                fern=np.zeros(len(q),bool)
                flowers=use&(patch>.62)&(y>3.4)&(slope<.56)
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

    def shoreline(self):
        # Give the redwood gravel bar and the lagoon margins local scale
        # even where they are well beyond the regular road planting.
        g=self.g;k=self.k;p=self.p
        rng=np.random.default_rng(1271431)
        areas={
           'red':[(-1740,-511,-1032,260,2.9),(-2853,-929,-2600,-590,2.8)],
           'men':[(-1210,-768,-723,390,3.9)],
           'sur':[(190,1150,985,1890,3.14),(-883,-3870,-197,-2150,4.22),
                  (-484,3945,413,4736,4.58)],
           'leo':[(-1753,2055,-759,2285,3.46),(-739,2065,-179,2374,2.8)]}
        for x,z,X,Z,pitch in areas[k]:
            a,b=np.meshgrid(np.arange(x,X,pitch),np.arange(z,Z,pitch))
            q=np.c_[a.ravel(),b.ravel()]+rng.random((a.size,2))*pitch
            y,slope,leaf,light,wood=self.sample(q)
            gap=self.area.gap(q)
            near=self.road.query(q)[0]
            clear=self.open(q,.97)&(gap>3.64)&(slope<1.39)&self.lens(q)
            wet=p.mouth.gap(*q.T) if p.mouth else np.full(len(y),-10000.)
            # Edge trees along the low creek. The crown is based on the
            # local cover and laser height, while gravel bars stay open.
            roll=rng.random(len(q))
            border=np.minimum.reduce((q[:,0]-x,X-q[:,0],q[:,1]-z,Z-q[:,1]))
            fade=smooth(0.,min(155.,(X-x)*.29,(Z-z)*.29),border)
            if k=='red':
                use=clear&(roll<fade*.2)&(y>8.6)&(y<14.3)&(leaf>.43)&(wood<.91)&(slope<.46)
                ix=np.flatnonzero(use)
                if ix.size:
                    h=rng.uniform(2.15,6.87,len(ix))
                    g.group('tree-sycamore',place(np.c_[q[ix,0],y[ix],q[ix,1]],
                            np.c_[h*.097,h/13.14,h*.097],rng.uniform(0.,6.28,len(ix)),
                            self.colors(FOREST,len(ix)),rng.random(len(ix))))
            # Low masses persist below the treeline. Avoid a sudden limit
            # near overlooks where the coast is viewed almost side-on.
            patch=np.sin(.099*q[:,0]+.069*q[:,1])*.22+.79+.175*np.cos(.131*q[:,1]-.075*q[:,0])
            scale=smooth(30.,104.,near)*fade*patch
            hit=(roll<scale*(.024+.74*leaf)*smooth(2.4,6.,y))&clear&(leaf>.196)
            if k=='sur':
                hit|=(wet< -2.4)&(wet> -79)&(leaf>.27)&(roll<.49*fade*patch)&clear
            ix=np.flatnonzero(hit)
            if ix.size:
                h=rng.uniform(.82,3.48,len(ix))*(.43+.57*fade[ix])
                w=h*rng.uniform(1.2,2.17,len(ix))
                tint=self.colors(BRUSH,len(ix))*np.array([.702,.752,.808])
                g.group('bank',place(np.c_[q[ix,0],y[ix]+h*.017,q[ix,1]],
                        np.c_[w,h*.684,w*.777],rng.uniform(-pi,pi,len(ix)),tint,rng.random(len(ix))))
            # Partially submerged rock shelves near the water. Skip open
            # sand. Smaller pale shingle in Redwood Creek.
            lo=(y>-.66)&(y<2.31)&(slope>.31)
            if k=='red':lo=(y>8.9)&(y<13.2)&(leaf<.22)&(roll<.35)
            ix=np.flatnonzero(lo&clear&(roll<fade))
            if ix.size:
                h=rng.uniform(.18,.765,len(ix)) if k=='red' else rng.uniform(.69,2.87,len(ix))
                g.group('ledge',place(np.c_[q[ix,0],y[ix]-.061*h,q[ix,1]],
                            np.c_[h*1.74,h*.663,h],rng.uniform(-.24,.48,len(ix)),
                            self.colors(CLIFF,len(ix)),rng.random(len(ix))))

    def skyline(self):
        # A less dense band follows the *regional* canopy beyond the last
        # planting. Keep water and ridgelines visible from the upper road.
        p=self.p;g=self.g;rng=self.rng
        j,i=np.nonzero(p.basin.maps[:,:,3]>.24)
        take=rng.random(len(i))<(.173 if self.k=='red' else .081)*p.basin.maps[j,i,3]
        i,j=i[take],j[take]
        q=np.c_[i*16+p.x,j*16+p.z]+rng.uniform(0,16,(len(i),2))
        d=self.road.query(q,distance_upper_bound=2634.,workers=4)[0]
        y=p.field(*q.T)
        ids=np.flatnonzero((d>222.)&(d<2634.)&(y>6))
        if not len(ids):return
        n=len(ids);red=self.k=='red'
        h=rng.uniform(29.,51.,n) if red else rng.uniform(4.,13.,n)
        width=h*rng.uniform(.49,.85,n) if red else h*rng.uniform(.68,1.42,n)
        g.group('bank',place(np.c_[q[ids,0],y[ids]+h*.23,q[ids,1]],np.c_[width,h,width],
                rng.uniform(-pi,pi,n),self.colors(FOREST,n),rng.random(n)))


def install(g,p):
    flora.install(g,p.area.zone)
    field=Nursery(g,p)
    field.forest()
    field.garden()
    field.verges()
    field.skyline()
    field.shoreline()
    print('stands',[(key,sum(map(len,rows))) for (key,mode,end),rows in g.groups.items() if key in
                    ('brush','ledge','fern','grass','flowers','bank') or key.startswith('tree-')],flush=True)

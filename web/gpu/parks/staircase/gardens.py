"""Ponderosa on the plateau, pinion and juniper on the flats, fall colour by water."""
from math import pi
import sys
import numpy as np
from scipy.ndimage import maximum_filter,gaussian_filter
from scipy.spatial import cKDTree
from country import ROOT,PLAY,AREA,FIELD,read,xy,utm,unit,smooth
from geometry import grid,join,place,transform,column,rgb
from forest import UP,twig,roundel,spray
from footprints import footprints
from laser import FOLDER,CHIPS

# The plateau continues from northern Arizona. Keep the needle sprays
# and individual levels of detail in one shared plant library.
sys.path.append(str(ROOT/'web/gpu/parks/grand_canyon'))
import botany

def cotton(i):
    """Broad Fremont cottonwood. Keep the pale fork under the yellow fans."""
    rng=np.random.default_rng(251)
    buds=np.random.default_rng(731)
    parts=[twig(-UP*2.,[.5,4.7,.24],.71,.67,'84603e',[9,6,4][i])]
    for j in range(15):
        f=j/15
        a=2.4*j+.13
        r=3.85*(1-f*f)*rng.uniform(.64,1.25)
        high=6.24+7.21*f+rng.uniform(-.33,.45)
        end=np.array([np.cos(a)*r,high,r*np.sin(a)])
        elbow=end*[.69,.74,.69]
        start=np.array([.4,3.26+f*1.43,.16])
        if i<2 or j%2==0:
            parts.append(twig(start,elbow,.328,.53,'957659',5))
            parts.append(twig(elbow,end,.173,.36,'baa07d',5))
        c=(.71+.36*f)*rng.uniform(.82,1.14)*np.array([1.,.981,.841])
        wide=rng.uniform(3.98,5.86)*(1-.28*f)
        if i==2 and j%2:continue
        w=wide*(1.28 if i==2 else 1.)
        parts.append(transform(roundel(w,w*1.13,[7,6,4][i],181+j,1 if i else 2),place(end,angle=a,tint=c)))
        if i==0:
            q=end+unit(buds.normal(size=(35,3)))*[.481,.512,.48]*wide
            parts.append(spray(q,buds.uniform(.52,1.19,len(q)),buds,0,c*1.13))
    return join(parts)

class Forest:
    def __init__(self,g,p):
        self.g,self.p=g,p
        self.zone=k=p.area.zone
        self.area=p.area
        self.rng=np.random.default_rng(173183 if k=='bry' else 4212813)
        self.road=cKDTree(self.area.points[::5])
        pad=np.asarray(g.pads)
        self.pads=cKDTree(pad[:,:2]);self.radii=pad[:,2]
        self.apertures=[]
        for code,views in read('profiles/sightlines.json').items():
            if AREA[code]!=self.zone:continue
            for v in views:
                eye=xy(k,v['utm'][:2]);aim=xy(k,v['aim'])
                delta=aim-eye
                reach=min(319.,float(np.linalg.norm(delta))+2.)
                width=7.1 if v['name'] in ('Across the river','At the falls','Above the creek') else 5.31
                self.apertures.append((eye,unit(delta),width,.122 if reach<181. else .067,reach))
        if k=='bry':
            self.apertures.extend([(np.array([-4.,-91.]),unit(np.array([103.,111.])),10.,.153,146.),
                               (np.array([95.,-98.]),np.array([1.,0.]),13.4,.084,109.)])
        self.cloud={}
        for chip in CHIPS:
            if (k=='bry')!=chip.startswith('bry'):continue
            f=FOLDER/(chip+'.npz')
            _,e,n=chip.split('-')
            with np.load(f) as d:
                terrain,span,split=(d[k].astype('f') for k in ['rock','span','split'])
                canopy=np.where((span<255)&(split>=2)&((terrain==255)|(span>terrain+4)),span*.2,0.)
                canopy=maximum_filter(canopy,3)
                self.cloud[int(e),int(n)]=canopy

    def canopy(self,q):
        """Threshold on multiple returns, after excluding classified rock."""
        ht=np.full(len(q),np.nan)
        x,y=utm(self.zone,q).T
        for (e,n),image in self.cloud.items():
            inside=np.flatnonzero((x>=e*1000)&(x<e*1000+1000)&(y>=n*1000)&(y<n*1000+1000))
            if not len(inside):continue
            col=((x[inside]-e*1000)*.5).astype(int)
            row=499-((y[inside]-n*1000)*.5).astype(int)
            ht[inside]=image[row,col]
        return ht

    @staticmethod
    def pasture(q):
        return np.sum(((q-[-17401.,-2863.])/[1130.,814.])**2,axis=1)<1.

    def sample(self,q):
        p=self.p
        x,z=q.T
        h=p.field(x,z)
        dx=p.field(x+1.37,z)-p.field(x-1.37,z)
        dz=p.field(x,z+1.37)-p.field(x,z-1.37)
        slope=np.hypot(dx,dz)/2.74
        veg,bright,wood,stain=p.basin.detail(x,z)
        gap=np.minimum(self.area.gap(q),self.exclude(q))
        stream=np.full(len(q),np.inf)
        if p.riparian:
            tree,radius=p.riparian
            d,i=tree.query(q,distance_upper_bound=54.)
            stream=d-radius[np.minimum(i,len(radius)-1)]
            gap=np.minimum(gap,stream)
        return h,slope,veg,bright,wood,stain,gap,stream

    def exclude(self,q):
        # A tree belongs to one and only one site. Positions are global,
        # so going back over the same ground never changes the pattern.
        d,i=self.pads.query(q,k=3)
        return np.min(d-self.radii[i],axis=-1)

    def openings(self,q):
        unblocked=np.zeros(len(q),bool)
        for eye,v,base,tan,reach in self.apertures:
            a=q-eye
            hit=np.flatnonzero((abs(a[:,0])<reach*2.1)&(abs(a[:,1])<reach*2.1))
            if not len(hit):continue
            b=a[hit]
            along=b@v
            cross=np.abs(b@np.array([-v[1],v[0]]))
            unblocked[hit]|=(along>-6)&(along<reach)&(cross<base+np.maximum(0,along)*tan)
        return unblocked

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

    def stand(self):
        rng=self.rng
        g=self.g
        bry=self.zone=='bry'
        counts=np.zeros(4,int)
        for q,d in self.plan(285 if bry else 234,5.73 if bry else 5.26):
            q=q[(d>3.)&(rng.random(len(q))<1.-.85*smooth(85,240,d))]
            if not len(q):continue
            h,slope,veg,light,wood,stain,gap,stream=self.sample(q)
            creek=smooth(31.,3.,stream)
            measured=self.canopy(q)
            known=np.isfinite(measured)
            height=np.where(known,measured,0.)
            chance=smooth(.87,.32,slope)*(.026+.44*veg**1.33+.267*wood if bry else .012+.52*veg**1.34+.137*wood+.29*creek)
            chance=np.where(known,.071*chance+.636*smooth(1.77,9.,height)*smooth(.99,.43,slope),chance)
            if not bry:
                # Isolated pinyon and low juniper follow pockets of soil
                # on broken rock. Autumn shrubs are barely green in NAIP.
                shadow=smooth(.87,.38,light)*smooth(.91,.29,slope)
                chance+=shadow*(.114+.17*stain)*np.where(known,.73,1.)
                chance+=.011*smooth(.71,.40,slope)
                # Patchy pinyon cover on the roll down to Calf Creek. A
                # continuous stand would hide the abrupt drop on both sides.
                x,z=q.T
                dry=smooth(-14760,-15800,x)*smooth(-18330,-17120,x)*smooth(910,3510,z)*smooth(9064,7010,z)
                pocket=.5+.29*np.sin(.073*x+.043*z)+.21*np.cos(.079*z-.017*x)
                chance+=dry*(.014+.178*pocket**2)*smooth(.74,.27,slope)*smooth(.97,.61,light)
                # Irrigated land at the junction is mostly open, with
                # shade concentrated on the darker patches in the flight.
                farm=self.pasture(q)
                chance[farm]*=.032+.83*smooth(.24,.673,wood[farm])
            else:chance*=smooth(.875,.254,slope)
            token=np.full(len(q),2)
            if bry:
                pine=rng.random(len(q))<np.where(known,smooth(4.21,12.,height),.73)
                token[pine]=rng.integers(0,2,pine.sum())
            else:
                riparian=(creek>.16)&(rng.random(len(q))<.34+.69*creek)
                token[riparian | farm]=3
            radius=np.take([2.92,2.71,1.73,2.91],token)
            use=(rng.random(len(q))<chance)&(gap>radius)&~self.openings(q)
            if not bry:
                # The top of the ridge, exposed scree and inclined beds
                # carry low scrub. Restrict tall crowns to the washes.
                use&=(q[:,0]<14570)|(slope<.496)
            for index,model in enumerate(['tree-pine','tree-young','tree-cedar','tree-cotton']):
                ix=np.flatnonzero(use&(token==index))
                if not len(ix):continue
                n=len(ix)
                at=np.c_[q[ix,0],h[ix]-.134,q[ix,1]]
                s=rng.uniform(.61,1.241,n)*(.81+.31*veg[ix])
                if index==2 and not bry:
                    s*=1.-.21*dry[ix]
                s=np.where(known[ix]&(height[ix]>0),np.clip(height[ix]/[17.1,17.2,4.71,13.8][index],.54,1.44),s)
                size=s[:,None]*rng.uniform([.84,.82,.81],[1.18,1.09,1.23],(n,3))
                radius=[3.59,3.46,2.32,5.96][index]
                size[:,[0,2]]=np.minimum(size[:,[0,2]],np.maximum(.34,(gap[ix,None]-.81)/radius))
                col=rgb(['5f6743','54583c','7c7546','efae34'][index])
                if index==3:
                    autumn=smooth(-.72,.45,np.cos(at[:,0]*.059+at[:,2]*.029)+rng.normal(0,.34,n))
                    col=rgb('8ba24b')+autumn[:,None]*(col-rgb('8ba24b'))
                tint=col*rng.uniform(.81,1.17,(n,1))*rng.uniform([.9,.93,.9],[1.16,1.07,1.17],(n,3))
                g.group(model,place(at,size,rng.uniform(0,2*pi,n),tint,rng.random(n)))
                g.solid(at,(.31 if index!=3 else .409)*size[:,0],size[:,1]*(3.17 if index==2 else 9.87))
                counts[index]+=n
        print('ponderosa, pine, juniper, cottonwood',counts.tolist(),flush=True)

    def scrub(self):
        rng=self.rng;g=self.g
        counts=np.zeros(3,int)
        for q,d in self.plan(54,3.16):
            take=(d>1.3)&(rng.random(len(q))<.89-.65*smooth(13,51,d))
            q=q[take]
            if not len(q):continue
            h,slope,veg,light,wood,stain,gap,stream=self.sample(q)
            t=rng.random(len(q))
            flat=(slope<1.28)&(gap>.67)
            if self.zone=='ctr':
                flat&=~self.pasture(q)|(t>.947)
            rock=flat&(t<.121+.19*stain+.169*smooth(.44,1.18,slope))
            ix=np.flatnonzero(rock)
            if len(ix):
                n=len(ix)
                s=rng.uniform(.17,1.68,n)*(.71+.32*stain[ix]+.7*slope[ix])
                s=np.minimum(s,(gap[ix]-.15)*1.04)
                y=h[ix]-.048-.31*s*smooth(.27,1.18,slope[ix])
                pts=np.c_[q[ix,0],y,q[ix,1]]
                c=rgb('d3b282')+stain[ix,None]*(rgb('ba6040')-rgb('d3b282'))
                g.group('talus',place(pts,s[:,None]*rng.uniform([.84,.5,.64],[1.33,1.24,1.22],(n,3)),
                    rng.uniform(0,pi,n),c*rng.uniform(.61,1.19,(n,1))),end=311)
                large=s>1.48
                if large.any():g.solid(pts[large],s[large]*.41,s[large]*.3)
                counts[0]+=n
            soil=flat&~rock&(slope<.84)
            # Buff grasses mixed with blackbrush on the pale shoulders,
            # sage and shadscale at the foot of the tilted beds.
            a=q[:,0]
            pale=smooth(-12623.,-15330.,a) if self.zone=='ctr' else 0.
            desert=smooth(13500.,17800.,a)
            shrub=soil&(gap>1.4)&(rng.random(len(q))<.161+.267*veg+.201*pale+.15*desert)&~self.openings(q)
            ix=np.flatnonzero(shrub)
            if len(ix):
                n=len(ix)
                s=rng.uniform(.31,1.04,(n,1))
                pts=np.c_[q[ix,0],h[ix]-.097,q[ix,1]]
                c=np.where(veg[ix,None]<.03,rgb('a58652'),rgb('8c9059'))
                cool=.46+.424*np.cos(pts[:,0]*.217-pts[:,2]*.071)
                c+=(rgb('677453')[None,:]-c)*cool[:,None]
                g.group('sage',place(pts,s*[1,.84,1],rng.uniform(0,2*pi,n),c*rng.uniform(.71,1.24,(n,1))))
                counts[1]+=n
            root=soil&~shrub&(gap>1.06)&(rng.random(len(q))<.087+.196*veg+.263*smooth(17.,0.,gap))
            ix=np.repeat(np.flatnonzero(root),2)
            if len(ix):
                n=len(ix)
                crowns=q[ix]+rng.uniform(-.43,.43,(n,2))
                y=self.p.field(*crowns.T)
                at=np.c_[crowns[:,0],y-.021,crowns[:,1]]
                s=rng.uniform(.57,1.49,(n,1))
                c=np.where(stream[ix,None]<16,np.array([.64,.896,.49]),np.array([1.,1.,.845]))
                g.group('grass',place(at,s*[1,.976,1],rng.uniform(0,2*pi,n),c*rng.uniform(.73,1.11,(n,1))))
                counts[2]+=n
        print('talus, sage, grama',counts.tolist(),flush=True)

def seeps(g,p):
    """Wet sandstone, sedges and green growth in the splash zone.

    Sample the graded bank. On the outer curves of the two pools, bed
    joints trap collections of water-worn blocks. Reeds root in the gaps.
    """
    from water import DROPS
    rng=np.random.default_rng(519207)
    for name,f in DROPS.items():
        mouth=xy('ctr',f['lip'][:2])
        pool=xy('ctr',f['pool'][:2])
        base=f['pool'][2]-p.area.origin[2]
        d=unit(pool-mouth)
        side=d[::-1]*[-1,1]
        w,l=f['radius']
        a=np.linspace(-2.14,2.14,76)
        u=pool+np.cos(a[:,None])*l*d+np.sin(a[:,None])*w*side
        runs=np.repeat(u[rng.random(len(u))<.42],39,axis=0)
        q=runs+rng.normal(0,1.82,runs.shape)
        delta=q-pool
        x,z=q.T
        h=p.field(x,z)
        slope=np.hypot(p.field(x+.71,z)-p.field(x-.71,z),p.field(x,z+.71)-p.field(x,z-.71))/1.42
        dist=np.hypot(delta@side/w,delta@d/l)
        apron=p.area.gap(q)
        use=(slope<1.06)&(dist>.79)&(h>base-1.12)&(h<base+3.1)&(apron>.668)
        large=use&(rng.random(len(q))<.154)
        ix=np.flatnonzero(large)
        n=len(ix)
        s=np.minimum(np.exp(rng.uniform(-1.22,.591,n)),apron[ix]-.41)
        damp=smooth(base+.65,base-.36,h[ix])[:,None]
        color=rgb('bc8d64')+damp*(rgb('664731')-rgb('bc8d64'))
        size=s[:,None]*rng.uniform([1.12,.77,.78],[2.04,1.61,1.36],(n,3))
        at=np.c_[x[ix],h[ix]-.119*s,z[ix]]
        g.group('talus',place(at,size,rng.uniform(0.,pi,n),color*rng.uniform(.63,1.26,(n,1))),end=266)
        boulders=(s>1.08)&(apron[ix]>2.)
        if boulders.any():g.solid(at[boulders],s[boulders]*.43,.32*s[boulders])
        good=use&~large&(h>base-.32)&(dist>.935)&(apron>.98)
        i=np.flatnonzero(good)
        s=rng.uniform(.74,1.971,(len(i),1))
        at=np.c_[x[i],h[i]-.114,z[i]]
        color=rng.uniform([.267,.456,.229],[.597,.837,.745],(len(i),3))
        g.group('grass',place(at,s*[.82,1.15,.82],rng.uniform(0.,pi,len(i)),color))
        i=i[::6]
        s=rng.uniform(.246,.882,(len(i),1))
        at=np.c_[x[i],h[i]-.077,z[i]]
        color=rgb('7a943f')*rng.uniform(.526,1.242,(len(i),1))
        g.group('sage',place(at,s*[1.,.875,1.],rng.uniform(0.,pi,len(i)),color))
        print(name,len(ix),'bank stones,',good.sum(),'sedges',flush=True)

def fringes(g,p):
    """Windrows at the edge of the meadow. Small, decorative growth only.

    Keep the open prairie between the fence and the road. Sample the
    surveyed field for every stem so the fronts roll over small ridges.
    """
    rng=np.random.default_rng(176493)
    def patch(q,marsh=False):
        x,z=q.T
        h=p.field(x,z)
        d=p.area.gap(q)
        valid=(d>1.14)
        if marsh:
            import boulder
            gap=boulder.pool(x,z)
            valid&=(gap>-.76)&(gap<5.3)&(h>boulder.level-.39)&(h<boulder.level+1.47)
            valid&=(x<-17252)|(x>-17218)|(z<-3118)
        close=np.flatnonzero(valid)
        subset=close[rng.random(len(close))<(.155 if marsh else .066)]
        for model,ids in [('grass',close),('sage',subset)]:
            n=len(ids)
            at=np.c_[x[ids],h[ids]-.056,z[ids]]
            if model=='grass':
                top=2.13 if marsh else .968
                tint=np.array([.441,1.029,.711]) if marsh else np.array([.955,.911,.74])
                size=rng.uniform(.56,top,(n,1))*[.748,1.15,.84]
            else:
                tint=rgb('769136' if marsh else '8c8a47')
                size=rng.uniform(.291,.931 if marsh else .53,(n,1))*[1.,1.21,1.]
            g.group(model,place(at,size,rng.uniform(-pi,pi,n),tint*rng.uniform(.691,1.132,(n,1))),end=274)
    if p.area.zone=='ctr':
        import boulder
        b=boulder.bank
        pocket=.49+.39*np.cos(.15*b[:,0]+.511*b[:,1])
        roots=b[rng.random(len(b))<pocket]
        seeds=np.repeat(roots,26,axis=0)
        patch(seeds+rng.normal(0,1.731,seeds.shape),True)
        for a,c in [((-17345,-2907),(-17015,-2900)),((-17428,-2907),(-17762,-2898)),
                    ((-17373,-3120),(-17382,-2976)),((-17406,-2954),(-17615,-2951))]:
            q=np.linspace(a,c,64)
            seeds=np.repeat(q[rng.random(len(q))<.53],19,axis=0)
            patch(seeds+rng.normal(0,2.033,seeds.shape))
    else:
        for k,stations in (('court',np.arange(0,151,2.52)),('rim',np.arange(3569,3717,3.731))):
            r=p.area.by[k]
            for sign in (-1,1):
                starts=stations[rng.random(len(stations))<.47]
                q=r.pos(starts,sign*(r.half+rng.uniform(1.6,3.81,len(starts))))[:,[0,2]]
                seeds=np.repeat(q,13,axis=0)
                q=seeds+rng.normal(0,.856,seeds.shape)
                x,z=q.T
                if k=='court':
                    q=q[(x<-184)|(z<-611)]
                patch(q)

def install(g,p):
    botany.install(g)
    g.models['tree-cotton']=[(cotton(i),a,b) for i,(a,b) in enumerate([(0,60),(60,215),(215,1092)])]
    g.spacing.update({'grass':54,'sage':65,'tree-cedar':70,'tree-cotton':70,'talus':79})
    nursery=Forest(g,p)
    nursery.stand()
    nursery.scrub()
    fringes(g,p)
    if p.area.zone=='ctr':seeps(g,p)
    footprints(p,g,{'tree-pine':(4.36,4.36,15),'tree-young':(4.1,4.1,15),
                    'tree-cedar':(2.39,2.39,16),'tree-cotton':(5.51,5.51,16),
                    'sage':(1.66,1.66,10),'talus':(.97,.89,14),'talus-bed':(1.25,1.24,18)})

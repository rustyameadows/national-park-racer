"""Juniper on Cedar Mesa. Blackbrush, shadscale and grama below the rim."""
from math import pi
import sys
import numpy as np
from scipy.ndimage import maximum_filter,gaussian_filter
from scipy.spatial import cKDTree
from country import ROOT,AREA,read,xy,utm,unit,smooth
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
        self.rng=np.random.default_rng(517245)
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
                width=7.4 if v['path'] in ('upper','sipapu','owachomo','kachina') else 5.46
                self.apertures.append((eye,unit(delta),width,.122 if reach<181. else .067,reach))
        self.cloud={}
        for chip in CHIPS:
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
        counts=np.zeros(4,int)
        for q,d in self.plan(234,5.68):
            q=q[(d>3.)&(rng.random(len(q))<1.-.85*smooth(85,240,d))]
            if not len(q):continue
            h,slope,veg,light,wood,stain,gap,stream=self.sample(q)
            creek=smooth(31.,3.,stream)
            measured=self.canopy(q)
            known=np.isfinite(measured)
            height=np.where(known,measured,0.)
            x,z=q.T
            mesa=smooth(255.,471.,h)
            # The valley floor stays open. Reserve the broader crowns
            # for seeps and washes, with low islands of juniper at elevation.
            ledge=smooth(.76,.24,slope)
            lightshade=smooth(.81,.34,light)
            pockets=.51+.263*np.sin(.062*x+.036*z)+.215*np.cos(.076*z-.018*x)
            wet=(creek>.14)|((h<346.)&(z<-33220.)&(veg>.39))
            chance=ledge*(.002+.42*veg**1.36+.14*wood+.21*creek+
                          mesa*(.019+.083*pockets+.23*lightshade))
            chance=np.where(known,.238*chance+.644*smooth(1.22,4.8,height)*ledge, chance)
            chance*=np.where(wet,1.,.076+.924*mesa)
            token=np.full(len(q),2)
            token[wet&(rng.random(len(q))<.62)]=3
            pine=(token==2)&(height>6.9)&(mesa>.8)&(veg>.26)&(slope<.51)
            token[pine]=1
            radius=np.take([2.92,2.71,1.73,2.91],token)
            use=(rng.random(len(q))<chance)&(gap>radius)&~self.openings(q)
            for index,model in enumerate(['tree-pine','tree-young','tree-cedar','tree-cotton']):
                ix=np.flatnonzero(use&(token==index))
                if not len(ix):continue
                n=len(ix)
                at=np.c_[q[ix,0],h[ix]-.134,q[ix,1]]
                s=rng.uniform(.56,1.173,n)*(.81+.31*veg[ix])
                if index==2:s*=.762+.256*mesa[ix]
                s=np.where(known[ix]&(height[ix]>0),np.clip(height[ix]/[17.1,17.2,4.71,13.8][index],.54,1.44),s)
                size=s[:,None]*rng.uniform([.84,.82,.81],[1.18,1.09,1.23],(n,3))
                radius=[3.59,3.46,2.32,5.96][index]
                size[:,[0,2]]=np.minimum(size[:,[0,2]],np.maximum(.34,(gap[ix,None]-.81)/radius))
                col=rgb(['5f6743','54583c','6d7345','bfaf47'][index])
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
        for q,d in self.plan(51,3.23):
            take=(d>1.3)&(rng.random(len(q))<.89-.65*smooth(13,51,d))
            q=q[take]
            if not len(q):continue
            h,slope,veg,light,wood,stain,gap,stream=self.sample(q)
            t=rng.random(len(q))
            flat=(slope<1.28)&(gap>.67)
            rock=flat&(t<.091+.15*stain+.169*smooth(.44,1.18,slope))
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
            pale=smooth(272.,454.,h)
            desert=smooth(238.,65.,h)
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

    def washes(self):
        """Vegetation extends into the creek bends, beyond the road strip.

        The clumps come from the near infrared flight, then from the
        return heights where they resolve. Leave the exposed top of the
        bridges, the foot paths and the near end of every sightline clear.
        """
        rng=np.random.default_rng(66103)
        p,g=self.p,self.g
        old=np.vstack([np.vstack(group)[:,[3,11]] for (name,_,_),group in g.groups.items()
                       if name.startswith('tree-')])
        neighbours=cKDTree(old)
        trees=0
        for a,b,low in [(-6757,-37674,291.),(-8472,-35898,245.),(-6954,-33932,326.)]:
            cells=np.arange(-164,164)*3.48
            x,z=np.meshgrid(a+cells,b+cells)
            q=np.c_[x.ravel(),z.ravel()]+rng.uniform(-1.46,1.46,(x.size,2))
            h,slope,life,light,wood,stain,gap,stream=self.sample(q)
            # The arch envelope suppresses regular tree scatter. A shorter
            # footprint here allows the creek vegetation back either side.
            dx,dz=(q-[a,b]).T
            along,cross=(dz,dx) if a==-6757 else (dx,dz)
            reserved=(np.abs(along)<56.)&(np.abs(cross)<(31. if a==-8472 else 17.))
            inside=(dx**2+dz**2)<63.**2
            gap=np.where(inside,self.area.gap(q),gap)
            roots=neighbours.query(q,distance_upper_bound=6.)[0]
            echo=self.canopy(q)
            measured=np.isfinite(echo)
            tree=np.where(measured,echo,0.)
            creek=smooth(low+11.,low-11.,h)
            patch=.59+.19*np.cos(.087*dx+.047*dz)+.23*np.sin(.063*dz-.053*dx)
            wet=.24+.48*life+.21*wood
            arid=.017+.071*patch+.24*wood+.437*life
            cover=(wet*creek+arid*(1.-creek))*smooth(.781,.258,slope)
            supported=smooth(1.,4.,tree)
            cover*=np.where(measured,.38+.843*supported,1.)
            cover*=smooth(573.,429.,np.hypot(dx,dz))
            # Allow low scrub below a distant sightline. The foreground
            # still needs an unobstructed view from the registered camera.
            reserve=self.openings(q)&(self.area.gap(q)<69.)
            valid=(roots>3.16)&(gap>2.74)&~reserved&~reserve
            pick=valid&(rng.random(len(q))<cover)
            deciduous=(creek>.36)&(life>.144)&(slope<.483)&(rng.random(len(q))<.458)
            for summer,key in [(True,'tree-cotton'),(False,'tree-cedar')]:
                j=pick&(deciduous==summer)
                if not j.any():continue
                count=int(j.sum())
                s=rng.uniform(.57,1.14,count)
                s=np.where(measured[j]&(tree[j]>0),np.clip(tree[j]/(13.7 if summer else 4.62),.48,1.22),s)
                if summer:s*=rng.uniform(.66,.94,count)
                size=s[:,None]*rng.uniform([.87,.75,.81],[1.35,1.01,1.27],(count,3))
                size[:,[0,2]]=np.minimum(size[:,[0,2]],np.maximum(.34,(gap[j,None]-.81)/(5.96 if summer else 2.32)))
                tint=rgb('909144' if summer else '656541')*rng.uniform(.56,1.14,(count,1))
                tint*=rng.uniform([.88,.9,.87],[1.24,1.02,1.09],(count,3))
                at=np.c_[q[j,0],h[j]-.149,q[j,1]]
                g.group(key,place(at,size,rng.uniform(0.,2*pi,count),tint,rng.random(count)))
                g.solid(at,(.38 if summer else .28)*size[:,0],size[:,1]*(8.7 if summer else 3.19))
                trees+=count
        print(trees,'canyon trees',flush=True)

    def riverside(self):
        # Follow the actual water edge on inside bars. Only the low,
        # flat spots can hold larger trees. Scatter by patch, not by row.
        rng=self.rng;g=self.g;p=self.p
        flow=p.basin.rivers
        bank=unit(np.gradient(flow[:,:2],axis=0))[:,::-1]*[-1.,1.]
        n=0
        for side in (-1,1):
            stop=np.arange(len(flow))
            offset=flow[:,3]+rng.uniform(3.17,16.8,len(flow))
            q=flow[:,:2]+bank*(offset*side)[:,None]
            h,slope,veg,light,wood,stain,gap,stream=self.sample(q)
            rel=h-flow[:,2]
            pocket=np.sin(.067*stop+side)+.58*np.cos(.146*stop)
            here=(gap>1.8)&(stream>1.48)&(rel>-.026)&(rel<4.67)&(slope<.47)&(pocket>.16)
            for model,flag in [('tree-cotton',True),('sage',False)]:
                large=(veg>.27)&(stream>3.45)&(rel<3.91)
                pick=here&(large==flag)
                count=int(pick.sum())
                if not count:continue
                at=np.c_[q[pick,0],h[pick]-.12,q[pick,1]]
                size=rng.uniform(.42,.88,(count,1)) if flag else rng.uniform(.82,1.41,(count,1))
                shade=rgb('a49d39' if flag else '687742')*rng.uniform(.58,1.12,(count,1))
                g.group(model,place(at,size,rng.uniform(0,2*pi,count),shade,rng.random(count)))
                if flag:g.solid(at,size[:,0]*.32,size[:,0]*9.2)
                n+=count
        print(n,'riverside plants',flush=True)

def cap_stones(g):
    """Close the small top ring on each rendered size of the loose stones."""
    models=[]
    for (v,faces),lo,hi in g.models['talus']:
        # The column repeats the first point at the end of the ring.
        # A centre fan preserves its silhouette and the existing bounds.
        ring=np.flatnonzero(v[:,11]==1)
        if len(ring)<4 or not np.allclose(v[ring[0],:3],v[ring[-1],:3]):
            raise ValueError('Expected a wrapped talus crown')
        centre=v[ring[0]].copy()
        centre[:6]=[0.,v[ring,1].max(),0.,0.,1.,0.]
        centre[10]=.5
        fan=np.column_stack((np.full(len(ring)-1,len(v)),ring[1:],ring[:-1]))
        models.append(((np.vstack([v,centre]),np.r_[faces,fan.ravel().astype(faces.dtype)]),lo,hi))
    g.models['talus']=models

def install(g,p):
    botany.install(g)
    cap_stones(g)
    g.models['tree-cotton']=[(cotton(i),a,b) for i,(a,b) in enumerate([(0,60),(60,215),(215,1092)])]
    g.spacing.update({'grass':54,'sage':65,'tree-cedar':70,'tree-cotton':70,'talus':79})
    nursery=Forest(g,p)
    nursery.stand()
    nursery.scrub()
    nursery.washes()
    nursery.riverside()
    footprints(p,g,{'tree-pine':(4.36,4.36,15),'tree-young':(4.1,4.1,15),
                    'tree-cedar':(2.39,2.39,16),'tree-cotton':(5.51,5.51,16),
                    'sage':(1.66,1.66,10),'talus':(.97,.89,14),'talus-bed':(1.25,1.24,18)})

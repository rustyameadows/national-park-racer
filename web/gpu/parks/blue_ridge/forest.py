"""Autumn forest, understory and exposed rock.

The canopy placement is art direction. It is sampled from the *same* graded
terrain and road clearings as the kart. The seed belongs to the area, not the
camera, so the canopy and the silhouettes in a two-player race agree.
"""
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates

from geometry import grid, place, rgb, column, lump, sticks, transform, join
from survey import unit, smooth

PI=np.pi
UP=np.array([0.,1.,0.])


def twig(a,b,w,tip,shade='784629',sides=7):
    mesh=column([(-.5,.5),(-.27,.42),(.5,.5*tip)],sides,1,shade)
    return transform(mesh,sticks(a,b,w,w,'ffffff'))


def roundel(width,height,n,seed,detail):
    """Ruffled edges and pale crown, on a dark understory."""
    profile=[(-.52,.02),(-.41,.34),(-.24,.465),(.02,.5),(.26,.45),(.42,.31),(.53,.06)]
    if detail==1:profile=profile[::2]
    v,ix=column(profile,n,0,phase=.28,ruffle=.23,seed=seed)
    v[:,6:9]*=np.clip(.825+v[:,1:2]*.49,.54,1.02)*np.array([1.,.973,.924])
    return transform((v,ix),place([0,0,0],[width,height,width]))


def spray(xyz,scales,random,kind=12,color=None):
    """Five folded points per bud, each with its own seam and inclination."""
    m=len(xyz)
    mid=np.repeat(np.asarray(xyz),5,axis=0)
    theta=(np.repeat(random.uniform(0,2*PI,m),5)+np.tile(np.arange(5)*1.2566,m)
           +random.uniform(-.31,.31,len(mid)))
    turns=np.c_[np.cos(theta),np.zeros(len(mid)),np.sin(theta)]
    side=np.cross(turns,UP)
    scale=np.repeat(np.broadcast_to(scales,(m,)),5)[:,None]*random.uniform(.6,1.22,(len(mid),1))
    lift=random.uniform(-.72,.94,(len(mid),1))
    a=mid+UP*scale*.085
    b=mid+(turns+UP*lift)*scale
    c=(a+b)*.5+scale*UP*.19
    turn=side*scale*.31
    p=np.stack([a,c+turn,b,c-turn,c+UP*scale*.13],axis=1)
    v=np.zeros((len(mid),5,13),dtype='f')
    v[:,:,:3]=p
    normals=unit(UP-lift*turns)
    v[:,:,3:6]=normals[:,None,:]
    t=np.array([.63,.87,1,.74,.945])
    v[:,:,6:9]=random.uniform(.78,1.12,(len(mid),1,1))*t[None,:,None]
    if color is not None:v[:,:,6:9]*=rgb(color)
    v[:,:,9]=1.
    v[:,:,10:12]=np.array([[.5,0],[1,.5],[.5,1],[0,.5],[.5,.5]])
    v[:,:,12]=kind
    idx=[0,1,4,4,1,2,2,3,4,4,3,0]
    return v.reshape(-1,13), (np.arange(len(mid))[:,None]*5+idx).ravel().astype('<u4')


def hardwood(seed,aspect=1.):
    rng=np.random.default_rng(seed)
    lean=rng.normal(0,.42,3)*[1,0,1]
    nodes=rng.integers(8,12)
    # Model dimensions are metres. Preserve the same scaffold across
    # near and middle meshes, so the crown doesn't jump during a turn.
    trunk=[-.95*UP,UP*2.35+lean*.28,UP*5.38+lean,UP*8.28+lean*.68,UP*11.4+lean]
    branches=[]
    clusters=[]
    for i in range(nodes):
        t=i*2.40+seed
        along=np.array([np.sin(t),0,np.cos(t)])
        level=i/nodes
        radius=(2.62-.72*level)*aspect
        end=lean+UP*(6.7+5.1*level)+along*radius
        start=trunk[1 if i<4 else 2]+UP*rng.uniform(-.38,.83)
        mid=start+(end-start)*[.69,.43,.55]+.25*along
        branches.extend([twig(start,mid,.27,.56),twig(mid,end,.158,.35)])
        clusters.append((end,rng.uniform(3.65,5.73)*aspect,rng.uniform(3.95,5.44)))
    clusters.append((trunk[-1]+UP*1.05,5.33*aspect,5.36))
    spine=[twig(a,b,w,.74,sides=8) for a,b,w in zip(trunk,trunk[1:],[.83,.57,.43,.28])]
    near=spine+branches
    mid=spine[:2]+branches[::2]
    far=[twig(-UP*.85,UP*8,.57,.59,sides=4)]
    for j,(p,w,h) in enumerate(clusters):
        key=seed*991+j
        shade=1.-.21*(1.-j/nodes)
        tone=np.array([1,1,1])*shade
        near.append(transform(roundel(w,h,10,key,2),place(p,tint=tone)))
        mid.append(transform(roundel(w,h,6,key,1),place(p,tint=tone)))
        a=rng.uniform(0,2*PI,17)
        y=rng.uniform(-.78,.96,17)
        axis=np.c_[np.cos(a)*np.sqrt(1-y*y),y,np.sin(a)*np.sqrt(1-y*y)]
        buds=p+axis*np.array([w,h,w])*.461
        near.append(spray(buds,rng.uniform(.35,.78,len(buds)),rng,color=tone))
        for n in range(4):
            near.append(transform(lump(6,0,key+n,.26),
                place(buds[n],[1.72,1.54,1.87],a[n],tone*rng.uniform(.75,1.11))))
    for j in range(3):
        d=clusters[j*3][0]
        center=d*[.56,.71,.56]+[0,2.4,0]
        far.append(transform(lump(5,0,seed+j,.22),
                             place(center,[7.74*aspect,8.28,7.67*aspect],tint=[.77,.78,.79])))
    far.append(transform(lump(5,0,seed+4,.21),place(trunk[-1],[6*aspect,7,6*aspect],tint=[.93,.915,.91])))
    return [(join(near),0,78),(join(mid),78,202),(join(far),202,752)]

def hemlock():
    rng=np.random.default_rng(341)
    trunk=twig(-UP,UP*15,.71,.09,sides=9)
    near,mid,far=[trunk],[trunk],[trunk]
    for i in range(12):
        h=3.75+.95*i
        width=7.08-i*.525
        center=UP*h
        size=[width,3.46,width]
        profile=[(-.18,.01),(-.44,.44),(-.31,.48),(.17,.24),(.65,.008)]
        for target,k in ((near,11),(mid,6)):
            clump=column(profile,k,0,phase=.17,ruffle=.255,seed=1313+i)
            v=clump[0]
            v[:,6:9]*=np.clip(.8+v[:,1:2]*.69,.43,1.1)
            target.append(transform(clump,place(center,size,i*2.4)))
        if i%3==0:
            far.append(transform(column([(-.33,.05),(-.5,.51),(.8,.012)],6,0,phase=.21,ruffle=.18,seed=i),
                                 place(center+UP,[width,5.75,width],i*.85,[.82,.85,.86])))
        t=np.arange(13)*2*PI/13+i*2.4
        tips=center+np.c_[np.sin(t),np.zeros_like(t),np.cos(t)]*width*.405-UP
        near.append(spray(tips,.27+.045*width,rng,color='c1c4b5'))
    return [(join(near),0,78),(join(mid),78,202),(join(far),202,752)]


def understory():
    rng=np.random.default_rng(73)
    parts=[]
    for i in range(5):
        a=i*2.398
        p=np.array([.6*np.cos(a),rng.uniform(.32,.89),.59*np.sin(a)])
        parts.append(transform(lump(6,0,i,.29),place(p,[1.27,1.12,1.4],a)))
        at=p+rng.uniform(-.51,.51,(8,3))
        parts.append(spray(at,.28,rng))
    small=transform(lump(6,0,10,.28),place([0,.51,0],[2.55,1.96,2.55]))
    return [(join(parts),0,53),(small,53,209)]


def tussock():
    rng=np.random.default_rng(93)
    parts=[]
    for i in range(32):
        a=i*2.398
        side=np.array([np.cos(a),0,np.sin(a)])
        spread=np.cross(UP,side)
        mid=side*rng.uniform(.01,.32)
        height=rng.uniform(.145,.58)
        width=rng.uniform(.015,.036)
        tip=mid+side*rng.uniform(.043,.267)+height*UP
        u=(mid+tip)*.5-.05*side+.043*UP
        blade=np.stack([[mid-spread*width-UP*.094,mid+spread*width-UP*.094],
                        [u-spread*width,u+spread*width],[tip,tip+spread*.003]])
        parts.append(grid(blade,np.array([[[.39,.47,.42]],[[.92,.98,.92]],[[1,1,.89]]]),19))
    return join(parts)


def silhouette(fir,aspect,seed):
    # At 500–2400 m hold the position of each tree. All tiers share the
    # original transform, height, tint and silhouette for both camera views.
    profile=[(1.,.6),(3.,3.55),(16.68,.09)] if fir else [(2.,1.49),(8.,5.26),(11.7,4.3),(15.,.124)]
    v,ix=column(profile,5,0,phase=.29,ruffle=.116,seed=seed)
    v[:,[0,2]]*=aspect
    v[:,6:9]*=np.clip(.48+v[:,1:2]*.035,.54,.98)
    return v,ix


def install(g):
    g.models.update(treeOak=hardwood(36),treeMaple=hardwood(61,.82),treeFir=hemlock(),
                    rhodo=understory(),tuft=[(tussock(),0,92)])
    for name,width,seed in [('treeOak',1.,36),('treeMaple',.82,61),('treeFir',1.,341)]:
        model=g.models[name]
        last,lo,_=model[-1]
        model[-1]=(last,lo,558.)
        model.append((silhouette(name=='treeFir',width,seed),558.,2470.))


RUSSET=['db531f','c54717','cd6226','bb3723','df7b20','e38b20','e69c23',
        'feb338','dd8c28','b7871f','bb8f28','978125','748029','636f2d','8a972e']
EVERGREEN=['325542','214939','31634b','224538','395834','4b6637']
PALE=['7a8b32','637c22','ad8326','af8e33','a8a044','728735','495e27','8c9c43']


def tint(palette,keys,light):
    colors=np.asarray([rgb(c) for c in palette])
    indices=np.clip((keys*len(colors)).astype(int),0,len(colors)-1)
    return colors[indices]*np.asarray(light)[...,None]


class Nursery:
    def __init__(self,g,plate):
        self.g=g
        self.p=plate
        self.area=plate.area
        self.name=plate.area.name
        self.rng=np.random.default_rng(147+sum(map(ord,self.name)))
        self.random=self.rng.uniform
        self.lanes=cKDTree(plate.paths)
        self.width=np.concatenate([r.width for r in self.area.roads])
        self.center=np.concatenate([r.y for r in self.area.roads])
        self.bank=np.concatenate([r.bank for r in self.area.roads])
        self.right=np.concatenate([r.right for r in self.area.roads])
        self.structure=np.concatenate([r.structure for r in self.area.roads])
        self.havens=np.array([[p['x'],p['z']] for p in self.area.pins])
        self.pads=g.pads

    def reserve(self,pts,pad=0.):
        x,z=pts.T
        clear=np.ones(len(pts),bool)
        for a,b,r in self.pads:
            clear &= ((x-a)**2+(z-b)**2>(r+pad)**2)
        return clear

    def woods(self,pts):
        p=self.p
        x,z=pts.T
        return map_coordinates(p.cover,[(z-p.z)/p.pitch,(x-p.x)/p.pitch],
                    order=1,mode='nearest').astype('f')/255

    def samples(self,delta,depth):
        # Enumerate only grid squares touched by a buffer around the roads.
        # A jittered point per cell avoids both clumps and planting in ranks.
        span=delta*12
        step=np.floor(self.p.paths[::5]/span).astype(int)
        n=1+int(depth//span)
        ij=np.mgrid[-n:n+1,-n:n+1].reshape(2,-1).T
        patches=np.unique(step[:,0]+65536*step[:,1])
        patches=np.unique((patches[:,None]+ij[:,0]+65536*ij[:,1]).ravel())
        q=np.mgrid[:12,:12].reshape(2,-1).T
        x=(patches+32768)%65536-32768
        bases=np.c_[x,(patches-x)//65536]*12
        px=(bases[:,None]+q[None]).reshape(-1,2)
        pts=(px+self.random(.035,.965,px.shape))*delta
        dist,indices=self.lanes.query(pts,distance_upper_bound=depth)
        active=dist<depth
        d,i=dist[active],indices[active]
        pts=pts[active]
        return pts,d-self.width[i],i


    def trees(self):
        pts,gap,i=self.samples(6.32,296)
        x,z=pts.T
        cover=self.woods(pts)
        keep=(gap>2.48)&self.reserve(pts,2.)
        grove=np.sin(x*.019+z*.024)+np.sin(x*.041-z*.006)+np.cos(.053*z)
        density=.953+.074*grove
        # Clear the immediate sightline across an overlook, retaining trunks
        # on the uphill side and the valley canopy far below the wall.
        for look in self.area.pins:
            name=look['name']
            if name in ('Tunnel Overlook','Buck Hollow','Hazel Mountain','Pinnacles','Thorofare',
                        'First overlook','Third marker','Sharp Top','Across the dam','Lodge plaza','Sharp Top summit'):
                u=x-look['x'];v=z-look['z']
                width=85 if name=='Sharp Top summit' else 72 if self.name=='ridge' else 34
                keep&=(u*u+v*v>width**2)|(self.p.field(x,z)>look['elevation']-self.area.origin[2]+5.)
        if self.name=='linn':
            deck=self.structure[i]==1
            clearance=self.center[i]-self.p.field(x,z)
            # Retain the sight line between turns and the underside of
            # the concrete. Keep the downslope wooded below the guardrail.
            woods=deck & (gap>6.) & ((gap>12.) | (clearance>13.))
            cover=np.where(woods,np.maximum(cover,.87*smooth(6.,16.,gap)),cover)
            keep&=(~deck)|woods
        if self.name=='ridge':
            keep&=(self.structure[i]!=2)|(gap>9.)
        keep&=self.random(0,1,len(x))<(cover*density*smooth(294,157,gap))
        keep&=self.reserve(pts)
        x,z=x[keep],z[keep]
        gap=gap[keep];n=len(x)
        trend=grove[keep]
        y=self.p.field(x,z)
        c=np.c_[x,y-.28,z]
        scale=self.random(.77,1.39,n)*(.76+.24*smooth(2,9,gap))
        sizes=np.c_[scale,scale*self.random(.85,1.27,n),scale]
        light=self.random(.82,1.1,n)
        spin=self.random(0,2*PI,n)
        seed=self.random(0,1,n)
        # Moist coves, high firs, and the open gold slopes by the lake.
        conifer={'linn':.35,'ridge':.13,'peaks':.20,'sugar':.28,'fork':.31,'cove':.12}[self.name]
        fir=self.random(0,1,n)<conifer+.076*trend
        oak=(~fir)&(self.random(0,1,n)<.46)
        maple=(~fir)&(~oak)
        value=.40+.13*trend+.16*oak+self.rng.normal(0,.21,n)
        if self.name in ('sugar','fork'):value+=.166
        for model,sel,palette,keys in [('treeFir',fir,EVERGREEN,seed),
                                       ('treeMaple',maple,RUSSET,value),
                                       ('treeOak',oak,RUSSET,value)]:
            self.g.group(model,place(c[sel],sizes[sel],spin[sel],tint(palette,keys[sel],light[sel]),seed[sel]))
        self.g.solid(c,.32*scale,sizes[:,1]*5.2,base=-.65)


    def rocks(self):
        pts,gap,k=self.samples(3.42,41)
        x,z=pts.T
        c=self.woods(pts)
        p=self.p
        y=p.field(x,z)
        slope=np.hypot(p.field(x+2,z)-y,p.field(x,z-2)-y)
        amount=.014+.116*slope+.026*c
        hulk=(gap>3.4)&(self.name in ('linn','ridge','fork'))
        if self.name=='peaks':
            crown=(z>1330)&(np.abs(x)<102)
            amount=np.where(crown,.65,amount)
            hulk|=crown&(gap>3.4)
        if self.name=='linn':
            field=.46+.215*np.sin(x*.37+z*.086)+.23*np.cos(z*.21-x*.14)
            amount=np.where(self.structure[k]==1,field,amount)
        radius=self.random(.27,1.09,len(x))*np.where(hulk,1.89,1.)
        keep=(gap>radius+.42)&(self.random(0,1,len(x))<amount)&self.reserve(pts,1.)&(y>-.5 if self.name=='peaks' else True)
        yaw=self.random(0,2*PI,len(x))
        n=len(x)
        scale=self.random(.45,1.29,n)
        palette=['908073','b19d7d','65594a','74614b','ada188','968469','b4a385']
        shade=tint(palette,self.random(0,1,n),self.random(.84,1.04,n))
        size=np.c_[2.22*radius,1.73*radius*scale,radius*1.93]
        at=np.c_[x,y-.046*radius,z]
        if self.name=='linn':
            # Broad, partly buried boulders with seams of rhododendron.
            under=self.structure[k]==1
            size[under]*=np.array([1.36,1.34,1.14])
            shade[under]*=[.845,.91,.92]
            at[under,1]-=.08*radius[under]
        self.g.group('rock',place(at[keep],size[keep],yaw[keep],shade[keep]))
        select=keep&(size[:,1]>.78)
        self.g.solid(at[select],.82*radius[select],size[select,1]*.43,base=-1.4)

    def boulder_field(self):
        """Broken ledges and shaded green pockets *below* the high spans.

        A flat setback from the road would empty out its footprint in plan.
        Mask the footpath separately and clip planting by vertical clearance.
        """
        r=self.area.roads[0]
        pts,gap,k=self.samples(2.28,36)
        x,z=pts.T
        bed=self.p.field(x,z)
        clear=self.center[k]-bed
        near=(k<len(r.axis))&(self.structure[k]==1)&(clear>5.3)
        near&=(r.axis[np.minimum(k,len(r.axis)-1)]>12112)&(gap<18)
        near&=self.reserve(pts,1.)
        footpoints=[u.p for u in self.area.roads[1:]]
        if footpoints:
            step,_=cKDTree(np.concatenate(footpoints)).query(pts)
            near&=(step>5.2)
        moss=.31*np.cos(z*.31-x*.067)+.34*np.sin(x*.141+z*.23)+.23*np.cos(z*.58+x*.43)
        y=bed-.24
        at=np.c_[x,y,z]
        n=len(x)
        spin=self.random(0,2*PI,n)
        key=self.random(0,1,n)
        knob=near&(moss<-.11)&(key<.66)&(clear>6.8)
        w=self.random(1.3,3.07,n)
        depth=self.random(1.16,2.1,n)
        height=self.random(1.14,2.94,n)
        slab=np.c_[2.46*w,height,w*depth]
        rotation=.31*np.cos(z*.048)-.56+self.random(-.45,.45,n)
        tintstone=tint(['7e7063','6e7067','978c79','605a53','635949'],key*1.5,self.random(.87,1.16,n))
        self.g.group('rock',place(at[knob],slab[knob],rotation[knob],tintstone[knob]))
        self.g.solid(at[knob],.82*w[knob],height[knob]*.44,base=-1.45)
        bushes=near&(moss>-.25)&(key<.71)
        scale=self.random(.68,2.16,n)
        size=np.c_[scale*1.38,scale*.8,scale]
        shade=tint(['394e24','2d492d','555c28','6b792d','496738','344532'],self.random(0,1,n),self.random(.7,1.12,n))
        self.g.group('rhodo',place(at[bushes],size[bushes],spin[bushes],shade[bushes]))
        young=near&(moss>.06)&(key>.88)&(clear>14)
        size=self.random(.32,.66,n)
        self.g.group('treeFir',place(at[young],np.c_[size*1.23,size,size*1.28][young],spin[young],shade[young]))
        self.g.solid(at[young],.27*size[young],size[young]*4,base=-.65)

    def understory(self):
        pts,gap,k=self.samples(2.22,26)
        x,z=pts.T
        y=self.p.field(x,z)
        c=self.woods(pts)
        keep=(gap>1.18)&self.reserve(pts,.3)&(self.random(0,1,len(x))<.021+.188*c)
        if self.name=='peaks': keep&=(y>-.34)
        if self.name=='linn':
            scrub=(self.structure[k]==1)&(gap>-.5)&(self.random(0,1,len(x))<.31)
            keep|=scrub&self.reserve(pts,.45)
        at=np.c_[x[keep],y[keep]-.13,z[keep]]
        n=len(at)
        size=self.random(.35,1.16,n)
        shade=tint(PALE,self.random(0,1,n),self.random(.77,1.12,n))
        self.g.group('rhodo',place(at,np.c_[size,size*self.random(.63,1.23,n),size],self.random(0,2*PI,n),shade))
        for road in self.area.roads:
            for sign in (-1,1):
                count=int(road.length*.68)
                if not count:continue
                s=self.random(road.axis[0],road.axis[-1],count)
                side=sign*(road.half+self.random(.53,4.6,count))
                edge=road.pos(s,side)
                x,z=edge[:,0],edge[:,2]
                y=self.p.field(x,z)
                distance,k=self.lanes.query(edge[:,[0,2]])
                keep=(distance>self.width[k]+.35)&(abs(edge[:,1]-y)<1.24)
                if self.name=='cove':
                    # Clear the Oliver cabin steps and the millrace.
                    keep&=self.reserve(edge[:,[0,2]],-.2)
                if self.name=='peaks':keep&=(y>-.38)
                at=np.c_[x[keep],y[keep]-.04,z[keep]]
                n=len(at)
                size=self.random(.47,1.48,n)
                colors=tint(['ac8b45','998531','d3b76a','b49a36','867d1f','bfc33d','799124'],
                            self.random(0,1,n),self.random(.77,1.13,n))
                self.g.group('tuft',place(at,np.c_[size,size*.82,size],self.random(0,2*PI,n),colors))


def plant(g,p):
    nursery=Nursery(g,p)
    nursery.trees()
    nursery.rocks()
    nursery.understory()
    if p.area.name=='linn':nursery.boulder_field()

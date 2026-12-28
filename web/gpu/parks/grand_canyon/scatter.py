"""Plant the three survey regions in metre space, sharing all cover on Loop Road."""
from math import pi
import numpy as np
from scipy.spatial import cKDTree

from country import smooth,utm
from crowns import mask
from geometry import column,place,rgb
import botany
from limestone import walnut_bed

# Open the sight line on the visitor side, not the whole cliff. Distance
# along a look, starting half-width, tangent of the aperture, range.
VIEWS={
    'walnut':[('rimWalk',34,183,6,.84,72),('rimWalk',443,166,6,.81,84)],
    'loop':[('loop',2460,103,2,.24,167),('loop',4870,29,6,.599,161),('cinderTurn',16,238,5,.77,192),
            ('bonito',148,352,5,.37,82),('loop',40510,230,2,.28,88)],
    'rim':[('grandviewTurn',93,23,14,1.49,273),('grandviewTurn',139,26,12,1.24,184),
           ('moranTurn',109,350,8,.79,123),('lipanTurn',76,310,8,.87,139),
           ('pointWalk',48,13,8,1.33,121),('duck',65,40,11,.771,169),
           ('navajo',52,29,8,1.21,125),('towerWalk',349,18,9,.84,83),
           ('lipanWalk',34,315,4,.67,83),('towerWalk',312,338,5,.28,62)]
}

class Nursery:
    def __init__(self,g,p):
        self.area=area=p.area
        self.zone=area.zone
        self.g,self.p=g,p
        self.rng=np.random.default_rng({'walnut':77179,'loop':99227,'rim':23471}[self.zone])
        self.road=cKDTree(area.points[::6])
        pad=np.asarray(g.pads)
        self.pads=cKDTree(pad[:,:2])
        self.radii=pad[:,2]
        self.apertures=[]
        for name,s,heading,base,tan,reach in VIEWS[self.zone]:
            pt=area.by[name].pos(s)[[0,2]]
            y=np.radians(heading)
            self.apertures.append((pt,np.array([np.sin(y),-np.cos(y)]),base,tan,reach))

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

    def sample(self,q):
        p=self.p
        x,z=q.T
        h=p.field(x,z)
        dx=p.field(x+1.42,z)-p.field(x-1.42,z)
        dz=p.field(x,z+1.42)-p.field(x,z-1.42)
        slope=np.hypot(dx,dz)/2.84
        cover,black=p.basin.detail(x,z)
        return h,slope,cover,black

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
        g=self.g
        rng=self.rng
        counts=[0,0,0]
        for q,d in self.plan(281,5.68):
            # Thin the background, taper the exposed crest and protect the
            # sight lines measured in sightlines.py. At the eight lidar boxes
            # the upper returns control tree height and the shape of clearings.
            ix=np.flatnonzero((d>4.)&(rng.random(len(d))<1.-.89*smooth(71,281,d)))
            q=q[ix]
            h,grade,leaf,dark=self.sample(q)
            dist=self.area.gap(q)
            high=smooth(-439.,-53.,h)
            if self.zone=='rim':
                high=smooth(-137,65,h)
            if self.zone=='walnut':high*=.86
            hit=mask(self.zone,utm(self.zone,q))
            known=np.isfinite(hit)
            measured=np.where(known,hit,0)
            needle=high*(.46+.54*leaf)
            if self.zone=='loop':needle*=smooth(.86,.36,dark)
            chance=(.0041+leaf**1.54*.82)*smooth(.77,.26,grade)
            if self.zone=='loop':
                chance*=.58+.42*high
                chance+=.017*(1.-high)*smooth(.65,.28,grade)
            chance=np.where(known,.04*chance+.715*smooth(2.8,11,measured),chance)
            pine=rng.random(len(q))<np.where(known,smooth(4.5,9.6,measured),needle)
            radius=np.where(pine,2.57,1.66)
            take=(dist>radius)&(self.exclude(q)>radius)&~self.openings(q)&(rng.random(len(q))<chance)
            ix=np.flatnonzero(take)
            if not len(ix):continue
            points=np.c_[q[ix,0],h[ix]-.18,q[ix,1]]
            height=rng.uniform(.542,1.32,len(ix))*(.8+.37*leaf[ix])
            height=np.where(known[ix],np.clip(measured[ix]/np.where(pine[ix],18.8,4.41),.47,1.47),height)
            size=height[:,None]*rng.uniform([.846,.78,.84],[1.21,1.128,1.21],(len(ix),3))
            limit=np.maximum(.32,(dist[ix]-1.)/np.where(pine[ix],3.51,2.18))
            size[:,[0,2]]=np.minimum(size[:,[0,2]],limit[:,None])
            which=np.where(pine[ix],rng.integers(0,2,len(ix)),2)
            for token,name in enumerate(['tree-pine','tree-young','tree-cedar']):
                sel=which==token
                n=sel.sum()
                if not n:continue
                col=rgb(['505d39','38533e','636d50'][token])
                if token==2:col=col*[1.02,.98,1.21]
                pose=place(points[sel],size[sel],rng.uniform(0,2*pi,n),
                    col*rng.uniform(.82,1.22,(n,1))*rng.uniform([.89,.943,.87],[1.14,1.047,1.15],(n,3)),
                    rng.uniform(0,1,n))
                g.group(name,pose)
                # The camera may cross either direction. A near tree never
                # becomes a solid merely because a mesh has been drawn.
                g.solid(points[sel],(.35 if token!=2 else .284)*size[sel,0],size[sel,1]*(8.8 if token!=2 else 3.1))
                counts[token]+=int(n)
        print('ponderosa, younger pine, juniper',counts,flush=True)

    def breaks(self):
        """Broaden two views beyond the 281 m roadside survey.

        High ridges normally use the ground's canopy shader. Here the
        opposite slope is near enough to show individual tree shadows.
        Keep the upper cinders and the steep rock faces exposed.
        """
        if self.zone=='rim':return
        rng=np.random.default_rng(17040 if self.zone=='walnut' else 17041)
        if self.zone=='walnut':
            a,b,c,d=(-1350,1400,968,2910)
            step=5.
        else:
            a,b,c,d=(-6793,10862,-2098,13670)
            step=8.
        z,x=np.mgrid[b:d:step,a:c:step]
        q=np.c_[x.ravel(),z.ravel()]+rng.uniform(.035,.965,(x.size,2))*step
        dist=self.road.query(q)[0]
        # A tapered handover between the near and remote stands.
        w=smooth(85,268,dist)*(1.-smooth(.75,1.,np.maximum(abs(q[:,0]*2-a-c)/(c-a),abs(q[:,1]*2-b-d)/(d-b))))
        h,grade,leaf,dark=self.sample(q)
        chance=(.058+.88*leaf)*smooth(1.49,.64,grade)
        if self.zone=='loop':
            chance*=smooth(.8,.24,dark)*smooth(331,217,h)
        sel=np.flatnonzero(rng.random(len(q))<w*chance)
        rng.shuffle(sel)
        if not sel.size:return
        tall=rng.random(len(sel))<leaf[sel]*.84+.08
        for i,name in enumerate(['tree-cedar','tree-pine','tree-young']):
            ids=sel[~tall] if i==0 else sel[tall][i-1::2]
            scale=rng.uniform(.54,1.14,(len(ids),1))*(.91+.19*leaf[ids,None])
            if i==0:scale*=1.21
            pos=np.c_[q[ids,0],h[ids]-(.39 if not i else .78),q[ids,1]]
            col=rgb(['60683b','375339','43512a'][i])
            self.g.group(name,place(pos,scale*rng.uniform([.86,.723,.84],[1.18,1.12,1.28],(len(ids),3)),
                rng.uniform(0,2*pi,len(ids)),col*rng.uniform(.64,1.16,(len(ids),1)),rng.uniform(0,1,len(ids))))
            self.g.solid(pos,scale[:,0]*.3,scale[:,0]*(3.1 if not i else 8.4))
        print('outlying crowns',len(sel),flush=True)

    def shrubs(self):
        rng=self.rng
        g=self.g
        count=np.zeros(3,dtype=int)
        for q,d in self.plan(84,3.32):
            ix=np.flatnonzero((d>2.)&(rng.random(len(d))<.89-.61*smooth(25,84,d)))
            q=q[ix];d=d[ix]
            h,slope,cover,black=self.sample(q)
            dist=np.minimum(self.area.gap(q),self.exclude(q))
            shoulder=smooth(35.,1.,dist)
            take=(dist>.61)&(slope<1.34)
            t=rng.random(len(q))
            lava=(black>.19) if self.zone=='loop' else np.zeros(len(q),bool)
            rock=take&(t<(.088+.64*black+.27*smooth(.24,1.1,slope)))
            ids=np.flatnonzero(rock)
            if len(ids):
                n=len(ids)
                size=rng.uniform(.146,1.48,n)*(.77+1.41*black[ids]+.34*slope[ids])
                size=np.minimum(size,(dist[ids]-.16)*1.11)
                inset=.045+.26*size*smooth(.35,1.16,slope[ids])
                pts=np.c_[q[ids,0],h[ids]-inset,q[ids,1]]
                tint=np.where(lava[ids,None],rgb('514448'),np.where(h[ids,None]<-345,rgb('b05a3c'),rgb('be976f')))
                g.group('talus',place(pts,size[:,None]*rng.uniform([.71,.4,.74],[1.24,1.43,1.3],(n,3)),
                        rng.uniform(0,np.pi,n),tint*rng.uniform(.725,1.24,(n,1))),end=277)
                large=size>1.34
                if large.any():g.solid(pts[large],size[large]*.394,size[large]*.32)
                count[0]+=n
            take&=~rock&(slope<.66)
            shrub=take&(rng.random(len(q))<.119+.265*cover+.096*shoulder)&(dist>1.33)&~self.openings(q)
            ids=np.flatnonzero(shrub)
            if len(ids):
                n=len(ids);size=rng.uniform(.33,.956,(n,1))
                pts=np.c_[q[ids,0],h[ids]-.09,q[ids,1]]
                tone=np.where(h[ids,None]<-330,rgb('948363'),rgb('6f804c'))
                g.group('sage',place(pts,size*[1,.85,1],rng.uniform(0,2*pi,n),tone*rng.uniform(.65,1.19,(n,1))))
                count[1]+=n
            grass=take&~shrub&(black<.28)&(rng.random(len(q))<.124+.57*shoulder+.42*smooth(-235,-621,h))
            ids=np.flatnonzero(grass)
            if len(ids):
                # Groups of three to five fan out from the same little root.
                nroot=np.where(h[ids]<-380,4,2)
                ix=np.repeat(ids,nroot)
                n=len(ix)
                seeds=q[ix]+rng.uniform(-.58,.58,(n,2))
                x,z=seeds.T
                pts=np.c_[x,self.p.field(x,z)-.025,z]
                size=rng.uniform(.47,1.34,(n,1))
                col=np.where(h[ix,None]<-380,np.array([1.,.953,.871]),np.array([.73,.97,.698]))
                g.group('grass',place(pts,size*[1,.904,1],rng.uniform(0,2*pi,n),col*rng.uniform(.65,1.07,(n,1))))
                count[2]+=n
        print('rock, shrubs, grass',count.tolist(),flush=True)

    def far_rim(self):
        """Carry the canopy past the individual ponderosas on the far bank.
        Use the combined aerial and satellite cover in the middle distance.
        Beyond the road network the silhouettes have no wheel contacts.
        """
        rng=np.random.default_rng(63593)
        center=self.area.by['rimWalk'].pos(234)[[0,2]]
        spacing=9.864
        z,x=np.mgrid[-1250:3670:spacing,-3560:3510:spacing]
        points=center+np.c_[x.ravel(),z.ravel()]+rng.uniform(.05,spacing,(z.size,2))
        x,z=points.T
        dist=np.linalg.norm(points-center,axis=1)
        north=smooth(560,1310,dist)*smooth(3160,1930,dist)*smooth(-650,780,z-center[1])
        sel=north>.008
        q=points[sel]
        h,slope,_,_=self.sample(q)
        leaf=self.p.basin.growth(*q.T,h)
        # Overlap the last patches without disguising the open shelves.
        near=np.maximum(np.abs(q[:,0]+191.)/1159,np.abs(q[:,1]-2155)/755.)
        edge=.084+smooth(.57,1.13,near)*.916
        cell=leaf+.217*np.cos(.036*q[:,0]+.017*q[:,1])+.072*np.sin(.09*q[:,1]-.013*q[:,0])
        chance=smooth(1.264,.498,slope)*(.098+.767*smooth(.081,.56,cell))
        ids=np.flatnonzero(rng.random(len(q))<north[sel]*edge*chance)
        ids=ids[(self.road.query(q[ids])[0]>375)&(self.exclude(q[ids])>170)]
        xy=q[ids]
        # Positive space between groups keeps the skyline uneven.
        width=rng.uniform(.676,1.413,len(ids))
        height=width*(.516+.54*leaf[ids])+rng.uniform(-.148,.156,len(ids))
        pos=np.c_[xy[:,0],h[ids]-1.1,xy[:,1]]
        tint=rgb('40522f')*rng.uniform(.683,1.163,(len(ids),1))*rng.uniform([.812,.96,.92],[1.125,1.036,1.382],(len(ids),3))
        self.g.models['far-stand']=[(botany.stand(),0,3420)]
        self.g.spacing['far-stand']=195
        self.g.group('far-stand',place(pos,np.c_[width,height,width],rng.uniform(0,2*pi,len(ids)),tint,
                                      rng.uniform(0,1,len(ids))))
        print('far rim silhouettes',len(ids),flush=True)

    def canyon_base(self,q,y):
        """Seat small clumps in the 2 m slope and its 4 m parent.
        These fade before the 8 m mesh takes over. Match the shared
        diagonal in ridgePoint so the tree line survives a camera pan.
        """
        x,z=q.T
        a,b=np.floor(q.T/4.)*4.
        s,t=(x-a)/4.,(z-b)/4.
        nw,ne,sw,se=[self.p.field(a+i,b+j) for i,j in [(0,0),(4,0),(0,4),(4,4)]]
        parent=np.where(s+t<=1,nw+(ne-nw)*s+(sw-nw)*t,se+(ne-se)*(1-t)+(sw-se)*(1-s))
        return np.minimum(y,parent)

    def canyon_garden(self):
        """Low clumps of brush and fallen stone below the rim.

        Keep both out of circulation and off steep cut faces. The darker
        belts follow the tree and shrub response in the infrared survey.
        """
        rng=np.random.default_rng(43181)
        center=self.area.by['rimWalk'].pos(234)[[0,2]]
        x,z=np.meshgrid(np.arange(-760,760,3.1),np.arange(-600,840,3.1))
        points=center+np.c_[x.ravel(),z.ravel()]+rng.uniform(.02,3.08,(x.size,2))
        dist=np.linalg.norm(points-center,axis=1)
        points=points[dist<752]
        h,slope,leaf,_=self.sample(points)
        x,z=points.T
        fleck=.5+.214*np.cos(.166*x+.049*z)+.15*np.sin(-x*.209+z*.314)+.18*np.sin(.088*x+.126*z)
        live=smooth(1.29,.36,slope)*smooth(.16,.69,fleck+.312*leaf)
        brush=(rng.random(len(h))<live*(.047+.387*leaf))&(slope>.155)
        rock=(~brush)&(rng.random(len(h))<.121*smooth(.23,.66,slope))
        ix=np.flatnonzero((brush|rock)&(slope<2.64))
        ix=ix[(self.area.gap(points[ix])>24)&(self.exclude(points[ix])>12)]
        floor=h.copy()
        floor[ix]=self.canyon_base(points[ix],h[ix])
        for green,key,colors in [(True,'shrub-bank',['9b824a','646f3e','555833','6f602e','424b2a']),
                                 (False,'fallen-block',['bda581','a88f72','806954','dabf91'])]:
            sel=ix[brush[ix]==green]
            if green:
                parts=[(botany.juniper(1793,2,True),0,635)]
                dim=[1.,1.26,1.]
            else:
                parts=[(column([(-1.2,.154),(-.66,.44),(.29,.535),(.47,.28),(.52,.05)],
                                      6,18,phase=.156,ruffle=.29,seed=593),0,665)]
                dim=[1.55,1.,1.33]
            self.g.models[key]=parts
            self.g.spacing[key]=81
            size=rng.uniform(.47,1.73,(len(sel),1))
            inset=(.169+.112*smooth(.54,1.17,slope[sel]))*size[:,0]
            pts=np.c_[x[sel],floor[sel]-inset,z[sel]]
            pigment=rng.choice(np.array([rgb(c) for c in colors]),len(sel))*rng.uniform(.76,1.1,(len(sel),1))
            self.g.group(key,place(pts,size*dim*rng.uniform(.76,1.21,pts.shape),
                                   rng.uniform(-pi,pi,len(sel)),pigment))
            print(key,len(sel),flush=True)

    def strata(self):
        """Stack exposed beds along contours on the rim and across Walnut Canyon.

        Intersect the measured surface with a family of slightly dipping
        strata. Pick the lattice side normal to each face and seat the
        long edge along its tangent. Keep the joints uneven. The heights
        of these artistic beds are not a survey of individual formations.
        """
        if self.zone=='loop':return
        walnut=self.zone=='walnut'
        rng=np.random.default_rng(35022 if walnut else 65429)
        spacing=4.5 if walnut else 5.8
        windows=[('rimWalk',234,723)] if walnut else [
            ('pointWalk',50,467),('moranWalk',36,300),('lipanWalk',32,335),
            ('towerWalk',349,345),('navajo',52,278),('duck',64,209)]
        if walnut:
            self.g.spacing['walnut-bed']=58
            self.g.models['walnut-bed']=[(walnut_bed(0),0,128),(walnut_bed(1),128,818)]
        count=0
        for key,s,radius in windows:
            cx,cz=self.area.by[key].pos(s)[[0,2]]
            z,x=np.mgrid[cz-radius:cz+radius:spacing,cx-radius:cx+radius:spacing]
            h=self.p.field(x,z)
            gz,gx=np.gradient(h,spacing)
            edge=np.hypot(gx,gz)
            depth=(h+.012*x-.009*z+1.2*np.sin(x*.026-.014*z))/(7.3 if walnut else 10.9)
            if walnut:
                # Thicker and thinner groups of beds recur along the walls.
                depth+=.242*np.sin(depth*1.56)+.153*np.cos(depth*2.127)
            step=np.floor(depth)
            for axis in (0,1):
                one=np.s_[:-1,:] if axis==0 else np.s_[:,:-1]
                two=np.s_[1:,:] if axis==0 else np.s_[:,1:]
                sel=((abs(gx[one])<=abs(gz[one]))==(axis==0)) & (step[one]!=step[two])
                sel&=(edge[one]>(.433 if walnut else .717)) & (edge[one]<4.91)
                level=np.maximum(step[one][sel],step[two][sel])
                blend=(level-depth[one][sel])/(depth[two][sel]-depth[one][sel])
                q=np.c_[x[one][sel],z[one][sel]]
                q[:,1-axis]+=blend*spacing
                dist=np.linalg.norm(q-[cx,cz],axis=1)
                away=(dist<radius)&(self.area.gap(q)>10)&(self.exclude(q)>9)
                q=q[away]
                if not len(q):continue
                level=level[away]
                x1,z1=q.T
                y=self.p.field(x1,z1)
                dx=self.p.field(x1+2,z1)-self.p.field(x1-2,z1)
                dz=self.p.field(x1,z1+2)-self.p.field(x1,z1-2)
                grade=np.hypot(dx,dz)/4.
                angle=np.arctan2(-dx,dz)
                wear=.57+.37*np.sin(level*3.6)+.14*np.cos(x1*.051+z1*.107)
                size=(.72+smooth(.44,1.62,grade)*.41)*rng.uniform(.84,1.11,len(q))
                factor=np.minimum(1.,.51+wear)*size
                # A deeper root on the falling side gives the visible
                # overhang a continuous dark base even as the terrain thins.
                width=(1.38 if walnut else 1.84)+1.68*size
                dims=np.c_[spacing*(1.89+.56*wear),width*factor,(1.75+width*.86)*factor]
                if walnut:
                    seam=.84+.16*np.sin(.083*x1-.037*z1+level)+.131*np.cos(.083*z1+.094*x1)
                    breach=smooth(-.82,.21,np.sin(level*6.42-x1*.062)+.8*np.cos(z1*.066+.061*x1))
                    dims[:,0]*=.84+.18*breach
                    dims[:,1]*=np.clip(1.14+.47*np.sin(level*2.177),.79,1.37)*(.64+.48*breach)
                    dims[:,2]*=np.clip(seam+.18,.71,1.25)*(.42+.67*breach)
                    y+=.44*np.sin(x1*.228+z1*.174+level)-1.13*(1.-breach)
                y-=rng.uniform(.21,.72,len(q))*factor
                palette=['d5be96','fff0cc','eccea0','e2cda8','c4a483'] if walnut else [
                    'f5d6ad','c19575','e2ac72','dcc3ae','b58968']
                tint=np.array([rgb(c) for c in palette])[(level.astype(int)+1)%5]
                tint*=rng.uniform(.87,1.24,(len(q),1)).astype('f')
                t=place(np.c_[x1,y,z1],dims,angle+rng.uniform(-.154,.154,len(q)),tint)
                self.g.group('walnut-bed' if walnut else 'bench',t,end=812 if walnut else 744)
                count+=len(t)
        print('contour ledges',count,flush=True)

    def ledges(self):
        # The outer drop of the measured rim receives shelves. On the flow
        # the same procedure creates blocky, broken lobes beside the path.
        rng=self.rng
        g=self.g
        for key,s,radius,n in [('rimWalk',202,404,5900),('bonito',93,306,9120),
                ('pointWalk',50,505,6680),('moranWalk',36,279,3120),('lipanWalk',32,294,3410),
                ('towerWalk',349,394,3780),('navajo',52,324,3370),('duck',64,237,2730)]:
            if key not in self.area.by:continue
            center=self.area.by[key].pos(s)[[0,2]]
            q=center+rng.uniform(-radius,radius,(n,2))
            h,grade,_,lava=self.sample(q)
            volcanic=key=='bonito'
            use=((lava>.163)|(grade>.193)) if volcanic else ((grade>.75)&(grade<3.24))
            q=q[use];h=h[use];grade=grade[use]
            if not len(q):continue
            gap=np.minimum(self.area.gap(q),self.exclude(q))
            valid=gap>3.46
            if key=='duck':valid&=self.exclude(q)>14.
            q=q[valid];h=h[valid];grade=grade[valid];gap=gap[valid]
            x,z=q.T
            dx=self.p.field(x+3,z)-self.p.field(x-3,z)
            dz=self.p.field(x,z+3)-self.p.field(x,z-3)
            facing=np.arctan2(-dx,dz)
            size=rng.uniform(1.,4.96 if volcanic else 11.79,len(x))
            size=np.minimum(size,gap*.74)
            size*=smooth(.19,.89,grade)*.63+.47 if not volcanic else 1.
            scale=size[:,None]*([1.41,.94,1.09] if volcanic else [1.77,.52,.84])
            colors=np.array([rgb(c) for c in (['4a3b3b','4a4240','55403c'] if volcanic else
                ['d4b389','ca986c','af7859'])])
            tint=colors[rng.integers(0,len(colors),len(x))]*rng.uniform(.75,1.11,(len(x),1))
            base=np.c_[x,h-(.17 if volcanic else .224)*size,z]
            if self.zone=='walnut':
                scale*=np.array([.77,1.39,.94])
                tint=tint*.52+.47*rgb('c9ae91')
                base[:,1]+=.122*size
            g.group('talus' if volcanic else 'bench',place(base,scale,facing+rng.uniform(-.36,.36,len(x)),tint),end=897)

def install(g,p):
    botany.install(g)
    nursery=Nursery(g,p)
    nursery.stand()
    nursery.breaks()
    nursery.shrubs()
    nursery.ledges()
    nursery.strata()
    if nursery.zone=='walnut':
        nursery.canyon_garden()
        nursery.far_rim()

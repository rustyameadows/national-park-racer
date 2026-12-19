"""Olympic. The two blades of Split Rock, the low offshore tooth and the
isolated southern fin. Sketch sections in east / south ground metres around
the near stack. USGS West Coast lidar returns read against the NPS photograph.
The national seamless DEM models open water here, so these silhouettes need
to stay separate from the intertidal floor and its water mask.
"""
import numpy as np

# Height, then clockwise plan, in local metres. The ledges on the two
# opposing faces recede in different directions. Preserve that gap.
BLADES=[
 [
 (-5,[(-28,13),(-25,-5),(-6,-17),(7,-12),(4,-3),(-6,13),(-13,24),(-23,22)]),
 (3,[(-26,12),(-23,-4),(-6,-15),(-1,-15),(6,-11),(1,-4),(-4,6),(-14,23),(-22,21)]),
 (7,[(-23,10),(-22,-4),(-6,-14),(0,-13),(5,-10),(0,-3),(-5,6),(-14,22),(-20,21)]),
 (10,[(-21,9),(-22,1),(-20,-5),(-6,-14),(0,-14),(5,-10),(-4,4),(-11,20),(-15,23),(-19,21)]),
 (17,[(-21,11),(-21,-3),(-7,-12),(0,-12),(2,-8),(-6,7),(-11,20),(-18,19)]),
 (23,[(-19,11),(-21,-1),(-9,-9),(-3,-11),(0,-10),(0,-7),(-5,4),(-14,16),(-18,15)]),
 (29,[(-17,12),(-20,-1),(-11,-7),(-4,-8),(-3,-5),(-4,2),(-11,10),(-15,14)]),
 (32,[(-16,11),(-17,-3),(-11,-6),(-5,-4),(-6,1),(-14,11)]),
 (36,[(-15,5),(-15,-3),(-11,-5),(-7,-2),(-7,1),(-13,6)]),
 (39,[(-14,-2),(-12,-4),(-8,-1),(-12,3)]),
 (41.46,[(-10.6,-1.9),(-10.4,-2.5),(-9.5,-2.25),(-10.,-1.33)])],
 [
 (-6,[(6,31),(1,22),(0,12),(9,5),(25,6),(35,17),(30,31),(23,37),(15,36)]),
 (4,[(6,31),(2,23),(1,14),(9,7),(26,7),(33,19),(28,32),(23,35),(16,35)]),
 (8,[(6,29),(2,22),(2,14),(9,6),(23,7),(29,11),(34,19),(29,28),(23,36),(14,35)]),
 (12,[(8,28),(2,21),(2,14),(9,7),(17,6),(28,11),(33,19),(22,35),(16,34)]),
 (17,[(7,27),(2,16),(9,7),(15,7),(28,13),(32,17),(32,21),(20,33),(17,33)]),
 (23,[(7,27),(3,21),(2,16),(10,7),(18,9),(28,17),(30,19),(19,32)]),
 (29,[(8,27),(3,17),(9,8),(15,9),(26,14),(27,19),(18,29),(12,29)]),
 (33,[(8,27),(3,15),(11,9),(14,9),(23,14),(25,20),(17,27),(12,28)]),
 (39,[(5,22),(5,16),(17,14),(22,14),(23,16),(22,19),(13,26)]),
 (40,[(5,21),(5,16),(14,14),(21,14),(20,19),(13,25),(8,24)]),
 (44,[(6,22),(5,17),(10,16),(14,19),(14,24),(10,24)]),
 (48,[(5,19),(9,17),(12,21),(9,22)]),
 (49.48,[(7.9,20),(8.1,19.4),(8.6,19.8),(8.5,20.4)])],
 [
 (-5,[(-17,39),(-9,34),(-4,34),(15,37),(19,42),(4,47),(-13,46)]),
 (4,[(-14,41),(-8,36),(-4,35),(15,39),(17,42),(4,46),(-12,44)]),
 (10,[(-7,38),(-4,36),(13,40),(13,43),(5,45),(-6,41)]),
 (17,[(-3,38),(9,41),(5,43),(-1,42)]),
 (21.96,[(-1.6,39),(-.3,39.1),(-.4,39.5),(-1.1,39.4)])],
 [
 (-3,[(102,111),(105,107),(110,101),(114,101),(126,106),(131,113),(119,119),(111,119)]),
 (4,[(106,113),(106,109),(110,103),(115,103),(126,108),(114,117)]),
 (7,[(107,111),(108,106),(112,103),(120,107),(115,112),(110,114)]),
 (10,[(107,110),(112,103),(114,105),(113,110),(109,111)]),
 (14,[(110,107),(112,103),(114,104),(112,108)]),
 (17.19,[(112.6,104),(113.2,103.9),(113.6,104.4),(112.9,104.6)])]
]
PIVOT=[(-11,1),(15,20),(1,40),(114,109)]

def section(points,dx,dz):
    pts=np.asarray(points,dtype='d')
    c=np.mean(pts,axis=0)
    x,z=(pts-c).T
    a=np.arctan2(z,x)%(np.pi*2)
    # Shoot rays from the interior of this section. This keeps ledges
    # straight between corners without rounding the whole stack.
    idx=np.argsort(a)
    lo=idx[(np.searchsorted(a[idx],np.arctan2(dz,dx)%(np.pi*2))-1)%len(idx)]
    hi=idx[(np.searchsorted(a[idx],np.arctan2(dz,dx)%(np.pi*2)))%len(idx)]
    sx=x[hi]-x[lo];sz=z[hi]-z[lo]
    d=(x[lo]*sz-z[lo]*sx)/(dx*sz-dz*sx)
    return c+np.stack([dx*d,dz*d],axis=1)

def blade(which,lod):
    rings=BLADES[which]
    central=PIVOT[which]
    scale=(1,1,.61,.46)[which]
    rows=int((rings[-1][0]-rings[0][0])*(4.6,1.84,.65)[lod])
    n=int((232,92,36)[lod]*scale)
    a=np.arange(n,dtype='d')*2*np.pi/n
    dx,dz=np.cos(a),np.sin(a)
    samples=np.stack([section(p,dx,dz) for h,p in rings])
    ys=np.asarray([h for h,p in rings])
    y=np.linspace(ys[0],ys[-1],rows+1)
    i=np.searchsorted(ys,y).clip(1,len(ys)-1)
    f=((y-ys[i-1])/(ys[i]-ys[i-1]))[:,None,None]
    x,z=((1.-f)*samples[i-1]+f*samples[i]).transpose(2,0,1)
    y=np.broadcast_to(y[:,None],x.shape)
    # The folded, steeply dipping beds have sharp broken shelves and
    # undercuts. The small facets continue across the section boundaries.
    def wave(b,k):
        return .51*np.sin(b)+.28*np.cos(b*.632+k)+.17*np.cos(2.74*b+.56*k)
    def fault(b,width):
        return np.exp(-np.square((np.abs(b-np.round(b)))/width))
    fold=.216*x-.122*z+.105*y+.041*wave(y*.46,x*.47)
    bedding=.047*x+.239*z-.283*y+.013*wave(y*.611,z*.314)
    jaw=wave(.413*x+.351*z,y*.26)
    plane=.42*wave(.51*x-.42*z,y*.341)+.18*wave(1.26*x-.52*y,1.1*z)
    stripe=fault(fold*.738+.31,.058)
    cut=fault(bedding*.415,.066)
    chip=fault(bedding*.844+.083*jaw,.092)
    erode=.219*np.cos(3.54*fold)-.411*stripe-.335*cut-.161*chip
    erode+=.307*jaw+plane
    erode-=.611*np.exp(-((y-3.85)/1.09)**2)
    if lod==0:
        erode+=.079*wave(3.54*x+2.17*z,2.6*y)+.058*wave(6.21*z+.81*y,3.53*x)
    erosion=erode*np.clip((ys[-1]-y)*.415,0,1)*scale
    px=x-central[0]+erosion*dx
    pz=z-central[1]+erosion*dz
    py=y+.177*erosion
    p=np.stack([px,py,pz],axis=-1).reshape(-1,3)
    k=np.arange(rows*n);next=k+1-((k%n)==n-1)*n
    t=np.stack((k,k+n,next,next,k+n,next+n),axis=1).reshape(-1,3)
    # Finish with a solid, irregular crown.
    last=next[-n:]+n
    top=np.array([p[-n:,0].mean(),ys[-1]+.07,p[-n:,2].mean()])
    t=np.vstack([t,np.stack((k[-n:]+n,last*0+len(p),last),-1)])
    p=np.vstack((p,top))
    norm=np.zeros_like(p)
    u,v,w=p[t[:,0]],p[t[:,1]],p[t[:,2]]
    q=np.cross(v-u,w-u)
    for j in range(3):np.add.at(norm,t[:,j],q)
    norm/=np.maximum(1.e-8,np.linalg.norm(norm,axis=1,keepdims=True))
    patina=.41+.21*wave(2.6*fold,3.1*bedding)+.151*jaw+.06*plane
    groove=np.clip(.76*stripe+.55*cut+.247*chip,0,.92)
    wash=np.clip(y*.157-.19,0,1)
    ink=np.stack((patina,groove,wash,np.ones_like(y)),axis=-1).reshape(-1,4)
    uv=np.stack((.86-.41*groove,1.+.0*groove),axis=-1).reshape(-1,2)
    return p,t,norm,np.vstack([ink,ink[-1]]),np.vstack([uv,uv[-1]])

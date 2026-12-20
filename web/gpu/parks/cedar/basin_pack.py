"""Fourth Explore district. A continuous survey without a resident racetrack.

Run after measure.py, from the game build workspace. The road deck is a
separate vector alongside the centreline. No engine needs to re-smooth the
grade or derive it again from a distant level of detail.
"""
from alignment import *
from measure import Region,X,Z,CACHE,ground,heights,bulk
from pack import compress
from blocks import store,save
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter,median_filter
import sys

CODE = 'VOGS'
BOUNDS = (-90112,-65536,163840,147456)
# Hand-authored game limits. Not an ownership boundary or access map.
# Leave the west end on the mesa, the whole Dugway within one district,
# the ends of the valley highway connected and the San Juan in the view.
LIMITS = np.array([
 [-5394,3720],[-4871,1810],[-3590,240],[-2806,-1707],[-821,-3266],
 [832,-4828],[2090,-5040],[4780,-4950],[6212,-5480],[8143,-5690],
 [9245,-5022],[10285,-3670],[11581,-3177],[12321,-2173],[12822,-406],
 [12777,1455],[12646,2802],[13080,3803],[12370,4921],[10790,7232],
 [8762,8571],[7700,9240],[6280,9286],[4607,8928],[4293,8379],
 [3650,7212],[2431,6407],[190,5492],[-2088,5118],[-3478,5070],
 [-4822,5030],[-5196,4620],[-5394,3720]
])
def profile(which,p):
    # Three longitudinal wheel lines. Reject a ditch on only one side.
    s=stations(p)
    d=np.gradient(p,axis=0)
    n=d[:,::-1]*[-1,1]/np.linalg.norm(d,axis=1)[:,None]
    h=heights(p[:,None]+n[:,None]*np.array([-.94,0,.94])[None,:,None])
    q=np.median(h,axis=1).astype(float)
    # US 163. The DTM records a channel underneath the crossing.
    if which==5:
        i,j=np.searchsorted(s,[1524,1564])
        q[i:j]=np.interp(s[i:j],s[[i,j]],q[[i,j]])
    sigma={0:4.2,2:5.4,4:4.85,9:5.}.get(which,8.2)
    y=gaussian_filter1d(q,sigma*(len(p)-1)/s[-1],mode='nearest')
    y+=(q[0]-y[0])*np.maximum(0,1-s/20)
    y+=(q[-1]-y[-1])*np.maximum(0,1-(s[-1]-s)/20)
    return y

def routes():
    result=[]
    for j,(name,kind,points) in enumerate(roads()):
        result.append((name,kind,points,profile(j,points)))
    # The Moki grade, UT 316 and both ends of the US highway have no steps.
    for source,idx,target,at in [(0,-1,2,None),(9,0,6,None),(1,-1,2,0),
                       (3,0,2,-1),(4,0,3,-1),(5,0,4,-1),(6,0,5,-1),
                       (6,-1,3,-1),(7,-1,4,-1),(8,0,5,-1)]:
        _,_,p,y=result[source]
        _,_,q,h=result[target]
        if at is None:at=np.linalg.norm(q-p[idx],axis=1).argmin()
        assert np.linalg.norm(q[at]-p[idx])<.15
        diff=h[at]-y[idx]
        y+=diff*np.maximum(0,1-np.linalg.norm(p-p[idx],axis=1)/20)
    return result

def network():
    names=['']
    lines=[];beds=[]
    def add(name,kind,p,h=None):
        if name not in names:names.append(name)
        xy=np.rint(p*10).astype('i')
        assert np.all(np.any(np.diff(xy,axis=0)!=0,axis=1))
        delta=np.diff(xy,axis=0,prepend=np.zeros((1,2),'i'))
        lines.append(np.vstack([[[kind,len(p)],[names.index(name),0]],delta]).astype('<i4'))
        if h is not None:beds.append(h)
    add('',0,LIMITS)
    for i,(name,kind,p,y) in enumerate(routes()):
        add(name,kind,p,y)
        d=stations(p);grade=np.gradient(y,d)*100
        print(i,name,round(d[-1],1),'m',round(y[0],1),round(y[-1],1),'% range',round(grade.min(),1),round(grade.max(),1))
    return names,store(np.vstack(lines)),store(np.concatenate(beds).astype('<f4'))

def habitat(a,u,v,step):
    # July NAIP red and near infrared reflectance and local shadow fraction
    # give a density guide. Keep bare cliff faces and talus separate.
    dz,dx=np.gradient(a/step)
    slope=np.hypot(dx,dz)
    forest=(a>1880).astype('f4')
    density=.21+.31*forest
    outcrop=np.clip((slope-.1)*2.68,0,1)
    if step<128:
        isrc=(u-X)//4
        jsrc=(v-Z)//4
        p=signature[np.ix_(jsrc.clip(0,len(signature)-1),isrc.clip(0,signature.shape[1]-1))].astype('f4')
        red=p[:,:,0];ir=p[:,:,3];total=red+ir
        index=(ir-red)/(total+1)
        shade=np.maximum(0,gaussian_filter(red,1.1)-red)
        living=gaussian_filter(np.clip((index+.042)*5.84+shade*.014,0,1),.83)
        c=np.clip(.1+living*.9+.16*forest,.06,.96)
        valid=(red>25)&(ir>25)&(isrc[None,:]>=0)&(isrc[None,:]<signature.shape[1])&(jsrc[:,None]>=0)&(jsrc[:,None]<len(signature))
        density=np.where(valid,c,density)
    density*=1-outcrop*.92
    cover=np.where(outcrop>.66,60,np.where(density>.48,20,30)).astype('u1')
    attr=(np.rint(density*15).astype('u1')+(np.rint(outcrop*15).astype('u1')<<4))
    return cover,attr

def build():
    global signature
    signature=np.load(CACHE/'signature.npy',mmap_mode='r')
    reg=Region()
    x,z,w,h=BOUNDS
    def slab(a,b,cols,rows,step):
        # Central differences and both imagery filters need neighbours even
        # at the outermost texel. Trim after evaluating the shared halo.
        guard=8 if step<128 else 0
        u=np.arange(-guard,cols+guard)*step+a
        v=np.arange(-guard,rows+guard)*step+b
        alt=reg.survey(u[0],v[0],len(u),len(v),step)
        c,s=habitat(alt,u,v,step)
        if guard:
            alt,c,s=(r[guard:-guard,guard:-guard] for r in (alt,c,s))
        return compress(alt,c,None if step==128 else s[::2,::2] if step==8 else s)
    base=slab(x,z,w//128+1,h//128+1,128)
    def tiles(step,left,top,right,bottom):
        side=step*256
        def pack(ij):
            i,j=ij
            return str(i+j*(w//side)),slab(x+i*side,z+j*side,257,257,step)
        where=[(i,j)for j in range((top-z)//side,(bottom-z)//side)for i in range((left-x)//side,(right-x)//side)]
        # Open GDAL rasters and the projection context belong to one thread.
        return dict(map(pack,where))
    cells=tiles(8,-10240,-10240,18432,14336)
    horizon=tiles(32,-32768,-32768,32768,40960)
    print('Cells, horizon',len(cells),len(horizon))
    names,lines,grades=network()
    km2=abs(np.sum(LIMITS[:-1,0]*LIMITS[1:,1]-LIMITS[:-1,1]*LIMITS[1:,0]))/2e6
    files=dict(ridges=base,lines=lines,grades=grades)
    size=sum(v['chunks'][0][4] for v in cells.values())
    # Geographical readout for the dash and atlas. The 2 km grid keeps
    # interpolation error below a metre anywhere in the playable district.
    lon,lat=np.meshgrid(FRAME[0]+np.arange(-8000,16001,2000,dtype='f8'),FRAME[1]-np.arange(-8000,12001,2000,dtype='f8'))
    assert bulk(reg.proj.ctx,-1,lon.ctypes.data,8,lon.size,lat.ctypes.data,8,lat.size,None,0,0,None,0,0)==lon.size
    geo=dict(x=-8000,z=-8000,step=2000,stride=lon.shape[1],lon=lon.ravel().round(8).tolist(),lat=lat.ravel().round(8).tolist())
    from interaction import journal
    journal(CODE,routes()[4:7],FRAME[2],1.62,[.88,.825,.72])
    save(CODE+'-region',dict(version=2,code=CODE,regionOnly=True,bounds=BOUNDS,utm=FRAME,epsg=26912,
         flares=allowances(),geo=geo,km2=round(km2,1),tile=2048,step=8,coarse=128,files=files,names=names,cells=cells,bytes=size,horizon=horizon))
    save(CODE+'-stands',dict(version=1,code=CODE,sites=[],banks=None))

if __name__=='__main__':build()

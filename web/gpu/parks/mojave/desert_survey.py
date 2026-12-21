"""Three independent desert surveys. All positions are in ground metres.

Only request the pinned overview and high-resolution intervals. There are
holes in the archived GeoTIFFs outside those ranges. A raster may be needed
twice at Amboy where the 2023 and 2024 lidar project boundaries meet.
"""
from pathlib import Path
from functools import lru_cache
import argparse, hashlib, json, os
from urllib.request import urlopen, Request
import numpy as np
from pyproj import Transformer
import rasterio as rio
from rasterio.windows import Window
from rasterio.transform import Affine
from rasterio.features import geometry_mask
from scipy.ndimage import map_coordinates

HERE=Path(__file__).resolve().parent
FIELD=HERE.parents[3]/'geography/fieldwork/mojave'
GRIDS=Path(os.environ.get('PARKBOUND_GRIDS','grids'))
CACHE=Path('field')
REGIONS={'AMBO':'amboy','KELS':'kelso','ARTD':'artists'}
CODES={value:key for key,value in REGIONS.items()}
WORLDS=json.loads((FIELD/'worlds.json').read_bytes())['regions']
RASTERS=json.loads((FIELD/'rasters.json').read_bytes())
MATCH=Transformer.from_crs(26911,4326,always_xy=True)
BOUNDS=(-81920,-73728,163840,147456)
HALF=16384
SCALE=1.62

def area(key):
    return REGIONS.get(key,key)

def horizons(acquire=False):
    src=Path('data/1s')
    if acquire:src.mkdir(parents=True,exist_ok=True)
    items=json.loads((FIELD/'horizon.json').read_bytes())
    for key,row in items.items():
        path=src/(key+'.tif')
        if not path.exists() and acquire:
            if not row['url'].startswith('https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1/'):
                raise ValueError(row['url'])
            tmp=path.with_suffix('.part')
            with urlopen(Request(row['url'],headers={'User-Agent':'PARKBOUND terrain study'}),timeout=130) as f,tmp.open('wb') as target:
                while q:=f.read(1<<20):target.write(q)
            with tmp.open('rb') as f:assert hashlib.file_digest(f,'sha256').hexdigest()==row['sha256'],key
            tmp.rename(path)
        with path.open('rb') as f:assert hashlib.file_digest(f,'sha256').hexdigest()==row['sha256'],key

def local(key):
    return CACHE/CODES[area(key)]

@lru_cache(maxsize=6)
def horizon(key):
    with rio.open(Path('data/1s')/(key+'.tif')) as src:
        assert src.crs.to_epsg() in (4269,4326)
        return src.read(1),src.transform

def far(east,north):
    """Use the shared halo in USGS rasters. Frame arrays have the same shape."""
    lon,lat=MATCH.transform(east,north)
    code=np.ceil(lat).astype('i4')*1000-np.floor(lon).astype('i4')
    heights=np.empty_like(lon,dtype='f4')
    for c in np.unique(code):
        mask=code==c
        image,t=horizon('n%dw%d'%(c//1000,c%1000))
        heights[mask]=map_coordinates(image,[(lat[mask]-t.f)/t.e-.5,(lon[mask]-t.c)/t.a-.5],order=1,mode='nearest')
    assert np.isfinite(heights).all() and heights.min()>-127 and heights.max()<5290
    return heights

def smooth(a,b,x):
    t=np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)

class Desert:
    def __init__(self,name):
        self.name=area(name)
        self.code=CODES[self.name]
        self.meta=WORLDS[self.name]
        self.folder=local(self.name)
        self.origin=tuple(self.meta['origin_ENH_m'])
        self.e,self.n,self.h=self.origin
        self.sign=[1,-1]
        self.mask=self.to_local(self.meta['mask_EN_m'])
        self.left,self.top=(np.floor((self.mask.min(0)-984)/512)*512).astype(int)
        self.right,self.bottom=(np.ceil((self.mask.max(0)+984)/512)*512).astype(int)
        self.frame=tuple(map(int,(self.left,self.top,self.right,self.bottom)))
        assert max(map(abs,self.frame))<HALF-512
        self.maps={}
    def source(self,filename):
        return json.loads((FIELD/self.name/filename).read_bytes())
    def to_local(self,en):
        return (np.asarray(en,dtype='f8')-[self.e,self.n])*self.sign
    def en(self,p):
        return np.asarray(p)*self.sign+[self.e,self.n]
    def map(self,key):
        if key not in self.maps:self.maps[key]=np.load(self.folder/(key+'.npy'),mmap_mode='r')
        return self.maps[key]
    def sample(self,p,key='bed',fallback=False):
        x,z=np.moveaxis(np.asarray(p,dtype='f8'),-1,0)
        h=self.map(key)
        if key=='bed':
            args=[z-self.top,x-self.left]
        else:args=[(z+HALF)*.25,(x+HALF)*.25]
        if h.ndim==3:
            return np.stack([map_coordinates(h[:,:,k],args,order=1,mode='nearest')for k in range(h.shape[2])],axis=-1)
        out=map_coordinates(h,args,order=1,cval=np.nan)
        if fallback and not np.isfinite(out).all():
            m=~np.isfinite(out)
            out[m]=self.sample(p[m],'mesa')
        return out
    def grid(self,u,v,step,bare=True):
        """u and v are uniformly spaced local x and z coordinates."""
        y=np.full((len(v),len(u)),np.nan,'f4')
        if step<128:
            i=(u>=-HALF)&(u<=HALF)
            j=(v>=-HALF)&(v<=HALF)
            if i.any() and j.any():
                if step%4==0 and u[0]%4==v[0]%4==0:
                    y[np.ix_(j,i)]=self.map('mesa')[np.ix_((v[j]+HALF)//4,(u[i]+HALF)//4)]
                else:
                    y[np.ix_(j,i)]=self.sample(np.stack(np.meshgrid(u[i],v[j]),axis=-1),'mesa')
            if bare:
                i=(u>=self.left)&(u<=self.right)
                j=(v>=self.top)&(v<=self.bottom)
                if i.any() and j.any():
                    y[np.ix_(j,i)]=self.map('bed')[np.ix_(v[j]-self.top,u[i]-self.left)]
        if not np.isfinite(y).all():
            j,i=np.where(~np.isfinite(y))
            y[j,i]=far((self.e+u[i]).astype('f8'),(self.n-v[j]).astype('f8'))
        return y
    def ortho(self,p,bands=(1,2,3),fallback=True):
        """Sample *just* the captured 60 cm chips. 0 is missing.
        The survey index records half-open spans of chip columns per row.
        """
        p=np.asarray(p,dtype='f8')
        flat=p.reshape(-1,2)
        out=np.zeros((len(flat),len(bands)),dtype='f4')
        e,n=self.en(flat).T
        for file,item in self.inputs('a'):
            part=item['level0']
            west,south,east,north=item['bbox']
            hit=(e>=west)&(n<=north)&(e<east)&(n>south)&(out[:,0]==0)
            if not hit.any() or not part['rows']:continue
            with rio.open(file)as r:
                w,h=part['block']
                valid=set((row,col)for row,a,b in part['rows']for col in range(a,b))
                x=(e-r.transform.c)/r.transform.a-.5
                y=(n-r.transform.f)/r.transform.e-.5
                cols=(x//w).astype('i');rows=(y//h).astype('i')
                for row,col in sorted(valid):
                    pick=hit&(cols==col)&(rows==row)
                    if not pick.any():continue
                    i=col*w;j=row*h
                    mw=min(r.width-i,w+(int((row,col+1) in valid)))
                    mh=min(r.height-j,h+(int((row+1,col)in valid and (mw<=w or(row+1,col+1)in valid))))
                    block=r.read(list(bands),window=Window(i,j,mw,mh))
                    coords=[y[pick]-j,x[pick]-i]
                    out[pick]=np.stack([map_coordinates(channel,coords,order=1,mode='nearest')for channel in block],axis=1)
        hole=(out[:,0]==0)
        if fallback and hole.any():
            out[hole]=self.sample(flat[hole],'tone')[:,np.array(bands)-1]
        return out.reshape((*p.shape[:-1],len(bands)))
    def inputs(self,kind):
        # Use exactly the preflight ordering. A valid return has precedence
        # over NoData even in the overlap of two different project dates.
        for file,record in RASTERS.items():
            if record['kind']==kind and file.startswith(self.name+'/'):
                yield GRIDS/file,record
    def overview(self):
        """Register the 4 m elevation and RGB + near-infrared aerial lattices."""
        size=HALF//2+1
        coords=np.arange(-HALF,HALF+1,4)
        ex,nz=self.e+coords,self.n-coords
        self.folder.mkdir(exist_ok=True,parents=True)
        dem=np.lib.format.open_memmap(self.folder/'mesa.npy','w+','<f4',shape=(size,size))
        opt=np.lib.format.open_memmap(self.folder/'tone.npy','w+','u1',shape=(size,size,4))
        opt[:]=0;dem[:]=np.nan
        for kind in ['h','a']:
            for file,d in self.inputs(kind):
                with rio.open(file,overview_level=1)as r:
                    assert r.crs.to_epsg()==26911
                    assert [r.width,r.height]==d['level2']['size']
                    a=r.read()
                    t=r.transform
                ax=(ex-t.c)/t.a-.5;az=(nz-t.f)/t.e-.5
                ii=np.where((ax>=0)&(ax<a.shape[2]-1))[0]
                jj=np.where((az>=0)&(az<a.shape[1]-1))[0]
                if not len(ii)or not len(jj):continue
                for j in range(0,len(jj),256):
                    rows=jj[j:j+256]
                    points=np.meshgrid(az[rows],ax[ii],indexing='ij')
                    slot=np.ix_(rows,ii)
                    if kind=='h':
                        h=map_coordinates(a[0],points,order=1)
                        dem[slot]=np.where((h>-127)&(h<5000)&~np.isfinite(dem[slot]),h,dem[slot])
                    else:
                        rgba=np.stack([map_coordinates(ch,points,order=1)for ch in a[:4]],axis=-1)
                        assert rgba.shape[-1]==4
                        take=(rgba[:,:,3]>5)&(opt[slot][:,:,3]<6)
                        opt[slot]=np.where(take[:,:,None],rgba,opt[slot])
        for j in range(0,size,96):
            rows=slice(j,j+96)
            # Blend the far survey into the outside band only. Height holes
            # in the inner dataset occur outside the playable region.
            yy=dem[rows]
            west=np.minimum(HALF-abs(coords[rows,None]),HALF-abs(coords)[None,:])
            ii,jj=np.where((west<1100)|~np.isfinite(yy))
            if len(ii):
                h=far(ex[jj].astype('f8'),nz[ii+j].astype('f8'))
                yy[ii,jj]=h+(np.where(np.isfinite(yy[ii,jj]),yy[ii,jj],h)-h)*smooth(0,1100,west[ii,jj])
        opt.flush();dem.flush()
        print(self.code,'regional',float(dem.min()),float(dem.max()),'m',flush=True)
    def bench(self):
        """Fill registered 1 m tiles at pixel centres, then sample each corner once."""
        a,b,c,d=self.frame
        size=(d-b+1,c-a+1)
        raw=np.lib.format.open_memmap(self.folder/'samples.npy','w+','<f4',shape=(size[0]+1,size[1]+1))
        raw[:]=np.nan
        x0=self.e+a-1;y0=self.n-b+1
        for file,item in self.inputs('h'):
            part=item['level0']
            if not part['rows']:continue
            with rio.open(file) as r:
                assert r.crs.to_epsg()==26911 and r.transform.a==1 and r.transform.e==-1
                x=int(round(r.transform.c))-x0
                z=y0-int(round(r.transform.f))
                w,h=part['block']
                for row,l,u in part['rows']:
                    i=max(0,l*w,-x);j=max(0,row*h,-z)
                    end=min(r.width,u*w,raw.shape[1]-x)
                    lower=min(r.height,(row+1)*h,raw.shape[0]-z)
                    if i>=end or j>=lower:continue
                    q=r.read(1,window=Window(i,j,end-i,lower-j))
                    dest=raw[j+z:lower+z,i+x:end+x]
                    take=np.isnan(dest)&(q> -127)&(q<4800)
                    dest[take]=q[take]
        # Recheck every cell of the final game area in the new local frame.
        geom={'type':'Polygon','coordinates':[self.mask.tolist()]}
        a1=Affine(1,0,a-1,0,1,b-1)
        count=0
        for j in range(0,len(raw),256):
            field=raw[j:j+256]
            valid=geometry_mask([geom],field.shape,a1*Affine.translation(0,j),invert=True)
            count+=int(valid.sum())
            missing=valid&~np.isfinite(field)
            if missing.any():raise ValueError((self.name,j,missing.sum(),np.argwhere(missing)[0]))
        out=np.lib.format.open_memmap(self.folder/'bed.npy','w+','<f4',shape=size)
        x=np.arange(a,c+1)
        for j in range(0,size[0],160):
            z=b+np.arange(j,min(size[0],j+160))
            r=raw[j:j+len(z)+1]
            y=(r[:-1,:-1]+r[:-1,1:]+r[1:,:-1]+r[1:,1:])*.25
            edge=np.minimum(np.minimum(x-a,c-x)[None,:],np.minimum(z-b,d-z)[:,None])
            m=(~np.isfinite(y))|(edge<180)
            if m.any():
                jj,ii=np.where(m)
                base=self.sample(np.stack([x[ii],z[jj]],axis=1),'mesa')
                y[m]=base+(np.where(np.isfinite(y[m]),y[m],base)-base)*smooth(1,180,edge[m])
            assert np.isfinite(y).all()
            out[j:j+len(z)]=y
        out.flush()
        print(self.code,'coverage',count,'height range',float(out.min()),float(out.max()),flush=True)

if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('--acquire',action='store_true')
    parser.add_argument('districts',nargs='*')
    args=parser.parse_args()
    horizons(args.acquire)
    with rio.Env(GDAL_CACHEMAX=200<<20):
        for k in (args.districts or REGIONS):
            district=Desert(k)
            district.overview()
            district.bench()

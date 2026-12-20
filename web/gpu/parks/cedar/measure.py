"""Prepare the Cedar Mesa survey. Elevations in metres, positive Z south.

Run from a clean build workspace. Acquiring newer source measurements is
explicit and separate from the ordinary offline game/release build.
"""
import json, sys, os, hashlib, math
from pathlib import Path
from urllib.request import urlopen, Request
import numpy as np
from scipy.ndimage import map_coordinates

from alignment import HERE, RECORDS, FRAME
sys.path[:0]=[str(HERE.parent),str(HERE.parent.parent/'build')]
from grid_reader import Tiff, bind, ptr, g, i
from relief import bulk, Projection
close=bind(g,'GDALClose',None,ptr)
band=bind(g,'GDALGetRasterBand',ptr,ptr,i)
overview=bind(g,'GDALGetOverview',ptr,ptr,i)
width=bind(g,'GDALGetRasterBandXSize',i,ptr)
height=bind(g,'GDALGetRasterBandYSize',i,ptr)
SOURCES=json.loads((RECORDS/'rasters.json').read_text())
CACHE=Path('field/VOGS')
X,Z=-12288,-10240
SX,SZ=26624,24576
E,N,_=FRAME

def acquire():
    for file,row in SOURCES.items():
        target=Path(file)
        if target.exists():continue
        target.parent.mkdir(exist_ok=True,parents=True)
        tmp=target.with_suffix('.download')
        with tmp.open('wb') as out:
            if 'parts' in row:
                out.truncate(row['bytes'])
                for a,b,h in row['parts']:
                    out.seek(a)
                    req=Request(row['url'],headers={'Range':f'bytes={a}-{b-1}'})
                    with urlopen(req,timeout=90) as src:
                        assert src.status==206
                        data=src.read()
                        assert len(data)==b-a and hashlib.sha256(data).hexdigest()==h
                        out.write(data)
            else:
                sha=hashlib.sha256()
                with urlopen(row['url'],timeout=160) as src:
                    while block:=src.read(1<<20):
                        out.write(block);sha.update(block)
                assert sha.hexdigest()==row['sha256'],file
        tmp.rename(target)

def verify():
    for file,r in SOURCES.items():
        with open(file,'rb')as f:
            if 'parts' in r:
                for a,b,h in r['parts']:
                    f.seek(a)
                    assert hashlib.sha256(f.read(b-a)).hexdigest()==h,(file,a)
            else:
                assert hashlib.file_digest(f,'sha256').hexdigest()==r['sha256'],file

def grid():
    """Half-pixel correction once. Keep a 1 m working lattice for cut faces."""
    CACHE.mkdir(exist_ok=True,parents=True)
    out=np.lib.format.open_memmap(CACHE/'bench.npy','w+','<f4',shape=(SZ+1,SX+1))
    out[:]=np.nan
    for key in sorted(SOURCES):
        if not key.startswith('data/1m/'):continue
        t=Tiff(key)
        assert t.gt[1]==1. and t.gt[-1]==-1. and t.w==t.h==10012
        x0=round(t.gt[0])-E-X
        z0=N-round(t.gt[3])-Z
        i0,i1=max(0,6+x0),min(SX+1,x0+10007)
        j0,j1=max(0,6+z0),min(SZ+1,z0+10007)
        if i0>=i1 or j0>=j1:continue
        for j in range(j0,j1,256):
            end=min(j+256,j1)
            a=t.read(i0-x0-1,j-z0-1,i1-i0+1,end-j+1)
            out[j:end,i0:i1]=((a[1:,1:]+a[1:,:-1])+(a[:-1,1:]+a[:-1,:-1]))*.25
        close(t.ds)
        print(key,flush=True)
    # East boundary of B22 is irregular. The play area and the complete
    # driving network must lie within valid cells of the one-metre surface.
    for j in range(0,len(out),320):
        a=out[j:j+320,:]
        assert np.isfinite(a).all(),(j,np.isnan(a).sum())
    out.flush()

def ground():
    return np.load(CACHE/'bench.npy',mmap_mode='r')

def ortho():
    """Read only the quarter-size RGB+NIR overview of 2024 NAIP imagery.

    Multiple tiles can extend past the sloping quad margins. The finest
    imagery is for human review, never a texture on a vertical rock face.
    """
    # World-aligned 4 m lattice, including a halo around the playable roads.
    out=np.lib.format.open_memmap(CACHE/'signature.npy','w+','u1',shape=(SZ//4+1,SX//4+1,4))
    for key in sorted(SOURCES):
        if not key.startswith('data/color/'):continue
        t=Tiff(key)
        for j in range(4):
            t.band=overview(band(t.ds,j+1),1)
            w,h=width(t.band),height(t.band)
            xp=(X+4*np.arange(out.shape[1])+E-t.gt[0])*w/(t.gt[1]*t.w)-.5
            zp=(N-Z-4*np.arange(out.shape[0])-t.gt[3])*h/(t.gt[-1]*t.h)-.5
            left,right=xp.searchsorted([2,w-2])
            top,bottom=zp.searchsorted([2,h-2])
            if left>=right or top>=bottom:continue
            a=t.read(0,0,w,h)
            for k in range(top,bottom,256):
                stop=min(bottom,k+256)
                xx=np.broadcast_arrays(zp[k:stop,None],xp[None,left:right])
                out[k:stop,left:right,j]=np.nan_to_num(map_coordinates(a,xx,order=1)).clip(0,255)
        close(t.ds)
    out.flush()

def heights(p):
    return map_coordinates(ground(),[p[...,1]-Z,p[...,0]-X],order=1,mode='constant',cval=np.nan)

class Region:
    def __init__(self):
        self.proj=Projection(26912)
        self.ds={path:Tiff(path)for path in SOURCES if path.startswith('data/1s/')}
        self.bench=ground()
    def survey(self,x,z,w,h,step):
        """Use official terrain to the horizon. Blend outwards only in the
        outermost kilometre of the local field, outside all driving surfaces.
        """
        u,v=x+np.arange(w)*step,z+np.arange(h)*step
        ex=np.minimum(u-X,X+SX-u)
        ez=np.minimum(v-Z,Z+SZ-v)
        strength=np.minimum(ez[:,None],ex[None,:]).astype('f4')/960
        local=self.bench[np.ix_((v-Z).clip(0,SZ),(u-X).clip(0,SX))]
        if strength.min()>=1:return local
        lon,lat=np.meshgrid(u.astype('f8')+E,N-v.astype('f8'))
        n=bulk(self.proj.ctx,-1,lon.ctypes.data,8,lon.size,lat.ctypes.data,8,lat.size,None,0,0,None,0,0)
        assert n==lon.size
        y=np.full_like(lon,np.nan,dtype='f4')
        for file,t in self.ds.items():
            west=round(t.gt[0]);north=round(t.gt[3])
            m=(lon>=west)&(lon<west+1)&(lat>north-1)&(lat<=north)
            if not m.any():continue
            a=(lon[m]-t.gt[0])/t.gt[1]-.5;b=(lat[m]-t.gt[3])/t.gt[5]-.5
            i,j=math.floor(a.min()),math.floor(b.min())
            buf=t.read(i,j,2+math.floor(a.max())-i,2+math.floor(b.max())-j)
            y[m]=map_coordinates(buf,[b-j,a-i],order=1)
        assert np.isfinite(y).all(),(x,z,step,np.isnan(y).sum())
        return y+(local-y)*strength.clip(0,1)

if __name__=='__main__':
    if '--acquire' in sys.argv:acquire()
    verify()
    if '--cover' not in sys.argv:grid()
    ortho()

"""40 m mountain colours beyond the 10 m play sheets.

Contains modified Copernicus Sentinel data (2025 and 2026). Preserve the
observed channels, including gaps, for review. Neither water nor the sky
mask in these products is a collision or track boundary.
"""
import argparse
from pathlib import Path
import numpy as np
from pyproj import Transformer
import rasterio as rio
from rasterio.transform import from_origin
from scipy.ndimage import binary_dilation

from paths import read, digest, write

KEYS = ('20260928KB','20260928KC','20251212KB','20251212KC','20260126KB')
BOX = [214980,2100020,302020,2215220]
H,W = 2880,2176


def load(cache,key,reg):
    def band(name):
        entry=reg[key+name]
        with rio.open(cache/entry['file']) as src:
            if (not entry['boa_offset_applied'] or src.crs.to_epsg()!=32605
                    or list(src.bounds)!=entry['bounds'] or src.res!=(40,40)):
                raise ValueError('Check overview '+key+name)
            return src.read()
    rgb=band('visual')
    red=band('red')[0].astype('f')
    nir=band('nir')[0].astype('f')
    cls=band('scl')[0]
    if red.shape!=nir.shape or red.shape!=cls.shape or rgb.shape!=(3,*red.shape):
        raise ValueError(key+' coverage mismatch')
    # Reject clouds, shadows, and uncertain bright/white cells. The young
    # basalt can read as dark or water. Retain dark colours, then let the
    # topographic model decide which side of the shore they are on.
    haze=(cls==3)|(cls>=8)|(cls==1)|(rgb.min(0)>146)
    ok=(~binary_dilation(haze,iterations=2)) & (cls>=2) & ((red+nir)>40)
    clear=ok&(rgb[0]>8)&(rgb[0]<200)
    corr=np.corrcoef(red[clear],rgb[0][clear])[0,1]
    if corr<.98:raise ValueError('Check red vs colour registration',key,corr)
    ndvi=(nir-red)/np.maximum(1,nir+red)
    ndvi[cls==6]=0
    greenness=np.rint(255*np.clip(ndvi,0,1)).astype('uint8')
    return np.concatenate([rgb,greenness[None]]),ok,round(float(corr),4)


def aligned(cache,key,reg):
    bands,ok,corr=load(cache,key,reg)
    west,south,east,north=reg[key+'visual']['bounds']
    if west!=BOX[0] or east!=BOX[2] or bands.shape[2]!=W:
        raise ValueError('East-west registration')
    dz=(BOX[3]-north)/40
    if key.endswith('KC'):
        # The grid northings differ by 99,020 m. A centre on one sheet
        # falls on the boundary of two rows on the other. Average both
        # measurements only where both are supported.
        if dz!=-15.5:raise ValueError('Unexpected KC alignment')
        bands=((bands[:,15:-1].astype('uint16')+bands[:,16:]+1)//2).astype('uint8')
        ok=ok[15:-1]&ok[16:]
        section=slice(0,len(ok))
    else:
        if dz!=380 or south!=BOX[1]:raise ValueError('Unexpected KB alignment')
        section=slice(380,H)
    return bands,ok,section,corr


def join(samples):
    a,ok,south,_=samples[KEYS[0]]
    b,usable,north,_=samples[KEYS[1]]
    length=north.stop-south.start
    good=(usable[-length:]&ok[:length])
    red1=a[0,:length].astype('f')
    red2=b[0,-length:].astype('f')
    valid=good&(red1>10)&(red1<172)&(red2>10)&(red2<172)
    valid[:5]=False
    valid[-5:]=False
    corr=[np.corrcoef(red1[valid],np.roll(red2,n,axis=0)[valid])[0,1] for n in (-5,0,5)]
    if corr[1]<.93 or corr[1]<max(corr[0],corr[2])+.018:
        raise ValueError('Northern seam',corr)
    return dict(cells=int(valid.sum()),red_correlation_at_minus200_zero_plus200_m=np.round(corr,4).tolist())


def reduce(cache,folder):
    reg=read('data/register.json')
    samples={key:aligned(cache,key,reg) for key in KEYS}
    overlap=join(samples)
    data=np.zeros((5,H,W),'uint8')
    correlations={}
    for slot,key in enumerate(KEYS,1):
        bands,ok,section,corr=samples[key]
        frame=data[:,section]
        select=(frame[4]==0)&ok
        frame[:4,select]=bands[:,select]
        frame[4,select]=slot
        correlations[key]=corr
    counts=np.bincount(data[4].ravel(),minlength=len(KEYS)+1).tolist()
    shift=Transformer.from_crs(32605,26905,always_xy=True)
    delta=np.array([np.subtract(shift.transform(x,y),(x,y)) for x in BOX[::2] for y in BOX[1::2]])
    centre=delta.mean(0)
    if np.max(abs(delta-centre))>.03:raise ValueError('Use a variable CRS correction')
    folder.mkdir(exist_ok=True,parents=True)
    output=folder/'Flanks.tif'
    with rio.open(output,'w',driver='GTiff',count=5,width=W,height=H,dtype='uint8',crs=32605,
                  transform=from_origin(BOX[0],BOX[3],40,40),photometric='RGB',interleave='band',
                  predictor=2,tiled=True,compress='deflate') as dst:
        dst.write(data)
        dst.descriptions=('Red','Green','Blue','Positive NDVI × 255','Source or 0 if unavailable')
    write(folder/'flanks.json',dict(bounds=BOX,crs=32605,to_26905_m=centre.round(6).tolist(),pitch=40,
          keys=KEYS,missing_then_used=counts,sha256=digest(output),
          red_correlations=correlations,overlap=overlap))
    print('Far slopes',counts,overlap)


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('destination',type=Path)
    args=cli.parse_args()
    reduce(args.cache,args.destination)

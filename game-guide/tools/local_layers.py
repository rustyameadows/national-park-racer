"""Derive the Game Guide's regional maps from the saved NAIP and 3DEP surveys.
Every image is north up. Bounds lie on outer pixel edges. The elevation
rasters store posts. Resample at pixel centres before shading. Leave
offshore imagery gaps a labelled neutral grey without inventing coverage.
"""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image
import rasterio as rio
from scipy.ndimage import map_coordinates

ROOT=Path(__file__).resolve().parents[2]/'geography/fieldwork'
def read(p):return json.loads(p.read_text())
def digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()

def path(base,record):
    p=base/record['file']
    if digest(p)!=record['sha256']:raise ValueError('Changed source '+str(p))
    return p

def write(out,key,rgb,box,pitch,inputs):
    w,s,e,n=box
    h,l,c=rgb.shape
    assert l*pitch==e-w and h*pitch==n-s and c==3
    p=out/(key+'.webp')
    Image.fromarray(rgb).save(p,quality=92,method=5)
    return dict(file=p.name,bounds=box,pitch=pitch,shape=[h,l],
                sources=[str(f.relative_to(out.parent)) for f in inputs],sha256=digest(p))

def relief(study,out,key,sheet,extra):
    root=study/'terrain'
    inputs=read(root/(key+'.json'))
    coarse=path(root,inputs['skyline'])
    base=path(root,inputs['regional'])
    with rio.open(base) as ds:
        e0,n0=ds.xy(ds.height//2,ds.width//2)
    left,bottom,right,top=map(int,[e0-8192,n0-8192,e0+8192,n0+8192])
    for box in [sheet,*extra]:
        left=min(left,box[0]//16*16)
        bottom=min(bottom,box[1]//16*16)
        right=max(right,((box[2]+15)//16)*16)
        top=max(top,((box[3]+15)//16)*16)
    right=left+((right-left+15)//16)*16
    top=bottom+((top-bottom+15)//16)*16
    y,x=np.mgrid[top-8:bottom:-16,left+8:right:16]
    heights=np.full(x.shape,np.nan,'f')
    for file in (coarse,base):
        with rio.open(file) as ds:
            a=ds.read(1).astype('f')
            a[a==-32768]=np.nan
            a*=ds.scales[0]
            transform=ds.transform
            u=(x-transform.c)/transform.a-.5
            v=(y-transform.f)/transform.e-.5
            z=map_coordinates(a,[v,u],order=1,mode='constant',cval=np.nan)
            heights=np.where(np.isfinite(z),z,heights)
    if not np.isfinite(heights).all():raise ValueError('No height for a corner of '+key)
    south,east=np.gradient(heights,16.)
    normal=(.5*east+.5*south+.7071)/np.sqrt(1+east**2+south**2)
    lum=np.clip(160+193*(normal-.7071)+.035*(heights-np.median(heights)),27,242)
    rgb=np.repeat(lum.astype('u1')[:,:,None],3,axis=2)
    return write(out,key+'-relief',rgb,[left,bottom,right,top],16,[base,coarse])

def build(study):
    out=study/'maps'
    out.mkdir(exist_ok=True)
    records=read(study/'imagery/register.json')['sheets']
    groups={}
    layers={}
    for k,row in records.items():
        if not row['file'].endswith('.tif'):continue
        a=path(study/'imagery',row)
        with rio.open(a) as ds:
            assert list(ds.bounds)==row['bounds'] and ds.res==(row['pitch'],)*2
            assert ds.crs.to_string()==row['crs']
            pixels=ds.read()
        valid=pixels.max(axis=0)>0
        rgb=pixels[:3].transpose(1,2,0).copy()
        rgb[~valid]=[217,221,219]
        layers[k]=write(out,k,rgb,row['bounds'],row['pitch'],[a])
        layers[k]['masked']=int((~valid).sum())
        groups.setdefault(k[:3],[]).append(row['bounds'])
        print(k,layers[k]['masked'],flush=True)
    for key,boxes in groups.items():
        if (study/'terrain'/(key+'.json')).exists():
            layers[key+'-relief']=relief(study,out,key,boxes[0],boxes[1:])
    (out/'layers.json').write_text(json.dumps(layers,indent=2)+'\n')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('trip',choices=('pacific-passage','high-sierra'))
    build(ROOT/parser.parse_args().trip)

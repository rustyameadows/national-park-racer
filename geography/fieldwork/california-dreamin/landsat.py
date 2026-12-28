"""USGS Landsat 8–9 Collection 2 surface reflectance outside the aerial strips."""
from pathlib import Path
from urllib.parse import urlsplit,parse_qs
import argparse
import numpy as np
import rasterio
from inventory import record
from paths import CRS, ORIGINS, LOCAL, HERE, write, digest

SOURCE='USGS Landsat Collection 2 Level 2, via Microsoft Planetary Computer'
BANDS=['red','green','blue','nir08','qa_pixel','qa_radsat']
def build(cache,out):
    out.mkdir(parents=True,exist_ok=True)
    result=dict(source=SOURCE,description='2024. First usable sample in listed order. Stored zero means masked. UTM 30 m. Reflectance = value × 0.0000275 − 0.2.',
        science='https://www.usgs.gov/landsat-missions/landsat-collection-2-level-2-science-products',
        quality='https://www.usgs.gov/landsat-missions/landsat-collection-2-quality-assessment-bands',
        calibration='https://www.usgs.gov/faqs/how-do-i-use-a-scale-factor-landsat-level-2-science-products',
        inputs={},fields={})
    for k in CRS:
        path=out/('landsat-'+k+'.tif')
        base=None;order=[]
        for i in ([1,0] if k=='leo' else [0,1]):
            stem='landsat-'+k+str(i)
            row=record(cache,stem+'.tif',SOURCE)
            q=parse_qs(urlsplit(row['url']).query)
            row['scene']=q['item'][0]
            assert q['assets']==BANDS and q['collection']==['landsat-c2-l2']
            assert row['scene'].split('_')[3].startswith('2024')
            with rasterio.open(cache/row['file']) as ds:
                assert ds.crs.to_epsg()==CRS[k] and ds.res==(30,30) and ds.count==7
                data=ds.read()
                valid=((data[4]&63)==0)&((data[5]&30)==0)&(data[6]>0)&(data[:4].min(axis=0)>0)
                if base is None:
                    x,y,_=ORIGINS[k];l,t,r,b=LOCAL[k]
                    a,u,c,v=ds.bounds
                    assert a<=x+l-30 and c>=x+r+30 and u<=y-b-30 and v>=y-t+30
                    frame=ds.transform
                    base=np.zeros_like(data[:4])
                assert ds.transform==frame and ds.shape==base.shape[1:]
                take=valid&(base[0]==0)
                row.update(valid=int(valid.sum()),used=int(take.sum()))
                result['inputs'][stem]=row
                base[:,take]=data[:4,take]
                order.append(stem)
        with rasterio.open(path,'w',driver='GTiff',width=base.shape[2],height=base.shape[1],count=4,
                 transform=frame,crs=CRS[k],dtype='uint16',nodata=0,tiled=True,blockxsize=256,blockysize=256,
                 compress='DEFLATE',predictor=2) as ds:
            ds.write(base)
            for j,name in enumerate(BANDS[:4],1):ds.set_band_description(j,name)
        ok=base[0]>0
        assert ok.mean()>.975
        print(k,'observed',ok.sum(),'masked',int((~ok).sum()))
        result['fields'][k]=dict(file=path.name,bytes=path.stat().st_size,sha256=digest(path),
                order=order,crs=CRS[k],shape=list(ok.shape),valid=int(ok.sum()),masked=int((~ok).sum()))
    write(out/'orbits.json',result)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('--output',type=Path,default=HERE/'imagery')
    args=p.parse_args()
    build(args.cache,args.output)

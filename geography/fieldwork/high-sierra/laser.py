"""Giant Forest. USGS 3DEP airborne returns registered to the local metre terrain.

The canopy and ground heights are measurements. A fitted upright stem is a
hypothesis. Keep the point subsets for the named sites separate from the
crown inventory and retain lower vegetation rather than labelling it trunk.
"""
import argparse,json
from pathlib import Path
import laspy
import numpy as np
import rasterio as rio
from scipy.ndimage import map_coordinates,maximum_filter,gaussian_filter
from scipy.spatial import cKDTree
from inventory import record
from paths import DATA,TERRAIN,read,write,digest

SURVEYS={
 'LA4246':('672466b3d34e4f57573ed8a2','Tunnel Log and Crescent Meadow Road'),
 'LA4146':('67248e58d34e4f57573efbe9','Moro Rock Road and the approach to the loop'),
 'LA4147':('67246bcdd34e4f57573edc82','Museum approach, Auto Log and Big Trees Trail'),
 'LA4148':('6724af53d34e4f57573f18a7','Giant Forest Museum and Round Meadow'),
 'LA4349':('67242a2bd34e4f57573e92bc','General Sherman Tree and Congress Trail')}
# Positions of detail windows, in metres. Keep the upper surface and the
# flared roots. Scale comes from LAS centimetres and 1 m ground posts.
DETAILS={
 'LA4246':('tunnel',342361,4046668,26,46,-1.,10.),
 'LA4349':('sherman',343288,4049878,62,64,.24,94.),
 'LA4148':('museum',341281,4048075,78,72,.9,96.)}
OUTPUT=TERRAIN/'trees'

def acquire(cache,name):
    source,subject=SURVEYS[name]
    profile=record(cache,name+'.laz','USGS 3DEP • CA Sierra Nevada B22 • 11S'+name)
    profile.update(sourceId=source,catalogue='https://www.sciencebase.gov/catalog/item/'+source,subject=subject)
    if not profile['url'].endswith('11S'+name+'.laz'):raise ValueError(profile['url'])
    E=300000+1000*int(name[2:4]);N=4000000+1000*int(name[4:6])
    elev=read('data/elevation.json')['x34y405']
    if digest(cache/elev['file'])!=elev['sha256']:raise ValueError('Changed ground raster')
    with rio.open(cache/elev['file']) as ds:
        window=ds.window(E-4,N-4,E+1004,N+1004)
        matrix=ds.window_transform(window)
        h=ds.read(1,window=window)
    category=np.zeros(256,'<i8')
    top=np.zeros(1000*1000,'<u2')
    tally=np.zeros(1000*1000,'<i4')
    # Use one bit for each 1.25 m band above knee height at 25 cm resolution.
    wood=np.zeros(4000*4000,'<u2')
    evidence=[]
    with laspy.open(cache/profile['file']) as scan:
        meta=scan.header
        if not np.allclose(meta.scales,.01) or np.any(meta.offsets):raise ValueError('LAS coordinates')
        count=meta.point_count
        crs=meta.parse_crs()
        if not crs.is_compound or 'UTM zone 11N' not in crs.name or 'NAVD88' not in crs.name:
            raise ValueError(str(crs)[:155])
        for part in scan.chunk_iterator(750000):
            kind=np.asarray(part.classification)
            category+=np.bincount(kind,minlength=256)
            keep=(kind==1)|(kind==2)
            x=part.X[keep]-E*100;y=part.Y[keep]-N*100;z=part.Z[keep]
            assert x.min()>=0 and x.max()<100000 and y.min()>=0 and y.max()<100000
            b=(matrix.f-N-y*.01)/-matrix.e-.5
            a=(E+x*.01-matrix.c)/matrix.a-.5
            floor=map_coordinates(h,[b,a],order=1)
            if not np.all((floor>550)&(floor<2400)):raise ValueError('Terrain void')
            dh=z*.01-floor
            clean=(dh>=-1.)&(dh<96.)
            ix=x//100+1000*(y//100)
            np.add.at(tally,ix[clean],1)
            np.maximum.at(top,ix[clean],np.maximum(0,np.rint(dh[clean]*10)).astype('<u2'))
            ok=(dh>=1.25)&(dh<21.25)
            slot=(x[ok]//25+4000*(y[ok]//25))
            band=np.left_shift(1,((dh[ok]-1.25)/1.25).astype('i')).astype('<u2')
            np.bitwise_or.at(wood,slot,band)
            if name in DETAILS:
                tag,e,n,w,d,low,high=DETAILS[name]
                ax=x-(e-E)*100;ay=y-(n-N)*100
                mask=(abs(ax)<w*100)&(abs(ay)<d*100)&(dh>=low)&(dh<high)
                # Point offsets in cm, absolute vertical origin 1950 m.
                if mask.any():
                    rows=np.column_stack((ax[mask],ay[mask],z[mask]-195000,np.rint(dh[mask]*100),kind[keep][mask]))
                    assert abs(rows).max()<32767
                    evidence.append(rows.astype('<i2'))
    assert category.sum()==count
    packed=wood.nonzero()[0]
    columns=np.column_stack([packed%4000,packed//4000,wood[packed]]).astype('<u2')
    p=OUTPUT/(name+'.npz')
    detail=np.vstack(evidence) if evidence else np.empty((0,5),'<i2')
    np.savez_compressed(p,columns=columns,canopy=top.reshape(1000,1000),detail=detail,
                         counts=np.minimum(tally,255).reshape(1000,1000).astype('u1'))
    stats=dict(file='trees/'+p.name,sha256=digest(p),bytes=p.stat().st_size,records=int(count),crs=crs.name,
            classes={str(i):int(k) for i,k in enumerate(category) if k},
            columnCount=int(len(packed)),cellsWithData=int(np.sum(tally>0)),accepted=int(tally.sum()),origin=[E,N],
            detailWindow=DETAILS.get(name),detailPoints=len(detail))
    print(name,count,stats['accepted'],len(packed),len(detail),p.stat().st_size,flush=True)
    return profile,stats

def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('--only',nargs='+',choices=SURVEYS)
    a=cli.parse_args()
    OUTPUT.mkdir(exist_ok=True)
    if a.only and (DATA/'laser.json').is_file():result=read('data/laser.json')
    else:
        result=dict(register={},surveys={},
          cells='Row north, column east. Each cell covers 1 square metre. Canopy is maximum observed height above ground in decimetres. Counts cap at 255. No measurements in cells with zero count.',
          columns='Quarter-metre x,y from the southwest tile corner plus a 16-bit observed occupancy mask at 1.25 m steps from 1.25 to 21.25 m above ground.',
          detail='Window tag, easting, northing, half width, half depth and height range in metres. Per point dE, dN, elevation relative to 1950 m NAVD88, height above ground in centimetres and LAS classification.',
          rules='Use class 1 and 2 only. Clip observations below -1 or above 96 m relative to the matching USGS bare earth raster x34y405. Vegetation and historic structures cannot be separated from height alone.')
    for k in a.only or SURVEYS:
        result['register'][k],result['surveys'][k]=acquire(a.cache,k)
        for field in ('register','surveys'):
            result[field]={n:result[field][n] for n in SURVEYS if n in result[field]}
        write(DATA/'laser.json',result)

if __name__=='__main__':main()

"""Preserve the measured scar of Puʻupuaʻi and the bowl of Puhimau.

Rebuild the small, bare-earth insets without ever rasterising tree crowns
into a cliff. The 2019 cloud WKT says NAD83(CORS96), UTM Zone 5N, metres,
GEOID12B. At our metre resolution we use the UTM ordinates as recorded.
Do not transfer the files' NAVD88 label to an island tide or ocean level.
Keep these away from the younger survey of the changing main caldera.
"""
import argparse
from pathlib import Path

import numpy as np
import rasterio as rio
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

from paths import ROOT, read, write, digest
from landform import smooth, layer, lookup

AREAS = {
    'Iki': ([263000,2147500,264000,2148500], '26301475 26301480 26351475 26351480'),
    'Puhimau': ([263500,2145500,264000,2146000], '26351455')
}
EMPTY = -32768
SCALE = .05


def ground(path,bounds,counts,heights):
    """Integer centimetre sums make the result independent of chunk size."""
    import laspy
    total=0
    west,south,east,north=bounds
    with laspy.open(path) as cloud:
        header=cloud.header
        if not np.allclose(header.scales,.01) or np.any(header.offsets):
            raise ValueError(path.name+' unexpected units')
        metadata=next((v.record_data_bytes().lower() for v in header.vlrs
                       if v.description=='OGC WKT Coordinate System'),b'')
        if b'nad_1983_cors96_utm_zone_5n' not in metadata or b'geoid12b' not in metadata:
            raise ValueError(path.name+' missing projection')
        for batch in cloud.chunk_iterator(1000000):
            use=(np.asarray(batch.classification)==2)&~np.asarray(batch.withheld,dtype=bool)
            col=batch.X[use]//100-west
            row=north-1-batch.Y[use]//100
            # Several tiles include points exactly on the south or east
            # boundary. Use half-open metre cells, not a per-tile clamp.
            inside=(col>=0)&(row>=0)&(col<east-west)&(row<north-south)
            if not np.all(inside):
                col=col[inside]
                row=row[inside]
            np.add.at(counts,(row,col),1)
            np.add.at(heights,(row,col),batch.Z[use][inside])
            total+=len(row)
    if total==0:raise ValueError(path.name+' no ground')
    return dict(read=header.point_count,used=total)


def reduce(cache,output):
    from restore import compare
    sources=read('data/register.json')
    output.mkdir(parents=True,exist_ok=True)
    data={}
    for name,(bounds,codes) in AREAS.items():
        west,south,east,north=bounds
        shape=north-south,east-west
        count=np.zeros(shape,'i4')
        total=np.zeros(shape,'i8')
        returns={}
        for code in codes.split():
            key='cloud'+code
            info=sources[key]
            path=cache/info['file']
            compare(path,info)
            returns[key]=ground(path,bounds,count,total)
        live=count>0
        values=np.empty(shape,'i2')
        values.fill(EMPTY)
        metres=total[live]/(100.*count[live])
        if metres.min()<900 or metres.max()>1300:raise ValueError(name+' range')
        values[live]=np.rint(metres/SCALE).astype('i2')
        file=output/(name+'.tif')
        with rio.open(file,'w',driver='GTiff',width=shape[1],height=shape[0],
                      count=1,dtype='int16',nodata=EMPTY,crs='EPSG:26905',
                      transform=rio.transform.from_origin(west,north,1,1),compress='deflate',
                      predictor=2) as target:
            target.scales=(SCALE,)
            target.write(values,1)
        # Compare independent elevations at low gradients. A cliff filtered
        # to ten metres is expected to disagree near a sharp lip.
        h,_,_=support(values)
        dz,dx=np.gradient(gaussian_filter(h,3.))
        row,col=np.nonzero(live&(np.hypot(dx,dz)<.12))
        ref=lookup('volcano',layer('volcano')[0],west+col+.5,north-row-.5)
        residual=h[row,col]-ref
        # Recheck the earlier, independently chosen camera target. The
        # intended subject can sit higher than the actual ground surface.
        code,label=('HAVO','Kīlauea Iki Overlook') if name=='Iki' else ('COCR','Puhimau')
        point=read('profiles/sightlines.json')[code][label]['target'][:2]
        x,y=np.array(point,dtype=float)[:,None]
        if not west<x[0]<east or not south<y[0]<north:
            raise ValueError(name+' camera subject off tile')
        old=float(lookup('volcano',layer('volcano')[0],x,y)[0])
        dh=float(np.median(residual))
        elevation=float(sample(h,bounds,x,y)[0])
        present=float(sample(live.astype('f'),bounds,x,y)[0])
        subject=dict(key=label,centre=point,coverage=round(present,3),
                     regional=round(old,2),lidar=round(elevation,2) if present==1 else None,
                     registered=round(elevation-dh,2) if present==1 else None)
        data[name]=dict(bounds=bounds,pitch=1,scale=SCALE,sha256=digest(file),subject=subject,
                        returns=returns,valid_m2=int(live.sum()),sample_m2=len(ref),
                        p05_50_95_vs_regional_m=np.percentile(residual,[5,50,95]).round(3).tolist(),
                        low_high_m=[round(float(v),2) for v in (metres.min(),metres.max())])
        print(name,data[name],flush=True)
    write(output/'surfaces.json',data)


def support(values):
    """Nearest only for derivatives. Blend out gaps and the outer edge."""
    missing=values==EMPTY
    gap,idx=distance_transform_edt(missing,return_indices=True)
    h=values[tuple(idx)].astype('f')*SCALE
    row,col=np.ogrid[:len(h),:h.shape[1]]
    edge=np.minimum(np.minimum(row,len(h)-1-row),np.minimum(col,h.shape[1]-1-col))
    weight=smooth(0.,36.,edge)*smooth(7.,2.,gap)
    return h,weight.astype('f'),~missing


def sample(array,bounds,e,n):
    return map_coordinates(array,[bounds[3]-n-.5,e-bounds[0]-.5],order=1,mode='nearest')


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('output',type=Path)
    args=cli.parse_args()
    dst=args.output.resolve()
    if dst==ROOT or ROOT in dst.parents or (dst.exists() and any(dst.iterdir())):
        cli.error('Use an empty directory outside the checkout.')
    reduce(args.cache,dst)

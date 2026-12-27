"""Freeze the observed inputs for travel and the road book. The raw cache stays outside Git."""
from pathlib import Path
import json
import zipfile
import numpy as np
import rasterio as rio
from rasterio.warp import reproject, Resampling
from rasterio.transform import from_origin
from paths import digest, write, PLANS, assemble, LL

# North-up. A grid point denotes a pixel centre, never the corner.
GRIDS={
 # name, (west,south,east,north), pitch, inputs in increasing priority
 'island':([215000,2100000,317400,2215200],64,['sky']),
 'rain':([273000,2195000,280200,2199700],10,['sky']),
 'ascent':([275000,2195800,279200,2199000],2,['ax27y220']),
 'bay':([281800,2181400,284400,2183550],1,['bx28y219']),
 'volcano':([256000,2131000,282000,2152200],10,['sky']),
 'collapse':([259200,2146498,262180,2148758],2,['kil20260423']),
 'cliffs':([272000,2132000,281000,2137600],4,['ax27y214','ax28y214','bx27y214']),
 'edge':([278700,2134250,280400,2135500],1,['ax27y214','ax28y214','bx27y214']),
 'shore':([262000,2129700,275200,2133000],10,['sky'])
}
S2={
 'Rainforest':('20260928',[273000,2195000,280000,2199500]),
 'Bay':('20251212',[279500,2179000,286000,2186000]),
 'Summit':('20260928',[257000,2144000,266500,2153000]),
 'Descent':('20251212',[262000,2131000,281500,2148000]),
 'Uplands':('20260928',[269500,2174000,280500,2191000]),
 'Shore':('20251212',[262000,2129700,275200,2133000]),
}
VECTORS={
 'akaIn16':{38},'hilhyd12':{1930343},'hilTr6':{5401},'coc32':{37108814},
 'akaname7':{358488,359848},'hilname5':{358735,1905599},'hilname7':{364625,1905463,1905385},
 'rimname5':{361219,358963,361216,1853032,2830226},'cocname5':{361903,363502,359241,1847271,362076,1853064},
}
for key,ids in PLANS.values():VECTORS.setdefault(key,set()).update(map(abs,ids))


def snapshot(cache,folder):
    parts={}
    for key,ids in VECTORS.items():
        selected=set()
        for f in json.loads((cache/(key+'.json')).read_text())['features']:
            ps={k.lower():v for k,v in f['properties'].items()}
            code=ps.get('gaz_id',f['id'])
            if code not in ids:continue
            selected.add(code)
            name=key+'/'+str(code)
            retain={'objectid','permanent_identifier','source_featureid','source_datasetid','source_datadesc','source_originator',
                    'name','state_route','tnmfrc','mtfcc_code','fullname','class','remarks','statertenm','last_edited_date',
                    'route_id','bmp','emp','gaz_id','gaz_name','gaz_featureclass','gnis_name','gnis_id','fdate','permanentidentifier',
                    'sourcefeatureid','sourcedatasetid','sourcedatadesc','sourceeditdate','trailsurface','access','bicycle','motorcycle','facility_type_t','through_lanes','managedby','ftype','flowdir'}
            attrs={k:v for k,v in ps.items() if k in retain and v is not None and str(v).strip()}
            parts[name]=dict(type='Feature',id=name,properties=attrs,geometry=f['geometry'])
        if selected!=ids:raise ValueError((key,ids-selected))
    geom,joins=assemble(parts)
    assert all(x.is_simple for x in geom.values())
    for name in ('garden','outer','baycheck','iki','falls'):
        assert geom[name].is_ring
    (folder/'features.geojson').write_text(json.dumps(dict(type='FeatureCollection',features=list(parts.values())),ensure_ascii=False,separators=(',',':'))+'\n')
    write(folder/'assembly.json',joins)
    print(len(parts),'source features and',len(geom),'assemblies')


def source(cache,key):
    if key.startswith('kil') or key=='h23':
        archive=cache/(key+'.zip')
        with zipfile.ZipFile(archive) as z:
            t,=[k for k in z.namelist() if k.endswith('.tif')]
        return rio.open('zip://'+str(archive)+'!'+t)
    return rio.open(cache/(key+'.tif'))


def project(cache,key,bounds,pitch):
    w,s,e,n=bounds
    out=np.full(((n-s)//pitch,(e-w)//pitch),np.nan,'f')
    with source(cache,key) as src:
        # No height transformation. Orthometric inputs are already in metres.
        reproject(rio.band(src,1),out,dst_transform=from_origin(w,n,pitch,pitch),
                  dst_crs='EPSG:26905',dst_nodata=np.nan,src_nodata=src.nodata,
                  resampling=Resampling.bilinear,num_threads=2)
    return out


def reduce(cache,folder):
    grids={}
    for name,(b,pitch,keys) in GRIDS.items():
        counts={}; pair={}
        h=None
        for key in keys:
            data=project(cache,key,b,pitch)
            valid=np.isfinite(data)
            if h is None:h=np.full_like(data,np.nan)
            overlap=valid&np.isfinite(h)
            if overlap.any():
                dh=data[overlap]-h[overlap]
                pair[key]=dict(count=len(dh),p05_50_95=np.percentile(dh,[5,50,95]).round(3).tolist())
            h[valid]=data[valid]
            counts[key]=int(valid.sum())
        valid=np.isfinite(h)
        assert valid.any()
        if name in ('rain','volcano'):assert valid.all()
        scale=.2 if name=='island' else .1
        assert np.nanmax(np.abs(h))<32767*scale
        data=np.where(valid,np.rint(h/scale),-32768).astype('<i2')
        file=folder/(name+'.tif')
        with rio.open(file,'w',driver='GTiff',width=h.shape[1],height=h.shape[0],count=1,
                      dtype='int16',nodata=-32768,compress='deflate',predictor=2,tiled=True,
                      crs='EPSG:26905',transform=from_origin(b[0],b[3],pitch,pitch)) as out:
            out.scales=(scale,)
            out.set_band_unit(1,'m')
            out.write(data,1)
        with rio.open(file) as src:
            assert np.array_equal(src.read(1),data) and src.scales[0]==scale and list(src.bounds)==b
        grids[name]=dict(bounds=b,pitch=pitch,height_unit=scale,priority=keys,cells=int(h.size),
                         valid=int(valid.sum()),source_cells=counts,overlap_m=pair,sha256=digest(file))
        print(name,counts,int(valid.sum()),'of',h.size,file.stat().st_size,flush=True)
    write(folder/'grids.json',grids)


def compare(cache,folder):
    # A time series at fixed grid coordinates. Do not treat the GNIS label
    # as the deepest point or average three very different eruptive phases.
    points=np.array([[260198,2147411],[259850,2147700],[260580,2147922],[261005,2148005]])
    table=[]
    for k in ['sky','h23','kil20251209','kil20260423']:
        with source(cache,k) as s:
            p=points if k!='sky' else np.array(LL.transform(*points.T)).T
            samples=[round(float(h[0]),2) if h[0]!=s.nodata else None for h in s.sample(p)]
            table.append(dict(key=k,grid=list(s.shape),pixels_m=list(s.res) if k!='sky' else None,samples_m=samples))
    write(folder/'summit.json',dict(points=points.tolist(),comparison=table))


def images(cache,folder):
    inventory={}
    for key,(date,b) in S2.items():
        file=cache/(date+key+'.tif')
        with rio.open(file) as ds:
            assert list(ds.bounds)==b and ds.crs.to_epsg()==32605
            a=ds.read()
            dst=folder/(key+'.tif')
            with rio.open(dst,'w',driver='GTiff',count=3,width=ds.width,height=ds.height,crs=ds.crs,
                          transform=ds.transform,dtype='uint8',compress='deflate',predictor=2) as out:
                out.write(a)
        inventory[key]=dict(date=date,bounds=b,pitch=10,crs=32605,sha256=digest(dst))
    write(folder/'satellite.json',inventory)


def rebuild(cache,dst):
    for k in ('data','terrain','imagery'):(dst/k).mkdir(exist_ok=True,parents=True)
    snapshot(cache,dst/'data')
    reduce(cache,dst/'terrain')
    compare(cache,dst/'terrain')
    images(cache,dst/'imagery')


if __name__=='__main__':
    import argparse
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('output',type=Path)
    args=cli.parse_args()
    if args.output.exists() and any(args.output.iterdir()):cli.error('Choose an empty directory.')
    rebuild(args.cache.resolve(),args.output.resolve())

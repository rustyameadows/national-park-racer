#!/usr/bin/env python3
"""Replay a registered source into a new external cache. Never publish the cache."""
import argparse
from pathlib import Path
import tempfile
import shutil
from concurrent.futures import ThreadPoolExecutor
import requests
import rasterio
from rasterio.windows import from_bounds
from requests.adapters import HTTPAdapter
from urllib3.util import Retry
from paths import read, digest, ROOT


def pixels(file):
    import hashlib
    with rasterio.open(file) as ds:
        return hashlib.sha256(ds.read().tobytes()).hexdigest()


def satellite(spec,dst):
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",GDAL_HTTP_MAX_RETRY="3", GDAL_HTTP_RETRY_DELAY="3", GDAL_HTTP_TIMEOUT="60",
                      CURL_CA_BUNDLE=requests.certs.where()):
        with rasterio.open(spec['url']) as ds:
            win=from_bounds(*spec['bounds'],ds.transform).round_offsets().round_lengths()
            # GDAL clips a non-boundless read to the tile, but the requested
            # transform would still locate the pixels at the unclipped corner.
            # Reject partial and off-grid windows before assigning any origin.
            if (win.col_off<0 or win.row_off<0 or win.width<=0 or win.height<=0 or
                    win.col_off+win.width>ds.width or win.row_off+win.height>ds.height or
                    list(ds.window_bounds(win))!=spec['bounds']):
                raise ValueError('Crop outside tile or off pixel grid: '+spec['file'])
            pitch = spec.get('sampling_m',10)
            if 'overview_m' in spec:
                # Read an existing integer overview. The far mountain sheet
                # never needs full-resolution island-wide 10 m imagery.
                decimate=spec['overview_m']//pitch
                if (decimate not in ds.overviews(1) or pitch*decimate!=spec['overview_m']
                        or any(n%decimate for n in (win.col_off,win.row_off,win.width,win.height))):
                    raise ValueError('Missing or unaligned source overview')
                shape=(ds.count,int(win.height)//decimate,int(win.width)//decimate)
                data=ds.read(window=win,out_shape=shape,resampling=rasterio.enums.Resampling.nearest)
                transform=rasterio.transform.from_origin(spec['bounds'][0],spec['bounds'][3],
                                                         spec['overview_m'],spec['overview_m'])
            else:
                decimate=1
                data=ds.read(window=win)
                transform=ds.window_transform(win)
            if data.shape[1:]!=(win.height//decimate,win.width//decimate):
                raise ValueError('Incomplete satellite crop: '+spec['file'])
            count = spec.get('bands',3)
            assert ds.crs.to_epsg()==32605 and ds.count==count and ds.res==(pitch,pitch)
            assert str(data.dtype)==spec.get('dtype','uint8')
            with rasterio.open(dst,'w',driver='GTiff',count=count,width=data.shape[2],
                               height=data.shape[1],dtype=data.dtype,crs=ds.crs,compress='deflate',
                               transform=transform) as f:f.write(data)


def compare(path,spec):
    if spec['kind']=='satellite':
        assert pixels(path)==spec['pixels_sha256'],path
        with rasterio.open(path) as r:
            assert list(r.bounds)==spec['bounds'] and r.crs.to_epsg()==32605
            assert r.res==(spec.get('overview_m',spec.get('sampling_m',10)),)*2
    elif path.stat().st_size!=spec['bytes'] or digest(path)!=spec['sha256']:
        raise ValueError('Provider response changed for '+path.name+'. Keep the archived observation and compare before updating.')


def restore(folder,key,spec,offline=False):
    path=folder/spec['file']
    if not path.name or path.parent!=folder or path.is_symlink():raise ValueError(key)
    if path.exists() or offline:
        compare(path,spec)
    else:
        with tempfile.TemporaryDirectory(dir=folder) as tmp:
            new=Path(tmp)/path.name
            if spec['kind']=='satellite':
                satellite(spec,new)
            else:
                with requests.Session() as client:
                    retry=Retry(total=3,backoff_factor=3,status_forcelist=(429,500,502,503,504))
                    client.mount('https://',HTTPAdapter(max_retries=retry))
                    client.headers.update({'User-Agent':'ParkboundFieldwork/1 (https://github.com/rustyameadows/national-park-racer)'})
                    with client.get(spec['url'],stream=True,timeout=(20,90)) as response:
                        response.raise_for_status()
                        with new.open('xb') as f:
                            for data in response.iter_content(262144):f.write(data)
            compare(new,spec)
            with path.open('xb') as f,new.open('rb') as src:shutil.copyfileobj(src,f)
    print(key,'verified',flush=True)


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('--check',action='store_true',help='only verify local bytes')
    cli.add_argument('--only',nargs='+')
    cli.add_argument('--group',choices=['survey','visual','context','all'],default='survey')
    args=cli.parse_args()
    cache=args.cache.resolve()
    if cache==ROOT or ROOT in cache.parents or args.cache.is_symlink():cli.error('Use a separate cache outside the game.')
    if not args.check:cache.mkdir(parents=True,exist_ok=True)
    reg=read('data/register.json')
    chosen=args.only or [k for k,v in reg.items() if args.group in ('all',v['group'])]
    if len(set(chosen))!=len(chosen) or set(chosen)-reg.keys():cli.error('Unknown or repeated key.')
    with ThreadPoolExecutor(3) as workers:
        list(workers.map(lambda k:restore(cache,k,reg[k],args.check),chosen))


if __name__=='__main__':main()

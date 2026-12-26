#!/usr/bin/env python3
"""Reduce the checked USGS survey to portable, georeferenced context grids."""
import argparse
from hashlib import sha256
from pathlib import Path

import numpy as np
from PIL import Image
import rasterio
from rasterio.transform import from_origin
from scipy.ndimage import gaussian_filter

from measure import NEAR, SOURCES, raster, read_ground, write_json

NONE = -32768
# Two smaller districts need the original sample spacing to see the shore and the trail.
DETAILS = {"peaks": ("abbott", [623000,4144850,623950,4145750]),
           "sugar": ("creek", [269350,3951700,270550,3952650])}


def relief(h, step):
    """North-up, northwest light. Do not fill holes with fabricated elevations."""
    valid = np.isfinite(h)
    density = gaussian_filter(valid.astype(float), 1.1)
    z = gaussian_filter(np.where(valid, h, 0.), 1.1) / density.clip(.00001)
    south, east = np.gradient(z, step)
    normal = np.sqrt(1 + east**2 + south**2)
    # Dot product with a light at 315 degrees, ~40 degrees above horizontal.
    shade = (.542*(east+south)+.643) / normal
    lower, upper = np.nanpercentile(h, [1,99])
    tint = ((z-lower)/(upper-lower)).clip(0,1)
    tone = (161. + 55*tint + 134*(shade-.60)).clip(25,249)
    rgb = np.stack([tone-13+12*tint,tone+3,tone-3-6*tint],axis=-1)
    rgb[~valid] = [238,238,238]
    return Image.fromarray(rgb.astype(np.uint8))


def store(out, name, height, extent, step, keys):
    west,south,east,north = extent
    assert height.shape == ((north-south)//step,(east-west)//step)
    path = out / (name+'.tif')
    preview = out / (name+'.webp')
    use = np.isfinite(height)
    samples = np.where(use,np.rint(height*10),NONE).astype('<i2')
    with rasterio.open(path, 'w', driver='GTiff', dtype='int16', count=1, nodata=NONE,
                       width=samples.shape[1], height=samples.shape[0], crs='EPSG:26917',
                       transform=from_origin(west,north,step,step), tiled=True,
                       compress='deflate', predictor=2) as ds:
        ds.scales = (0.1,)
        ds.set_band_description(1, 'USGS 3DEP ground, NAVD88, raw decimetres')
        ds.set_band_unit(1, 'm')
        ds.write(samples,1)
    with rasterio.open(path) as ds:
        assert tuple(ds.bounds)==tuple(extent) and ds.scales==(0.1,)
        assert np.array_equal(ds.read(1),samples)
    relief(np.where(use,samples*.1,np.nan),step).save(preview,'WEBP',quality=95,method=5)
    print(name, int(use.sum()), 'cells of', use.size)
    return dict(tiles=keys, bounds=extent, step_m=step, shape=list(height.shape),
                valid=int(use.sum()), total=int(use.size),
                samples_sha256=sha256(samples.tobytes()).hexdigest(),
                tif_sha256=sha256(path.read_bytes()).hexdigest(),
                webp_sha256=sha256(preview.read_bytes()).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache', type=Path)
    parser.add_argument('output', type=Path, help='new folder for the grids')
    a = parser.parse_args()
    a.output.mkdir(parents=True, exist_ok=False)
    grids = {}
    for name, keys in SOURCES.items():
        for k in keys:
            raster(a.cache/'heights',k,NEAR['tiles'][k],True)
        bounds = NEAR['windows'][name]
        h = read_ground(a.cache,name,keys)
        rows, cols = h.shape
        # A block with even one unknown source cell remains unknown.
        small = h.reshape(rows//5,5,cols//5,5).mean(axis=(1,3),dtype=float)
        grids[name] = store(a.output,name,small,bounds,5,keys)
        if name in DETAILS:
            key,extent = DETAILS[name]
            x,y,X,Y = extent
            data = h[bounds[3]-Y:bounds[3]-y,x-bounds[0]:X-bounds[0]]
            grids[key] = store(a.output,key,data,extent,1,keys)
            del data
        del h
    write_json(a.output/'grids.json',dict(horizontal='EPSG:26917',vertical='NAVD88',
        encoding='Read raw signed Int16 × 0.1 for metres. Mask -32768 before conversion.',
        method='5 × 5 full-block mean or original 1 m sample, rounded to 0.1 m. North up.',
        grids=grids))


if __name__ == '__main__':
    main()

"""Read the retained height observations. No road grades or level art here.

Easting and northing in metres. Each raster is pixel-is-area. Keep masks
until the end so a coastline void cannot turn into a 3,276 m canyon.
"""
from functools import lru_cache

import numpy as np
import rasterio
from scipy.ndimage import map_coordinates, distance_transform_edt
from paths import HERE, read

GRIDS = read('terrain/grids.json')
LAYERS = {
    'AKAK': ('rain', 'ascent'),
    'HILO': ('bay',),
    'HAVO': ('volcano', 'shore', 'collapse', 'cliffs', 'edge'),
}
LAYERS['COCR'] = LAYERS['HAVO']


def smooth(lo, hi, x):
    u = np.clip((x - lo) / (hi - lo), 0., 1.)
    return u*u*(3. - 2.*u)


@lru_cache
def layer(key):
    with rasterio.open(HERE/'terrain'/(key+'.tif')) as src:
        a = src.read(1)
        live = a != src.nodata
        h = a.astype('f') * np.float32(src.scales[0])
        h[~live] = 0
        return h, live


@lru_cache
def blend(key):
    """For reprojection only. Count down to the edge of each lidar acquisition."""
    h, live = layer(key)
    if key in ('bay','island'):
        # Missing within the bay is water. Limit interpolation to one bank pixel.
        return np.where(live, h, -3.5), None
    if live.all():
        return h, None
    valid = distance_transform_edt(live).astype('f') * GRIDS[key]['pitch']
    return h, valid


def lookup(key, pixels, e, n, order=1):
    box = GRIDS[key]['bounds']
    pitch = GRIDS[key]['pitch']
    ij = ((box[3]-n) / pitch - .5, (e-box[0]) / pitch - .5)
    return map_coordinates(pixels, ij, order=order, mode='nearest')


@lru_cache
def _mask(key):
    return layer(key)[1].astype('f')


def observed(key, e, n):
    """True sample or NaN. Do not fill gaps when reporting coverage."""
    e, n = np.broadcast_arrays(np.atleast_1d(e), np.atleast_1d(n))
    x, y, X, Y = GRIDS[key]['bounds']
    inside = (e >= x) & (e < X) & (n >= y) & (n < Y)
    h = layer(key)[0]
    full = lookup(key, _mask(key), e, n) >= .99999
    return np.where(inside & full, lookup(key, h, e, n), np.nan)


def surface(code, e, n):
    """Terrain for staging and sightlines. Regional DEM with feathered insets."""
    e, n = np.broadcast_arrays(np.atleast_1d(e), np.atleast_1d(n))
    out = lookup('island', blend('island')[0], e, n)
    for key in LAYERS[code]:
        x, y, X, Y = GRIDS[key]['bounds']
        if e.min() >= X or e.max() <= x or n.min() >= Y or n.max() <= y:
            continue
        mask = (e > x) & (e < X) & (n > y) & (n < Y)
        if not mask.any():
            continue
        px, py = e[mask], n[mask]
        h, valid = blend(key)
        edge = np.minimum(np.minimum(px-x,X-px),np.minimum(py-y,Y-py))
        if valid is not None:
            edge = np.minimum(edge, lookup(key, valid, px, py) - GRIDS[key]['pitch'])
        span = {'rain':100, 'volcano':100, 'collapse':38, 'ascent':46}.get(key,24)
        out[mask] += smooth(0, span, edge) * (lookup(key, h, px, py) - out[mask])
    return out

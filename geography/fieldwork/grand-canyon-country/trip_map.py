"""Grand Canyon Country. A single Landsat 9 overpass and the full 3DEP relief.

The four races live in different local coordinate frames. These two 30 m
plates give them a common north-up grid. The book draws the races and the
untimed road independently, using the actual paths from the game.
"""
import argparse
from pathlib import Path
from urllib.parse import parse_qs, urlsplit
import numpy as np
import rasterio
from rasterio.transform import from_origin
from rasterio.warp import reproject, Resampling

from paths import HERE, TO, digest, read, write
from layers import store

WEST, SOUTH, EAST, NORTH = BOUNDS = [372000, 3882000, 492000, 4002000]
PITCH = 30
SIZE = (NORTH-SOUTH)//PITCH, (EAST-WEST)//PITCH
LEVELS = ['n36w112', 'n36w113', 'n37w112', 'n37w113']
CHANNELS = ['red', 'green', 'blue', 'qa_pixel']
DEST = HERE / 'maps'


def elevation(cache):
    grid = np.full(SIZE, -32768, 'f')
    records = read('data/elevation.json')
    transform = from_origin(WEST, NORTH, PITCH, PITCH)
    for key in LEVELS:
        entry = records[key]
        path = cache / entry['file']
        if digest(path) != entry['sha256']:
            raise ValueError('Changed elevation source '+key)
        with rasterio.open(path) as source:
            reproject(rasterio.band(source, 1), grid, dst_transform=transform, dst_crs=26912,
                      dst_nodata=-32768, init_dest_nodata=False, resampling=Resampling.average,
                      warp_mem_limit=128, num_threads=3)
    if grid.min() <= 0 or grid.max() >= 4100 or not np.isfinite(grid).all():
        raise ValueError('Coverage or vertical units')
    # Light from the northwest. Gentle vertical exaggeration brings back
    # the dry washes and cinder cones at the scale of a printed itinerary.
    dy, dx = np.gradient(grid, PITCH)
    dx *= 2.1
    dy *= 2.1
    norm = np.sqrt(1 + dx*dx + dy*dy)
    direct = (.5*dx + .5*dy + .7071) / norm
    light = 151 + (grid - 1800)*.042 + (direct - .7071)*146
    mono = np.clip(np.rint(light), 24, 246).astype('u1')
    plate = np.repeat(mono[:, :, None], 3, axis=-1)
    return plate, grid, dict(low_m=round(float(grid.min()), 1), high_m=round(float(grid.max()), 1))


def satellite(cache, relief):
    # Prefer row 35 in the overlap. Row 36 covers its diagonal edge south
    # of Flagstaff. Both were recorded on the same pass, 24 seconds apart.
    registry = read('imagery/orbit.json')
    imagery = np.zeros((*SIZE, 3), 'u1')
    valid = np.zeros(SIZE, bool)
    covered = np.zeros(SIZE, bool)
    scale, bias = registry['scale'], registry['offset']
    rho = np.maximum(np.arange(65536)*scale + bias, 0)
    # Compress the bright desert and open the conifer shadows. Apply the
    # same curves to the entire scene, including both sides of the join.
    peaks = np.array([.400, .335, .260])
    curve = (rho[None, :] / peaks[:, None])**.56
    lut = np.clip(np.rint(curve*255), 0, 255).astype('u1')
    contributions = {}
    for key, entry in sorted(registry['tiles'].items()):
        item = registry['scenes'][entry['row']]['id']
        path = cache / entry['file']
        query = parse_qs(urlsplit(entry['url']).query)
        if query.get('assets') != CHANNELS or query.get('item') != [item] or digest(path) != entry['sha256']:
            raise ValueError('Changed scene or bands '+key)
        with rasterio.open(path) as src:
            left, _, _, top = src.bounds
            col, row = int((left-WEST)/PITCH), int((NORTH-top)/PITCH)
            if src.crs.to_epsg() != 26912 or src.transform != from_origin(WEST+col*PITCH, NORTH-row*PITCH, PITCH, PITCH):
                raise ValueError('Landsat registration '+key)
            if min(col, row)<0 or col+src.width>SIZE[1] or row+src.height>SIZE[0]:
                raise ValueError('Outside sheet '+key)
            r, g, b, qa, mask = src.read()
            at = np.s_[row:row+src.height, col:col+src.width]
            # The service alpha does not exclude scene fill. QA_PIXEL bits
            # 0–5 cover fill, dilated cloud, cirrus, cloud, shadow and snow.
            covered[at] |= ((qa & 1) == 0) & (mask > 0)
            sel = ~valid[at] & (mask > 0) & ((qa & 63) == 0) & (r>0) & (g>0) & (b>0)
            for i,band in enumerate((r,g,b)):
                imagery[at][:,:,i][sel] = lut[i,band[sel]]
            valid[at] |= sel
            contributions[key] = int(sel.sum())
    if not covered.all() or valid.mean() < .9999:
        raise ValueError('Missing scene or cloud cover')
    imagery[~valid] = relief[~valid]
    return imagery, dict(selected=contributions, grey=int((~valid).sum()))


def build(cache, dest=DEST):
    relief, grid, height = elevation(cache)

    def height_at(point):
        x, y = point
        return grid[int((NORTH-y)/PITCH), int((x-WEST)/PITCH)]

    photo, sources = satellite(cache, relief)
    landmarks = {}
    for feature in read('data/features.geojson')['features']:
        if feature['id'] not in [86913, 99320]:
            continue
        # GNIS gives four summits for San Francisco Mountain. Use the
        # highest of the four actual points in this survey, not a centroid.
        points = [TO.transform(*p[:2]) for p in feature['geometry']['coordinates']]
        x, y = max(points, key=height_at)
        landmarks[feature['properties']['gaz_name']] = [round(x, 2), round(y, 2)]
    if len(landmarks) != 2:
        raise ValueError('Missing geographic names')
    layers = {
        'satellite': {**store(dest, 'trip-satellite', BOUNDS, PITCH, photo,
                              list(sources['selected'])), **sources},
        'relief': {**store(dest, 'trip-relief', BOUNDS, PITCH, relief, LEVELS), **height, "landmarks": landmarks},
    }
    write(dest / 'trip.json', layers)
    print('Two 120 km squares •', height, sources)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache', type=Path)
    build(p.parse_args().cache)

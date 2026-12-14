"""Build Hidden Valley's stand of model plants, run with python3 trees.py.

Pixel centers are NAD83 UTM 11N. USGS 3DEP 1 m heights are NAVD88.
NAIP NDVI identifies likely vegetation and RGB guides tint. Crown sizes,
species assignments and flowering are deterministic artistic estimates.
"""
from pathlib import Path
import sys
import numpy as np

BASE = Path(__file__).resolve().parent
sys.path.insert(0, str(BASE/'libs'))
from scipy.ndimage import gaussian_filter, gaussian_filter1d, maximum_filter
from scipy.spatial import cKDTree

JOSHUA, MIDDLE, DISTANT, YUCCA, CHOLLA, PEAR, SAGE, CREOSOTE, BRUSH, JUNIPER = range(10)
M = 1.62
TOP = 1880
ORIGIN = [576000.5, 3766599.5 - TOP]
OUT = BASE.parent / "forest.dat"

# Cast three smaller patches by the starting bend as branching trees.
# These are art-directed interpretations of the NAIP canopy, indexed by
# pixel row/column. Keep the sight line between them open to the basin.
START_TREES = {(2674, 745): 1.08, (2643, 744): 1.2, (2636, 769): .93}


def raster(path):
    # All three original products are aligned and share a 1 m footprint.
    return np.load(BASE/path, mmap_mode="r")[TOP:TOP+1300, :1190]


def root_elevations(positions, raw, tracks):
    """Match terrain.py's banked shoulder and two unbanked secondary cuts."""
    def falloff(t):
        t = np.clip(t, 0., 1.)
        return 1. - t*t*(3. - 2.*t)

    arc, east, north, h, _ = tracks[0].T
    xy = np.c_[east[:-1], north[:-1]]
    v = np.roll(xy, -2, axis=0) - np.roll(xy, 2, axis=0)
    v /= np.linalg.norm(v, axis=1)[:,None]
    yaw = np.arctan2(v[:,0], v[:,1])
    turns = np.angle(np.exp(1j * (np.roll(yaw, -1) - np.roll(yaw, 1))))
    cur = gaussian_filter1d(turns / (arc[2] - arc[0]), 2.2, mode='wrap')
    bank = -.108*gaussian_filter1d(np.tanh(cur*21.), 5, mode='wrap')
    d, i = cKDTree(xy).query(positions)
    offset = positions - xy[i]
    side = np.sum(offset * v[i,::-1] * [1,-1], axis=1)
    forward = np.sum(offset * v[i], axis=1)
    road = h[i] + np.tan(bank[i])*side + forward*np.gradient(h)[i]*M/.5
    w = falloff((d - 4.28) / np.where(raw > road+9., 1.92, 3.64))
    delta = w*(road - .165 - raw)
    for k, track in enumerate(tracks[1:]):
        g = track[:,4]
        valid = (g < 926) | (g >= 969) if k == 1 else g > 0
        sep, j = cKDTree(track[valid,1:3]).query(positions)
        strength = falloff((sep - 3.) / 2.4)
        cut = strength*(track[valid,3][j] - .24 - raw)
        delta = np.where(strength > w, cut, delta)
    return raw + delta


def plants():
    dem = raster("dem/jtree.npy")
    nd = raster("ortho/ndvi.npy")
    rgb = raster("ortho/rgb.npy")
    assert nd.shape == dem.shape == rgb.shape[:2]
    gradient = np.hypot(*np.gradient(dem))
    rng = np.random.default_rng(2373557)
    # Strong broad patches are woody plants. The small, dry plants on the
    # sandy floor also show up as dark, slightly green specks against sand.
    green = gaussian_filter(nd, .94)
    fine = gaussian_filter(nd, .42)
    red = rgb[:, :, 0].astype(float)
    shadow = np.clip((gaussian_filter(red, 3.1) - red)/180., 0, .19)
    fine += .16 * shadow
    woody = (green >= .079) & (green == maximum_filter(green, 5))
    shrub = (fine > .022) & (fine == maximum_filter(fine, 3))
    r, c = np.where((woody | shrub) & (gradient < .61))
    positions = np.c_[c, -r] + ORIGIN
    distances = []
    margins = []
    roots = []
    tracks = []
    for name, width in [('line', 6.42), ('sand', 4.), ('jump', 3.)]:
        points = np.loadtxt(BASE/f"{name}.csv", skiprows=1, delimiter=",")
        tracks.append(points)
        d, i = cKDTree(points[:, 1:3]).query(positions)
        distances.append(d)
        margins.append(d - width/M)
        roots.append(points[i, 3])
    clearance = np.min(margins, axis=0)
    distance = np.min(distances, axis=0)
    altitude = root_elevations(positions, dem[r,c], tracks)
    occupied = np.zeros_like(nd, dtype=bool)
    coverage = gaussian_filter((nd > .063).astype(float), 2.51)
    for k in np.argsort(-(green[r,c] + woody[r,c] + .16*fine[r,c])):
        y, x, margin, dist = r[k], c[k], clearance[k], distance[k]
        if margin < .86 or dist > 340 or occupied[y, x] or min(y,x) < 4:
            continue
        if margin < 3 and abs(dem[y,x]-roots[np.argmin(np.asarray(margins)[:,k])][k]) > 1.45:
            continue
        area = coverage[y, x]
        if woody[y,x]:
            if margin < 1.56:
                continue
            if dist > 180 and rng.random() < .32:
                continue
            # Wide, dense foliage by the walls suggests low juniper or oak.
            # Leggy yuccas tend to stand in more open ground.
            dense = (area > .63 or gradient[y,x] > .425)
            if (dense or rng.random() < .18) and dist < 148:
                tier = JUNIPER
                height = rng.uniform(1.6, 3.) + area * 1.62
                width = min(height * rng.uniform(.91, 1.4), margin * 1.56)
            else:
                tier = JOSHUA if dist < 23 else MIDDLE if dist < 82 else DISTANT
                height = rng.uniform(.69,.99) + .27*area
                if dist < 13 and margin >= 3.:
                    height *= 1.08
                width = min(height*rng.uniform(.79,1.21), (margin-.22)/3.18)
            gap = 2
        elif dist < 23:
            if gradient[y,x] > .48:
                continue
            # Occasional distinct cactus or flowering yucca in the low brush.
            tier = rng.choice([YUCCA,CHOLLA,PEAR,SAGE,CREOSOTE],p=[.185,.062,.076,.395,.282])
            height = rng.uniform(.56,1.1) + min(.26, fine[y,x])
            width = min(height * rng.uniform(.93,1.4),margin*.84)
            if tier in (SAGE,CREOSOTE):
                width *= 1.28
                height *= .89
            gap = 1
        elif dist < 115 and rng.random() < .71:
            tier = BRUSH
            height = rng.uniform(.45,1.08) + min(.21, fine[y,x])
            width = height*rng.uniform(1.25,1.94)
            gap = 1
        else:
            continue
        occupied[y-gap:y+gap+1,x-gap:x+gap+1]=True
        red, green_level, blue = rgb[y,x].astype(float)
        shade = np.clip(.94 + (green_level-95.)*.0014 + rng.uniform(-.087,.075),.81,1.)
        warmth = np.clip(.38 + .018*(red-blue-23.) + rng.uniform(-.3,.3),0.,1.)
        if (TOP+y, x) in START_TREES and margin > 3.4:
            tier = JOSHUA
            height = START_TREES[TOP+y, x]
            width = min(height, (margin-.18)/3.18)
            shade = 1.
        yield [x+.5, TOP+y+.5, altitude[k], height, width, rng.uniform(0,np.pi*2),
               warmth,shade,tier]


if __name__ == "__main__":
    forest = np.asarray(list(plants()),dtype="<f4")
    assert forest.shape[1] == 9 and np.isfinite(forest).all()
    np.asarray(forest).tofile(OUT)
    print("Counts by pines.gd template family",np.bincount(forest[:,8].astype(int)))


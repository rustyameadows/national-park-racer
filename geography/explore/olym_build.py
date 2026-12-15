"""Rebuild the Hoh understory from the loop trace, 3DEP and NAIP.

Run with NumPy and libPROJ installed. No downloads or network lookup.
NDVI indicates vegetation in a pixel viewed from above. Species and the
individual plants beneath the canopy cannot be resolved from this data.
"""
from pathlib import Path
import json
import sys

import numpy as np

GAME = Path(__file__).resolve().parents[2]
TOUR = GAME / "geography/tour"
TILES = TOUR / "terrain/OLYM"
sys.path.insert(0, str(TOUR / "terrain"))
from projection import Projection


def sample(array, x, z):
    """Bilinear at local x east / z south on the two-metre raster."""
    u, v = array.shape[1] * .5 - .5 + x / 2, array.shape[0] * .5 - .5 + z / 2
    ix, iy = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = u - ix, v - iy
    return ((array[iy, ix] * (1-a) + array[iy, ix+1] * a) * (1-b) +
            (array[iy+1, ix] * (1-a) + array[iy+1, ix+1] * a) * b)


def build():
    profile = json.loads((GAME / "atlas/OLYM/profile.dat").read_text())
    source = json.loads((TOUR / "routes/OLYM.geojson").read_text())
    line = source["features"][0]["geometry"]["coordinates"]
    projection = Projection(profile["crs"])
    trail = (np.array([projection.project(*pt) for pt in line]) - profile["origin"]) * [1, -1]
    steps = np.diff(trail, axis=0)
    span = np.linalg.norm(steps, axis=1)
    assert span.min() > 0 and abs(span.sum() - profile["length_gps"]) < .01
    stations = np.r_[0., span.cumsum()]
    rng = np.random.default_rng(76410)
    candidates = []
    for bank in [-1., 1.]:
        for near, far, stride in [(1.08, 1.95, .69), (1.95, 3.37, .89), (3.37, 4.55, 1.29)]:
            s = np.arange(.12, stations[-1], stride)
            s = (s + rng.uniform(-.25, .25, len(s))) % stations[-1]
            i = np.searchsorted(stations, s, side="right") - 1
            tangents = steps[i] / span[i, None]
            normal = bank * tangents[:, ::-1] * [-1., 1.]
            lateral = rng.uniform(near, far, (len(s), 1))
            candidates.append(trail[i] + (s - stations[i])[:, None] * tangents + lateral * normal)

    # The side view looks beyond the compact sector populated by the race.
    # Sample behind the NPS viewing rail too, leaving the approach clear.
    grove = (projection.project(-123.933731, 47.863644) - np.array(profile["origin"])) * [1, -1]
    ahead = np.array([-3., -13.]) / np.hypot(3, 13)
    across = ahead[::-1] * [-1., 1.]
    candidates.append(grove + rng.uniform(5., 18., (380, 1)) * ahead +
                      rng.uniform(-17., 17., (380, 1)) * across)
    roots = np.vstack(candidates)
    nearest = np.full(len(roots), np.inf)
    for base, delta in zip(trail, steps):
        t = np.clip(((roots-base) @ delta) / (delta @ delta), 0., 1.)
        nearest = np.minimum(nearest, np.linalg.norm(roots - base - t[:, None] * delta, axis=1))
    x, z = roots.T
    nir = sample(np.load(TILES / "nir.npy"), x, z)
    red = sample(np.load(TILES / "rgb.npy")[:, :, 0], x, z)
    ndvi = (nir - red) / (nir + red + .1)
    cover = np.clip((ndvi - .09) / .41, 0., 1.)
    dem = sample(np.load(TILES / "dem.npy"), x, z)
    keep = (nearest > 1.08) & (ndvi > .055) & (rng.random(len(x)) < .35 + .59 * cover)
    # Match the western sword fern specimen and keep the log in view.
    focus = np.interp(106., stations, trail[:, 0]), np.interp(106., stations, trail[:, 1])
    focus_delta = np.linalg.norm(roots - focus, axis=1)
    shade = np.clip((red - 24.) / 54., 0., 1.)
    size = (.77 + .35 * cover + rng.uniform(-.18, .23, len(x))) * np.clip(nearest / 2.03, .41, 1.)
    size[focus_delta < 2.31] *= .48
    size[(x > 44) & (x < 58) & (z < -13) & (z > -31)] *= .62
    xyz = (np.column_stack((x, dem-profile["datum"], z))*profile["scale"]) - [0, .04, 0]
    plants = np.column_stack((xyz, size, cover, shade, rng.random(len(x))))[keep]
    assert np.isfinite(plants).all()
    plants.astype("<f4").tofile(GAME / "explore/olym.dat")
    print("OLYM", len(plants), "anchors, nearest %.3f m from mapped path" % nearest[keep].min())


if __name__ == "__main__":
    build()

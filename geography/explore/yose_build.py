"""Refine four Yosemite cliffs in place. Run after the regional terrain bake.
Requires NumPy, requests and GDAL. Use the public 3DEP endpoint or cached TIFFs.
"""
import ctypes as c
from ctypes.util import find_library
import hashlib
from pathlib import Path
import struct
import sys
import tempfile
import zlib

import numpy as np
import requests

ROOT = Path(__file__).resolve().parents[2]
ATLAS = ROOT / "atlas" / "YOSE"
OUT = ROOT / "explore" / "yose.dat"
sys.path.insert(0, str(ROOT/"geography"/"tour"))
from relief import field

URL = "https://elevation.nationalmap.gov/arcgis/rest/services/3DEPElevation/ImageServer/exportImage"
# Local east and south limits in metres from the same 11N origin as the course.
# Source pixel size, then mesh spacing. Tile seams are stitched to the old DEM.
CLIP = {
    "half": (3584, -1024, 6144, 1536, 4, 8,
             "dc731e0554a644185de05237ed573598c5b4ba88dc9da4e38d9eec14dafa37bb"),
    "sentinel": (-1024, 1024, 512, 2560, 3, 4,
                 "7de480d00a1e232c987e0e01094e4228af5f56251552c0c2ea743ba76e59a944"),
    "glacier": (512, 1024, 2560, 2560, 4, 4,
                "2e6a652446fa5cd77205eba63edf545690896106a5a826eb9d15794615320b5d"),
    "falls": (-1024, -2048, 0, -512, 2, 4,
              "77f0f737bb736e783642ef20fb76f3cf26dd78f1d8e1059da0f92bbe4033ea7c")
}


def raster(path, region):
    x0, z0, x1, z1, r, _, digest = CLIP[region]
    e, n = 271680+x0-2*r, 4180720-z0+2*r
    w, h = (x1-x0)//r + 4, (z1-z0)//r + 4
    params = dict(bbox=f"{e},{n-h*r},{e+w*r},{n}", bboxSR=32611, imageSR=32611,
                  size=f"{w},{h}", format="tiff", pixelType="F32",
                  interpolation="RSP_BilinearInterpolation",
                  renderingRule='{"rasterFunction":"None"}', f="image")
    if not path.exists():
        reply = requests.get(URL, params=params, timeout=60)
        reply.raise_for_status()
        path.write_bytes(reply.content)
    if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
        raise ValueError(f"Review changed USGS release before updating {path}")
    lib = c.CDLL(find_library("gdal"))
    lib.GDALAllRegister()
    lib.GDALOpen.restype = lib.GDALGetRasterBand.restype = c.c_void_p
    ds = c.c_void_p(lib.GDALOpen(bytes(path), 0))
    assert ds
    gt = (c.c_double*6)()
    assert lib.GDALGetGeoTransform(ds, gt) == 0
    assert np.allclose(gt, [e, r, 0, n, 0, -r], atol=.001, rtol=0)
    band = c.c_void_p(lib.GDALGetRasterBand(ds, 1))
    grid = np.empty((h, w), '<f4')
    assert lib.GDALRasterIO(band, 0, 0, 0, w, h, c.c_void_p(grid.ctypes.data),
                            w, h, 6, 0, 0) == 0
    lib.GDALClose(ds)
    assert np.all((grid > 1100) & (grid < 3000))
    return grid


def interp(a, u, v):
    i = np.clip(np.floor(u).astype(int), 0, a.shape[1]-2)
    j = np.clip(np.floor(v).astype(int), 0, a.shape[0]-2)
    x = np.clip(u-i, 0., 1.)
    z = np.clip(v-j, 0., 1.)
    return ((1-z)*((1-x)*a[j, i]+x*a[j, i+1])
            + z*((1-x)*a[j+1, i]+x*a[j+1, i+1]))


def blocks():
    data = zlib.decompress((ATLAS/'terrain.dat').read_bytes()[4:])
    for offset in range(0, len(data), 49004):
        step, = struct.unpack_from('<i', data, offset)
        p = np.frombuffer(data, '<f', 3675, offset+4).reshape(35, 35, 3)/1.65
        x, z = p[1, 1, ::2].round().astype(int)
        yield x, z, step*32, p[:, :, 1]


def patch(x, z, size, original, region, grid, shade):
    x0, z0, x1, z1, r, spacing, _ = CLIP[region]
    # Keep mesh divisions powers of two, including any edge shared across LODs.
    cell = spacing
    count = size//cell
    u, v = np.meshgrid(np.arange(-1, count+2)*cell, np.arange(-1, count+2)*cell)
    east, south = x+u, z+v
    px, pz = (east-x0)/r+1.5, (south-z0)/r+1.5
    raw = interp(grid, px, pz) - 1208.
    sky = interp(shade, px, pz)
    # Snap stitching bounds to complete tiles in the original quadtree.
    if region == "half":
        x0, z1 = 4096, 1024
    elif region == "glacier":
        x1 = 2048
    boundary = np.minimum.reduce([east-x0, south-z0, x1-east, z1-south])
    weight = np.clip(boundary/96, 0., 1.)
    weight = weight**2*(3-2*weight)
    background = interp(original[1:34, 1:34], u*32/size, v*32/size)
    h = background+(raw-background)*weight
    dz, dx = np.gradient(h, cell)
    norm = np.stack([-dx, np.ones_like(h), -dz], -1)
    norm /= np.linalg.norm(norm, axis=2, keepdims=True)
    # Skirts hide T-junctions at changes in terrain resolution.
    ring = np.clip(np.arange(0, count+3), 1, count+1)
    p = np.stack([east, h, south], -1)[ring][:, ring]
    p[[0, -1], :, 1] -= size/32*1.2
    p[:, [0, -1], 1] -= size/32*1.2
    vertices = np.rint(p*1.65*64)/64
    rounded = np.rint(norm[ring][:, ring]*256)/256
    rgbs = np.broadcast_to([.73, .39, 1., 1.], vertices.shape[:2]+(4,)).copy()
    rgbs[:, :, 3] = (1.-sky*weight)[ring][:, ring]
    colours = np.rint(rgbs*64)/64
    return (struct.pack('<iiiH', x, z, size, count+3)
            + vertices.astype('<f4').tobytes() + rounded.astype('<f4').tobytes()
            + colours.astype('<f4').tobytes())


def meadow():
    # Use the actual path vertices and the restored heights of the triangles
    # under the new verges. The distance field includes neighbouring bends.
    data = zlib.decompress((OUT.parent/'YOSE_path.dat').read_bytes()[4:])
    count, length, width, datum, n = struct.unpack_from('<IfffI', data)
    offset = 20+8*n
    path = np.frombuffer(data, '<f', 3*count, offset).reshape(-1, 3)/1.65
    field = np.frombuffer(data, 'u1', 2048*2048, offset+20*count).reshape(2048, 2048)
    offset += 20*count+len(field.ravel())
    tiles = list(blocks())
    while offset < len(data):
        idx, num = struct.unpack_from('<Ii', data, offset)
        offset += 8
        if num < 0:
            # Dense visitor tiles are outside the main boardwalk corridor.
            offset += num*num*40
            continue
        ids = np.frombuffer(data, '<i', num, offset)
        offset += 4*num
        p = np.frombuffer(data, '<f', num*5, offset).reshape(-1, 5)
        offset += 20*num
        tiles[idx][3].flat[ids] = p[:, 0]/1.65
    # Sample on a jittered strip. The seed controls clump scatter within the measured cover.
    rng = np.random.default_rng(6221)
    active = np.arange(0, count, 6)
    k = np.tile(active, 8)
    along = path[(k+5) % count, ::2]-path[k-5, ::2]
    along /= np.linalg.norm(along, axis=1, keepdims=True)
    side = along[:, ::-1] * [1, -1]
    spread = np.repeat([1.61, 2.22, 3.03, 3.77, -1.61, -2.22, -3.03, -3.77], len(active))
    pts = path[k, ::2] + side*spread[:, None] + rng.uniform(-.22, .22, along.shape)
    x, z = pts.T
    dist = interp(field, (x/width+.5)*2048-.5, (z/width+.5)*2048-.5)/100
    folder = ROOT/'geography'/'tour'/'terrain'/'YOSE'
    nir = np.load(folder/'nir.npy')
    rgb = np.load(folder/'rgb.npy')
    red = interp(rgb[:, :, 0], x/2+679.5, z/2+679.5)
    ir = interp(nir, x/2+679.5, z/2+679.5)
    ndvi = (ir-red)/np.maximum(1., ir+red)
    keep = (rng.random(x.size) < np.clip((ndvi-.055)*4.2, 0, .98)) & (dist > 1.35)
    x, z, ndvi, dist, red = (v[keep] for v in (x, z, ndvi, dist, red))
    y = np.full_like(x, np.nan)
    for x0, z0, size, old in tiles:
        if size != 32 or abs(x0) > 320 or abs(z0) > 320:
            continue
        select = (x>=x0)&(z>=z0)&(x<x0+size)&(z<z0+size)
        a, b = x[select]-x0, z[select]-z0
        i, j = a.astype(int)+1, b.astype(int)+1
        a, b = a%1, b%1
        flip = a+b>1
        i, j, delta = i+flip, j+flip, np.where(flip, -1, 1)
        u, v = np.where(flip, 1-a, a), np.where(flip, 1-b, b)
        y[select] = ((1-u-v)*old[j, i]+u*old[j, i+delta]+v*old[j+delta, i])
    assert np.isfinite(y).all()
    # NDVI controls the density and relative green. Shade affects size.
    grass = np.c_[1.65*x, 1.65*y, 1.65*z, dist, ndvi, red/255.]
    print(f"Added {len(grass)} grass clumps")
    (OUT.parent/'yose_grass.dat').write_bytes(grass.astype('<f4').tobytes())


def build(folder):
    tiles = list(blocks())
    data = bytearray()
    for region, (x0, z0, x1, z1, *_) in CLIP.items():
        grid = raster(folder/(region+'.tif'), region)
        visible = field(grid, CLIP[region][4], (-.87, .75, .20))
        sun, sky, convexity = visible.transpose(2, 0, 1)
        shade = np.clip(.56*(1.-sun) + .68*(1.-sky) + .36*(.50-convexity), 0., 1.)
        if region == "glacier":
            x1 = 2048
        for x, z, size, old in tiles:
            if x >= x0 and z >= z0 and x+size <= x1 and z+size <= z1:
                data += patch(x, z, size, old, region, grid, shade)
    OUT.write_bytes(struct.pack('<I', len(data))+zlib.compress(data, 9))
    meadow()
    print(f"Wrote {len(data)} bytes of mesh data in {OUT.stat().st_size} bytes")


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as temp:
        build(Path(sys.argv[1] if len(sys.argv) > 1 else temp))

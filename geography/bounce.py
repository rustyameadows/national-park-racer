"""Bake a low-frequency lighting field around each race line. Requires NumPy and SciPy.

Run with no arguments to rebuild all parks, or pass park codes. Coordinates are
the race's local east, south world units. This is a height-field approximation
for diffuse fill. Godot still draws the actual geometry and dynamic shadows.
"""
import json
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter as blur, map_coordinates, maximum_filter
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'lighting'
ATLAS = ROOT / 'atlas'
OUT.mkdir(exist_ok=True)


def grids(code):
    if code == 'JOTR':
        line = np.fromfile(ROOT / 'trace.dat', '<f4').reshape(-1, 7)
        dem = np.fromfile(ROOT / 'elevation.dat', '<f4').reshape(1200, 1200)
        return line, (dem - 1270.) * 1.62, 1.62, 599.5, 599.5, (-.92, .245, .18)
    if code == 'BRCA':
        line = np.fromfile(ROOT / 'bryce/trace.dat', '<f4').reshape(-1, 7)
        dem = np.fromfile(ROOT / 'bryce/elevation.dat', '<f4').reshape(1500, 1300)
        return line, (dem - 2300.) * 1.9, 1.9, 499.5, 599.5, (1., .49, -.24)
    info = json.loads((ATLAS / code / 'profile.dat').read_text())
    line = np.fromfile(ATLAS / code / 'line.dat', '<f4').reshape(-1, 7)
    dem = np.load(ROOT / 'geography/tour/terrain' / code / 'dem.npy').astype('f')
    morning = code in ('YELL', 'SUCR', 'GRSM', 'REDW')
    sun = (-.92, .42, .18) if morning else (-.87, .54 if code == 'OLYM' else .75, .20)
    return line, (dem - info['datum']) * info['scale'], 2 * info['scale'], (dem.shape[1]-1)/2, (dem.shape[0]-1)/2, sun


def blockers(code, x, z, pitch, ground):
    """Stamp the local rock envelope or perforated tree crowns, in world units."""
    ceiling = ground.copy()
    silhouette = None
    if code == 'JOTR':
        anchors = np.fromfile(ROOT/'granite.dat', '<f4').reshape(-1, 16)
        anchors = anchors[anchors[:, 15] < 180]
        blocks = anchors[:, :12].reshape(-1, 3, 4)
        for (cx, cy, cz), (rx, ry, rz) in zip(blocks[:,:,3], np.linalg.norm(blocks[:,:,:3], axis=2)):
            if ry < .7:
                continue
            a, b = np.searchsorted(x, [cx-rx, cx+rx])
            c, d = np.searchsorted(z, [cz-rz, cz+rz])
            if a == b or c == d:
                continue
            r2 = ((x[a:b]-cx)/rx)**2 + ((z[c:d,None]-cz)/rz)**2
            h = cy + ry * np.sqrt((1.-r2).clip(0,1))
            patch = ceiling[c:d,a:b]
            np.maximum(patch, h, out=patch, where=r2 < 1.)
    elif code!='BRCA' and (ATLAS / code / 'grove.dat').stat().st_size:
        grove = np.fromfile(ATLAS / code / 'grove.dat', '<f4').reshape(-1, 8)
        xi = np.rint((grove[:,0]-x[0])/pitch).astype(int)
        zi = np.rint((grove[:,2]-z[0])/pitch).astype(int)
        m = (xi>=0) & (xi<len(x)) & (zi>=0) & (zi<len(z))
        trees = np.zeros_like(ground)
        np.maximum.at(trees, (zi[m], xi[m]), grove[m,3])
        # A sparse trunk mask and crown envelope for reflections in the road.
        # The alpha of the canopy is intentionally soft on its perimeter.
        silhouette = np.zeros((*ground.shape, 2), 'u1')
        silhouette[:,:,0] = np.rint(255.*blur(np.minimum(trees/19.,1.),.53)).astype('u1')
        # Thin treetops transmit much more light than solid rock.
        for low, radius in [(0,.9), (14,2.), (26,3.3)]:
            top = maximum_filter(np.where(trees>low, trees, 0.), int(2*round(radius/pitch)+1))
            ceiling = np.maximum(ceiling, ground + top*.58)
        if code == 'OLYM':
            # The suspended fallen trunk at Rain Arch.
            u = ((x[None,:]+89.27)*21.29-(z[:,None]+220.29)*16.03) / (21.29**2+16.03**2)
            r2 = (x[None,:]+89.27-21.29*u)**2 + (z[:,None]+220.29+16.03*u)**2
            ceiling = np.maximum(ceiling, ground + 9.*((r2<4.) & (u>0.) & (u<1.)))
        silhouette[:,:,1] = np.rint(blur((ceiling-ground)*5.7,.77).clip(0,255)).astype('u1')
    return blur(ceiling,.53), silhouette


def bake(code):
    line, dem, res, ox, oz, sun = grids(code)
    pitch = .92 if code in ('JOTR', 'OLYM') else 1.6
    def axis(col):
        return np.arange(np.floor(col.min()-120), np.ceil(col.max()+120), pitch, dtype='f8').astype('f')
    x, z = axis(line[:,0]), axis(line[:,2])
    xx, zz = np.meshgrid(x,z)
    h = map_coordinates(dem, [oz+zz/res, ox+xx/res], order=1, mode='nearest')
    # Fix the graded road bed before computing slope and solid angles.
    dist, i = cKDTree(line[:,[0,2]]).query(np.stack((xx,zz), -1), distance_upper_bound=14.)
    road = line[np.minimum(i,len(line)-1),1]
    h += (road-h)*np.clip((13.-dist)/7.,0.,1.)
    top, trees = blockers(code,x,z,pitch,h)
    sy, sx = np.gradient(blur(top,1.2),pitch)
    dx, up, dz = np.asarray(sun)/np.linalg.norm(sun)
    incidence = np.maximum(0.,up-dx*sx-dz*sy)/np.sqrt(1.+sx*sx+sy*sy)
    def offset(a, u, v, r):
        # Drop the edge strip after gathering. No wrapped samples reach the track.
        return np.roll(a, (-round(v*r/pitch),-round(u*r/pitch)), axis=(0,1))
    high = np.full_like(h, -100)
    for r in (2,4,6,8,11,15,20,26,34,43,55,71,92,112):
        high = np.maximum(high, offset(top,dx,dz,r)-up*r)
    sunlit = np.clip(.58+(top-high)*.24,0.,1.)
    flux = blur(incidence*sunlit,1.65/pitch)
    view = np.zeros_like(h)
    east, south, returned = np.zeros_like(h), np.zeros_like(h), np.zeros_like(h)
    # Integrate the rising horizon. Only the part of each slope that clears
    # all nearer slopes can contribute reflected light from that direction.
    for theta in np.arange(12)*np.pi/6:
        u, v = np.cos(theta), np.sin(theta)
        horizon = np.zeros_like(h)
        incoming = np.zeros_like(h)
        for r in (3,5,8,12,18,27,39,58,86):
            height = np.maximum(0., offset(top,u,v,r)-h-1.1)
            level = height / np.sqrt(height*height+r*r)
            delta = np.maximum(0., level-horizon)
            incoming += delta * offset(flux,u,v,r)
            horizon += delta
        view += (1.-horizon*horizon)/12.
        east += u*incoming/12.
        south += v*incoming/12.
        returned += incoming/12.
    field = np.stack([.5+east*2.,.5+south*2.,.84*flux+returned*1.6,view],-1)
    pixels = np.rint(blur(field,(1.55/pitch,1.55/pitch,0.)).clip(0.,1.)*255).astype('u1')
    valid = dist < 7.
    print(code, pixels.shape, 'lane p10/p90',np.percentile(pixels[valid],[10,90],axis=0).astype(int).tolist(), flush=True)
    if trees is not None:
        pixels = np.concatenate((pixels.ravel(), trees.ravel()))
    header = struct.pack('<IIIfff',len(x),len(z),pixels.nbytes,x[0]-.5*pitch,z[0]-.5*pitch,pitch)
    (OUT/(code+'.dat')).write_bytes(header+zlib.compress(pixels.tobytes(),9))


if __name__ == '__main__':
    parks = ['JOTR','BRCA'] + sorted(p.parent.name for p in ATLAS.glob('*/line.dat'))
    for key in sys.argv[1:] or parks:
        bake(key)

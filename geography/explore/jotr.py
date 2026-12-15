"""Restore NAIP canopy patches cropped out for the race road in Hidden Valley.

Run after geography/prepare.py and geography/trees.py. The packed game already
contains the output. Stores pixel centres as offsets in metres to preserve
precision at UTM northings over three million. Source data stays offline.
"""
from pathlib import Path
import sys
import json
import zlib
import struct
import numpy as np

DATA = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(DATA / 'libs'))
from footpaths import blocks, Projection
from scipy.ndimage import gaussian_filter, maximum_filter
from scipy.spatial import cKDTree

def restored_grid():
    """Read heights at pixel centres, including the trail-edge blend."""
    buf = zlib.decompress((DATA.parent/'explore/JOTR_path.dat').read_bytes()[4:])
    samples, _, _, datum, boards = struct.unpack_from('<IfffI',buf)
    start = 20 + 8*boards + 20*samples + 2048**2
    grid = np.full((1000,1000),np.nan)
    # Paths and road vertices use the same indices as the Godot terrain loader.
    for j,(v,rows,cols) in enumerate(blocks('JOTR')):
        if start == len(buf): break
        idx,count = struct.unpack_from('<II',buf,start)
        if j != idx: continue
        cells = np.frombuffer(buf,'<i4',count,start+8)
        h = np.frombuffer(buf,'<f4',count*5,start+8+count*4).reshape(-1,5)[:,0]
        start += 8 + 24*count
        if rows==2: continue
        uv = v[cells,::2]/1.62 + 499.5
        near = np.rint(uv).astype(int)
        keep = np.abs(uv-near).max(axis=1)<.001
        grid[near[keep,1],near[keep,0]] = datum + h[keep]/1.62
    assert start==len(buf)
    return grid

def infill():
    # Use local 1 m windows. The DEM in the game is also the height source for
    # rendering. Cells at the four tile boundaries are outside the survey belt.
    dem = np.fromfile(DATA.parent/'elevation.dat','<f4').reshape(1200,1200)
    win = np.s_[2000:3000, :1000]
    ndvi = np.load(DATA/'ortho/ndvi.npy', mmap_mode='r')[win]
    red = np.load(DATA/'ortho/rgb.npy', mmap_mode='r')[win][:,:,0].astype(float)
    assert ndvi.shape == red.shape == (1000, 1000)
    slope = np.hypot(*np.gradient(dem[100:1100,100:1100]))
    # NDVI is the positive NIR-minus-red contrast in the 4-band aerial.
    # A local maximum and visible canopy contrast provide independent checks.
    fine = gaussian_filter(ndvi, .42)
    contrast = gaussian_filter(red,3.1) - red
    local = (fine == maximum_filter(fine, 3))
    r,c = np.where(local & (fine > .022) & (contrast > 8.) & (slope < .46))
    pos = np.c_[c - 499.5, 499.5 - r]
    plants = np.fromfile(DATA.parent/'forest.dat','<f4').reshape(-1,9)
    occupied = cKDTree(np.c_[plants[:,0]-500.,2500.-plants[:,1]])
    trace = json.loads((DATA/'hidden-valley.geojson').read_text())
    ll = trace['features'][0]['geometry']['coordinates']
    project = Projection(26911).project
    xy = np.array([project(lon,lat) for lon,lat in ll]) - [576500.,3764100.]
    arc = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(xy,axis=0),axis=1))]
    line = np.arange(0.,arc[-1],.1)
    dist = cKDTree(np.column_stack([np.interp(line,arc,v) for v in xy.T])).query(pos)[0]
    safe = (dist >= 1.45) & (dist <= 5.) & (occupied.query(pos)[0] >= 1.42)
    # Use the aerial only as a guide to growth and shade. It cannot give
    # individual species. Represent these small patches as low desert scrub.
    roots = restored_grid()
    for i in np.where(safe)[0]:
        y,x = r[i],c[i]
        green = np.clip(fine[y,x]*5.,0.,1.)
        dark = np.clip(contrast[y,x]/110.,0.,1.)
        width = min(.60+.76*green+.22*dark, (dist[i]-.78)/.94)
        size = .50+.48*green+.41*dark
        yield [*pos[i],width,size,roots[y,x],ndvi[y,x]]
    # The original trees and shrubs are already in the scene. Repair the
    # few roots that sat on the side of a road cut, without duplicating them.
    for x,z,prior in plants[:,:3]:
        ix,iy = int(x),int(z)-2000
        if not (0<=ix<1000 and 0<=iy<1000): continue
        if abs(roots[iy,ix]-prior) > .016:
            yield [x-500.,2500.-z,0.,0.,roots[iy,ix],ndvi[iy,ix]]

if __name__=='__main__':
    points = np.array(list(infill()), dtype='<f4')
    assert points.shape[1] == 6 and np.isfinite(points).all()
    points.tofile(DATA.parent/'explore'/'jotr_canopy.dat')
    print('Hidden Valley canopy patches',sum(points[:,2]>0),'existing roots adjusted',sum(points[:,2]==0))
    dem = np.fromfile(DATA.parent/'elevation.dat','<f4').reshape(1200,1200)
    # Infer a pair of orthogonal directions for weathering textures.
    dz,dx = np.gradient(gaussian_filter(dem[330:880,355:912],.76))
    grade = np.hypot(dx,dz)
    moment = np.average(np.exp(4j*np.arctan2(dz,dx)), weights=np.where(grade>.8,grade**1.5,0.))
    print('Slope orientation (degrees mod 90)',np.degrees(np.angle(moment)/4))

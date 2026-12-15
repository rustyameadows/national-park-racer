"""Build the visitor's map and surface masks in the same UTM frame as the game.

Use the federal data alongside footpaths.py. Only the optional JOTR imagery
needs a local cache, see README. Runtime reads the offline .dat files.
"""
import json
import struct
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy.ndimage import (binary_closing, binary_fill_holes, distance_transform_edt,
                           gaussian_filter, label, map_coordinates)
from footpaths import here, root, tour, Projection, AREA

PPM = 3
TERRAIN = {'Earth': 1, 'Unknown': 1, 'Native': 1, 'Wood': 2,
           'Asphalt': 3, 'Concrete': 3}


def lerp(a, b, u):
    return a+(b-a)*u[..., None]


def shade(code, dem, veg, water, side, main):
    # Oblique light from the NW, inked contours at useful local intervals.
    surface = gaussian_filter(dem, 1.15)
    dz, dx = np.gradient(surface)
    sun = (.76+.453*(dx+dz))/np.sqrt(1+dx**2+dz**2)
    step = {'JOTR': 10., 'OLYM': 2., 'YOSE': 1.}[code]
    step = np.where(surface > (1224 if code == 'YOSE' else 213) if code != 'JOTR'
                    else np.zeros_like(dem, bool), 15., step)
    level = np.abs((surface/step+.5) % 1-.5)*step
    ink = np.exp(-np.square(level/(.011*step + .62*np.hypot(dx, dz))))
    if code == 'JOTR':
        base = lerp(np.array([250., 216., 160.]), np.array([138., 157., 104.]), veg*.59)
        rock = np.array([214., 145., 92.])
    else:
        base = lerp(np.array([244., 229., 178.]), np.array([107., 162., 120.]), veg)
        rock = np.array([202., 184., 158.])
    base = lerp(base, rock, np.clip(np.hypot(dx, dz)-.25, 0., .8))
    paper = base * (.997+.47*(sun-.73)-.137*ink)[..., None]
    paper = lerp(paper, np.array([79., 153., 174.]), water)
    # A border and light center for paths beyond the guided circuit.
    for distance, width, rgb in [(side, 2.16, [94., 104., 85.]),
                                 (side, 1.02, [255., 245., 209.]),
                                 (main, 3.36, [255., 245., 210.]),
                                 (main, 2.05, [167., 63., 34.])]:
        paper = lerp(paper, np.array(rgb), np.clip(width+.54-distance, 0., 1.))
    return np.uint8(np.clip(paper, 0., 255.))


def low_water(code, x, z, dem, green, nir, main, side):
    # Seasonal and deliberately conservative. Require both dark NIR and
    # low channel elevations. A dark tree crown alone cannot create water.
    if code=='JOTR':
        return np.zeros_like(dem)
    if code=='YOSE':
        # The gently westward-falling Merced in this limited extent.
        bank = (z > 151.) & (dem < 1205.89 + x*.00125)
        core = (nir < 78.) & (nir < green*.94) & bank
        near = distance_transform_edt(~core)
        wet = (near < 11.) & bank
    else:
        low = (dem < 185.) & (z > 143.)
        wet = (nir < 67.) & (nir < .85*green) & low
        wet = binary_closing(wet, iterations=2)
    groups, n = label(wet)
    valid = np.bincount(groups.ravel()) >= (220 if code=='OLYM' else 610)
    valid[0] = False
    areas = binary_fill_holes(valid[groups])
    # The map, surface shader and tire solver all read this same field.
    depth = gaussian_filter(distance_transform_edt(areas), .9)
    return np.clip(depth/3.1, 0., 1.) * np.clip((np.minimum(main,side)-1.45)*1.47,0.,1.)


def features(code, project, off, size):
    doc = json.loads((here/(code+'-connections.json')).read_text())
    line = here.parent/'hidden-valley.geojson' if code=='JOTR' else tour/'routes'/(code+'.geojson')
    main = json.loads(line.read_text())['features'][0]['geometry']['coordinates']
    items = [dict(id=0, name='Guide', surface='Earth', lonlat=main)] + doc['features']
    for i,f in enumerate(items):
        path = np.array([project(*pt[:2]) for pt in f['lonlat']])
        # The approach and the circuit are parts of the same NPS feature.
        if code=='JOTR' and f['id']==32593 and len(path)>386:
            assert np.linalg.norm(path[386]-project(*main[0][:2])) < .02
            path = path[386:]
        length = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
        s = np.arange(0.,length[-1]+.04,.075)
        uv = np.stack([np.interp(s,length,t) for t in path.T],axis=1)-off
        inside = ((uv>=0)&(uv<size)).all(axis=1)
        if not inside.any():continue
        yield (0 if i==0 else TERRAIN[f['surface']], uv[inside], f['name'])


def build(code, cache):
    local = code=='JOTR'
    meta = dict(origin=[576500.,3764100.], crs=26911) if local else json.loads(
        (root/'atlas'/code/'profile.dat').read_text())
    e,n = meta['origin']
    proj = Projection(meta['crs'])
    def xy(lon,lat):
        a,b = proj.project(lon,lat)
        return a-e,n-b
    west,north,size = AREA[code]
    off = np.array([west,north])
    x,z = np.meshgrid(west+np.arange(size)+.5,north+np.arange(size)+.5)
    if local:
        dem = np.fromfile(root/'elevation.dat','<f4').reshape(1200,1200)
        dem = dem[120:-120,120:-120]
        rgb = np.load(cache/'rgb.npy',mmap_mode='r')[2020:2980,20:980].astype('f')
        nir = np.load(cache/'nir.npy',mmap_mode='r')[2020:2980,20:980].astype('f')
    else:
        def read(name):
            a = np.load(tour/'terrain'/code/(name+'.npy'))
            def sample(t):
                return map_coordinates(t.astype('f'),(679.5+z*.5,679.5+x*.5),order=1)
            return np.stack([sample(t) for t in a.transpose(2,0,1)],axis=2) if a.ndim==3 else sample(a)
        dem, rgb, nir = read('dem'), read('rgb'), read('nir')
    red, green = rgb[:,:,0],rgb[:,:,1]
    index = (nir-red)/np.maximum(1.,nir+red)
    veg = np.clip((gaussian_filter(index,2.55)+(.053 if local else -.036))*
                  (4.9 if local else 2.16),0.,1.)
    tex = size*PPM
    kind = np.zeros((tex,tex),'u1')
    route = np.ones((size,size),bool)
    count,length = 0,0.
    for k,uv,title in features(code,xy,off,size):
        if k==0:
            i,j = np.floor(uv).astype(int).T
            route[j,i] = False
        else:
            i,j = np.floor(uv*PPM).astype(int).T
            kind[j,i] = k
            count+=1
            length+=len(i)*.075
    main = distance_transform_edt(route)
    dist,ix = distance_transform_edt(kind==0,return_indices=True)
    which = kind[ix[0],ix[1]]
    del ix
    dist = (dist/PPM).astype('f')
    side = dist[1::PPM,1::PPM]
    water = low_water(code,x,z,dem,green,nir,main,side)
    relief = shade(code,dem,veg,water,side,main)
    # Coverage uses tenths of the line width for soft edges. Outside the
    # paths only the water and grass fields need CPU access.
    width = np.asarray([0.,.68,1.06,1.25],dtype='f')[which]
    strength = 255.*np.clip(.5+(width-dist)/.48,0.,1.)
    which[dist>width+.68] = 0
    surface = np.stack([strength,which*64],2).astype('u1')
    # Store UTM -> latitude, longitude coefficients as local samples in
    # 1e-7 degrees. This preserves precision even on a float32 engine.
    grid = np.linspace(0,size,5)
    ll = [proj.lonlat(e+west+u,n-north-v)[::-1] for v in grid for u in grid]
    raw = struct.pack('<iii',west,north,size)+np.rint(np.array(ll)*1.e7).astype('<i4').tobytes()
    raw += surface.tobytes()+np.uint8(water*255).tobytes()
    raw += np.uint8(np.clip(gaussian_filter(veg,1.4)*15,0.,15.)).tobytes()
    raw += relief.tobytes()
    dest = root/'explore'/(code+'_field.dat')
    dest.write_bytes(struct.pack('<I',len(raw))+zlib.compress(raw,8))
    print(code, count, 'connections,',round(length),'m sampled,',int((water>.75).sum()),
          'm² open water,',dest.stat().st_size,'bytes',flush=True)

if __name__=='__main__':
    folder=Path(sys.argv[1]) if len(sys.argv)>1 else here.parent/'ortho'
    for area in AREA:build(area,folder)

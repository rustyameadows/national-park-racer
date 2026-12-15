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
from scipy.spatial import cKDTree
from footpaths import here, root, tour, Projection, AREA, hidden_grid

PPM = 2
TERRAIN = {'Earth': 1, 'Unknown': 1, 'Native': 1, 'Wood': 2,
           'Asphalt': 3, 'Concrete': 3}


def lerp(a, b, u):
    return a+(b-a)*u[..., None]


def shade(code, dem, veg, water, side, main, road):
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
    # Roads and paths follow different weights and inks.
    paper = lerp(paper, np.array([111.,107.,94.]), road)
    # A border and light center for paths beyond the guided circuit.
    for distance, width, rgb in [(side, 3.32, [94., 104., 85.]),
                                 (side, 1.98, [255., 245., 209.]),
                                 (main, 3.36, [255., 245., 210.]),
                                 (main, 2.05, [167., 63., 34.])]:
        paper = lerp(paper, np.array(rgb), np.clip(width+.54-distance, 0., 1.))
    return np.uint8(np.clip(paper, 0., 255.))


def low_water(code, x, z, dem, green, nir, main, side, street):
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
        # The 2 m creek bed winds from the falls toward the Merced.
        # Restrict to its low, narrow trough. DEM + dark infrared at
        # intervals allow a short gap under the bridge and canopy.
        trough = (x>-389.) & (x< -180.) & (z> -139.) & (z<269.)
        trough &= dem < 1206.18-z*.0038
        pool = (nir<62.) & (green>nir*.87) & trough
        wet |= trough & (distance_transform_edt(~pool)<17.)
    else:
        # The Hoh comes down from the east. Sample the low swath on
        # this grid rather than using one altitude threshold for 2 km.
        low = (dem < 180.12 + x*.0087) & (z > np.minimum(184., 800.-x*.99))
        # Blacktop and conifer shadows can be as dark as the river.
        # Require a green-reflective core in the low, open channel.
        core = (green>77.) & (nir<57.) & (nir<green*.56) & low
        near = distance_transform_edt(~core)
        wet = (nir < 73.) & (nir < .85*green) & (near<9.) & low
        wet = binary_closing(wet, iterations=3)
    groups, n = label(wet)
    valid = np.bincount(groups.ravel()) >= (220 if code=='OLYM' else 610)
    valid[0] = False
    areas = binary_fill_holes(valid[groups])
    if code=='OLYM':
        # Keep the Hoh access road and parking clear. In Yosemite
        # Sentinel Bridge spans the water and has its own deck.
        areas &= street>4.75
    # The map, surface shader and tire solver all read this same field.
    depth = gaussian_filter(distance_transform_edt(areas), .9)
    # Keep mapped fords clear. At the three modelled crossings the
    # pavement or timber is separate, so water continues underneath.
    pool = np.clip(depth/3.1,0.,1.)
    clear = np.clip((np.minimum(main,side)-1.45)*1.47,0.,1.)
    if code=='OLYM':
        # A low, canopy-covered reach of Taft Creek between the
        # parking loop and the bank. Restrict the estimate to shallows.
        reach = (-191.<x)&(x< -87.)&(z>151.)&(z<217.)&(dem<176.39)
        border = np.minimum(np.minimum(x+191.,-87.-x),np.minimum(z-151.,217.-z))
        stream = gaussian_filter(np.clip((176.43-dem)*3.,0.,.72)*reach,1.1)
        pool = np.maximum(pool,stream*np.clip(border*.08,0.,1.))
        clear[(x> -134.)&(x< -124.)&(z<166.)&(z>154.)] = 1.
    if code=='YOSE':
        clear[(x>130.)&(x<162.)&(z<240.)&(z>191.)] = 1.
        clear[(x> -357.)&(x< -328.)&(z<7.)&(z> -24.)] = 1.
    return pool*clear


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


def streets(code, project, off, size):
    # Only the centerlines come from the NPS-sourced USGS layer. These
    # are game widths, lane treatments and surface choices, not an
    # inventory of vehicle access, legal restrictions or marked lanes.
    doc = json.loads((here/(code+'-roadway.json')).read_text())
    out = []
    for f in doc['features']:
        name = f['name'] or ''
        if name=='Park' and code=='JOTR':
            name = 'Park Boulevard'
        category = 4
        if f['layer']==31 or name in ['Park Boulevard','Hoh Road']:
            category = 6
        elif code=='JOTR' and name=='Hidden Valley Campground':
            category = 7
        elif 'Parking' in name or 'Campground' in name or name=='Intersection Rock':
            category = 5
        path = np.array([project(*pt[:2]) for pt in f['lonlat']])
        length = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
        s = np.arange(0.,length[-1]+.04,.075)
        xz = np.stack([np.interp(s,length,t) for t in path.T],axis=1)
        here_px = xz - off
        inside = ((here_px>=0)&(here_px<size)).all(axis=1)
        if not inside.any():continue
        rec = [f['id'],name,category,path.round(3).ravel().tolist()]
        yield (rec, here_px[inside])


def markings(major, size):
    # Encode signed metres to the nearest arterial. Unlike an unsigned
    # distance, this interpolates continuously under a narrow paint line.
    ras = np.zeros((size,size),'u1')
    if not major:return ras
    seeds = np.concatenate([a[::10] for a in major])
    tangents = np.concatenate([np.gradient(a,axis=0)[::10] for a in major])
    tangents /= np.maximum(1.e-6,np.linalg.norm(tangents,axis=1,keepdims=True))
    index = cKDTree(seeds)
    for start in range(0,size,128):
        v,u = np.mgrid[start:min(start+128,size),:size]
        xz = np.stack([u.ravel(),v.ravel()],axis=1)+.5
        d,j = index.query(xz,distance_upper_bound=7.1)
        ok = np.isfinite(d)
        nearest = j[ok]
        delta = xz[ok]-seeds[nearest]
        offset = (delta*tangents[nearest,::-1]*[-1.,1.]).sum(axis=1)
        ras[v.ravel()[ok],u.ravel()[ok]] = np.uint8(np.rint(128.+offset*16.))
    return ras


def burn(source, width):
    # Cap the working set by keeping the distance field only for one
    # paint layer at a time. Return strength and nearest class together.
    dist,ix = distance_transform_edt(source==0,return_indices=True)
    which = source[ix[0],ix[1]]
    dist = (dist/PPM).astype('f')
    radius = np.asarray(width,dtype='f')[which]
    strength = np.uint8(255.*np.clip(.5+(radius-dist)/.57,0.,1.))
    which[dist>radius+.85] = 0
    return strength,which,dist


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
    x,z = np.meshgrid(west+np.arange(size,dtype='f')+.5,north+np.arange(size,dtype='f')+.5)
    if local:
        dem = hidden_grid(cache.parent/'dem')[2048+north:2048+north+size,2048+west:2048+west+size]
        win = np.s_[2500+north:2500+north+size,500+west:500+west+size]
        rgb = np.load(cache/'rgb.npy',mmap_mode='r')[win].astype('f')
        nir = np.load(cache/'nir.npy',mmap_mode='r')[win].astype('f')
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
    strength,which,dist = burn(kind,[0.,.68,1.06,1.25])
    side = dist[1::PPM,1::PPM].copy()
    del dist
    surface = np.stack([strength,which*64],axis=2)
    del strength,which
    kind.fill(0)
    lines,major = [],[]
    total_m = .0
    for rec,path in streets(code,xy,off,size):
        lines.append(rec)
        if rec[2]==6:major.append(path)
        total_m+=len(path)*.075
        i,j = np.floor(path*PPM).astype(int).T
        kind[j,i] = rec[2]
    strength,which,dist = burn(kind,[0.,0.,0.,0.,3.07,2.37,3.81,2.30])
    # Terrain paths stay visible through the transparent outer fringe.
    draw = (which>0) & ((strength>0)|(surface[:,:,0]==0))
    surface[:,:,0][draw] = strength[draw]
    tags = np.array([0,0,0,0,224,224,252,207],dtype='u1')
    surface[:,:,1][draw] = tags[which[draw]]
    road = np.clip((6.5-dist[1::PPM,1::PPM])/2.7,0.,1.)*.94
    street = dist[1::PPM,1::PPM].copy()
    del kind,strength,which,dist,draw
    center = markings(major,size)
    water = low_water(code,x,z,dem,green,nir,main,side,street)
    relief = shade(code,dem,veg,water,side,main,road)
    # Store UTM -> latitude, longitude coefficients as local samples in
    # 1e-7 degrees. This preserves precision even on a float32 engine.
    grid = np.linspace(0,size,5)
    ll = [proj.lonlat(e+west+u,n-north-v)[::-1] for v in grid for u in grid]
    raw = struct.pack('<iii',west,north,size)+np.rint(np.array(ll)*1.e7).astype('<i4').tobytes()
    raw += surface.tobytes()+np.uint8(water*255).tobytes()
    raw += np.uint8(np.clip(gaussian_filter(veg,1.4)*15,0.,15.)).tobytes()
    raw += relief.tobytes()
    raw += center.tobytes()
    raw += json.dumps(lines,separators=(',',':')).encode('utf-8')
    print(code,len(lines),'road centerlines',round(total_m),'m in bounds',flush=True)
    dest = root/'explore'/(code+'_field.dat')
    dest.write_bytes(struct.pack('<I',len(raw))+zlib.compress(raw,8))
    print(code, count, 'connections,',round(length),'m sampled,',int((water>.75).sum()),
          'm² open water,',dest.stat().st_size,'bytes',flush=True)

if __name__=='__main__':
    folder=Path(sys.argv[1]) if len(sys.argv)>1 else here.parent/'ortho'
    for area in AREA:build(area,folder)

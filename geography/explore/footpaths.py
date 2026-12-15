"""Rebuild three non-race trails from the archived federal linework and USGS terrain.
Run with python3 + numpy, scipy and libPROJ. See README.md for coverage.
"""
import json, struct, sys, zlib
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt

here = Path(__file__).resolve().parent
root = here.parents[1]
tour = here.parent/'tour'
sys.path.insert(0,str(tour/'terrain'))
from projection import Projection

def floats(v):
    return np.ascontiguousarray(v,dtype='<f4').tobytes()

def blocks(code):
    # Match terrain.gd or atlas/land.gd exactly, including vertical hems.
    local = code == 'JOTR'
    raw = (root/'mesh.dat').read_bytes() if local else zlib.decompress(
        (root/'atlas'/code/'terrain.dat').read_bytes()[4:])
    i = 0
    while i < len(raw):
        if local:
            rows,cols = struct.unpack_from('<II',raw,i)
            i += 8
        else:
            rows = cols = 35
            i += 4
        n = rows*cols
        yield np.frombuffer(raw,'<f4',n*3,i).reshape(-1,3),rows,cols
        i += n*40
    assert i == len(raw)


def relief(code, path, sample, datum):
    # The journal displays a 516 by 361 unit panel. Preserve the exact same
    # world-to-page transform as Journal.project(), including the margins.
    px = 2
    width, height = 516*px, 361*px
    lo, hi = path.min(0), path.max(0)
    center = (lo+hi)*.5
    scale = min(np.array([505.,323.])/(hi-lo))*px
    x = (np.arange(width)+.5-width/2)/scale + center[0]
    z = (np.arange(height)+.5-height/2)/scale + center[1]
    x,z = np.meshgrid(x,z)
    dem = sample(np.c_[x.ravel(),z.ravel()]).reshape(x.shape)+datum
    # Northwest illumination with contours at one interval per real metre
    # on the meadow, two in the Hoh, and ten on the Mojave rock formations.
    smooth = gaussian_filter(dem,1.4)
    dz,dx = np.gradient(smooth,1./scale)
    nx = (dx+dz)*.707
    light = (.77 + nx*.64) / np.sqrt(1+dx*dx+dz*dz)
    interval = dict(JOTR=10.,OLYM=2.,YOSE=1.)[code]
    level = np.abs((smooth/interval+.5)%1-.5)*interval
    ink = np.exp(-np.square(level/(.013*interval+np.hypot(dx,dz)/scale)))
    h = np.clip(.37+(smooth-np.percentile(dem,4))/max(3.,np.ptp(dem))*.55,0.,1.)
    relief = np.clip(.69 + (light-.77)*.73 + (h-.5)*.45 - .36*ink,0.,1.)
    shadow = np.array([168,124,83]) if code=='JOTR' else np.array([85,132,109])
    paper = np.array([254,240,204])
    rgb = np.uint8(shadow+(paper-shadow)*relief[:,:,None])
    buf = rgb.tobytes()
    (root/'explore'/(code+'_relief.dat')).write_bytes(zlib.compress(buf,9))

def build(code):
    local = code == 'JOTR'
    if local:
        geom = here.parent/'hidden-valley.geojson'
        proj = Projection(26911)
        origin, scale, datum, res = [576500,3764100],1.62,1270,1
        dem = np.fromfile(root/'elevation.dat','<f4').reshape(1200,1200)
    else:
        geom = tour/'routes'/(code+'.geojson')
        m = json.loads((root/'atlas'/code/'profile.dat').read_text())
        origin, scale, datum, res = m['origin'],m['scale'],m['datum'],2
        proj = Projection(m['crs'])
        dem = np.load(tour/'terrain'/code/'dem.npy')
    def sample(p):
        return map_coordinates(dem, (dem.shape[0]-1)/2 + p[:,::-1].T/res,
                               order=1, mode='nearest').astype('d') - datum
    def xy(pt):
        return (np.array(proj.project(*pt[:2]))-origin)*[1,-1]
    coords = json.loads(geom.read_text())['features'][0]['geometry']['coordinates']
    src = np.array([xy(pt) for pt in coords])
    assert np.linalg.norm(src[0]-src[-1]) < .02
    chain = np.r_[0., np.linalg.norm(np.diff(src,axis=0),axis=1).cumsum()]
    length = chain[-1]
    s = np.linspace(0,length,round(length*8),endpoint=False)
    path = np.array([np.interp(s,chain,col) for col in src.T]).T
    # Uniform path samples preserve bends. Smooth only camera motion at runtime.
    y = sample(path)
    relief(code,path,sample,datum)
    geo = np.array([np.interp(s,chain,col) for col in np.array(coords)[:,:2].T]).T
    wood = []
    if code=='YOSE':
        for oid,kind,a,b in json.loads((here/'surfaces.json').read_text()):
            if kind != 'Wood': continue
            ends = []
            for pt in (a,b):
                dist = np.linalg.norm(src-xy(pt),axis=1)
                assert dist.min()<.05
                ends.append(chain[dist.argmin()])
            wood.append(sorted(ends))
        assert len(wood)==2
    # Rasterize dense centreline and encode a metric distance field for the soil shader.
    extent = 2048
    width = np.ceil(abs(path).max()+10)*2
    ng = np.arange(0,length,.032)
    mask = np.ones((extent,extent),bool)
    x,z = [np.floor((np.interp(ng,chain,col)/width+.5)*extent).astype(int) for col in src.T]
    mask[z,x] = False
    dist = distance_transform_edt(mask)*width/extent
    buf = bytearray(struct.pack('<IfffI',len(s),length,width,datum,len(wood)))
    buf += floats(wood)+floats(np.c_[path[:,0],y,path[:,1]]*scale)
    buf += np.rint(geo*1e7).astype('<i4').tobytes()
    buf += np.clip(dist*100,0,255).astype('u1').tobytes()
    # Restore DEM grades right through the path. Ease the perimeter to match
    # the original terrain and its existing vegetation outside the trail.
    tree = cKDTree(path)
    modified = 0
    for i,(v,rows,cols) in enumerate(blocks(code)):
        p = v[:,::2].astype('d')/scale
        if abs(p.mean(0)).max() > width/2+100: continue
        nearest = tree.query(p,distance_upper_bound=5.6)[0]
        use = np.flatnonzero(nearest<5.5)
        if not use.size: continue
        pt = p[use]
        a = np.clip((5.5-nearest[use])/2,0,1)
        a *= a*(3-2*a)
        dy = np.zeros(len(p))
        if local and rows==2:
            dy[cols:]=(v[cols:,1]-v[:cols,1])/scale
        if not local:
            dy.reshape(rows,cols)[[0,-1],:] = -1.52
            dy.reshape(rows,cols)[:,[0,-1]] = -1.52
        y0 = sample(pt)+dy[use]
        h = v[use,1]*(1-a)+y0*scale*a
        nx = sample(pt-[.5,0])-sample(pt+[.5,0])
        nz = sample(pt-[0,.5])-sample(pt+[0,.5])
        normal = np.c_[nx,np.ones_like(nx),nz]
        normal /= np.linalg.norm(normal,axis=1)[:,None]
        buf += struct.pack('<II',i,len(use))
        buf += use.astype('<i4').tobytes()+floats(np.c_[h,normal,a])
        modified += len(use)
    out = root/'explore'/(code+'_path.dat')
    out.write_bytes(struct.pack('<I',len(buf))+zlib.compress(buf,9))
    print(code,length,'m',len(s),'samples',modified,'vertices',wood,out.stat().st_size,flush=True)

if __name__=='__main__':
    for park in ['JOTR','OLYM','YOSE']:build(park)

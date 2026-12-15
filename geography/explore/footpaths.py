"""Rebuild three non-race trails from the archived federal linework and USGS terrain.
Run with python3 + numpy, scipy and libPROJ. See README.md for coverage.
"""
import json, struct, sys, zlib
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from scipy.ndimage import map_coordinates, distance_transform_edt

here = Path(__file__).resolve().parent
root = here.parents[1]
tour = here.parent/'tour'
sys.path.insert(0,str(tour/'terrain'))
from projection import Projection

def floats(v):
    return np.ascontiguousarray(v,dtype='<f4').tobytes()

def blocks(code, grading=False):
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
        result = np.frombuffer(raw,'<f4',n*3,i).reshape(-1,3),rows,cols
        if grading:
            color = np.frombuffer(raw,'<f4',n*4,i+n*24).reshape(-1,4)
            # The source meshes record all racing cuts in alpha (Mojave)
            # or blue (atlas). Includes the sand fork and jump approach.
            result += (color[:,3 if local else 2] < .99999,color)
        yield result
        i += n*40
    assert i == len(raw)


# Shared with field.py. Camera probes and driveable shoulders fit inside
# the outermost full-resolution tiles, including north of the meadow.
AREA = {'JOTR': (-480, -480, 960), 'OLYM': (-480, -480, 1216),
        'YOSE': (-640, -800, 1280)}


def mesh_normals(sample, points):
    nx = sample(points-[.5,0])-sample(points+[.5,0])
    nz = sample(points-[0,.5])-sample(points+[0,.5])
    normal = np.c_[nx,np.ones_like(nx),nz]
    return normal/np.linalg.norm(normal, axis=1)[:,None]


def atlas_tile(start, size, color, sample, scale):
    # Beyond a lap's sightlines the atlas falls back to 4 or 8 m cells.
    # Use the full 2 m grid here. The same mesh goes to the renderer and
    # the contact sampler. Keep the perimeter lip below the walking plane.
    steps = int(size//2)
    n = steps+3
    u = np.arange(-1,steps+2).clip(0,steps)
    p = np.stack(np.meshgrid(u,u),axis=-1).reshape(-1,2)*2.
    st = 1+p.T[::-1]*(32./size)
    tone = np.stack([map_coordinates(c.reshape(35,35),st,order=1) for c in color.T],axis=1)
    tone[:,2] = 1.
    p += start
    h = sample(p)
    h.reshape(n,n)[[0,-1],:] -= 2.67
    h.reshape(n,n)[:,[0,-1]] -= 2.67
    # A negative count identifies a complete tile instead of sparse edits.
    return (struct.pack('<i',-n)+floats(np.c_[p[:,0],h,p[:,1]]*scale)
            +floats(mesh_normals(sample,p))+floats(tone))


def seam_heights(code, sample, points, width):
    # Stitch both sides to a common piecewise-linear edge. Only the edge
    # vertices change. Use the coarser step *at this pair of neighbours*
    # so the half-metre Mojave mesh retains its detail on the loop.
    lo = points.min(0)
    hi = points.max(0)
    rim = np.flatnonzero(((points==lo) | (points==hi)).any(axis=1))
    q = points[rim]
    day = np.array([width[int(a),int(b)] for a,b in q])
    tail = np.mod(q,day[:,None]).sum(axis=1)
    unit = ((q==lo)|(q==hi))[:,::-1].astype(float)
    a = q-unit*tail[:,None]
    b = a+unit*day[:,None]
    return rim, sample(a)+(sample(b)-sample(a))*(tail/day)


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
    # Remove the race bed everywhere, including bends and shortcut cuts
    # outside the walking corridor. Retain the original skirt thickness.
    tree = cKDTree(path)
    modified = 0
    x0,z0,side = AREA[code]
    spacing = {}
    for v,r,c in blocks(code):
        if r==2:continue
        q = np.rint(v[:,::2]/scale*2.)*.5
        lo,hi = q.min(0),q.max(0)
        if np.any(hi<[x0-14,z0-14]) or np.any(lo>[x0+side+14,z0+side+14]):continue
        step = (hi[0]-lo[0])/(c-(1 if local else 3))
        step = step if local else min(step,2.)
        # All grid boundaries lie on integer metres. The half-metre
        # Mojave vertices share their integer bin with the previous post.
        for a,b in q[((q==lo)|(q==hi)).any(axis=1)]:
            k = (int(a),int(b))
            spacing[k] = max(spacing.get(k,0.),step)
        for a in range(int(lo[0]),int(hi[0])+1):
            for b in (int(lo[1]),int(hi[1])):
                spacing[a,b] = max(spacing.get((a,b),0.),step)
        for b in range(int(lo[1]),int(hi[1])+1):
            for a in (int(lo[0]),int(hi[0])):
                spacing[a,b] = max(spacing.get((a,b),0.),step)
    for i,(v,rows,cols,cut,color) in enumerate(blocks(code,grading=True)):
        p = v[:,::2].astype('d')/scale
        q = np.rint(p*2.)*.5
        lo,hi = q.min(0),q.max(0)
        near = np.all(hi>=[x0-14,z0-14]) and np.all(lo<=[x0+side+14,z0+side+14])
        if not near and not cut.any() and abs(p.mean(0)).max() > width/2+100: continue
        if not local and near and hi[0]-lo[0]>64.:
            buf += struct.pack('<I',i)+atlas_tile(lo,hi[0]-lo[0],color,sample,scale)
            continue
        nearest = tree.query(p,distance_upper_bound=5.6)[0]
        use_mask = (nearest<5.5) | cut
        if near:
            rim, fixed = seam_heights(code,sample,q,spacing)
            use_mask[rim] = True
        use = np.flatnonzero(use_mask)
        if not use.size: continue
        pt = p[use]
        a = np.clip((5.5-nearest[use])/2,0,1)
        a *= a*(3-2*a)
        a[cut[use]] = 1.
        dy = np.zeros(len(p))
        if local and rows==2:
            dy[cols:]=(v[cols:,1]-v[:cols,1])/scale
        if not local:
            skirt = -.37-1.15*round(p[cols+2,0]-p[cols+1,0])
            dy.reshape(rows,cols)[[0,-1],:] = skirt
            dy.reshape(rows,cols)[:,[0,-1]] = skirt
        y0 = sample(pt)+dy[use]
        if near:
            offsets = np.searchsorted(use,rim)
            y0[offsets] = fixed+dy[rim]
            a[offsets] = 1.
        h = v[use,1]*(1-a)+y0*scale*a
        normal = mesh_normals(sample,pt)
        buf += struct.pack('<II',i,len(use))
        buf += use.astype('<i4').tobytes()+floats(np.c_[h,normal,a])
        modified += len(use)
    out = root/'explore'/(code+'_path.dat')
    out.write_bytes(struct.pack('<I',len(buf))+zlib.compress(buf,9))
    print(code,length,'m',len(s),'samples',modified,'vertices',wood,out.stat().st_size,flush=True)

if __name__=='__main__':
    for park in ['JOTR','OLYM','YOSE']:build(park)

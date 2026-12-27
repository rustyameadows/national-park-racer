"""High-resolution relief for the changing rim, cone, pit and sea cliffs.

One atlas supplies measured surface normals and curvature in world space.
Never treat the gaps in the 2019 point cloud as holes in the ground.
The summit and coast use terrain layers in landform.py. Fit the two
local insets, summit changes and shallow tidal margins here.
"""
from functools import lru_cache
import numpy as np
import rasterio as rio
from scipy.ndimage import distance_transform_edt, gaussian_filter

from paths import FRAME, HERE, read, digest
from landform import GRIDS, layer, smooth
from volcanic import AREAS, support, sample

ORIGIN=FRAME['HAVO']
# Match islandStrata in apple/Renderer/IslandTime.h. Packed offset from
# top left of texture, top left world x,z in metres, width, depth, pitch.
SHELVES={
    'collapse': ((0,0),(-9800,-7758),1490,1130,2),
    'Iki':      ((1520,0),(-6000,-7500),1000,1000,1),
    'edge':     ((0,1184),(9700,5500),1700,1250,1),
    'Puhimau':  ((1800,1200),(-5500,-5000),500,500,1),
}


@lru_cache
def local(name):
    data=read('terrain/local/surfaces.json')[name]
    path=HERE/'terrain/local'/(name+'.tif')
    if digest(path)!=data['sha256']:raise ValueError(name+' changed')
    with rio.open(path) as src:
        if list(src.bounds)!=data['bounds'] or src.scales[0]!=data['scale']:
            raise ValueError(name+' georeferencing')
        h,w,_=support(src.read(1))
    # Stitch relative relief into the historical 10 m sheet. Removing
    # the local median bias on gentle ground prevents a false shelf along
    # the flight boundary. The raw measured heights stay in fieldwork.
    delta=data['p05_50_95_vs_regional_m'][1]
    if abs(delta)>10:raise ValueError(name+' vertical reference')
    if name=='Puhimau':
        # The scanner can return the top and bottom of a near-vertical
        # 80 m wall in adjacent cells. Round the single-pixel staircase,
        # not the rim line or the surrounding plateau. Keep the original
        # cells in fieldwork for coverage checks.
        near=gaussian_filter(h,.82)
        h+=smooth(.42,3.4,abs(h-near))*(near-h)
    return h-delta,w,data['bounds']


def trace(e,n,altitude):
    """Apply the same vertical correction to paths and their surroundings."""
    for name in AREAS:
        h,w,bounds=local(name)
        lo,bottom,hi,top=bounds
        i=(e>lo)&(e<hi)&(n>bottom)&(n<top)
        if not i.any():continue
        target=sample(h,bounds,e[i],n[i])
        weight=sample(w,bounds,e[i],n[i])
        altitude[i]+=weight*(target-altitude[i])


@lru_cache
def vents():
    """Retain the two cones while suppressing narrow spires at the vents.

    April's photogrammetry fluctuates tens of metres over a few pixels
    near the gas sources. They are outside the road and rim-trail fits.
    Interpolate only the local relief within the flight, then reuse that
    adjustment for the coarse field, fine triangles and lighting.
    """
    h,valid=layer('collapse')
    w=valid.astype('f')
    z,x=np.ogrid[:len(h),:h.shape[1]]
    west,south,east,north=GRIDS['collapse']['bounds']
    dx=west+x*2+1-259271
    dz=north-z*2-1-2147120
    weight=smooth(1.,.33,np.hypot(dx/293.,dz/271.))
    local=gaussian_filter(h,1.44)/np.maximum(.001,gaussian_filter(w,1.44))
    broad=gaussian_filter(h,5.4)/np.maximum(.001,gaussian_filter(w,5.4))
    near=broad+3.4*np.tanh((local-broad)*.102)
    return ((near-h)*weight*w).astype('f')


def shoals(p):
    """Soften the sea floor at low, flat landings. Keep both the dry
    samples and the wet cells on the measured side of the waterline."""
    # Only the low, 10 m southern extension. The higher-resolution
    # coast at the end of the road has its own surveyed cliff faces.
    sl,(x,z)=p.selection(-6800,8000,6196,11024)
    level=.125-p.area.origin[2]
    d=p.y[sl]-level
    wet=p.kind[sl]==80
    # A flat −3.8 m bottom meeting a 20 cm shelf leaves a staircase at
    # the waterline. Fit a short underwater apron where a real slope can
    # be inferred. Leave steep cliffs and open ocean at their full depth.
    dry=(~wet).astype('f')
    amount=gaussian_filter(dry,1.13)
    height=gaussian_filter(dry*np.clip(d,0.,2.1),1.13)/np.maximum(.001,amount)
    factor=smooth(1.53,.54,height)*smooth(.024,.22,amount)*smooth(.96,.74,amount)
    factor*=smooth(0.,76.,np.minimum(np.minimum(x+6800,6196-x),np.minimum(z-8000,11024-z)))
    dist=(amount-.5)*2.91
    depth=dist*np.clip(height*.86,.36,1.1)
    target=np.where(wet,np.minimum(depth,-.064),np.clip(depth,np.maximum(.064,d-.16),d+.16))
    adjusted=d+factor*(target-d)
    assert np.array_equal(adjusted<0,d<0)
    p.y[sl]=level+adjusted


def refine(p):
    """Use the measured scarps before fitting the traverses and pullouts."""
    shoals(p)
    # Same 38 m seam as landform.surface, including outside corners.
    from landform import blend, lookup
    west,south,east,north=GRIDS['collapse']['bounds']
    e0,n0,_=p.area.origin
    sl,(x,z)=p.selection(west-e0,n0-north,east-e0,n0-south)
    e,n=np.broadcast_arrays(e0+x,n0-z)
    delta=lookup('collapse',vents(),e,n)
    _,distance=blend('collapse')
    inside=lookup('collapse',distance,e,n)-2
    edge=np.minimum(np.minimum(e-west,east-e),np.minimum(n-south,north-n))
    p.y[sl]+=delta*smooth(0.,38.,np.minimum(edge,inside))
    for name in AREAS:
        h,w,(west,south,east,north)=local(name)
        e,n,datum=p.area.origin
        sl,(x,z)=p.selection(west-e,n-north,east-e,n-south)
        bounds=[west,south,east,north]
        measured=sample(h,bounds,e+x,n-z)-datum
        weight=sample(w,bounds,e+x,n-z)
        target=p.y[sl]
        target+=weight*(measured-target)


def sheet(name):
    if name in AREAS:
        return local(name)
    spec=GRIDS[name]
    h,valid=layer(name)
    if name=='collapse':h=h+vents()
    _,idx=distance_transform_edt(~valid,return_indices=True)
    edge=distance_transform_edt(valid)*spec['pitch']
    # Blend out through unobserved areas and image boundaries. At the
    # coast an observed change from a scarp to sea level is intentional.
    rows,cols=np.ogrid[:len(h),:h.shape[1]]
    border=np.minimum(np.minimum(rows,len(h)-1-rows),np.minimum(cols,h.shape[1]-1-cols))
    blend=smooth(0,30.,np.minimum(edge,border*spec['pitch']))
    weight=blend if name=='collapse' else smooth(0,8.,np.minimum(edge,border))
    return h[tuple(idx)],weight,spec['bounds']


def detail(h,w,pitch):
    """RG encodes horizontal normal components, B a multiscale measure
    of concavity, A observation support. The 1–2 m normal and 6–40 m
    horizons stay fixed to the ground under the sun and in shadow.
    """
    z,x=np.gradient(gaussian_filter(h,.68),pitch)
    inv=.5/np.sqrt(1+x*x+z*z)
    light=np.full_like(h,.5)
    for radius,factor in [(2.2,.23),(6.,.18),(19.,.159),(41.,.134)]:
        delta=(h-gaussian_filter(h,radius/pitch))/radius
        light+=np.tanh(delta*2.3)*factor
    field=np.stack((.5-x*inv,.5-z*inv,light,w),axis=-1)
    # Invisible cells should neither dirty the mips nor cost a second
    # atlas of noise in the compressed pages.
    field[w==0]=[.5,.5,.5,0.]
    return np.rint(255*np.clip(field,0.,1.)).astype('u1')


def material():
    e,n,_=ORIGIN
    out=np.empty((2560,2560,4),'u1')
    out[:]=[128,128,128,0]
    for key,((u,v),(x,z),dx,dz,pitch) in SHELVES.items():
        h,w,bounds=sheet(key)
        if (h.shape!=(dz,dx) or bounds!=[e+x,n-z-dz*pitch,e+x+dx*pitch,n-z]):
            raise ValueError(key+' relief bounds')
        page=out[v:v+dz,u:u+dx]
        if page[...,3].any():raise ValueError(key+' overlapping material')
        page[:]=detail(h,w,pitch)
    from rimwoods import carpet
    carpet(out)
    return out.reshape(-1,4)


def summit():
    """A metre per texel across Halemaʻumaʻu. Shading only.

    RG carries band-limited slopes with extra range for the low flow fronts.
    B is signed relief at four widths. A follows the printed April lobes,
    with the broader flight difference underneath. A does not measure heat.
    Overlay is registered to the same pixel corners as the 2 m surface.
    """
    from deposits import sample as thermal
    report=read('terrain/deposits.json')
    sources=['deposits.tif','episode45.tif']
    for file,entry in zip(sources,[report,report['illustration']]):
        if digest(HERE/'terrain'/file)!=entry['sha256']:raise ValueError(file)
    with rio.open(HERE/'terrain'/sources[0]) as src:
        if (list(src.bounds)!=GRIDS['collapse']['bounds'] or src.shape!=(2260,2980)
                or list(src.scales)!=[.05,.1]):raise ValueError('Summit registration')
        height,change=src.read()
    with rio.open(HERE/'terrain'/sources[1]) as src:
        tones=thermal(src.read(1))
    valid=height>-32768
    idx=distance_transform_edt(~valid,return_distances=False,return_indices=True)
    h=height[tuple(idx)].astype('f')*.05
    del idx
    # Gas and steep slopes can corrupt comparisons between dates. Keep
    # the one-metre normals muted around the noisy western vents.
    z,x=np.ogrid[:h.shape[0],:h.shape[1]]
    dx=(x-148)/318.
    dz=(z-1631)/272.
    w=smooth(.31,1.,np.hypot(dx,dz)).astype('f')
    low=gaussian_filter(h,.61)
    broad=gaussian_filter(low,4.7)
    low+=(broad-low)*(1-w)
    gz,gx=np.gradient(low)
    slope=np.hypot(gx,gz)
    inv=.5/np.sqrt(.047+slope*slope)
    concave=np.zeros_like(h)
    for r,k in [(1.46,.129),(3.18,.15),(8.92,.126),(19.7,.064)]:
        # Preserve metre-sized levees that a 4 m mesh cannot resolve.
        delta=(low-gaussian_filter(low,r))/r
        concave+=k*np.tanh(delta*8.37)
    change=change.astype('f')*.1
    confidence=smooth(.49,.10,slope)*smooth(20.,13.,abs(change))*smooth(1040.,1016.,low)
    elevated=smooth(.22,5.92,change)*confidence
    printed=.62*smooth(23.,88.,tones)+.38*smooth(79.,215.,tones)
    bright=(.757*printed+.243*elevated)*smooth(1068.,1027.,low)
    # The shared relief weight controls the edge of the inset in Metal.
    out=np.stack([.5-gx*inv,.5-gz*inv,.5+concave,bright],axis=-1)
    out[~valid]=(.5,.5,.5,0.)
    return np.rint(255*np.clip(out,0.,1.)).astype('u1').reshape(-1,4)

"""North-up park atlas using the same colour survey, elevation and
water mask as the driving landscape. Contains modified Copernicus
Sentinel data (2025, 2026). A pixel is one palette index, rows run south.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, maximum_filter

from land import skyline
from survey import smooth


def palette(code):
    # Warm paper over older grass, slate over the younger basalt and
    # progressively cooler greens as the standing cover thickens.
    if code=='HAVO':
        colors=[[179,168,158],[204,181,134],[224,199,138],[155,181,111],[83,139,100]]
    else:
        colors=[[221,202,160],[235,215,157],[188,199,131],[144,183,120],[77,138,103]]
    garden=np.array([np.interp(np.arange(14),[0,3,6,9,13],v) for v in zip(*colors)]).T
    ink=np.vstack((garden,[47,117,131],[89,164,167]))
    light=np.linspace(-1,1,16)[None,:,None]
    ramp=ink[:,None,:]*(1.+.284*light)+12*light
    return np.rint(ramp.clip(0,255)).astype('u1').ravel().tolist()


def paint(p,bio,limits,store):
    x,z,width,height=limits
    stride={'AKAK':4,'HILO':2,'HAVO':8}[p.code]
    cols,rows=width//stride,height//stride
    xs=x+np.arange(cols)*stride
    zs=z+np.arange(rows)*stride
    # Keep both volcano entrances on one plate. Row strips bound scratch
    # space without changing a sample at the strip boundary.
    heights=np.empty((rows,cols),'f')
    pigment=np.empty_like(heights)
    water=np.zeros_like(heights,'u1')
    for j in range(0,rows,104):
        a,b=np.meshgrid(xs,zs[j:j+104])
        sl=slice(j,j+len(b))
        level=skyline(a,b,p.far)
        wet=np.where(level+p.area.origin[2]<.13,80,0)
        selected=(a>=p.x)&(a<=p.X)&(b>=p.z)&(b<=p.Z)
        if selected.any():
            i,k=(b[selected]-p.z)//p.pitch,(a[selected]-p.x)//p.pitch
            level[selected]=p.y[i,k]
            wet[selected]=p.kind[i,k]
        heights[sl]=level
        water[sl]=wet
        green,canopy=bio.at(np.c_[a.ravel(),b.ravel()])
        # The atlas has a larger border than the planted world. Do not
        # repeat the last row of a satellite crop into the margin.
        density=(.74*green+.26*canopy).reshape(a.shape)
        edge=np.minimum(np.minimum(a-p.x,p.X-a),np.minimum(b-p.z,p.Z-b))
        known=smooth(69,228,edge) if p.code=='HAVO' else smooth(-408,36,edge)
        pigment[sl]=.395+(density-.395)*known
    # Multi-scale slope lighting keeps both the narrow gorge and the
    # long descent legible. The coastline follows the game water mask.
    broad=gaussian_filter(heights,4.2)
    near=gaussian_filter(heights,.86)
    def light(field):
        down,right=np.gradient(field,float(stride))
        return np.tanh((.85*right+.53*down)*2.4)
    h=.55*light(near)+.75*light(broad)
    h+=.25*np.tanh((near-broad)*.68/stride)
    cover=smooth(.04,.91,pigment)
    bands=np.rint(13*cover).astype('u1')
    if p.code=='AKAK':
        # Make the narrow channels read at a whole-park scale.
        creek=maximum_filter(water==81,size=3)
        water[creek]=81
    wet=water>=80
    if np.any(wet):
        shore=gaussian_filter(wet.astype('f'),7)
        bands[wet]=np.where(shore[wet]>.916,14,15)
        h[wet]=(.82-1.1*shore[wet])
    levels=np.rint(np.clip(8.+7.8*h,0,15)).astype('u1')
    pixels=bands*16+levels
    return dict(step=stride,palette=palette(p.code),indices=store(pixels.ravel()))


def describe(chart,area):
    # All 35 corridors are drivable. Reserve 6 for race spines, 5 for
    # through roads and 4 for narrow spurs, trails and boardwalks.
    # A shared sheet retains both primary race lines from either entry.
    roads=chart['lines'][1:]
    assert len(roads)==len(area.roads)
    for item,r in zip(roads,area.roads):
        assert chart['names'][item['name']]==r.title
        if r.name in ('garden','falls','rim','chain'):
            kind=6
        elif r.name in ('approach','town','peninsula','maunaulu'):
            kind=5
        else:
            kind=4
        item['kind']=kind

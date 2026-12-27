"""Relief and a separate illustration of the April lava pattern on the summit.

The thermal map is a coloured publication. It is not a registered sensor
product or a thermometer. Align its shaded backdrop outside Halemaʻumaʻu.
Compare with independently measured broad changes inside the bowl. Never
apply that difference as a displacement to the game's April ground.
"""
from pathlib import Path
import argparse
import numpy as np
from PIL import Image
import rasterio as rio
from rasterio.transform import from_origin
from scipy.ndimage import map_coordinates, gaussian_filter, distance_transform_edt, label
from scipy.optimize import minimize

from capture import project, GRIDS
from paths import read, write, HERE, digest

MARCH, APRIL, MAP = 'kil20260331', 'kil20260423', 'kil20260423t'
BOX = GRIDS['collapse'][0]
# Rounded, frozen fit from register(). Centre grid coordinates are half a
# pixel from this upper left corner. Report error against the surrounding
# features, not the misleading precision of the three fitted coefficients.
NW = 258191.4, 2150437.8
PITCH = 2.77717


def register(image):
    """Recover scale and translation from the older, unchanged outer scarps."""
    spec = read('terrain/grids.json')['volcano']
    with rio.open(HERE/'terrain/volcano.tif') as src:
        # West 257400, north 2150600, 10 m. Keep the old inner pit OUT.
        h = src.read(1)[160:700,140:920].astype('f') * spec['height_unit']
    dz, dx = np.gradient(h/10)
    relief = np.clip((.6+.87*(dx+dz))/np.sqrt(1+dx**2+dz**2), -.3, 1.)
    gray = (image.astype('f')/255).mean(axis=2)
    raster = np.asarray(Image.fromarray(gray).resize((651,461),Image.Resampling.BILINEAR))
    # Remove the map furniture, all new flows and the changed inner walls.
    y,x = np.indices(raster.shape)
    mask = ((y>12)&(y<444)&(x>16)&(x<632)&~((y<71)&((x<215)|(x>508)))&
            ~((y>353)&(x>434))&~((x<409)&(y>146)&(y<391))&
            ~((y>94)&(y<145)&(x>247)&(x<414)))
    base = relief-gaussian_filter(relief,8.)
    target = raster-gaussian_filter(raster,8.)

    def fit(zone):
        p,q = x[zone]+.5,y[zone]+.5
        ref = target[zone]

        def mismatch(coeff):
            east,south,pitch = coeff
            coords = [south/10+pitch*q*(1661/4610)-.5,east/10+pitch*p*(2348/6510)-.5]
            trial = map_coordinates(base,coords,order=1)
            def dot(a,b):
                return np.sum(a*b,dtype='d')
            return -float(dot(trial,ref)/np.sqrt(dot(trial,trial)*dot(ref,ref)))

        # The published kilometre scale bar measures about 360 px.
        opt = minimize(mismatch,[800.,160.,2.775],method='Nelder-Mead',options={'xatol':.0001})
        if not opt.success or not 2.74 < opt.x[2] < 2.81 or opt.fun>-.53:
            raise ValueError('Check summit map fit',opt.x,opt.fun)
        e,s,r = opt.x
        return np.array([257400+e,2150600-s,r]),round(-opt.fun,3)

    model,corr = fit(mask)
    if np.max(abs(model[:2]-NW))>1 or abs(model[2]-PITCH)>.001:
        raise ValueError('Check frozen fit against overlay',model)
    checks = {}
    for name,u,v in [('west',235,82),('north',440,123),('Iki',555,190),('south',441,390)]:
        point = np.array([u*2348/651,-v*1661/461])
        (e,n,r),score = fit(mask&((y-v)**2+(x-u)**2<88**2))
        diff = np.linalg.norm([e,n]-np.array(NW)+(r-PITCH)*point)
        if diff>16:raise ValueError(name,diff)
        checks[name] = dict(correlation=score,centre_difference_m=round(float(diff),1))
    return dict(correlation=corr,sectors=checks)


def illustration(a):
    """Select the continuous colour inset. Erase its two white arrows."""
    rgb = a.astype('f')/255.
    y,x = np.indices(a.shape[:2])
    chromatic = rgb.max(-1)-rgb.min(-1)>.065
    component,num = label(chromatic)
    inside = component == (1+np.argmax(np.bincount(component.ravel())[1:]))
    if num<1 or not 465000<int(inside.sum())<510000:raise ValueError('thermal mask')
    leader = (x<760)&(x>490)&(abs(y-806.-(x-754.)*.5)<13)
    vent = (x<443)&(x>311)&(abs(y-1181.+(x-436.)*.339)<13)
    dist,idx = distance_transform_edt(~inside|leader|vent,return_indices=True)
    # Short gaps from annotation are filled from the nearest coloured pixel.
    # No annotation, scale bars or agency marks enter the surface shading.
    support = inside|((leader|vent)&(dist<16))
    red,green = rgb[...,0][tuple(idx)],rgb[...,1][tuple(idx)]
    value = np.clip((np.maximum(0.,red-.1)+.45*green)/1.35,0.,1.)
    return np.where(support,np.rint(value*254)+1,0).astype('uint8')


def sample(tones):
    west,south,east,north = BOX
    x = (np.arange(west,east)+.5-NW[0])/PITCH-.5
    z = (NW[1]-np.arange(north,south,-1)+.5)/PITCH-.5
    return map_coordinates(tones.astype('f'),np.broadcast_arrays(z[:,None],x[None,:]),order=1)


def statistics(apr,delta,tones):
    # Test the colour registration separately from the outer hillshade fit.
    # Restrict the check to gently sloping ground. Main vent returns,
    # vertical walls and the interpolated edges are unreliable here.
    grade = np.hypot(*np.gradient(apr))
    usable = (grade<.12)&(apr<1020)&np.isfinite(delta)&(tones>=1)
    def control(mask):
        vals = delta[mask&usable]
        if len(vals)<100000:raise ValueError('Too little common support')
        return dict(cells=int(len(vals)),p05_50_95_m=np.round(np.percentile(vals,[5,50,95]),3).tolist(),
                    fraction_above_one_m=round(float(np.mean(vals>1)),3))
    return dict(dark=control(tones<=26),light=control(tones>=77))


def reduce(cache,folder):
    from restore import compare
    reg = read('data/register.json')
    files = {}
    for k in (MARCH,APRIL,MAP):
        files[k] = cache/reg[k]['file']
        compare(files[k],reg[k])
    folder.mkdir(exist_ok=True,parents=True)
    with Image.open(files[MAP]) as src:
        if src.size!=(2348,1661):raise ValueError('Check thermal map vintage')
        a = np.asarray(src.convert('RGB'))
    fit = register(a)
    key = illustration(a)
    artwork = folder/'episode45.tif'
    with rio.open(artwork,'w',driver='GTiff',width=key.shape[1],height=key.shape[0],count=1,
                  dtype='uint8',crs=26905,transform=from_origin(*NW,PITCH,PITCH),
                  nodata=0,compress='deflate',predictor=2) as out:
        out.write(key,1)
    apr = project(cache,APRIL,BOX,1)
    delta = apr-project(cache,MARCH,BOX,1)
    result = statistics(apr,delta,sample(key))
    if not (result['dark']['fraction_above_one_m']<.25 and
            result['light']['fraction_above_one_m']>.8):
        raise ValueError('Flow pattern does not agree with broad relief change')
    grid = folder/'deposits.tif'
    with rio.open(grid,'w',driver='GTiff',width=apr.shape[1],height=apr.shape[0],count=2,
                  dtype='int16',crs=26905,transform=from_origin(BOX[0],BOX[3],1,1),interleave='band',
                  nodata=-32768,compress='deflate',predictor=2) as out:
        out.scales = (.05,.10)
        for i,(name,v) in enumerate([('April',apr),('April minus March',delta)],1):
            packed = np.rint(v/out.scales[i-1])
            if np.nanmax(abs(packed))>=32767:raise ValueError('Height overflow')
            out.write(np.where(np.isfinite(v),packed,-32768).astype('int16'),i)
            out.set_band_description(i,name)
    write(folder/'deposits.json',dict(
        dates=[MARCH,APRIL],bounds=BOX,pitch=1,scales=[.05,.1],sha256=digest(grid),
        common_cells=int(np.isfinite(delta).sum()),check=result,
        illustration=dict(key=MAP,nw=NW,pitch=PITCH,fit=fit,sha256=digest(artwork))))
    print('Summit overlay',fit,result)


if __name__=='__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('output',type=Path)
    args = cli.parse_args()
    reduce(args.cache.resolve(),args.output)

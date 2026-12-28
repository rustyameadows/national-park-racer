"""A graded San Juan, read at right angles to the NHD flowline.

Widths adapt to the level bed, open-water polygon and summer aerial signal.
A game stage does not imply a constant flow, surveyed depth or navigability.
"""
import numpy as np
import shapely as sh
from scipy.ndimage import gaussian_filter1d as blur, map_coordinates
from scipy.optimize import isotonic_regression
from paths import channel,features,DATA,HERE,write,digest
from heights import follow,units,fine,ground
import rasterio as rio

START,END=25700.,61950.
def profile():
    g=channel()
    s=np.arange(START,END+1,4.)
    p=follow(g,s)
    n=units(follow(g,s+18.)-follow(g,s-18.))[:,::-1]*[1,-1]
    side=np.arange(-112.,113.,2.)
    pts=p[:,None,:]+n[:,None]*side[None,:,None]
    x,y=pts.transpose(2,0,1)
    h=fine('mes',pts)
    inside=np.isfinite(h).all(axis=1)
    if not inside.all():h[~inside]=ground('mes',pts[~inside])
    assert np.isfinite(h).all()
    stream=features()[9154772]
    sh.prepare(stream)
    water=sh.contains_xy(stream,x,y)
    low=np.percentile(h,6,axis=1)
    level=h-low[:,None]
    with rio.open(HERE/'imagery/mes-san-juan.tif') as ds:
        u,v=~ds.transform*(x,y)
        red,green,blue,nir=[map_coordinates(b.astype('f'),[v-.5,u-.5],order=1,mode='constant') for b in ds.read()]
    # Pale gravel can be inside the mapped channel. Prefer the flat part
    # with a lower NIR response than the surrounding sand and brush.
    photo=(nir>0)&(nir<171)&(red>134)&(red-nir>19)&(red-blue>26)
    weight=np.exp(-abs(level)*3.2)*(.23+.77*water+.62*photo)*np.exp(-(side/92.)**2)
    center=blur((side*weight).sum(axis=1)/np.maximum(1,weight.sum(axis=1)),3.)
    new=blur(p+n*center[:,None],2.8,axis=0,mode='nearest')
    normal=units(np.gradient(new,axis=0))[:,::-1]*[1,-1]
    spread=np.sqrt((((side-center[:,None])**2)*weight).sum(axis=1)/np.maximum(1,weight.sum(axis=1)))
    radius=np.clip(blur(1.64*spread,6.),14.,35.)
    target=ground('mes',new)
    h2=blur(np.minimum(low+.04,target),4)
    surface=isotonic_regression(h2,increasing=False).x+.32
    sampled=ground('mes',new[:,None]+normal[:,None]*radius[:,None,None]*np.linspace(-.85,.85,9)[None,:,None])
    table=np.c_[s,new,surface,radius]
    report=lambda a:np.percentile(a,[0,10,50,90,100]).round(3).tolist()
    return table,dict(flowline=[START,END],samples=len(s),countFine=int(inside.sum()),percentiles=[0,10,50,90,100],
          polygonWidth=report(2*water.sum(axis=1)),modelWidth=report(radius*2),
          summerWaterWidth=report((2*photo.sum(axis=1))[(nir>0).all(axis=1)]),
          lineShift=report(np.linalg.norm(p-new,axis=1)),terrainAboveSurface=report(sampled-surface[:,None]),
          fall_m=round(float(surface[0]-surface[-1]),2),uphillSteps=int((np.diff(surface)>0).sum()))

def build():
    table,report=profile()
    file=DATA/'water.npz'
    np.savez_compressed(file,sanjuan=np.rint(table*1000).astype('<i8'))
    write(DATA/'water.json',dict(file=file.name,sha256=digest(file),bytes=file.stat().st_size,
           columns=['NHD station','easting','northing','game surface','game half width'],units='millimetres',stats=report))
    print(report)
def river():
    with np.load(DATA/'water.npz') as d:return d['sanjuan']/1000.
if __name__=='__main__':build()

"""Registered map layers, view stations and GIS paths for the book."""
import argparse
import json
from pathlib import Path

import numpy as np
from PIL import Image
import rasterio
from rasterio.warp import reproject, Resampling
from rasterio.transform import from_bounds
import shapely as sh
from scipy.ndimage import gaussian_filter

from paths import PLAY, HERE, TO, LL, read, write, digest
from landform import surface
from alignment import VISITS, fitted

# Cover both the race and the separately identified approaches.
BOXES = {
 'AKAK':('Rainforest',[273750,2195680,279360,2199000]),
 'HILO':('Bay',[282672,2181800,284144,2183100]),
 'HAVO':('Summit',[258630,2145950,265750,2151100]),
 'COCR':('Descent',[262190,2131890,280560,2147750]),
}


def xyz(points):
    en = np.atleast_2d(points).astype(float)
    ll = np.stack(LL.transform(*en.T),axis=-1).round(8)
    assert abs(np.stack(TO.transform(*ll.T),axis=-1)-en).max() < .002
    return ll.tolist()


def record(key, role, coords, **properties):
    positions=xyz(coords)
    point=len(positions)==1
    return dict(type='Feature',id=key,properties=dict(role=role,**properties),geometry=dict(
        type='Point' if point else 'LineString',coordinates=positions[0] if point else positions))


def overlay(dst, code):
    rows=[]
    for i,spec in enumerate(read('profiles/options.json')[code]):
        props=dict(name=spec['title'],survey=spec['key'],source_m=spec['survey_m'],plan_m=spec['fitted_m'])
        rows.append(record(str(i)+'-input','input',spec['original'],**props,**{'stroke':'#808080','stroke-width':2}))
        rows.append(record(str(i)+'-line','preferred' if i==0 else 'alternative',
                   np.array(spec['profile'])[:,1:3],**props,**{'stroke':['#f25417','#1462ad','#ae55b8'][i],'stroke-width':4}))
    for k in VISITS[code]:
        line=sh.simplify(sh.LineString(fitted(k)[1]),.28)
        rows.append(record(k,'area',sh.get_coordinates(line),name=k,**{'stroke':'#009d81','stroke-width':1}))
    for k,v in read('profiles/sightlines.json')[code].items():
        rows.append(record(k,'camera',v['position'][:2],name=k,heading=v['subject_deg'],
                           driver=v['driver_deg'],road=v['key'],source_m=v['station_m'],reference=v['source']))
    output=dst/(PLAY[code]+'.geojson')
    output.write_text(json.dumps(dict(type='FeatureCollection',features=rows),ensure_ascii=False,
                                 separators=(',',':'),allow_nan=False)+'\n')


def sheets(dst,code,scene,bounds):
    x,y,X,Y=bounds
    w=1920
    h=round(w*(Y-y)/(X-x))
    pixels=np.zeros((3,h,w),dtype='u1')
    with rasterio.open(HERE/'imagery'/(scene+'.tif')) as src:
        reproject(rasterio.band(src,[1,2,3]),pixels,dst_transform=from_bounds(*bounds,w,h),
                  dst_crs='EPSG:26905',resampling=Resampling.bilinear)
    # Preserve registration, lighten shadows in the presentation only.
    aerial=np.clip((pixels.transpose(1,2,0)/255.)**.79*255,0,255).astype('u1')
    header=read('imagery/satellite.json')[scene]
    aerial_file=dst/(code+'-color.webp')
    Image.fromarray(aerial).save(aerial_file,quality=92)
    height=np.empty((h,w),'f')
    e=x+(np.arange(w)+.5)*(X-x)/w
    north=Y-(np.arange(h)+.5)*(Y-y)/h
    for i in range(0,h,192):
        height[i:i+192]=surface(code,e[None,:],north[i:i+192,None])
    # Northwest light and height bands. Water is a rendering convention.
    grid = gaussian_filter(height,1.5 if code=='HILO' else .84)
    dy,dx=np.gradient(grid,(Y-y)/h,(X-x)/w)
    m = 3.1 if code=='HILO' else 2.7
    light = np.clip((.48*m*dx+.55*m*dy+.68)/np.sqrt(1+m*m*(dx*dx+dy*dy)),-1,1)
    hyps=np.clip((grid-np.min(grid))/max(1,float(grid.max()-grid.min())),0,1)
    shade = np.clip(.5+.47*light+.18*hyps,.15,1.)
    c1=np.array([145,177,170])
    c2=np.array([242,229,199])
    colors=(c1+hyps[:,:,None]*(c2-c1))*shade[:,:,None]
    colors[height<.16]=[64,93,114]
    rel_file=dst/(code+'-relief.webp')
    Image.fromarray(colors.astype('u1')).save(rel_file,quality=93)
    return dict(bounds=bounds,width=w,height=h,scene=scene,date=header['date'],
                credit="Contains modified Copernicus Sentinel data ("+header['date'][:4]+").",
                aerial=digest(aerial_file),relief=digest(rel_file))


def overview(dst):
    """A common 40 m frame for the three landscapes and the two high points.

    The mask belongs to the optical composite. Leave missing land visible
    in neutral gray. Water colour comes from the elevation footprint.
    """
    from landform import lookup,layer
    from alignment import samples
    cover=read('cover/flanks.json')
    w,h=2174,2048
    x,y,X,Y=cover['bounds']
    de,dn=cover['to_26905_m']
    x+=40+de
    Y+=dn-200*40
    X=x+40*w
    y=Y-40*h
    with rasterio.open(HERE/'cover/Flanks.tif') as im:
        assert list(im.bounds)==cover['bounds'] and im.res==(40,40)
        band=im.read(window=rasterio.windows.Window(1,200,w,h))
    e=x+(np.arange(w)+.5)*40
    n=Y-(np.arange(h)+.5)*40
    dem=layer('island')[0]
    height=np.empty((h,w),'f')
    for off in range(0,h,128):
        east,north=np.broadcast_arrays(e[None,:],n[off:off+128,None])
        height[off:off+128]=lookup('island',dem,east,north)
    land=height>.16
    def shade(width):
        z,u=np.gradient(gaussian_filter(height,width),40.)
        return np.clip((.65+1.61*u+1.73*z)/np.sqrt(1+7.5*(u*u+z*z)),.04,1)
    glow=.584*shade(.74)+.416*shade(5.84)
    # Mild lift for the darker 8-bit forests in the true-colour product.
    pic=band[:3].transpose(1,2,0).astype('f')
    pic=np.clip(276*(pic/252.)**.798,0,255)
    pic[band[4]==0]=[104,111,110]
    pic[~land]=[31,54,73]
    photo=dst/'island-color.webp'
    Image.fromarray(pic.astype('u1')).save(photo,quality=91)
    # Elevation and shadow come only from the 64 m USGS sheet. The
    # marked peaks are sampled by the game skyline test in the same frame.
    s=np.clip(height/4200.,0,1)
    low=np.array([94,128,123],'f')
    high=np.array([248,228,203],'f')
    tint=low+(high-low)*np.sqrt(s)[:,:,None]
    ink=tint*(.39+glow*.926)[:,:,None]
    ink[~land]=[50,74,93]
    relief=dst/'island-relief.webp'
    Image.fromarray(np.clip(ink,0,255).astype('u1')).save(relief,quality=92)
    def points(p,tolerance=21.):
        return np.asarray(sh.LineString(p).simplify(tolerance).coords).round(2).tolist()
    races={k:points(np.array(rows[0]["profile"])[:,1:3],7.)
           for k,rows in read("profiles/options.json").items()}
    connecting=samples('chain',0.,15000.)[1]
    crests=[('Mauna Kea',241336,2193796),('Mauna Loa',226424,2155524)]
    write(dst/'island.json',dict(bounds=[x,y,X,Y],pitch=40,width=w,height=h,
          credit='Contains modified Copernicus Sentinel data (2025, 2026).',
          missing_land=int(np.count_nonzero(land&(band[4]==0))),
          aerial=digest(photo),relief=digest(relief),cover=cover['sha256'],
          options=digest(HERE/'profiles/options.json'),races=races,
          heights=digest(HERE/'terrain/island.tif'),peaks=crests,untimed=points(connecting)))


def run(dst):
    dst.mkdir(parents=True,exist_ok=True)
    atlas={}
    for code,(scene,bounds) in BOXES.items():
        overlay(dst,code)
        atlas[code]=sheets(dst,code,scene,bounds)
        print(code,flush=True)
    write(dst/'sheets.json',atlas)
    overview(dst)


if __name__ == '__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('output',nargs='?',type=Path,default=HERE/'maps')
    run(p.parse_args().output)

"""Paint the whole playing field from the same June 27 Landsat 9 pass.

The colour curves translate reflectance into game materials. They approximate
the atlas colours in the NAIP overlap. They are not land cover classifications.
"""
import numpy as np
import rasterio
from scipy.ndimage import gaussian_filter, map_coordinates, distance_transform_edt
from country import FIELD, smooth
from paths import LOCAL, digest, read


def underlay(area, maps):
    zone=area.zone
    x0,z0,x1,z1=LOCAL[zone]
    e,n,_=area.origin
    source=read('imagery/cover.json')[zone]
    path=FIELD/'imagery'/source['file']
    if digest(path)!=source['sha256']:
        raise ValueError('Field image changed '+zone)
    with rasterio.open(path) as src:
        if src.crs.to_epsg()!=26912 or src.res!=(30,30):
            raise ValueError('Cover coordinates '+zone)
        pixels=src.read().astype('f')
        x=(e+np.arange(x0+8,x1,16)-src.bounds.left)/30-.5
        z=(src.bounds.top-n+np.arange(z0+8,z1,16))/30-.5
        if x.min()<0 or x.max()>src.width-1 or z.min()<0 or z.max()>src.height-1:
            raise ValueError('Incomplete cover '+zone)
        invalid=pixels.min(axis=0)==0
        if invalid.any():
            # Only the rendered underlay uses a nearest valid pixel. Keep
            # the masks in the archived four-band images for measurements.
            near=distance_transform_edt(invalid,return_distances=False,return_indices=True)
            pixels[:,invalid]=pixels[:,near[0,invalid],near[1,invalid]]
        for band,scale,bias in zip(pixels,src.scales,src.offsets):
            band*=scale
            band+=bias
    red,green,blue,nir=pixels
    index=(nir-red)/np.maximum(.01,nir+red)
    brightness=.59*red+.29*green+.12*blue
    # Responses measured in the shared footprint of each 8 m and 30 m
    # survey. Preserve separate keys for the dry fields and the high woods.
    if zone=='loop':
        growth=np.interp(index,[.05,.14,.20,.26,.32,.38,.50,.70],[.01,.02,.10,.24,.39,.54,.78,.96])
        soil=np.interp(brightness,[.03,.05,.07,.09,.11,.15,.22],[.13,.24,.41,.57,.69,.85,.98])
        basalt=smooth(.063,.015,red-blue)*smooth(.121,.052,brightness)*smooth(.31,.122,index)
    elif zone=='walnut':
        growth=np.interp(index,[.12,.20,.26,.32,.38,.44,.50,.62],[.02,.06,.15,.31,.5,.64,.75,.88])
        soil=np.interp(brightness,[.03,.06,.08,.09,.11,.13,.15,.22],[.11,.25,.39,.47,.58,.67,.78,.96])
    else:
        growth=np.interp(index,[.08,.20,.26,.32,.38,.44,.50,.61],[.01,.1,.24,.43,.59,.72,.82,.94])
        soil=np.interp(brightness,[.03,.06,.08,.09,.11,.14,.24,.40],[.1,.21,.31,.37,.46,.6,.85,.98])
    coords=np.broadcast_arrays(z[:,None],x[None,:])
    def layer(raw):
        return map_coordinates(gaussian_filter(raw.astype('f'),.46),coords,order=1,mode='nearest')
    maps[:,:,0]=layer(growth)
    maps[:,:,1]=layer(soil)
    if zone=='loop':maps[:,:,3]=layer(basalt)


def roadside(area, rows, cols):
    # Transition along the actual driving and walking corridors. Weight
    # depends on distance from a route, even at a corner of the 8 m image.
    x0,z0,x1,z1=LOCAL[area.zone]
    mask=np.ones(((z1-z0)//16,(x1-x0)//16),bool)
    for road in area.roads:
        i,j=((road.p-[x0,z0])//16).astype(int).T
        mask[j,i]=False
    if mask.all():
        raise ValueError('No road network for '+area.zone)
    return smooth(2150.,280.,16*distance_transform_edt(mask)[rows,cols]).astype('f')

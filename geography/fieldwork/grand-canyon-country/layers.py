"""Registered RGB layers for the four race and Explore maps in the local book.

Register regional USDA NAIP, route mosaics and shaded USGS 3DEP terrain.
All coordinates here are pixel edges in UTM metres.
"""
import numpy as np
from PIL import Image
import rasterio
from rasterio.windows import from_bounds
from paths import HERE, digest, read, write

IN = HERE/'imagery'
OUT = HERE/'maps'
source = read('imagery/register.json')['sheets']

def path(name):
    row = source[name]
    item = IN/row['file']
    if digest(item)!=row['sha256'] or np.prod(row['shape'])!=row['valid']:
        raise ValueError('Incomplete or changed observation '+name)
    return item

def store(dest,name,bounds,pitch,rgb,inputs):
    h,w=rgb.shape[:2]
    l,b,r,t=bounds
    if w*pitch!=r-l or h*pitch!=t-b or rgb.shape[2]!=3:
        raise ValueError('Pixel registration '+name)
    target = dest/(name+'.webp')
    Image.fromarray(rgb).save(target,quality=90,method=5)
    return dict(file=target.name,bounds=bounds,shape=[h,w],pitch=pitch,sheets=inputs,sha256=digest(target))

def relief(dest,name,area):
    data=read('terrain/grids.json')['areas'][area]['regional']
    terrain=HERE/'terrain'/data['file']
    if digest(terrain)!=data['sha256']:
        raise ValueError('Changed terrain '+area)
    with rasterio.open(terrain) as ds:
        if ds.crs.to_epsg()!=26912 or ds.res!=(16,16):
            raise ValueError('Terrain projection '+area)
        z=ds.read(1)
        bounds=list(map(int,ds.bounds))
    # Light from the northwest. Rows grow south, columns east.
    south,east=np.gradient(z,16.)
    shade=(.5*east+.5*south+.7071)/np.sqrt(1+east**2+south**2)
    grey=np.clip(166+205*(shade-.7071)+.038*(z-np.median(z)),24,246).astype('u1')
    rgb=np.repeat(grey[:,:,None],3,axis=2)
    return store(dest,name,bounds,16,rgb,['terrain/'+data['file']])

def window(dest,name,bounds,base,insets):
    # The visitor turn is on the valley sheet, the timing line on the Doney
    # sheet. Use both in their shared UTM coordinates, over the regional RGB.
    left,bottom,right,top=bounds
    step=2
    with rasterio.open(path(base)) as f:
        if not(f.bounds.left<=left<right<=f.bounds.right and f.bounds.bottom<=bottom<top<=f.bounds.top):
            raise ValueError('Outside aerial '+base)
        region=from_bounds(*bounds,transform=f.transform)
        rgb=f.read((1,2,3),window=region,out_shape=(3,(top-bottom)//step,(right-left)//step),
                   resampling=rasterio.enums.Resampling.bilinear).transpose(1,2,0)
    for key in insets:
        l,b,r,t=source[key]['bounds']
        if source[key]['pitch']!=step or (l-left)%step or (top-t)%step:
            raise ValueError('Survey grid '+key)
        x=(max(l,left)-left)//step
        y=(top-min(t,top))//step
        a=(min(t,top)-max(b,bottom))//step
        c=(min(r,right)-max(l,left))//step
        if a<=0 or c<=0:raise ValueError('Missing overlap '+key)
        x0=(max(l,left)-l)//step
        y0=(t-min(t,top))//step
        with Image.open(path(key)) as photo:
            piece=np.asarray(photo)
        h,w=piece.shape[:2]
        part=rgb[y:y+a,x:x+c]
        # Blend only a 60 m margin inside each genuine overlap.
        iy=np.arange(y0,y0+a)
        ix=np.arange(x0,x0+c)
        row=np.minimum(iy,h-iy-1)
        col=np.minimum(ix,w-ix-1)
        alpha=np.clip(np.minimum(row[:,None],col[None,:])/30,0,1).astype('f')
        for i in range(3):
            part[:,:,i]=np.rint(part[:,:,i]*(1.-alpha)+piece[y0:y0+a,x0:x0+c,i]*alpha)
    return store(dest,name,bounds,step,rgb,[base,*insets])

def build(dest=OUT):
    dest.mkdir(parents=True,exist_ok=True)
    layers={}
    for name,area in [('flagstaff','walnut'),('north','loop'),('south','rim')]:
        sheet=source[name]
        with rasterio.open(path(name)) as f:
            if f.crs.to_epsg()!=26912 or tuple(f.bounds)!=tuple(sheet['bounds']):
                raise ValueError('Image coordinates '+name)
            rgb=f.read((1,2,3)).transpose(1,2,0)
        layers[name]=store(dest,name,sheet['bounds'],sheet['pitch'],rgb,[name])
        key=name+'-relief'
        layers[key]=relief(dest,key,area)

    for name,bounds,base,insets in [
        ('doney-drive',[462400,3928500,468400,3935100],'north',['valley','doney']),
        ('painted-drive',[465600,3921800,468800,3930000],'north',['saddle','descent','valley']),
        ('grass-drive',[456800,3932200,459400,3936800],'north',['grass','citadel']),
        ('moran-drive',[410400,3980300,417400,3985300],'south',['buggeln','red','tusayan']),
        ('lipan-drive',[418000,3984400,423800,3988400],'south',['tusayan','east'])
    ]:
        layers[name]=window(dest,name,bounds,base,insets)
    write(dest/'layers.json',layers)

if __name__=='__main__': build()

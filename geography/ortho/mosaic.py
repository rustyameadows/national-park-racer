import numpy as np,json,sys
from PIL import Image
from pathlib import Path
sys.path.insert(0,'../dem')
from read import Tiff
rgb=np.empty((4000,4000,4),dtype=np.uint8)
urls=[]
for i in range(2):
 for j in range(2):
  name=f'naip{i}{j}'
  t=Tiff(name+'.tif')
  print(name,t.gt)
  assert np.allclose(t.gt,[576000+2000*i,1,0,3764600+2000*j,0,-1],rtol=0,atol=.001)
  rgb[2000*(1-j):2000*(2-j),2000*i:2000*(i+1)]=np.asarray(Image.open(name+'.tif'))
  urls.append(Path(name+'.url').read_text())
red=rgb[:,:,0].astype('f')
nir=rgb[:,:,3].astype('f')
ndvi=(nir-red)/np.maximum(1.,nir+red)
np.save('ndvi.npy',ndvi)
np.save('rgb.npy',rgb[:,:,:3])
np.save('nir.npy',rgb[:,:,3])
for rs,cs in [(slice(2200,3400),slice(400,1600)),(slice(600,1800),slice(2300,3500))]:
 print('NDVI',np.percentile(ndvi[rs,cs],[10,50,75,90,95,98,99,99.8,100]),'mask',np.count_nonzero((red+nir)[rs,cs]==0))
Path('naip.json').write_text(json.dumps(dict(credit="USGS, USDA, The National Map, NAIP",source='https://imagery.nationalmap.gov/arcgis/rest/services/USGSNAIPImagery/ImageServer',tiles=urls,crs='EPSG:26911 NAD83 / UTM 11N',shape=[4000,4000],upper_left_center=[576000.5,3766599.5],geotransform=[576000,1,0,3766600,0,-1],bands='NAIP four-band original colors, bilinear 1 m service output, NDVI = (NIR-R)/(NIR+R)'),indent=2)+'\n')

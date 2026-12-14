"""Create vegetation and terrain inputs from the source GeoTIFFs named in README."""
from pathlib import Path
import sys,subprocess,json,os
import numpy as np
os.chdir(Path(__file__).resolve().parent)
sys.path.insert(0,'dem')
from read import Tiff
src=Tiff('dem/local.tif')
for key in ['hidden','jtree']:
    meta=json.load(open('dem/'+key+'.json'))
    x,y,w,h=meta['sources'][0]['window']
    assert np.allclose([src.gt[0]+x,src.gt[3]-y],np.array(meta['upper_left_center'])+[-.5,.5],atol=.001,rtol=0)
    arr=src.read(x,y,w,h)
    assert np.isfinite(arr).all()
    np.save('dem/'+key+'.npy',arr)
for tag,url in zip(['00','01','10','11'],json.load(open('ortho/naip.json'))['tiles']):
    Path('ortho/naip'+tag+'.url').write_text(url)
for row in json.load(open('far/sources.json'))['sources']:
    Path('far/'+row['tile']+'.url').write_text(row['url'])
for cwd,prog in [('ortho','mosaic.py'),('far','region.py')]:
    subprocess.run([sys.executable,prog],cwd=cwd,check=True)

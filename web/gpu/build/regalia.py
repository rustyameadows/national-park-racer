"""Bake painted wood, cut height and the original pennant nap into one RGBA8 texture."""
import numpy as np,zlib,gzip
from pathlib import Path
def data(n):
 return np.frombuffer(zlib.decompress(Path('native/'+n+'.dat').read_bytes()),'u1')
# The feathered color of timber lives in R, cloth nap G, timber height B, patina mask A.
a=data('timber').reshape(1024,2,1024,2,4)
px=np.rint(a.mean((1,3))).astype('u1')
px[:,:,1]=data('felt').reshape(1024,1024)
px.tofile('bake/cedar.dat')
print(np.percentile(px,[5,50,95],(0,1)))

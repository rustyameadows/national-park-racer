"""Access system GDAL C ABI without requiring additional python packages."""
import ctypes as c, ctypes.util
import numpy as np
from projection import bind,ptr
g=c.CDLL(c.util.find_library('gdal') or 'libgdal.so.39')
i,d,s=c.c_int,c.c_double,c.c_char_p
bind(g,'GDALAllRegister',None)()
class Tiff:
 def __init__(self,name):
  ds=self.ds=bind(g,'GDALOpen',ptr,s,i)(name.encode(),0);assert ds
  self.w=bind(g,'GDALGetRasterXSize',i,ptr)(ds)
  self.h=bind(g,'GDALGetRasterYSize',i,ptr)(ds)
  gt=(d*6)()
  assert bind(g,'GDALGetGeoTransform',i,ptr,ptr)(ds,gt)==0
  self.gt=list(gt)
  self.crs=bind(g,'GDALGetProjectionRef',s,ptr)(ds).decode()
  self.band=bind(g,'GDALGetRasterBand',ptr,ptr,i)(ds,1);assert self.band
  self.nodata=bind(g,'GDALGetRasterNoDataValue',d,ptr,ptr)(self.band,None)
 def read(self,x,y,w,h):
  arr=np.empty((h,w),dtype='float32')
  err=bind(g,'GDALRasterIO',i,ptr,i,i,i,i,i,ptr,i,i,i,i,i)(self.band,0,x,y,w,h,arr.ctypes.data,w,h,6,0,0)
  assert err==0
  arr[arr==self.nodata]=np.nan
  return arr
if __name__=='__main__':
 t=Tiff('tile2.tif');print(t.w,t.h,t.gt,t.nodata,t.crs)

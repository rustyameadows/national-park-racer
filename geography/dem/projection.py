"""Project lon, lat in degrees into USGS 1 m UTM11N coordinates in meters."""
import ctypes as c
lib=c.CDLL('libproj.so.25')
ptr=c.c_void_p
def bind(obj,name,t,*args):
 f=getattr(obj,name);f.argtypes=args;f.restype=t;return f
create=bind(lib,'proj_create_crs_to_crs',ptr,ptr,c.c_char_p,c.c_char_p,ptr)
normalize=bind(lib,'proj_normalize_for_visualization',ptr,ptr,ptr)
class Coord(c.Structure):
 _fields_=[(x,c.c_double) for x in 'xyzt']
trans=bind(lib,'proj_trans',Coord,ptr,c.c_int,Coord)
ctx=normalize(None,create(None,b'EPSG:4326',b'EPSG:26911',None))
assert ctx
def transform(x,y,d=1):
 r=trans(ctx,d,Coord(x,y,0.,0.))
 return r.x,r.y
def project(lon,lat):return transform(lon,lat)
def lonlat(e,n):return transform(e,n,-1)

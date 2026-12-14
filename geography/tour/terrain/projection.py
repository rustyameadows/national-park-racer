"""WGS84 lon,lat <-> local UTM using libPROJ without extra Python dependencies."""
import ctypes as c, ctypes.util
ptr=c.c_void_p
def bind(obj,name,ret,*args):
    f=getattr(obj,name)
    f.argtypes=args
    f.restype=ret
    return f

class Coord(c.Structure):
    _fields_=[(name,c.c_double) for name in "xyzt"]

lib = c.CDLL(c.util.find_library('proj') or "libproj.so.25")
create=bind(lib,"proj_create_crs_to_crs",ptr,ptr,c.c_char_p,c.c_char_p,ptr)
normalize=bind(lib,"proj_normalize_for_visualization",ptr,ptr,ptr)
trans=bind(lib,"proj_trans",Coord,ptr,c.c_int,Coord)
destroy=bind(lib,"proj_destroy",ptr,ptr)

class Projection:
    def __init__(self,crs):
        base=create(None,b"EPSG:4326",f"EPSG:{int(crs)}".encode(),None)
        if not base: raise ValueError(crs)
        self.ctx=normalize(None,base)
        destroy(base)
        if not self.ctx: raise ValueError(crs)

    def project(self,lon,lat):
        p=trans(self.ctx,1,Coord(lon,lat,0.,0.))
        return p.x,p.y

    def lonlat(self,e,n):
        p=trans(self.ctx,-1,Coord(e,n,0.,0.))
        return p.x,p.y

    def __del__(self):
        if getattr(self,'ctx',None): destroy(self.ctx)

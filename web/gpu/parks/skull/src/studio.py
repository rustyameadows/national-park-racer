"""Three-dimensional modeling check. Review against multiple on-site views before export."""
import numpy as np, subprocess,os,ctypes as c
from pathlib import Path
from form import place,local_vec
lib='dist/rays.so'
def prepare():
 if not Path(lib).exists() or Path('src/tracing.cpp').stat().st_mtime>Path(lib).stat().st_mtime:
  subprocess.run(['g++','-std=c++17','-O3','-march=native','-fPIC','-shared','-fopenmp','-I'+os.environ.get('EMBREE_INCLUDE','/usr/include'),'src/tracing.cpp',os.environ.get('EMBREE_LIB','-lembree4'),'-o',lib],check=True)
 s=c.CDLL(str(Path(lib).absolute()));s.start()
 s.mesh.argtypes=[c.c_int,c.c_int,c.c_void_p,c.c_void_p,c.c_void_p,c.c_float,c.c_float,c.c_float,c.c_uint]
 s.render.argtypes=[c.c_int,c.c_int,c.c_int,c.c_void_p,c.c_void_p]
 return s
def hero(t='hero'):
 a=np.load('dist/skull-'+t+'.npz')
 return a['p'],a['f'],a['n'],[.493,.317,.197]

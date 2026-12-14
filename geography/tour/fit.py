from routesheet import *
from scipy.spatial import cKDTree
def densify(p):
 t=np.r_[0.,np.linalg.norm(np.diff(p,axis=0),axis=1).cumsum()]
 return np.array([np.interp(np.arange(0,t[-1],.1),t,q) for q in p.T]).T
for f in sorted(Path('charts').glob('*-line.csv')):
 code=f.stem[:4]
 _,meta,pr,p,c=project(code)
 en=np.loadtxt(f,skiprows=1,delimiter=',')[:,1:3]
 g=densify((en-c)*[1,-1]);r=densify(p)
 gf=cKDTree(r).query(g)[0];rf=cKDTree(g).query(r)[0]
 print(code,*np.round([np.quantile(gf,.95),max(gf),max(rf)],2))

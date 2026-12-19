import json, numpy as np
from project import project,lonlat
from pathlib import Path
from scipy.ndimage import map_coordinates,gaussian_filter
E,N=586820,3762300
d=np.load('geo/relief.npz')['elevation']
trails=json.load(open('geo/trails.json'))['features']
def line(oid):
 tr=next(f for f in trails if f['properties']['OBJECTID']==oid)
 return [(np.array([project(*v[:2])for v in P])-[E,N])*[1,-1]for P in tr['geometry']['coordinates']]
t=line(32622)
r={f['properties']['objectid']-34073900:(np.array(f['geometry']['coordinates'])-[E,N])*[1,-1] for f in json.load(open('geo/roads32.json'))['features']}
def height(v,M=d):
 v=np.array(v)
 return map_coordinates(M,[v[...,1]+599.5,v[...,0]+1319.5],order=1,mode='nearest')
def leng(p):return np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
def xy(v):return ','.join('%d'%round(x) for x in v)
if __name__=='__main__':
 for lines in (enumerate(t),sorted(r.items())):
  for k,p in lines:
   h=height(p)
   print(k,len(p),'len%d'%int(leng(p)[-1]),xy(p[0]),xy(p[-1]),'elev%.1f..%.1f'%(h.min(),h.max()))
 print('road',r[67].round(1));print('trail',t[3][:10].round(1));print('base',height([[0,0],[0,-20]]))

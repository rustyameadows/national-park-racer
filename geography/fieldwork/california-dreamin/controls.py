"""Aerial controls used for local access and camera stops.

These are short interpretations of clear surfaces in the 2024 NAIP
sheets, not extra National Map records. Preserve the originals in
assembly.json. No claim is made for a present-day tide or access.
"""
import numpy as np
import shapely as sh
from scipy.interpolate import CubicSpline
from scipy.ndimage import gaussian_filter1d as blur
from paths import DIGITIZED
from heights import follow,ground,units,sample

# Start and end ties are part of the topology. A turnout has its own
# surface without duplicating a through road or crossing a real ledge.
TIES={'groveLot':('bald',None),'castle':('one','one'),'hurricane':('one','one'),
      'sand':('one','one'),'daylot':('beach','beach'),'tide':('point',None),
      'shore':('north','sequit'),'low':('sequit','point'),'dune':('beach','north'),
      'southEnd':('point','south'),'access':('beach','point')}
EXTENT={'north':(1900.,None),'south':(0.,620.),'river':(18.,321.)}
LAID={'castle':[(4110,0),(4129,6.2),(4161,10.3),(4183,11.8),(4194,8.),(4209,0)],
      'hurricane':[(5768,0),(5790,8),(5812,19),(5828,20),(5842,13),(5867,0)],
      'sand':[(10277,0),(10303,6),(10322,9),(10355,8),(10373,0)]}

def curve(p):
    v=np.asarray(p)
    d=np.r_[0.,np.cumsum(np.linalg.norm(np.diff(v,axis=0),axis=1))]
    return CubicSpline(d,v,axis=0,bc_type='natural')(np.linspace(0,d[-1],max(6,round(d[-1]))))

def place(planes):
    def on(k,d):
        g=sh.LineString(planes[k])
        return follow(g,g.length if d is None else d)
    for key,bounds in EXTENT.items():
        a,b=bounds
        g=sh.LineString(planes[key])
        b=b or g.length
        p=follow(g,np.linspace(a,b,round(b-a)+1))
        if key in ('north','south'):
            # Both public lines run along a moving waterline. Find the
            # nearest higher sand, preserving the point above the rock.
            f=units(blur(np.gradient(p,axis=0),5,axis=0))
            n=f[:,::-1]*[-1,1]
            off=np.arange(0,23)
            q=p[:,None,:]+off[None,:,None]*n[:,None,:]
            z=ground('leo',q)
            cost=(abs(z-2.25)+.021*off)
            shift=np.where(z[:,0]<1.94,off[cost.argmin(axis=1)],0)
            p+=n*blur(shift.astype(float),6)[:,None]
        planes[key]=p
    for key,stations in LAID.items():
        d,x=np.array(stations).T
        g=sh.LineString(planes['one'])
        v=units(follow(g,d+3)-follow(g,d-3))
        planes[key]=curve(follow(g,d)+v[:,::-1]*[1,-1]*x[:,None])
    planes['groveLot']=curve([on('bald',4222),[414782,4572928],[414772,4572927],
                 [414763,4572936],[414751,4572948]])
    planes['daylot']=curve([on('beach',171),[321530,3769008],[321548,3768998],
          [321568,3769001],[321580,3768980],[321542,3768963],[321473,3768936],
          [321447,3768930],[321442,3768949],on('beach',263)])
    planes['tide']=curve([on('point',143),[321443,3768750],[321446,3768740],
                          [321440,3768731],[321427,3768724],[321423,3768713]])
    planes['shore']=curve([on('north',None),[321190,3768683],on('sequit',0)])
    planes['low']=curve([on('sequit',None),[321297,3768712],on('point',0)])
    planes['dune']=curve([on('beach',1180),[320763,3768874],[320765,3768865],
        [320777,3768858],[320790,3768854],on('north',336)])
    planes['southEnd']=curve([on('point',None),[321450,3768755],on('south',0)])
    planes['access']=curve([on('beach',550),[321354,3768782],[321342,3768771],
                          [321326,3768764],[321315,3768759],on('point',72)])
    assert set(DIGITIZED)==set(TIES)

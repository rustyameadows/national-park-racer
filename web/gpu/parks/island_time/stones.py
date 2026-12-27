"""Water-worn cobbles and angular fragments on the two coasts.

Sample a continuous, deformed cubed sphere. A shared normal across face
boundaries avoids the bright slivers at a pinched pole. Every resolution
samples the same fractures, including on the sunny lip of a stream.
"""
import numpy as np
from survey import unit
from geometry import grid,join


def pebble(divisions,wet=False):
    axis=np.tan(np.linspace(-np.pi/4,np.pi/4,divisions+1))
    x,y=np.meshgrid(axis,axis)
    exponent=2.42 if wet else 3.14

    def surface(v):
        n=unit(v)
        x,y,z=np.moveaxis(n,-1,0)
        # Superellipsoid beneath wind- and water-worn faces. Displace
        # radially to keep the solid closed at the seam between two faces.
        radius=.507/(np.sum(abs(n)**exponent,axis=-1)**(1/exponent))
        broad=np.sin(x*3.13+z*2.2+y*2.65)*np.cos(z*4.82-y*2.8)
        cut=np.cos(x*7.24-y*2.43+z*4.16)*np.sin(y*5.22+z*3.1)
        seam=abs(np.sin(x*10.4+y*12.4-z*1.81))
        radius+=broad*.052+cut*.032+(seam-.66)*(.013 if wet else .027)
        return n*radius[...,None]

    def rock(q):
        n=unit(q)
        v=surface(n)
        # Centred differences in the local tangent plane. Blend the
        # radial component into the coarse normals on angular fragments.
        pole=np.where((np.abs(n[...,1])>.85)[...,None],[1.,0.,0.],[0.,1.,0.])
        e=unit(np.cross(pole,n))
        f=np.cross(n,e)
        a=surface(n+.031*e)-surface(n-.031*e)
        b=surface(n+.031*f)-surface(n-.031*f)
        up=unit(unit(np.cross(a,b))+n*.168)
        return grid(v,'ffffff',33 if wet else 18,normals=up)

    return join([rock(np.roll(np.stack((x,y*side,np.full_like(x,side)),axis=-1),k,axis=-1))
                 for k in range(3) for side in (1,-1)])


def install(g,code):
    g.models['rock']=[(pebble(6),0.,43.),(pebble(3),43.,133.),(pebble(2),133.,650.)]
    if code=='AKAK':
        g.models['streamstone']=[(pebble(12,True),0.,22.),(pebble(6,True),22.,80.),
                                 (pebble(2,True),80.,287.)]

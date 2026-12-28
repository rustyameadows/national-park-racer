"""World-locked cliff lighting from the unthinned 3DEP grid.

The race mesh simplifies with distance. Across a canyon, the normal and
the shadow on the opposite wall still have to follow the little gullies.
The nearest 66 metres continue to use real-time shadows from the game.
"""
import numpy as np
from scipy.ndimage import gaussian_filter

def shelter(y,sun):
    """Project from the sunward edge, once at each playable sun angle.

    A column in the sweep is a row perpendicular to the major axis of
    the sun. A fractional shift of the running skyline avoids serration.
    Falling angles are rise / major-axis run rather than unit-vector y.
    """
    x,h,z=sun
    vertical=abs(z)>abs(x)
    if vertical:
        z,x=x,z
        y=y.T
    flip=x<0
    if flip:y=y[:,::-1]
    across=z/abs(x)
    stride=16/abs(x)
    drop=h*stride
    out=np.empty_like(y,dtype='f')
    sky=np.full(len(y)+2,-4000.,'f')
    for j in range(y.shape[1]-1,-1,-1):
        lane=sky[1:-1]
        step=sky[2:] if across>=0 else sky[:-2]
        roof=lane+abs(across)*(step-lane)-drop
        center=y[:,j]
        out[:,j]=np.clip(.5+(center-roof)/9.5,0.,1.)
        lane[:]=np.maximum(center,roof)
    if flip:out=out[:,::-1]
    if vertical:out=out.T
    return gaussian_filter(out,.54)

def exposure(p,sun):
    terrain=p.y
    # Align slope and irradiance to the centres of 16 m texels.
    a,b,c,d=terrain[:-1,:-1],terrain[:-1,1:],terrain[1:,:-1],terrain[1:,1:]
    dx=(b-a+d-c)/32
    dz=(c-a+d-b)/32
    norm=1/np.sqrt(1+dx*dx+dz*dz)
    centers=(a+b+c+d)*.25
    x,h,z=sun
    morning=(.99489,.205,-.10099) if p.area.zone=="ctr" else (x,.205*np.hypot(x,z),z)
    rgba=np.empty((*dx.shape,4),'f')
    rgba[:,:,0]=.5-.5*dx*norm
    rgba[:,:,1]=.5-.5*dz*norm
    rgba[:,:,2]=shelter(centers,sun)
    rgba[:,:,3]=shelter(centers,morning)
    assert np.isfinite(rgba).all()
    return np.rint(rgba*255).astype('u1').reshape(-1,4)

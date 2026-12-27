"""Survey-anchored land cover and a seamless, mipped layer of desert scrub."""
import numpy as np
import rasterio
from scipy.ndimage import gaussian_filter, distance_transform_edt
from bend import FIELD, smooth

def habitat(p):
    """One texel per 16 m cell. Green, albedo, concavity, iron tone.

    The 8 m NAIP scene is local. Taper each edge into the regional DEM
    estimate, independently of level of detail, fog or camera direction.
    Do not drape photographs of real vehicles, roofs or lane markings.
    """
    h=p.y[:-1,:-1]
    nz,nx=h.shape
    out=np.empty((nz,nx,4),'f')
    high=smooth(320.,840.,h)
    basin=gaussian_filter(h,6.7)-h
    cut=gaussian_filter(h,1.39)-h
    out[:,:,2]=.44+.28*np.tanh(cut*.267)+.234*np.tanh(basin*.045)
    with rasterio.open(FIELD/'imagery/cover.tif') as img:
        for k in range(0,nz,64):
            # Pixel centres at u+8, v+8. A 3x3 tent suppresses isolated
            # returns and preserves the NAIP-to-height field alignment.
            data=img.read(window=((k*2,k*2+129),(0,nx*2+1))).astype('f')
            ab=data[:,:,1::2]*.5+(data[:,:,:-1:2]+data[:,:,2::2])*.25
            r,g,b,ir=ab[:,1::2]*.5+(ab[:,:-1:2]+ab[:,2::2])*.25
            f=np.s_[k:k+64]
            out[f,:,0]=p.basin.greenness[2*k+1:2*k+128:2,1::2]
            out[f,:,1]=np.clip((r*.43+g*.39+b*.18-89.)/138.,.068,.988)
            out[f,:,3]=np.clip((r-b-7.)/78.,.08,.94)
    valid=p.basin.valid[1::2,1::2]>.991
    cover=smooth(0,15,distance_transform_edt(valid)).astype('f')
    out[:,:,0]=out[:,:,0]*cover+(1-cover)*(.112+.388*high)
    out[:,:,1]=out[:,:,1]*cover+(1-cover)*(.529-.134*high)
    out[:,:,3]=out[:,:,3]*cover+(1-cover)*.486
    return np.clip(np.rint(out*255),0,255).astype('u1').reshape(-1,4)

def prairie():
    """One repeated 94 m square of creosote, yuccas and grass tufts.

    Each clump carries an irregular boundary, crown height, soil shadow
    and straw highlights. A second rotated octave masks the repeat.
    """
    n=512
    rng=np.random.default_rng(825748)
    height=np.zeros((n,n),'f')
    under=height.copy()
    tuft=height.copy()
    for scale,count in [(13,201),(7,1289),(3,6791)]:
        z,x=np.mgrid[-scale:scale+1,-scale:scale+1]
        for i in range(count):
            a=rng.uniform(0,6.28)
            u=(x*np.cos(a)+z*np.sin(a))/rng.uniform(scale*.55,scale)
            v=(z*np.cos(a)-x*np.sin(a))/rng.uniform(scale*.35,scale*.83)
            r=np.hypot(u,v)
            phi=np.arctan2(v,u)
            ox,oz=rng.integers(0,n,2)
            iz=(oz+z)%n
            ix=(ox+x)%n
            serrated=r+.12*np.sin(phi*5+a)+.051*np.sin(phi*11+3*a)
            under[iz,ix]=np.maximum(under[iz,ix],1.-r*.818)
            lobe=(1.-smooth(.42,.793,serrated))*rng.uniform(.61,1)
            if scale>3:height[iz,ix]=np.maximum(height[iz,ix],lobe)
            else:tuft[iz,ix]=np.maximum(tuft[iz,ix],lobe)
    dz,dx=np.gradient(gaussian_filter(height,.696,mode='wrap'))
    facing=.53+.66*dx-.72*dz+.14*height
    return np.clip(np.rint(np.stack([height,facing,under,tuft],axis=-1)*255),0,255).astype('u1').reshape(-1,4)

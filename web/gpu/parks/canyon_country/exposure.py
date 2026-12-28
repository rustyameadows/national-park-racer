"""World-locked cliff lighting from the unthinned 3DEP grid.

The race mesh simplifies with distance. Across a canyon, the normal and
the shadow on the opposite wall still have to follow the little gullies.
The nearest 66 metres continue to use real-time shadows from the game.
"""
import numpy as np
from scipy.ndimage import gaussian_filter

MORNING=(.99489,.205,-.10099)

def shelter(y,sun,pitch=16.,screen=None):
    """Project from the sunward edge, once at each playable sun angle.

    A column in the sweep is a row perpendicular to the major axis of
    the sun. A fractional shift of the running skyline avoids serration.
    Falling angles are rise / major-axis run rather than unit-vector y.
    """
    if screen is None:screen=y
    x,h,z=sun
    vertical=abs(z)>abs(x)
    if vertical:
        z,x=x,z
        y=y.T;screen=screen.T
    flip=x<0
    if flip:y=y[:,::-1];screen=screen[:,::-1]
    across=z/abs(x)
    stride=pitch/abs(x)
    drop=h*stride
    out=np.empty_like(y,dtype='f')
    sky=np.full(len(y)+2,-4000.,'f')
    for j in range(y.shape[1]-1,-1,-1):
        lane=sky[1:-1]
        step=sky[2:] if across>=0 else sky[:-2]
        roof=lane+abs(across)*(step-lane)-drop
        center=y[:,j]
        out[:,j]=np.clip(.5+(center-roof)/(.60*pitch),0.,1.)
        lane[:]=np.maximum(screen[:,j],roof)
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
    rgba=np.empty((*dx.shape,4),'f')
    rgba[:,:,0]=.5-.5*dx*norm
    rgba[:,:,1]=.5-.5*dz*norm
    rgba[:,:,2]=shelter(centers,sun)
    rgba[:,:,3]=shelter(centers,MORNING)
    assert np.isfinite(rgba).all()
    return np.rint(rgba*255).astype('u1').reshape(-1,4)


# Centres and pitch for eight adjacent 1024² texture windows. Order
# follows countrySheet in CanyonCountry.h. Outside these small areas
# the regional 16 m representation covers the full 1,879 km².
SHEETS=[(1056,12112,4.), (0,256,2.), (7504,-4336,2.), (10944,-1264,4.),
        (-6757,-37674,1.), (-8472,-35898,1.), (-6954,-33932,1.), (-4700,4776,2.)]

def crowns(g,x,z,stride,h):
    """Distant rooted trees still need to cast a shadow in the washes."""
    surface=h.copy()
    shapes={'tree-cedar':(2.19,4.01),'tree-young':(2.81,12.7),
            'tree-pine':(3.32,13.1),'tree-cotton':(5.16,12.3),'sage':(1.13,1.)}
    for (key,_,_),chunks in g.groups.items():
        if key not in shapes:continue
        p=np.vstack(chunks)
        m=(np.abs(p[:,3]-x[512])<stride*517)&(np.abs(p[:,11]-z[512])<stride*517)
        if not m.any():continue
        p=p[m]
        r,height=shapes[key]
        cx=(p[:,3]-x[0])/stride;cz=(p[:,11]-z[0])/stride
        radius=np.maximum(.55,r*np.hypot(p[:,0],p[:,8])/stride)
        lift=p[:,5]*height
        extent=round(radius.max()+.99)
        for dj in range(-extent,extent+1):
            j=np.rint(cz).astype(int)+dj
            for di in range(-extent,extent+1):
                i=np.rint(cx).astype(int)+di
                d2=((i-cx)**2+(j-cz)**2)/radius**2
                ix=(i>=0)&(i<len(x))&(j>=0)&(j<len(z))&(d2<1.)
                where=j[ix],i[ix]
                peak=p[ix,7]+lift[ix]*(.43+.57*np.sqrt(1.-d2[ix]))
                np.maximum.at(surface,where,peak)
    return surface

def bridge_shadow(light,piece,x,z,h,sun):
    """Project both sides of the measured span. Store the sunward rock
    position for each beam so rays through the opening remain clear.
    """
    from scipy.ndimage import maximum_filter,map_coordinates
    v,ix=piece
    xx,yy,zz=sun
    def beam(a,b,c):return (c-a*zz/xx,b-a*yy/xx)
    # Work within a small local frame before quantising into half metres.
    cx=x[512];cz=z[512]
    tri=v[ix,:3].reshape(-1,3,3).astype(float)
    tri[:,:,0]-=cx;tri[:,:,2]-=cz
    cloud=[]
    for i in range(5):
        for j in range(5-i):
            cloud.append(tri[:,0]+(tri[:,1]-tri[:,0])*(i*.25)+(tri[:,2]-tri[:,0])*(j*.25))
    a,b,c=np.vstack(cloud).T
    u,w=beam(a,b,c)
    shift=[np.floor(u.min())-2,np.floor(w.min())-2]
    i=np.rint((u-shift[0])*2).astype(int);j=np.rint((w-shift[1])*2).astype(int)
    sheet=np.full((j.max()+4,i.max()+4),-4096.,'f')
    np.maximum.at(sheet,(j,i),a)
    sheet=maximum_filter(sheet,size=3)
    a=x[None,:]-cx
    u,w=beam(a,h,z[:,None]-cz)
    at=map_coordinates(sheet,[(w-shift[1])*2,(u-shift[0])*2],order=0,cval=-4096.)
    mask=gaussian_filter((at>a+.87).astype('f'),1.02)
    return light*(1.-mask)

def ledges(p,g,sun):
    result=np.zeros((2048,4096,4),'u1')
    stone=[view[0] for view in g.views if id(view[0][0]) in g.openings]
    assert len(stone)==3
    a=np.arange(1024)-511.5
    for k,(cx,cz,pitch) in enumerate(SHEETS):
        x=cx+a*pitch;z=cz+a*pitch
        parts=[p.field(x[None,:],rows[:,None]).astype('f') for rows in np.array_split(z,16)]
        h=np.vstack(parts)
        dz,dx=np.gradient(gaussian_filter(h,.53),pitch)
        norm=np.sqrt(1.+dx*dx+dz*dz)
        screen=crowns(g,x,z,pitch,h)
        block=result[1024*(k//4):1024*(k//4+1),1024*(k%4):1024*(k%4+1)]
        block[:,:,0]=np.rint((1.-dx/norm)*127.5)
        block[:,:,1]=np.rint((1.-dz/norm)*127.5)
        for channel,source in enumerate((sun,MORNING),2):
            light=shelter(h,source,pitch,screen)
            if k in (4,5,6):light=bridge_shadow(light,stone[k-4],x,z,h,source)
            assert np.isfinite(light).all()
            block[:,:,channel]=np.rint(light*255)
        print('Relief',k,cx,cz,pitch,'m',round(float(block[:,:,2].mean()),2),flush=True)
    return result.reshape(-1,4)

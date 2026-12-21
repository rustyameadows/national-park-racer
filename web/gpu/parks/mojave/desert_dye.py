"""A lithology and exposure field for each district, aligned in metres.

The map holds three numbers per texel. The first is diffuse exposure and
ridge/crevice shape at distance. The other two are material mixing weights.
At Amboy those separate the basalt ribbons and oxidised clinker. At Kelso
they describe how active the sand looks, and where it appears darkened.
In Death Valley they separate chalky folds from the violet/brown caps, and
cold green-grey seams from warm ones. A USGS unit outline is a broad prior.
No published pixel contains an aerial colour or aerial texture.
"""
from pathlib import Path
import sys
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, maximum_filter, distance_transform_edt, map_coordinates
from scipy.spatial import cKDTree
import numpy as np
from rasterio.features import rasterize
from rasterio.transform import Affine
from desert_pages import deposits
from desert_lines import Itinerary,SUN,at
from desert_survey import Desert,REGIONS,HALF

# Local detail and two sub-metre swatches. The apron and last
# eighty kilometres are common coordinates in all three.
PANELS={
 'AMBO':[(-420,-2256,1),(-292,-493,.5),(217,-1186,.5)],
 'KELS':[(-1264,-2992,2),(-90,600,.5),(792,1260,.5)],
 'ARTD':[(-3520,-4608,3),(1576,-630,.5),(-723,-1380,.5)]
}
def sat(a):
    return np.clip(a,0.,1.)

def smooth(a,b,x):
    v=sat((x-a)/(b-a))
    return v*v*(3.-2.*v)

def shade(a,step,sun):
    sx,sy,sz=sun
    dz,dx=np.gradient(a/step)
    light=(sy-sx*dx-sz*dz)/(np.linalg.norm(sun)*np.sqrt(1.+dx*dx+dz*dz))
    v=np.zeros_like(a)
    k=np.arange(len(a))
    # Propagate the topmost occluder away from the sun.
    for i in range(1,len(a[0])):
        p=int(round(i*sz/abs(sx)))-int(round((i-1)*sz/abs(sx)))
        q=~i if sx>0 else i
        prev=-i if sx>0 else i-1
        j=np.clip(k+p,0,len(a)-1)
        v[:,q]=np.maximum(0.,a[j,prev]+v[j,prev]-a[:,q]-step*sy/abs(sx))
    signal=sat(light+.027)*(1.-sat(v/(step*.76))*.91)
    local=(a-blur(a,1.42))/step
    reentrant=(a-blur(a,5.37))/step
    bend=np.tanh(local*1.38+reentrant*.184)
    exposure=sat(.206+.525*signal+.263*bend)
    return exposure,dz,dx,bend

def survey(s,u,v,step):
    if step>=1:
        return s.grid(u.astype(int),v.astype(int),step)
    return s.sample(np.stack(np.meshgrid(u,v),axis=-1),'bed')

def evidence(s,u,v,step):
    # On the near panel only, classify over the smaller footprints.
    # Full resolution is available inside the surveyed route strips.
    # Normalize over small neighbourhoods before classifying.
    if step>=4:
        i=(u.astype(int)+HALF)//4;j=(v.astype(int)+HALF)//4
        c=s.map('tone')[np.ix_(np.clip(j,0,HALF//2),np.clip(i,0,HALF//2))].astype('f4')
        c[:,abs(u)>HALF]=0;c[abs(v)>HALF,:]=0
        return c
    c=np.empty((len(v),len(u),4),'f4')
    for j in range(0,len(v),128):
        p=np.stack(np.meshgrid(u,v[j:j+128]),axis=-1)
        if step<1.1:
            c[j:j+128]=s.ortho(p,(1,2,3,4))
        else:c[j:j+128]=s.sample(p,'tone')
    return c

def roadshade(r,u,v,step,value):
    # Trace narrow sealed lanes into the far exposure. This keeps a road
    # readable several kilometres away, where local vectors have faded.
    for line in r.lines:
        if line.kind<4:continue
        q=(at(line.p,np.arange(0.,line.length,min(2.,step*.52)))-[u[0],v[0]])/step
        a,b=q.min(0).astype(int)-5
        x,z=q.max(0).astype(int)+6
        a=max(0,a);b=max(0,b);x=min(x,len(u));z=min(z,len(v))
        if a>=x or b>=z:continue
        d,_=cKDTree(q).query(np.stack(np.meshgrid(np.arange(a,x),np.arange(b,z)),axis=-1),distance_upper_bound=4.8)
        width=3.72 if line.kind==6 else 2.95
        mark=smooth(width+step*.79,max(0.,width-step*.42),d*step)*min(1.,width*1.28/step)
        value[b:z,a:x]+=mark*(-.39 if line.kind>4 else .094)

def palette(s,u,v,step,primary,secondary,exposure,bend,contrast):
    """Feather the seven hand-drawn colour families across the relief.
    These are local hue/value goals. They do not flatten the measured
    washes, bake a sky into the stone, or replace an occluding ridge."""
    groups=s.source('palette-faces.json')['patches']
    value=[.76,.804,.58,.702,.222,.654,.532]
    warmth=[.469,.445,.212,.407,.344,.193,.239]
    strength=[.677,.783,.672,.692,.762,.778,.698]
    transform=Affine(step,0,u[0]-.5*step,0,step,v[0]-.5*step)
    start=primary.copy()
    chroma=secondary.copy()
    # Ordinary brown, rose and grey outside these mineral seams.
    secondary[:]=.591+(chroma-.552)*.566-.048*(1.-primary)
    for i in range(7):
        key='P'+str(i+1)
        ring=s.to_local(groups[key]['ring_EN_m']).tolist()
        patch=rasterize([dict(type='Polygon',coordinates=[ring])],out_shape=primary.shape,transform=transform,dtype='uint8')
        f=blur(patch.astype('f4'),2.98/step)
        q=smooth(.018,.817,f)
        # Rock partings break the larger masses into irregular folds.
        opacity=strength[i]*q*sat(.43+.647*contrast+.078*bend)
        primary+=opacity*(value[i]+.37*(start-.586)+.032*bend-primary)
        secondary+=opacity*(warmth[i]+.298*(chroma-.339)-secondary)
        if key=='P5':exposure-=q*.059
    exposure[:]=sat(.479+1.116*(exposure-.49))

def weights(r,points,w,h):
    s=r.s;x,z,step=points
    u=x+np.arange(w)*step;v=z+np.arange(h)*step
    a=survey(s,u,v,step)
    assert np.isfinite(a).all()
    exposure,dz,dx,bend=shade(a,step,SUN[s.code])
    slope=np.hypot(dx,dz)
    sharp=smooth(.079,.427,slope)
    if step>=40:
        # Do not try to infer contacts between outcroppings in the
        # mountains on the far horizon.
        base={'AMBO':(.358,.525),'KELS':(.079,.661),'ARTD':(.315,.566)}[s.code]
        return np.rint(np.stack([exposure,.0*a+base[0],.0*a+base[1]],2)*255).astype('u1')
    c=evidence(s,u,v,step)
    red,green,blue,infra=c.transpose(2,0,1)
    valid=(red>20)&(infra>5)
    ok=sat(distance_transform_edt(valid)/19).astype('f4')
    # Suppress deep terrain shadows as well as artificial dark strips
    # before inferring a material. A high IR fraction in a dark patch
    # is a reason to reduce the local basalt estimate.
    spread=max(.872,1.57/step)
    light=blur(red,spread)
    idx=(infra-red)/(red+infra+1)
    dev=blur(abs(red-light),spread*1.7)
    ridge=blur(red-green,spread)
    if s.name!='artists':
        affine=Affine(step,0,x-.5*step,0,step,z-.5*step)
        rock=rasterize([(geom,1 if key in ('Qba','Qaed+Qyed') else 2)
                        for geom,key in deposits(s)],out_shape=a.shape,transform=affine,dtype='u1')
        shape=blur((rock>0).astype('f4'),max(1.,17./step))
        large=blur((rock==1).astype('f4'),max(.82,11./step))
    if s.name=='amboy':
        radius=np.hypot(u[None,:]+41,v[:,None]+231).astype('f4')
        cone=smooth(268.,168.,radius)
        rough=smooth(4.,29.,dev)
        contact=blur(red,max(.69,.629/step))
        black=smooth(176.,96.,contact)-.234*smooth(.041,.18,idx)
        crust=sat(.882*shape+.12*large+.231*sharp+.038)
        # Map the pale openings in the crater separately. The small
        # lenses at the bottom are surfaces of dry silt.
        basalt=sat(.073*shape+black*.984+.112*rough+.127*cone)
        coal=basalt*np.maximum(crust,cone)
        primary=.18+.206*sharp+ok*(coal-.18-.206*sharp)
        warmth=.473+.253*cone+.072*bend
        warmth+=ok*(.424*sat((ridge-1.)/14.)-.249+.22*(idx+.067))
        secondary=sat(warmth)
        if (x,z,step)==PANELS['AMBO'][1]:
            # B44 / B48 / B54 and two separate 4 cm elevation contours.
            # Hold the low black divide between them. The two centres
            # remain 1.84 m apart vertically on the original surface.
            level=np.zeros_like(a)
            for patch in s.source('registration.json')['floorLenses'].values():
                ring=s.to_local(patch['outline_EN_m']).tolist()
                footprint=rasterize([dict(type='Polygon',coordinates=[ring])],
                                     out_shape=a.shape,transform=affine,dtype='uint8')
                near=blur(footprint.astype('f4'),1.62/step)
                grade=smooth(.401,.065,abs(a-patch['nominal_H_m']))
                level=np.maximum(level,smooth(.061,.759,near)*(.48+.52*grade))
            # A few dark clinkers and old footsteps break the pale surface.
            bed=smooth(98.,61.,radius)
            soot=bed*(1.-level)
            primary+=soot*.798*np.maximum(.621-primary,0.)
            primary+=level*(.117+.125*rough+.123*bend-primary)
            secondary+=bed*(.21*(.414-secondary)-.071*level)

    elif s.name=='kelso':
        # Bright open sand persists across its shaded slip face. Dark
        # outlying patches and the older lobes retain much more grass.
        high=smooth(831.,894.,a)
        core=smooth(2740.,615.,np.hypot(u[None,:]-123,v[:,None]-951)).astype('f4')
        clarity=smooth(15.3,1.73,dev)
        mobile=sat(.27*shape+.43*large+.43*high*core)
        sand=sat(.34*clarity+.55*smooth(176.,222.,light)+.19*sharp-.10)
        primary=sat(mobile*(.36+.79*ok*sand)+.072+ok*.17*sand)
        # Wind-scoured shoulders still read as sand when the only
        # available aerial is in shadow (K09, K11, K21).
        primary=np.maximum(primary,.913*high*core)
        secondary=sat(.553-.154*bend+ok*sat((214.-light)/86.)*.29-.066*primary)
        exposure=sat(exposure-ok*(1.-primary)*sat(dev/26.)*.207)
    else:
        salt=smooth(-57.,-76.,a)
        # Muted warm country around a small area of colourful seams.
        # The sign of the red-green difference survives changes in
        # lightness better than classifying red or green in isolation.
        contrast=smooth(61.,115.,light)
        dark=smooth(122.,64.,light)
        mineral=smooth(98.,199.,light)+.087*bend
        primary=sat(.381+ok*(mineral-.381+.34*dark)+.18*salt)
        primary=np.maximum(primary,.894*salt)
        oxidized=.51+(ridge-6.0)*.021
        primary+=.04*smooth(6.,17.,dev)
        secondary=sat(.571+ok*contrast*(oxidized-.571))
        # These limits came from the inventory and the opposite
        # overlook. Keep colour deep in the south-facing gullies.
        p=np.hypot((u[None,:]-1902)/244,(v[:,None]+413)/117)
        lobe=smooth(1.45,.34,p).astype('f4')
        lavender=blur(((red+blue)*.5-green),spread)
        secondary+=lobe*contrast*(.013*(ridge-6.)+.006*(lavender+3.))
        secondary+=.039*sharp*(1.-lobe)
        exposure=sat(exposure+ok*(1.-dark)*np.clip((red-light)/73.,-.103,.12))
        if (x,z,step)==PANELS['ARTD'][1]:
            palette(s,u,v,step,primary,secondary,exposure,bend,contrast)
    roadshade(r,u,v,step,exposure)
    return np.rint(np.stack([sat(exposure),sat(primary),sat(secondary)],2)*255).astype('u1')

def bake(s):
    ride=Itinerary(s)
    tiles=np.empty((4096,4096,3),'u1')
    near,one,two=PANELS[s.code]
    for x,z,w,h,panel in [(2048,2048,2048,2048,(-40960,-40960,40)),
                           (2048,0,2048,2048,(-12288,-12288,12)),
                           (0,0,2048,3072,near),(0,3072,1024,1024,one),(1024,3072,1024,1024,two)]:
        tile=weights(ride,panel,w,h)
        tiles[z:z+h,x:x+w]=tile
        print(s.code,panel,np.mean(tile,axis=(0,1)).round(1),flush=True)
    # The artist panels use subtle chroma excursions. Limit the WebP
    # encoder's colour rounding so those differences survive the bake.
    Image.fromarray(tiles).save(s.folder/'weights.webp',quality=92,method=5)

if __name__=='__main__':
    for k in sys.argv[1:] or REGIONS:bake(Desert(k))

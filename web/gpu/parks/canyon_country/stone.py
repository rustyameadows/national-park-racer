"""Three separate spans. Match their tops to the registered laser strips.

Soffits use the park's thickness at midspan and the silhouettes of the
individual photographic plates. They are also the camera's collision mesh.
"""
import numpy as np
from country import ROOT,unit,xy,smooth
from geometry import grid,join,rgb,place,transform
from arches import FRAME, data, world

def signed(x,exponent):return np.sign(x)*np.abs(x)**exponent

def skin(q,c,kind=18):
    n=unit(np.cross(np.gradient(q,axis=0),np.roll(q,-1,axis=1)-np.roll(q,1,axis=1)))
    ring=np.r_[0:q.shape[1],0]
    return grid(q[:,ring],c[:,ring],kind,normals=n[:,ring])

def mass(beds,count,seed,angle=.0,weather=.081):
    """A superellipse with fractures carried across adjacent beds."""
    rng=np.random.default_rng(seed)
    theta=np.arange(count)*(2*np.pi/count)+angle+rng.uniform(-.43,.43,count)*np.pi/count
    flute=.36*np.sin(theta*5.0)+.24*np.sin(theta*9+2.2)+.54*rng.uniform(-1,1,count)
    light=rng.uniform(.89,1.056,count)
    rings=[];colour=[]
    for i,(h,a,b,x,z,p,c) in enumerate(beds):
        r=1+weather*(flute+.486*rng.uniform(-1,1,count))
        dy=min(a*.042,.104)*(.68*flute+rng.uniform(-.35,.35,count))
        if i==len(beds)-1:dy[:]=0.
        rings.append(np.c_[x+r*a*signed(np.cos(theta),p),h+dy,z+r*b*signed(np.sin(theta),p)])
        colour.append(rgb(c)[None,:]*(light*rng.uniform(.94,1.085,count))[:,None])
    return skin(np.array(rings),np.array(colour))


def banks(k,u,y,v,side,top):
    """Fit the lips to returns on the actual near and far side.

    An empty bin is not a rock face. Only accept laser returns supported
    by the expected side of the rock within 3 m. Carry evidence into
    neighbouring metre cells, blending into the drawn cut in shadow.
    """
    from arches import samples,local
    from scipy.ndimage import gaussian_filter,map_coordinates
    q=samples(k)
    a,b=local(k,q[:,:2]).T
    h=q[:,2]-1500.
    floor=top.min()-{'sipapu':34,'owachomo':10,'kachina':32}[k]
    valid=(h>floor)&(a>u[0])&(a<u[-1])&(abs(b)<37)
    a,b,h=a[valid],b[valid],h[valid]
    index=np.rint((a-u[0])/(u[1]-u[0])).astype(int)
    dims=(int(top.max()-floor)+3,int(u[-1]-u[0])+3)
    fit=v.copy()
    for sign in (-1.,1.):
        cols=side*sign>0
        # Only fit the exposed wall. Points on the level top and the
        # occluded underside are handled by their own measurements.
        target=y[:,cols]
        radius=v[:,cols]
        shape=np.argmin(abs(target[index]-h[:,None]),axis=1)
        diff=b-radius[index,shape]
        ok=(abs(diff)<3.)&(h<top[index]-.50)&(h>target[index].min(axis=1)+.45)
        cell=(h[ok]-floor).astype(int),(a[ok]-u[0]).astype(int)
        totals=np.zeros(dims);count=np.zeros(dims)
        np.add.at(totals,cell,diff[ok]);np.add.at(count,cell,1.)
        # Avoid snapping to a single isolated tree or a stray low return.
        avg=totals/np.maximum(count,1.)
        mass=np.minimum(count*.14,1.)
        weight=gaussian_filter(mass,(.77,1.12))
        delta=gaussian_filter(mass*avg,(.77,1.12))/(.108+weight)
        ij=[target-floor-.5,np.broadcast_to(u[:,None]-u[0]-.5,target.shape)]
        blend=smooth(.2,1.72,top[:,None]-target)*smooth(0.,1.05,target-target.min(axis=1)[:,None])
        fit[:,cols]+=blend*map_coordinates(delta,ij,order=1)
        print(k,'observed side',int(sign),int(ok.sum()),flush=True)
    return fit

def arch(k,p=None):
    rec,profile,_=data(k)
    at=rec['centre']
    half=rec['nps']['span']*.5
    thick=rec['nps']['thickness']
    # Start and finish the shell inside the measured abutments. Use more
    # longitudinal sections near the springs where the roof falls steeply.
    u=np.linspace(at-half-19,at+half+19,301)
    left,right,top=(np.interp(u,profile[:,0],col) for col in profile.T[1:])
    t=(u-at)/half
    side=np.abs(t)
    top=top-1500.
    # The thick central ledge steps back on the downstream face. Sipapu
    # has a high, asymmetric barrel. The thin end at Owachomo stays level
    # until the pale stone turns down sharply at the eastern spring.
    if k=='kachina':
        scale=.56;shear=-.024
        U=[-1.1,-.98,-.91,-.79,-.67,-.42,-.27,-.06,.18,.44,.72,.82,.91,.99,1.1]
        drop=[42.,37.,22.,14.3,11.6,5.1,1.6,.0,1.32,1.51,4.9,9.4,17.,32.,43.]
        rgb0='d29a70';cap='e8c49c'
    elif k=='sipapu':
        scale=.75;shear=-.108
        U=[-1.1,-1.,-.96,-.84,-.63,-.43,-.23,-.04,.22,.42,.54,.69,.78,.88,.96,1.,1.1]
        drop=[58.,51.,34.,21.,14.,7.2,4.,.2,2.,6.2,8.,13.,19.,29.,41.,52.,57.]
        rgb0='d0905e';cap='e5bd8e'
    else:
        scale=.51;shear=.026
        U=[-1.1,-1.,-.93,-.85,-.76,-.625,-.39,-.24,-.05,.1,.22,.42,.63,.78,.85,.9,.96,1.,1.1]
        drop=[37.,28.,16.,12.,7.8,3.8,1.12,.49,.16,.08,.68,.51,.88,1.64,4.66,9.,15.,28.,38.]
        rgb0='d98955';cap='f0c698'
    low=top-thick-np.interp(t,U,drop)
    low+=.22*np.sin(u*.41)+.129*np.sin(u*1.28-.56)
    centre=len(u)//2
    low+=(top[centre]-thick-low[centre])*smooth(.6,.11,side)
    mid=(left+right)*.5
    span=(right-left)*.5
    r=smooth(.61,1.11,side)
    # Recesses below the lip retain fairly level bedding. Build each
    # face with separate widths. Top returns alone miss most of Kachina's
    # asymmetrical second storey, including the broad upstream ledge.
    phase=np.arange(120)[None,:]*np.pi/60.
    f=signed(np.cos(phase),.98)
    g=signed(np.sin(phase),scale if k!='owachomo' else .58)
    if k=='sipapu':g=-g
    h0=top[:,None]
    y=.5*((1+f)*h0+(1-f)*low[:,None])
    depth=h0-y
    bed=top[centre]-y+.022*u[:,None]
    undulate=.167*np.sin(u[:,None]*.77)+.071*np.sin(u[:,None]*2.15)
    stratum=.351*np.sin(.862*bed)+.074*np.sin(2.7*bed)
    weather=.129*np.sin(phase*5.+.25*u[:,None])+.046*np.sin(.29*y+.78*u[:,None])
    root=r[:,None]
    beyond=np.abs(u-at)-half
    # The joint rounds into solid rock on each bank, never an open
    # extrusion at the end of an exposed cliff.
    transition=smooth(1.,19.,beyond)[:,None]
    if k=='kachina':
        first=np.interp(depth,[0,1,3,5,8,10,12,14,17,22,26,33,44,64],
                               [0,1.3,2.7,3.3,3.7,4.,9.,12.,13.,14.,16.,19.,19.,24.])
        second=np.interp(depth,[0,1,4,7,9,11,12,13,16,19,23,27,40,64],
                                [0,.4,.8,.6,1.7,4.8,7.,8.1,8.,8.7,9.,9.5,12.,18.])
        expand=np.where(g<0,first+3.3*smooth(2.,22.,u)[:,None],second+root*2.12)
        expand+=root*3.8
        g=np.sign(g)*np.minimum(1.,np.abs(g)*1.17)**.48
    elif k=='sipapu':
        expand=np.interp(depth,[0,1.4,3.5,6.1,9,11,14,18,29,40,67],
                                [0,.78,1.04,1.52,.31,.67,1.53,1.86,3.2,7.4,12.6])
        expand+=np.where(g<0,smooth(12.,30.,depth)*smooth(4.,23.,u)[:,None]*8.4,0)
        expand+=root*3.75
        g=np.sign(g)*np.minimum(1.,np.abs(g)*1.16)**.61
    else:
        expand=np.interp(depth,[0,.8,2.,3.5,5,9,19,36],[0,.34,.23,.69,1.2,2.3,3.8,7.])
        expand+=root*3.82
        stratum*=.54
    broad=span[:,None]+expand+stratum+weather+undulate
    # A metre of slope may be enough to catch a fine line of shade.
    # Preserve the centre crest and the measured midspan thickness.
    v=mid[:,None]+broad*g+shear*depth
    v=banks(k,u,y,v,g[0],top)
    from scipy.ndimage import gaussian_filter
    # Filter at the mesh spacing, especially where the vertical sampling
    # interval grows near a spring. Leave the crown and thickness intact.
    v=gaussian_filter(v,(1.61,.712),mode=('nearest','wrap'))
    v=mid[:,None]+(v-mid[:,None])*(1.-.82*transition)
    y+=.151*np.sin(u[:,None]*1.17+phase*3.41)*np.abs(g)-.21*np.abs(g)**5
    y-=transition*10.
    U=np.broadcast_to(u[:,None],v.shape)
    pos=xy('mes',world(k,np.stack([U,v],-1)))
    q=np.stack([pos[...,0],y,pos[...,1]],-1)
    if p is not None:
        pts=q[[0,-1]]
        assert np.max(pts[...,1]-p.field(pts[...,0],pts[...,2]))<-1.,k
    seam=.36*np.cos(.283*u[:,None]+.13*y)+.4*np.sin(1.823*u[:,None]+.067*y)
    streak=smooth(.251,.755,seam+.174*np.cos(u[:,None]*3.82-.031*y))
    sand=smooth(3.7,.12,depth+.31*stratum)
    vein=.078*np.sin(bed*1.76)+.036*np.sin(2.826*bed)+.092*np.cos(.64*bed)
    bright=(.895+.107*f+vein+.052*weather)*(1.-.157*streak*(1.-sand*.62))
    col=(rgb(rgb0)+(rgb(cap)-rgb(rgb0))*sand[...,None])*bright[...,None]
    # Warm light bounces off the canyon floor onto the bottom of the span.
    col+=np.array([.114,.056,.024])*smooth(-.35,-.96,f)[...,None]
    piece=skin(q,col)
    vtx=piece[0].reshape((len(u),-1,13))
    assert np.mean(vtx[:,0,4])>.70,(k,'crown normals',vtx[:,0,4].mean())
    print(k,'crest',round(top[len(top)//2]+1500.,1),'thickness',round((top-low)[len(top)//2],1),
          'span',2*half,flush=True)
    return piece

def install(g,p):
    g.openings=set()
    for k in FRAME:
        mesh=arch(k,p)
        g.openings.add(id(mesh[0]))
        g.static(mesh,end=5440)
        rec,_,_=data(k)
        mid=xy('mes',rec['anchor'])
        g.pads.append((*mid,37. if k=='owachomo' else 54.))

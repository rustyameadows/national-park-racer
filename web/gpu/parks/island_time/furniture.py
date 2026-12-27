"""Export whole roadside assemblies so a reverse view, pan or mirror cannot
drop a post while leaving the face or a string of pennants in midair.

Instance the repeated race fixtures as units. Keep the detailed lettering
on park signs as a separate near pass. Solids and clearings stay in the
same survey coordinates as the original timber uprights.
"""
import numpy as np
from geometry import Gallery, join, place, transform
from places import Frame
from signs import flags, plaque


def woodwork(g):
    """Bake the colours, normals and dimensions of the local timbers."""
    for (model,mode,end),blocks in g.groups.items():
        assert model in ('box8','box9')
        piece=g.models[model][0][0]
        for pose in np.vstack(blocks):
            yield transform(piece,pose[None])


def on_course(f,name,reach,make,*args):
    key='road-'+name
    if key not in f.g.models:
        local=Gallery()
        make(Frame(local,[0.,0.,0.]),*args)
        assert not local.solids and not local.pads
        pieces=list(woodwork(local))
        pieces.extend(view[0] for view in local.views)
        f.g.models[key]=[(join(pieces),0.,0.)]
        # The camera on the long downhill sees several successive markers.
        # Bound the distance step between any two posts in a draw cluster.
        f.g.spacing[key]=12
    f.g.group(key,place(f.o,angle=f.yaw),mode=1,end=reach)


def turn_board(f,turn):
    f.box(0,.36,0,.123,2.51,.132,'654831')
    f.box(0,1.42,0,1.15,.86,.113,'123939')
    for off in (-.254,.254):
        for sign in (-1,1):
            f.post((off-.137*turn,1.42+.28*sign,.08),
                   (off+.135*turn,1.42,.08),.13,'ffbf37',kind=9)


def closure(f,w,sign):
    f.box([-.84*w,.84*w],.33,0,.14,1.56,.14,'865a3a')
    f.box(0,.67,0,2*w,.70,.112,'153b38')
    f.box(0,1.02,0,2*w+.014,.064,.162,'ffbf37',9)
    u=np.linspace(-w+.41,w-.41,round(w*2))
    for tip in (-1,1):
        f.post((u-.143*sign,.67+.251*tip,.09),(u+.134*sign,.67,.09),.128,
               'ffcf59',kind=9)


def pennants(f,w):
    f.box([-w,w],1.62,0,.125,6.57,.125,'754828')
    flags(f,w,4.51)


def park_sign(f,title,sub):
    # Letter contours are authored per location, already in world space.
    display=Gallery()
    plaque(Frame(display,f.o,f.yaw),title,sub,1.62,3.93)
    f.g.static(join(list(woodwork(display))),end=530)
    f.g.views.extend(display.views)
    f.g.solids.extend(display.solids)
    f.g.pads.extend(display.pads)

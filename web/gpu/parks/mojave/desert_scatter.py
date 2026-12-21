"""Measured terrain accents. Shape and height are art.

Record the positions of high folds and of *likely* plants along the
survey strips. Avoid confusing black basalt, deep relief shadow, flat
sand hollows, buildings or the edge paint with a plant. No species or
fine details are claimed from the remotely sensed measurements.
"""
from collections import defaultdict
import numpy as np,sys
import rasterio as rio
from rasterio.windows import Window
from scipy.spatial import cKDTree
from scipy.ndimage import maximum_filter,gaussian_filter as blur
from desert_survey import REGIONS,Desert
from desert_lines import Itinerary,at

def candidates(s):
    for file,item in s.inputs('a'):
        with rio.open(file) as f:
            part=item['level0']
            w,h=part['block']
            for row,a,b in part['rows']:
                x,z=a*w,row*h
                block=f.read([1,2,3,4],window=Window(x,z,min((b-a)*w,f.width-x),min(h,f.height-z))).astype('f4')
                red,green,blue,nir=block
                nd=(nir-red)/(nir+red+1.)
                excess=green-red+.118*red
                contrast=blur(red,5.)-red
                response=blur(contrast*.019+11.1*(nd+.018)+.014*excess,.756)
                canopy=blur(np.clip((nd+.003)*10.58,0,1),1.41)
                good=(response>1.09)&(red>31)&(nd>-.026)&(response==maximum_filter(response,7))
                j,i=np.where(good)
                if not len(j):continue
                e,n=f.transform*(x+i+.5,z+j+.5)
                xy=np.column_stack([e-s.e,s.n-n])
                yield np.column_stack([xy,response[j,i],canopy[j,i],contrast[j,i]])

def crowns(ride,kd):
    s=ride.s
    a=np.vstack(list(candidates(s)))
    xy=a[:,:2]
    y=s.sample(xy)
    # There is almost no perennial scrub on the bare cone, sharp
    # active slip face, or the unvegetated salt. Keep the badlands bare.
    dist,_=kd.query(xy,distance_upper_bound=251.)
    choose=(dist>2.7)&(dist<80+np.minimum(148.,(a[:,2]-1.)*74.))&np.isfinite(y)
    x,z=xy.T
    if s.code=='AMBO':
        choose&=(np.hypot(x+39,z+235)>305.)&(a[:,4]>19)
    elif s.code=='KELS':
        choose&=~((np.hypot(x-139,z-880)<992)&(y>835))&(a[:,4]>15.)
    else:
        choose&=(y<-32)&(y>-69)&(a[:,4]>22)&(a[:,2]>1.624)
    a=a[choose]
    _,idx=np.unique(np.round(a[:,:2]*.57),axis=0,return_index=True)
    return np.round(a[idx,:4]*[2.,2.,30.,227.]).astype('<i2')

def highpoints(ride,kd):
    s=ride.s;rows=[]
    if s.code=='KELS':return np.empty((0,4),'<i2')
    # Find convex kinks in the *one metre* topography. Fit relief on
    # their upper faces instead of sprinkling blocks down every slope.
    bed=s.map('bed')
    for v in range(0,len(bed)-1,768):
        a=max(0,v-21);b=min(len(bed),v+789)
        y=bed[a:b]
        u=y-blur(y,1.31)
        rough=blur(abs(u),2.24)
        gap=y-blur(y,4.18)
        response=(u*.89+gap*.28+.206*rough)
        j,i=np.where((response==maximum_filter(response,6))&(response>.14)&(u>.054))
        good=(j+a>=v)&(j+a<v+768)
        j=j[good];i=i[good]
        x,z=i+s.left,j+a+s.top
        d,_=kd.query(np.column_stack([x,z]),distance_upper_bound=382.)
        active=(d>2.87)&(d<246.)
        if s.code=='AMBO':
            active|=(np.hypot(x+41,z+231)<385.)&(d>1.12)
            active&=~((x>3930)&(z<-1690))
        else:active&=(y[j,i]>-26.)&(response[j,i]>.216)
        p=np.column_stack([x,z,response[j,i],rough[j,i]])[active]
        if len(p):rows.append(p)
    if not rows:return np.empty((0,4),'<i2')
    a=np.vstack(rows)
    return np.round(a*[2.,2.,300.,360.]).astype('<i2')

def breakage(s):
    # Bare clinker between the highway and the cone. Resolve the edges
    # of individual dark seams on the narrow 60 cm sheets. Sample peaks
    # at least a metre apart, use the channel sign to separate these
    # *material* cues from large convex breaks in the metre survey.
    x,z=np.meshgrid(np.arange(-264,1340,.64),np.arange(-1932,-383,.64))
    features=s.ortho(np.stack([x,z],-1),bands=(1,2,3,4))
    r,g,b,k=features.transpose(2,0,1)
    t=r*.46+g*.38+b*.16
    shape=(173-blur(t,.673))*.631+.717*(blur(t,2.441)-t)
    strength=np.maximum(0,shape-.44*np.maximum(0,k-r-6))
    response=blur(strength,.477)
    n=(response==maximum_filter(response,4))&(response>16.)&(t>18)
    p,q=x[n],z[n]
    ridge=np.rint(response[n]*2.1)
    wide=np.rint(blur(response,2.369)[n])
    return np.column_stack([np.rint(2*p),np.rint(2*q),-ridge,wide]).astype('<i2')

def make(s):
    ride=Itinerary(s)
    network=np.vstack([at(line.p,np.arange(0.,line.length,1.8)) for line in [*ride.lines,ride.course]])
    kd=cKDTree(network)
    brush=crowns(ride,kd)
    np.save(s.folder/'crowns.npy',brush)
    rock=highpoints(ride,kd)
    if s.code=='AMBO':rock=np.vstack([rock,breakage(s)])
    np.save(s.folder/'exposures.npy',rock)
    print(s.code,len(brush),'crown candidates',len(rock),'outcrops',flush=True)
if __name__=='__main__':
    for k in sys.argv[1:] or REGIONS:make(Desert(k))

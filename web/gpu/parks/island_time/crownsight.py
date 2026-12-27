"""Place the big coastal trees from the upper-return study.

A maximum is a crown candidate, not a stem survey or species ID. First remove
the interpreted building footprints and the cleared lot. Where an upper
return sits over the road, preserve its height but move the trunk out of play.
"""
import numpy as np
from scipy.ndimage import (binary_closing, distance_transform_edt, gaussian_filter,
                           maximum_filter, median_filter, map_coordinates)
import rasterio as rio

from voyage import FIELD
from geometry import place
from forest import tint

SHADOW=['1d4c32','3d6336','517733','355931','384f31','3d7138','22492f']
PLANT=['4f893b','659736','538036','83a233','3a693b','29613e']


class Crowns:
    def __init__(self,area):
        name='Waiakea' if area.code=='HILO' else 'Honomu'
        with rio.open(FIELD/'canopy'/(name+'.tif')) as f:
            a=f.read(1)
            e,n,_=area.origin
            self.offset=[f.bounds.left+.5-e,n-f.bounds.top+.5]
        self.valid=a!=255
        self.h=gaussian_filter(median_filter(np.where(self.valid,a*.25,0).astype('f'),3),2.1)

    def exposure(self,biome):
        # Reuse the bay's unused blue channel for the open-sky estimate.
        # Align the two pixel-centre conventions exactly in ten-metre cells.
        height=np.clip((self.h-2.)/16.,0.,1.)*self.valid
        dx,dz=np.rint((np.array(self.offset)-.5)/10).astype(int)+biome.side//2
        h,w=self.h.shape
        openness=height.reshape(h//10,10,w//10,10).mean(axis=(1,3))
        # Disregard the former hotel even in the occlusion field.
        z,x=np.mgrid[:h//10,:w//10]*10+5
        openness[((x+self.offset[0]-475.)/47)**2+((z+self.offset[1]+307.)/39)**2<1]=0
        biome.data[:,:,2]=0
        biome.data[dz:dz+h//10,dx:dx+w//10,2]=np.rint(gaussian_filter(openness,.48)*252).astype('u1')

    def at(self,pts):
        x,z=(pts-self.offset).T
        value=map_coordinates(self.h,[z,x],order=1,mode='constant')
        measured=map_coordinates(self.valid,[z,x],order=0,mode='constant')
        return value,measured

    def peaks(self):
        mask=binary_closing(self.h>7.,iterations=2)
        radius=distance_transform_edt(mask)
        i,j=np.nonzero((self.h>12)&(self.h==maximum_filter(self.h,17))&(radius>4))
        return np.c_[j,i]+self.offset,self.h[i,j],radius[i,j]


def approach(woods,pts,amount,scale):
    """Keep the low yards and the larger groups behind Honomū. Outside
    this window fall back to the cloud-masked greenness observation."""
    tops=Crowns(woods.area)
    h,known=tops.at(pts)
    planted=np.where(h>7.5,np.clip((h-5.)/12,.25,.89),.0)
    amount[known]=planted[known]
    scale[known]=np.clip(h[known]/16.,.48,1.71)


def bay(woods,pts,gap,keep,draw,density,green):
    tops=Crowns(woods.area)
    tops.exposure(woods.bio)
    height,known=tops.at(pts)
    rng=np.random.default_rng(4172)
    p=woods.p
    b=p.area.by
    # Exclude the former hotel even if an older ray still hits a roof.
    def cleared(v):
        x,z=v.T
        return ((x-475)/47.)**2+((z+307)/39.)**2<1
    # Locate a group of point returns with the shape of a wide spreading fig.
    # The road curves between several of them. Reject the close second peaks
    # of the same tree instead of drawing additional trunks through the road.
    peak,h,r=tops.peaks()
    delta,i=woods.lanes.query(peak)
    ok=(h>17)&(r>8.4)&(delta<36)&(peak[:,0]>242)&(peak[:,1]>-292)&(peak[:,1]<247)
    ok&=(i<len(b['garden'].p)+len(b['peninsula'].p))&~cleared(peak)
    chosen=[]
    order=np.argsort(-(h+r),kind='stable')
    for j in order[ok[order]]:
        width=np.clip(.114*r[j]+.71,1.47,2.64)
        center=peak[j]
        right=woods.right[i[j]]
        shift=right@(center-p.paths[i[j]])
        # Keep even the broadest roots away from the outside wheel.
        center=center+right*(1 if shift>=0 else -1)*max(0,woods.width[i[j]]+4.6*width-abs(shift))
        d,q=woods.lanes.query(center)
        if d<woods.width[q]+4.43*width:continue
        if any((center[0]-a)**2+(center[1]-b)**2<(u+2)**2 for a,b,u in woods.pads):continue
        if any(((center-v)**2).sum()<(4.17*(width+w))**2 for v,w,y in chosen):continue
        if p.field(center[:1],center[1:])[0]<1:continue
        chosen.append((center,width,np.clip(h[j]/13.5,1.23,2.39)))
    for center,w,y in chosen:
        x,z=center
        here=np.array([x,p.field([x],[z])[0]-.17,z])
        tone=tint(SHADOW,rng.random(1),rng.uniform(.93,1.19,1))
        woods.g.group('treeBanyan',place(here,[w,y,w],rng.uniform(-np.pi,np.pi),tone,rng.random(1)))
        woods.g.solid(here,1.24*w,5.9*y)
        # Low stems among the heavier drooping roots catch the advancing sun.
        keep&=np.sum((pts-center)**2,axis=1)>(6.04*w)**2
    # Use measured gaps to keep the lawns and fairways open. Preserve a few
    # extra palms on the tidal island and at the far end of the footbridge.
    x,z=pts.T
    key=p.field(x,z)
    keep&=~cleared(pts)&(key>.68)
    palm=((z<-180)&(x<365))|((x<100)&(z<137))|((z<-291)&(x<706))
    edge=(gap<12)&(x>249)
    amount=np.where(known,np.clip(height/25.,0.,.71),.39*density+.08*green+.31*edge)
    amount=np.where(palm,np.maximum(amount,.154),amount)
    island=(z<-320)&(x<318)
    low=(x<330)&(x>103)&(z<128)&(z>-144)
    amount=np.where(low,amount*.64,amount)
    # A single return is not a tree on the exposed service roofs.
    keep&=draw<amount
    coco=keep&(palm|island)
    broad=keep&~coco
    scales=np.where(known,np.clip(height/17.,.49,1.71),rng.uniform(.77,1.14,len(x)))
    scales=np.minimum(scales,gap*.267)
    woods.sprinkle('treeRain',pts[broad],scales[broad],PLANT,-.16,spread=.09,radius=.415,height=5.)
    palms=np.clip(height/12.,1.,1.93)
    woods.sprinkle('treePalm',pts[coco],palms[coco],PLANT,-.17,spread=.132,radius=.22,height=5.)

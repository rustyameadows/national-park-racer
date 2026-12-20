"""Baked geomorphology and exposure for long views from the two rims.

The atmosphere has to see well beyond the contact sheets. Blend measured
hillshade, position in the drainage network and two spectral indices with
the live, close material. Every channel is a weight. There is no baked
photograph, sky or colour grade on the ground.
"""
from measure import Region,X,Z,CACHE,ground
from alignment import roads,interpolate,stations
from scipy.ndimage import gaussian_filter as blur,maximum_filter,minimum_filter,distance_transform_edt
from scipy.spatial import cKDTree
import numpy as np
from PIL import Image

def sat(x):
    return np.minimum(1.,np.maximum(0.,x))
def directional(a,step):
    # The line of the key through the district, calculated at the two
    # overview scales. Include the crevice shade below vertical walls.
    z,x=np.gradient(a/step)
    facing=(.825-.88*x-.72*z)/(1.406*np.sqrt(1+x*x+z*z))
    v=np.zeros_like(a)
    for i in range(1,len(a[0])):
        p=int(round((i-1)*.72/.88))-int(round(i*.72/.88))
        v[:,~i]=np.maximum(0,np.roll(a[:,-i]+v[:,-i],p)-a[:,~i]-step*.825/.88)
        v[-1,~i]=0
    direct=sat(facing+.043)*(1-sat(v/(step*.87))*.91)
    local=(a-blur(a,1.16))/step
    broad=(a-blur(a,4.41))/step
    relief=np.tanh(local*1.63+broad*.227)
    bright=(.164+.56*direct+.275*relief)
    drain=sat(-.036-.932*local-.53*broad)
    slope=sat(1.9*np.hypot(x,z)-.105)
    return sat(bright),drain,slope

def soil(x,z,n,m,step,r):
    raw=r.survey(x,z,n,m,step)
    direct,drain,slope=directional(raw,step)
    frost=sat((raw-1796)/172)
    scrub=sat(.167+.37*frost-.275*slope+.465*drain)
    colour=sat(.51+.073*slope+.185*drain-.196*frost)
    if step==8:
        sig=np.load(CACHE/'signature.npy',mmap_mode='r')
        spectral=sig[(z-Z)//4:(z-Z)//4+2*m:2,(x-X)//4:(x-X)//4+2*n:2]
        red,green,blue,infrared=[s.astype('f4')for s in spectral.transpose(2,0,1)]
        valid=(red>21)&(infrared>16)
        field=sat(distance_transform_edt(valid)/29).astype('f4')
        # Separate dark brush on pale ground from the light iron dust in
        # the wash. Normalize the longer-scale trends between flight lines.
        dark=(blur(red,2.68)-red)
        nd=(infrared-red)/(infrared+red+1)
        growth=sat((nd+.033)*9.6+.0184*dark+.073)
        pigment=(red-green)/(red+green+1)
        oxide=sat(.43+6.16*(pigment-.098)+.008*(red-206))
        scrub+=field*(sat(.12+.914*growth+.326*drain-.33*slope)-scrub)
        colour+=field*(oxide-colour)
        direct=sat(direct-field*dark*.0068)
        # Preserve the winding highway and unsealed road below the mesa
        # past the range where individual gravel and paint are sampled.
        for k,(_,kind,p) in enumerate(roads()):
            s=np.arange(0,stations(p)[-1],1.)
            q=(interpolate(p,s)-[x,z])/step
            a,b=q.min(0).astype(int)-3
            u,v=q.max(0).astype(int)+4
            a=max(0,a);b=max(0,b);u=min(n,u);v=min(m,v)
            if a>=u or b>=v:continue
            t=cKDTree(q)
            d,_=t.query(np.stack(np.meshgrid(np.arange(a,u),np.arange(b,v)),axis=-1),distance_upper_bound=1.3)
            mark=sat(1.049-d)
            direct[b:v,a:u]+=mark*(-.36 if kind==6 else .266)
            colour[b:v,a:u]-=mark*.38
            scrub[b:v,a:u]*=1-mark
    return np.rint(np.stack([sat(direct),sat(scrub),sat(colour)],2)*255).astype('u1')

def main():
    reg=Region()
    fields=np.full((3072,4096,3),128,'u1')
    fields[:,:3072]=soil(-10240,-10240,3072,3072,8,reg)
    fields[:2048,3072:]=soil(-32768,-49152,1024,2048,64,reg)
    Image.fromarray(fields).save(CACHE/'landform.webp',quality=82,method=4)

if __name__=='__main__':main()

"""Rolling 1 m contact surfaces for the road and outcrops.

Heights are NAVD88 metres, signed row differences with the first sample
in every row absolute. Adjacent sheets contain the *same* samples across a
skirt to protect both the tyres and the relief transition as pages retire.
"""
from basin_pack import *
from measure import SX,SZ
from blocks import bytes_on_disk
import json

SIDE=512
SKIRT=44
PRECISION=14

def sheets():
    keys=set()
    def include(p,pad):
        for dx in (-pad,0,pad):
            for dz in (-pad,0,pad):
                for x,z in np.unique(np.floor((p+[dx,dz])/SIDE).astype(int),axis=0):
                    keys.add((int(x)*SIDE,int(z)*SIDE))
    for i,(_,_,p) in enumerate(roads()):
        include(p,168 if i in (0,2,4) else 85)
    # Muley Point lip, Cedar Mesa walls and the named valley formations.
    for x,z,w,h in [(-5180,4040,1850,1210),(-1024,-1024,2150,2140),
                     (4680,1860,1200,810),(4440,-1550,2240,1350),
                     (6890,-4970,1360,2050),(7580,-3600,2460,1190),
                     (10500,-1420,1720,2740)]:
        a,b=np.mgrid[x:x+w:128,z:z+h:128]
        include(np.array([a.ravel(),b.ravel()]).T,62)
    # Off-road play receives the same 1 m contacts as the road. Include
    # both sides of every edge and an extra contact radius around it.
    # A polygon may intersect a page without containing any of its corners.
    include(interpolate(LIMITS,np.arange(0,stations(LIMITS)[-1],32.)),185)
    for z in np.arange(LIMITS[:,1].min()-SIDE,LIMITS[:,1].max()+SIDE,192):
        xs=sorted(a[0]+(b[0]-a[0])*(z-a[1])/(b[1]-a[1])
                  for a,b in zip(LIMITS,LIMITS[1:])if (a[1]<=z)!=(b[1]<=z))
        for a,b in zip(xs[::2],xs[1::2]):
            for x in range(int(a),int(b)+1,192):
                keys.add((int(x//SIDE)*SIDE,int(z//SIDE)*SIDE))
    return sorted(keys,key=lambda p:(p[1],p[0]))

def build():
    size=SIDE+2*SKIRT+1
    grids=[]
    height=ground()
    for k,(left,top) in enumerate(sheets()):
        x=left-SKIRT;z=top-SKIRT
        a=height[z-Z:z-Z+size,x-X:x-X+size]
        assert a.shape==(size,size)
        sample=np.rint(a*PRECISION)
        assert sample.min()>0 and sample.max()<32767
        row=np.diff(sample,axis=1,prepend=np.zeros((len(sample),1),'f4'))
        block=store(row.astype('<i2').ravel())
        grids.append(dict(name='cut'+str(k),x=x,z=z,width=size,height=size,precision=PRECISION,step=1,skirt=SKIRT,files=block))
    print('Survey sheets',len(grids),'MB',round(bytes_on_disk({g['name']:g['files'] for g in grids})/1e6,1))
    (CACHE/'sheets.json').write_text(json.dumps(grids,separators=(',',':')))
    return grids

if __name__=='__main__':build()

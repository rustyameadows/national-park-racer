"""Find likely patches of perennial scrub and juniper along the road.

These are tone and position guides from NAIP, not species determinations.
Ignore dark road pixels and terrain shadow by requiring some near infrared
contrast as well. Never attribute an individual plant to the federal data.
"""
import struct
import numpy as np
from scipy.ndimage import gaussian_filter as blur, maximum_filter
from scipy.spatial import cKDTree
from measure import Tiff, SOURCES, CACHE, E, N, band, close
from alignment import roads

def blocks(f):
    # At full size only the driving corridor is in the pinned range set.
    # Never ask GDAL to decompress a missing block in a sparse COG.
    header=f.read(16)
    big=header[:4]==b'II+\0'
    def val(n):
        return struct.unpack('<'+{2:'H',4:'I',8:'Q'}[n],f.read(n))[0]
    width=8 if big else 4
    f.seek(int.from_bytes(header[width:width*2],'little'))
    tags={}
    for _ in range(val(8 if big else 2)):
        tag,kind,count=val(2),val(2),val(width)
        loc=f.tell()
        p=val(width)
        if tag in (256,257,322,323,324,325):
            k={3:2,4:4,16:8}[kind]
            f.seek(p if k*count>width else loc)
            data=[val(k)for j in range(count)]
            tags[tag]=data[0] if count==1 else data
            f.seek(loc+width)
    w,h=tags[322],tags[323]
    n=(tags[256]+w-1)//w
    for i,(a,k) in enumerate(zip(tags[324],tags[325])):
        x,z=(i%n)*w,(i//n)*h
        yield a,a+k,x,z,min(w,tags[256]-x),min(h,tags[257]-z)

def plots():
    line=cKDTree(np.vstack([p for _,_,p in roads()]))
    samples=[]
    for path,data in SOURCES.items():
        if 'parts' not in data:continue
        t=Tiff(path)
        with open(path,'rb')as f:
            for a,b,u,v,width,height in blocks(f):
                if not any(l<=a and b<=r for l,r,_ in data['parts']):continue
                images=[]
                for j in (1,2,4):
                    t.band=band(t.ds,j)
                    images.append(np.nan_to_num(t.read(u,v,width,height)))
                red,green,nir=images
                ir=(nir-red)/(nir+red+1.)
                contrast=blur(red,6.6)-red
                excess=green-red+.154*red
                probability=blur(.024*contrast+12.6*(ir+.024)+.012*excess,.78)
                crown=blur(np.clip((ir+.002)*12.7,0,1),1.64)
                ok=(probability>1.06)&(red>24)&(ir>-.026)&(probability==maximum_filter(probability,7))
                j,i=np.where(ok)
                x=t.gt[0]+(i+u+.5)*.6-E
                z=N-t.gt[3]+(j+v+.5)*.6
                distance,_=line.query(np.stack([x,z],axis=-1))
                quality=probability[j,i]
                keep=(distance>3.3)&(distance<50+np.minimum(100.,(quality-1.)*57.))
                samples.append(np.column_stack([x,z,quality,crown[j,i]])[keep])
        close(t.ds)
    pts=np.vstack(samples)
    # The same tree can appear in adjacent, overlapping quarter-quads.
    _,index=np.unique(np.round(pts[:,:2]*.67),axis=0,return_index=True)
    kept=pts[index]
    p=np.round(kept*[2.,2.,30.,220.]).astype('<i2')
    assert np.allclose(p[:,:2],kept[:,:2]*2,atol=.51)
    np.save(CACHE/'brush.npy',p)
    print('Candidate crowns',len(p),'distribution',np.percentile(kept[:,2:],[10,25,50,75,95,99],axis=0))
if __name__=='__main__':plots()

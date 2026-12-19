"""Independent round trip check of every published elevation sample."""
from pathlib import Path
import gzip, json, hashlib
import numpy as np
from basin import parks,pages
def restore(p,shape):
    b=bytearray()
    for url,off,n,w,count,sha in p['chunks']:
        blob=Path('renderer',url).read_bytes()
        assert len(blob)==count and hashlib.sha256(blob).hexdigest()==sha
        a=np.frombuffer(gzip.decompress(blob),'u1').reshape(w,n).T
        assert off==len(b) and w in (3,4)
        b.extend(a.tobytes())
    assert len(b)==p['size']
    a=np.frombuffer(b,'u1').reshape(*shape,-1)
    q=a[:,:,0].astype('u2')+256*a[:,:,1].astype('u2')
    return np.cumsum(q,1,dtype='u2').astype('d')/12.-128,a[:,:,2],a[:,:,3] if a.shape[2]==4 else None
def verify(k):
    m=json.loads(Path('renderer',k+'-region.json').read_bytes())
    orig=np.load(f'field/{k}/high.npy',mmap_mode='r')
    cover=np.load(f'field/{k}/classes.npy',mmap_mode='r')
    # Check each dry correction against the unmodified optical class
    # and both elevation windows. NHD polygons may restore water or ice.
    def check_classes(c,bounds):
        j,i=np.where((c!=cover[bounds])&(c!=70)&(c!=80))
        if not len(i):return
        assert np.all(c[j,i]==60)
        z,x=bounds
        j=j*(z.step or 1)+z.start
        i=i*(x.step or 1)+x.start
        assert np.all((cover[j,i]==80)&(orig[j,i]>4.5))
        for r,threshold in [(1,6.4),(4,31.)]:
            dx=orig[j,i+r]-orig[j,i-r]
            dz=orig[j+r,i]-orig[j-r,i]
            assert np.all(np.hypot(dx,dz)>threshold)
    small=orig[::16,::16]
    stands=np.load(f'bake/stands-{k}.npy',mmap_mode='r')
    h,c,_=restore(m['files']['ridges'],small.shape)
    error=np.max(np.abs(h-small))
    need=pages(k)
    assert need.sum()==len(m['cells'])
    count=0
    for key,p in m['cells'].items():
        j,i=divmod(int(key),need.shape[1])
        assert need[j,i]
        bounds=np.s_[j*256:j*256+257,i*256:i*256+257]
        h,c,field=restore(p,(257,257))
        assert np.array_equal(field[::2,::2],stands[j*128:j*128+129,i*128:i*128+129])
        error=max(error,np.max(np.abs(h-orig[bounds])))
        assert error<.042,(key,error)
        check_classes(c,bounds)
        count+=h.size
    for key,p in m['horizon'].items():
        j,i=divmod(int(key),need.shape[1]//4)
        bounds=np.s_[j*1024:j*1024+1025:4,i*1024:i*1024+1025:4]
        h,c,field=restore(p,(257,257))
        assert np.array_equal(field,stands[j*512:j*512+513:2,i*512:i*512+513:2])
        error=max(error,np.max(np.abs(h-orig[bounds])))
        assert error<.042,(key,error)
        check_classes(c,bounds)
    print(k,len(m['horizon']),'horizon pages checked')
    print(k,len(m['cells']),'pages',count,'samples with overlap, max vertical quantization error',round(error,5),'m',flush=True)
if __name__=='__main__':
    for k in parks:verify(k)

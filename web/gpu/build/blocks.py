"""Content addressed GPU buffers. Keep every delivery chunk below four MiB."""
import gzip
import hashlib
import json
import math
import os
import threading
import zlib
from pathlib import Path
import numpy as np

ROOT=Path('renderer')
DATA=ROOT/'pages'
DATA.mkdir(parents=True,exist_ok=True)
MAX=4*1024*1024

def predict_planes(planes):
    """Choose lossless byte steps independently for each channel. A small
    sample at each end and the middle avoids recompressing full buffers.
    The mask fits a JS uint32. Every page begins with its own absolute row.
    """
    width,n=planes.shape
    if width>32 or n<256:
        return planes,0
    encoded=planes.copy()
    mask=0
    for i,row in enumerate(planes):
        if row.min()==row.max():continue
        step=np.empty_like(row)
        step[0]=row[0]
        np.subtract(row[1:],row[:-1],out=step[1:])
        def estimate(channel):
            sample=channel if n<=24576 else np.concatenate((channel[:8192],channel[n//2-4096:n//2+4096],channel[-8192:]))
            return len(zlib.compress(sample,1))
        if estimate(step)+10<estimate(row)*.988:
            mask|=1<<i
            encoded[i]=step
    return encoded,mask


def store(a,*,shuffle=True,predict=False):
    """Byte-plane ordering separates floats' exponents and integer channels.
    Field values and indices are bit exact, including UTM-derived positions."""
    a=np.ascontiguousarray(a)
    raw=a.view('u1').reshape(len(a),-1) if shuffle else a.view('u1').reshape(-1,1)
    chunks=[]
    masks=[]
    places=max(1,3460000//raw.shape[1])
    for lo in range(0,len(raw),places):
        b=raw[lo:lo+places]
        block=b.T
        if predict:
            block,mask=predict_planes(np.ascontiguousarray(block))
            masks.append(mask)
        packed=gzip.compress(block.tobytes(),compresslevel=4,mtime=0)
        if len(packed)>MAX:raise ValueError(len(packed))
        sha=hashlib.sha256(packed).hexdigest()
        name=sha[:24]+'.bin'
        if not (DATA/name).is_file():
            temp=DATA/(name+'.'+str(os.getpid())+'.'+str(threading.get_ident())+'.part')
            temp.write_bytes(packed)
            temp.replace(DATA/name)
        chunks.append(['pages/'+name,lo*raw.shape[1],len(b),raw.shape[1],len(packed),sha])
    meta={'size':int(a.nbytes),'chunks':chunks}
    if any(masks):meta['steps']=masks
    return meta

def save(name,obj):
    file=ROOT/(name+'.json')
    file.with_suffix('.temp').write_text(json.dumps(obj,separators=(',',':'),allow_nan=False))
    file.with_suffix('.temp').replace(file)

def vertex(obj,kind,actor=0):
    v,n,c,uv,tri=obj
    count=len(v)
    a=np.zeros((count,32),'u1')
    a[:,:12].view('f')[:]=v
    if n is not None:a[:,12:15].view('i1')[:]=np.rint(np.clip(n,-1,1)*127)
    else:a[:,13]=127
    if c is not None:a[:,16:20]=np.rint(np.clip(c,0,1)*255)
    else:a[:,16:20]=255
    if uv is not None:a[:,20:28].view('f')[:]=uv
    a[:,28:].view('<u2')[:]=[kind,actor]
    return a,tri.astype('<u4').ravel()

def bytes_on_disk(files):
    return sum(c[4] for f in files.values() for c in f['chunks'])

def pin():
    with open('bake/pin.bin','rb') as f:
        pin=[]
        for k in [3,3,4,2,1]:
            n=int.from_bytes(f.read(4),'little')
            if n:v=np.frombuffer(f.read(k*n*4),'<f4').reshape(n,k)
            else:v=np.arange(len(pin[0]),dtype='<u4')
            pin.append(v)
        return vertex(pin,12)

def common():
    import shutil
    files={}
    for k,path in [('nap','native/materials/nap.dat'),('loom','native/materials/loom.dat'),
                   ('stone','bake/stone.dat'),('spray','bake/grove.dat'),('cedar','bake/cedar.dat')]:
        data=Path(path).read_bytes()
        if k in ('nap','loom'):data=zlib.decompress(data)
        assert len(data)==4194304
        files[k]=store(np.frombuffer(data,'u1').reshape(-1,4),predict=True)
    for file in ['native/sunrise.png','bake/icons.png']:shutil.copyfile(file,ROOT/Path(file).name)
    save('textures',files)
    print('Materials',bytes_on_disk(files),flush=True)
if __name__=='__main__':common()

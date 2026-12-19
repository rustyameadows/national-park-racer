"""Stream the hand-built Skull Rock site inside the full Joshua Tree world.

Medium and close boulder studies are independent. Every cluster has a far
mesh in the base bundle. Movement never depends on the visibility of a LOD.
"""
from collections import defaultdict
import sys,json,gzip
from pathlib import Path
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent.parent/'build'))
from blocks import store,save

def load(folder,entry):
    a=np.empty(entry['size'],'u1')
    for path,pos,n,w in entry['chunks']:
        block=np.frombuffer(gzip.decompress((folder/path).read_bytes()),'u1').reshape(w,n).T
        a[pos:pos+n*w]=block.ravel()
    return a

def table(payload):
    return store(np.frombuffer(json.dumps(payload,separators=(',',':'),allow_nan=False).encode(),'u1'))

class Batch:
    def __init__(self):
        self.v=[];self.i=[];self.count=0;self.index=0;self.rows=[];self.loaded={}
    def append(self,fmt,vertex,index,entry,ref=-1):
        k,size,start,base,*rest=entry
        address=(entry[15],base,start)
        if address not in self.loaded:
            tri=index[start:start+size]
            nq=int(tri.max())+1
            self.v.append(vertex[base:base+nq])
            self.i.append(tri)
            self.loaded[address]=(self.index,self.count)
            self.count+=nq;self.index+=len(tri)
        self.rows.append([k,size,*self.loaded[address],*entry[4:14],ref])
    def finish(self):
        vb=np.vstack(self.v)
        index=np.concatenate(self.i)
        assert self.count==len(vb) and self.index==len(index)
        use16=index.max()<65536
        if use16:
            index=index.astype('<u2')
            if len(index)&1:index=np.append(index,np.uint16(0))
        return {'bits':16 if use16 else 32,'files':{'vb':store(vb,predict=True),'ib':store(index,predict=True)}}

def bake(root=Path('formation')):
    model=root/'web'
    old=json.loads((model/'world.json').read_bytes())
    files=old['files']
    core=Batch();detail=defaultdict(Batch)
    keys={}
    cluster=-1
    for number,tag in enumerate(old['groups']):
        rows=[entry for entry in old['draws'] if entry[15]==number and 0<entry[0]<16]
        if not rows:continue
        vertices=load(model,files[tag+'v']).reshape(-1,28)
        entry=files[tag+'i']
        indices=load(model,entry).view('<u'+str(entry['bits']//8))
        for row in rows:
            k=row[0];batch=core;ref=-1
            if k==2:
                x,y,z,r,s,t=row[6:12]
                # The artist emits three consecutive levels per formation.
                # A stream block can split a triple across two buffers.
                if row[12]==0:cluster+=1
                ref=keys.setdefault(cluster,len(keys))
                if row[13]:
                    level=0 if row[12]==0 else 1
                    span=[137,207][level]
                    batch=detail[(level,int(x//span),int(z//span))]
            batch.append(28,vertices,indices,row,ref)
    assert len(set(t[14] for t in core.rows if t[0]==2))==len(keys)
    # Every detail layer must have a one-for-one fallback in the lower tier.
    for level in (0,1):
        assert references(detail,level)==list(range(len(keys)))
    base=core.finish()
    areas=[];rows=[]
    for i,((level,x,z),batch) in enumerate(sorted(detail.items())):
        data=batch.finish();item=np.array([a[6:12]for a in batch.rows])
        lo=np.min(item[:,:3]-item[:,3:],0);hi=np.max(item[:,:3]+item[:,3:],0)
        areas.append({'id':i,'layer':level,'low':lo.round(2).tolist(),'high':hi.round(2).tolist(),**data})
        rows.append(batch.rows)
    matter=base['files']
    for name,w in [('light',4),('objects',64)]:
        matter[name]=store(load(model,files[name]).reshape(-1,w),predict=name=='light')
    for name in ['bed','cap','lookup','type','tour','pace','look','slow']:
        a=np.fromfile(root/'game'/'terrain'/(name+'.dat'),'u1')
        if name=='bed':
            data=a.view('<u2').reshape(2433,2689)
            data[:,1:]=np.diff(data,axis=1)
        channels=1 if name=='type' else 2 if name in ('bed','lookup','cap') else 4
        matter[name]=store(a.reshape(-1,channels),predict=name in ('bed','cap'))
    course=json.loads((model/'course.json').read_bytes())
    matter['draws']=table([core.rows,rows,course])
    for name in ['sky','leaves','signs']:
        matter[name]=store(np.fromfile(model/(name+'.png'),'u1'))
    entry={'version':2,'name':'Skull Rock','origin':[10320.,46.,1800.],'bounds':[-1056,-320,1344,1216],
           'map':old['map'],'sun':old['sun'],'irr':old['irr'],'scale':1.62,'pages':areas,'sets':len(keys),**base}
    size=lambda info:sum(row[4] for d in info['files'].values()for row in d['chunks'])
    print('Skull Rock',len(core.rows),'base draws',len(areas),'detail sectors',len(keys),'fitted clusters',flush=True)
    print('transfer',round(size(base)/1e6,1),'MB base and',round(sum(map(size,areas))/1e6,1),'MB distributed detail')
    save('JOTR-skull',entry)

def references(detail,level):
    return sorted(row[14]for k,b in detail.items() if k[0]==level for row in b.rows)

if __name__=='__main__':bake(Path(sys.argv[1]) if len(sys.argv)>1 else Path('formation'))

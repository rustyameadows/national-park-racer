"""The twelve animated hero rigs, named attachments, corneas, tires and coats.
One local-space pack per driver, shared by all parks and by Driver Studio.
Slots on the grid are independent of the stable driver IDs.
"""
from pathlib import Path
import json
import numpy as np
from scene_data import Scene
from blocks import save, store, vertex, bytes_on_disk

NAMES=['Maple','June','Gus','Pip','Vega','Dash','Fern','Riff','Mica','Kip','Scout','Rio']
# Density and fibre length by species. The tortoise uses the scale shader.
GROOM=[(36900,1.),(30100,.83),(34700,1.67),(35100,.9),(27400,.87),
       (25900,.75),(32500,1.18),(34200,1.04),(0,0),(38100,1.48),(36800,1.15),(24800,.82)]

def groom(driver,actor,local,label,shape,obj):
    density,length=GROOM[driver]
    if not density or shape or label in ('Grip','Smile','Lids'):return
    # Choose roots by *area* on the continuous surface. Remove the modeled
    # stray hairs themselves, otherwise they would sprout a second coat.
    v,n,c,_,idx=obj
    rng=np.random.default_rng(3037+driver*131+local)
    use=np.bincount(idx.ravel())
    ids=idx[use[idx].min(axis=1)>3]
    tri=v[ids]
    area=.5*np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
    head=local==0
    samples=int(area.sum()*density*(1 if head else .63 if local<16 else .28))
    if samples<4:return
    key=rng.choice(len(ids),samples,replace=True,p=area/area.sum())
    tri=ids[key];q=rng.random((samples,2))
    q[q.sum(1)>1]=1-q[q.sum(1)>1]
    w=np.c_[q,1.-q.sum(1)][:,:,None]
    pull=lambda a:np.sum(a[tri]*w,1)
    p=pull(v);normal=pull(n);color=pull(c)
    normal/=np.maximum(.001,np.linalg.norm(normal,axis=1,keepdims=True))
    power=np.full(samples,length)
    if head:
        # Keep the muzzle, beak, and eyelids readable under all expressions.
        front=np.clip((-p[:,2]-.209)*7.3,0,1)
        near=np.clip((.361-abs(p[:,0]))*11.,0,1)
        power*=1.-.971*front*near
        if driver in (1,6,7,10):
            power*=1.+np.clip((abs(p[:,0])-.27)*5,0,1)*.56
        if driver in (2,9):
            power*=1.+.15*np.cos(61*p[:,2]+23*p[:,0])*np.sin(108*p[:,1])
    else:power*=.72
    power*=rng.uniform(.53,1.26,samples)
    mask=(power>.10)&(color[:,3]>.17)&(np.abs(p).max(axis=1)<1.999)
    data=np.zeros((np.sum(mask),16),'u1')
    data[:,:6].view('<i2')[:]=np.rint(p[mask]*16384).astype('i2')
    data[:,6:8].view('<i2')[:,0]=actor
    data[:,8:11].view('i1')[:]=np.rint(127*normal[mask]).astype('i1')
    data[:,11]=np.clip(67.*power[mask],0,127).astype('u1')
    data[:,12:16]=np.rint(255*np.clip(color[mask],0,1)).astype('u1')
    return data

def main():
    s=Scene('cast')
    parts=s.data['actors']
    shape={};nkeys=0
    for actor,n,lookup in s.data['keys']:
        shape[actor]=(nkeys,n,lookup)
        nkeys+=n
    manifest={'actors':len(parts),'weights':nkeys,'drivers':[]}
    outfits=[[] for _ in range(12)]
    with Path('bake/cast/ao.dat').open('rb') as ao:
        for uid,r,t,ink,obj in s.iter():
            a,group,nv=map(int,np.frombuffer(ao.read(12),'<u4'))
            assert (a,group,nv)==(r['actor'],uid[1],len(obj[0]))
            color=obj[2].copy()
            color[:,3]=np.frombuffer(ao.read(nv),dtype='u1')/255.
            obj=(*obj[:2],color,*obj[3:])
            outfits[r['car']].append((a,uid[2],r['label'],group,obj))
        assert not ao.read()
    for driver,items in enumerate(outfits):
        actors=[i for i,part in enumerate(parts) if part[0]==driver]
        # The same head, hat, eyes and facial morphs supply the driver picker.
        head=[i for i in actors if '/Cap/' in parts[i][1]]
        assert head and actors[:len(head)]==head
        tires=[i for i in actors if 'Tire' in parts[i][1]]
        assert actors==list(range(actors[0],actors[-1]+1)) and len(tires)==4
        # Size the contact patch on the rolling surface. The hubs, caps and
        # sidewalls sometimes extend far beyond the running band. All four
        # hubs are in their own coordinate frames before suspension travel.
        contact=[]
        for actor in tires:
            p=np.concatenate([obj[0] for a,_,_,_,obj in items if actor==a])
            radius=np.linalg.norm(p[:,1:3],axis=1)
            outside=float(np.max(radius))
            band=float(np.max(np.abs(p[radius>outside*.967,0])))
            assert .31<outside<.35 and .075<band<.191
            contact.append([round(outside,6),round(band,6)])
        shapes=[(a-actors[0],*shape[a][:2])for a in actors if a in shape]
        name=NAMES[driver]
        keys=0
        buffers=[];indices=[];glass=[];coats=[];morph=[];start=0
        for actor,k,label,group,obj in items:
            if k==21:
                coat=groom(driver,actor,actor-actors[0],label,actor in shape,obj)
                if coat is not None and len(coat):coats.append(coat)
            if actor in shape:
                slot,num,entries=shape[actor]
                vs,n=obj[:2];nv=len(vs)
                delta=np.zeros((nv,num,8),'f')
                for j,(vertex_data,normals) in enumerate(entries[group]):
                    delta[:,j,:3]=s.read(vertex_data)-vs
                    delta[:,j,4:7]=s.read(normals)-n
                assert len(entries[group])==num and 0<num<16
                offsets=np.zeros((nv,2),'f')
                offsets[:,0]=np.arange(nv)*num+keys;offsets[:,1]=16*slot+num
                obj=(*obj[:3],offsets,obj[4])
                morph.append(delta.reshape(-1,8));keys+=nv*num
            v,tri=vertex(obj,k,actor)
            buffers.append(v)
            (glass if k in (22,28) else indices).append(tri+start)
            start+=len(v)
        opaque=sum(map(len,indices))
        trans=sum(map(len,glass))
        files={'vb':store(np.concatenate(buffers)),'ib':store(np.concatenate(indices+glass)),
               'morph':store(np.concatenate(morph))}
        count=0
        if coats:
            guides=np.concatenate(coats)
            np.random.default_rng(driver+7373).shuffle(guides)
            count=len(guides)
            files['coats']=store(guides)
        manifest['drivers'].append(dict(name=name,start=actors[0],parts=len(actors),tires=tires,contact=contact,head=len(head),
                                             shapes=shapes,opaque=opaque,glass=trans,guides=count,files=files))
        print(name,len(actors),start,(opaque+trans)//3,count,bytes_on_disk(files),flush=True)
    save('cast',manifest)

if __name__=='__main__':main()

"""The twelve animated hero rigs, named attachments, corneas, tires and coats.
One local-space pack per driver, shared by all parks and by Driver Studio.
Slots on the grid are independent of the stable driver IDs.
"""
from pathlib import Path
import numpy as np
from scene_data import Scene
from groom import Groom
from blocks import save, store, vertex, bytes_on_disk

NAMES=['Maple','June','Gus','Pip','Vega','Dash','Fern','Riff','Mica','Kip','Scout','Rio']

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
        buffers=[];indices=[];glass=[];morph=[];start=0
        coat=Groom(driver,actors[0])
        solid_indices=0
        tails=0
        for actor,k,label,group,obj in items:
            if k==21:
                coat.add(actor,label,actor in shape,obj,solid_indices)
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
            # Slots 33..63 belong to regional terrain and props. Continue
            # the cast's finishes in a separate range after skin (32).
            if k>=33:
                k+=31
            v,tri=vertex(obj,k,actor)
            if k==20:
                # The two ribbon pieces have the same rest mesh and their
                # own phase and length. Leave the morph header in UV.y zero.
                assert driver==4 and actor not in shape and tails<2
                v[:,20:24].view("f")[:]=tails
                tails+=1
            buffers.append(v)
            if k in (22,28):
                glass.append(tri+start)
            else:
                indices.append(tri+start)
                solid_indices+=len(tri)
            start+=len(v)
        assert tails==(2 if driver==4 else 0)
        opaque=sum(map(len,indices))
        trans=sum(map(len,glass))
        files={'vb':store(np.concatenate(buffers),predict=True),'ib':store(np.concatenate(indices+glass),predict=True),
               'morph':store(np.concatenate(morph))}
        count=coat.count
        if count:
            files["roots"]=store(coat.table(),predict=True)
        nap=coat.mobile()
        moving=0 if nap is None else len(nap)
        if moving:files["nap"]=store(nap)
        manifest['drivers'].append(dict(name=name,moving=moving,start=actors[0],parts=len(actors),tires=tires,contact=contact,head=len(head),
                                             shapes=shapes,opaque=opaque,glass=trans,guides=count,files=files))
        print(name,len(actors),start,(opaque+trans)//3,count,bytes_on_disk(files),flush=True)
    save('cast',manifest)

if __name__=='__main__':main()

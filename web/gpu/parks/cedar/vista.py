"""One continuous, camera-independent silhouette for the Cedar Mesa basin.

A regular distance ring rounds off a rim at exactly the places where a
viewer can look across the valley. Spend the long-view vertex budget on
the measured edge of the mesa, the deeply cut San Juan meanders, tall
crests and the shadows below them. Keep the existing dynamic rings for
wheel contact, nearby shapes and for the extreme horizon.
"""
import json
import numpy as np
from scipy.spatial import Delaunay
from scipy.ndimage import gaussian_filter,maximum_filter
from measure import X,Z,Region,CACHE
from outcrops import DATUM,SCALE,FACES,PARTS,ramp,vertex_normals,SUN
from shelves import draw_cells,MOKI,MULEY
from blocks import bytes_on_disk,store

LEFT=-36864
NORTH=-20480
SPAN=65536

def important(alt,x0,z0,step,seats,priority):
    # Prefer abrupt changes of slope to ruggedness alone. Include both
    # the flanks and the crown. Stagger sparse interior samples to remove
    # the cross hatching that regular terrain decimation can introduce.
    z,x=np.indices(alt.shape,dtype='i4')
    dz,dx=np.gradient(alt)
    d=np.hypot(dx,dz)
    edges=abs(alt-gaussian_filter(alt,.84))
    shoulder=abs(alt-gaussian_filter(alt,2.74))
    ridge=abs(alt-gaussian_filter(alt,6.81))
    fold=(.223*d+2.46*edges+.597*shoulder+.284*ridge)
    freq=(fold+.163*step)*priority
    result=[]
    for size,count in seats:
        # One high point of error from each neighbourhood at this scale.
        # An independent selection keeps a lone pin in otherwise flat sand.
        weight=(fold+size*.1*step)*priority if size>1 else freq
        if size>1:
            width=(alt.shape[1]-1)//size*size
            height=(alt.shape[0]-1)//size*size
            cells=weight[:height,:width].reshape(height//size,size,width//size,size).transpose(0,2,1,3)
            peak=cells.reshape(-1,size*size).argmax(1)
            tile=np.arange(len(peak))
            i=tile%(width//size)*size+peak%size
            j=tile//(width//size)*size+peak//size
            score=weight[j,i]
        else:
            j=z.ravel();i=x.ravel();score=weight.ravel()
        selected=np.argpartition(score,max(0,len(score)-count))[-count:]
        a=i[selected];b=j[selected]
        result.append(np.stack([a*step+x0,alt[b,a],b*step+z0],axis=1))
        freq[b,a]=0
    return np.vstack(result).astype('f4')

def surface():
    reg=Region()
    L=SPAN//32+1
    a=reg.survey(LEFT,NORTH,L,L,32)
    xx=LEFT+32*np.arange(L)[None,:]
    zz=NORTH+32*np.arange(L)[:,None]
    inner=(xx>X+154)&(xx<14112)&(zz>Z+195)&(zz<14112)
    distance=np.hypot(np.maximum(0,abs(xx-4340)-8880),np.maximum(0,abs(zz-694)-7224))
    priority=np.where(inner,.022,.299+.701*np.exp(-distance/18600)).astype('f4')
    # Monument Valley and the Comb Ridge skyline remain visible in the
    # long southern view from Muley Point.
    priority[(xx<-8912)&(zz>13840)]*=1.4
    far=important(a,LEFT,NORTH,32,[(12,33000),(5,34000),(2,22000),(1,14800)],priority)
    z,x=np.mgrid[0:L:8,0:L:8]
    edge=np.stack([x*32+LEFT,a[z,x],z*32+NORTH],axis=-1).reshape(-1,3)
    # Blend internal and external source resolution outside all roads.
    b=reg.survey(X,Z,3329,3073,8)
    u=X+8*np.arange(b.shape[1])[None,:]
    w=Z+8*np.arange(b.shape[0])[:,None]
    d=np.hypot(np.maximum(0,abs(u-4012)-8340),np.maximum(0,abs(w-637)-6569))
    priority=(.38+.62*np.exp(-d/4930)).astype('f4')
    # A pass along the face at the top of the switchbacks and the river
    # under Muley Point. The small features here cast long shadows.
    priority[((u>-8940)&(u<2810)&(w> -3800)&(w<9300))]*=1.18
    close=important(b,X,Z,8,[(10,96000),(5,75000),(3,66500),(1,55600)],priority)
    # The alternating inside and outside terraces of the river canyon
    # would round off in the sparse distance mesh. Trace those crests,
    # the buttes across the valley and the broken eastern front of the
    # mesa at 4 m. Only add vertices at the changes of slope.
    lips=[]
    for ox,oz,n,m in [(-9824,5272,2209,1793),(-1440,-4104,1649,1569),
                      (1192,5560,1489,1409)]:
        profile=reg.survey(ox,oz,n,m,4)
        direction=np.hypot(*np.gradient(profile))
        weights=.31+np.minimum(1.,.19*direction)
        lips.append(important(profile,ox,oz,4,[(16,5100),(5,13900),(2,16600)],weights))
    rows=np.concatenate([edge,close,*lips,far]).astype('f4')
    _,idx=np.unique(rows[:,0].astype('i8')+rows[:,2].astype('i8')*131072,return_index=True)
    v=rows[idx]
    f=Delaunay(v[:,[0,2]]).simplices.copy()
    return v,f

def bake():
    v,f=surface()
    n=vertex_normals(v,f)
    wall=ramp(.025,.29,1-n[:,1])
    x,y,z=v.T
    rng=np.random.default_rng(2317)
    broken=np.sin(x/64+z/117+y/8)+np.sin(x/173-z/421+y/19)*.31
    # Keep the surveyed rim while breaking up very even ramps at the
    # scale of an individual bed. No extra relief on the distant flats.
    offset=(broken+rng.uniform(-.73,.73,len(x)))*wall*1.63
    x+=n[:,0]*offset;z+=n[:,2]*offset
    for face in [*FACES,MOKI,MULEY]:
        a=face.rx-abs(x-face.x)
        b=face.rz-abs(z-face.z)
        k=np.minimum(a,b)
        if face in (MOKI,MULEY):
            y-=np.minimum(122,np.maximum(0,y-face.foot)) * ramp(26,89,k)
        else:
            rise=y-face.foot
            y-=np.clip(rise-9,0,105)*ramp(-3,face.skirt+12,k)*ramp(9,23,rise)
    v[:,1]=np.rint(v[:,1]*8)/8
    a=np.zeros((len(v),32),'u1')
    a[:,:12].view('<f4')[:]=(v-[0,DATUM,0])*SCALE
    a[:,12:15].view('i1')[:]=np.rint(n*127).astype('i1')
    a[:,15]=np.rint(wall*127).astype('u1')
    a[:,19]=64
    a[:,28]=33  # terrain vertex, never a driver-space transform
    idx,draws=draw_cells(a,f.astype('<u4').ravel(),2592)
    files=dict(vb=store(a,predict=True),ib=store(idx,predict=True))
    mesh=dict(**files,count=len(idx),draws=[[round(v,2)for v in row]for row in draws])
    data=dict(name='skyline',box=[LEFT+SPAN//2,NORTH+SPAN//2,SPAN//2,SPAN//2,round(float(y.min()))-461,0],
              top=round(float(y.max())),far=mesh,backdrop=True)
    (PARTS/'skyline.json').write_text(json.dumps(data,separators=(',',':')))
    print('Vista',len(f),'triangles',len(draws),'groups',round(bytes_on_disk(files)/1e6,2),'MB')
if __name__=='__main__':bake()

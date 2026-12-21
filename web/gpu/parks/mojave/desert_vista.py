"""Long sight lines, especially the dark rim in the Bristol basin, the
Kelso crests against the Devils Playground, and the Panamint skyline.

The distant surface is fixed to survey samples. Spend vertices on the
perceptually important changes of slope above the smooth aprons. Under
the player, transition to the roads and the metre grid instead. Keep
the real shape of the horizon even behind a light blue dust layer.
"""
import json,sys
from scipy.spatial import Delaunay
import numpy as np
from desert_survey import Desert,REGIONS,SCALE
from ridgeline import important,vertex_normals,draw_cells
from blocks import store,bytes_on_disk
SPAN=81920
HALF=SPAN//2
# Local metres. The slender buried rims on either side of a trough
# are as important as the maxima. Several overlap on purpose.
CREASES={
 'AMBO':[(-736,-960,1600,1344,1,1.3),(-1920,-2336,3712,2688,2,.8),(-4960,736,3264,3136,4,.39)],
 'KELS':[(-1192,-555,2432,2560,1,1.05),(-4024,-2584,6560,4320,2,.76),(-8152,-5672,3808,4224,4,.41),
         (1952,-6264,4336,6784,4,.38)],
 'ARTD':[(512,-1376,2464,2208,1,.93),(-1728,-3236,2376,2504,1,.94),
         (392,820,3552,3168,2,.63),(-3128,-4872,3536,1872,2,.59)]
}
def surface(s):
    u=np.arange(-HALF,HALF+1,32)
    a=s.grid(u,u,32)
    r=np.maximum(abs(u[:,None]),abs(u[None]))
    weight=(np.where(r<12900,.062,.247+.747*np.exp(-r/38422))).astype('f4')
    if s.code=='ARTD':weight[:,u<-15000]*=1.48 # west across the salt flat
    far=important(a,-HALF,-HALF,32,[(16,25600),(6,36200),(3,25100),(1,17700)],weight)
    # Always include the boundary corners and 256 m support lattice.
    iz,ix=np.mgrid[0:len(u):8,0:len(u):8]
    edge=np.stack([u[ix],a[iz,ix],u[iz]],axis=-1).reshape(-1,3)
    del a,r,weight
    near=[]
    for x in (-14336,0):
        for z in (-14336,0):
            u=np.arange(0,14337,8)+x;v=np.arange(0,14337,8)+z
            a=s.grid(u,v,8)
            d=np.hypot(np.maximum(0,abs(u[None,:])-5520),np.maximum(0,abs(v[:,None])-5040))
            weight=(.31+.69*np.exp(-d/5180)).astype('f4')
            near.append(important(a,x,z,8,[(12,21500),(5,17800),(2,16200),(1,9700)],weight))
    for x,z,w,h,step,p in CREASES[s.code]:
        a=s.grid(np.arange(x,x+w+1,step),np.arange(z,z+h+1,step),step)
        steep=np.hypot(*np.gradient(a))/step
        weights=.39+np.minimum(1.,steep*3.62)
        if s.code=='KELS':
            # The same pale sand rises into the brightest, sharpest lip.
            weights*=.42+np.clip((a-834)/57,0,1)
        seats=[(n,int(count*p))for n,count in [(16,6600),(6,15100),(3,19800),(1,12500)]]
        near.append(important(a,x,z,step,seats,weights))
    rows=np.concatenate([edge,far,*near]).astype('f4')
    # Sort the packed key for spatial locality of the vertex buffer.
    _,idx=np.unique(rows[:,0].astype('i8')+rows[:,2].astype('i8')*131072,return_index=True)
    v=rows[idx]
    f=Delaunay(v[:,[0,2]]).simplices.copy()
    return v,f

def bake(s):
    v,f=surface(s)
    n=vertex_normals(v,f)
    y=v[:,1]
    assert np.all(np.isfinite(v)) and n[:,1].min()>0
    # 1/32 m on silhouettes is well below a pixel at the nearest handoff.
    v[:,1]=np.rint(y*32)/32
    a=np.zeros((len(v),32),'u1')
    a[:,:12].view('<f4')[:]=(v-[0,s.h,0])*SCALE
    a[:,12:15].view('i1')[:]=np.rint(n*127).astype('i1')
    a[:,15]=np.rint(np.clip((1-n[:,1])*5.,0,1)*127).astype('u1')
    a[:,19]=64
    a[:,28]=33
    idx,draws=draw_cells(a,f.astype('<u4').ravel(),2880,SCALE)
    files=dict(vb=store(a,predict=True),ib=store(idx,predict=True))
    mesh=dict(**files,count=len(idx),draws=[[round(v,2)for v in row]for row in draws])
    data=dict(name='skyline',box=[0,0,HALF,HALF,round(float(y.min()))-523,0],
              top=round(float(y.max())),far=mesh,backdrop=True)
    (s.folder/'skyline.json').write_text(json.dumps(data,separators=(',',':')))
    print(s.code,len(f),'skyline triangles',len(draws),'groups',round(bytes_on_disk(files)/1e6,2),'MB',flush=True)
if __name__=='__main__':
    for k in sys.argv[1:] or REGIONS:bake(Desert(k))

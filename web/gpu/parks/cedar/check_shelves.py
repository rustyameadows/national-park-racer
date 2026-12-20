"""Compare the triangle a kart touches with its rendered road deck."""
import sys,json
from pathlib import Path
import numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parents[2]))
from assetio import read_block
from shelves import imprint,MOKI,MULEY,routes,stations,interpolate
from scipy.spatial import cKDTree
def decode(item):
    a=np.frombuffer(read_block(item['vb'],Path('renderer')),'u1').reshape(-1,32)
    v=a[:,:12].copy().view('<f4').astype('f8')/1.62
    v[:,1]+=1500
    f=np.frombuffer(read_block(item['ib'],Path('renderer')),'<u4').reshape(-1,3)
    return v,f
def probe(v,f,p):
    # For each triangle try all xz test points inside its bounding sphere.
    proj=v[:,[0,2]]
    t=cKDTree(p)
    result=np.full(len(p),-np.inf)
    hits=np.zeros(len(p),'i4')
    for i in range(0,len(f),16000):
        tri=f[i:i+16000]
        a=proj[tri]
        center=a.mean(1)
        radius=np.linalg.norm(a-center[:,None,:],axis=2).max(1)+1e-6
        dj,_=t.query(center)
        ok=dj<=radius
        if not ok.any():continue
        subset=tri[ok]
        inds=t.query_ball_point(center[ok],radius[ok])
        ii=np.concatenate(inds)
        if not ii.size:continue
        jj=np.repeat(np.arange(len(inds)),[len(k) for k in inds])
        a,b,c=v[subset[jj].T]
        d=p[ii]-a[:,[0,2]]
        ba=b-a;ca=c-a
        det=ba[:,0]*ca[:,2]-ba[:,2]*ca[:,0]
        det[np.abs(det)<1.e-13]=np.nan
        s=(d[:,0]*ca[:,2]-d[:,1]*ca[:,0])/det
        t0=(d[:,1]*ba[:,0]-d[:,0]*ba[:,2])/det
        h=a[:,1]+s*ba[:,1]+t0*ca[:,1]
        ok=(s>=-1.e-7)&(t0>=-1.e-7)&(s+t0<=1+1.e-7)
        np.maximum.at(result,ii[ok],h[ok])
        np.add.at(hits,ii[ok],1)
    return result,hits
def tire(h,p,face):
    u,w=(p-[face.x-face.rx,face.z-face.rz]).T
    i=u.astype(int);j=w.astype(int)
    s=u-i;t=w-j
    return np.where(s+t<=1,h[j,i]*(1-s-t)+h[j,i+1]*s+h[j+1,i]*t,
                    h[j+1,i+1]*(s+t-1)+h[j+1,i]*(1-s)+h[j,i+1]*(1-t))
def verify(face,road):
    item=json.loads(Path('field/VOGS/relief',face.key+'.json').read_text())
    _,_,p,_=routes()[road]
    p=p.round(1)
    h,gap=imprint(face)
    s=np.arange(0,stations(p)[-1],.5)
    c=interpolate(p,s)
    d=interpolate(p,s+.5)-interpolate(p,s-.5)
    q=d[:,::-1]*[-1,1]/np.linalg.norm(d,axis=-1)[:,None]
    o=np.array([-2.,-1.,-.44,0.,.44,1.,2.])
    tests=(c[:,None,:]+q[:,None,:]*o[None,:,None]).reshape(-1,2)
    tests=tests[np.all(np.abs(tests-[face.x,face.z])<[face.rx-face.skirt-7,face.rz-face.skirt-7],axis=1)]
    expected=tire(h,tests,face)
    assert len(tests)>1000
    for lod in ['near','far']:
        v,f=decode(item[lod])
        got,n=probe(v,f,tests)
        err=abs(expected-got)
        print('triangles',len(f),'total',len(err),'missing',sum(n<1),'deviation',np.percentile(err,[25,50,80,90,95,99,99.9,100]))
        assert np.isfinite(err).all(),face.key
        if lod=='near':
            assert err.max()<.018,(face.key,tests[np.argmax(err)],err.max())
        else:
            # At the closest ordinary LOD cut on low detail (998 metres),
            # compare to a quarter pixel on the game’s 720p, 47 degree camera.
            pixel=998*2*np.tan(np.deg2rad(47/2))/720
            assert err.max()/pixel<.25,(face.key,err.max()/pixel)

if __name__=='__main__':
    verify(MOKI,2)
    verify(MULEY,0)

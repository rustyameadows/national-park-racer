"""Classified public laser returns. Record only derived profiles and reproducible EPT node lists.
High returns may include buildings, not only trees. Compare with aerials before placement.
"""
from pathlib import Path
import argparse
import json
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import laspy
import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry
from pyproj import Transformer
from paths import HERE, DATA, write, digest

ORIGIN='https://usgs-lidar-public.s3.amazonaws.com/'
GC='AZ_GrandCanyonNP_1_2019'
FLAG='AZ_Coconino_B1_2019'
NORTH='AZ_NorthEast_3_D23'
CHECKS={
    'rim':(GC,410966,3984050,133,212),
    'shade':(GC,410818,3983790,128,165),
    'lipan':(GC,423181,3987890,120,140),
    'moran':(GC,416720,3984810,112,142),
    'walnut':(FLAG,453647,3892270,153,129),
    'lava':(FLAG,452798,3913434,132,120),
    'cinders':(FLAG,455472,3914400,126,132),
    'grass':(NORTH,466226,3932490,112,138),
}
MERC=Transformer.from_crs(26912,3857,always_xy=True)
UTM=Transformer.from_crs(3857,26912,always_xy=True)
SOURCE='USGS 3DEP point clouds / AWS EPT'
def retrieve(cache,checks=CHECKS,index='index.json'):
    cache.mkdir(parents=True,exist_ok=True)
    session=requests.Session()
    session.mount('https://',HTTPAdapter(max_retries=Retry(total=4,backoff_factor=.7,status_forcelist=(429,500,502,503,504))))
    record={}
    def read_bytes(key):
        url=ORIGIN+key
        path=cache/key.replace('/','_')
        if not path.exists():
            r=session.get(url,timeout=80)
            r.raise_for_status();path.write_bytes(r.content)
        record[key]=dict(file=path.name,sha256=digest(path),bytes=path.stat().st_size,url=url)
        return path
    jobs={}
    for name,(n,e,y,a,b) in checks.items():
        project=n+'/'
        meta=json.loads(read_bytes(project+'ept.json').read_text())
        assert meta['srs']['horizontal']=='3857'
        low=np.array(meta['bounds'][:3]);side=meta['bounds'][3]-low[0]
        lim=np.array(MERC.transform_bounds(e-a,y-b,e+a,y+b))
        # Vertical limits include all topographic and vegetation returns.
        lo=np.r_[lim[:2],1100];hi=np.r_[lim[2:],2700]
        work=[]
        def descend(root):
            d=json.loads(read_bytes(project+'ept-hierarchy/'+root+'.json').read_text())
            for key,count in d.items():
                level,x,r,z=map(int,key.split('-'))
                step=side/2**level
                start=low+np.array([x,r,z])*step
                if (start>hi).any() or (start+step<lo).any():continue
                if count==-1:descend(key)
                elif count>0:work.append(project+'ept-data/'+key+'.laz')
        descend('0-0-0-0')
        print(name,len(work),'nodes',flush=True)
        jobs[name]=sorted(work)
    with ThreadPoolExecutor(4) as ex:
        list(ex.map(read_bytes,sorted(set(p for v in jobs.values() for p in v))))
    targets={};fields=['east','north','height','class','return','total','intensity','gps']
    for name,keys in jobs.items():
        _,e,n,a,b=checks[name]
        rows=[]
        for k in keys:
            cloud=laspy.read(cache/record[k]['file'])
            E,N=UTM.transform(np.asarray(cloud.x),np.asarray(cloud.y))
            mask=(abs(E-e)<=a)&(abs(N-n)<=b)
            if not mask.any():continue
            v=np.column_stack([E[mask],N[mask],np.asarray(cloud.z)[mask],np.asarray(cloud.classification)[mask],
                np.asarray(cloud.return_number)[mask],np.asarray(cloud.number_of_returns)[mask],
                np.asarray(cloud.intensity)[mask],np.asarray(cloud.gps_time)[mask]])
            rows.append(v)
        if not rows:raise ValueError(name)
        pts=np.vstack(rows)
        np.save(cache/(name+'.npy'),pts)
        kinds,counts=np.unique(pts[:,3].astype(int),return_counts=True)
        print(name,len(pts),dict(zip(kinds.tolist(),counts.tolist())),pts[:,2].min(),pts[:,2].max(),flush=True)
        targets[name]=dict(centre=[e,n],extent=[a,b],nodes=keys,returns=len(pts),classes=dict(zip(kinds.tolist(),counts.tolist())))
    write(cache/index,dict(provider=SOURCE,accessed='2026-12-27',usage='USGS public domain. Keep original identifiers.',
         columns=fields,sites=targets,files=dict(sorted(record.items()))))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    retrieve(p.parse_args().cache)

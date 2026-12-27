"""Classified 2018 West Texas laser returns as independent structural controls.
Obtain only EPT nodes intersecting the six small study boxes. Keep aggregate
cross sections and public spot heights in Git, never the working point clouds.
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

# USGS National Map TX_WestTexas_2018_D19, two public point blocks.
ORIGIN='https://usgs-lidar-public.s3.amazonaws.com/'
CHECKS={
    'creek':(7,640594,3226643,100,100),
    'tunnel':(9,696690,3232084,110,54),
    'vista':(7,657780,3232856,110,70),
    'pass':(7,666815,3239550,110,100),
    'landing':(7,635152,3227325,128,155),
    'ledge':(9,701819,3231300,85,85),
}
MERC=Transformer.from_crs(26913,3857,always_xy=True)
UTM=Transformer.from_crs(3857,26913,always_xy=True)
SOURCE='USGS lidar via AWS, TX_WestTexas_2018_D19 / EPT'
def retrieve(cache):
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
    for name,(n,e,y,a,b) in CHECKS.items():
        project=f'TX_WestTexas_B{n}_2018/'
        meta=json.loads(read_bytes(project+'ept.json').read_text())
        assert meta['srs']['horizontal']=='3857'
        low=np.array(meta['bounds'][:3]);side=meta['bounds'][3]-low[0]
        lim=np.array(MERC.transform_bounds(e-a,y-b,e+a,y+b))
        # Vertical limits include all topographic and vegetation returns.
        lo=np.r_[lim[:2],300];hi=np.r_[lim[2:],2100]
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
        _,e,n,a,b=CHECKS[name]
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
        pts=np.vstack(rows)
        np.save(cache/(name+'.npy'),pts)
        kinds,counts=np.unique(pts[:,3].astype(int),return_counts=True)
        print(name,len(pts),dict(zip(kinds.tolist(),counts.tolist())),pts[:,2].min(),pts[:,2].max(),flush=True)
        targets[name]=dict(centre=[e,n],extent=[a,b],nodes=keys,returns=len(pts),classes=dict(zip(kinds.tolist(),counts.tolist())))
    write(cache/'index.json',dict(provider=SOURCE,accessed='2026-12-27',usage='USGS public domain. Keep original identifiers.',
         columns=fields,sites=targets,files=dict(sorted(record.items()))))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    retrieve(p.parse_args().cache)

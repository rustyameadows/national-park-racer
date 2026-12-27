"""Restore only the public inputs listed in the Grand Canyon Country field archive."""
import argparse
import hashlib
import json
import os
from pathlib import Path
from tempfile import NamedTemporaryFile
from urllib.parse import urlsplit
import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

ROOT=Path(__file__).resolve().parent
HOSTS={'usgs-lidar-public.s3.amazonaws.com','prd-tnm.s3.amazonaws.com',
       'carto.nationalmap.gov','hydro.nationalmap.gov','planetarycomputer.microsoft.com',
       'www.nps.gov'}

def read(path):
    return json.loads((ROOT/path).read_text())

def sources():
    for group in ('vectors','elevation'):
        for key,spec in read('data/'+group+'.json').items():
            yield group,key,spec
    for key,spec in read('data/photos.json')['photos'].items():
        yield 'photos',key,spec
    cloud=read('data/laser.json')['files']
    for key,spec in read('data/outcrop.json')['files'].items():
        if key in cloud and cloud[key]!=spec:raise ValueError('Conflicting laser source '+key)
        cloud[key]=spec
    for key,spec in cloud.items():
        yield 'laser',key,dict(spec,file='clouds/'+spec['file'])
    orbit=read('imagery/orbit.json')
    for group in ('tiles','cover'):
        for k,r in orbit[group].items():
            yield 'satellite',k,r
    seen=set()
    for path in ('imagery/register.json','imagery/comparisons.json'):
        reg=read(path)
        for k,r in reg['search'].items():
            if k not in seen:yield 'catalogue',k,r
            seen.add(k)
        for key,spec in reg['sheets'].items():
            for i,part in enumerate(spec['windows']):
                yield 'aerials',key+'/'+str(i),part

def sha(path):
    m=hashlib.sha256()
    with path.open('rb') as f:
        for piece in iter(lambda:f.read(1048576),b''):m.update(piece)
    return m.hexdigest()

def restore(cache,selected,check=False):
    cache=cache.resolve()
    if cache==ROOT or ROOT in cache.parents:raise ValueError('Use a separate cache')
    client=requests.Session()
    client.headers.update({'User-Agent':'ParkboundFieldwork/1 (https://github.com/rustyameadows/national-park-racer)'})
    client.mount('https://',HTTPAdapter(max_retries=Retry(total=4,backoff_factor=1,status_forcelist=(429,500,502,503,504))))
    count=total=0
    for group,k,r in sources():
        if not selected(group,k):continue
        name=cache/r['file']
        dest=name.resolve()
        url=urlsplit(r['url'])
        if url.scheme!='https' or url.hostname not in HOSTS or cache not in dest.parents:
            raise ValueError('Unregistered destination or service')
        if not dest.exists() and not check:
            dest.parent.mkdir(parents=True,exist_ok=True)
            with NamedTemporaryFile(dir=dest.parent) as tmp:
                with client.get(r['url'],stream=True,timeout=160) as incoming:
                    incoming.raise_for_status()
                    for piece in incoming.iter_content(262144):
                        tmp.write(piece)
                        if tmp.tell()>r['bytes']:raise ValueError('Changed length '+r['file'])
                tmp.flush()
                if tmp.tell()!=r['bytes'] or sha(Path(tmp.name))!=r['sha256']:
                    raise ValueError('Changed source '+r['file']+' • compare in a separate study')
                os.link(tmp.name,dest)
            if group in ('elevation','vectors','photos','catalogue'):
                dest.with_suffix('.url').write_text(r['url'])
        if not dest.is_file() or dest.stat().st_size!=r['bytes'] or sha(dest)!=r['sha256']:
            raise ValueError('Missing or changed input '+str(dest))
        count+=1;total+=r['bytes']
    if not count:raise ValueError('Empty selection')
    print(count,'verified inputs,',total,'bytes')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('--check',action='store_true')
    p.add_argument('--group',choices=['vectors','photos','laser','aerials','elevation','catalogue','satellite'])
    p.add_argument('--only',nargs='+')
    a=p.parse_args()
    restore(a.cache,lambda g,k:(not a.group or a.group==g) and (not a.only or k in a.only),a.check)

"""Restore only the public inputs listed in the High Sierra field archive."""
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
HOSTS={'prd-tnm.s3.amazonaws.com','carto.nationalmap.gov','hydro.nationalmap.gov',
       'upload.wikimedia.org','rockyweb.usgs.gov','www.fhwa.dot.gov','tile.loc.gov','www.nps.gov',
       'planetarycomputer.microsoft.com'}

def read(name):return json.loads((ROOT/name).read_bytes())

def sources():
    for group,file in [('vectors','vectors'),('elevation','elevation')]:
        for k,v in read('data/'+file+'.json').items():yield group,k,v
    if (ROOT/'data/photos.json').is_file():
        for k,v in read('data/photos.json')['photos'].items():yield 'photos',k,v
    if (ROOT/'data/laser.json').is_file():
        for k,v in read('data/laser.json')['register'].items():yield 'laser',k,v

    if (ROOT/'data/inventory-bridges.json').is_file():yield 'bridges','CA25',read('data/inventory-bridges.json')
    reg=read('imagery/register.json')
    for k,v in reg['search'].items():yield 'catalogue',k,v
    for key,spec in reg['sheets'].items():
        for i,part in enumerate(spec['windows']):yield 'aerials',key+'/'+str(i),part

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
            if group in ('elevation','vectors','photos','catalogue','laser'):
                dest.with_name(dest.name+'.url').write_text(r['url'])
        if not dest.is_file() or dest.stat().st_size!=r['bytes'] or sha(dest)!=r['sha256']:
            raise ValueError('Missing or changed input '+str(dest))
        count+=1;total+=r['bytes']
    if not count:raise ValueError('Empty selection')
    print(count,'verified inputs,',total,'bytes')

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('--check',action='store_true')
    p.add_argument('--group',choices=['vectors','photos','laser','aerials','elevation','catalogue','bridges'])
    p.add_argument('--only',nargs='+')
    a=p.parse_args()
    restore(a.cache,lambda g,k:(not a.group or a.group==g) and (not a.only or k in a.only),a.check)

"""Compare independent Arizona flight years where one ortho moves a cliff-edge lane."""
import argparse
from pathlib import Path
import json
import numpy as np
from concurrent.futures import ThreadPoolExecutor
from aerials import VIEWS,tile,USE
from paths import HERE,write,digest
from orthos import emit

SITES={
 'tower':([425160,3988680,425820,3989340],'rNAIP'),
 'moran':([416420,3984480,417080,3985140],'rNAIP'),
 'grandview':([410640,3983590,411300,3984250],'rNAIP'),
 'lipan':([422860,3987480,423520,3988140],'rNAIP'),
 'right':([403600,3985600,404260,3986260],'rNAIP'),
 'apron':([425120,3988460,425780,3989120],'rNAIP'),
 'saddle':([464100,3920300,464760,3920960],'vNAIP'),
 'walnut':([453280,3891900,453940,3892560],'wNAIP'),
 'lava':([452430,3913070,453090,3913730],'vNAIP'),
 'cinder':([455100,3913990,455760,3914650],'vNAIP'),
 'visitor':([466060,3930430,466720,3931090],'vNAIP'),
}
def publish(cache):
    search={};items={};jobs={}
    folder=HERE/'imagery'
    for k,(box,key) in SITES.items():
        path=cache/(key+'.json')
        search[key]=dict(file=path.name,url=path.with_suffix('.url').read_text(),bytes=path.stat().st_size,sha256=digest(path))
        for year in (['2021','2023'] if k in ('grandview','lipan') else ['2023']):
            name=k+'-'+year
            VIEWS[name]=(box,.3 if year=='2023' else .6)
            jobs[name]={}
            for f in json.loads(path.read_bytes())['features']:
                p=f['properties']
                if str(p['naip:year'])!=year:continue
                assert p['proj:epsg']==26912 and p['gsd']==VIEWS[name][1]
                items[f['id']]=jobs[name][f['id']]=dict(date=p['datetime'][:10],bounds=p['proj:bbox'],href=f['assets']['image']['href'])
    def draw(key):
        sheet=tile(cache,jobs[key],key)
        path=folder/(key+'.webp')
        emit(np.load(cache/('rgbn-'+key+'.npy')),path,88)
        sheet.update(file=path.name,bytes=path.stat().st_size,sha256=digest(path))
        return sheet
    try:
        with ThreadPoolExecutor(3) as pool:tables=dict(zip(jobs,pool.map(draw,jobs)))
    finally:
        for k in jobs:del VIEWS[k]
    used=sorted({w['item'] for t in tables.values() for w in t['windows']})
    write(folder/'comparisons.json',dict(provider='USDA FSA NAIP • Arizona 2021 and 2023 via Microsoft Planetary Computer',
          usage=USE,accessed='2026-12-27',crs='EPSG:26912',search=search,
          items={k:items[k] for k in used},sheets=tables))
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    publish(cli.parse_args().cache)

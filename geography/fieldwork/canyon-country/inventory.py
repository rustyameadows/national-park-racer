"""Keep only public approach features. Preserve the signed chains before fitting."""
from pathlib import Path
import argparse,json
import numpy as np
import shapely as sh
from paths import DATA,CHAINS,NAMES,digest,project,write,cedar,line

def record(cache,name,source):
    p=cache/name
    return dict(file=name,url=p.with_suffix('.url').read_text().strip(),bytes=p.stat().st_size,
                sha256=digest(p),accessed='2026-12-28',provider=source,
                usage='Public domain federal data. Preserve agency and feature IDs. No endorsement or vehicle access assurance.')


def index(cache):
    rows={};reg={}
    selected={k:{abs(i) for seq in sub.values() for i in seq} for k,sub in CHAINS.items()}
    for k,allowed in {**selected,**NAMES}.items():
        for f in json.loads((cache/(k+'.json')).read_text())['features']:
            oid=f['id']
            if oid not in allowed:continue
            if oid in rows:raise ValueError('ambiguous ID '+str(oid))
            props={key.lower():v for key,v in f['properties'].items() if v is not None}
            f['properties']={**props,'source':k}
            rows[oid]=f
        assert set(allowed)<=rows.keys(),(k,set(allowed)-rows.keys())
        who=('USGS National Hydrography Dataset' if k.endswith(('water','Areas')) else
             'USGS Geographic Names Information System' if k.endswith('gnis') else
             'USGS National Transportation Dataset • see source originator per feature')
        reg[k]=dict(record(cache,k+'.json',who),crs='EPSG:4326',selection=sorted(allowed))
        if k.endswith('UtahRoads'):
            reg[k].update(provider='UGRC SGID (data modified)',usage='Utah Geospatial Resource Center, SGID Utah Roads. Selected and reprojected, game widths and grades modified. CC BY 4.0 https://creativecommons.org/licenses/by/4.0/ • https://gis.utah.gov/products/sgid/transportation/road-centerlines/ • https://gis.utah.gov/documentation/policy/license/')
    write(DATA/'features.geojson',dict(type='FeatureCollection',features=[rows[k] for k in sorted(rows)]))
    write(DATA/'vectors.json',reg)
    parts={k:project(f) for k,f in rows.items()}
    chains={}
    def add(name,key,seq,g,gaps):
        chains[name]=dict(source=key,ids=seq,metres=round(g.length,3),start=list(g.coords[0]),end=list(g.coords[-1]),
                          gap_m=np.round(gaps,4).tolist(),simple=g.is_simple,ring=g.is_ring)
        print(name,round(g.length,1),round(max(gaps or [0]),3),g.is_simple,g.is_ring)
    for k,by in CHAINS.items():
        for name,seq in by.items():add(name,k,seq,*line(parts,seq))
    raw=cedar('raw')
    for name,seq in cedar('ids').items():
        add(name,'../cedar-mesa/roads.json',seq,raw[name],[0]*(len(seq)-1))
    write(DATA/'assembly.json',chains)
    print(len(rows),'features',len(chains),'paths')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    index(parser.parse_args().cache)

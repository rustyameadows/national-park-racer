"""Trace the High Sierra park roads, footpaths, water and sightline targets.
The NPS route and NHD/GNIS feature identifiers are retained alongside URLs,
result hashes and signed joins. Never splice a named highway across parks.
"""
import argparse,json
from pathlib import Path
import numpy as np
import shapely as sh
from paths import CHAINS,ZONE,DATA,LL,project,line,digest,write

def record(cache,name,provider,rights=None):
    path=cache/name
    return dict(file=name,bytes=path.stat().st_size,sha256=digest(path),
        url=(cache/(name+'.url')).read_text().strip(),provider=provider,accessed='2026-12-29',
        usage=rights or 'US federal open data. Retain agency, dataset and source IDs. No endorsement or road access implied.')

BOUNDS={'seq':[338000,4043640,345500,4051640],'kin':[347500,4069500,361200,4076600],
        'tio':[288000,4191020,305600,4201920],'val':[263000,4177360,277000,4185000]}


def records(cache,name):
    result=json.loads((cache/name).read_bytes())
    if result.get('exceededTransferLimit') or result.get('error'):raise ValueError(name)
    return sorted(result['features'],key=lambda f:f['properties'].get('objectid',f['properties'].get('OBJECTID')))


def main(cache):
    rows={};reg={};chains={};support=[]
    for area,section in CHAINS.items():
        ids={abs(k) for seq in section.values() for k in seq}
        found=set()
        for layer in (31,32,37):
            src=area+'road'+str(layer)
            used=[]
            for f in records(cache,src):
                p=f['properties']
                oid=p['objectid']
                if oid not in ids:continue
                assert oid not in rows,(area,oid)
                used.append(oid)
                rows[oid]=dict(type='Feature',id=oid,geometry=f['geometry'],
                        properties={**{n:v for n,v in p.items() if v is not None},'source':src})
            if used:reg[src]=dict(record(cache,src,'USGS The National Map · Transportation layer '+str(layer)),ids=used)
            found.update(used)
        assert found==ids,(area,ids-found)
        parts={oid:project(rows[oid]) for oid in ids}
        for name,seq in section.items():
            g,gaps=line(parts,seq)
            assert max(gaps or [0])<1,(name,gaps)
            chains[name]=dict(source=sorted({rows[abs(k)]['properties']['source'] for k in seq}),area=ZONE[name],
                    ids=seq,metres=round(g.length,3),start=list(g.coords[0]),end=list(g.coords[-1]),
                    gap_m=np.round(gaps,4).tolist(),seam_m=round(sh.Point(g.coords[0]).distance(sh.Point(g.coords[-1])),4),
                    simple=g.is_simple,ring=g.is_ring)
            assert g.is_simple,name
        extent=sh.box(*BOUNDS[area])
        for category in ['gnis5','gnis7','rivers' if area in ('kin','tio') else 'hyd6','hyd9','hyd12']:
            key=area+category
            used=[]
            places=category.startswith('gnis')
            for f in records(cache,key):
                p=f['properties']
                oid=p['OBJECTID']
                if category in ('hyd6','rivers') and not p.get('gnis_name'):continue
                g=project(f)
                if not g.is_valid:g=sh.make_valid(g)
                if not g.intersects(extent):continue
                clip=not extent.covers(g)
                if clip:g=g.intersection(extent)
                assert not g.is_empty and g.is_valid
                geom=sh.geometry.mapping(sh.transform(g,LL[area].transform,interleaved=False)) if clip else f['geometry']
                support.append(dict(type='Feature',id=key+'-'+str(oid),geometry=geom,
                     properties={**{n:v for n,v in p.items() if v is not None},'area':area,'source':key,'clipped':clip}))
                used.append(oid)
            if used:
                desc='Geographic Names Information System' if places else 'National Hydrography Dataset'
                reg[key]=dict(record(cache,key,'USGS '+desc),ids=used)
    assert {abs(i) for row in chains.values() for i in row['ids']}==set(rows)
    write(DATA/'vectors.json',reg)
    write(DATA/'features.geojson',dict(type='FeatureCollection',features=[rows[k] for k in sorted(rows)]))
    write(DATA/'assembly.json',chains)
    write(DATA/'context.geojson',dict(type='FeatureCollection',features=support))
    print(len(rows),'roads and paths',len(chains),'chains',len(support),'name and water records')
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    main(cli.parse_args().cache)

"""Capture signed USGS / NPS centre lines and independent water and landmark evidence.
Preserve original geometry and IDs for roads. Clip the very large Sound polygon by
region in UTM and keep an identical water frame for both shores of the crossing.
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

WATER={'diahyd12':[3976089,5420365,6143595,3211407,6741726,6505899],
       'diahyd9':[9137767],'diahyd6':[12807955],'paswater':[2883117,3003805,5053797],
       'pashyd9':[9075185,9075205,9137944,9137945],
       'prahyd9':[9075172,9075173,9137956],'prawater':[2287968],
       'hohhyd9':[185655]}
NAMES={'diagnis':[45789,116801,235762,150610],'diagnis7':[131681,30482],
       'diagnis6':[56031,56032,79991],'pasgnis':[45802,45812,117437,157879,195538,235735],
       'pasgnis7':[21824,71910,93304],'pragnis':[25661,209270,210309],
       'pragnis7':[93990],'hohgnis6':[55990]}
OCEAN=9136938
# Clipping is only applied to study aids, never to the source chains.
BOUNDS={'dia':(632000,5388500,646500,5404500),'pas':(518500,5351000,535500,5371500),
        'pra':(510000,5323800,531500,5349000),'hoh':(427000,5297700,435000,5305300)}

def features(cache,name):
    return json.loads((cache/name).read_text())['features']

def main(cache):
    rows={};reg={};chains={};support=[]
    for src,by in CHAINS.items():
        k=src[:3]+'us-road'+src[3:]+'.json'
        keep={abs(i) for seq in by.values() for i in seq}
        for f in features(cache,k):
            p=f['properties'];oid=p['objectid']
            if oid not in keep:continue
            assert f['geometry']['type']=='LineString' and oid not in rows
            rows[oid]=dict(type='Feature',id=oid,geometry=f['geometry'],
                         properties={**{n:v for n,v in p.items() if v is not None},'source':src})
        assert keep<=rows.keys()
        reg[src]=dict(record(cache,k,'USGS The National Map · Transportation layer '+src[3:]),ids=sorted(keep))
        parts={oid:project(rows[oid]) for oid in keep}
        for name,seq in by.items():
            g,gaps=line(parts,seq)
            assert max(gaps or [0])<1 and (g.is_simple or name=='cliffs'),name
            chains[name]=dict(source=src,area=ZONE[name],ids=seq,metres=round(g.length,3),
                start=list(g.coords[0]),end=list(g.coords[-1]),gap_m=np.round(gaps,4).tolist(),
                seam_m=round(sh.Point(g.coords[0]).distance(sh.Point(g.coords[-1])),4),simple=g.is_simple,ring=g.is_ring)
            print(name,len(g.coords),round(g.length,1),g.is_ring)
    for name,keep in {**NAMES,**WATER}.items():
        series='Geographic Names Information System' if name in NAMES else 'National Hydrography Dataset'
        ids=set()
        for f in features(cache,name):
            p=f['properties'];oid=p['OBJECTID'];area=name[:3]
            if oid not in keep and not (oid==OCEAN and name in ('pashyd9','prahyd9')):continue
            ids.add(oid)
            record_id=area+'-'+str(oid)
            g=project(f);clipped=False
            if name in WATER:
                if not g.is_valid:g=sh.make_valid(g)
                clipped=not sh.box(*BOUNDS[area]).covers(g)
                if clipped:g=g.intersection(sh.box(*BOUNDS[area]))
                assert not g.is_empty and g.is_valid
            shape=sh.geometry.mapping(sh.transform(g,LL[area].transform,interleaved=False)) if clipped else f['geometry']
            support.append(dict(type='Feature',id=record_id,geometry=shape,
              properties={**{n:v for n,v in p.items() if v is not None},'area':area,'source':name,'clipped':clipped}))
        assert set(keep)<=ids,(name,set(keep)-ids)
        reg[name]=dict(record(cache,name,'USGS '+series),ids=sorted(ids))
    # State route inventory is used strictly as a comparison. Keep agency links,
    # timestamps, source object IDs and derived distances, never substitute it for the source.
    for a in ['dia','pas','pra']:
        k=a+'wa-parallel'+('6' if a=='pra' else '1')+'.json'
        reg[a+'WSDOT']=record(cache,k,'Washington State Department of Transportation · public roads',
          'Comparison only. Raw state inventory omitted. Consult WSDOT data terms before reuse.')
    write(DATA/'vectors.json',reg)
    write(DATA/'features.geojson',dict(type='FeatureCollection',features=[rows[k] for k in sorted(rows)]))
    write(DATA/'assembly.json',chains)
    write(DATA/'context.geojson',dict(type='FeatureCollection',features=support))
    print(len(rows),'roads and paths',len(chains),'chains',len(support),'place and water records')
if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    main(cli.parse_args().cache)

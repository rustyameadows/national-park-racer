"""Keep only public approach features. Preserve the signed chains before fitting."""
from pathlib import Path
import argparse,json
import numpy as np
from paths import DATA,NAMES,LINES,digest,project,line,write

def record(cache,name,source):
    p=cache/name
    return dict(file=name,url=p.with_suffix('.url').read_text().strip(),bytes=p.stat().st_size,
                sha256=digest(p),accessed='2026-12-27',provider=source,
                usage='Public domain federal data. Preserve agency and feature IDs. No endorsement or vehicle access assurance.')

def index(cache):
    rows={};reg={}
    ids={abs(i) for area in LINES.values() for group in area.values() for i in group}
    keys={**{k:ids for k in ('wTr32','wTr37','vTr32','vTr37','rTr30','rTr32')},**NAMES}
    for k,allowed in keys.items():
        chosen=[]
        for f in json.loads((cache/(k+'.json')).read_text())['features']:
            oid=f['id']
            if oid not in allowed:continue
            if oid in rows:raise ValueError('ambiguous ID '+str(oid))
            props={key.lower():v for key,v in f['properties'].items() if v is not None}
            f['properties']=dict(source=k,**props)
            rows[oid]=f
            chosen.append(oid)
        if not chosen:continue
        who='USGS National Hydrography Dataset' if k=='river' else (
            'NPS, Forest Service and Census Bureau via USGS National Transportation Dataset' if 'Tr' in k
            else 'USGS Geographic Names Information System')
        reg[k]=dict(record(cache,k+'.json',who),crs='EPSG:4326',selection=sorted(chosen))
    need=ids|set().union(*[set(v) for v in NAMES.values()])
    assert need==set(rows),need-set(rows)
    write(DATA/'features.geojson',dict(type='FeatureCollection',features=[rows[k] for k in sorted(rows)]))
    write(DATA/'vectors.json',reg)
    parts={k:project(f) for k,f in rows.items()}
    chains={}
    for area,by in LINES.items():
        for name,seq in by.items():
            g,gaps=line(parts,seq)
            internal=[]
            for i in range(1,len(seq)):
                a=np.asarray(parts[abs(seq[i-1])].coords)[::np.sign(seq[i-1])]
                b=np.asarray(parts[abs(seq[i])].coords)[::np.sign(seq[i])]
                u=a[-1]-a[-2];v=b[1]-b[0]
                internal.append(round(float(np.degrees(np.arccos(np.clip(u@v/np.linalg.norm(u)/np.linalg.norm(v),-1,1)))),2))
            chains[name]=dict(area=area,ids=seq,metres=round(g.length,3),start=list(g.coords[0]),end=list(g.coords[-1]),
                              gap_m=np.round(gaps,4).tolist(),angle_deg=internal,simple=g.is_simple,ring=g.is_ring)
            print(name,round(g.length,1),'max gap',round(max(gaps or [0]),3),'max internal turn',max(internal or [0]),
                  'simple',g.is_simple,'ring',g.is_ring)
    write(DATA/'assembly.json',chains)
    print(len(rows),'features',len(chains),'paths')

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    index(parser.parse_args().cache)

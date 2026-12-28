"""Clip published shoreline and stream records, preserving holes and stable hydro IDs."""
from pathlib import Path
import argparse,json
import shapely as sh
from paths import HERE,DATA,ORIGINS,LOCAL,TO,LL,CRS,read,write
from inventory import record
RIVERS={'red':['Prairie Creek','Redwood Creek','Lost Man Creek'],
        'men':['Big River','Doyle Creek'],'sur':['Rocky Creek','Bixby Creek','Little Sur River'],
        'leo':['Arroyo Sequit','West Fork Arroyo Sequit','East Fork Arroyo Sequit']}
PARTS={'red':['redcoast','redsea'],'men':['mencoast'],'sur':['surcoast','sursea'],'leo':['leocoast','leosea']}
NBI={'red':['04C0005'],'men':['10 0146','10 0150','10 0151'],
     'sur':['44 0019','44 0036','44 0020','44 0251','44 0252','44 0253','44 0254','44 0295'],
     'leo':['53 0026','53C0987']}
KEYS='STRUCTURE_NUMBER_008 FEATURES_DESC_006A FACILITY_CARRIED_007 YEAR_BUILT_027 STRUCTURE_KIND_043A STRUCTURE_TYPE_043B MAIN_UNIT_SPANS_045 APPR_SPANS_046 MAX_SPAN_LEN_MT_048 STRUCTURE_LEN_MT_049 ROADWAY_WIDTH_MT_051 DECK_WIDTH_MT_052'.split()
def frame(area):
    x0,z0,x1,z1=LOCAL[area];e,n,h=ORIGINS[area]
    return sh.box(e+x0-600,n-z1-600,e+x1+600,n-z0+600)
def run(cache):
    entries={};crossings={};features=[]
    for area in ORIGINS:
        used=set()
        for k in PARTS[area]+[area+'flow',area+'nbi']:
            probe=k.endswith('nbi');stream=k.endswith('flow')
            fns=json.loads((cache/(k+'.json')).read_bytes())['features']
            sel=[]
            for f in fns:
                p={i.lower():v for i,v in f['properties'].items()}
                if probe:
                    ident=p['structure_number_008']
                    if ident not in NBI[area]:continue
                    g=sh.geometry.shape(f['geometry'])
                    crossings[ident]=dict(area=area,lonlat=list(g.coords[0])[:2],**{s.lower():p[s.lower()] for s in KEYS})
                    sel.append(ident)
                    continue
                if stream:
                    if p['gnis_name'] not in RIVERS[area]:continue
                elif not(p['ftype']==445 and p['gnis_name']=='Pacific Ocean' or
                         p['ftype']==460 and f['id'] in (84012,9149861)):continue
                ident=str(p['permanent_identifier'])
                if ident in used:continue
                g=sh.force_2d(sh.geometry.shape(f['geometry']))
                g=sh.transform(g,TO[area].transform,interleaved=False)
                if not g.is_valid:g=sh.make_valid(g)
                g=g.intersection(frame(area))
                if g.is_empty:continue
                used.add(ident)
                g=sh.transform(g,LL[area].transform,interleaved=False)
                feature=dict(type='Feature',id=f['id'],properties=dict(source=k,stable=ident,
                         name=p.get('gnis_name'),role='flow' if stream else 'ocean' if p['ftype']==445 else 'river',
                         fcode=p['fcode']),geometry=json.loads(sh.to_geojson(g)))
                features.append(feature);sel.append(f['id'])
            if not sel:continue
            src=('FHWA, via USDOT BTS • NTAD National Bridge Inventory • 20 June 2025'
                   if probe else 'USGS National Hydrography Dataset • high resolution')
            entries[k]=dict(record(cache,k+'.json',src),selection=sorted(sel),crs='EPSG:4326')
    assert set(crossings)==set(sum(NBI.values(),[]))
    write(DATA/'channels.geojson',dict(type='FeatureCollection',features=features))
    write(DATA/'banks.json',dict(register=entries,bridges=crossings))
    print(len(features),'hydrographic lines and areas',len(crossings),'crossings')
def hydro(area,role):
    return [sh.transform(sh.geometry.shape(f['geometry']),TO[area].transform,interleaved=False)
            for f in read('data/channels.geojson')['features']
            if f['properties']['role']==role and f['properties']['source'][:3]==area]
if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path);run(p.parse_args().cache)

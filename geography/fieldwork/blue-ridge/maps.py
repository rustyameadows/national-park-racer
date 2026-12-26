#!/usr/bin/env python3
"""Save four separate geographic studies and Explore references, with source links."""
import argparse
import csv
import json
from pathlib import Path

import numpy as np
from shapely.ops import substring

from measure import HERE, REPO, OPTIONS, read_lines, projected, lonlat, sh

GUIDE = json.loads((HERE/'fieldbook.json').read_text())


def rows(file):
    with (HERE/file).open() as f:
        return list(csv.DictReader(f))


def feature(key, kind, coords, **info):
    points = np.atleast_2d(coords).astype(float)
    ll = lonlat(points).round(8)
    assert np.max(abs(points-projected(ll))) < .002
    return dict(type="Feature",id=key,properties=info,
                geometry=dict(type=kind,coordinates=ll[0].tolist() if kind=="Point" else ll.tolist()))


def line_xy(key, lines):
    # Keep original vertices (including the diagnostic overlaps) where possible.
    opt = OPTIONS[key]
    if key=='fighting':
        chart = np.loadtxt(REPO/'geography/tour/charts/GRSM-line.csv',delimiter=',',skiprows=1)
        from pyproj import Transformer
        gps = Transformer.from_crs(32617,4326,always_xy=True)
        return projected(np.array(gps.transform(*np.vstack([chart[:,1:3],chart[0,1:3]]).T)).T)
    line = lines[opt['axis']]
    start,end = opt['start'],opt['end']
    if end is None:
        return np.vstack([substring(line,start,line.length).coords,
                          list(substring(line,0,start).coords)[1:]])
    return np.array(substring(line,start,end).coords)


def map_stop(out, stop, lines):
    features = []
    for rank,key in enumerate(GUIDE['stops'][stop]['pair']):
        opt = OPTIONS[key]
        points = line_xy(key,lines)
        station = rows('profiles/'+key+'.csv')
        assert sh.LineString(points).is_simple == (key!='fork')
        assert sh.LineString(points).is_ring == (key in ('lake','fighting'))
        for i in (0,-1):
            assert np.linalg.norm(points[i]-[float(station[i][k]) for k in ('E','N')]) < .002
        color = ('#f16223','#226ecc')[rank]
        features.append(feature(key,'LineString',points,title=opt['name'],axis=opt['axis'],
                                status='playable chart' if key=='fighting' else 'research geometry',
                                profile='profiles/'+key+'.csv',stroke=color,
                                **{'stroke-width':4,'stroke-opacity':.9}))
        for n,m in enumerate(GUIDE['lines'][key]['moments'],1):
            record = min(station,key=lambda row: abs(float(row['axis_m'])-m['at']))
            assert abs(float(record['axis_m'])-m['at'])<.002
            features.append(feature(f"{key}-{n}",'Point',[record['E'],record['N']],
                                   title=m['title'],line=key,source=m['source'],description=m['note'],
                                   local_m=float(record['local_m']),axis_m=m['at'],
                                   heading_deg=float(record['heading_deg']),**{'marker-color':color}))
    write(out/(stop+'.geojson'),features)


def explore():
    # Candidate observations only. Neither the named point nor the observed camera
    # is automatically a place to put the kart. Use the area notes for access.
    pts = []
    def add(key,area,label,xy,bearing,source,role):
        pts.append(feature(key,'Point',xy,title=label,area=area,source=source,role=role,
                           E_m=round(float(xy[0]),3), N_m=round(float(xy[1]),3),
                           grid_bearing_trial_deg=bearing,**{'marker-color':'#285546'}))
    for r in rows('skyline/controls.csv'):
        trials = {'tunnel_view':('Tunnel Overlook',169,'bay study'),
                  'buck_paved':('Buck Hollow',66,'sunrise camera'),
                  'hazel_view':('Hazel Mountain',136,'rock foreground'),
                  'thor_camera':('Thorofare',143.57,'photograph direction')}
        if r['id'] in trials:
            label,bearing,role = trials[r['id']]
            add(r['id'],'Skyline Drive',label,[r['e_m'],r['n_m']],bearing,
                'skyline/controls.csv '+r['id'],role)
    for r in rows('parkway/access.csv'):
        if r['objectid'] in ('36530551','37720632','37720629','37721298'):
            add(r['objectid'],r['axis'],r['interpretation'],[r['start_E_m'],r['start_N_m']],
                None,'parkway/access.csv '+r['objectid'],'road tie only')
    for r in rows('parkway/sightlines.csv'):
        k = (r['observer'],int(float(r['local_s_m'])),r['target'])
        if k in {('LAK',15,'Sharp Top high cell'),('LAK',1250,'island'),
                 ('37/2764221',100,'LNV 12325')}:
            add(k[0]+'-'+str(k[1]),k[0],k[2],[r['E_m'],r['N_m']],float(r['grid_azimuth_deg']),
                'parkway/sightlines.csv '+k[0]+' '+str(k[1]),'camera direction')
    for r in rows('smokies/controls.csv'):
        if r['id'] in ('TH1','TS194','HO43','PK349','TH16','PK350','VC6','PK55','P5'):
            add(r['id'],r['axis'],r['feature'],[r['e_m'],r['n_m']],None,
                'smokies/controls.csv '+r['id'],'agency point only')
    return pts


def write(file,features):
    assert len({f['id'] for f in features})==len(features)
    file.write_text('{"type":"FeatureCollection","features":[\n'+
                    ',\n'.join(json.dumps(f,ensure_ascii=False,separators=(',',':'))
                               for f in features)+']}\n')
    print(file.name,len(features))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('output',type=Path,help='new directory for geographic overlays')
    out = p.parse_args().output
    out.mkdir(parents=True,exist_ok=False)
    lines,_ = read_lines()
    for stop in GUIDE['stops']:
        map_stop(out,stop,lines)
    write(out/'explore.geojson',explore())
    trail = json.loads((REPO/'geography/tour/routes/GRSM.geojson').read_text())['features'][0]
    # Keep every original bend for the close comparison with the game chart.
    en = projected(trail['geometry']['coordinates'])
    np.savetxt(out/'fighting-trail.csv',en,fmt='%.3f',delimiter=',',header='E,N',comments='')


if __name__=='__main__':
    main()

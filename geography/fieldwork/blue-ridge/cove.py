#!/usr/bin/env python3
"""Untimed Cades Cove road and sightline survey. All stations in projected metres."""

import argparse
import csv
from hashlib import sha256
from pathlib import Path

import numpy as np
import pyproj
import rasterio
from scipy.ndimage import map_coordinates
from shapely.geometry import LineString, Point

from measure import NEAR, REGISTRY, along, raster, read_ground, sample, write_json
from maps import feature, write
from smokies import check as evidence

TILE = 'x24y395'
REGION = 'USGS_1_n36w084'
LINKS = ['RD675', 'RD112', 'RD97', 'RD87']
STATIONS = {
    274: 'Orientation shelter',
    1000: 'East meadow',
    1943.97: 'John Oliver access',
    4693.07: 'Hyatt Lane',
    6038.14: 'Native Plant Overlook',
    9002.41: 'Cable Mill approach',
    12922.82: 'Bunting Branch',
    14600.48: 'Lone Grove'
}


def lines():
    obs = evidence.load(evidence.HERE / 'observations.json')
    features = evidence.check_evidence(obs)
    main = evidence.cove_axis(features, obs)
    edges = []
    for key, obj in obs.items():
        if obj['attributes'].get('RDNAME') != 'Cades Cove Loop Road':
            continue
        road = features[key]
        a, b = [main.project(Point(road.coords[j])) for j in (0, -1)]
        edges.append((min(a, b), key, b < a))
    edges.sort()
    offset = main.length
    for key in LINKS:
        edges.append((offset, key, True))
        offset += features[key].length
    ordered, spans = [], []
    for s, key, reverse in edges:
        road = features[key]
        xy = list(road.coords)
        if reverse:
            xy.reverse()
        if ordered:
            assert xy[0] == ordered[-1]
            xy = xy[1:]
        ordered.extend(xy)
        link = key in LINKS
        spans.append(dict(id=key, start_m=round(s, 5), end_m=round(s+road.length, 5),
                          reversed_from_record=reverse, entrance_link=link))
        if len(spans) == 47:
            assert list(main.coords) == ordered
    trace = LineString(ordered)
    assert trace.is_ring and abs(trace.length-offset) < .00001
    return main, trace, spans


def profile(trace, spans, ground, out):
    box = NEAR['windows']['cove']
    def relief(pos):
        xy = along(trace, pos % trace.length)
        return sample(ground, box, xy)
    # Sample the entire named road and the separate geometric return at 1 m.
    check = np.r_[np.arange(0., trace.length), trace.length]
    test = relief(check)
    assert np.isfinite(test).all()
    d = np.unique(np.r_[np.arange(0., trace.length, 5), list(STATIONS), trace.length])
    xy = along(trace, d)
    vectors = along(trace, (d+5)%trace.length)-along(trace, (d-5)%trace.length)
    bearings = np.arctan2(vectors[:,0], vectors[:,1])
    right = np.c_[np.cos(bearings), -np.sin(bearings)]
    dh = 100*(relief(d+10)-relief(d-10))/20
    heights = np.array([sample(ground,box,xy+offset*right)
                        for offset in (-35, -8, -4, -2, 0, 2, 4, 8, 35)]).T
    assert np.isfinite(heights).all()
    end = np.array([row['end_m'] for row in spans])
    with (out/'ground.csv').open('w', newline='') as f:
        writer = csv.writer(f, lineterminator='\n')
        writer.writerow(['axis_m','E_m','N_m','heading_deg','ground_grade20_pct',
                         'H_L35','H_L8','H_L4','H_L2','H_ground','H_R2','H_R4','H_R8','H_R35',
                         'source','entrance_link','control'])
        for i,s in enumerate(d):
            fields = [s,*xy[i],np.rad2deg(bearings[i])%360,dh[i],*heights[i]]
            edge = spans[min(len(spans)-1, np.searchsorted(end,s,side='right'))]
            writer.writerow([round(float(x),3) for x in fields]+
                            [edge['id'],int(edge['entrance_link']),STATIONS.get(s,'')])
    coverage = dict(checked=len(test), sections=len(d), low_m=round(float(test.min()),3),
                    high_m=round(float(test.max()),3), p95_abs_grade_pct=round(float(np.percentile(abs(dh),95)),2))
    print('Ground', coverage)
    return coverage


def overview(main, full, out):
    feature_list = [feature('named','LineString',main.coords,title='Cades Cove Loop Road',
                            stroke='#235743',description='Untimed landscape study'),
                    feature('return','LineString',list(full.coords)[len(main.coords)-1:],
                            title='Four entrance links',stroke='#c77022',
                            description='Geometric connection only. Direction unverified.')]
    feature_list.extend(feature('view-'+str(s),'Point',full.interpolate(s).coords,
                                title=name,station_m=s,description='Survey point on the road')
                        for s,name in STATIONS.items())
    write(out/'road.geojson',feature_list)

def sightlines(cache, full, ground, out):
    # Use the same three ranges as the Skyline survey, shortened to fit the
    # verified tile. Far samples are interpolated, not independent 15 m cells.
    path = cache/'horizon'/(REGION+'.tif')
    assert sha256(path.read_bytes()).hexdigest()==REGISTRY['horizon'][REGION]['sha256']
    with rasterio.open(path) as ds:
        hill = ds.read(1,masked=True).filled(np.nan)
        inv = ~ds.transform
        geo = pyproj.Transformer.from_crs(26917,ds.crs,always_xy=True)
    bearings = np.arange(360)
    directions = np.stack([np.sin(np.deg2rad(bearings)),np.cos(np.deg2rad(bearings))],axis=1)
    ranges = [np.arange(2,501),np.arange(510,2000,15),np.arange(2010,12001,15)]
    distance = np.concatenate(ranges)
    ends = np.cumsum([0]+[len(x) for x in ranges])
    box = NEAR['windows']['cove']
    with (out/'skyline.csv').open('w',newline='') as handle:
        w = csv.writer(handle,lineterminator='\n')
        w.writerow(['axis_m','eye_m','grid_deg','near_m','near_deg',
                    'middle_m','middle_deg','far_m','far_deg','margin_deg'])
        for s,title in STATIONS.items():
            center = along(full, np.array([s]))
            origin = sample(ground,box,center)[0]
            xy = (center + distance[:,None,None]*directions).reshape(-1,2)
            nearby = ends[1]*len(bearings)
            high = sample(ground,box,xy[:nearby])
            c,r = inv*geo.transform(*xy[nearby:].T)
            broad = map_coordinates(hill,[r-.5,c-.5],order=1,mode='constant',cval=np.nan)
            h = np.concatenate([high,broad]).reshape(len(distance),360)
            assert np.isfinite(h).all() and h.min()>100 and h.max()<3000
            for eye in [1.2,3.5]:
                slope=(h-origin-eye-distance[:,None]**2/12742000.)/distance[:,None]
                angles=np.rad2deg(np.arctan(slope))
                peaks=[]
                for i,j in zip(ends,ends[1:]):
                    indices = angles[i:j].argmax(axis=0) + i
                    peaks.append((distance[indices],angles[indices,bearings]))
                margin = peaks[-1][1]-np.maximum(peaks[0][1],peaks[1][1])
                print(title,eye,'far exceeds nearer by ≥1° in',np.count_nonzero(margin>=1),'directions')
                for az in bearings:
                    measures = [v for dist,ang in peaks for v in (dist[az],round(float(ang[az]),4))]
                    w.writerow([s,eye,az,*measures,round(float(margin[az]),4)])


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache', type=Path)
    p.add_argument('output', type=Path,help='fresh folder for Cades Cove outputs')
    a = p.parse_args()
    a.output.mkdir(parents=True,exist_ok=False)
    raster(a.cache/'heights',TILE,NEAR['tiles'][TILE],True)
    ground = read_ground(a.cache,'cove',[TILE])
    assert np.isfinite(ground).all()
    road,trace,spans = lines()
    stats = profile(trace,spans,ground,a.output)
    overview(road,trace,a.output)
    write_json(a.output/'assembly.json',dict(source='../smokies/observations.json',
        named_m=round(road.length,5),connection_m=round(trace.length-road.length,5),
        total_m=round(trace.length,5),coverage=stats,segments=spans))
    sightlines(a.cache,trace,ground,a.output)


if __name__=='__main__':
    main()

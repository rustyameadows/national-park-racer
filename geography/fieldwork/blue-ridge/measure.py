#!/usr/bin/env python3
"""Rebuild Blue Ridge Run survey outputs from checked USGS windows and the game chart."""
import argparse
import csv
import json
import math
from pathlib import Path

import numpy as np
import pyproj
import rasterio
from rasterio.windows import Window
import shapely as sh
from scipy.ndimage import map_coordinates
from scipy.spatial import cKDTree

from restore import DATA, HERE, REPO, REGISTRY, raster

PROJECT = pyproj.Transformer.from_crs(4326, 26917, always_xy=True)
GEO = pyproj.Transformer.from_crs(26917, 4326, always_xy=True)
NEAR = REGISTRY["near"]
OPTIONS = json.loads((HERE / "options.json").read_text())
SOURCES = {'ridge':['old_x73y429','old_x73y428','old_x72y428'],
           'linn':['x42y400','x43y400'], 'peaks':['x62y415'],
           'sugar':['x26y396','x27y396'], 'fork':['x27y396'],
           'cove':['x24y395']}


def write_json(file, obj):
    file.write_text(json.dumps(obj, indent=2, ensure_ascii=False, allow_nan=False)+'\n')


def lonlat(points):
    return np.array(GEO.transform(*np.asarray(points).T)).T


def projected(points):
    return np.array(PROJECT.transform(*np.asarray(points).T)).T


def read_lines():
    """Reconstruct original direction first. Only the three itemized breaks are joined."""
    features = json.loads((DATA/'lines.geojson').read_text())['features']
    coords = {f['id']:projected(f['geometry']['coordinates']) for f in features}
    result, gaps = {}, []
    after = {'32/36540343','32/36540376','32/36540395'}
    for key, edges in json.loads((DATA/'assembly.json').read_text()).items():
        last, dist, parts = '', 0, []
        for edge in edges:
            p = coords.pop(edge['id'])
            if edge['reverse']:
                p = p[::-1]
            if last:
                d = float(np.linalg.norm(p[0]-parts[-1][-1]))
                if d > 1e-6:
                    assert key=='RFM' and last in after and d<.43, (key, last, d)
                    gaps.append(dict(after=last,before=edge['id'],s_m=round(dist,4),length_m=round(d,4)))
                    dist += d
            assert abs(dist - edge['from'])<.001
            dist += sh.LineString(p).length
            assert abs(dist - edge['to'])<.001
            parts.append(p)
            last = edge['id']
        result[key] = sh.remove_repeated_points(sh.LineString(np.vstack(parts)))
    assert sh.is_ring(result['LAK']) and not sh.is_ccw(result['LAK'])
    assert not coords and len(gaps)==len(after)
    return result, gaps


def compare_joins(line, gaps):
    """Test a minimal geometry-only repair without changing the reference axis."""
    xy = np.array(line.coords)
    s = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(xy,axis=0),axis=1))]
    draft = xy.copy()
    skip, changes = [], []
    assert not line.is_simple
    for record in gaps:
        i = int(np.argmin(abs(s-record['s_m'])))
        a,b,c,d = xy[i-1:i+3]
        cross = sh.LineString([a,b]).intersection(sh.LineString([c,d]))
        angles = np.rad2deg(np.arctan2(*np.diff([a,b,c,d],axis=0).T))
        change = (np.diff(angles)+180)%360-180
        mid = .5*(b+c)
        item = dict(after=record['after'],before=record['before'],
                    original_axis_m=[round(s[i],4),round(s[i+1],4)],
                    turns_deg=change.round(2).tolist(),proposed_EN_m=mid.round(4).tolist())
        if not cross.is_empty:
            first = s[i]-cross.distance(sh.Point(b))
            second = s[i+1]+cross.distance(sh.Point(c))
            item.update(crossing_EN_m=np.array(cross.coords)[0].round(4).tolist(),
                        crossing_axis_m=[round(first,4),round(second,4)],
                        doubled_back_m=round(second-first,4))
        draft[i] = mid
        skip.append(i+1)
        changes.append(item)
    fixed = sh.LineString(np.delete(draft,skip,axis=0))
    assert fixed.is_simple and sum('crossing_axis_m' in g for g in changes)==1
    length = fixed.length-line.length+OPTIONS['fork']['end']-OPTIONS['fork']['start']
    return dict(method="Replace each opposing pair by its midpoint. Proposal only. Reference stations stay unchanged.",
                edits=changes,full_length_m=round(fixed.length,4),
                cut_between_same_endpoints_m=round(length,4),plan_offset=fit(line,fixed))


def read_ground(cache, name, keys):
    """Read only the registered windows of sparse GeoTIFFs. Unknowns remain NaN."""
    x0,y0,x1,y1 = NEAR['windows'][name]
    data = np.full((y1-y0,x1-x0),np.nan,dtype=np.float32)
    for key in keys:
        with rasterio.open(cache/'heights'/(key+'.tif')) as ds:
            assert ds.crs.to_epsg()==26917 and np.allclose(ds.res,(1.,1.))
            west,south,east,north = map(round,ds.bounds)
            x,y,X,Y = max(x0,west),max(y0,south),min(x1,east),min(y1,north)
            if x>=X or y>=Y:
                continue
            a = ds.read(1,window=Window(x-west,north-Y,X-x,Y-y))
            sub = data[y1-Y:y1-y,x-x0:X-x0]
            ok = np.isfinite(a) & (a!=ds.nodata)
            assert np.all((a[ok]>0) & (a[ok]<3000))
            sub[ok] = a[ok]
    return data


def sample(data, box, xy):
    c = xy[:,0]-box[0]-.5
    r = box[3]-xy[:,1]-.5
    return map_coordinates(data,[r,c],order=1,mode='constant',cval=np.nan).astype(float)


def along(line, stations):
    return sh.get_coordinates(sh.line_interpolate_point(line,stations))


def fit(a,b):
    # Compare shape in the horizontal plane and sample both directions.
    def dense(line):
        return along(line,np.arange(0,line.length,.1))
    lhs,rhs = dense(a),dense(b)
    def offsets(u,v):
        d = cKDTree(v).query(u)[0]
        return dict(p95_m=round(float(np.quantile(d,.95)),3),
                    worst_m=round(float(d.max()),3),at_plan_m=round(float(d.argmax()*.1),1))
    return dict(a_to_b=offsets(lhs,rhs),b_to_a=offsets(rhs,lhs))


def game():
    trail = json.loads((REPO/'geography/tour/routes/GRSM.geojson').read_text())['features'][0]
    gps = sh.LineString(projected(trail['geometry']['coordinates']))
    chart = np.loadtxt(REPO/'geography/tour/charts/GRSM-line.csv',skiprows=1,delimiter=',')
    runtime = np.fromfile(REPO/'atlas/GRSM/line.dat','<f4').reshape(-1,7)
    scale = json.loads((REPO/'web/gpu/bundles/GRSM.json').read_text())['scale']
    xyz = runtime[:,:3].astype(float) / [scale,scale,-scale] + [269920.,459.,3952080.]
    assert len(chart)==len(xyz) and abs(xyz-chart[:,[1,3,2]]).max()<.0001
    metres = float(runtime[0,6])/scale
    count = len(runtime)
    axis = np.linspace(0,metres,count+1)
    # The original game chart is EPSG:32617. Convert the horizontal position
    # through lon/lat for comparison to the NAD83 layers. Keep height unshifted.
    to_geog = pyproj.Transformer.from_crs(32617,4326,always_xy=True)
    en = projected(np.array(to_geog.transform(*xyz[:,[0,2]].T)).T)
    lap = np.vstack([en,en[0]])
    line = sh.LineString(lap)
    road = np.r_[xyz[:,1],xyz[0,1]]
    def at(t):
        return np.column_stack([np.interp(t,axis,a) for a in lap.T])
    def height(t):
        return np.interp(t,axis,road)
    results = dict(samples=count,scale=scale,reported_m=trail['properties']['length_m'],
                   trace_plan_m=round(gps.length,3),race_plan_m=round(line.length,3),
                   timed_m=round(metres,3),first_chart_gps_m=chart[0,4],
                   race_vs_trace=fit(line,gps))
    return metres,at,height,results


def route(name,opt,lines,data,box,out,extra=None):
    axis, start, end = opt['axis'],opt['start'],opt['end']
    info = {}
    if axis=='GRSM':
        length,at,game_height,info = game()
    else:
        line = lines[axis]
        length = end-start if end is not None else line.length
        def at(t):
            return along(line,np.mod(t,line.length) if end is None else t)
    def station(d):
        return (d+start)%length if end is None else d+start
    def trace(d):
        return at(station(d))
    def ground(d):
        return sample(data,box,trace(d))
    def limits(d,span):
        a,b = d-span,d+span
        return (a,b) if end is None else (a.clip(0,length),b.clip(0,length))
    # The full plan distance includes the original vertices. 5 m sections
    # retain the actual end, each structure boundary and each anchor.
    controls = opt['anchors']+[v for a,b,_ in opt['structures'] for v in (a,b)]
    offsets = [((v-start)%length if end is None else v-start) for v in controls]
    d = np.unique(np.r_[np.arange(0,length,5.),offsets,length])
    assert d[0]==0 and d[-1]==length
    s = station(d)
    en = trace(d)
    a,b = limits(d,3.)
    vector = trace(b)-trace(a)
    direct = np.arctan2(vector[:,0],vector[:,1])
    right = np.column_stack((np.cos(direct),-np.sin(direct)))
    a,b = limits(d,10.)
    grade = (ground(b)-ground(a))*100/(b-a)
    radii = [-8,-4,-2,0,2,4,8]
    cross = np.array([sample(data,box,en+dist*right) for dist in radii]).T
    assert np.isfinite(cross).all() and np.isfinite(grade).all(), name
    raw = cross[:,3]
    flags = np.full(len(s),'',dtype=object)
    for lo,hi,label in opt['structures']:
        mask = (s>=lo)&(s<=hi)
        assert mask.any() and not flags[mask].any(), (name,label)
        flags[mask] = label
    if axis=='RFM':
        for x in [3533.7134,4755.7383,6540.7369]:
            flags[np.abs(s-x)<3] = "inferred join"
    contact = np.full(len(d),np.nan)
    if axis=='GRSM':
        contact[:] = game_height(d)
        flags[:] = "game chart"
    if name=='tunnel':
        mask = flags=='tunnel'
        contact[mask] = np.interp(s[mask],[9084,9278],ground(np.array([9084,9278])-start))
        flags[mask] = 'portal chord estimate'
    # A plan check at 1 m intervals is distinct from checking the tile envelope.
    every = np.r_[np.arange(0,length,1.),length]
    ground1 = ground(every)
    assert np.isfinite(ground1).all()
    if extra is not None:
        recent = sample(extra,box,trace(every))
        delta = recent-ground1
        info.update(new_valid_pct=round(float(np.isfinite(recent).mean()*100),2),
                    overlap_p95_abs_delta_m=round(float(np.nanpercentile(abs(delta),95)),3))
    if end is not None:
        assert start>=40 and end+100<=lines[axis].length
        for label,dist in [('grid',np.arange(-40.,1)),('runout',length+np.arange(101))]:
            pts = trace(dist)
            step = np.diff(pts,axis=0)
            heads = np.unwrap(np.arctan2(step[:,0],step[:,1]))
            info[label+'_swing_deg'] = round(float(np.ptp(heads)*180/math.pi),2)
            assert np.isfinite(ground(dist)).all()
    # Changes in angle over 40 m give a turning demand independent of speed.
    before,after = limits(d,20.)
    def bearing(v):
        return np.arctan2(v[:,0],v[:,1])
    bends = np.rad2deg(bearing(trace(after)-en)-bearing(en-trace(before)))
    bends = (bends+180)%360-180
    if end is not None:
        bends[(d<20)|(d>length-20)] = np.nan
    target = int(np.nanargmax(abs(bends)))
    # Flag steep terrain for inspection. This is a screening threshold,
    # never a rule for the racing grade. A 20 m window can straddle a deck.
    suspect = np.nonzero((abs(grade)>15) & (flags==''))[0]
    sections = []
    if len(suspect):
        for group in np.split(suspect,np.nonzero(np.diff(suspect)>1)[0]+1):
            peak = group[np.argmax(abs(grade[group]))]
            sections.append([round(float(s[group[0]]),2),round(float(s[group[-1]]),2),
                             round(float(s[peak]),2),round(float(grade[peak]),2)])
    info['inspect_axis'] = sections
    info.update(length_m=round(length,4),count=len(d),min_ground_m=round(float(raw.min()),2),
                max_ground_m=round(float(raw.max()),2),start_ground_m=round(float(raw[0]),2),
                finish_ground_m=round(float(raw[-1]),2),turn_local_m=round(float(d[target]),2),
                turn_deg=round(float(bends[target]),2),valid_one_m_samples=len(every))
    with (out/(name+'.csv')).open('w',newline='') as file:
        w = csv.writer(file,lineterminator='\n')
        w.writerow(['local_m','axis_m','E','N','H_ground','heading_deg','ground_grade_pct',
                    'turn40_deg','H_L8','H_L4','H_L2','H_R2','H_R4','H_R8','special','H_separate'])
        for i in range(len(d)):
            vals = [d[i],s[i],*en[i],raw[i],np.degrees(direct[i])%360,grade[i],bends[i],
                    *cross[i,[0,1,2,4,5,6]]]
            w.writerow([round(float(v),3) if np.isfinite(v) else '' for v in vals]+
                       [flags[i],round(float(contact[i]),3) if np.isfinite(contact[i]) else ''])
    return info


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache",type=Path)
    parser.add_argument("output",type=Path,help="new folder for the comparison")
    args = parser.parse_args()
    args.output.mkdir(parents=True,exist_ok=False)
    lines, gaps = read_lines()
    assert all(line.is_simple for key,line in lines.items() if key!='RFM')
    write_json(args.output/'fork-repair.json',compare_joins(lines['RFM'],gaps))
    for k, spec in NEAR['tiles'].items():
        raster(args.cache/'heights',k,spec,True)
    results = {}
    for key, members in SOURCES.items():
        extent = NEAR['windows'][key]
        ground = read_ground(args.cache,key,members)
        newer = read_ground(args.cache,key,[k[4:] for k in members]) if key=='ridge' else None
        for name,o in OPTIONS.items():
            if o['region']==key:
                results[name] = route(name,o,lines,ground,extent,args.output,newer)
                print(name,results[name])
        del ground,newer
    write_json(args.output / 'results.json',dict(joins=gaps,routes=results))


if __name__ == "__main__":
    main()

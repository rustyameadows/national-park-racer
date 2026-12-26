#!/usr/bin/env python3
"""Fit a provisional section every 5 m through the measured Linn Cove deck."""
import argparse
import csv
import gzip
from hashlib import sha256
from io import StringIO
import json
from pathlib import Path

import numpy as np
import pyproj
from scipy.spatial import cKDTree
from measure import HERE, NEAR, REGISTRY, SOURCES, along, read_ground, read_lines, sample, write_json
from restore import check, whole

TO_GRID = pyproj.Transformer.from_crs(6543,26917,always_xy=True)
FOOT = 1200/3937
EVIDENCE = HERE / "deck"
START, END = 12040, 12590


def to_grid(raw):
    e,n = TO_GRID.transform(raw[:,2]*.01,raw[:,3]*.01)
    return np.column_stack([e,n,raw[:,4]*(.01*FOOT)])


def extract(cache, folder, line):
    """Keep only class 14, in native coordinates and with zero-based file ordinals."""
    import laspy
    tree = cKDTree(along(line,np.arange(START,END+.01,.25)))
    saved = []
    for tile, (key,spec) in enumerate(sorted(REGISTRY['cloud'].items())):
        path = cache / 'cloud' / (key+'.laz')
        whole(path,spec,True)
        with laspy.open(path) as f:
            h = f.header
            check([c.to_epsg() for c in h.parse_crs().sub_crs_list]==[6543,6360], 'Unexpected CRS')
            check(np.all(h.scales==.01) and np.all(h.offsets==0),'Unexpected scales')
            offset = 0
            for points in f.chunk_iterator(500000):
                take = np.nonzero(np.array(points.classification)==14)[0]
                if len(take):
                    raw = np.column_stack([np.full(len(take),tile),take+offset,
                                           points.X[take],points.Y[take],points.Z[take]])
                    saved.append(raw[tree.query(to_grid(raw)[:,:2])[0]<35])
                offset += len(points)
            check(offset==spec['points'], key)
    raw = np.vstack(saved)
    stream = StringIO()
    np.savetxt(stream,raw,fmt="%d",delimiter=",",header="tile,ordinal,X,Y,Z",comments="")
    (folder/'returns.csv.gz').write_bytes(gzip.compress(stream.getvalue().encode(),mtime=0))
    return raw


def basis(line, s):
    a,b = along(line,[s-6,s+6])
    front = (b-a)/np.linalg.norm(b-a)
    return along(line,[s])[0],front,np.array([front[1],-front[0]])


def section(line, s, cloud, rank):
    origin, front, right = basis(line,s)
    xy = cloud[:,:2]-origin
    forward = xy @ front
    side = xy @ right
    mask = (abs(forward)<2.5) & (abs(side)<20)
    offset,y,h = side[mask],forward[mask],cloud[mask,2]
    if len(h)<200:
        return None
    # Hold out every fifth raw record before fitting or locating rail tops.
    test = rank[mask]%5==0
    left,rightmost = np.percentile(offset[~test],[1,99])
    if rightmost-left<9 or rightmost-left>16:
        return None
    center = .5*(left+rightmost)
    A = np.column_stack([np.ones(len(h)),offset,y])
    use = (abs(offset-center)<4.35) & ~test
    for _ in range(3):
        model = np.linalg.lstsq(A[use],h[use],rcond=None)[0]
        error = h-A@model
        use &= abs(error)<.14
    # The shoulders have returns at multiple heights. Take only the raised band.
    high = (error>.65) & (error<1.30) & ~test
    rails = [high & ((offset-center)*sign>4.4) for sign in [-1,1]]
    if any(m.sum()<10 for m in rails) or use.sum()<80:
        return None
    low_side, high_side = [float(np.median(offset[m])) for m in rails]
    center = (low_side+high_side)/2
    held = test & (abs(offset-center)<4.25)
    check(held.sum()>=20,f"Insufficient validation support at {s}")
    err = abs(error[held])
    width = high_side-low_side
    en = origin+right*center
    return dict(axis_m=int(s),E_m=en[0],N_m=en[1],right_m=center,
                H_fit_m=model[0]+model[1]*center,bank_pct=model[1]*100,
                left_rail_m=low_side,right_rail_m=high_side,rail_spacing_m=width,
                rail_rise_m=np.median(error[rails[0]|rails[1]]),
                points=len(h),fit=int(use.sum()),held=int(held.sum()),
                held_p95_m=np.quantile(err,.95),held_max_m=err.max())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output',type=Path,help='fresh output directory')
    parser.add_argument('--cache',type=Path,help='re-extract source points and ground from checked cache')
    a = parser.parse_args()
    a.output.mkdir(exist_ok=False,parents=True)
    line = read_lines()[0]['LNV']
    if a.cache:
        from restore import raster
        raw = extract(a.cache,a.output,line)
        for k in SOURCES['linn']:
            raster(a.cache/'heights',k,REGISTRY['near']['tiles'][k],True)
        ground = read_ground(a.cache,'linn',SOURCES['linn'])
    else:
        raw = np.loadtxt(EVIDENCE/'returns.csv.gz',skiprows=1,delimiter=',',dtype=np.int64)
        with (EVIDENCE/'sections.csv').open() as f:
            heights = {int(r['axis_m']):float(r['ground_m']) for r in csv.DictReader(f)}
    cloud = to_grid(raw)
    rows = []
    for s in range(START,END+1,5):
        r = section(line,s,cloud,raw[:,1])
        if r is None:
            continue
        if a.cache:
            en = np.array([[r['E_m'],r['N_m']]])
            h = float(sample(ground,NEAR['windows']['linn'],en)[0])
            check(np.isfinite(h),f"Ground missing at {s}")
            r['ground_m'] = round(h,3)
        else:
            r['ground_m'] = heights[s]
        r['above_ground_m'] = r['H_fit_m']-r['ground_m']
        rows.append({k:round(float(v),4) if not isinstance(v,int) else v for k,v in r.items()})
    check(len(rows)>50,"Recheck point selection")
    with (a.output/'sections.csv').open('w') as f:
        writer = csv.DictWriter(f,fieldnames=list(rows[0]),lineterminator='\n')
        writer.writeheader()
        writer.writerows(rows)
    values = dict(returns=len(raw),raw_sha256=sha256(raw.astype('<i8').tobytes()).hexdigest(),
                  sections=len(rows),first=rows[0]['axis_m'],last=rows[-1]['axis_m'],
                  held=sum(r['held'] for r in rows))
    for key in ['bank_pct','rail_spacing_m','above_ground_m','right_m','held_p95_m','held_max_m']:
        vals = np.array([r[key] for r in rows])
        values[key] = dict(min=float(vals.min()),median=round(float(np.median(vals)),4),
                           max=float(vals.max()),max_axis=rows[int(vals.argmax())]['axis_m'])
    write_json(a.output/'results.json',values)
    print(json.dumps(values,indent=2))


if __name__=='__main__':
    main()

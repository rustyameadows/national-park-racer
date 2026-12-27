"""Generate measurements, map paths and view tests from the checked-in survey."""
import argparse
import csv
from pathlib import Path

import numpy as np
from scipy.ndimage import gaussian_filter1d
import shapely as sh

from paths import HERE, PLANS, LL, TO, project, station, read, write
from alignment import OPTIONS, VISITS, fitted, raw, direction, normalise, clip, samples, heights
from observations import VIEWS
from cover import canopy
from landform import LAYERS, surface, observed

OFFSETS = [-14,-7,-3,0,3,7,14]


def number(x, digits=2):
    return round(float(x),digits) if np.isfinite(x) else None


def stats(x):
    return [number(v) for v in np.percentile(x,[0,50,95,100])]


def angle(a,b):
    return np.degrees(np.arccos(np.clip((normalise(a)*normalise(b)).sum(axis=-1),-1,1)))


def corners(features):
    result = {}
    for name, (key, ids) in PLANS.items():
        pts = [sh.get_coordinates(project(features[key+'/'+str(abs(i))]))[::1 if i > 0 else -1] for i in ids]
        joins = list(zip(pts,pts[1:]))
        if raw()[name].is_ring:
            joins += [(pts[-1],pts[0])]
        result[name] = [number(angle(a[-1]-a[-2],b[1]-b[0])) for a,b in joins]
    return result


def distance_check(a,b):
    # Segment distances, both directions. A discrete Hausdorff distance on
    # vertices alone misses the deviation between adjacent chord endpoints.
    def one(src,dst):
        d, p = station(src,1)
        gaps = sh.distance(sh.points(p),sh.simplify(dst,.01))
        i = np.argmax(gaps)
        return dict(gap_m=stats(gaps),worst_at_m=number(d[i]))
    return {'forward':one(a,b),'reverse':one(b,a)}


def bearing(v):
    return number(np.degrees(np.arctan2(v[0],v[1])) % 360)


def views(code):
    table = {}
    for name,key,station_m,target,offset,photo,note in VIEWS[code]:
        s, p = fitted(key)
        i = int(np.argmin(abs(s-station_m)))
        en = p[i]
        lonlat = LL.transform(*en)
        assert np.linalg.norm(np.subtract(TO.transform(*lonlat),en)) < .02
        h = heights(code,key,s[i:i+1],p[i:i+1])[0]
        b = np.array(target[:2])-en
        face = bearing(p[i+1]-p[i-1])
        aim = bearing(b)
        length = np.linalg.norm(b)
        th = (target[2] if target[2] is not None else surface(code,*target[:2])[0])+offset
        steps = np.linspace(0,1,round(length)+1)[2:-2]
        terrain = surface(code,*(en+steps[:,None]*b).T)
        eyes = {}
        for eye in [1.2,3.6]:
            line = (h+eye)*(1-steps)+th*steps
            clear = line-terrain
            slope = np.degrees(np.arctan2(terrain-(h+eye),steps*length))
            eyes[str(eye)] = dict(min_clearance_m=number(clear.min()),at_m=number(steps[clear.argmin()]*length),
                                  high_ground_deg=number(slope.max()),sight_deg=number(np.degrees(np.arctan2(th-h-eye,length))))
        table[name] = dict(key=key,station_m=station_m,position=[number(c) for c in (*en,h)],
                           lonlat=[number(c,7) for c in lonlat],target=[*target[:2],number(th)],
                           driver_deg=face,subject_deg=aim,turn_right_deg=number((aim-face+180)%360-180),
                           range_m=number(length),eyes=eyes,source=photo,interpretation=note)
    return table


def coverage(code,key,s,p):
    normal = direction(p,raw()[key].is_ring)[:,::-1]*[1,-1]
    xy = p[:,None,:]+np.array(OFFSETS)[None,:,None]*normal[:,None,:]
    center = OFFSETS.index(0)
    layers = {}
    for k in LAYERS[code]:
        valid = np.isfinite(observed(k,xy[:,:,0],xy[:,:,1]))
        layers[k] = [int(valid[:,center].sum()),int(valid.all(axis=1).sum())]
    matrix = surface(code,xy[:,:,0],xy[:,:,1])
    cover = canopy(code,xy[:,:,0],xy[:,:,1])
    grade = np.gradient(gaussian_filter1d(matrix[:,center],6),s)*100
    side = (matrix[:,4]-matrix[:,2])*(100/6)
    return dict(samples=len(s),covered=layers,ground_m=stats(matrix[:,center]),
                ground_grade_pct=stats(grade),crossfall_pct=stats(side)), matrix,grade,side,cover


def groups(code,key):
    r = clip(key)
    s,p = fitted(key)
    course = sh.LineString(p)
    assert r.is_simple and course.is_simple
    assert r.is_ring==course.is_ring
    h = heights(code,key,s,p)
    v = np.diff(p,axis=0)
    u = normalise(v)
    rad = np.linalg.norm((v[1:]+v[:-1])*.5,axis=1) / np.maximum(np.linalg.norm(np.diff(u,axis=0),axis=1),1.e-10)
    station_m,original = station(r,1.)
    cov,matrix,grade,side,cover = coverage(code,key,station_m,original)
    check = distance_check(r,course)
    d = np.unique(np.r_[np.arange(0,len(station_m),10),len(station_m)-1,np.argmin(grade),
                        np.argmax(grade),np.argmax(abs(side))])
    xs = []
    for i in d:
        row = [station_m[i],*original[i],*matrix[i],grade[i],side[i],np.interp(station_m[i],s,h),*cover[i,[0,3,-1]]]
        xs.append([key,*[number(a) for a in row]])
    return dict(used_m=number(r.length),fitted_plan_m=number(course.length),input_m=number(raw()[key].length),
                minimum_radius_m=number(rad.min()),radius_at_m=number(s[rad.argmin()+1]),
                fit=check,coverage=cov), xs


def line_map(code,opt):
    key, title, lo, end, kind, laps, start = opt
    hi = end or raw()[key].length
    d, plan = samples(key,lo,hi)
    ix = np.unique(np.r_[np.arange(0,len(d),max(3,int((hi-lo)/700))),len(d)-1])
    en = plan[ix]
    h = surface(code,*en.T)
    original = sh.get_coordinates(clip(key,lo,hi))
    return dict(key=key,title=title,mode=kind,laps=laps,grid=start,
                survey_m=number(hi-lo),fitted_m=number(sh.LineString(plan).length),
                original=np.round(original,2).tolist(),profile=np.round(np.c_[d[ix],en,h],2).tolist())


def run(dst):
    dst.mkdir(exist_ok=True,parents=True)
    features = {f['id']:f for f in read('data/features.geojson')['features']}
    lines, measured, marks, xsections = {},{},{},[]
    for code,names in VISITS.items():
        lines[code] = [line_map(code,o) for o in OPTIONS[code]]
        marks[code] = views(code)
        for key in names:
            measured[key], xs = groups(code,key)
            xsections.extend(xs)
        print(code,len(names),'paths,',len(marks[code]),'views',flush=True)
    # Compare independent records in both directions without trimming away
    # the mismatched eastern approach or the parking end.
    controls = {a+'-'+b:distance_check(raw()[a],raw()[b]) for a,b in
                [('garden','baycheck'),('approach','state220')]}
    f = project(features['akaIn16/38'])
    q = sh.LineString(fitted('falls')[1])
    assert f.contains(q)
    controls['park_margin_m'] = number(f.boundary.distance(q))
    pond = project(features['hilhyd12/1930343'])
    controls['pond_margin_m'] = number(pond.distance(sh.LineString(fitted('garden')[1])))
    controls['pond_shift'] = {}
    for k in [220,390,430,455]:
        d, p = fitted('garden')
        raw_pt = sh.get_coordinates(raw()['garden'].interpolate(k))[0]
        at = p[np.argmin(abs(d-k))]
        controls['pond_shift'][k] = dict(original_m=number(observed('bay',*raw_pt)[0]),
             corrected_m=number(observed('bay',*at)[0]),offset_EN_m=[number(c) for c in at-raw_pt])
    write(dst/'metrics.json',dict(paths=measured,join_angles_deg=corners(features),controls=controls))
    write(dst/'sightlines.json',marks)
    # Array-heavy profile data for the book. Coordinates are metres, never screen pixels.
    import json
    (dst/'options.json').write_text(json.dumps(lines,separators=(',',':'),ensure_ascii=False,allow_nan=False)+'\n')
    with (dst/'sections.csv').open('w',newline='') as out:
        w = csv.writer(out,lineterminator='\n')
        w.writerow(['path','source_m','east_m','north_m',*['ground_%+d_m'%d for d in OFFSETS],
                    'ground_grade_pct','crossfall_pct','initial_play_m','green_left14','green_centre','green_right14'])
        w.writerows(xsections)


if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('output',nargs='?',type=Path,default=HERE/'profiles')
    run(p.parse_args().output)

#!/usr/bin/env python3
"""Compare the packaged High Sierra races, terrain and guides with the study.

The tolerances measure transfer of the game fit. For source accuracy,
sightlines and raw survey offsets, use the fieldwork archive.
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import shapely as sh
import numpy as np
from scipy.spatial import cKDTree

GPU = Path(__file__).resolve().parents[2]
ROOT = GPU.parents[1]
STUDY = ROOT / 'geography/fieldwork/high-sierra'
BOOK = ROOT / 'game-guide/measurements/sierra-lines.json'
sys.path[:0] = [str(GPU), str(STUDY)]
from plan import survey, sectors
from assetio import read_block
from paths import AREA, LOCAL, ORIGINS as FIELD_ORIGINS, OUTER, PARKS, RACES

# Leave room for the highest peaks in signed 16-bit regional elevations.
ORIGINS={**FIELD_ORIGINS,'kin':[*FIELD_ORIGINS['kin'][:2],1730]}

def ensure(ok, message):
    if not ok:
        raise ValueError(message)

def read(path):
    return json.loads(path.read_bytes())

def sha(data):
    return hashlib.sha256(data).hexdigest()

PLAY=('SEQU','KICA','TIOG')
# Archived revision totals prevent a partial world from masquerading as a complete bake.
SIZES={'SEQU':(672,23,37739.77,82826,1),'KICA':(927,18,27999.32,69663,1),'TIOG':(1748,21,38448.12,101139,3)}

def verify_surface(folder, district):
    def array(record, dtype):
        return np.frombuffer(read_block(record, folder), dtype)
    sheet, = district['areas']
    terrain = district['geometry']
    inserts,count,length,contacts,bodies=SIZES[district['code']]
    zone = AREA[district['code']]
    x,z,X,Z = LOCAL[zone]
    left,top,right,bottom = OUTER[zone]
    size,height = (X-x)//16,(Z-z)//16
    ensure(sheet['pitch']==16 and sheet['bounds']==LOCAL[zone],zone+' grid')
    base = array(sheet['field'],'<u2').reshape(height+1,size+1,2)
    h = district['horizon']
    ensure([h[k] for k in ('x','z','heightUnit','rows','columns')]==
           [left,top,1/8,(bottom-top)//32+1,(right-left)//32+1],zone+' skyline frame')
    far = array(h['field'],'<u2').reshape(h['rows'],h['columns'])
    far = far[(z-top)//32:(Z-top)//32+1,(x-left)//32:(X-left)//32+1]
    y = base[::2,::2,0].astype(int)-32768
    far = (far.astype(int)-32768)*2
    ensure(np.array_equal(y[[0,-1]],far[[0,-1]]) and np.array_equal(y[:,[0,-1]],far[:,[0,-1]]),
           '16 m grid and 32 m backdrop meet at every common perimeter post')
    tiles = array(terrain['relief'],'<u2')
    side,rows = size//8,height//8
    index = tiles[:rows*side].reshape(rows,side).astype(int)-1
    n = index.max()+1
    ensure(n==inserts and np.array_equal(np.sort(index[index>=0]),np.arange(n)), 'missing or duplicate insert')
    dz, layers = tiles[index.size:].reshape(2,n,65,65)
    # Check copied shared posts, including the normally invisible sides of
    # each patch. Delta zero is the coarser triangular surface at that point.
    for j in (0,1):
        left,right=(index[:-1],index[1:]) if j==0 else (index[:,:-1],index[:,1:])
        both=(left>=0)&(right>=0)
        for field in (layers,dz):
            a,b=(field[:,-1,:],field[:,0,:]) if j==0 else (field[:,:,-1],field[:,:,0])
            ensure(np.array_equal(a[left[both]],b[right[both]]), '2 m seam or material discontinuity')
            if field is dz:
                ensure(not a[left[(left>=0)&(right<0)]].any() and not b[right[(right>=0)&(left<0)]].any(),
                       'exposed edge of an insert')
    for attr, tags in ((base[:,:,1],{0,80}), (layers,{0,4,80})):
        ensure((attr&31).max()<=27 and set(np.unique(attr>>8))==tags,zone+' occlusion or material tag')
    ensure(terrain['habitat']['size']==terrain['flanks']['size']==height*size*4 and
           terrain['canopy']['size']==512*512*4,zone+' habitat, skyline exposure and canopy')
    road = array(sheet['road'],'<f4').reshape(-1,8).astype(float)
    spans = np.linalg.norm(np.diff(road[:,[0,2]],axis=0),axis=1)[road[:-1,7]!=0]
    metres = float(spans.sum())
    ensure(np.isfinite(road).all() and (road[:,7]==0).sum()==count and road[-1,7]==0 and
           abs(metres-length)<.05 and spans.min()>.24 and spans.max()<.68,zone+' paths or continuity')
    ensure(terrain['solids']['size']==20*contacts and set(road[:,5])==({1,5} if zone=='seq' else {1,5,6}),zone+' surface contacts')
    ensure(len(district['banks'])==bodies,zone+' shores and structure contacts')
    print(f'{zone} • {n} inserts, {count} lanes, {metres:,.1f} m, {contacts:,} solids')
    beds = [road[road[:,5]>=5],road[road[:,5]==1]]
    return (*[cKDTree(r[:,[0,2]]) for r in beds],beds[0][:,4])


def verify_race(folder, district, plan, alignment, tree,widths):
    code = district['code']
    origin = ORIGINS[AREA[code]]
    race = district['race']
    info = race['profile']
    blob = read_block(race['trace'],folder)
    raw = np.frombuffer(blob,'<f4').reshape(-1,7)
    bank = np.frombuffer(read_block(race['bank'],folder),'<f4')
    ensure(info['stage'] and info['scale']==1.62 and info['origin']+[info['datum']]==origin and
           len(raw)==info['apron']+info['count']+1+info['after'] and len(bank)==len(raw) and
           np.isfinite(raw).all() and np.isfinite(bank).all() and np.abs(bank).max()<.23, code+' timing or bank')
    parts = info['sectors']
    ensure(len(parts)==len(sectors()[code]) and info['titles']==[label for _,label in sectors()[code]] and parts[0]==0 and
           np.all(np.diff([*parts,info['length']])>0), code+' sector order')
    run = raw[info['apron']:][:info['count']+1].astype(float)
    local = run[:,[0,2,1]]*[1,-1,1]/info['scale']
    route = local+origin
    station = np.r_[0,np.cumsum(np.linalg.norm(np.diff(route[:,:2],axis=0),axis=1))]
    survey = np.asarray(plan['profile'])
    # Arc length is sampled at 25 cm before retiming on grade. The
    # resulting chords shorten most in the tight switchbacks.
    tol=.10  # One fifth of one road sample over the whole stage.
    ensure(run[0,3]==0 and np.diff(run[:,3]).min()>0 and abs(station[-1]-info['length_gps'])<tol and
           abs(info['length_gps']-survey[-1,0])<.30 and np.diff(station).min()>.51 and
           np.diff(station).max()<.53 and np.max(abs(station-run[:,3]))<tol and
           np.max(abs(np.diff(route[:,2])/np.diff(station)))<.18,code+' distance, grade or direction')
    xy=local[:,:2]*[1,-1]
    gap,near=tree.query(xy)
    # The smoothed descent cuts three corners inside the driving surface.
    # Limit the exception to those vertices and keep the kart on pavement.
    metre=run[:,3]
    junction=(code=='KICA') & (((8402.<metre)&(metre<8419.)) |
                              ((9143.<metre)&(metre<9152.)) |
                              ((10918.<metre)&(metre<10926.)))
    ensure(np.all(gap<np.where(junction,2.51,.36)) and np.all(gap+1.5<widths[near]),
           f'{code} max centre offset {gap.max()} on Explore road')
    # Compare samples at the same fraction of the nominal course.
    p = np.asarray(alignment.coords)
    axis = np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    nominal = run[:,3]*(survey[-1,0]/run[-1,3])
    distance=nominal+plan['start']
    fit=np.column_stack([np.interp(distance,axis,col) for col in p.T])
    offset = np.linalg.norm(route[:,:2]-fit,axis=1).max()
    heights = np.interp(survey[:,0],nominal,route[:,2])
    difference=abs(heights-survey[:,4])
    change = difference.max()
    # At the paired approaches the exported path uses the drivable
    # carriageway plane instead of the preliminary 2 m wheel estimate.
    turns=(code=='KICA') & np.any(abs(survey[:,0,None]-[8420.,9140.,10920.])<1.,axis=1)
    ensure(np.all(difference<np.where(turns,.24,.03)),f'{code} surface change at {survey[difference.argmax(),0]}')
    # Retiming at 25 cm rounds inside corners. Compare longitudinal
    # error separately from distance to the nearest fitted segment.
    cross = float(np.max(sh.distance(alignment,sh.points(route[:,:2]))))
    # One tenth of an Explore segment sideways, one fifth along it.
    ensure(cross<.05 and offset<tol,
           f'{code} cross {cross:.3f} m, trajectory {offset:.3f} m or wheel estimate {change:.3f} m')
    print(f'{code} {station[-1]:.2f} m   max offset {offset:.3f} m   max wheel-height change {change:.3f} m')
    return dict(trace_sha256=sha(blob), fitted_m=round(float(station[-1]),2),
                cross_track_m=round(cross,3),max_offset_m=round(float(offset),3),wheel_delta_m=round(float(change),3),heights_m=heights.round(2).tolist())

def verify_trips(folder,district,roads,cameras):
    tree,path,widths=roads
    code=district['code']
    atlas=district['atlas']
    stops=atlas['stops']
    guides=atlas['guides']
    points=np.asarray([[s['x'],s['z']] for s in stops])
    views=np.asarray(cameras)
    count=17
    ensure([s['i'] for s in stops]==list(range(count)) and tree.query(points)[0].max()<.36 and
           views.shape==(20,7) and np.isfinite(views).all() and np.min(views[:,4])>0 and
           len(district['outpost']['sites'])==5 and len(atlas['landmarks'])==(16 if code=='TIOG' else 12), code+' stops, views or sites')
    x,z,X,Z=LOCAL[AREA[code]]
    indices=[s['i'] for s in stops if 'walk' in s]
    ensure(indices=={'SEQU':[1,2,3,4,5,7,8,10,11,12],
                     'KICA':[1,2,3,5,6,7,8,9,10,11],
                     'TIOG':[1,2,3,5,6,7,9,10,11,12]}[code],
           code+' paired starts')
    for i in indices:
        walk=stops[i]['walk']
        pullouts={'SEQU':[5,10],'KICA':[5,7,8,9,10,11],'TIOG':[1,12]}
        lane=tree if i in pullouts.get(code,[]) else path
        ensure(lane.query([walk['x'],walk['z']])[0]<.36,code+' walk off path')
    ensure(atlas['bounds']==[x,z,X-x,Z-z] and atlas['paper']['step']==16 and
           atlas['paper']['indices']['size']==(X-x)*(Z-z)//256 and
           len(atlas['lines'])==SIZES[code][1]+2 and
           sum(a['kind']==6 for a in atlas['lines'])==1,code+' Fieldbook extent')
    data=read_block(district['guides'],folder)
    ensure(sha(data)==atlas['sha256'] and [g['stop'] for g in guides]==list(range(count-4,count)),code+' guide digest')
    route=np.frombuffer(data,'<f4').reshape(-1,4).astype(float)
    clearance,near=tree.query(route[:,:2])
    ensure(np.isfinite(route).all() and clearance.max()<.91 and
           np.all(clearance+.84<widths[near]) and
           np.all((route[:,3]>0)&(route[:,3]<=12)),code+' guided road position or speed')
    end=0
    for g in guides:
        i=g['stop']
        ensure(stops[i]['mode']=='drive' and stops[i]['name']==g['title'] and g['first']==end,code+' guide entry')
        v=route[end:end+g['count']]
        end+=g['count']
        ensure(np.linalg.norm(v[0,:2]-points[i])<.01 and v[0,2]==0 and v[-1,2]==g['span'] and
               np.diff(v[:,2]).min()>0 and np.diff(v[:,2]).max()<.43 and
               np.linalg.norm(np.diff(v[:,:2],axis=0),axis=1).max()<.43,code+' '+g['title'])
    ensure(end==len(route),code+' trailing guide samples')
    print(f'{code} • {count} stops + {len(indices)} on foot, {end:,} guided positions')

def verify_sightlines():
    # A changed Watch rail needs a fresh pass through the tree and prop masks.
    from optics import CUTS, FINISH

    def render(start, end, eye, final, target, lens, fixed=False):
        def xyz(vector):
            return 'SIMD3('+','.join(map(str,vector))+')'
        fields = [str(start),str(end),xyz(eye),xyz(final),xyz(target),str(lens)]
        if fixed:
            fields.append('fixed:true')
        return 'Rail('+','.join(fields)+')'

    source = ''.join((ROOT/'apple/Parkbound/RaceSession.swift').read_text().split())
    for code in PLAY:
        rails = ','.join(render(*r) for r in CUTS[code])
        ensure(f'"{code}":[{rails}]' in source,code+' Watch geometry differs from optics.py')
        view = render(1.36,3.07,*FINISH[code])
        ensure(f'"{code}":{view}' in source,code+' arrival differs from optics.py')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundles',type=Path,default=GPU/'bundles')
    parser.add_argument('--write',action='store_true',help='Update the measured elevation overlays for the Game Guide')
    args=parser.parse_args()
    verify_sightlines()
    options=(STUDY/'profiles/options.json').read_bytes()
    plans=json.loads(options)
    cameras=read(Path(__file__).with_name('cameras.json'))
    lines=survey()
    courses={};plates={};trees={}
    for code in PLAY:
        d=read(args.bundles/(code+'-ridge.json'))
        zone=AREA[code]
        choice=plans[code][0]
        ensure(d['code']==code and d['utm']==ORIGINS[zone] and len(plans[code])>=3
               and d['park']==PARKS[code],code+' identity')
        if zone not in plates:
            plates[zone]=d
            trees[zone]=verify_surface(args.bundles,d)
        for key in ('areas','geometry','horizon','banks'):
            ensure(plates[zone][key]==d[key],code+' chart must use the same '+key)
        roads=trees[zone]
        result=verify_race(args.bundles,d,choice,lines[choice['key']],roads[0],roads[2])
        courses[RACES[code]]=result
        verify_trips(args.bundles,d,roads,cameras[code])
    report=dict(options_sha256=sha(options),courses=courses)
    if args.write:
        BOOK.write_text(json.dumps(report,separators=(',',':'),allow_nan=False)+'\n')
    ensure(read(BOOK)==report,'Review elevation changes before updating the Game Guide with --write')
    print('PASS • Three races, 51 arrivals, 30 walking starts, 12 drives and Game Guide profiles.')

if __name__=='__main__':
    main()

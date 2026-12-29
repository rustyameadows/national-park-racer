#!/usr/bin/env python3
"""Check the released Texas terrain, timing, arrivals and guide paths against the study.

The tolerance here measures transfer of the authored fit, not the precision of the
government survey. Check raw imagery, offsets and sightlines in the field archive.
"""
import argparse
import hashlib
import json
import sys
from pathlib import Path

import numpy as np
from scipy.spatial import cKDTree

GPU = Path(__file__).resolve().parents[2]
ROOT = GPU.parents[1]
STUDY = ROOT / 'geography/fieldwork/big-bend'
BOOK = ROOT / 'game-guide/measurements/bend-lines.json'
sys.path[:0] = [str(GPU), str(STUDY)]
from alignment import fitted
from assetio import read_block
from paths import ORIGIN, PLAY

def ensure(ok, message):
    if not ok:
        raise ValueError(message)

def read(path):
    return json.loads(path.read_bytes())

def sha(data):
    return hashlib.sha256(data).hexdigest()

def verify_surface(folder, district):
    def array(record, dtype):
        return np.frombuffer(read_block(record, folder), dtype)
    sheet, = district['areas']
    terrain = district['geometry']
    ensure(sheet['pitch']==16 and sheet['bounds']==[-36864,-16384,36864,16384], 'Texas sheet')
    base = array(sheet['field'], '<u2').reshape(2049,4609,2)
    h = district['horizon']
    ensure([h[k] for k in ('x','z','heightUnit','rows','columns')]==[-65536,-45056,1/16,2817,4097], 'skyline frame')
    far = array(h['field'], '<u2').reshape(2817,4097)[896:1921,896:3201]
    y = base[::2,::2,0]
    ensure(np.array_equal(y[[0,-1]],far[[0,-1]]) and np.array_equal(y[:,[0,-1]],far[:,[0,-1]]),
           '16 m grid and 32 m backdrop meet at every common perimeter post')
    tiles = array(terrain['relief'],'<u2')
    index = tiles[:256*576].reshape(256,576).astype(int)-1
    n = index.max()+1
    ensure(n==4023 and np.array_equal(np.sort(index[index>=0]),np.arange(n)), 'missing or duplicate insert')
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
    for attr, tags in ((base[:,:,1],{0,70,80}),(layers,{0,4,70,80})):
        ensure((attr&31).max()<=27 and set(np.unique(attr>>8))==tags, 'occlusion wrap or material tag')
    ensure(terrain['habitat']['size']==4608*2048*4 and terrain['canopy']['size']==512*512*4,
           'cover textures')
    road = array(sheet['road'],'<f4').reshape(-1,8).astype(float)
    forward = road[:-1,7]!=0
    spans = np.linalg.norm(np.diff(road[:,[0,2]],axis=0),axis=1)[forward]
    metres = float(spans.sum())
    ensure(np.isfinite(road).all() and (road[:,7]==0).sum()==43 and road[-1,7]==0 and
           180500<metres<180520 and spans.min()>0 and spans.max()<.51, 'lane extent or continuity')
    for tag, length in [(1,41),(2,93)]:
        v = road[road[:,6]==tag,:3]
        ensure(abs(np.linalg.norm(v[-1,[0,2]]-v[0,[0,2]])-length)<1, 'bridge or tunnel length')
    print(f'{n} inset sheets, 43 roads and paths, {metres:,.1f} m, {len(road):,} contact samples')
    return cKDTree(road[:,[0,2]])

def verify_race(folder, district, plan, alignment, tree):
    code = district['code']
    race = district['race']
    info = race['profile']
    blob = read_block(race['trace'],folder)
    raw = np.frombuffer(blob,'<f4').reshape(-1,7)
    bank = np.frombuffer(read_block(race['bank'],folder),'<f4')
    ensure(info['stage'] and info['scale']==1.62 and info['origin']+[info['datum']]==ORIGIN and
           len(raw)==info['apron']+info['count']+1+info['after'] and len(bank)==len(raw) and
           np.isfinite(raw).all() and np.isfinite(bank).all(), code+' timing or bank')
    sectors = info['sectors']
    ensure(len(sectors)==len(info['titles'])==(6 if code=='ROSS' else 7) and sectors[0]==0 and
           np.all(np.diff([*sectors,info['length']])>0), code+' sector order')
    run = raw[info['apron']:][:info['count']+1].astype(float)
    local = run[:,[0,2,1]]*[1,-1,1]/info['scale']
    route = local+ORIGIN
    station = np.r_[0,np.cumsum(np.linalg.norm(np.diff(route[:,:2],axis=0),axis=1))]
    survey = np.asarray(plan['profile'])
    ensure(run[0,3]==0 and np.diff(run[:,3]).min()>0 and abs(station[-1]-info['length_gps'])<.035 and
           abs(info['length_gps']-survey[-1,0])<.13 and np.diff(station).min()>.51 and
           np.diff(station).max()<.54 and abs(np.diff(route[:,2])/np.diff(station)).max()<.175,
           code+' distance, grade or direction')
    ensure(tree.query(local[:,:2]*[1,-1])[0].max()<.26, code+' race is off the Explore road')
    # Compare every timing sample in order against the dense fitted road.
    # Drawing chords through the 20 m height stations cuts across hairpins.
    p = np.asarray(alignment.coords)
    axis = np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    nominal = station*(survey[-1,0]/station[-1])
    fit = np.column_stack([np.interp(nominal+plan['start'],axis,col) for col in p.T])
    offset = np.linalg.norm(route[:,:2]-fit,axis=1).max()
    heights = np.interp(survey[:,0],nominal,route[:,2])
    change = abs(heights-survey[:,4]).max()
    ensure(offset<.10 and change<.32, code+' route moved away from selected fit or wheel estimate')
    if code=='ELEN':
        ensure(4.2<(heights-survey[:,3]).max()<4.5, 'retain clearance above the bed')
    print(f'{code} {station[-1]:.2f} m   max offset {offset:.3f} m   max wheel-height change {change:.3f} m')
    return dict(trace_sha256=sha(blob), fitted_m=round(float(station[-1]),2),
                max_offset_m=round(float(offset),3),heights_m=heights.round(2).tolist())

def verify_trips(folder,district,tree,cameras):
    code=district['code']
    atlas=district['atlas']
    stops=atlas['stops']
    guides=atlas['guides']
    points=np.asarray([[s['x'],s['z']] for s in stops])
    views=np.asarray(cameras)
    ensure([s['i'] for s in stops]==list(range(15)) and tree.query(points)[0].max()<.26 and
           views.shape==(16,7) and np.isfinite(views).all() and np.min(views[:,4])>0 and
           len(district['outpost']['sites'])==5 and len(atlas['landmarks'])==9, code+' stops, views or sites')
    ensure(atlas['bounds']==[-36864,-16384,73728,32768] and atlas['paper']['step']==16 and
           atlas['paper']['indices']['size']==4608*2048 and len(atlas['lines'])==48 and
           sum(a['kind']==6 for a in atlas['lines'])==4, code+' Fieldbook extent')
    data=read_block(district['guides'],folder)
    ensure(sha(data)==atlas['sha256'] and [g['stop'] for g in guides]==[11,12,13,14],code+' guide digest')
    route=np.frombuffer(data,'<f4').reshape(-1,4).astype(float)
    ensure(np.isfinite(route).all() and tree.query(route[:,:2])[0].max()<.85 and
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
    return v[:,:2].copy()

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundles',type=Path,default=GPU/'bundles')
    parser.add_argument('--write',action='store_true',help='Update the measured elevation overlays for the Game Guide')
    args=parser.parse_args()
    options=(STUDY/'profiles/options.json').read_bytes()
    plans=json.loads(options)
    cameras=read(Path(__file__).with_name('cameras.json'))
    lines=fitted()
    shared=None
    courses,drives={},{}
    for code in PLAY:
        d=read(args.bundles/(code+'-ridge.json'))
        ensure(d['code']==code and d['utm']==ORIGIN and len(plans[code])==3 and
               d['park']=='Big Bend National Park', code+' identity')
        signature=[d[k] for k in ('geometry','areas','horizon')]+[d['atlas'][k] for k in ('lines','paper','ridges')]
        if shared is None:
            shared=signature
            tree=verify_surface(args.bundles,d)
        ensure(shared==signature,code+' must use the same regional terrain, contacts and map')
        choice=plans[code][0]
        courses[code]=verify_race(args.bundles,d,choice,lines[choice['key']],tree)
        drives[code]=verify_trips(args.bundles,d,tree,cameras[code])
    ensure(len(drives['BOQU'])>250000 and np.array_equal(drives['BOQU'],drives['ELEN'][::-1]),
           'the canyon drives must traverse the same 106.8 km in reverse')
    report=dict(options_sha256=sha(options),courses=courses)
    if args.write:
        BOOK.write_text(json.dumps(report,separators=(',',':'),allow_nan=False)+'\n')
    ensure(read(BOOK)==report,'Check the elevation changes before updating the Game Guide with --write')
    print('PASS • Four race traces, 60 arrivals, 16 drives, opposing canyon routes and Game Guide profiles.')

if __name__=='__main__':
    main()

#!/usr/bin/env python3
"""Compare the packaged Canyon Country races, terrain and guides with the study.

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
STUDY = ROOT / 'geography/fieldwork/canyon-country'
BOOK = ROOT / 'game-guide/measurements/country-lines.json'
sys.path[:0] = [str(GPU), str(STUDY)]
from plan import survey, sectors
from assetio import read_block
from paths import AREA, LOCAL, ORIGINS, OUTER, PARKS, PLAY, RACES

def ensure(ok, message):
    if not ok:
        raise ValueError(message)

def read(path):
    return json.loads(path.read_bytes())

def sha(data):
    return hashlib.sha256(data).hexdigest()

def verify_finishes(array, terrain):
    # Material 6 uses three vertices across the skirt. The encoded distance
    # must survive export, including where a pullout widens the gravel.
    vertices=array(terrain['v'],'u1').reshape(-1,32)
    edges=vertices[vertices[:,28]==6,19].reshape(-1,3)
    paved=(edges==255).all(axis=1)
    gravel=(edges==[0,60,128]).all(axis=1)
    ensure(paved.any() and gravel.any() and (paved|gravel).all(),'Invalid shoulder distance')
    # The loose stone uses two levels with a shared 95 m switch. Check the
    # actual end faces of each mesh, independent of instance count or order.
    rows=array(terrain['rows'],'<f4').reshape(-1,13)
    faces=array(terrain['i'],'<u4')
    seen=set()
    for near,far in [(0,95),(95,311)]:
        candidates=rows[(rows[:,11]==near)&(rows[:,12]==far)]
        for start,count in np.unique(candidates[:,:2].astype(int),axis=0):
            ids=faces[start:start+count].reshape(-1,3)
            if vertices[ids[0,0],28]!=18: continue
            crown=vertices[ids[-1,0]]
            ensure(crown[13]==127 and crown[28]==18,'Missing stone cap')
            top=ids[ids[:,0]==ids[-1,0]]
            ensure(len(top)>=3 and (top[:-1,1]==top[1:,2]).all(),'Open cap')
            points=vertices[top,:12].copy().view('<f4')
            up=np.cross(points[:,1]-points[:,0],points[:,2]-points[:,0])[:,1]
            ensure((up>0).all() and np.allclose(points[0,2],points[-1,1]),'Bad cap winding or seam')
            seen.add(near)
    ensure(seen=={0,95},'Need closed stones at both distances')


def verify_surface(folder, district):
    def array(record, dtype):
        return np.frombuffer(read_block(record, folder), dtype)
    sheet, = district['areas']
    terrain = district['geometry']
    verify_finishes(array, terrain)
    zone = AREA[district['code']]
    x,z,X,Z = LOCAL[zone]
    left,top,right,bottom = OUTER[zone]
    size,height = (X-x)//16,(Z-z)//16
    ensure(sheet['pitch']==16 and sheet['bounds']==LOCAL[zone],zone+' grid')
    base = array(sheet['field'],'<u2').reshape(height+1,size+1,2)
    h = district['horizon']
    ensure([h[k] for k in ('x','z','heightUnit','rows','columns')]==
           [left,top,1/16,(bottom-top)//32+1,(right-left)//32+1],zone+' skyline frame')
    far = array(h['field'],'<u2').reshape(h['rows'],h['columns'])
    far = far[(z-top)//32:(Z-top)//32+1,(x-left)//32:(X-left)//32+1]
    y = base[::2,::2,0]
    ensure(np.array_equal(y[[0,-1]],far[[0,-1]]) and np.array_equal(y[:,[0,-1]],far[:,[0,-1]]),
           '16 m grid and 32 m backdrop meet at every common perimeter post')
    tiles = array(terrain['relief'],'<u2')
    side,rows = size//8,height//8
    index = tiles[:rows*side].reshape(rows,side).astype(int)-1
    n = index.max()+1
    ensure(n==6723 and np.array_equal(np.sort(index[index>=0]),np.arange(n)), 'missing or duplicate insert')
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
           terrain['ledges']['size']==4096*2048*4 and terrain['canopy']['size']==512*512*4,zone+' habitat, skyline exposure and canopy')
    road = array(sheet['road'],'<f4').reshape(-1,8).astype(float)
    spans = np.linalg.norm(np.diff(road[:,[0,2]],axis=0),axis=1)[road[:-1,7]!=0]
    metres = float(spans.sum())
    count,length,contacts = 30,135765.925,166232
    ensure(np.isfinite(road).all() and (road[:,7]==0).sum()==count and road[-1,7]==0 and
           abs(metres-length)<.05 and spans.min()>.24 and spans.max()<.51,zone+' paths or continuity')
    ensure(terrain['solids']['size']==20*contacts and set(road[:,5])=={1,5,6},zone+' surface contacts')
    mesh=district['banks']
    ensure(len(mesh)==236 and sum(t[2]==42 for t in mesh)==233 and sum(t[2]==18 for t in mesh)==3,
           'Shared San Juan and three bridge contacts')
    print(f'{zone} • {n} inserts, {count} lanes, {metres:,.1f} m, {contacts:,} solids')
    beds = [road[road[:,5]>=5],road[road[:,5]==1]]
    return tuple(cKDTree(r[:,[0,2]]) for r in beds)


def verify_race(folder, district, plan, alignment, tree):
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
    ensure(len(parts)==(8 if code=='GOOS' else 10) and info['titles']==[label for _,label in sectors()[code]] and parts[0]==0 and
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
    gap = tree.query(local[:,:2]*[1,-1])[0]
    ensure(np.all(gap<.26),code+' race is off the Explore road')
    # Compare samples at the same fraction of the nominal course.
    p = np.asarray(alignment.coords)
    axis = np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    nominal = run[:,3]*(survey[-1,0]/run[-1,3])
    fit = np.column_stack([np.interp(nominal+plan['start'],axis,col) for col in p.T])
    offset = np.linalg.norm(route[:,:2]-fit,axis=1).max()
    heights = np.interp(survey[:,0],nominal,route[:,2])
    change = abs(heights-survey[:,4]).max()
    # Retiming at 25 cm rounds inside corners. Compare longitudinal
    # error separately from distance to the nearest fitted segment.
    cross = float(np.max(sh.distance(alignment,sh.points(route[:,:2]))))
    # One tenth of an Explore segment sideways, one fifth along it.
    ensure(cross<.05 and offset<tol and change<.03,
           f'{code} cross {cross:.3f} m, trajectory {offset:.3f} m or wheel estimate {change:.3f} m')
    print(f'{code} {station[-1]:.2f} m   max offset {offset:.3f} m   max wheel-height change {change:.3f} m')
    return dict(trace_sha256=sha(blob), fitted_m=round(float(station[-1]),2),
                cross_track_m=round(cross,3),max_offset_m=round(float(offset),3),heights_m=heights.round(2).tolist())

def verify_trips(folder,district,roads,cameras):
    tree,path=roads
    code=district['code']
    atlas=district['atlas']
    stops=atlas['stops']
    guides=atlas['guides']
    points=np.asarray([[s['x'],s['z']] for s in stops])
    views=np.asarray(cameras)
    count=17
    ensure([s['i'] for s in stops]==list(range(count)) and tree.query(points)[0].max()<.26 and
           views.shape==((20 if code=='NABR' else 19),7) and np.isfinite(views).all() and np.min(views[:,4])>0 and
           len(district['outpost']['sites'])==5 and len(atlas['landmarks'])==16, code+' stops, views or sites')
    x,z,X,Z=LOCAL[AREA[code]]
    indices=[s['i'] for s in stops if 'walk' in s]
    ensure(indices=={'GOOS':[0,1,2,6,7,8,9,10,11],'VALL':[0,1,2,3,5,6,7,8,9,11,12],
                     'MOKI':[0,1,3,4,5,6,7,8,9,11],'NABR':[0,1,2,3,5,6,8,9,10,11]}[code],
           code+' paired starts')
    for i in indices:
        walk=stops[i]['walk']
        pullouts={'GOOS':[6,7,8,9,10,11], 'VALL':indices, 'MOKI':[0,1,3,4,5,6,7,8,9], 'NABR':[1,3]}
        lane=tree if i in pullouts.get(code,[]) else path
        ensure(lane.query([walk['x'],walk['z']])[0]<.26,code+' walk off path')
    ensure(atlas['bounds']==[x,z,X-x,Z-z] and atlas['paper']['step']==16 and
           atlas['paper']['indices']['size']==(X-x)*(Z-z)//256 and
           len(atlas['lines'])==32 and
           sum(a['kind']==6 for a in atlas['lines'])==1,code+' Fieldbook extent')
    data=read_block(district['guides'],folder)
    ensure(sha(data)==atlas['sha256'] and [g['stop'] for g in guides]==list(range(count-4,count)),code+' guide digest')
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
    print(f'{code} • {count} stops + {len(indices)} on foot, {end:,} guided positions')

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--bundles',type=Path,default=GPU/'bundles')
    parser.add_argument('--write',action='store_true',help='Update the measured elevation overlays for the Game Guide')
    args=parser.parse_args()
    options=(STUDY/'profiles/options.json').read_bytes()
    plans=json.loads(options)
    cameras=read(Path(__file__).with_name('cameras.json'))
    lines=survey()
    courses={};plates={};trees={}
    for code in PLAY:
        d=read(args.bundles/(code+'-ridge.json'))
        zone=AREA[code]
        choice=plans[code][0]
        ensure(d['code']==code and d['utm']==ORIGINS[zone] and len(plans[code])==3
               and d['park']==PARKS[code],code+' identity')
        if zone not in plates:
            plates[zone]=d
            trees[zone]=verify_surface(args.bundles,d)
        for key in ('areas','geometry','horizon','banks'):
            ensure(plates[zone][key]==d[key],code+' chart must use the same '+key)
        roads=trees[zone]
        result=verify_race(args.bundles,d,choice,lines[choice['key']],roads[0])
        courses[RACES[code]]=result
        verify_trips(args.bundles,d,roads,cameras[code])
    report=dict(options_sha256=sha(options),courses=courses)
    if args.write:
        BOOK.write_text(json.dumps(report,separators=(',',':'),allow_nan=False)+'\n')
    ensure(read(BOOK)==report,'Review elevation changes before updating the Game Guide with --write')
    print('PASS • Four races, 68 arrivals, 40 walking starts, 16 drives and Game Guide profiles.')

if __name__=='__main__':
    main()

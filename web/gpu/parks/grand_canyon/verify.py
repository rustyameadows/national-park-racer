#!/usr/bin/env python3
"""Check the released Grand Canyon Country, timing, arrivals and guide paths against the study.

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
STUDY = ROOT / 'geography/fieldwork/grand-canyon-country'
BOOK = ROOT / 'game-guide/measurements/canyon-lines.json'
sys.path[:0] = [str(GPU), str(STUDY)]
from plan import survey
from assetio import read_block
from paths import AREA, LOCAL, ORIGINS, OUTER, PARKS, PLAY, RACES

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
    zone = AREA[district['code']]
    x,z,X,Z = LOCAL[zone]
    left,top,right,bottom = OUTER[zone]
    size = (X-x)//16
    ensure(sheet['pitch']==16 and sheet['bounds']==LOCAL[zone] and X-x==Z-z,zone+' grid')
    base = array(sheet['field'],'<u2').reshape(size+1,size+1,2)
    h = district['horizon']
    ensure([h[k] for k in ('x','z','heightUnit','rows','columns')]==
           [left,top,1/16,(bottom-top)//32+1,(right-left)//32+1],zone+' skyline frame')
    far = array(h['field'],'<u2').reshape(h['rows'],h['columns'])
    far = far[(z-top)//32:(Z-top)//32+1,(x-left)//32:(X-left)//32+1]
    y = base[::2,::2,0]
    ensure(np.array_equal(y[[0,-1]],far[[0,-1]]) and np.array_equal(y[:,[0,-1]],far[:,[0,-1]]),
           '16 m grid and 32 m backdrop meet at every common perimeter post')
    tiles = array(terrain['relief'],'<u2')
    side = size//8
    index = tiles[:side*side].reshape(side,side).astype(int)-1
    n = index.max()+1
    ensure(n=={'walnut':251,'loop':1838,'rim':1285}[zone] and np.array_equal(np.sort(index[index>=0]),np.arange(n)), 'missing or duplicate insert')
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
    for attr, tags in ((base[:,:,1],{0,80} if zone=='rim' else {0}), (layers,{0,4})):
        ensure((attr&31).max()<=27 and set(np.unique(attr>>8))==tags,zone+' occlusion or material tag')
    ensure(terrain['habitat']['size']==terrain['flanks']['size']==size*size*4 and
           terrain['canopy']['size']==512*512*4,zone+' habitat, skyline exposure and canopy')
    if zone=='walnut':
        # A tight frame around the visitor ledges, distinct from the 16 m
        # vegetation grid. Check both the falloff and the recesses.
        shade=array(terrain['habitat'],'u1').reshape(size,size,4)[:,:,3]
        ensure(size==1024 and 225<=shade.max()<=235 and np.count_nonzero(shade==0)>360000,
               'Walnut contact map needs clear ground and sheltered beds')
        ensure(np.count_nonzero((shade>0)&(shade<90))>175000 and
               np.count_nonzero(shade[300:800,300:700]>48)>101000,
               'Walnut contact map needs a soft edge and a wooded inner rim')
    if zone=='rim':
        # The river cannot grow to the pitch of the distant triangles.
        # Compare all texel centres to the polygons, independently of the
        # point-to-segment implementation and of the 16 m terrain wet tag.
        from rasterio.features import rasterize
        from rasterio.transform import from_origin
        from paths import features,NAMES
        east,north,_=ORIGINS[zone]
        hydro=features()
        grid=from_origin(east+x,north-z,16,16)
        surveyed=rasterize([(hydro[key],1) for key in NAMES['river']],(size,size),transform=grid,dtype='uint8')
        banks=array(terrain['habitat'],'u1').reshape(size,size,4)[:,:,3]
        ensure(np.array_equal(banks>=128,surveyed) and surveyed.sum()==21725,'Colorado banks')
        ensure(np.count_nonzero((banks>0)&(banks<255))>30000,'Colorado needs a continuous bank distance')
    road = array(sheet['road'],'<f4').reshape(-1,8).astype(float)
    spans = np.linalg.norm(np.diff(road[:,[0,2]],axis=0),axis=1)[road[:-1,7]!=0]
    metres = float(spans.sum())
    count,length,contacts = {'walnut':(4,5819.59,58516),'loop':(8,56813.13,87534),
                             'rim':(15,38480.80,170645)}[zone]
    ensure(np.isfinite(road).all() and (road[:,7]==0).sum()==count and road[-1,7]==0 and
           abs(metres-length)<.05 and spans.min()>.30 and spans.max()<.51,zone+' paths or continuity')
    ensure(terrain['solids']['size']==20*contacts and set(road[:,5])=={1,5},zone+' surface contacts')
    print(f'{zone} • {n} inserts, {count} lanes, {metres:,.1f} m, {contacts:,} solids')
    return tuple(cKDTree(road[road[:,5]==t][:,[0,2]]) for t in (5,1))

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
           np.isfinite(raw).all() and np.isfinite(bank).all(), code+' timing or bank')
    sectors = info['sectors']
    ensure(len(sectors)==len(info['titles'])==7 and sectors[0]==0 and
           np.all(np.diff([*sectors,info['length']])>0), code+' sector order')
    run = raw[info['apron']:][:info['count']+1].astype(float)
    local = run[:,[0,2,1]]*[1,-1,1]/info['scale']
    route = local+origin
    station = np.r_[0,np.cumsum(np.linalg.norm(np.diff(route[:,:2],axis=0),axis=1))]
    survey = np.asarray(plan['profile'])
    ensure(run[0,3]==0 and np.diff(run[:,3]).min()>0 and abs(station[-1]-info['length_gps'])<.035 and
           abs(info['length_gps']-survey[-1,0])<.13 and np.diff(station).min()>.51 and
           np.diff(station).max()<.54 and abs(np.diff(route[:,2])/np.diff(station)).max()<.175,
           code+' distance, grade or direction')
    gap = tree.query(local[:,:2]*[1,-1])[0]
    limit = np.full(len(gap),.26)
    if code=='GRCA':
        # The published approach eases two junctions. Even at the apex
        # the kart centre stays at least one metre inside the narrowest
        # 3.49 m half-width. Compare to the timer alignment below too.
        limit[abs(station-6802)<17]=2.32
        limit[abs(station-7725)<8]=.66
    ensure(np.all(gap<limit),code+' race is off the Explore road')
    # Compare every timing sample in order against the dense fitted road.
    # Drawing chords through the 20 m height stations cuts across hairpins.
    p = np.asarray(alignment.coords)
    axis = np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))]
    nominal = station*(survey[-1,0]/station[-1])
    fit = np.column_stack([np.interp(nominal+plan['start'],axis,col) for col in p.T])
    offset = np.linalg.norm(route[:,:2]-fit,axis=1).max()
    heights = np.interp(survey[:,0],nominal,route[:,2])
    change = abs(heights-survey[:,4]).max()
    ensure(offset<.10 and change<.32, f'{code} trajectory {offset:.3f} m or wheel estimate {change:.3f} m')
    print(f'{code} {station[-1]:.2f} m   max offset {offset:.3f} m   max wheel-height change {change:.3f} m')
    return dict(trace_sha256=sha(blob), fitted_m=round(float(station[-1]),2),
                max_offset_m=round(float(offset),3),heights_m=heights.round(2).tolist())

def verify_outcrop(folder,district,draws,vertex,index):
    """Check the placed summit against the laser and its profile against np45."""
    guide=read(STUDY/'profiles/duck.json')
    e,n,h=read(STUDY/guide['register'])['capEastingNorthingHeight']
    x,z,y=district['utm']
    objects=np.frombuffer(read_block(district['geometry']['objects'],folder),'<f4').reshape(-1,16)
    mid,top=guide['cap']
    scale=(guide['shelfY']-top)/(h-guide['shelfElevation'])
    camera,shot=guide['camera']
    viewpoint=read(Path(__file__).with_name('cameras.json'))[camera][shot]
    ray=np.subtract(viewpoint[2:4],viewpoint[:2])
    for near,far in ((0,345),(345,1831)):
        row,=draws[(draws[:,11]==near)&(draws[:,12]==far)]
        start,count,offset,copies=row[:4].astype(int)
        pose=objects[offset,:12].reshape(3,4)
        ensure(copies==1 and np.max(abs(pose[:,3]-[e-x,h-y,z-n]))<.002,'Duck laser anchor')
        ensure(np.allclose(pose[:,:3].T@pose[:,:3],np.eye(3),atol=1e-5) and
               np.dot(ray,pose[[0,2],2])/np.linalg.norm(ray)<-.995,'Duck heading and scale')
        mesh=vertex[index[start:start+count]]
        rock=mesh['xyz'][mesh['kind']==18]
        ensure(abs(rock[:,1].max())<.1,'Duck summit')
        # Compare a narrow band of the profile, allowing for broken edges
        # and an oblique camera. No correspondence behind the front lip.
        for label,scan,left,right in guide['sections']:
            strip=rock[abs(rock[:,1]-(top-scan)/scale)<.122,0]
            edges=mid+scale*np.array([strip.min(),strip.max()])
            ensure(np.max(abs(edges-[left,right]))<max(28,.08*(right-left)),'Duck '+label)
        if near==0:
            leaf=mesh[mesh['kind']==0]
            p=leaf['xyz'][:,:2]*[scale,-scale]+[mid,top]
            box=np.r_[p.min(0),p.max(0)]
            ensure(np.max(abs(box-guide['treeBox']))<26 and leaf['ink'][:,1].mean()<83,'Cliff juniper')
    print('Duck • cap registration, six shelf sections at each distance, west juniper')

def verify_foliage(folder,district,known):
    """Check the packed leaf and trunk models from 16 approach angles.

    Compare consecutive tiers and track area separately. A silhouette
    can slide sideways while covering the same number of pixels.
    """
    from PIL import Image,ImageDraw
    geometry=district['geometry']
    layout=np.dtype([('xyz','<f4',3),('normal','i1',4),('ink','u1',4),
                     ('uv','<f4',2),('kind','<u2'),('actor','<u2')])
    vertex=np.frombuffer(read_block(geometry['v'],folder),layout)
    index=np.frombuffer(read_block(geometry['i'],folder),'<u4')
    draws=np.frombuffer(read_block(geometry['rows'],folder),'<f4').reshape(-1,13)
    if district['code']=='GRCA':
        verify_outcrop(folder,district,draws,vertex,index)
    for name,limits,budget,span,level in (
            ('juniper',(0,57,167,761),(2000,350,112),6,2.15),
            ('sage',(0,27,76,218),(1600,210,96),4,.74)):
        masks=[]
        for tier,(near,far) in enumerate(zip(limits,limits[1:])):
            key=(name,tier)
            rows=draws[(draws[:,11]==near)&(draws[:,12]==far)]
            slices=np.unique(rows[:,:2].astype(int),axis=0)
            ensure(len(slices)==1,f'{key} missing or split between models')
            start,count=slices[0]
            ensure(0<count<=budget[tier]*3 and count%3==0,f'{key} triangle count')
            faces=index[start:start+count]
            ids,order=np.unique(faces,return_inverse=True)
            v=vertex[ids]
            sig=sha(v.tobytes()+order.astype('<u4').tobytes())
            if key in known:
                ensure(known[key]==sig,f'{key} differs in {district["code"]}')
                continue
            known[key]=sig
            p=v['xyz']
            leaf=v['kind']==0
            ensure(np.isfinite(p).all() and leaf.any(),f'{key} positions')
            if name=='juniper':
                ensure(set(v['kind'])=={0,1} and 4.1<p[:,1].max()<4.53 and
                       p[leaf,1].min()>.67 and p[~leaf,1].min()<-1.,f'{key} fork and crown')
                r,g,b=v['ink'][leaf,:3].mean(0)
                ensure(g-r>35 and g>b,f'{key} grey canopy')
            else:
                ensure(leaf.all() and 1.4<p[:,1].max()<1.75,f'{key} shrub height')
            views=[]
            for angle in np.arange(16)*np.pi/16:
                xy=np.c_[p[:,0]*np.cos(angle)+p[:,2]*np.sin(angle),p[:,1]-level]
                pixels=xy*(196/span)+98
                # The bottom of the trunk extends through the soil.
                floor=98+int(((.18 if name=='juniper' else .09)-level)*196/span)
                ensure(pixels[:,0].min()>0 and pixels.max()<196,f'{key} clipped silhouette')
                canvas=Image.new('1',(196,196))
                ink=ImageDraw.Draw(canvas)
                for face in pixels[order].reshape(-1,6).tolist():
                    ink.polygon(face,fill=1)
                views.append(np.asarray(canvas)[floor:])
            masks.append(np.stack(views))
        if not masks:continue
        m=np.stack(masks)
        area=m.sum((2,3)).mean(1)
        change=(m[1:]^m[:-1]).sum((2,3))/(m[1:]|m[:-1]).sum((2,3))
        ensure(np.max(abs(area/area[0]-1))<.04,f'{name} coverage changes across tiers')
        ensure(change.mean(1).max()<.13 and change.max()<.16,f'{name} jump in outline')
        print(f'{name} • 16 angles • mean silhouette change '+
              ', '.join(f'{x:.1%}' for x in change.mean(1)))

def verify_lava_materials(folder):
    """Keep the station, bank, plants and basalt distinct in the shared prop draw."""
    data=read(folder/'SUCR.json')
    ensure(data['scale']==1.65 and data['name']=='SUCR','Lava Flow race frame')
    files=data['files']
    layout=np.dtype([('xyz','<f4',3),('normal','i1',4),('ink','u1',4),
                     ('uv','<f4',2),('kind','<u2'),('actor','<u2')])
    vertex=np.frombuffer(read_block(files['vb'],folder),layout)
    index=np.frombuffer(read_block(files['ib'],folder),'<u4')
    transform=np.frombuffer(read_block(files['objects'],folder),'<f4').reshape(-1,16)
    used=np.zeros(len(transform),'u1')
    counts={'basalt':0,'plants':0,'station':0}
    seen={}
    for kind,count,start,base,first,copies,*_ in data['draws']:
        if kind not in (5,8):continue
        used[first:first+copies]+=1
        if kind==8:continue
        key=start,count,base
        if key not in seen:
            batch=vertex[index[start:start+count].astype(int)+base]
            ensure((batch['kind']==5).all(),'Mixed Lava Flow prop material')
            w=batch['ink'][:,3]
            rock=w==0
            leaf=np.isin(w,[56,122,145,147,160,193])
            ensure(rock.all() or leaf.all() or not (leaf|rock).any(),'Mixed wind weights')
            if rock.all() or leaf.all():
                ensure(not batch['uv'].any(),'Lava and plants have no wood UVs')
            seen[key]='basalt' if rock.all() else 'plants' if leaf.all() else 'station'
        material=seen[key]
        paint=transform[first:first+copies,12:]
        ensure((np.any(paint!=1,axis=1)==(material!='station')).all(),
               'Lava Flow lighting needs instance paint only on volcanic forms')
        counts[material]+=copies
    ensure(used.max()==1 and counts==dict(basalt=4124,plants=890,station=332),'Lava Flow prop placements')
    bank=vertex[(vertex['kind']==5)&(vertex['ink'][:,3]==63)]
    ensure(len(bank)==23754 and np.all(bank['ink'][:,:3]==255) and
           abs(bank['uv'][:,1].max()-3.36)<.01,'Lava Flow dry-stone bank')
    print('Lava Flow •',counts,'and',len(bank),'stone bank vertices')


def verify_classic(district,plan):
    # SUCR and BONI intentionally have different origins and areas. Validate
    # the unchanged three-lap race against its own published Lava Flow chart.
    ensure(district['race'] is None and district['pin'] is None, 'BONI must not supply a second lap')
    folder=ROOT/'atlas/SUCR'
    meta=read(folder/'profile.dat')
    trace=(folder/'line.dat').read_bytes()
    xyz=np.frombuffer(trace,'<f4').reshape(-1,7)[:,:3].astype(float)
    pos=xyz[:,[0,2,1]]*[1,-1,1]/meta['scale']+np.array([*meta['origin'],meta['datum']])
    chart=np.loadtxt(ROOT/'geography/tour/charts/SUCR-line.csv',delimiter=',',skiprows=1)
    error=float(np.max(np.linalg.norm(pos-chart[:,1:4],axis=1)))
    ensure(meta['code']=='SUCR' and meta['scale']==1.65 and error<.0002,'Lava Flow chart changed')
    pos=np.vstack((pos,pos[:1]))
    axis=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pos[:,:2],axis=0),axis=1))]
    profile=np.asarray(plan['profile'])
    y=np.interp(profile[:,0],axis,pos[:,2])
    ensure(abs(profile[-1,0]-axis[-1])<.02 and abs(y-profile[:,4]).max()<.01,'Lava Flow profile')
    print(f"SUCR • {axis[-1]:.2f} m plan, {meta['length_m']:.2f} m on grade, {len(chart)} stations")
    return dict(trace_sha256=sha(trace),fitted_m=round(float(axis[-1]),2),
                max_offset_m=round(error,4),heights_m=y.round(2).tolist())

def verify_trips(folder,district,roads,cameras):
    tree,path=roads
    code=district['code']
    atlas=district['atlas']
    stops=atlas['stops']
    guides=atlas['guides']
    points=np.asarray([[s['x'],s['z']] for s in stops])
    views=np.asarray(cameras)
    ensure([s['i'] for s in stops]==list(range(15)) and tree.query(points)[0].max()<.26 and
           views.shape==(16,7) and np.isfinite(views).all() and np.min(views[:,4])>0 and
           len(district['outpost']['sites'])==5 and len(atlas['landmarks'])==(8 if AREA[code]=='loop' else 5), code+' stops, views or sites')
    x,z,X,Z=LOCAL[AREA[code]]
    indices=[s['i'] for s in stops if 'walk' in s]
    ensure(indices=={'WACA':[8,9,10],'BONI':[4,5],'WUPA':[],'GRCA':[6,7,9,10]}[code],
           code+' paired starts')
    for i in indices:
        walk=stops[i]['walk']
        ensure(path.query([walk['x'],walk['z']])[0]<.26,code+' walk off path')
    ensure(atlas['bounds']==[x,z,X-x,Z-z] and atlas['paper']['step']==16 and
           atlas['paper']['indices']['size']==(X-x)*(Z-z)//256 and
           len(atlas['lines'])=={'WACA':6,'BONI':9,'WUPA':10,'GRCA':17}[code] and
           sum(a['kind']==6 for a in atlas['lines'])==(code!='BONI'),code+' Fieldbook extent')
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
    lines=survey()
    verify_lava_materials(args.bundles)
    shared={}
    foliage={}
    courses,drives={},{}
    for code in PLAY:
        d=read(args.bundles/(code+'-ridge.json'))
        zone=AREA[code]
        choice=plans[code][0]
        ensure(d['code']==code and d['utm']==ORIGINS[zone] and len(plans[code])==(4 if code=='GRCA' else 3)
               and d['park']==PARKS[code],code+' identity')
        # BONI and WUPA share the field and regular lanes byte for byte.
        # The timed Doney line and its label belong only to WUPA.
        regular=[a for a in d['atlas']['lines'] if a['kind']!=6]
        signature=[d[k] for k in ('geometry','areas','horizon')]+[d['atlas'][k] for k in ('paper','ridges')]+[regular]
        if zone not in shared:
            shared[zone]=signature,verify_surface(args.bundles,d)
            verify_foliage(args.bundles,d,foliage)
        prior,roads=shared[zone]
        ensure(signature==prior,code+' regional terrain differs from its neighbour')
        if code=='BONI': result=verify_classic(d,choice)
        else: result=verify_race(args.bundles,d,choice,lines[choice['key']],roads[0])
        courses[RACES[code]]=result
        drives[code]=verify_trips(args.bundles,d,roads,cameras[code])
    gap=np.linalg.norm(drives['BONI']-drives['WUPA'][::-1],axis=1)
    ensure(len(gap)==132180 and gap.max()<.01, f'Loop Road diverges by {gap.max():.3f} m')
    report=dict(options_sha256=sha(options),courses=courses)
    if args.write:
        BOOK.write_text(json.dumps(report,separators=(',',':'),allow_nan=False)+'\n')
    ensure(read(BOOK)==report,'Review elevation changes before updating the Game Guide with --write')
    print('PASS • Four races, 60 arrivals, nine walking starts, 16 drives, two directions and Game Guide profiles.')

if __name__=='__main__':
    main()

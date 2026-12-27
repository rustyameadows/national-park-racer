"""Offline check, Python 3.9+. --replay uses the study environment and optionally --cache."""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import tempfile

ROOT=Path(__file__).resolve().parent


def check(value,*context):
    if not value:
        raise ValueError(context)


def load(relative):
    return json.loads((ROOT/relative).read_text())


def hashed(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def same(file,expected):
    check(file.is_file() and hashed(file)==expected,file,'changed or missing')


def check_files():
    reg=load('data/register.json')
    for key,v in reg.items():
        check(v['url'].startswith('https://') and v['bytes']>0 and len(v['sha256'])==64,key)
        check(v['accessed'] and v['provider'] and v['credit'] and Path(v['file']).name==v['file'],key)
        if v['kind']=='satellite':
            check(len(v['pixels_sha256'])==64 and v['crs']=='EPSG:32605',key)
    feature_list=load('data/features.geojson')['features']
    ids={f['id'] for f in feature_list}
    check(len(ids)==len(feature_list),'duplicate feature')
    for k,v in reg.items():
        for item in v.get('selection',[]):
            check(k+'/'+str(item) in ids,k,item)
    for k,v in load('data/assembly.json').items():
        check(v['simple'] and v['length_m']>0,k)
        if 'oriented' in v:
            check(all(v['source']+'/'+str(abs(i)) in ids for i in v['oriented']),k)
            check(max(v['joins_m'],default=0)<.005,k)
    for file in ['terrain/grids','imagery/satellite','cover/inventory']:
        for key,v in load(file+'.json').items():
            same(ROOT/Path(file).parent/(key+'.tif'),v['sha256'])
            if file=='imagery/satellite':
                check(v['bounds']==reg[v['date']+key]['bounds'],key,'true colour window')
            if file=='cover/inventory':
                for stamp in v['keys']:
                    check(all(reg[stamp+b]['bounds']==v['bounds'] for b in ['red','nir','scl']),
                          key,'cover registration')
            if 'keys' in v:
                check(all(s+b in reg for s in v['keys'] for b in ['red','nir','scl']),key)
                check(v['missing_then_used'][0]/sum(v['missing_then_used'])<.02,key)
    for key,v in load('canopy/heights.json').items():
        same(ROOT/'canopy'/(key+'.tif'),v['sha256'])
        check(v['pitch']==1 and v['scale']==.25 and v['valid_m2']>600000,key)
        for src,count in v['returns'].items():
            check(reg[src]['kind']=='point-cloud' and count['used']>count['ground']>0,key,src)
    data=load('terrain/local/surfaces.json')
    growth=load('canopy/rim.json')
    check(set(data)==set(growth)=={'Iki','Puhimau'},'Lidar insets')
    for key,v in data.items():
        x,y,X,Y=v['bounds']
        same(ROOT/'terrain/local'/(key+'.tif'),v['sha256'])
        check(v['pitch']==1 and v['scale']==.05 and 0<v['sample_m2']<=v['valid_m2']<=(X-x)*(Y-y),key)
        check(len(v['returns'])==(4 if key=='Iki' else 1) and
              900<v['low_high_m'][0]<v['low_high_m'][1]<1300,key,'inset')
        rim=growth[key]
        same(ROOT/'canopy'/(key+'.tif'),rim['sha256'])
        check(rim['bounds']==v['bounds'] and rim['ground_sha256']==v['sha256']
              and rim['pitch']==1 and rim['scale']==.25 and
              0<rim['over_3m_m2']<rim['valid_m2']<=(X-x)*(Y-y),key,'rim forest')
        check(rim['returns'].keys()==v['returns'].keys(),key,'rim cloud tiles')
        for src,q in rim['returns'].items():
            check(sum(q['classes'].values())==q['read']==v['returns'][src]['read']
                  and 0<q['used']<=q['read'] and min(q['classes'][k] for k in ['1','2'])>0,
                  key,src,'first returns')
        view=v['subject']
        check(view['coverage']==1 and x<view['centre'][0]<X and y<view['centre'][1]<Y
              and abs(view['registered']-view['lidar']+v['p05_50_95_vs_regional_m'][1])<.015,key,'target')
        for src,count in v['returns'].items():
            check(reg[src]['kind']=='point-cloud' and 0<count['used']<=count['read'],key,src)
    hills=load('cover/flanks.json')
    same(ROOT/'cover/Flanks.tif',hills['sha256'])
    check(hills['pitch']==40 and len(hills['keys'])==5 and
          min(hills['red_correlations'].values())>.98 and
          sum(hills['missing_then_used'])==2176*2880 and
          hills['missing_then_used'][0]<160000,'distant slopes')
    for entry in hills['keys']:
        records=[reg[entry+k] for k in ('red','nir','scl','visual')]
        check(all(v['overview_m']==40 and v['bounds']==records[0]['bounds']
                  and v['source_id']==records[0]['source_id'] for v in records),entry)
    a,b,c=hills['overlap']['red_correlation_at_minus200_zero_plus200_m']
    check(b>.98 and b>max(a,c)+.018 and hills['overlap']['cells']>400000,'north join')
    report=load('terrain/deposits.json')
    art=report['illustration']
    same(ROOT/'terrain/deposits.tif',report['sha256'])
    same(ROOT/'terrain/episode45.tif',art['sha256'])
    check(report['bounds']==load('terrain/grids.json')['collapse']['bounds'] and report['pitch']==1
          and report['common_cells']>5_000_000 and report['scales']==[.05,.1],'paired summit flights')
    check(all(reg[k]['kind']=='terrain' for k in report['dates']) and
          reg[art['key']]['kind']=='illustration' and art['fit']['correlation']>.7 and
          max(s['centre_difference_m'] for s in art['fit']['sectors'].values())<16,'summit fit')
    check(report['check']['light']['fraction_above_one_m']>.8 and
          report['check']['dark']['fraction_above_one_m']<.25,'relative change under flow lobes')
    site=load('canopy/east-shore.json')
    levels=site['levels']
    check(site['tile'] in load('canopy/heights.json')['Waiakea']['returns'] and
          levels['upper']['p25_50_75_m'][1]>levels['lower']['p25_50_75_m'][1]+1.6,'tower')
    photos=load('data/photos.json')['photos']
    for key,v in photos.items():
        check(v['rights'] in ('CC BY 2.0','CC BY 2.5','CC BY 3.0','CC BY 4.0','Public domain','CC0'),key)
        check(v['license'] and v['credit'] and v['page'] and v['date'],key)
        same(ROOT/'plates'/(key+'.webp'),v['webp_sha256'])
    metrics=load('profiles/metrics.json')
    opts=load('profiles/options.json')
    data=load('profiles/sightlines.json')
    lines=load('maps/sheets.json')
    overview=load('maps/island.json')
    same(ROOT/'maps/island-color.webp',overview['aerial'])
    same(ROOT/'maps/island-relief.webp',overview['relief'])
    same(ROOT/'profiles/options.json',overview['options'])
    same(ROOT/'terrain/island.tif',overview['heights'])
    check(hills['sha256']==overview['cover'] and overview['pitch']==40 and
          set(opts)==set(overview['races']) and len(overview['untimed'])>2,'regional chart')
    x,y,X,Y=overview['bounds']
    check(abs(X-x-overview['width']*40)<.001 and abs(Y-y-overview['height']*40)<.001,
          'regional chart extent')
    check(overview['untimed'][-1]==overview['races']['COCR'][0],
          'untimed upper road to descent grid')
    for k,line in overview['races'].items():
        profile=opts[k][0]['profile']
        check(len(line)>4 and all(x<e<X and y<n<Y for e,n in line) and
              all(abs(s-t)<.01 for i in (0,-1) for s,t in zip(line[i],profile[i][1:3])),
              k,'surveyed regional line')
    with (ROOT/'profiles/sections.csv').open() as f:rows=list(csv.DictReader(f))
    check({r['path'] for r in rows}==metrics['paths'].keys(),'section coverage')
    for code,stop in zip(['AKAK','HILO','HAVO','COCR'],load('study.json')['aliases']):
        check(sum(v['stop']==stop for v in photos.values())>=3,stop)
        for tag,token in [('color','aerial'),('relief','relief')]:
            same(ROOT/'maps'/(code+'-'+tag+'.webp'),lines[code][token])
        check(len(opts[code])==3 and len(data[code])>=6,code)
        margin=lines[code]['bounds']
        for o in opts[code]:
            p=o['profile']
            check((p[0][1:3]==p[-1][1:3])==(o['mode']=='circuit'),code,o['key'])
            check(all(a[0]<b[0] for a,b in zip(p,p[1:])),o['key'],'order')
            check(all(margin[0] < e < margin[2] and margin[1] < n < margin[3] for _,e,n,_ in p),code)
        features=load('maps/'+stop+'.geojson')['features']
        check(sum(g['properties']['role']=='camera' for g in features)==len(data[code]),code)
        for key,v in data[code].items():
            check(v['source'] in photos or v['source'] in reg or v['source'] in ids,key)
            check(set(v['eyes'])=={'1.2','3.6'} and 0 <= v['subject_deg'] <= 360,key)
    for name,base in [('falls','rain'),('garden','bay'),('rim','volcano'),('chain','volcano')]:
        profile=metrics['paths'][name]
        c=profile['coverage']
        check(c['covered'][base][0]==c['samples'] and profile['minimum_radius_m']>10,name)
    check(metrics['controls']['park_margin_m']>8 and metrics['controls']['pond_margin_m']>7,'local buffers')
    check(metrics['paths']['chain']['used_m']==30100 and metrics['paths']['chain']['input_m']>30990,'end')
    print(len(reg),'sources,',len(photos),'reference photographs,',len(ids),'features,',len(rows),'sections,',
          sum(map(len,data.values())),'cameras, four studies verified')


def spectral_alignment(cache):
    """Match red samples to the independent true-colour crop of the same pass."""
    import numpy as np
    import rasterio
    from rasterio.windows import from_bounds
    crops=load('imagery/satellite.json')
    for scene,zone in [('Rainforest','North'),('Bay','Bay'),('Summit','Heart'),
                       ('Descent','Heart'),('Shore','Shore'),('Uplands','Uplands')]:
        window=crops[scene]
        date=window['date']
        with rasterio.open(cache/(date+zone+'red.tif')) as red:
            # The northern 800 m of the Summit photograph extend beyond
            # Heart. Compare the actual intersection only.
            box=[fn(a,b) for a,b,fn in zip(window['bounds'],red.bounds,(max,max,min,min))]
            view=from_bounds(*box,red.transform).round_offsets().round_lengths()
            channel=red.read(1,window=view)
        with rasterio.open(cache/(date+scene+'.tif')) as image:
            frame=from_bounds(*box,image.transform).round_offsets().round_lengths()
            rgb=image.read(1,window=frame)
        check(rgb.shape==channel.shape,scene,'incomplete red channel')
        # The same red feature should be most similar at zero displacement.
        # Exclude black fill and saturated highlights from the tonal fit.
        mask=(rgb>6)&(rgb<248)
        mask[:58]=False
        mask[-58:]=False
        contrast=rgb[mask].astype('f')
        scores=[np.corrcoef(contrast,candidate[mask])[0,1] for candidate in
                (channel,np.roll(channel,58,axis=0),np.roll(channel,-58,axis=0))]
        print(scene,'red / true colour, aligned vs ±580 m',*(round(float(s),4) for s in scores))
        check(scores[0]>.97 and scores[0]>max(scores[1:])+.1,scene,'cover and photograph disagree')


def shore_alignment():
    """Check the independent water colour against the south shore relief.

    The first persistent blue pixels normally lie outside the breakers.
    These are 10 m observation bands, not a shoreline survey or a tide.
    """
    import numpy as np
    import rasterio
    with rasterio.open(ROOT/'terrain/shore.tif') as src:
        h=src.read(1)
    with rasterio.open(ROOT/'imagery/Shore.tif') as src:
        r,_,b=src.read().astype('f')
    check(h.shape==r.shape==(330,1320),'southern shore coverage')
    blue=(r<21)&(b>r+11.5)
    run=blue[:-2]&blue[1:-1]&blue[2:]
    first=np.argmax(h<2,axis=0)
    wait=run.argmax(axis=0)-first
    margin=np.min(np.where(h==-32768,np.arange(len(h))[:,None]-first[None,:],len(h)))
    near=int(((wait>=-3)&(wait<=7)).sum())
    check(run.any(axis=0).all() and (first>0).all() and margin>=60 and near>=1280,
          'open water or land missing on the southern shore')
    print('Coast by elevation vs first persistent blue, 5/50/95 m',
          np.percentile(wait*10,[5,50,95]).tolist(),near,'of',len(first),'within -30…70 m')


def replay(cache):
    shore_alignment()
    from inspect_routes import run
    from charts import run as sheets
    with tempfile.TemporaryDirectory() as work:
        dest=Path(work)
        run(dest/'profiles')
        sheets(dest/'maps')
        if cache:
            from capture import rebuild
            from restore import compare
            from cover import reduce
            for key,spec in load('data/register.json').items():
                if spec['group']=='survey':
                    compare(cache/spec['file'],spec)
            spectral_alignment(cache)
            rebuild(cache,dest)
            reduce(cache,dest/'cover')
            from flanks import reduce as slopes
            slopes(cache,dest/'cover')
            from crowns import reduce as canopy
            canopy(cache,dest/'canopy')
            from volcanic import reduce as volcanic
            volcanic(cache,dest/'terrain/local')
            from rimcover import reduce as growth
            growth(cache,dest/'canopy',dest/'terrain/local')
            from deposits import reduce as summit
            summit(cache,dest/'terrain')
        for file in dest.rglob('*'):
            if file.is_file():
                same(ROOT/file.relative_to(dest),hashed(file))
        print('Reproduced all derived maps, profiles and selected inputs.')


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('--replay',action='store_true')
    cli.add_argument('--cache',type=Path)
    args=cli.parse_args()
    check_files()
    if args.replay or args.cache:replay(args.cache)

"""Prepare PARKBOUND's WebGPU runtime and verify every referenced GPU block.

Run this inside the isolated web build directory. For fast UI and shader
iteration PARKBOUND_GPU_CACHE may point at a previously baked renderer/.
Geometry and animation changes require a fresh bake.
"""
import gzip
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys

from native import PARKS, WALKS, HERE

sys.path.insert(0,str(HERE.parent))
from assetio import STAGES, RIDGE, MOUNTAINS, ISLANDS, BIG_BEND, ARIZONA, CALIFORNIA, STAIRCASE, CANYON_COUNTRY

def run(name, *args):
    subprocess.run([sys.executable, HERE/(name+'.py'), *args],check=True)

DISTRICTS=['JOTR','OLYM','YOSE']
REGIONAL=['VOGS',*STAGES]
def regional_root(src,code):
    # District exports have no desktop trail. Pick a complete catalogue set
    # from the supplied cache or the checked-in surveys, never a partial mix.
    files=[code+'-'+part+'.json' for part in ('walk','region','kit','stands')]
    if code in STAGES:files.append(code+'.json')
    return src if any((src/name).is_file() for name in files) else HERE.parent/'bundles'
PARK_DATA=HERE.parent/'parks'
def landscapes():
    field=os.getenv('PARKBOUND_FIELD_CACHE')
    refresh=os.getenv('PARKBOUND_RESURVEY')=='1'
    if field and refresh:
        raise ValueError('Choose an existing PARKBOUND_FIELD_CACHE or PARKBOUND_RESURVEY=1, not both')
    if field:
        # Read only. pack.py always copies the cover grid before adding water.
        source=Path(field).resolve(strict=True)
        if not Path('field').exists():
            Path('field').symlink_to(source,target_is_directory=True)
        elif Path('field').resolve()!=source:
            raise RuntimeError('A different park survey is present in the working directory')
    elif refresh:
        for tool,args in [('source',[]),('survey_sources',['lines','dem']),
                          ('relief',[]),('cover',[]),('orthos',[])]:
            subprocess.run([sys.executable,PARK_DATA/(tool+'.py'),*args],check=True)
    if field or refresh:
        for stage in ['stands','pack','check']:
            subprocess.run([sys.executable,PARK_DATA/(stage+'.py')],check=True)
    else:
        subprocess.run([sys.executable,PARK_DATA/'pack.py','--snapshot'],check=True)
    for stage in ['skull/bake','formation','nursery']:
        subprocess.run([sys.executable,PARK_DATA/(stage+'.py')],check=True)

def bake():
    Path('figures').mkdir(exist_ok=True)
    Path('bake').mkdir(exist_ok=True)
    include=os.environ.get('EMBREE_INCLUDE')
    compiler=os.environ.get('CXX','g++')
    lib=os.environ.get('EMBREE_LIB','-lembree4')
    for src,bin_name in [('irradiance','light'),('car_light','vehicle'),('porosity','porosity')]:
        subprocess.run([compiler,*(['-I',include] if include else []),'-std=c++17','-O3',
                        '-ffast-math','-fopenmp','-o',Path('bake')/bin_name,
                        HERE/(src+'.cpp'),lib],check=True)
    run('native','prepare','cast')
    run('materials','maps')
    run('regalia')
    run('blocks')
    run('visibility')
    run('cast')
    for tag in PARKS[:3]+WALKS+PARKS[3:]:
        print('Baking',tag,flush=True)
        run('native',tag)
        run('scene_data',tag)
        work=Path('bake')/tag
        with (work/'bake.in').open('rb') as inp:
            subprocess.run(['../light','1024','192' if tag[:4] in PARKS[:3] else '104'],
                           stdin=inp,cwd=work,check=True)
        run('materials',tag)
        run('occlusion',tag)
        run('world',tag)
    landscapes()
    return Path('renderer')

def records(obj):
    if isinstance(obj,list):
        for x in obj:yield from records(x)
    if not isinstance(obj,dict):return
    if 'chunks' in obj and 'size' in obj:
        yield obj
    else:
        for v in obj.values():yield from records(v)

def check_granite(data):
    # The wheel solver looks up contact grids by (mesh number - 12).
    # Use the actual playing field, including the campground extensions,
    # to reject a stale cache even if its old grids are internally valid.
    url=(HERE.parent/'runtime/boulevard.js').as_uri()
    script="import {stones} from "+json.dumps(url)+";"+(
        "console.log(JSON.stringify([...new Set(stones.map(s=>s[0]))]))")
    used=set(json.loads(subprocess.check_output(['node','--input-type=module','-e',script])))
    packed={int(k[4:]) for k in data['meshes'] if k.startswith('rock') and k[4:].isdigit() and int(k[4:])>=12}
    if not used.issubset(data['meshes']) or not packed or packed!=set(range(12,max(packed)+1)):
        raise ValueError('Missing Joshua Tree granite model. Rebake the landscape kit.')
    if data['files']['stoneCaps']['size']!=len(packed)*193*193*2:
        raise ValueError('Joshua Tree wheel contact grids do not match the granite models.')


def check_stops(src):
    # Share one list with the launcher. A stale landscape cache can have
    # the right number of parks and still point at the wrong survey.
    url=(HERE.parent/'runtime/itineraries.js').as_uri()
    script="import {stopsFor} from "+json.dumps(url)+";"+(
        "console.log(JSON.stringify(process.argv.slice(1).map(k=>stopsFor(k,{}))))")
    stops=json.loads(subprocess.check_output(['node','--input-type=module','-e',script,*DISTRICTS,*REGIONAL]))
    for park,rows in zip(DISTRICTS+REGIONAL,stops,strict=True):
        base=regional_root(src,park) if park in REGIONAL else src
        plots=json.loads((base/(park+'-stands.json')).read_text())['sites']
        expected=[]
        for stop in rows:
            card=HERE.parents[1]/'ui/art/places'/(park+'-'+str(stop['i'])+'.webp')
            if not card.is_file() or card.read_bytes()[8:12]!=b'WEBP':
                raise ValueError('Missing departure art for '+stop['name'])
            if stop.get('landscape'):
                expected.append((stop['name'],round(stop['x']),round(stop['z'])))
        if park not in REGIONAL and expected!=[(p['name'],p['x'],p['z']) for p in plots]:
            raise ValueError('Refresh the survey plots in '+park+' to match the current departures')


def deliver(src,out,*,ridge_root=None):
    check_stops(src)
    out.mkdir(exist_ok=True,parents=True)
    (out/'pages').mkdir(exist_ok=True)
    checked={}
    regional=STAGES+[p+'-'+part for p in REGIONAL for part in ('walk','region','kit','stands')]
    # Keep the measured Blue Ridge packs in shared exports, including
    # exports baked by a platform that does not render these districts yet.
    # A bake replaces a complete trip, preserving other measured districts.
    # Never mask a missing member of a partially generated trip.
    sources={}
    for trip in (MOUNTAINS, ISLANDS, BIG_BEND, ARIZONA, CALIFORNIA, STAIRCASE, CANYON_COUNTRY):
        for root in (ridge_root,src,HERE.parent/'bundles'):
            if root is not None and any((root/(t+'.json')).exists() for t in trip):
                if not all((root/(t+'.json')).is_file() for t in trip):
                    raise ValueError('Incomplete trip in '+str(root)+': '+', '.join(trip))
                sources.update(dict.fromkeys(trip,root))
                break
    for tag in RIDGE+regional+['cast','textures']+PARKS+WALKS+[p+suffix for p in DISTRICTS for suffix in ('-region','-kit','-stands')]+['JOTR-skull']:
        name=tag+'.json'
        base=sources[tag] if tag in RIDGE else regional_root(src,tag[:4]) if tag in regional else src
        data=json.loads((base/name).read_bytes())
        if tag in RIDGE:
            assert data['code']==tag[:4] and data['version']==1 and data['areas']
            assert data['atlas']['stops'] and data['geometry']['rows'] and data['guides']
            assert bool(data['race'])==(tag not in ('SMKY-ridge','BONI-ridge','BALD-ridge','AMPH-ridge'))
        elif tag in regional:
            if tag in STAGES:
                assert data['stage'] and data['regionOnly'] and data['openJournal']
                assert data['draws'] and {'journal','vb','ib'}.issubset(data['files'])
            elif tag.endswith('-walk'):
                assert data['regionOnly'] and data['loopLength']>0 and data['files']['journal']['size']%12==0
            else:
                assert data['code']==tag[:4]
            if tag.endswith('-region'):
                assert data['regionOnly'] and data['cells'] and data['horizon']
                assert {'ridges','lines','grades'}.issubset(data['files'])
                if tag[:4] in STAGES:
                    assert {'race','deck'}.issubset(data['files']) and data['distance']>0 and data['courts']
            if tag.endswith('-kit'):
                assert data['heights'] and data['meshes']
                if tag=='VOGS-kit':
                    assert {'castle','rooster','hen','muley','dugway','skyline'}.issubset(t['name'] for t in data['towers'])
        elif tag=='cast':
            assert len(data['drivers'])==12 and data['actors'] and data['weights']
            for entry in data['drivers']:
                assert entry['parts'] and len(entry['tires'])==4 and entry['opaque']
                if entry['guides']:
                    table=entry['files'].get('roots')
                    if not table or table['size']<=24 or table['size']%12:
                        raise ValueError('Rebake coat assignments for '+entry['name'])
                elif entry['name']!='Mica':
                    raise ValueError('Missing coat on '+entry['name'])
                moving=entry.get('moving',0)
                if moving:
                    assert entry['files']['nap']['size']==moving*8
                elif entry['name'] not in ('Gus','Mica'):
                    raise ValueError('Rebake moving coat assignments for '+entry['name'])
                assert len(entry['contact'])==4 and all(.31<r<.35 and .075<w<.191 for r,w in entry['contact'])
        elif tag.endswith('-kit'):
            assert data['code']==tag[:4] and data['version']==1 and len(data['meshes'])>30
            surveys={h['name'] for h in data.get('heights',[])}
            expected={'JOTR':{'lookout','garden','twin','skyline'},'OLYM':{'solduc','mora','rialto','hurricane','hillrise','ridgecenter','hillsummit','strait'},'YOSE':{'tioga','glacier','mariposa'}}
            if surveys!=expected[tag[:4]]:
                raise ValueError('Rebake missing or obsolete landscape surveys in '+tag)
            if tag=='JOTR-kit':
                check_granite(data)
                assert {'crossing0','lookoutPlate','lookoutRim0','horseRanch','horseSnag',
                        'stationVault','stationPhone','stationNotices','stationRock',
                        'pitchTable','pitchRing','pitchBarbecue','pitchOne','pitchStake','shadeFork',
                        'stationSheep','stationPlanks','stationPassVault','stationSwing',
                        'stationGuide','stationGuideKerb','stationBox','stationTable','stationGrill',
                        *('stationGroup'+str(i) for i in range(1,14)),
                        'gateWestIn','gateWestOut','gateNorthIn','gateNorthOut','gateSouthIn','gateSouthOut',
                        'westTandem','westRest','northBooth','northKiosk','stationBajada','whip',
                        'poppy','lupine','joshua0','joshua1','joshua2','joshua3','joshua4'}.issubset(data['meshes'])
            if tag=='YOSE-kit':
                assert {'passBooth','passCabin','boreWest','boreEast','bridalveil','pointHut','pointRail0','pointPlaque'}.issubset(data['meshes'])
                assert {'grovePost','groveRail','groveBoard','grovePlaque'}.issubset(data['meshes'])
                giants = {'sequoiaGiant','sequoiaTunnel','sequoiaGrace'}
                assert giants.issubset(data['meshes']) and set(data['focus']['meshes'])==giants
            if tag=='OLYM-kit':
                assert {'dickey','log2','log3','log4','blade0','blade1'}.issubset(data['meshes'])
                assert {'sol'+n for n in ('Map','Pointer','Shelter','Deck','Basalt','Moss','Run','Curtain','Fallen','Spray')}.issubset(data['meshes'])
                assert len(data['focus']['meshes'])==4
            if tag!='JOTR-kit':assert {'pine3','pine4','pine5'}.issubset(data['meshes'])
        elif tag.endswith('-stands'):
            assert data['code']==tag[:4] and data['version']==1 and data['sites']
        elif tag.endswith('-region'):
            assert data['code']==tag[:4] and data['version']==2
            assert len(data['horizon'])>35 and all(item['size']==257*257*4 for item in data['horizon'].values())
            assert len(data['cells'])>500 and data['step']==8 and data['tile']==2048
            assert all(item['size']==257*257*4 for item in data['cells'].values())
            assert {'ridges','lines','rim'}.issubset(data['files'])
            if tag=='JOTR-region':
                assert {int(a[0]) for a in data.get('jumbo',())}==set(range(1,125)), 'Refresh Jumbo Rocks atlas locations'
            if tag=='OLYM-region':assert len(data.get('pacific',()))==data['bounds'][3]//32+1
        elif tag=='JOTR-skull':
            assert data['version']==2 and len(data['pages'])>200
            assert {'tour','pace','look','slow','cap','draws','bed'}.issubset(data['files'])
        elif tag!='textures':
            assert data['name']==tag and data['version']==3 and data['draws']
            assert bool(data.get('visit'))==(tag in WALKS)
            if tag in WALKS:
                assert len(data.get('underfoot',()))=={'JOTR':5,'OLYM':7,'YOSE':6}[tag[:4]], 'Re-export Explore ground cover'
                assert len(data.get('crowns',()))>9 and sum(d[5] for d in data['draws'] if len(d)>15)>1500, 'Re-export the moving canopy'
                for levels in data['crowns']:
                    assert len(levels)==3 and levels[0][0]>levels[2][0]
        for block in records(data):
            offset=0
            masks=block.get('steps',[0]*len(block['chunks']))
            for (path,start,n,w,size,sha),mask in zip(block['chunks'],masks,strict=True):
                if mask and not (0<mask<2**w and w<=32):
                    raise ValueError('Invalid plane mask for '+path)
                if path!='pages/'+sha[:24]+'.bin' or start!=offset or size>4194304 or w<=0:
                    raise ValueError('Invalid geometry block '+path)
                offset+=n*w
                if path in checked:
                    if checked[path]!=(n*w,size,sha):raise ValueError('Conflicting pages '+path)
                    continue
                b=(base/path).read_bytes()
                if len(b)!=size or hashlib.sha256(b).hexdigest()!=sha or len(gzip.decompress(b))!=n*w:
                    raise ValueError('Corrupt geometry block '+path)
                checked[path]=(n*w,size,sha)
                (out/path).write_bytes(b)
            if offset!=block['size']:raise ValueError('Incomplete data '+tag)
        shutil.copyfile(base/name,out/name)
    for f in ['sunrise.png','icons.png']:shutil.copyfile(src/f,out/f)
    shutil.copytree(HERE.parent/'runtime',out,dirs_exist_ok=True)
    print('Verified',len(checked),'WebGPU pages for',len(PARKS)+len(STAGES),'races and',len(WALKS)+len(REGIONAL),'full park maps including Skull Rock.')

if __name__=='__main__':
    os.environ.setdefault('OMP_NUM_THREADS',str(min(10,os.cpu_count() or 2)))
    os.environ.setdefault('OPENBLAS_NUM_THREADS','1')
    cache=os.environ.get('PARKBOUND_GPU_CACHE')
    source=Path(cache).resolve() if cache else bake()
    deliver(source,Path('site/dist/gpu'))

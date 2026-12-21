"""Last step of the desert build. Package only the data referenced by
the game. Field caches, partial aerials and contact proofs stay local.
"""
import sys,json,io
from pathlib import Path
import numpy as np
from PIL import Image
from blocks import store,save,bytes_on_disk
from desert_survey import Desert,REGIONS
from desert_shop import Shop
import desert_village as village
import desert_roads as roads
import desert_rail as rail
import desert_trail as trail
import desert_death as death
import desert_race as race
import desert_boards as exhibit
import desert_shelters as shelters
from desert_paint import stencils
from desert_models import Kit,roadside,SKULL

def prepare(s):
    kit=Kit()
    roadside(kit,s.code)
    workshop=Shop(s,kit)
    exhibit.colors(workshop.sheet)
    if workshop.itinerary.rails:rail.build(workshop)
    if s.code=='AMBO':
        exhibit.info(workshop.sheet)
        village.build(workshop)
        roads.build(workshop)
        exhibit.mounted(workshop)
        exhibit.walk(workshop)
        for key in ['XA08','XA09','XA10','XA11','XA12']:shelters.pavilion(workshop,key)
        for key in ['XA30','XA31']:shelters.lean(workshop,key)
        shelters.vault(workshop,'XA07')
    elif s.code=='KELS':
        shelters.vault(workshop,'XK05')
        trail.build(workshop)
    else:
        shelters.palette_vault(workshop)
        death.build(workshop)
    race.build(workshop)
    fixtures=workshop.fixtures
    paving,pages=stencils(s)
    files={'paving':store(paving)}
    files['inscriptions']=store(workshop.sheet.data())
    files['vb']=store(np.vstack(kit.v),predict=True)
    files['ib']=store(np.hstack(kit.f),predict=True)
    files['leaves']=store(np.fromfile(SKULL/'paint/leaves.png','u1'))
    print(s.code,len(kit.meshes),'props',kit.vertex,'vertices',kit.offset//3,'triangles',round(bytes_on_disk(files)/1e6,2),'MB',flush=True)
    return dict(version=1,code=s.code,meshes=kit.meshes,plates=pages,lods=kit.lods,files=files),fixtures

def domains(s):
    sky=np.fromfile(s.folder/'cumulus.bin','u1').reshape(1152,4608,3)
    b=io.BytesIO()
    Image.fromarray(sky).save(b,format='PNG')
    optical=store(np.frombuffer(b.getvalue(),'u1'))
    stone=s.folder.parent/'flake.png'
    if not stone.exists():
        import stone_relief
        stone_relief.make(stone)
    return dict(sky=optical,landform=store(np.fromfile(s.folder/'weights.webp','u1')),fractures=store(np.fromfile(stone,'u1')))

def write(s,quick=False):
    f=s.folder/'district.json'
    if not f.is_file()or not quick:
        f.write_text(json.dumps(domains(s),separators=(',',':')))
    kit,fixtures=prepare(s)
    kit['files'].update(json.loads(f.read_text()))
    kit['heights']=json.loads((s.folder/'sheets.json').read_text())
    kit['towers']=[json.loads((s.folder/'skyline.json').read_text())]
    save(s.code+'-kit',kit)
    stands=dict(version=1,code=s.code,sites=[],fixtures=fixtures)
    for dest,source in [('clasts','exposures'),('crowns','crowns')]:
        data=np.load(s.folder/(source+'.npy'))
        if len(data):stands[dest]=store(data,predict=True)
    save(s.code+'-stands',stands)
if __name__=='__main__':
    fast='--props' in sys.argv
    for k in [v for v in sys.argv[1:] if v!='--props'] or REGIONS:write(Desert(k),fast)

"""Check the *entire* playable width, including all side lanes and decks."""
import argparse
import json
from pathlib import Path

import numpy as np
from voyage import Island, ROOT
from clearance import sweep
from assetio import read_block

# Only these assemblies receive a cross-bar, beyond their last station.
# The end of a lane is flat. A nearest-centre distance treats it as round.
# Ignore only contacts wholly past that plane, never an in-lane obstruction.
CAPS={'Falls lookout':(2.55,.86,.27,12),'Kahūnā lookout':(2.37,.86,.27,12),'Kealakomo deck':(2.81,.86,.27,12),'chain':(3.60,.91,.31,14)}


def inspect(area,solids):
    count=0
    for r in area.roads:
        checks=solids
        if r.name in CAPS:
            half,gap,radius,total=CAPS[r.name]
            offset=solids[:,:2]-r.p[-1]
            along=offset@r.forward[-1]
            side=offset@r.right[-1]
            cap=(abs(side)<half+.02)&(abs(along-gap)<.012)&(abs(solids[:,4]-radius)<.005)
            if sum(cap)!=total or np.any((along-solids[:,4])[cap]<.55):
                raise ValueError(r.name+' end rail')
            checks=solids[~cap]
        count+=sweep(r,checks)
    if count:raise ValueError(f'{area.name} has {count} contacts in lane')
    print(area.name,len(area.roads),'paths and',len(solids),'contacts, full width clear')


def check(root,code):
    area=Island(code)
    c=json.loads((root/(code+'-ridge.json')).read_bytes())
    solids=np.frombuffer(read_block(c['geometry']['solids'],root),'<f4').reshape(-1,5)
    inspect(area,solids)
    if code=='HAVO':
        sea=json.loads((root/'COCR-ridge.json').read_bytes())
        for key in ['areas','geometry','horizon','utm']:
            if c[key]!=sea[key]:raise ValueError('Discontinuous summit and coast: '+key)


if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('root',type=Path,nargs='?',default=ROOT/'web/gpu/bundles')
    root=cli.parse_args().root
    for code in ['AKAK','HILO','HAVO']:check(root,code)

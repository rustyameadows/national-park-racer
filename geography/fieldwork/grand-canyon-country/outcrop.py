"""Small unfiltered section on the opposite spur from the Desert View Drive turnout.

Rerun from the cloud nodes. The .npz is the observation, not a triangle
mesh or a declaration of someone's classification. Keep multiple returns.
"""
import argparse
import json
from pathlib import Path

import numpy as np
from paths import DATA,write,digest,read
from returns import retrieve,GC

SITES={'duck':(GC,404020,3986115,88,104)}

def collect(cache):
    retrieve(cache,SITES,'spur.json')
    index=json.loads((cache/'spur.json').read_text())
    raw=np.load(cache/'duck.npy')
    # Within 8 m of the rock, preserve every return (including low noise)
    # to allow another interpretation of the weak and multi-return bands.
    local=raw[:,:3]-[404026,3986120,2150]
    points=np.flatnonzero((abs(local[:,0])<8)&(abs(local[:,1])<8))
    values=np.rint(local[points]*1000).astype('<i4')
    attrs=raw[points,3:7].astype('<u2')
    f=DATA/'outcrop.npz'
    np.savez_compressed(f,mm=values,attrs=attrs)
    cap=values[(values[:,1]>-3400)&(values[:,1]<3700)&
        (abs(values[:,0])<3500)&(values[:,2]>14000)&(attrs[:,0]!=7)]
    leading=np.median(cap,axis=0)*.001+[404026,3986120,2150]
    index.update(file=f.name,bytes=f.stat().st_size,sha256=digest(f),
        points=len(points),offset=[404026,3986120,2150],units='millimetres, UTM 12N / NAVD88',
        attributes=index['columns'][3:7],capReturns=len(cap),capEastingNorthingHeight=leading.round(3).tolist(),
        photo='np45',region='rim',turnout=[403965,3986051],
        interpretation='Candidate from the turnout, looking northeast. Top two shelves interpreted from high returns and NPS photography. Some echoes may be shrubs. Do not use as a surveyed feature boundary.')
    write(DATA/'outcrop.json',index)
    old=read('data/laser.json')['files']
    print('Section',len(points),'returns. Peak',leading,'from',len(cap),'echoes. Additional source ids',len(index['files'].keys()-old.keys()))

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path,help='separate source directory')
    collect(parser.parse_args().cache)

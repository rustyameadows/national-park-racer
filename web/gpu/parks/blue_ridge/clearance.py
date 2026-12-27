"""Sweep the playable width of each published road and its access spurs."""
import argparse
from pathlib import Path
import json
import sys

import numpy as np
from scipy.spatial import cKDTree

from survey import PARKS, ROOT
from itinerary import Trip

sys.path.insert(0,str(ROOT/'web/gpu'))
from assetio import read_block


def sweep(path,colliders):
    # Evaluate the solid's full footprint on the local cross-section. A
    # bridge can share XZ with a path. Reject only vertical overlaps with
    # the handoff height used in RidgeGround.push().
    distance,i=cKDTree(path.p).query(colliders[:,:2],distance_upper_bound=12)
    within=np.flatnonzero(distance<12)
    d=distance[within]
    c=colliders[within]
    k=i[within]
    edge=path.width[k]
    across=((c[:,:2]-path.p[k])*path.right[k]).sum(axis=1)
    h=path.y[k]+path.bank[k]*across+.15
    # Bridge posts and tunnel curbs intentionally stand on the shoulder.
    # Reserve the outermost 60 cm for the rail, including the toe.
    # The last post lies on the half-metre sample *at* a material seam.
    from scipy.ndimage import maximum_filter1d
    deck=maximum_filter1d(path.structure,7)
    setback=np.where(deck[k]!=0,.60,.13)
    hit=(c[:,3]>h)&(c[:,2]<h+1.35)&(d-c[:,4]<edge-setback)
    if not hit.any():return 0
    ix=np.flatnonzero(hit)
    print(path.name, len(ix),'incursions',np.round(np.c_[path.axis[k],c[:,0:2],c[:,4],d-edge-c[:,4]][ix[:15]],2).tolist())
    return len(ix)


def check(root,code):
    trip=Trip(code)
    data=json.loads((root/(code+'-ridge.json')).read_bytes())
    solids=np.frombuffer(read_block(data['geometry']['solids'],root),'<f4').reshape(-1,5)
    faults=sum(sweep(road,solids) for area in trip.areas for road in area.roads)
    print(code,len(solids),'colliders',faults,'inside road space')
    return faults


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source',type=Path,nargs='?',default=ROOT/'web/gpu/bundles')
    parser.add_argument('--only',choices=PARKS,nargs='+')
    args=parser.parse_args()
    sys.exit(int(bool(sum(check(args.source,code) for code in args.only or PARKS))))

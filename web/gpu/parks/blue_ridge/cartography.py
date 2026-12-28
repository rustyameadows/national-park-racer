#!/usr/bin/env python3
"""Relief and elevation profiles for the Road Trips map. No road between stops."""
import argparse
import hashlib
import json
from pathlib import Path
import struct
import zlib

import numpy as np

from survey import distances, interp, panorama, SCALE
from itinerary import Trip, timing
from land import Plate, skyline

# The Smokies card follows the trail on the Explore plate. The distinct
# historic GRSM circuit has its own world space, timing and scenery.
STUDIES={
    'SHEN':('skyline-drive',4,732,16),
    'ABBT':('peaks-of-otter',1,148,8),
    'LINN':('linn-cove-viaduct',3,482,12),
    'SMKY':('great-smoky-mountains',1,162,32),
}


def line(trip,rows=None):
    if trip.race:
        v,_,meta=timing(trip,rows)
        start=meta['apron']
        p=v[start:start+meta['count']+1,:3].astype(float)/SCALE
        if not meta['stage']: p=np.vstack([p,p[0]])
    else:
        r=trip.areas[0].main
        p=r.pos(r.axis)
    s=distances(p[:,[0,2]])
    q=np.linspace(0,s[-1],max(900,round(s[-1]/3)))
    points=interp(q,s,p)
    points[:,1]+=trip.origin[2]
    # The profile measures the road surface, even under or above the earth.
    return np.round(np.column_stack((q,points)),2)


def tile(plates,far,low,high,pitch,buffer,water=-.5,ticks=10,sea_level=None):
    x0,z0=(np.floor(low/pitch).astype(int)*pitch).tolist()
    X,Z=(np.ceil(high/pitch).astype(int)*pitch).tolist()
    x,z=np.meshgrid(np.arange(x0,X,pitch)+pitch*.5,np.arange(z0,Z,pitch)+pitch*.5)
    h=skyline(x,z,far)
    lake=np.zeros_like(x,bool)
    for p in plates:
        sel=(x>=p.x)&(x<p.X)&(z>=p.z)&(z<p.Z)
        if not sel.any(): continue
        h[sel]=p.field(x[sel],z[sel])
        i,j=np.rint([(z[sel]-p.z)/p.pitch,(x[sel]-p.x)/p.pitch]).astype(int)
        wet=p.kind[i,j]==80
        if water is not None: h[sel]=np.where(wet,water,h[sel])
        lake[sel]=wet
    h+=plates[0].area.origin[2]
    # A desk view shows the water surface, not the seafloor. The seabed
    # comes from two overlapping resolutions and can step at their seam.
    if sea_level is not None:
        np.maximum(h,sea_level,out=h)
    raw=np.rint((h+256)*ticks)
    assert raw.min()>0 and raw.max()<32768 and max(raw.shape)<=4096
    u=raw.astype('<u2')
    u[lake]|=32768
    u[:,1:]-=u[:,:-1]
    chunk=zlib.compress(u.tobytes(),9)
    row=dict(x0=x0,z0=z0,pitch=pitch,width=x.shape[1],height=x.shape[0],low=round(float(h.min()),2),
             high=round(float(h.max()),2),offset=len(buffer),size=len(chunk))
    buffer.extend(chunk)
    return row


def build(cache,output):
    blob=bytearray()
    data={}
    for key,(slug,pitch,pad,other) in STUDIES.items():
        trip=Trip(key)
        far=panorama(key,cache)
        plates=[Plate(a,far,cache) for a in trip.areas]
        stations=line(trip)
        xz=stations[:,[1,3]]
        route=tile(plates,far,xz.min(axis=0)-pad,xz.max(axis=0)+pad,pitch,blob)
        bounds=np.array([p.bounds for p in plates])
        whole=tile(plates,far,bounds[:,:2].min(axis=0),bounds[:,2:].max(axis=0),other,blob)
        data[slug]=dict(stations=stations.tolist(),route=route,whole=whole)
        print(slug,len(stations),stations[-1,0],stations[:,2].min(),stations[:,2].max())
    header=json.dumps(data,allow_nan=False,separators=(',',':')).encode()
    out=b'PBR1'+struct.pack('<I',len(header))+header+blob
    output.write_bytes(out)
    print(output,len(out),hashlib.sha256(out).hexdigest())


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    parser.add_argument('output',type=Path)
    args=parser.parse_args()
    build(args.cache,args.output)

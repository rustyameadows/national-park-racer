#!/usr/bin/env python3
"""Build portable Blue Ridge packs into a fresh scratch directory."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import sys
import time

import numpy as np
from scipy.ndimage import map_coordinates

from survey import ROOT, FIELD, PARKS, POINTS, SCALE, read
sys.path.insert(0,str(ROOT/'web/gpu'))
import assetio
from itinerary import Trip, timing
from land import Plate, pack_h, panorama, skyline
from geometry import Gallery
from roads import pavement
import forest
from places import buildings
import signs
import surface
from creeks import drain
from finds import outpost


def store(a):
    return blocks.store(np.ascontiguousarray(a),predict=True)


def relief(x,z,plates,far):
    h=skyline(x,z,far)
    kind=np.zeros(x.shape,'u1')
    for p in plates:
        sel=(x>=p.x)&(x<=p.X)&(z>=p.z)&(z<=p.Z)
        if not sel.any():continue
        i=(z[sel]-p.z)//p.pitch
        j=(x[sel]-p.x)//p.pitch
        h[sel]=p.y[i,j]
        kind[sel]=np.where(p.kind[i,j]==80,80,0)
    # Same delta rows and metres above sea level as the shared atlas.
    t=np.clip(np.rint((h+128+plates[0].area.origin[2])*12),0,65535).astype('<u2')
    t[:,1:]-=t[:,:-1]
    data=np.zeros((*h.shape,3),'u1')
    data[:,:,:2].view('<u2')[:,:,0]=t
    data[:,:,2]=kind
    return store(data.reshape(-1,3))


def atlas(trip,plates,far):
    guides=[];data=[];first=0
    for stop,g in trip.guides:
        guides.append(dict(stop=stop['i'],title=stop['name'],span=float(g[-1,2]),heading=stop['heading'],first=first,count=len(g)))
        data.append(g)
        first+=len(g)
    samples=np.vstack(data)
    borders=np.array([p.bounds for p in plates])
    x,z=map(int,2048*np.floor((borders[:,:2].min(axis=0)-128)/2048))
    X,Z=map(int,2048*np.ceil((borders[:,2:].max(axis=0)+128)/2048))
    ridges=relief(*np.meshgrid(np.arange(x,X+1,128),np.arange(z,Z+1,128)),plates,far)
    cells={}
    for row,n in enumerate(range(z,Z,2048)):
        for col,e in enumerate(range(x,X,2048)):
            if not any(e<p.X and e+2048>p.x and n<p.Z and n+2048>p.z for p in plates): continue
            key=str(row*((X-x)//2048)+col)
            cells[key]=relief(*np.meshgrid(np.arange(e,e+2049,8),np.arange(n,n+2049,8)),plates,far)
    names=[];lines=[]
    def add(points,kind,name):
        if name not in names:names.append(name)
        lines.append(dict(kind=kind,name=names.index(name),xy=np.round(points.ravel(),2).tolist()))
    for p in plates:
        l,t,r,b=p.limit
        add(np.array([[l,t],[r,t],[r,b],[l,b],[l,t]]),0,p.area.name)
        for road in p.area.roads:
            points=road.p
            step=14 if road.half>3.6 else 5
            add(np.vstack([points[:-1:step],points[-1]]),1 if road.half>=3 else 2,road.title)
    result=dict(version=1,code=trip.code,utm=trip.origin,bounds=[x,z,X-x,Z-z],coarse=128,
                stops=trip.stops,camps=[],guides=guides,names=names,lines=lines,
                landmarks=trip.landmarks,ridges=ridges,cells=cells,
                sha256=hashlib.sha256(samples.tobytes()).hexdigest())
    return result,store(samples)


def support(g,p):
    """Rows follow the mesh axis. Section breaks are explicit, never joined."""
    result=[]
    for r in p.area.roads:
        # Share the rover surface vocabulary with the game. The mesh
        # palette has different numbers and both gravel and dirt use ochre.
        pavement=getattr(r,'road_contact',5 if r.name in ('tunnel','viaduct','descent','fork','cove') else 3)
        path=getattr(r,'path_contact',6 if r.name in ('lake','Cable Mill') else 1)
        contact=np.choose(r.kind,[0,pavement,path,2,getattr(r,'gravel_contact',3)])
        line=np.c_[r.p[:,0],r.y,r.p[:,1],r.bank,r.width,contact,r.structure,np.full(len(r.p),2 if r is p.area.main or getattr(r,'through',False) else 1)]
        line[-1,-1]=0
        result.append(line)
    if hasattr(p,'platform'):
        line=np.column_stack((p.platform,np.tile([0.,2.4,2.,1.,1.],(len(p.platform),1))))
        line[-1,-1]=0
        result.append(line)
    return store(np.vstack(result).astype('<f4'))


SUN={'SHEN':[.75,.57,-.32],'ABBT':[.49,.76,-.44],'LINN':[-.73,.55,.39],'SMKY':[-.47,.65,-.59]}


def build(code,cache):
    start=time.monotonic()
    t=Trip(code)
    far=panorama(code,cache)
    plates=[Plate(a,far,cache) for a in t.areas]
    g=Gallery()
    for p in plates:drain(g,p)
    chart,guides=atlas(t,plates,far)
    forest.install(g)
    signs.raceway(g,t)
    ranger=outpost(g,t,plates)
    areas=[]
    for p in plates:
        for r in p.area.roads:pavement(g,r,p)
        buildings(g,p)
        signs.guideposts(g,p)
        signs.parapets(g,p)
        forest.plant(g,p)
        surface.outlying(g,p)
        surface.cover(g,p)
        if p.area.name=='peaks':
            from geometry import grid
            x,z=np.meshgrid(np.arange(-186,234,4.),np.arange(-194,218,4.))
            g.static(grid(np.stack((x,x*0-.50,z),axis=-1),'287b78',7))
        areas.append(dict(name=p.area.name,bounds=p.bounds,limit=p.limit,pitch=p.pitch,field=store(p.bytes()),
                          road=support(g,p)))
    race=None
    if t.race:
        trace,banks,meta=timing(t)
        race=dict(profile=meta,trace=store(trace),bank=store(banks))
    # The existing pin mesh is shared. Keep its exact pages in a fresh
    # export, without inheriting Amboy's journal or contact data.
    ref=assetio.catalogue('AMBO')
    files={name:ref['files'][name] for name in ['vb','ib']}
    if race:
        shared={chunk[0] for block in files.values() for chunk in assetio.chunks(block)}
        assetio.copy_files(assetio.BUNDLES,Path.cwd(),shared)
    pin=dict(name=code,version=3,scale=SCALE,stage=True,regionOnly=True,openJournal=True,
             sun=SUN[code],map=[*chart['bounds'],1],files=files,instances=ref['instances'],draws=ref['draws'],pages=[])
    out=dict(version=1,code=code,outpost=ranger,name=t.title,park=t.park,sun=SUN[code],utm=t.origin,areas=areas,
             race=race,atlas=chart,guides=guides,pin=pin if race else None,
             horizon=dict(x=far[0],z=far[1],field=store(pack_h(far[2]).reshape(-1))),geometry=dict(g.bake(store),fabric=store(surface.fabric())))
    blocks.save(code+'-ridge',out)
    print(code,'atlas',chart['bounds'],len(chart['cells']),len(chart['lines']),len(t.stops),len(t.guides),
          sum(len(r[1]) for r in t.guides),len(chart['landmarks']),t.stops[0]['x'],t.stops[0]['z'],t.stops[0]['heading'],
          'time',round(time.monotonic()-start,1),flush=True)
    return t.seen


if __name__=='__main__':
    arg=argparse.ArgumentParser(description=__doc__)
    arg.add_argument('cache',type=Path)
    arg.add_argument('output',type=Path)
    arg.add_argument('--only',choices=PARKS,nargs='+')
    args=arg.parse_args()
    cache=args.cache.resolve()
    target=args.output.resolve()
    if target.exists() and any(target.iterdir()):arg.error('Use a new output directory')
    if ROOT in target.parents or ROOT in cache.parents:arg.error('Use a scratch directory outside the checkout')
    target.mkdir(exist_ok=True,parents=True)
    os.chdir(target)
    sys.path.insert(0,str(ROOT/'web/gpu/build'))
    import blocks
    blocks.ROOT=target
    blocks.DATA=target/'pages'
    blocks.DATA.mkdir(exist_ok=True)
    used=set()
    for code in (args.only or PARKS):used.update(build(code,cache))
    if not args.only:assert set(POINTS)==used

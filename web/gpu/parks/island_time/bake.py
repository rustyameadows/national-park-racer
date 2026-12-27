#!/usr/bin/env python3
"""Build the four Island Time catalogues and their common volcano district."""
import argparse
import os
from pathlib import Path
import sys
from time import monotonic

import numpy as np
from voyage import ROOT, TITLES, WINDOWS, ITEMS, Island, Journey, SCALE
from earth import Earth, panorama, pack_h
from geometry import Gallery
from routes import paving, fence, race_dress, wayfinding
from finds import outpost
import surface
import basalt
import caldera
import chart as cartography
import water
import stones
import canopy
import broadleaf
import vegetation
import uplands
import peninsula
from harbour import gardens
from clearways import inspect
from biome import Biome, flanks
import assemble
import assetio

SUN={'AKAK':[.72,.67,.19],'HILO':[-.64,.71,.28],
     'HAVO':[.29,.66,.70],'COCR':[.29,.66,.70]}


def contacts(g):
    """Return ranges into the exact static meshes, ahead of instancing.

    Never treat the falling sheet as a walkable slope. Include both cliffs,
    the banks and water under the bridges, where the forest grid is coarse.
    """
    runs=[]
    first=0
    seen=set()
    for (v,ix),*rest in g.views:
        if id(v) in seen:raise ValueError('Repeated static panel')
        seen.add(id(v))
        kind=int(v[0,12])
        if kind in (30,32,33) or (kind==7 and v[:,1].min()>-217.):
            assert np.all(v[:,12]==kind)
            runs.append([first,len(ix),kind])
        first+=len(ix)
    return runs


def crust(g,store):
    """Mark the two full-resolution meshes and their placed copies.

    The driver and the free camera must meet the same tilted lava as the
    renderer. Refer to the exported vertices, faces and transforms directly.
    Coarser views of each group share the same instances.
    """
    tables={}
    def keep(data):
        page=store(data)
        tables[id(page)]=data
        return page
    out=g.bake(keep)
    v,ix,rows=[tables[id(out[k])] for k in ('v','i','rows')]
    kinds=v[:,28:30].copy().view('<u2').ravel()
    rows=rows[(rows[:,11]==0)&(rows[:,10]==0)]
    rows=rows[kinds[ix[rows[:,0].astype(int)]]==31,:4].astype(int)
    result=[]
    for first,n,start,length in rows.tolist():
        if result and first==result[-1][0]:
            assert n==result[-1][1] and start==result[-1][2]+result[-1][3]
            result[-1][3]+=length
        else:
            assert np.all(kinds[ix[first:first+n]]==31)
            result.append([first,n,start,length])
    count=sum(len(a) for (model,mode,end),chunks in g.groups.items()
              if model in ('flow0','flow1') for a in chunks)
    if len(result)!=2 or sum(r[3] for r in result)!=count:
        raise ValueError('Incomplete lava contact ranges')
    print('cooled lava contacts',result,flush=True)
    return out,result


def study(code,cache,store,blocks):
    # The summit and coast use byte-identical geometry, road supports and
    # horizon. Both entries have their own origins on the common roads,
    # race trace, local letters, departures and guide paths.
    start=monotonic()
    area=Island(code)
    jobs=[Journey(k,area) for k in (['HAVO','COCR'] if code=='HAVO' else [code])]
    far=panorama(area)
    p=Earth(area,far,cache)
    g=Gallery()
    g.spacing={}
    stones.install(g,p.code)
    water.install(g,p)
    for road in area.roads:paving(g,road,p)
    fence(g,p)
    wayfinding(g,p)
    for trip in jobs:race_dress(g,trip)
    desks={}
    for trip in jobs:
        # The shared park has a single staffed return window. The delivery
        # point stays put, while its search list changes with the visit.
        desks[trip.code]=outpost(g if not desks else Gallery(),trip,[p],WINDOWS[trip.code],ITEMS[trip.code])
    bio=Biome(area)
    canopy.install(g,p.code)
    if p.code=='HILO':
        gardens(g,p)
        peninsula.install(g,p)
    if p.code=='AKAK':uplands.install(g,p)
    if p.code=='HAVO':
        caldera.fumaroles(g,p)
        caldera.ahu(g,p)
    vegetation.plant(g,p,bio)
    inspect(area,np.vstack(g.solids))
    surface.cover(g,p)
    panels=contacts(g) if code=='AKAK' else []
    scene,plates=crust(g,store) if code=='HAVO' else (g.bake(store),[])
    geometry=dict(scene,fabric=store(surface.fabric()),habitat=store(bio.bytes()),flanks=store(flanks()),
                  canopy=store(broadleaf.blades()))
    if p.code=='HAVO':
        import strata
        geometry['basalt']=store(basalt.material())
        geometry['strata']=store(strata.material())
        geometry['summit']=store(strata.summit())
        geometry['relief']=store(p.insets.data)
    fields=[dict(name=area.name,bounds=p.bounds,limit=p.limit,pitch=p.pitch,
                 field=store(p.bytes()),road=assemble.support(g,p))]
    horizon=dict(x=far[0],z=far[1],heightUnit=.25,field=store(pack_h(far[2]*.25).reshape(-1)))
    if far[2].shape!=(2049,2049):
        horizon.update(columns=far[2].shape[1],rows=far[2].shape[0])
    # The menu model is the existing Parkbound pin. Cite its exact exported
    # bytes rather than duplicating an unrelated terrain or set of actors.
    ref=assetio.catalogue('AMBO')
    files={name:ref['files'][name] for name in ('vb','ib')}
    assetio.copy_files(assetio.BUNDLES,Path.cwd(),{c[0] for v in files.values() for c in assetio.chunks(v)})
    paper=None
    for trip in jobs:
        key=trip.code
        chart,guides=assemble.atlas(trip,[p],far)
        cartography.describe(chart,area)
        if paper is None:paper=cartography.paint(p,bio,chart['bounds'],store)
        chart['paper']=paper
        trace,bank,profile=trip.trace()
        race=dict(profile=profile,trace=store(trace),bank=store(bank))
        pin=dict(name=key,version=3,scale=SCALE,stage=True,regionOnly=True,openJournal=True,
                 sun=SUN[key],map=[*chart['bounds'],1],files=files,instances=ref['instances'],draws=ref['draws'],pages=[])
        out=dict(version=1,code=key,outpost=desks[key],name=trip.title,park=trip.park,sun=SUN[key],
                 utm=trip.origin,areas=fields,race=race,atlas=chart,guides=guides,pin=pin,
                 horizon=horizon,geometry=geometry)
        if panels:out['banks']=panels
        if plates:out['floes']=plates
        blocks.save(key+'-ridge',out)
        print(key,chart['bounds'],len(chart['cells']),len(chart['lines']),len(trip.stops),len(trip.guides),
              sum(len(r[1]) for r in trip.guides),len(chart['landmarks']),trip.stops[0],
              'elapsed',round(monotonic()-start,1),flush=True)


def main():
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('destination',type=Path)
    cli.add_argument('--only',choices=['AKAK','HILO','HAVO'],nargs='+')
    args=cli.parse_args()
    dst=args.destination.resolve()
    cache=args.cache.resolve()
    for path in (dst,cache):
        if path==ROOT or ROOT in path.parents:cli.error('Use a location outside the checkout.')
    if dst.exists() and any(dst.iterdir()):cli.error('Use a new output folder.')
    cache.mkdir(parents=True,exist_ok=True)
    dst.mkdir(parents=True,exist_ok=True)
    os.chdir(dst)
    sys.path.insert(0,str(ROOT/'web/gpu/build'))
    import blocks
    blocks.ROOT=dst
    blocks.DATA=dst/'pages'
    blocks.DATA.mkdir()
    assemble.blocks=blocks
    for code in args.only or ['AKAK','HILO','HAVO']:
        study(code,cache,assemble.store,blocks)


if __name__=='__main__':main()

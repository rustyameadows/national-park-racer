#!/usr/bin/env python3
"""Bake the three Washington districts into an isolated export."""
import argparse
import os
from pathlib import Path
import sys
from time import monotonic
import numpy as np

from country import ROOT, PLAY, AREA, LAND, Country, SCALE
from journeys import Visit, ITEMS, WINDOWS
from pacific import Relief
from land import pack_h
from geometry import Gallery
from finds import outpost
from clearance import sweep
import travel,scatter,shade,evergreen,waters,buildings,wayside
from structures import crossings
from crossing import terminals,vessel,crossing
sys.path.append(str(ROOT/'web/gpu/parks/grand_canyon'))
from exposure import exposure
import atlas
import surface
import assemble
import assetio

SUN=dict(DIAB=[-.583,.611,.535],DECP=[-.782,.53,-.326],EBEY=[-.593,.614,.521])

def build(a,p,jobs,blocks):
    store=assemble.store
    g=Gallery()
    g.spacing={}
    travel.paving(g,p)
    travel.signs(g,p)
    desks={}
    for trip in jobs:
        travel.race(g,trip)
        desks[trip.code]=outpost(g,trip,[p],WINDOWS[trip.code],ITEMS[trip.code])
    crossings(g,p)
    buildings.install(g,p)
    wayside.install(g,p)
    if a.zone=='pra':
        terminals(g,p)
        vessel(g)
    waters.install(g,p)
    scatter.install(g,p)
    shade.contacts(p,g)
    solids=np.vstack(g.solids)
    if (not np.all(np.isfinite(solids)) or np.any(solids[:,2]>=solids[:,3]) or
            np.any((solids[:,4]<.01)|(solids[:,4]>16))):
        raise ValueError('Invalid height or radius on a collision cylinder')
    if sum(sweep(r,solids) for r in a.roads):
        raise ValueError('Clear every road before export')
    print(len(solids),'solid contacts clear',flush=True)
    contacts=waters.contacts(g)
    geometry=dict(g.bake(store),fabric=store(surface.fabric()),relief=store(p.relief()),
                  habitat=store(p.basin.habitat()),canopy=store(evergreen.groundcover()))
    geometry["flanks"]=store(exposure(p,SUN[jobs[0].code]))
    assert all(SUN[t.code]==SUN[jobs[0].code] for t in jobs)
    fields=[dict(name=a.name,bounds=p.bounds,limit=p.limit,pitch=p.pitch,
                 field=store(p.bytes()),road=assemble.support(g,p))]
    far=p.far
    # Distant posts in these scenes extend beyond the normal 2048 m
    # encoding. Preserve full peaks and exact 32 m seam samples.
    horizon=dict(x=far[0],z=far[1],heightUnit=p.farUnit,field=store(pack_h(far[2]*.5).ravel()),
                 columns=far[2].shape[1],rows=far[2].shape[0])
    ref=assetio.catalogue('AMBO')
    files={name:ref['files'][name] for name in ('vb','ib')}
    assetio.copy_files(assetio.BUNDLES,Path.cwd(),{c[0] for v in files.values() for c in assetio.chunks(v)})
    common=atlas.chart(p,store)
    for trip in jobs:
        key=trip.code
        chart,guides=atlas.itinerary(common,trip,store)
        race=None
        if trip.race:
            trace,bank,profile=trip.trace()
            race=dict(profile=profile,trace=store(trace),bank=store(bank))
        # The pin's stage flag selects streamed scenery even on a loop.
        # Only the timing profile determines laps and the finish rule.
        pin=dict(name=key,version=3,scale=SCALE,stage=True,regionOnly=True,openJournal=True,
                 sun=SUN[key],map=[*chart['bounds'],1],files=files,instances=ref['instances'],draws=ref['draws'],pages=[])
        out=dict(version=1,code=key,outpost=desks[key],name=trip.title,park=trip.park,sun=SUN[key],
                 utm=a.origin,areas=fields,race=race,atlas=chart,guides=guides,pin=pin if race else None,
                 horizon=horizon,geometry=geometry,banks=contacts)
        if key=='EBEY':out['crossing']=crossing()
        blocks.save(key+'-ridge',out)
        print(key,round(profile['length_gps'],3) if race else 'explore',trip.stops[0],flush=True)

def main():
    start=monotonic()
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('destination',type=Path)
    cli.add_argument('--surveys',type=Path,help='Also write the terrain preview file')
    cli.add_argument('--only',nargs='+',choices=LAND)
    args=cli.parse_args()
    path=args.destination.resolve()
    survey=args.surveys.resolve() if args.surveys else None
    if path==ROOT or ROOT in path.parents or (path.exists() and any(path.iterdir())):
        cli.error('Use an empty scratch directory outside the checkout.')
    path.mkdir(parents=True,exist_ok=True)
    os.chdir(path)
    sys.path.insert(0,str(ROOT/'web/gpu/build'))
    import blocks
    blocks.ROOT=path
    blocks.DATA=path/'pages'
    blocks.DATA.mkdir()
    assemble.blocks=blocks
    import gc
    buf=bytearray()
    table={}
    for zone in args.only or LAND:
        a=Country(zone)
        p=Relief(a)
        jobs=[Visit(k,a) for k in PLAY if AREA[k]==zone]
        build(a,p,jobs,blocks)
        if survey:atlas.studies(p,jobs,buf,table)
        del a,p,jobs
        gc.collect()
        print(zone,'finished',round(monotonic()-start,1),flush=True)
    if survey:atlas.write(table,buf,survey)
    print('elapsed',round(monotonic()-start,1))
if __name__=='__main__':main()

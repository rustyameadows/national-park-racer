#!/usr/bin/env python3
"""Bake all four Grand Staircase visits together into an isolated export."""
import argparse
import os
from pathlib import Path
import sys
from time import monotonic
import numpy as np

from country import ROOT, PLAY, AREA, LAND, Country, SCALE
from journeys import Visit, ITEMS, WINDOWS
from plateau import Relief, SUN
from land import pack_h
from geometry import Gallery
from finds import outpost
from clearance import sweep
import travel,stone,cascades,structures,camp,strata,gardens,landings
from exposure import exposure
import atlas
import surface
import assemble
import assetio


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
    stone.install(g,p)
    cascades.install(g,p)
    structures.install(g,p)
    camp.install(g,p)
    strata.install(g,p)
    landings.install(g,p)
    gardens.install(g,p)
    solids=np.vstack(g.solids)
    if sum(sweep(r,solids) for r in a.roads):
        raise ValueError('Clear every road before export')
    print(len(solids),'solid contacts clear',flush=True)
    contacts=cascades.contacts(g)
    geometry=dict(g.bake(store),fabric=store(surface.fabric()),relief=store(p.relief()),
                  habitat=store(p.basin.habitat()),canopy=store(gardens.botany.groundcover()))
    geometry["flanks"]=store(exposure(p,SUN[a.zone]))
    fields=[dict(name=a.name,bounds=p.bounds,limit=p.limit,pitch=p.pitch,
                 field=store(p.bytes()),road=assemble.support(g,p))]
    far=p.far
    horizon=dict(x=far[0],z=far[1],heightUnit=.0625,field=store(pack_h(far[2]).ravel()),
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
        # The three point-to-point races use regional scenery. The
        # Bryce map (AMPH) is paired with BRCA's original timing pack.
        pin=dict(name=key,version=3,scale=SCALE,stage=True,regionOnly=True,openJournal=True,
                 sun=SUN[a.zone],map=[*chart['bounds'],1],files=files,instances=ref['instances'],draws=ref['draws'],pages=[])
        out=dict(version=1,code=key,outpost=desks[key],name=trip.title,park=trip.park,sun=SUN[a.zone],
                 utm=a.origin,areas=fields,race=race,atlas=chart,guides=guides,pin=pin if race else None,
                 horizon=horizon,geometry=geometry,banks=contacts)
        blocks.save(key+'-ridge',out)
        print(key,round(profile['length_gps'],3) if race else 'existing BRCA',trip.stops[0],flush=True)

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

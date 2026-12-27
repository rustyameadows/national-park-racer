"""Deterministic environmental foley, using the existing Explore sound bank.

Run alone from a fresh interpreter. breeze owns one seeded random stream
across both beds. All envelopes wrap and all output is nonmusical noise.
"""
import numpy as np
from ridge_ambience import water, stereo, mod, place, ticks, RATE, uniform, rise, band


def trade_surf():
    n=28*RATE
    # A loose sequence of surges, each with a much longer wash back across
    # the hard shelf. Keep the sub-band diffuse under the kart and the UI.
    x=stereo(n,48,530,.71,.56)*(.16+.042*mod(n,[1,5,7])[:,None])
    x+=stereo(n,620,4020,.51,.87)*(.051+.018*mod(n,[3,8,13,20])[:,None])
    for at in [0,4.7,11.5,15.1,21.4,25.0]:
        level=uniform(.64,1.2)
        for j in range(5):
            pan=uniform(-.95,.95)
            start=at+uniform(0,.96)
            t=ticks(6.7)
            front=band(len(t),47,287,.47)*rise(t,.084,uniform(.44,.86))
            foam=band(len(t),353,4100,.35)*rise(t,.19,uniform(.54,1.12))
            undertow=band(len(t),120,1620,.6)*rise(t,.54,1.22)
            place(x,level*front*.24,start,pan)
            place(x,level*foam*.18,start+.12,pan*.95)
            place(x,level*undertow*.14,start+1.33,pan*.77)
    water('island_surf',x)


def vents():
    n=20*RATE
    # Low pressure release followed by broadband hiss in short, overlapping
    # breaths. Leave room above and below this layer for the existing wind.
    x=stereo(n,474,3870,.43,.72)*(.22+.06*mod(n,[2,5,8])[:,None])
    for j in range(14):
        t=ticks(3.7)
        length=uniform(.18,.75)
        pan=uniform(-.89,.89)
        vapor=band(len(t),1280,8120,.11)*rise(t,.094,length)
        body=band(len(t),270,1400,.56)*rise(t,.049,length)
        place(x,(vapor*.81+body*.57)*uniform(.39,.89),uniform(0,n/RATE),pan)
    water('island_vents',x)


if __name__=='__main__':
    trade_surf()
    vents()

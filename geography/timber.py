"""Rebuild the race timbers. Requires NumPy and SciPy.

The tile covers 1.28 x 3.20 metres. U is across the board, V along it.
Channels are dry grain brightness, roughness, surface height and exposed wood.
Run from a development checkout with python3 geography/timber.py.
"""
from pathlib import Path
import zlib

import numpy as np
from scipy.ndimage import map_coordinates

S = 2048
rng = np.random.default_rng(78134)
v, u = np.mgrid[:S, :S].astype('f') / S
t = 2 * np.pi


def saturate(a):
    return np.clip(a, 0, 1)


def noise(x, y, coord=u, along=v):
    values = rng.standard_normal((y, x), dtype='f')
    return map_coordinates(values, (along*y, coord*x), order=1, mode="grid-wrap")


# A shallow cut through alternating hard latewood and pale earlywood. Slightly
# different annual increments make grain wander and double back across a board.
cut = u + .0067*noise(5, 6) + .00142*noise(9, 18) + .00056*noise(14, 37)
depth = .072 + .011*noise(6, 5) + .0035*noise(13, 10)
stump = np.zeros_like(u)
damage = np.zeros_like(u)
centre = np.zeros_like(u)
# Branch knots divert the fibres to each side before rejoining the main grain.
for _ in range(15):
    a, b = rng.random(2).astype('f')
    r = np.float32(rng.uniform(.011, .037))
    dx = ((u-a+.5) % 1-.5)*1.28/r
    dy = ((v-b+.5) % 1-.5)*3.2/r
    dx += dy*np.float32(rng.uniform(-.13, .13))
    rho = np.hypot(dx, dy*.88) + .06*np.sin(4*dx+dy)
    cut -= .71*dx*r*np.exp(-.065*dx**2-.012*dy**2)
    inside = saturate((1.3-rho)*4)
    edge = np.exp(-89*(rho-1.08)**2)
    ring = .5+.5*np.cos(19*rho+np.sin(8*dy))
    centre += inside + edge*.6
    stump += inside*(.05+.18*ring+.07*np.exp(-6*rho**2))+.25*edge
    damage += .25*np.exp(-40*(rho-.94)**2)
# Repeat longitudinal cuts through the bole. Both slopes approach the
# boundary with matching phase so the growth rings wrap on long uprights.
dist = .041*np.sin(t*cut*2)
ring_dist = np.sqrt(dist**2+(.47*depth)**2)
phase = ring_dist*1100 + 1.74*noise(18, 4) + .26*noise(25, 28)
phase += .15*noise(173, 114, cut)
late = (.5+.5*np.cos(phase))**3
broad = noise(18, 9, cut)
strand = noise(167, 15, cut)
split = noise(519, 45, cut)
fuzz = noise(940, 220, cut)
dust = rng.standard_normal((S, S), dtype='f')
filament = .43*strand+.45*split+.28*fuzz
checks = saturate((noise(368, 9, cut)+.21*noise(135, 6)-1.415)*2.4)
pores = saturate((fuzz+.35*dust-1.27)*2.1)
damage += checks*.42+pores*.22
# Saw kerfs are finer, shallower and mostly perpendicular to the grain.
saw = np.cos(t*(v*649+.41*np.sin(t*u*2)+noise(24, 41)*.15))
grain = .569+.074*broad+.096*filament-.19*late-.035*np.sin(phase)+.019*dust+.013*saw
grain = grain*(1.-.44*centre)-stump-.86*damage
height = .54+.079*filament+.044*late-.43*stump-.65*damage+.031*saw+.023*dust
rough = .715-.07*late+.175*damage+.038*filament+.042*dust
# The long lifted fibres chip more easily where the paint has thinned.
wear = .62*noise(78, 26, cut)+.27*filament+.34*noise(311, 192, cut)+.23*dust
wear = saturate((wear-.739)*2.65+damage*2.21)
packed = np.stack([grain, rough, height, wear], axis=2)
tile = (np.rint(saturate(packed)*63).astype(np.uint8)*4).tobytes()
out = Path(__file__).resolve().parents[1]/'timber.dat'
out.write_bytes(zlib.compress(tile, 6))

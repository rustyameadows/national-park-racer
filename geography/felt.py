"""Comb short curled strands into a tile of undyed felt for the flags.

One 180 mm square of pile. The single-channel field controls the brightness
and surface normal of the matted fibres. Rebuild with NumPy and SciPy.
"""
from pathlib import Path
import zlib

import numpy as np
from scipy.ndimage import gaussian_filter

rng = np.random.default_rng(53762)
count = 42000
size = 1024
nap = np.zeros((size, size), dtype='f')
shade = rng.uniform(-1., 1., count)
angle = rng.uniform(0., np.pi*2., count)
curve = rng.uniform(-1.5, 1.5, count)
length = rng.uniform(8., 48., count)
x, y = rng.uniform(0., size, (2, count))
for s in np.linspace(0., 1., 61):
    a = angle+curve*np.sin(s*np.pi)
    x += length/60.*np.cos(a)
    y += length/60.*np.sin(a)
    ix = x.astype('i')
    iy = y.astype('i')
    for dx in range(2):
        for dy in range(2):
            w = (1.-np.abs(x-ix-dx))*(1.-np.abs(y-iy-dy))
            np.add.at(nap, ((iy+dy) % size, (ix+dx) % size), w*shade*length/60.)
nap = gaussian_filter(nap, .56, mode='wrap')
felt = nap/nap.std()*.14
# Soft compressed and raised patches seen at a little more distance.
for scale, power in [(2.75, .082), (11, .055), (68, .062)]:
    z = gaussian_filter(rng.standard_normal(nap.shape), scale, mode='wrap')
    felt += power*z/z.std()
raw = np.uint8(np.clip(127+felt*239, 0, 255)).tobytes()
(Path(__file__).resolve().parents[1]/'felt.dat').write_bytes(zlib.compress(raw))

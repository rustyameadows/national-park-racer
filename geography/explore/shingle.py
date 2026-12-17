"""Bake a tileable height and stone variation field for the Hoh gravel bars.

This is a small material, not geography. The original hydrography and the
vegetation rasters determine where it is used. Each output texel is RG8.
"""
from pathlib import Path
import numpy as np

SIDE = 768
SPAN = 5.12  # metres
RNG = np.random.default_rng(714913)


def shingle():
    height = np.zeros((SIDE, SIDE), np.float32)
    tone = np.zeros_like(height)
    # Vary stone sizes across six overlapping distributions. The visible
    # surface is the upper envelope, so small grains fit between the cobbles.
    for radius, count in ((23, 102), (14, 427), (9, 1472), (5, 5202),
                          (3, 12948), (2, 46320)):
        half = round(radius * 1.62)
        k = np.arange(-half, half + 1, dtype=np.float32)
        dz, dx = np.meshgrid(k, k, indexing='ij')
        dx, dz = dx[None], dz[None]
        for first in range(0, count, 1024):
            n = min(count - first, 1024)
            def draw(a, b):
                return RNG.uniform(a, b, (n, 1, 1)).astype(np.float32)
            x = draw(0, SIDE)
            z = draw(0, SIDE)
            angle = draw(-1.35, 1.17)
            s, c = np.sin(angle), np.cos(angle)
            length = draw(.68, 1.34) * radius
            width = length * draw(.40, .956)
            u = (dx*c + dz*s) / length
            v = (dz*c - dx*s) / width
            # Mild asymmetric flattening, bevelled shoulders and a tilt.
            u += draw(-.137, .12) * np.minimum(v*v, 1.0)
            q = u*u + v*v
            rim = np.clip(1.0 - q * (1.+draw(-.27,.15)*np.minimum(1.,abs(u*v))), 0., 1.)
            profile = rim**draw(.28, .68)
            rough = .11*u*draw(-1., 1.) + .12*v*draw(-1., 1.)
            y = width*draw(.25,.86)*profile*(1.+rough)
            row = (z+dz).astype(np.int32) % SIDE
            col = (x+dx).astype(np.int32) % SIDE
            np.maximum.at(height, (row, col), y)
            visible = (y>0.) & (y==height[row,col])
            value = draw(.18,.84)*(.68+profile*.32)
            tone[row[visible],col[visible]] = value[visible]
    # The shader decodes height in metres. Retain small grain variation
    # at 8-bit precision with a square-root transfer.
    g = np.sqrt(np.clip(height*SPAN/SIDE/.083, 0., 1.))
    channels = np.stack([g, tone], axis=2)
    return (channels*255.+.5).astype('u1')


if __name__ == '__main__':
    output = Path(__file__).resolve().parents[2] / 'explore' / 'OLYM_shingle.dat'
    shingle().tofile(output)
    print('Wrote', output)

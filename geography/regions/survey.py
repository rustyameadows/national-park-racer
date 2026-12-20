"""Read the regional surveys straight from the game's versioned WebGPU assets.

Only Python and NumPy are needed. The grids are in park metres, independent
of the display scale. Every read checks the same digest the game checks.
"""
from pathlib import Path
import sys

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2]/'web/gpu'))
from assetio import BUNDLES, EXPLORE, catalogue, check, read_block

LAYERS = {'cells': 2048, 'horizon': 8192}


def samples(data, width, stride):
    """Undo the per-row horizontal differences from the park encoder."""
    raw = np.frombuffer(data, 'u1').reshape(-1, width, stride)
    q = raw[:, :, 0].astype('<u2') | (raw[:, :, 1].astype('<u2') << 8)
    heights = np.cumsum(q, axis=1, dtype='<u2').astype('<f4') / 12 - 128
    return heights, raw[:, :, 2], raw[:, :, 3] if stride == 4 else None


class Survey:
    def __init__(self, code, root=BUNDLES):
        check(code in EXPLORE, 'No regional survey for '+code)
        self.root = Path(root)
        self.meta = catalogue(code+'-region', self.root)
        self.stands = catalogue(code+'-stands', self.root)
        self.verify()

    def verify(self):
        m = self.meta
        check(m['version'] == 2 and m['tile'] == 2048 and m['step'] == 8 and m['coarse'] == 128,
              'Incompatible terrain sampling')
        check(self.stands['version'] == 1 and self.stands['code'] == m['code'],
              'Different terrain and vegetation surveys')
        for layer, side in LAYERS.items():
            _, _, w, h = m['bounds']
            check(w % side == 0 and h % side == 0 and m[layer], 'Missing survey layer '+layer)
            check(all(0 <= int(i) < (w//side)*(h//side) and str(int(i)) == i for i in m[layer]),
                  'Bad survey tile ID in '+layer)

    def block(self, desc):
        return read_block(desc, self.root)

    def overview(self):
        m = self.meta
        shape = (m['bounds'][3]//128 + 1, m['bounds'][2]//128 + 1)
        elev, cover, _ = samples(self.block(m['files']['ridges']), shape[1], 3)
        check(elev.shape == shape, 'Bad overview grid')
        return elev, cover

    def vectors(self):
        def pairs(desc):
            return np.frombuffer(self.block(desc), '<i4').reshape(-1, 2)
        banks = self.stands['banks']
        return pairs(self.meta['files']['lines']), pairs(banks) if banks else None

    def plots(self):
        for s in self.stands['sites']:
            mask = np.frombuffer(self.block(s['samples']), 'u1').reshape(337, 337, 2)
            peaks = np.frombuffer(self.block(s['centers']), '<u2').reshape(-1, 3)
            yield {k: s[k] for k in ('x', 'z', 'name')}, mask, peaks

    def tile_id(self, x, z, layer='cells'):
        x0, z0, w, h = self.meta['bounds']
        side = LAYERS[layer]
        if not (x0 <= x < x0 + w and z0 <= z < z0 + h):
            raise IndexError((x, z))
        return int((z-z0)//side) * (w//side) + int((x-x0)//side)

    def tiles(self, layer='cells', key=None):
        """Yield ID, height, land-cover and density arrays for the requested tiles."""
        index = self.meta[layer]
        for k in (sorted(index, key=int) if key is None else (str(key),)):
            elev, cover, density = samples(self.block(index[k]), 257, 4)
            check(elev.shape == (257, 257), 'Bad tile shape '+k)
            if layer == 'cells':
                small = density[::2, ::2]
                ix = np.arange(257)//2
                check(np.array_equal(density, small[ix[:, None], ix]), 'Uneven density lattice '+k)
                density = small
            yield int(k), elev, cover, density

    def tile(self, x, z, layer='cells'):
        key = self.tile_id(x, z, layer)
        _, elev, cover, density = next(self.tiles(layer, key))
        x0, z0, w, _ = self.meta['bounds']
        side = LAYERS[layer]
        j, i = divmod(key, w//side)
        return (x0+i*side, z0+j*side), elev, cover, density


if __name__ == '__main__':
    for code in EXPLORE:
        world = Survey(code)
        print(code, world.meta['bounds'], sum(1 for _ in world.tiles()), 'detail tiles',
              sum(1 for _ in world.tiles('horizon')), 'horizon tiles')

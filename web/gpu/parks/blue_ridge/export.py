"""Prepare an isolated release asset tree with a new set of ridge districts.

The ridge pack supplies only its own pages. The existing release exporter
verifies the other parks, runtime and shared pages. Nothing here updates
the checkout or the live Mac product.
"""
import argparse
from pathlib import Path
import sys

GPU = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(GPU/'build'))
import release
import assetio


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('ridge',type=Path)
    parser.add_argument('game',type=Path)
    args=parser.parse_args()
    game=args.game.resolve()
    if game.exists() or GPU.parents[1] in game.parents:
        parser.error('Use a new scratch folder outside the checkout')
    release.deliver(assetio.BUNDLES,game/'gpu',ridge_root=args.ridge.resolve(strict=True))
    support=assetio.SUPPORT
    files=assetio.verify_support()
    assetio.copy_files(support,game,files)
    (game/'packs.js').write_text('window.PACKS='+(support/'index.json').read_text().strip()+';\n')


if __name__=='__main__':
    main()

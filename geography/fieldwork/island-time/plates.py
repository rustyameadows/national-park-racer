"""Replay the credited ground views into an external cache and empty output."""
import argparse
from pathlib import Path
import subprocess
import time

from PIL import Image
from paths import ROOT, read, digest
from restore import restore


def encode(src, dst):
    with Image.open(src) as im:
        w, h = im.size
    resize = ['-resize','3840','0'] if w > 3840 else []
    subprocess.run(['cwebp','-quiet','-sharp_yuv','-mt','-metadata','icc','-q','91',
                    *resize,str(src),'-o',str(dst)],check=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('cache',type=Path)
    parser.add_argument('output',type=Path)
    parser.add_argument('--fetch',action='store_true')
    args = parser.parse_args()
    cache = args.cache.resolve()
    if ROOT in cache.parents or cache == ROOT or args.cache.is_symlink():
        parser.error('Use a cache outside the game.')
    cache.mkdir(exist_ok=True, parents=True)
    args.output.mkdir(exist_ok=True, parents=True)
    if any(args.output.iterdir()):
        parser.error('Choose an empty output folder.')
    for name, spec in read('data/photos.json')['photos'].items():
        src = cache/spec['file']
        if not src.exists() and args.fetch:
            time.sleep(30)
        restore(cache, name, spec, offline=not args.fetch)
        dst = args.output/(name+'.webp')
        encode(src,dst)
        if digest(dst) != spec['webp_sha256']:
            raise ValueError('Different encoding of '+name+' — check cwebp version.')

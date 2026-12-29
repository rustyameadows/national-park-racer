#!/usr/bin/env python3
"""Rebuild the four destination cards and each Explore arrival from the Metal game."""
import argparse
from concurrent.futures import ThreadPoolExecutor
import json
from pathlib import Path
import shutil
import struct
import subprocess
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[2]
PARKS = ROOT / 'web/gpu/parks'
ART = ROOT / 'web/ui/art'
APP = ROOT / 'apple/.build/DerivedData/Build/Products/Release/Parkbound.app'


def encode(pair):
    source, target, high_detail = pair
    with source.open('rb') as f:
        header = f.read(24)
    if header[:8] != b'\x89PNG\r\n\x1a\n' or struct.unpack('>II', header[16:24]) != (3840,2160):
        raise ValueError(f'Expected a native 4K render in {source}')
    target.parent.mkdir(exist_ok=True,parents=True)
    # Preserve fine contours on the long views. Use the same
    # quality for both draws so the reference check covers the encoder.
    options=['-sharp_yuv','-q','94'] if high_detail else ['-q','88']
    subprocess.run(['cwebp','-quiet','-m','5',*options,str(source),'-o',str(target)], check=True)


def compare(output, reference):
    # Metal can change the last bit of a channel even on two cold starts.
    # A lossy encoder then changes more pixels. Report both metrics and
    # keep byte equality separately available for a deterministic input.
    import numpy as np
    from PIL import Image

    def pixels(path):
        with Image.open(path) as im:
            if im.format != 'WEBP' or im.size != (3840,2160) or im.mode != 'RGB':
                raise ValueError(f'Expected opaque 3840 × 2160 WebP in {path}')
            return np.array(im, dtype=np.int16)

    delta = np.abs(pixels(output) - pixels(reference))
    peak = delta.max(axis=2)
    mean = float(delta.mean())
    above = float((peak > 12).mean() * 100)
    limit = int(peak.max())
    # All three limits apply to every image independently.
    good = mean <= 1 and above <= .01 and limit <= 32
    print(f'{output.name}: mean {mean:.5f}/255, >12 on {above:.5f}%, peak {limit}/255')
    return good


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('frames',type=Path,help='Fresh scratch folder outside the repository')
    parser.add_argument('--app',type=Path,default=APP)
    parser.add_argument('--encode-only',action='store_true',help='Reuse an inspected set of captures')
    parser.add_argument('--high-sierra',action='store_true',help='Capture Giant Forest, Kings Canyon and the high pass')
    parser.add_argument('--pacific-passage',action='store_true',help='Capture the three Washington districts')
    parser.add_argument('--canyon-country',action='store_true',help='Capture the Utah Canyon Country stops')
    parser.add_argument('--grand-staircase',action='store_true',help='Capture The Grand Staircase itinerary')
    parser.add_argument('--california',action='store_true',help='Capture the California Dreamin’ itinerary')
    parser.add_argument('--grand-canyon',action='store_true',help='Capture the Grand Canyon Country itinerary')
    parser.add_argument('--big-bend',action='store_true',help='Capture the Far West Texas itinerary')
    parser.add_argument('--island-time',action='store_true',help='Capture the four Island Time stops')
    parser.add_argument('--out',type=Path,default=ART)
    tests = parser.add_mutually_exclusive_group()
    tests.add_argument('--check', action='store_true',
                       help='Check --out byte for byte without replacing any cards')
    tests.add_argument('--compare', action='store_true',
                       help='Check the decoded 4K images in --out without replacing cards (requires Pillow and NumPy)')
    args = parser.parse_args()
    camera_file = PARKS / ('high_sierra' if args.high_sierra else 'pacific_passage' if args.pacific_passage else 'canyon_country' if args.canyon_country else 'staircase' if args.grand_staircase else 'california' if args.california else 'grand_canyon' if args.grand_canyon else 'big_bend' if args.big_bend else 'island_time' if args.island_time else 'blue_ridge') / 'cameras.json'
    cameras = json.loads(camera_file.read_bytes())
    if ROOT in args.frames.resolve().parents or ROOT == args.frames.resolve():
        parser.error('Keep review frames outside the checkout')
    if shutil.which('cwebp') is None:
        parser.error('Install the WebP command-line tools first')
    codes = {'SEQU','KICA','TIOG'} if args.high_sierra else {'DIAB','DECP','EBEY'} if args.pacific_passage else {'GOOS','VALL','MOKI','NABR'} if args.canyon_country else {'AMPH','HOGB','LCYN','BURR'} if args.grand_staircase else {'BALD','MEND','PSUR','LEOC'} if args.california else {'WACA','BONI','WUPA','GRCA'} if args.grand_canyon else {'BOQU','CHIS','ROSS','ELEN'} if args.big_bend else {'AKAK','HILO','HAVO','COCR'} if args.island_time else {'SHEN','ABBT','LINN','SMKY'}
    if set(cameras) != codes:
        parser.error('Incomplete district camera list')
    with TemporaryDirectory() as temp:
        jobs=[]
        for code, shots in cameras.items():
            chart=args.app/'Contents/Resources/bundles'/(code+'-atlas.json')
            stops=json.loads(chart.read_bytes())['stops']
            # Retain additional reference sightlines after the destination card.
            extra = (2 if code=='NABR' else 1) if args.canyon_country else 2 if args.high_sierra else int(args.pacific_passage)
            if [s['i'] for s in stops] != list(range(len(shots)-1-extra)):
                raise ValueError('Need one camera per stop plus the destination hero for '+code)
            folder=args.frames/code
            if not args.encode_only:
                folder.mkdir(parents=True)
                subprocess.run([str(args.app/'Contents/MacOS/Parkbound'),'--region-smoke',str(folder),
                                '--4k','--district',code,'--views-only','--viewpoints',str(camera_file)],check=True)
            for i in range(len(stops)+1):
                target=Path('places')/f'{code}-{i}.webp' if i<len(stops) else Path(code+'.webp')
                jobs.append((folder/f'{i:02d}-View.png',Path(temp)/target,args.big_bend or args.grand_canyon or args.california or args.grand_staircase or args.canyon_country or args.pacific_passage or args.high_sierra))
        with ThreadPoolExecutor(max_workers=3) as pool:
            list(pool.map(encode,jobs))
        if args.check or args.compare:
            differences=[]
            identical=0
            for _,path,_ in jobs:
                name=path.relative_to(temp)
                dest=args.out/name
                if not dest.is_file():
                    differences.append(str(name))
                elif dest.read_bytes()==path.read_bytes():
                    identical+=1
                elif args.check or not compare(path,dest):
                    differences.append(str(name))
            if differences:
                raise SystemExit(f'{len(differences)}/{len(jobs)} cards differ or are missing from {args.out}: '
                                 + ', '.join(differences))
            print(f'PASS • {len(jobs)} full-resolution cards match {args.out} • {identical} byte-identical')
            return
        for _, path, _ in jobs:
            dest=args.out/path.relative_to(temp)
            dest.parent.mkdir(exist_ok=True,parents=True)
            shutil.copyfile(path,dest)
        print(f'{len(jobs)} full-resolution cards in {args.out}')


if __name__=='__main__':
    main()

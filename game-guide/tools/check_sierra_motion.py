"""Follow scenery across consecutive native 4K frames, excluding hard cuts.

A feature at constant screen velocity is halfway between its neighbours.
Measure the offset from that midpoint. Acceleration and moving branches
also contribute, so inspect high readings in the game before naming a cause.
"""
import argparse
import hashlib
import json
import os
import re
from pathlib import Path
import subprocess

import cv2
import numpy as np

WIDTH, HEIGHT = 3840, 2160
TOP = HEIGHT * 45 // 100
NAMES = ('SEQU', 'KICA', 'YOSE', 'TIOG')
LENGTH = 180
TILE = 480
BAND = TOP // 3
MARGIN = 16


def features(image):
    # Limit each tile independently so that one tree doesn't dominate the view.
    groups = []
    for y in range(0, TOP, BAND):
        for x in range(0, WIDTH, TILE):
            # Above the track, reserve both HUD corners. The right-hand
            # race timer alone can move by several pixels between digits.
            a, b = x+MARGIN, y+MARGIN
            if x < 960 or x >= WIDTH-960:
                b = max(b, 410)
                if b >= y+BAND-MARGIN:
                    continue
            tile = image[b:y+BAND-MARGIN, a:x+TILE-MARGIN]
            points = cv2.goodFeaturesToTrack(tile, 24, .018, 18, blockSize=5)
            if points is not None:
                groups.append(points.reshape(-1, 2) + np.array([a, b], 'f'))
    if not groups:
        raise ValueError('No scenery features available')
    return np.concatenate(groups)


def match(a, b, points):
    opts = dict(winSize=(23, 23), maxLevel=3, minEigThreshold=.0004,
                criteria=(cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 20, .02))
    q, good, err = cv2.calcOpticalFlowPyrLK(a, b, points, None, **opts)
    back, ok, _ = cv2.calcOpticalFlowPyrLK(b, a, q, None, **opts)
    valid = ((good[:, 0] != 0) & (ok[:, 0] != 0) & (err[:, 0] < 24)
             & (np.max(np.abs(back-points), axis=1) <= .65)
             & (q.min(axis=1) >= MARGIN) & (q[:, 0] < WIDTH-MARGIN) & (q[:, 1] < TOP-MARGIN))
    return q, valid


def offset(prev, curr, following):
    p = features(curr)
    a, left = match(curr, prev, p)
    b, right = match(curr, following, p)
    ok = left & right
    q = p[ok]
    if len(q) < 48:
        raise ValueError('Too few stable scenery features')
    delta = q - .5*(a[ok]+b[ok])
    dist = np.linalg.norm(delta, axis=1)
    groups = (q[:, 1] // BAND) * (WIDTH//TILE) + q[:, 0] // TILE
    tiles = []
    for key in np.unique(groups):
        tile = dist[groups == key]
        if len(tile) >= 6:
            tiles.append((float(np.median(tile)), int(key)))
    if len(tiles) < 4:
        raise ValueError('Tracked features clustered in too few tiles')
    worst, key = max(tiles)
    return dict(points=len(q), cells=len(tiles), median=float(np.median(dist)),
                p90=float(np.percentile(dist, 90)), tile=worst, cell=key,
                dx=float(np.median(delta[:, 0])), dy=float(np.median(delta[:, 1])))


def summarize(movie, results, controls):
    shots = []
    for code, rows in results.items():
        sample = [r['median'] for r in rows]
        peak = max(rows, key=lambda r: r['median'])
        shots.append(dict(code=code, samples=len(rows),
                          control=round(controls[code], 3),
                          median=round(float(np.median(sample)), 3),
                          p95=round(float(np.percentile(sample, 95)), 3),
                          peak=round(peak['median'], 3), frame=peak['frame']))
    with open(movie, 'rb') as video:
        digest = hashlib.sha256()
        for block in iter(lambda: video.read(1024*1024), b''):
            digest.update(block)
    return dict(sha256=digest.hexdigest(), width=WIDTH, height=HEIGHT, fps=60,
                frames=len(shots)*LENGTH, shots=shots)


def run(args):
    cv2.setNumThreads(1)
    cv2.ocl.setUseOpenCL(False)
    if args.json and args.json.exists():
        raise FileExistsError(args.json)
    movie = str(args.movie.resolve())
    # Check native dimensions with the decoder. Never resize before measuring.
    decoder = os.environ.get('FFMPEG', 'ffmpeg')
    probe = subprocess.run([decoder, '-nostdin', '-hide_banner', '-hwaccel', 'none',
                            '-threads', '2', '-i', movie, '-an', '-sn', '-frames:v', '1',
                            '-f', 'null', '-'], stderr=subprocess.PIPE, check=True, text=True)
    streams = [line for line in probe.stderr.split('Stream mapping:')[0].splitlines()
               if 'Video:' in line]
    if len(streams) != 1 or not re.search(r'\b3840x2160\b.*\b60(?:\.0+)? fps\b', streams[0]):
        raise ValueError('Expected one 3840 × 2160, 60 fps picture stream')
    command = [decoder, '-nostdin', '-hide_banner', '-loglevel', 'error',
               '-hwaccel', 'none', '-threads', '2', '-i', movie, '-an', '-sn',
               '-filter_threads', '1', '-vf',
               f"crop={WIDTH}:{TOP}:0:0,extractplanes=y",
               '-fps_mode', 'passthrough', '-pix_fmt', 'gray', '-f', 'rawvideo', '-']
    results, controls = {}, {}
    with subprocess.Popen(command, stdout=subprocess.PIPE) as process:
        def frame():
            buf = process.stdout.read(WIDTH*TOP)
            if len(buf) != WIDTH*TOP:
                raise ValueError('Expected four 180-frame 3840 × 2160 shots')
            return np.frombuffer(buf, dtype=np.uint8).reshape(TOP, WIDTH)
        try:
            for j, name in enumerate(NAMES):
                prev, curr = frame(), frame()
                rows = []
                for n in range(1, LENGTH-1):
                    following = frame()
                    at = j*LENGTH + n
                    row = offset(prev, curr, following)
                    if n == LENGTH//2:
                        injected = offset(prev, np.roll(curr, 4, axis=0), following)
                        recovered = injected['dy']-row['dy']
                        if abs(recovered-4) > .25:
                            raise ValueError('Four-pixel control failed at '+name)
                        controls[name] = recovered
                        print(name, 'vertical control %.3f px' % recovered, flush=True)
                    rows.append(dict(frame=at, **row))
                    prev, curr = curr, following
                results[name] = rows
                a = [r['median'] for r in rows]
                peak = max(rows, key=lambda r: r['median'])
                tile = max(rows, key=lambda r: r['tile'])
                print(name, len(rows), 'triples, midpoints p50 %.3f p95 %.3f peak %.3f at %d, tile %.3f at %d cell %d' %
                      (np.median(a), np.percentile(a, 95), max(a), peak['frame'],
                       tile['tile'], tile['frame'], tile['cell']), flush=True)
            if process.stdout.read(1):
                raise ValueError('More than 720 decoded frames')
        except BaseException:
            process.kill()
            raise
        if process.wait() != 0:
            raise ValueError('Video decoding failed')
    if args.summary:
        args.summary.write_text(json.dumps(summarize(movie, results, controls), indent=2)+'\n')
    if args.json:
        with args.json.open('x') as out:
            json.dump(results, out, indent=2)
            out.write('\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('movie', type=Path)
    parser.add_argument('--json', type=Path)
    parser.add_argument('--summary', type=Path, help='Save per-shot measurements for the Game Guide')
    args = parser.parse_args()
    if args.summary and args.summary.resolve() in {p.resolve() for p in (args.movie, args.json) if p}:
        parser.error('Keep the summary, source video and full report in separate files')
    run(args)

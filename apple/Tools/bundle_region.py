#!/usr/bin/env python3
"""Build the offline JSCore entry point and native regional contact catalogues."""
import os
from pathlib import Path
import shutil
import subprocess
import sys


def tool(name, paths):
    for path in [os.environ.get(name.upper()), shutil.which(name), *paths]:
        if path and os.path.isfile(path) and os.access(path, os.X_OK):
            return str(Path(path).resolve())
    raise SystemExit("Install " + name + " or set " + name.upper() + " to its executable.")


def build(gpu, dest):
    gpu, dest = gpu.resolve(), dest.resolve()
    roots = [Path('/opt/homebrew'), Path('/usr/local')]
    esbuild = tool('esbuild', [gpu / 'node_modules/.bin/esbuild',
                              *[d / 'bin/esbuild' for d in roots],
                              *[p for d in roots for p in d.glob('lib/node_modules/*/node_modules/@esbuild/darwin-*/bin/esbuild')]])
    node = tool('node', [d / 'bin/node' for d in roots])
    bridge = Path(__file__).with_name('region_bridge.js').read_bytes()
    # Pure JS in the product. The two flags are read by detail.js at module
    # initialization. No GPU, browser globals or URL fetches run in JSCore.
    script = subprocess.check_output([
        esbuild, '--bundle', '--platform=browser', '--format=iife', '--target=safari17',
        '--log-override:empty-import-meta=silent', '--sourcefile=region_bridge.js',
        '--define:GPUBufferUsage.VERTEX=32', '--define:GPUBufferUsage.INDEX=16',
    ], input=bridge, cwd=gpu)
    data = subprocess.check_output([node, '--no-warnings', '--input-type=module', '-e', """
import { stones } from './runtime/boulevard.js';
import { canopies } from './runtime/cottonwood.js';
if (!stones.length || !canopies.length) throw Error('Missing physical profiles');
process.stdout.write(JSON.stringify({stones,canopies}));
"""], cwd=gpu)
    # Preserve the concrete cutoffs, including zero-distance tiers. The
    # private thresholds() in stands.js is not exported by the browser game.
    stands = (gpu / 'runtime/stands.js').read_text()
    start = stands.index('function thresholds(')
    end = stands.index('export class Stands', start)
    lod = subprocess.check_output([node, '--input-type=module', '-e', stands[start:end] + """
import {readFileSync} from 'node:fs';
const kit = JSON.parse(readFileSync('bundles/JOTR-kit.json'));
const lod = Object.fromEntries(Object.keys(kit.meshes).map(k=>[k,kit.lods?.[k]||thresholds(k)]));
process.stdout.write(JSON.stringify(lod));
"""], cwd=gpu)
    dest.parent.mkdir(exist_ok=True, parents=True)
    for path, payload in [(dest, script), (dest.with_name('JOTR-contacts.json'), data),
                          (dest.with_name('JOTR-lod.json'), lod)]:
        if not path.is_file() or path.read_bytes() != payload:
            path.write_bytes(payload)
    # Unlike the Godot trail parks, VOGS starts directly on a graded road.
    # Use the bundled worker itself to sample the native cold-start window.
    subprocess.run([node, '--no-warnings', str(Path(__file__).with_name('stage_mesa.mjs').resolve()),
                    str(gpu), str(dest)], cwd=gpu, check=True)
    print(f"Parkbound • regional worker {len(script):,} bytes, contact catalogue {len(data):,} bytes")


if __name__ == '__main__':
    if len(sys.argv) != 3:
        raise SystemExit('Usage: bundle_region.py WEB_GPU_DIR OUTPUT/region-worker.js')
    build(Path(sys.argv[1]), Path(sys.argv[2]))

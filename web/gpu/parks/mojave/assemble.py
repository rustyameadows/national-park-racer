"""Build only the three open desert stages and their continuous Explore maps.

Run from an empty scratch directory, optionally with cached grids/ and
data/1s/ under it. Never installs or replaces the checked-in catalogues.
"""
import argparse
import json
import os
import subprocess
import sys
from pathlib import Path

SRC=Path(__file__).resolve().parent
GPU=SRC.parents[1]
FIELD=GPU.parents[1]/'geography/fieldwork/mojave'
HERE=Path.cwd()
CODES=('AMBO','KELS','ARTD')

def run(*cmd):
    print('Running',*cmd,flush=True)
    subprocess.run(list(map(str,cmd)),check=True)

def local(name,*args):
    run(sys.executable,'-B','-u',SRC/('desert_'+name+'.py'),*args)

def compare():
    # A developer building intentional changes can leave comparison off.
    # Compare the catalogues structurally and every referenced packed byte.
    root=HERE/'renderer'
    baseline=GPU/'bundles'
    pages=set()
    def visit(entry):
        if isinstance(entry,dict):
            if 'chunks' in entry:
                for name,*_ in entry['chunks']:pages.add(name)
            else:
                for child in entry.values():visit(child)
        elif isinstance(entry,list):
            for child in entry:visit(child)
    changed=[]
    for code in CODES:
        for kind in ('','-walk','-region','-kit','-stands'):
            file=code+kind+'.json'
            item=json.loads((root/file).read_bytes())
            if item!=json.loads((baseline/file).read_bytes()):changed.append(file)
            visit(item)
    for name in sorted(pages):
        if not (baseline/name).is_file() or (root/name).read_bytes()!=(baseline/name).read_bytes():changed.append(name)
    index=json.loads((GPU/'support/index.json').read_bytes())
    raw=(HERE/'packs.js').read_text()
    items=json.loads(raw.split('=',1)[1].rstrip(';\n'))
    for code in CODES:
        name=code+'play'
        if items[name]!=index[name] or (HERE/items[name][0]).read_bytes()!=(GPU/'support'/index[name][0]).read_bytes():
            changed.append(name)
    if changed:raise SystemExit('Changed outputs: '+str(len(changed))+' '+', '.join(changed[:24]))
    print(f'All 15 catalogues, {len(pages)} packed GPU pages and 3 Play archives match.')

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--acquire',action='store_true',help='Allow downloads of the registered raster ranges and USGS horizons')
    p.add_argument('--compare',action='store_true',help='Check the resulting catalogues and pages against the repository')
    p.add_argument('--compare-only',action='store_true',help='Check a previous run in this folder')
    a=p.parse_args()
    if a.compare_only:
        compare()
        return
    if HERE==GPU.parents[1] or GPU.parents[1] in HERE.parents:
        p.error('Use an empty work directory outside the checkout.')
    for key in ['renderer','packs.js','data/AMBOplay','clouds','field']:
        if (HERE/key).exists():p.error('Output already exists: '+key)
    os.environ['PYTHONPATH']=os.pathsep.join(str(s) for s in [GPU/'parks',GPU/'build',os.getenv('PYTHONPATH','')] if s)
    run(sys.executable,'-B',FIELD/'restore.py','--cache',os.getenv('PARKBOUND_GRIDS','grids'),
        '--include-ortho',*(() if a.acquire else ('--check',)))
    local('survey',*(['--acquire'] if a.acquire else []))
    for name in ('pages','scatter','vista','dye'):local(name)
    run(os.getenv('CXX','g++'),'-std=c++17','-O3','-ffast-math','-fopenmp',GPU/'parks/cedar/clouds.cpp','-o','clouds')
    local('sky','clouds')
    local('kit')
    local('stage','.')
    run('node',GPU/'tests/mojave.mjs','renderer')
    if a.compare:compare()

if __name__=='__main__':main()

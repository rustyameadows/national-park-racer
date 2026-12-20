"""Bake the original 2.75 km site. All inputs are local to the repository."""
import os,shutil,subprocess,sys
from pathlib import Path
HERE=Path(__file__).resolve().parent
def build(root=Path('formation')):
 root.mkdir(exist_ok=True)
 for folder in ['src','art','geo']:
  shutil.copytree(HERE/folder,root/folder,dirs_exist_ok=True)
 # Copy the field controls into the isolated build folder. The atlas
 # reads these same sources from the repository when creating its pins.
 survey=HERE.parents[3]/'geography/fieldwork/joshua-tree/camps/survey'
 target=root/'geo'/'jumbo'
 target.mkdir(exist_ok=True)
 for src in survey.glob('jumbo-*'):
  shutil.copy2(src,target/src.name)
 for folder in ['game/terrain','game/materials','dist']:
  (root/folder).mkdir(exist_ok=True,parents=True)
 shutil.copytree(HERE/'paint',root/'web',dirs_exist_ok=True)
 for step in ['form','ground','supply','ride']:
  subprocess.run([sys.executable,'src/'+step+'.py'],cwd=root,check=True)
if __name__=='__main__':build()

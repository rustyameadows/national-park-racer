"""Capture the game's own authored geometry without requiring a display or GPU."""
import os, shutil, re, subprocess
from pathlib import Path

HERE = Path(__file__).resolve().parent
REPO = Path(os.environ.get("PARKBOUND_ROOT", HERE.parents[2]))
GODOT = os.environ.get("GODOT","godot")
PARKS = 'JOTR OLYM YOSE BRCA ROMO WHSA GRSM YELL ACAD REDW MORA LAVO SUCR'.split()
WALKS = ['JOTR-walk','YOSE-walk','OLYM-walk']

# Headless DummyRenderingServer drops individual MultiMesh writes. Preserve
# them in a side table, in this export copy only. Array uploads are untouched.
RECORD = """
func _copy_transform(m:MultiMesh,i:int,t:Transform3D):
	if not m.has_meta("xforms"):m.set_meta("xforms",{})
	m.get_meta("xforms")[i]=t
	m.set_instance_transform(i,t)
func _copy_color(m:MultiMesh,i:int,c:Color):
	if not m.has_meta("inks"):m.set_meta("inks",{})
	m.get_meta("inks")[i]=c
	m.set_instance_color(i,c)
func _copy_custom_data(m:MultiMesh,i:int,c:Color):
	if not m.has_meta("inks"):m.set_meta("inks",{})
	m.get_meta("inks")[i]=c
	m.set_instance_custom_data(i,c)
"""
def game(script,*args):
    subprocess.run([GODOT,'--headless','--path','native','--script',
                    'res://'+script+'.gd','--',*map(str,args)],check=True,timeout=240)

def prepare():
    path=Path("native")
    for folder in [path,Path("scene"),Path("bake")]: folder.mkdir(exist_ok=True)
    for folder in ("atlas","bryce","explore","materials","lighting","paddock","postcards","sounds"):
        shutil.copytree(REPO/folder,path/folder,dirs_exist_ok=True)
    for f in REPO.iterdir():
        if f.suffix in (".gd",".gdshader",".gdshaderinc",".tscn",".dat",".png",".ttf",".import",".wav",".uid",".godot") and f.is_file():
            shutil.copyfile(f,path/f.name)
    for key in ('pines','bryce/pines','atlas/grove','atlas/shore','atlas/meadow','atlas/woodland','atlas/volcanic',
                'explore/crossings','explore/boardwalk','explore/jotr','explore/olym','explore/yose','explore/underfoot'):
        f=path/(key+'.gd')
        src=re.sub(r'\b(m|batch|mm)\.set_instance_(transform|custom_data|color)\(',r'_copy_\2(\1,',f.read_text())
        if key=='explore/crossings':
            from textwrap import indent
            src=src.replace('class Builder:', 'class Builder:\n'+indent(RECORD,'\t'))
        f.write_text(src+'\n'+RECORD)
    # The dummy backend drops the actual morph delta buffers too.
    f=path/'trail_racers.gd'
    src=re.sub(r'(?m)^(\t+)mesh.add_surface_from_arrays\(Mesh.PRIMITIVE_TRIANGLES,a,shapes\)',
               r'\1mesh.set_meta("morph_%d"%mesh.get_surface_count(),shapes)\n\g<0>',f.read_text())
    f.write_text(src)
    f=path/'trail_outfits.gd'
    key='mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[opened])'
    f.write_text(f.read_text().replace(key,'mesh.set_meta("morph_%d"%mesh.get_surface_count(),[opened])\n\t\t'+key))
    for f in HERE.glob('*.gd'):shutil.copyfile(f,path/f.name)
    # The copied project.godot already disables parallel font import.
    subprocess.run([GODOT,'--headless','--path',path,'--import'],check=True)
    for name,out in [('props','bake'),('icons','bake/icons.png'),('leaf','bake/grove.dat')]:
        game(name,Path(out).resolve())

def capture(name):
    if name not in PARKS+WALKS+['cast']: raise ValueError(name)
    game('extract',name,Path('scene').resolve())
    if not (Path('scene')/name/'raw.json').is_file():raise RuntimeError("Failed to export "+name)

if __name__=='__main__':
    import sys
    for stage in sys.argv[1:]:
        if stage=='prepare':prepare()
        elif stage=='rig':game('rig',Path('rig.json').resolve())
        else:capture(stage)

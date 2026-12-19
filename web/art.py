from pathlib import Path
from PIL import Image
from shutil import copyfile
dst=Path('site/dist/art')
dst.mkdir(exist_ok=True)
src=Path('dev')
for f in src.glob('postcards/*.jpg'):
 im=Image.open(f)
 im.thumbnail((1600,900))
 im.save(dst/(f.stem+'-race.webp'),quality=84)
 im.thumbnail((384,216));im.save(dst/(f.stem+'-thumb.webp'),quality=79)
for f in src.glob('explore/*.jpg'):
 im=Image.open(f);im.save(dst/(f.stem+'.webp'),quality=91)
 im.thumbnail((384,216));im.save(dst/(f.stem+'-thumb.webp'),quality=85)
# The WebGPU studio supplies transparent portraits and karts via ui/art.
# Fail the release if the prepared menu set is incomplete or stale.
for name,edge in [('face',416),('kart',1152)]:
 for index in range(12):
  f=dst/f'{name}_{index}.webp'
  with Image.open(f) as im:
   if im.size!=(edge,edge) or im.mode!='RGBA':raise ValueError(f)
for f in ['Lato-Black.ttf','Lato-HeavyItalic.ttf']:
 copyfile(src/f,dst/f)

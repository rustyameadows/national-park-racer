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
for f in src.glob('paddock/*.png'):
 im=Image.open(f)
 im.save(dst/(f.stem+'.webp'),quality=92)
for f in ['Lato-Black.ttf','Lato-HeavyItalic.ttf']:
 copyfile(src/f,dst/f)

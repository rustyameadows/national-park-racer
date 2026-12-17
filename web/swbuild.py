from pathlib import Path
import hashlib,json
root=Path('site/dist')
precache=[p.relative_to(root).as_posix() for p in root.iterdir() if p.is_file() and p.suffix in ['.html','.js','.css','.webmanifest'] and p.name!='sw.js']
precache+=['art/'+p for p in ['Lato-Black.ttf','Lato-HeavyItalic.ttf','crest.svg','JOTR-thumb.webp','YOSE-thumb.webp','OLYM-thumb.webp','contours.svg','face_0.webp','kart_0.webp','JOTR.webp','icon192.png']]
precache.sort()
h=hashlib.sha256(Path('worker.js').read_bytes())
for key in precache:h.update((root/key).read_bytes())
(root/'sw.js').write_text('const shell="pb-ui-'+h.hexdigest()[:12]+'",files='+json.dumps(precache)+';\n'+Path('worker.js').read_text())

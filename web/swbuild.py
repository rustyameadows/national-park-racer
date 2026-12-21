from pathlib import Path
import hashlib,json,re
root=Path('site/dist')
# Existing installations may still have a previous worker in charge during
# the first visit after a deployment. Pin every interdependent shell request.
def version(key):
    return key+'?v='+hashlib.sha256((root/key).read_bytes()).hexdigest()[:16]
def stamp(file,keys):
    p=root/file;s=p.read_text()
    for key in keys:
        s=re.sub(re.escape(key)+r'(?:\?v=[0-9a-f]+)?',version(key),s)
    p.write_text(s)
stamp('play.js',['park.js'])
stamp('controllers.css',['art/park-buttons.ttf'])
drawings=sorted(p.relative_to(root).as_posix() for p in (root/'art/pads').glob('*') if p.is_file())
stamp('pad-art.js',drawings)
entry=['survey.js','play.css','places.js','play.js','gamepad.js','legend.js','flick.js','guide.js','pad-art.js','controllers.css','duo.js','duo.css','controller.js','run.js','packs.js']
stamp('index.html',entry)
precache=[version(p) for p in entry+['park.js']]
precache+=['index.html','park.webmanifest','park.audio.worklet.js','park.audio.position.worklet.js','sources.txt','Godot-Notices.txt','Lato-licence.txt']
precache+=['art/'+p for p in ['Lato-Black.ttf','Lato-HeavyItalic.ttf','park-buttons.ttf','crest.svg','patches.png','JOTR-thumb.webp','YOSE-thumb.webp','OLYM-thumb.webp','contours.svg','face_0.webp','kart_0.webp','JOTR.webp','icon192.png']]
# The park switcher is visible on every offline start. Keep every small
# destination and race thumbnail in the shell. Full-size scenes stay local
# to the selected park.
precache+=sorted(p.relative_to(root).as_posix() for p in (root/'art').glob('*-thumb.webp')
                 if p.relative_to(root).as_posix() not in precache)
precache.remove('art/park-buttons.ttf')
precache.append(version('art/park-buttons.ttf'))
precache.extend(version(path) for path in drawings)
# Keep the shell small. The selected park loads its own metadata and pages.
precache += [p.relative_to(root).as_posix() for p in (root/'gpu').iterdir()
             if p.is_file() and p.suffix in ('.wgsl','.js','.png')]
precache.sort()
h=hashlib.sha256(Path('worker.js').read_bytes())
for f in sorted((root/'gpu').glob('*.json')):h.update(f.read_bytes())
for key in precache:h.update((root/key.split('?')[0]).read_bytes())
(root/'sw.js').write_text('const shell="pb-ui-'+h.hexdigest()[:12]+'",files='+json.dumps(precache)+';\n'+Path('worker.js').read_text())

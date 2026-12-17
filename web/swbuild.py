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
entry=['survey.js','play.css','play.js','gamepad.js','controller.js','run.js','packs.js']
stamp('index.html',entry)
precache=[version(p) for p in entry+['park.js']]
precache+=['index.html','park.webmanifest','park.audio.worklet.js','park.audio.position.worklet.js','sources.txt','Godot-Notices.txt','Lato-licence.txt']
precache+=['art/'+p for p in ['Lato-Black.ttf','Lato-HeavyItalic.ttf','crest.svg','patches.png','JOTR-thumb.webp','YOSE-thumb.webp','OLYM-thumb.webp','contours.svg','face_0.webp','kart_0.webp','JOTR.webp','icon192.png']]
precache.sort()
h=hashlib.sha256(Path('worker.js').read_bytes())
for key in precache:h.update((root/key.split('?')[0]).read_bytes())
(root/'sw.js').write_text('const shell="pb-ui-'+h.hexdigest()[:12]+'",files='+json.dumps(precache)+';\n'+Path('worker.js').read_text())

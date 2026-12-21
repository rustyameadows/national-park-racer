from pathlib import Path
from linear import integrate
from gpu.assetio import PARKS,STAGES,read_support
import hashlib,gzip,io,json,zipfile,shutil,sys,re
base=Path("dev");packed=Path("packed");static=Path("site/dist");data=static/"data";data.mkdir(exist_ok=True)
manifest={}
def save(name,blob):
 # Same logical pack as the desktop port, with bounded resumable transfers.
 # No change to archive bytes or asset quality.
 size=4*1024*1024
 digest=hashlib.sha256(blob).hexdigest()
 parts=[]
 for i in range(0,len(blob),size):
  part=blob[i:i+size];h=hashlib.sha256(part).hexdigest()
  path=data/f"{name}-{h[:16]}.bin"
  if not path.exists():path.write_bytes(part)
  parts.append([str(path.relative_to(static)),len(part),h])
 manifest[name]=[parts[0][0],len(blob),digest]+([parts] if len(parts)>1 else [])
 keep={i[0] for i in parts}
 for path in data.glob(f'{name}-*.bin'):
  if str(path.relative_to(static)) not in keep:path.unlink()
def raw(f):
 return (packed/f if (packed/f).exists() else base/f).read_bytes()
def package(name,files):
 stream=io.BytesIO()
 with zipfile.ZipFile(stream,'w',compression=zipfile.ZIP_DEFLATED,compresslevel=5) as z:
  for f in sorted(files):
   z.writestr(zipfile.ZipInfo(f,(2020,1,1,0,0,0)),raw(f),compress_type=zipfile.ZIP_DEFLATED,compresslevel=5)
 save(name,stream.getvalue())
def ls(folder,pattern='*.dat',root=base):return sorted(str(p.relative_to(root)) for p in (root/folder).glob(pattern))
if 'fast' in sys.argv:manifest=json.loads((static/'packs.js').read_text().split('=',1)[1].strip().rstrip(';'))
else:
 for path in sorted(Path('geometry').glob('*.bin')):save(path.stem,path.read_bytes())
 for path in sorted(Path('zones').glob('*/*.bin')):save(path.parent.name+'z'+path.stem,path.read_bytes())
 package('caravan',ls('materials')+['materials/survey.dat'])
 # WebGPU has its own material pages. The compass survey is gameplay data.
 package('gauge',['materials/survey.dat'])
 # Preserve Godot’s exact imported pixels in compatibility mode. Otherwise
 # the PCK contains both GPU texture sets, even on a WebGPU-only drive.
 material=io.BytesIO()
 with zipfile.ZipFile(material,'w') as z:
  for name in ('cork','sunrise'):
   source=(base/(name+'.png.import')).read_text()
   path=re.search(r'^path="res://(.+\.ctex)"',source,re.M)[1]
   payload=(base/path).read_bytes()
   if payload[:4]!=b'GST2':raise ValueError('Missing Godot texture '+path)
   z.writestr(zipfile.ZipInfo('legacy/'+name+'.ctex',(2020,1,1,0,0,0)),payload)
 save('legacy',material.getvalue())
 package('track',['felt.dat','timber.dat'])
 package('summit',['atlas/facets.dat'])
 # Streamed stages have no desktop companion meshes. Their controls
 # and profile are captured alongside the corresponding terrain pages.
 for tag in PARKS:
  shared=['lighting/'+tag+'.dat']
  if tag=='JOTR':
   tile='mesh.dat';shared+=ls('')+['lighting/valley.dat']
   for k in [tile,'felt.dat','timber.dat']:shared.remove(k)
  elif tag=='BRCA':
   tile='bryce/mesh.dat';shared+=ls('bryce');shared.remove(tile)
  else:
   tile='atlas/'+tag+'/terrain.dat';shared+=ls('atlas/'+tag);shared.remove(tile)
  route=(['trace.dat','sand.dat','jump.dat'] if tag=='JOTR' else ['bryce/trace.dat'] if tag=='BRCA'
         else ['atlas/'+tag+'/'+k+'.dat' for k in ['line','profile']])
  package(tag+'play',route)
  package(tag,shared)
  package(tag+'race',[tile])
  if tag in ['JOTR','YOSE','OLYM']:
   package(tag+'visit',ls('explore',tag+'*.dat')+ls('explore',tag.lower()+'*.dat'))
   package(tag+'field',['explore/'+tag+'_'+k+'.dat' for k in ['driving','support','line','finds']])
for code in STAGES:
 name=code+'play'
 save(name,read_support(name))
for typ in ['pck','wasm']:
 p=Path('export/park.'+typ)
 if typ=='wasm' and typ in manifest:continue
 save(typ,gzip.compress(integrate(p.read_bytes()) if typ=="wasm" else p.read_bytes(),compresslevel=6,mtime=0))
for p in Path('export').glob('*.js'):
 if p.name=='park.js':
  src=p.read_text().replace('preloader.loadPromise(`${loadPath}.wasm`, size, true)','window.parkWasm()')
  assert 'window.parkWasm()' in src
  # Feed the same normalized W3C sample to the engine and our menus.
  # Pin these two loader hooks to the checked 4.5.1 template.
  for raw,normal in [('alpha:!!HEAP8[attributes+0]', 'alpha:window.parkScene?true:!!HEAP8[attributes+0]'),
                     ('premultipliedAlpha:!!HEAP8[attributes+4]', 'premultipliedAlpha:window.parkScene?true:!!HEAP8[attributes+4]'),
                     ('navigator.getGamepads()', 'window.parkGamepads()'),
                     ('add(evt.gamepad)', 'add(window.parkPad(evt.gamepad))')]:
   if src.count(raw)!=1:raise RuntimeError('Unexpected gamepad hook in Godot web template: '+raw)
   src=src.replace(raw,normal)
  (static/p.name).write_text(src)
 else:shutil.copyfile(p,static/p.name)
(static/'packs.js').write_text('window.PACKS='+json.dumps(manifest,separators=(',',':'))+';')
for f,x in manifest.items():print(f,round(x[1]/1e6,3))
print('TOTAL',sum(i[1] for i in manifest.values())/1e6)

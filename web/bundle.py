from pathlib import Path
import hashlib,gzip,io,json,zipfile,shutil,sys,re
base=Path("dev");packed=Path("packed");static=Path("site/dist");data=static/"data";data.mkdir(exist_ok=True)
manifest={}
def save(name,blob):
 digest=hashlib.sha256(blob).hexdigest()
 path=data/f"{name}-{digest[:12]}.bin";path.write_bytes(blob)
 manifest[name]=[str(path.relative_to(static)),len(blob),digest]
 for old in data.glob(f"{name}-????????????.bin"):
  if old!=path: old.unlink()
def raw(f):
 if (Path("compact")/f).exists():return (Path("compact")/f).read_bytes()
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
 for path in sorted(Path('zones').glob('*/*.bin')):save(path.parent.name+'z'+path.stem,path.read_bytes())
 package('caravan',ls('cars',root=packed))
 package('track',['felt.dat','timber.dat'])
 package('summit',['atlas/facets.dat'])
 for tag in re.findall('"code":"([A-Z]+)"',(base/'trip.gd').read_text()):
  shared=['lighting/'+tag+'.dat']
  if tag=='JOTR':
   tile='mesh.dat';shared+=ls('')+['lighting/valley.dat']
   for k in [tile,'felt.dat','timber.dat']:shared.remove(k)
  elif tag=='BRCA':
   tile='bryce/mesh.dat';shared+=ls('bryce');shared.remove(tile)
  else:
   tile='atlas/'+tag+'/terrain.dat';shared+=ls('atlas/'+tag);shared.remove(tile)
  package(tag,shared)
  package(tag+'race',[tile])
  if tag in ['JOTR','YOSE','OLYM']:
   package(tag+'visit',ls('explore',tag+'*.dat')+ls('explore',tag.lower()+'*.dat'))
for typ in ['pck','wasm']:
 p=Path('export/park.'+typ)
 if typ=='wasm' and typ in manifest:continue
 save(typ,gzip.compress(p.read_bytes(),compresslevel=6,mtime=0))
for p in Path('export').glob('*.js'):
 if p.name=='park.js':
  src=p.read_text().replace('preloader.loadPromise(`${loadPath}.wasm`, size, true)','window.parkWasm()')
  assert 'window.parkWasm()' in src
  (static/p.name).write_text(src)
 else:shutil.copyfile(p,static/p.name)
(static/'packs.js').write_text('window.PACKS='+json.dumps(manifest,separators=(',',':'))+';')
for f,x in manifest.items():print(f,round(x[1]/1e6,3))
print('TOTAL',sum(i[1] for i in manifest.values())/1e6)

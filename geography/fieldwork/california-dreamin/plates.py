"""Individually licensed reference photos. Never used for game textures."""
import argparse,datetime,json,re,subprocess
from hashlib import sha1
from pathlib import Path
from PIL import Image
from paths import HERE,DATA,write,digest
VIEWS={
 'red10':('BALD','Grove footbridge','Timber over the road cut, seen from below.'),
 'red1':('BALD','Ridge mist','Several layers of trunk remain legible against the backlight.'),
 'red3':('BALD','Low trail camera','Fern height, duff and the flare of the lower trunk.'),
 'red8':('BALD','The old growth','Root shoulders and the hollow on the trail side.'),
 'red5':('BALD','Slender stand','Compare pole spacing outside the oldest part of the grove.'),
 'extra2':('BALD','Looking up','Crown gaps and the length of the bare trunks.'),
 'men12':('MEND','Little Lake Street','The long straight falls toward the sea, looking opposite race travel.'),
 'men14':('MEND','Main Street','Roof heights against the tree line on the village detour.'),
 'men23':('MEND','The window','The south bluff is pierced. Look across the inlet at water level.'),
 'men16':('MEND','Cove light','Compare a dark stack against the paler green water behind it.'),
 'men32':('MEND','The bay','Table height and the low silhouettes across the water.'),
 'extra14':('MEND','Offshore stacks','Broken ledges, foam and an opening between two stacks.'),
 'men88':('MEND','Bluff fence','Pale, uneven stakes in dry grass.'),
 'sur16':('PSUR','Bixby Creek Bridge','Look across the open spandrels from the north approach.'),
 'sur52':('PSUR','The headland','The pale bridge lies below the distant road.'),
 'sur68':('PSUR','Hurricane Point','Look back north along the successive projecting cliffs.'),
 'sur126':('PSUR','Little Sur River','Sand spit and the pale inner arc of the beach.'),
 'sur96':('PSUR','Point Sur','The volcanic rock stands above a strip of level pasture.'),
 'sur98':('PSUR','Light station skyline','Grouped roof lines seen from the highway side.'),
 'sur102':('PSUR','Across the bay','The rock separates from the hills on the southbound descent.'),
 'leo21':('LEOC','Rock arch','Sunlight through the rock at the edge of the sand.'),
 'leo26':('LEOC','Sequit Point','The split line of rocks offshore.'),
 'leo34':('LEOC','Arroyo Sequit','The open strand below the creek mouth.'),
 'leo5':('LEOC','Lifeguard tower','Pale lookout and the low rocks below.'),
 'leo36':('LEOC','Sycamore shade','Tree scale and the clear ground inside the campground.'),
 'leo37':('LEOC','South Beach','Low marine haze softens the far end of the cove.'),
 'leo2':('LEOC','Sunset','A different reading of the surf at dusk.')}
def date(v):
    for fmt in ('%Y-%m-%d','%d %B %Y','%B %d, %Y'):
        for n in range(min(len(v),26),8,-1):
            try:return datetime.datetime.strptime(v[:n],fmt).date().isoformat()
            except ValueError:pass
    return v

def register(cache):
    source=json.loads((cache/'picks.json').read_text())
    rows={}
    for k,(code,title,note) in VIEWS.items():
        d=source[k]
        p=cache/(k+'.jpg')
        assert d['sha1']==sha1(p.read_bytes()).hexdigest()
        with Image.open(p) as im:
            size=im.size
            orientation=im.getexif().get(274,1)
        assert size==(d['width'],d['height'])
        assert not d.get('Restrictions')
        lic=d['LicenseShortName']
        assert lic.startswith(('CC BY','CC0','Public domain'))
        point=[d['geo'][v] for v in ('lon','lat')] if d.get('geo') else None
        rows[k]=dict(code=code,title=title,usage=note,credit=d['Artist'],work=d['title'][5:],
              file=p.name,page=d['descriptionurl'],id=d['id'],url=d['url'].split('?')[0],
              licence=lic,terms=d.get('LicenseUrl',d['descriptionurl']).replace('http://','https://'),
              reported_lonlat=point,cameraDate=date(d['DateTimeOriginal'].removeprefix('Taken on ')),
              dateText=d['DateTimeOriginal'],width=size[0],height=size[1],orientation=orientation,
              bytes=p.stat().st_size,sha256=digest(p),accessed='2026-12-28')
    return dict(provider='Wikimedia Commons • individual photographers',photos=rows,
        rights='Separate photographs. Each WebP retains the licence of its original, including ShareAlike where indicated. Resized and encoded, with orientation applied. No endorsement. Reported locations are approximate and may describe the subject.')

def export(cache,index):
    folder=HERE/'plates'
    folder.mkdir(exist_ok=True)
    credits=['# California Dreamin’ · photo credits','',index['rights'],'',
             '| Reference | Original | Author | Licence |','|---|---|---|---|']
    for k,rec in index['photos'].items():
        p=cache/rec['file']
        assert digest(p)==rec['sha256']
        target=folder/(k+'.webp')
        args=['-resize','3840','0'] if rec['width']>3840 else []
        assert rec['orientation'] in (0,1),(k,rec['orientation'])
        subprocess.run(['cwebp','-quiet','-sharp_yuv','-metadata','icc','-mt','-q','89',*args,str(p),'-o',str(target)],check=True)
        with Image.open(target) as im:rec.update(webp_size=list(im.size),webp_sha256=digest(target))
        credits.append(f"| [{rec['title']}]({target.name}) | [{rec['work']}]({rec['page']}) | {rec['credit']} | [{rec['licence']}]({rec['terms']}) |")
    (folder/'README.md').write_text('\n'.join(credits)+'\n')

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('--index',action='store_true',help='Register the original Commons API observations')
    args=cli.parse_args()
    data=register(args.cache) if args.index else json.loads((DATA/'photos.json').read_text())
    print('Orientation',[(k,r['orientation'])for k,r in data['photos'].items() if r['orientation']!=1],flush=True)
    export(args.cache,data)
    if args.index:write(DATA/'photos.json',data)

"""Individually licensed reference photos. Never used for game textures."""
import argparse,datetime,json,re,subprocess
from hashlib import sha1
from pathlib import Path
from PIL import Image
from paths import HERE,DATA,write,digest
VIEWS={
 'go0':('GOOS','The necks of the San Juan','Three turns, two deeply cut saddles and a level line at the horizon.'),
 'go4':('GOOS','Raking light','Low light reaches the upper shelves first.'),
 'go12':('GOOS','Inside the hairpin','Thin, resistant ledges alternate with steep talus fans.'),
 'go16':('GOOS','Meanders from the air','How the river folds back on itself across the plateau.'),
 'go22':('GOOS','A change of light','Wet red on the near edge and reflected sky in the channel.'),
 'go24':('GOOS','A single incised bend','Cliff breaks on opposite sides sit at similar heights.'),
 'go46':('GOOS','Shadow on the water','The muddy current is visible at the foot of the shaded cliff.'),
 'go47':('GOOS','On the rim','Full width of the meanders and the two skyline notches.'),
 'va0':('VALL','Floor of the valley','Broken blocks and low gray-green shrubs interrupt the red ground.'),
 'va12':('VALL','Late light on the pillar','Slender stem, offset cap and shadow on the nearest bench.'),
 'va13':('VALL','Battleship Rock in profile','Read the long, serrated upper edge against the sky.'),
 'va17':('VALL','A narrow tower','The pale shoulder and stacked column that survive even at distance.'),
 'va19':('VALL','Castle Butte','The tall, asymmetric crown and sloping band at its base.'),
 'va25':('VALL','Seven Sailors','The separated blocks at the eastern approach.'),
 'va26':('VALL','Battleship Rock end on','Compare the prominence of the bow with the broadside.'),
 'va28':('VALL','At the base of Castle Butte','Low scrub, sloping ground, red apron and vertical wall.'),
 'du0':('MOKI','Below the Dugway','Warning board, dark pavement and the first yellow cut.'),
 'du1':('MOKI','The gravel bench','Pale track against the red-brown cliff and the steep shoulder.'),
 'du3':('MOKI','Edge of Cedar Mesa','Width of the ledges and open country across the valley.'),
 'du4':('MOKI','Mokee Dugway','Historic green board at the crest, including the older spelling.'),
 'du9':('MOKI','The distant buttes','A second skyline beyond the red platforms.'),
 'du21':('MOKI','Cloud shadow below','Low sandstone fins against the shadow and pale road.'),
 'du23':('MOKI','Looking back at the approach','The pavement wavers in and out of the afternoon shadow.'),
 'du24':('MOKI','From above the turn','The road below is a fine line seen from an exposed shoulder.'),
 'br10':('NABR','Kachina from the rim','A deep shaded portal in a broad band of pale sandstone.'),
 'br11':('NABR','Beneath Kachina','Profile of the inner bend and heavy soffit. A pool after runoff.'),
 'br41':('NABR','Sipapu from the mesa','The opening is darker than the far wall and set below the horizon.'),
 'br124':('NABR','Night at Owachomo','The thin stone roof cuts across the star field.'),
 'br128':('NABR','Owachomo from below','The underside slopes gently upward, reaching a knife edge in the middle.'),
 'br137':('NABR','Owachomo approach','Rock layers and the daylight visible above the nearer bench.'),
 'br151':('NABR','The approach to Sipapu','The arch emerges beyond the cliff on the right.'),
 'br152':('NABR','The inside of Sipapu','Under the crown, alternating golden stone and vertical streaks of varnish.'),
 'br157':('NABR','Across White Canyon','Compare the scale of Sipapu to the trees under it.'),
 'br170':('NABR','Sipapu in profile','The light face is broader at one end. A dark overhang frames the opening.'),
}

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
        credit=d['Artist']
        author=re.search(r'NPS photo by ([^)]*)',d.get('ImageDescription',''))
        if author:credit+=' • '+author.group(1)
        rows[k]=dict(code=code,title=title,usage=note,credit=credit,work=d['title'][5:],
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
    credits=['# Canyon Country · photo credits','',index['rights'],'',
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

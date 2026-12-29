"""Individually licensed reference photos. Never used for game textures."""
import argparse,datetime,json,re,subprocess
from hashlib import sha1
from pathlib import Path
from PIL import Image
from paths import HERE,DATA,write,digest
VIEWS={
 'sq29':('SEQU','General Sherman Tree','Compare the pale lower skirt with the darker taper high above the path.'),
 'sq39':('SEQU','Giant Forest from the road','Trunks screen each bend. Keep the ground bright in the gaps between them.'),
 'sq19':('SEQU','Giant Forest Museum','Match low roofs, green trim and the size of the building next to a mature sequoia.'),
 'sq49':('SEQU','Round Meadow','The clear centre ends abruptly at a wall of trees along Big Trees Trail.'),
 'sq14':('SEQU','Moro Rock stairway','The rail follows the breaks in the exposed granite. Check the steep drop on both sides.'),
 'sq10':('SEQU','Moro Rock','Use the curve of the bare face behind the ridgeline.'),
 'sq7':('SEQU','Tunnel Log straight on','The drive passes under the thick end. The low opening has rounded corners and an uneven sill.'),
 'sq5':('SEQU','Tunnel Log from the shoulder','Check the flared base, deep cut, bark line and sign against the road width.'),
 'sq2':('SEQU','Through the opening','Notice how the shade covers the near shoulder and gives way to bright pavement.'),
 'sq24':('SEQU','Crescent Meadow','Compare the edge of the grass with the forest of much smaller stems.'),
 'kg9':('KICA','Grand Sentinel','The light ridge rises behind a darker near wall. Keep the lower face broken.'),
 'kr0':('KICA','North Dome','The National Archives view, about 1936. Use for the skyline and cliff relief only.'),
 'kg5':('KICA','South Fork near Zumwalt Meadow','Look west. The trees on the near bank push the view back along the river.'),
 'kg23':('KICA','From the river','The straight, sunlit wall above this bend rises well above the trees.'),
 'kg0':('KICA','Roaring River Falls','Check the lip, the slot between the granite walls and the plunge pool.'),
 'kr9':('KICA','Lower pool','Bright foam crosses the darker green water beneath the falls.'),
 'yf4':('YOSE','Cook’s Meadow','The grass meets a continuous band of conifers. Compare the track and the open space leading up to the valley wall.'),
 'yf3':('YOSE','Half Dome from Cook’s Meadow','The left edge of Half Dome rises abruptly. Trace the longer curve down to the right above the trees.'),
 'yf2':('YOSE','Yosemite Falls from Cook’s Meadow','The upper fall drops through a notch to the left of the high point. Check the width of the opening between the trees.'),
 'yv5':('YOSE','Sentinel Bridge','Granite parapets sit at the edges of the road. Check tree height and the view up the valley.'),
 'yv2':('YOSE','Sentinel Bridge and Half Dome','A low river view puts the granite silhouette directly above the span.'),
 'yv4':('YOSE','The bridge from below','Look at the curve of the arch, the waterline and the rise of the deck.'),
 'tg21':('TIOG','From Soda Springs','Low wet grass separates the river from the forest floor in the distance.'),
 'tg20':('TIOG','Parsons Memorial Lodge','The chimney breaks the low roof. Rough stone takes most of the facade.'),
 'tg29':('TIOG','Tuolumne Meadows in autumn','Compare the warm grass and the cooler bends of the river at meadow level.'),
 'tg24':('TIOG','Lembert Dome','At the fork in the river the pale top shows above the trees. Follow the long shoulder.'),
 'tg3':('TIOG','Lembert Dome and Mount Dana','Use the two distinct silhouettes and the slope of the meadow in front.'),
 'tg25':('TIOG','Lyell Fork','Light granite bars divide the water into channels.'),
 'tg32':('TIOG','Dana Meadows','From the slope above, check the shapes of the ponds and dark fingers of forest.'),
 'tg14':('TIOG','Gaylor Lakes basin','Winter view toward Mount Dana. Check relief and the far sequence of ridges.'),
 'tg55':('TIOG','Tioga Lake','Compare the low shore east of the pass with the rising hillside opposite.'),
 'tg59':('TIOG','Tioga Peak','At the far side of the lake the warm flank of the peak catches the last light.'),
}

def date(v):
    for fmt in ('%Y-%m-%d','%d %B %Y','%B %d, %Y'):
        for n in range(min(len(v),26),8,-1):
            try:return datetime.datetime.strptime(v[:n],fmt).date().isoformat()
            except ValueError:pass
    return v

def register(cache):
    source={k:json.loads((cache/(k[:2]+'-ok.json')).read_text())[k] for k in VIEWS}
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
        credit=d['Artist'].replace(' (talk · contribs)','')
        author=re.search(r'NPS photo by ([^)]*)',d.get('ImageDescription',''))
        if author:credit+=' • '+author.group(1)
        rows[k]=dict(code=code,title=title,usage=note,credit=credit,work=d['title'][5:],
              file=p.name,page=d['descriptionurl'],id=d['id'],url=d['url'].split('?')[0],
              licence=lic,terms=d.get('LicenseUrl',d['descriptionurl']).replace('http://','https://'),
              reported_lonlat=point,cameraDate=None if k in ('kr0','tg20') else date(d['DateTimeOriginal'].removeprefix('Taken on ')),
              dateText='circa 1936' if k=='kr0' else d['DateTimeOriginal'],width=size[0],height=size[1],orientation=orientation,
              bytes=p.stat().st_size,sha256=digest(p),accessed='2026-12-29')
    return dict(provider='Wikimedia Commons • individual photographers',photos=rows,
        rights='Separate photographs. Each WebP retains the licence of its original, including ShareAlike where indicated. Resized and encoded, with orientation applied. No endorsement. Reported locations are approximate and may describe the subject.')

def export(cache,index):
    folder=HERE/'plates'
    folder.mkdir(exist_ok=True)
    credits=['# High Sierra · photo credits','',index['rights'],'',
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
    cli.add_argument('--index',action='store_true',help='Register Commons observations')
    args=cli.parse_args()
    data=register(args.cache) if args.index else json.loads((DATA/'photos.json').read_text())
    print('Orientation',[(k,r['orientation'])for k,r in data['photos'].items() if r['orientation']!=1],flush=True)
    export(args.cache,data)
    if args.index:write(DATA/'photos.json',data)

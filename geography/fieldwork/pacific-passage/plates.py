"""Individually licensed reference photos. Never used for game textures."""
import argparse,datetime,json,re,subprocess
from hashlib import sha1
from pathlib import Path
from PIL import Image
from paths import HERE,DATA,write,digest
VIEWS={
 'evd1':('DIAB','Thunder Arm','The pale water runs into a dark forested valley under Colonial Peak.'),
 'evd3':('DIAB','Davis Peak','The opposite bank fills the middle distance.'),
 'evd10':('DIAB','Diablo Lake from the rim','Check the outer ridge above the near peninsula in muted light.'),
 'evd4':('DIAB','Overlook edge','An example of rock, trees and roadway at the turnout.'),
 'evp8':('DECP','North Beach Trail','Trees close around the route before the shoreline opens.'),
 'eve1':('EBEY','Reserve fields','Contrast the broad yellow band with the small patches of trees.'),
 'eve2':('EBEY','Prairie edge','Rectangular parcels meet the curved waterline at a steep bluff.'),
 'eve3':('EBEY','South from the bluff','Low autumn fields run along the beach. Check the turn by the water.'),
 'eve4':('EBEY','Farm roofs','The silos stand just above the barns. Follow the fence line.'),
 'eve12':('EBEY','Shoreline arc','The bluff bends into the Sound. A bare beach remains below the trail.'),
 'evt8':('EBEY','Admiralty Head','White light tower, red roof and broad lantern, at Fort Casey.'),
 'evt12':('FERRY','Port Townsend','Two ferries at the slip. Check the rows of windows above the vehicle deck.'),
 'evt14':('FERRY','Landing at Port Townsend','The terminal from the water. Piles stand beyond the walkway.'),
 'evh3':('OLYM','Nurse log','Compare the scale of growth on fallen timber with upright trunks.'),
 'evh4':('OLYM','Moss drapery','Moss hanging from a maple branches into separate, backlit clumps.'),
 'evh13':('OLYM','Hoh valley understory','Dark trunks stand out against the green near the forest floor.'),
}
HAER={
 'arch332-0':('WA-24-F-1','North spillway','The long apron and abutment viewed from the northwest.',332),
 'arch332-1':('WA-24-F-2','Southwest view','Compare the row of shallow arches, stepped wall and gallery over the gorge.',332),
 'arch332-5':('WA-24-F-6','Across the crest','Pairs of ornamental lamps and the two hoist tracks at road level.',332),
 'arch332-7':('WA-24-F-8','Spill gates','Downstream, the curved Tainter gate sits between thrust piers below the road.',332),
 'arch332-8':('WA-24-F-9','Gate profile','Separate the recessed steel panel from the mass of the upstream projection.',332),
 'loc332plan':('WA-24-F, sheet 1','Diablo Dam plan','Two groups of 12 and 7 flank the arch. The valve house is downstream.',332),
 'arch460-3':('WA-104-1','Lighthouse Point','Both bridges from the point. Canoe Pass is on the left.',460),
 'arch460-0':('WA-104-5-CT','Two spans','Pass Island divides two distinct silhouettes seen from the northwest.',460),
 'arch460-1':('WA-104-6-CT','Southbound approach','The second crossing is partially masked until the bend.',460),
 'arch460-2':('WA-104-7-CT','Canoe Pass','The curved lower chord sits on two separate rock walls.',460),
 'arch458-0':('WA-103-8-CT','Deception Pass','Compare the cantilevers with the rising arch to the north.',458),
 'arch458-1':('WA-103-9-CT','North pier','Panel spacing, depth and taper of the lower chord.',458),
 'arch458-9':('WA-103-7','Driving south','Road, railings, sidewalks and end posts on the crossing.',458),
}

def date(v):
    for fmt in ('%Y-%m-%d','%d %B %Y','%B %d, %Y'):
        for n in range(min(len(v),26),8,-1):
            try:return datetime.datetime.strptime(v[:n],fmt).date().isoformat()
            except ValueError:pass
    return v

def register(cache):
    source={k:json.loads((cache/(k[:3]+'-ok.json')).read_text())[k] for k in VIEWS}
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
              reported_lonlat=point,cameraDate=None if k in ('evh3','evh4') else date(d['DateTimeOriginal'].removeprefix('Taken on ')),
              dateText=d['DateTimeOriginal'],width=size[0],height=size[1],orientation=orientation,
              bytes=p.stat().st_size,sha256=digest(p),accessed='2026-12-29')
    for k,(survey,title,usage,rec) in HAER.items():
        p=cache/(k+'.jpg')
        with Image.open(p) as im:size=im.size
        year='1987' if k in ('arch332-0','arch332-1') else '1989' if rec==332 else '1993'
        drawing=k=='loc332plan'
        if drawing:year=None
        rows[k]=dict(code='DIAB' if rec==332 else 'DECP',title=title,usage=usage,
          credit=('' if drawing else 'Jet Lowe, ')+'Historic American Engineering Record, Library of Congress',
          work='HAER '+survey,file=p.name,id=survey,page='https://www.loc.gov/item/wa0'+str(rec)+'/',
          url=(cache/(p.name+'.url')).read_text().strip(),licence='US government drawing · no known restrictions' if drawing else 'US government photograph · no known restrictions',
          terms='https://www.loc.gov/rr/print/res/114_habs.html',reported_lonlat=None,cameraDate=year,dateText=year or 'Plan and elevations',
          captionIndex=(cache/('loc'+str(rec)+'cap.pdf.url')).read_text().strip(),orientation=1,width=size[0],height=size[1],
          bytes=p.stat().st_size,sha256=digest(p),accessed='2026-12-29')
    return dict(provider='Wikimedia Commons • individual photographers • Library of Congress',photos=rows,
        rights='Separate photographs. Each WebP retains the licence of its original, including ShareAlike where indicated. Resized and encoded, with orientation applied. No endorsement. Reported locations are approximate and may describe the subject.')

def export(cache,index):
    folder=HERE/'plates'
    folder.mkdir(exist_ok=True)
    credits=['# Pacific Passage · photo credits','',index['rights'],'',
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
    cli.add_argument('--index',action='store_true',help='Register Commons observations and HAER image index')
    args=cli.parse_args()
    data=register(args.cache) if args.index else json.loads((DATA/'photos.json').read_text())
    print('Orientation',[(k,r['orientation'])for k,r in data['photos'].items() if r['orientation']!=1],flush=True)
    export(args.cache,data)
    if args.index:write(DATA/'photos.json',data)

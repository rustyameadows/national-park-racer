"""Individually licensed reference photos. Never used for game textures."""
import argparse,datetime,json,re,subprocess
from hashlib import sha1
from pathlib import Path
from PIL import Image
from paths import HERE,DATA,write,digest
VIEWS={
 'bry45':('AMPH',"Inspiration Point","Backlit rows lead down to the treeline."),
 'bry46':('AMPH',"Sunset Point","Open ridge and scale at the lip of the switchbacks."),
 'bry48':('AMPH',"Below the rim","Retaining shoulder, handrail and wall texture."),
 'bry76':('AMPH',"Hoodoos at daybreak","The illuminated band is narrow. Preserve the dark pines underneath."),
 'bry80':('AMPH',"The amphitheater","Fin spacing and erosion channels in oblique light."),
 'bry285':('AMPH',"Thor’s Hammer","A broad flat crown on a neck with two pronounced changes in width."),
 'bry60':('AMPH',"A window","A through opening with a pale, irregular rim."),
 'bry67':('AMPH',"Bryce Point","Whole basin, including forest and the tableland beyond."),
 'hog100':('HOGB',"Lower Calf Creek Falls","The white water falls free of a dark, striped wall. Autumn cottonwood for scale."),
 'hog112':('HOGB',"Calf Creek from Route 12","Pale knuckled rock across a deeply shaded ravine."),
 'hog116':('HOGB',"Across the crest","Narrow shoulder and a bend with the far road visible."),
 'hog205':('HOGB',"The long descent","Power poles and the depth of the white basin below."),
 'hog206':('HOGB',"Crossing the crown","Low brush, road paint and the width of the bench."),
 'hog197':('HOGB',"Roadside scale","View toward the river. Utility poles follow only one side."),
 'hog190':('HOGB',"The canyon floor","The orange lip over the light lower wall and tall trees."),
 'hog321':('HOGB',"Escalante Natural Bridge","Dark varnish and the band of daylight above the cottonwoods."),
 'lng142':('LCYN',"The Gulch","The road curls under the cliff and climbs to the bench."),
 'lng158':('LCYN',"Wolverine Road","Regional reference for the bench. Taken beyond the short in-game spur."),
 'lng292':('LCYN',"Burr Trail from above","Cliff cap and the scale of the pavement below."),
 'lng353':('LCYN',"Long Canyon approach","The relationship of the line to the dry wash."),
 'lng354':('LCYN',"At the break","Where the red walls give way to pale, detached towers."),
 'lng358':('LCYN',"Climbing out","The opening between two very different layers of rock."),
 'lng359':('LCYN',"Long Canyon at road level","Sweeping undercut on the inside bend."),
 'lng360':('LCYN',"Wingate wall","Dark water stains and parallel, near-vertical seams."),
 'bur291':('BURR',"Burr Trail Overlook","The painted slopes and the blue horizon beyond."),
 'bur288':('BURR',"Waterpocket Fold","White stone above the red cut and the tilted basin beyond."),
 'bur289':('BURR',"The switchbacks","Stacked grades and almost parallel lower traverses."),
 'bur290':('BURR',"The east opening","The white cap stands off from the darker ground below."),
 'bur165':('BURR',"On the Burr Trail","Lens of sandstone pitching down toward the valley floor."),
 'bur183':('BURR',"Strike Valley north","Slope of the Fold and the long parallel ridges."),
 'bur182':('BURR',"The Henry Mountains","Distant blue silhouette and striped plain."),
 'bur169':('BURR',"Down the grade","The lower traverse and dirt line where it enters the notch."),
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
        rows[k]=dict(code=code,title=title,usage=note,credit=('FHWA National Scenic Byways Program • photographer uncredited' if d['Artist'].startswith('Unknown author') else d['Artist']),work=d['title'][5:],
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
    credits=['# The Grand Staircase · photo credits','',index['rights'],'',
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

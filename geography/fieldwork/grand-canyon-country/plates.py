"""NPS-credited study plates. Use only photos with confirmed agency credit."""
import argparse
import json
from pathlib import Path
import subprocess
from PIL import Image
from paths import DATA, HERE, digest, write

# Keys point to the unchanged archive inputs. Structured collection IDs refer
# to the URL and its credit, not the mutable order on the current page.
VIEWS={
 'waca0':('WACA','Valley and peaks','Use the high pale shelves and the opposing wall for scale. The dwellings remain outside play.'),
 'wacavc1':('WACA','Looking from the patio','Pelley’s view from behind the visitor center. Separate the wooded spine from the distant wall.'),
 'waca5':('WACA','Rim overlook','Low rails and a square end on the asphalt walk. The snow is a seasonal reference.'),
 'wacavc0':('WACA','Visitor center','Horizontal timbers over a recessed entry, pale masonry and a deep porch.'),
 'np6':('BONI','Cinder Hills Overlook','The rusty shoulder breaks across the dark flank of the cone. Keep the sign below the profile.'),
 'sucr1':('BONI','Bonito Lava Flow','Large black blocks give way to a smooth cinder slope and an orange lip.'),
 'np3':('BONI','Lava beside the road','Compare the split rails, black clinker and pines across the aʻa trailhead.'),
 'np5':('BONI','The flow from above','Use this high view to check the area of the dark tongue. The vantage is outside the game route.'),
 'sucr2':('BONI','The peaks behind Lenox','Check the white summit and the darker, rounded foreground from the return direction.'),
 'sucrvc0':('BONI','Forest entrance','A deep brown gable, local stone and dark timber in the pines.'),
 'np27':('WUPA','Winter grass and juniper','The San Francisco Peaks above a low, open horizon. Separate seasonal snow from the everyday ground colour.'),
 'wupavc1':('WUPA','Eastern view','The far line of the Painted Desert is a narrow ribbon beyond the parking area. Keep the road foreground simple.'),
 'wupavc0':('WUPA','Visitor center','Low roof, rust-coloured masonry and a pale walk, at the public road entrance.'),
 'wupavc3':('WUPA','Picnic terrace','Look east from the table line and compare the spacing of shrubs.'),
 'np25':('WUPA','Dormant grasses','Short bunches break into separate strands in a winter view.'),
 'np28':('WUPA','Globemallow','Sparse orange accents along the margins in spring.'),
 'wupa3':('WUPA','After dark','Keep the horizon low in a night view. This is a sky reference, without a specific station.'),
 'np42':('GRCA','Grandview Point','Compare the sunlit spines, cool interior shadows and pale nearly level far rim.'),
 'np31':('GRCA','Desert View Drive','Look for the thin grey line set back from the break in the plateau. Aerial framing only.'),
 'np43':('GRCA','Lipan Point','Expose the near rim against the broad bend of the river and its layered walls.'),
 'np44':('GRCA','Moran Point','The side light on the caprock separates the nearest shelf from the red slopes.'),
 'np45':('GRCA','Duck on a Rock','Balance a pale, overhanging block on a thinner base. Keep the gap at its beak legible.'),
 'grca2':('GRCA','Vishnu Temple','Match the pale crown and the second tier against the cool ridge behind it.'),
 'grca4':('GRCA','Desert View','Check the tower silhouette at the far end of the drive.')
}
CREDITS={'np3':'NPS / Owen Ellis','np5':'NPS / Eileen B.','np6':'NPS / S. Bechara','np25':'NPS','np27':'NPS','np28':'NPS',
         'np31':'NPS / M. Quinn','np42':'NPS / M. Quinn','np43':'NPS / T. Karlovetz','np44':'NPS / Ty Karlovetz','np45':'NPS'}
PAGES={'np3':'sucr/planyourvisit/hikes-and-trails','np5':'sucr/learn/historyculture/places','np6':'places/cinder-hills-overlook',
       'np25':'wupa/learn/nature/plants','np27':'wupa/learn/nature/plants','np28':'wupa/learn/nature/plants',
       'np31':'grca/planyourvisit/desert-view-drive','np42':'places/000/grandview-point','np43':'places/000/lipan-point',
       'np44':'places/000/moran-point','np45':'places/000/duck-on-a-rock'}

def inspect(cache):
    d={}
    for k,(code,title,note) in VIEWS.items():
        p=cache/(k+'.jpg')
        url=p.with_suffix('.url').read_text()
        index=None
        if k in CREDITS:credit=CREDITS[k];ref=PAGES[k]
        else:
            unit=k[:4]
            index=f'https://www.nps.gov/{unit}/structured_data_{unit}.json'
            data=json.loads((cache/(unit+'.json')).read_bytes())
            vc='vc' in k
            ref=unit+('/planyourvisit/visitorcenters' if vc else '/index')
            rows=[r for v in data['visitorCenters'] for r in v['images']] if vc else data['images']
            row=next(r for r in rows if url.endswith(r.get('imageURL') or r.get('url')))
            credit=(row.get('creditText') or row.get('credit')).strip()
        assert 'NPS' in credit and '©' not in credit
        with Image.open(p) as im:
            w,h=im.size
            orient=im.getexif().get(274,1)
            date=im.getexif().get_ifd(34665).get(36867,'')[:10].replace(':','-') or 'Undated'
        d[k]=dict(code=code,title=title,usage=note,credit=credit,page='https://www.nps.gov/'+ref+'.htm',
                  metadata=index,file=p.name,bytes=p.stat().st_size,sha256=digest(p),url=url,width=w,height=h,
                  orientation=orient,cameraDate=date,accessed='2026-12-27')
    return dict(provider='National Park Service',rights='Agency-credited photographs, no copyright mark. Public domain. Keep credit. No endorsement.',
                policy='https://www.nps.gov/aboutus/disclaimer.htm',photos=d)

def export(cache,folder,index):
    folder.mkdir(parents=True,exist_ok=True)
    for k,rec in index['photos'].items():
        p=cache/rec['file']
        assert digest(p)==rec['sha256'] and rec['orientation']==1
        target=folder/(k+'.webp')
        args=['-resize','3840','0'] if rec['width']>3840 else []
        subprocess.run(['cwebp','-quiet','-sharp_yuv','-metadata','icc','-mt','-q','91',*args,str(p),'-o',str(target)],check=True)
        with Image.open(target) as im:rec.update(webp_size=list(im.size),webp_sha256=digest(target))

if __name__=='__main__':
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache',type=Path)
    cli.add_argument('--index',action='store_true',help='Register original NPS source metadata')
    args=cli.parse_args()
    data=inspect(args.cache) if args.index else json.loads((DATA/'photos.json').read_text())
    export(args.cache,HERE/'plates',data)
    if args.index:write(DATA/'photos.json',data)

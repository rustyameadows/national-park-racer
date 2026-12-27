"""Reference edition of credited ground views. Preserve each observation's identity."""
from pathlib import Path
import argparse
import json
import subprocess
from PIL import Image

from paths import DATA, HERE, PLAY, write, digest, read

NPS_RIGHTS='https://www.nps.gov/media/photo/gallery-item.htm?gid=0C8FAE0E-155D-451F-67F87A066EDC7D46&id=0d25acf9-155d-451f-6764-dab704bb5232'
COMMONS={
    'kit':('Kit Mountain','lns1122','2016-10-25'),
    'tule':('Big Bend NP Panoramic','Jonathan Cutrer','2019-02-16'),
}
VIEWS={
    'boquillas':('BOQU','Boquillas Overlook','The horizontal bright layer continues behind a darker shelf. The notch kinks left.'),
    'exhibit':('BOQU','Canyon exhibit','Compare the broad gravel forecourt and scrub lip with the tightly framed cliff.'),
    'canyon':('BOQU','Inside Boquillas Canyon','A low bank, pale gravel and two different wall faces. A walk, beyond the timed finish.'),
    'village':('BOQU','Rio Grande Village','The wetland, boardwalk and river run through a much greener belt than the upland road.'),
    'dugout':('BOQU','Dugout Wells','An isolated patch of shade on the return toward Panther Junction.'),
    'arroyo':('CHIS','Green Gulch','Open sotol grass and widely spaced trees frame the dark outcrops.'),
    'trees':('CHIS','Tree Zone','Canopy becomes tall enough to interrupt the view. Compare the stone coping against the path.'),
    'lost':('CHIS','Casa Grande','Upright flutes above the saddle. Side check from the Lost Mine walk.'),
    'window':('CHIS','Window View','Separate the sharper left profile and the rounded right shoulder. Keep the saddle open.'),
    'bibe27':('CHIS','Chisos skyline','The mountains rise from pale grass. Regional shapes only, no surveyed tripod.'),
    'kit':('ROSS','Kit Mountain from Sotol Vista','A telephoto view separates the nearer flat summit from the small cut in the distant rim.'),
    'tule':('ROSS','Tule Mountain from Sotol Vista','A second bearing shows overlapping mesas. It does not face the canyon mouth.'),
    'mule':('ROSS','Mule Ears','Separate twin rhyolite spires behind pale bands of tuff. Prickly pear at the near edge.'),
    'burro':('ROSS','Lower Burro Mesa','Cream beds sit between dark ledges off the drive. A trail approach.'),
    'tuff':('ROSS','Tuff Canyon','A short gorge in the light volcanic rock near the road to Castolon.'),
    'santa':('ELEN','Santa Elena Overlook','From the higher approach the wall appears nearly continuous except for a narrow cut.'),
    'elena':('ELEN','Santa Elena trailhead','Low trees hide parts of the cliffs at the turn. Hold the roof and trail sign off the racing line.'),
    'bibe21':('ELEN','Santa Elena Canyon','The cool Texas bank and the warmer opposite wall converge above a narrow river.'),
    'bibe23':('ELEN','River corridor','The green margins follow the channel. Regional palette only, camera location unconfirmed.'),
    'bibe24':('ELEN','Ocotillo','Branch spacing and red flower tips. A flowering study, not a simultaneous season at every stop.'),
}

def encode(cache,folder):
    folder.mkdir(parents=True,exist_ok=True)
    for k,v in read('data/photos.json')['photos'].items():
        f=cache/v['file']
        assert digest(f)==v['sha256']
        resize=['-resize','3840','0'] if v['width']>3840 else []
        # Respect the camera orientation at decode. Strip other metadata from the derivative.
        args=['cwebp','-quiet','-sharp_yuv','-metadata','icc','-mt','-q','91',*resize]
        target=folder/(k+'.webp')
        if v['orientation']==3:
            from tempfile import TemporaryDirectory
            with TemporaryDirectory() as tmp:
                upright=Path(tmp)/'upright.ppm'
                subprocess.run(['magick',str(f),'-auto-orient','-depth','8',str(upright)],check=True)
                subprocess.run([*args,str(upright),'-o',str(target)],check=True)
        else:
            assert v['orientation']==1
            subprocess.run([*args,str(f),'-o',str(target)],check=True)

def register(folder):
    # Keep source checksums separate from the exact derivatives shipped with the book.
    index=read('data/photos.json')
    for k,rec in index['photos'].items():
        file=folder/(k+'.webp')
        with Image.open(file) as im:
            rec.update(webp_size=list(im.size),webp_sha256=digest(file))
    write(DATA/'photos.json',index)

def catalog(cache):
    src=json.loads((cache/'plates-more.json').read_text())
    d={}
    for k,(code,title,usage) in VIEWS.items():
        file=cache/('plate-'+k+'.jpg')
        url=(cache/('plate-'+k+'.url')).read_text()
        with Image.open(file) as im:
            w,h=im.size
            ex=im.getexif()
            orientation=ex.get(274,1)
            when=ex.get_ifd(34665).get(36867,'')[:10].replace(':','-') or 'Undated'
        if k in COMMONS:
            entry,credit,when=COMMONS[k]
            page='https://commons.wikimedia.org/wiki/File:'+entry.replace(' ','_')+'.jpg'
            label='CC BY 2.0'
            terms='https://creativecommons.org/licenses/by/2.0/'
            source=entry+'.jpg • Wikimedia Commons'
        else:
            m=src[k]
            credit=m['credit']
            assert url==m['url'] and 'NPS' in credit.upper() and '©' not in m['caption']
            page=m['page'];label='Public domain • NPS credit'
            terms=NPS_RIGHTS
            source='National Park Service • '+url.split('/')[-1]
        d[k]=dict(stop=PLAY[code],title=title,credit=credit,date=when,source=source,page=page,url=url,rights=label,
                  license=terms,usage=usage,kind='photograph',file=file.name,width=w,height=h,orientation=orientation,
                  bytes=file.stat().st_size,sha256=digest(file))
    write(DATA/'photos.json',dict(accessed='2026-12-27',provider='Big Bend National Park and Wikimedia Commons. Dates from camera metadata or individual records. No endorsement.',
        conversion='Original proportions, camera orientation normalized. WebP, quality 91, at most 3840 px wide. See plates.py. Retain the individual credits and terms.',photos=d))

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('cache',type=Path)
    p.add_argument('--index',action='store_true')
    p.add_argument('--output',type=Path,default=HERE/'plates')
    a=p.parse_args()
    if a.index:catalog(a.cache)
    encode(a.cache,a.output)
    if a.index:register(a.output)

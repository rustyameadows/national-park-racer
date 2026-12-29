"""North-up race studies from registered aerials. Each plane uses its own scale bar."""
from pathlib import Path
import argparse
from base64 import b64encode
from html import escape
import io,subprocess,tempfile
import numpy as np
from PIL import Image
import rasterio as rio
from rasterio.transform import from_bounds
from rasterio.warp import reproject, Resampling
from shapely.ops import substring
from paths import PLAY,PARKS,AREA,RACES,ZONE,HERE,read,routes
from alignment import fitted
from plan import survey,choices
from assess import match

# The right hand window uses independent evidence where an ortho and the
# terrain disagree. Magnification remains isotropic even at the edges.
PLATES={
 'SEQU':('Sequoia','Stage','seq-forest',['seq-generals','seq-log','seq-museum','seq-crescent'],
         'The fork at Tunnel Log','seq-log',(342375,4046708,199),'Race through the trunk. The bypass rejoins on the far side.'),
 'KICA':('Kings Canyon','Stage','kin-cedar',['kin-entry','kin-camp','kin-river','kin-falls','kin-meadow','kin-end'],
         'A right turn across the South Fork','kin-camp',(350960,4072880,931),'West Side Drive takes the race to the opposite bank.'),
 'YOSE':('Cook’s Meadow Loop','One lap','val-cooks',[],
         'Above Sentinel Bridge','val-cooks',(271773,4180560,310),'The timing line stays on the meadow side of the Merced.'),
 'TIOG':('Tioga Pass','Stage','tio-crest',['tio-pothole','tio-dome','tio-gate','tio-fork','tio-camp'],
         'Across the Tuolumne','tio-camp',(292927,4194688,950),'Turn away from the water toward Lembert Dome.')}
TABLES=read('imagery/register.json')['sheets']

def text(x,y,label,size=23,weight=400,colour='#191b19',align='start'):
    return f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{weight}" fill="{colour}" text-anchor="{align}">{escape(str(label))}</text>'

def raster(box,dims,keys):
    w,h=dims
    dst=np.zeros((3,h,w),'u1')
    for key in keys:
        spec=TABLES[key];path=HERE/'imagery'/spec['file']
        if path.suffix=='.tif':
            with rio.open(path) as ds:a=ds.read([1,2,3])
        else:a=np.moveaxis(np.array(Image.open(path).convert('RGB')),2,0)
        reproject(a,dst,src_transform=from_bounds(*spec['bounds'],a.shape[2],a.shape[1]),src_crs=spec['crs'],
                  dst_transform=from_bounds(*box,w,h),dst_crs=spec['crs'],init_dest_nodata=False,
                  resampling=Resampling.bilinear,num_threads=2)
    missing=np.max(dst,axis=0)==0
    if missing.any():raise ValueError(('uncovered aerial',keys,int(missing.sum()),box))
    stream=io.BytesIO()
    Image.fromarray(np.moveaxis(dst,0,2)).save(stream,format='PNG',compress_level=1)
    return b64encode(stream.getvalue()).decode()

def frame(svg,name,rect,centre,extent,keys,road,raw,area,scale_bar):
    x,y,w,h=rect;cx,cy=centre
    pitch=extent/w
    box=(cx-w*pitch/2,cy-h*pitch/2,cx+w*pitch/2,cy+h*pitch/2)
    data=raster(box,(round(w*2),round(h*2)),keys)
    def at(p):
        return (np.asarray(p)-[cx,cy])*[1/pitch,-1/pitch]+[x+w/2,y+h/2]
    svg.extend([f'<clipPath id="{name}"><rect x="{x}" y="{y}" width="{w}" height="{h}"/></clipPath>',
         f'<g clip-path="url(#{name})"><image x="{x}" y="{y}" width="{w}" height="{h}" xlink:href="data:image/png;base64,{data}"/>'])
    def line(g,c,b,opacity=1,dash='none'):
        points=at(list(g.simplify(pitch*.18).coords))
        string=' '.join(f'{u:.2f},{v:.2f}' for u,v in points)
        svg.append(f'<polyline fill="none" points="{string}" stroke="{c}" stroke-width="{b}" opacity="{opacity}" stroke-dasharray="{dash}"/>')
    for k,g in fitted().items():
        if ZONE[k]!=area:continue
        if g.bounds[0]>box[2] or g.bounds[1]>box[3] or g.bounds[2]<box[0] or g.bounds[3]<box[1]:continue
        if area=='seq' and k=='fork' and name=='inset':
            line(g,'#262b24',8,.84)
            line(g,'#ffe7a2',5,.97)
        else:line(g,'#f8ebc4',2,.77)
    line(road,'#100f0c',9,.72)
    line(road,'#fb5a28',6)
    line(raw,'#342715',3,1,'3 9')
    line(raw,'#fff',1.4,1,'3 9')
    if name=='inset' and area=='seq':
        u,v=at(read('data/timber.json')['tunnel']['origin'])
        svg.extend([f'<circle cx="{u}" cy="{v}" r="17" fill="none" stroke="#161616" stroke-width="6"/>',
                    f'<circle cx="{u}" cy="{v}" r="17" fill="none" stroke="white" stroke-width="3"/>'])
    for j,pt in enumerate([road.coords[0],road.coords[-1]]):
        if road.is_ring and j==1:continue
        u,v=at(pt)
        if not (x+21<=u<=x+w-21 and y+21<=v<=y+h-21):continue
        letter='S/F' if road.is_ring else 'SF'[j]
        rad=24 if road.is_ring else 18
        svg+=[f'<circle cx="{u}" cy="{v}" r="{rad}" fill="#10130f" stroke="white" stroke-width="3"/>',
              text(u,v+6,letter,18,700,'white','middle')]
    length=scale_bar/pitch
    ax=x+30;ay=y+h-28
    svg+=[f'<path d="M{ax-7} {ay} h{length+14}" stroke="#141612" stroke-width="23" opacity=".66"/>',
          f'<path d="M{ax} {ay} h{length}" stroke="white" stroke-width="4"/>',
          f'<rect x="{ax+length+6}" y="{ay-11.5}" width="77" height="23" fill="#141612" opacity=".66"/>',
          text(ax+length+44,ay+6,str(scale_bar)+' m',17,500,'white','middle'),'</g>']

def plot(code,out):
    title,style,broad,keys,detail,sheet,(e,n,span),cap=PLATES[code]
    m=read('profiles/options.json')[code][0]
    g,src,*_=match(code,choices()[code][0],routes())
    a,b,c,d=g.bounds
    width=max((c-a)*1.18,(d-b)*1.17*984/822)
    cx,cy=(a+c)/2,(b+d)/2
    pane=984
    if code=='YOSE':width=670
    if code=='KICA':cy=4073400
    if code=='TIOG':cy=4194760
    svg=['<svg viewBox="0 0 1920 1152" width="3840" height="2304" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">',
         f'<title>{escape(PARKS[code])} · California — {escape(title)}</title><rect width="1920" height="1152" fill="#fff"/>',
         '<g font-family="Helvetica Neue, Helvetica, sans-serif" stroke-linecap="round" stroke-linejoin="round">',
         text(54,58,PARKS[code]+'  ·  California',30,600),
         text(54,125,title,55,700),
         text(1866,58,'High Sierra   /   08.'+str(list(PLAY).index(code)+1),23,500,'#575c55','end'),
         text(1866,119,f"{style}    /    {m['length']/1609.344:.2f} mi",31,500,'#191b19','end')]
    frame(svg,'main',(54+(984-pane)//2,167,pane,822),(cx,cy),width,[broad]+keys,g,src,AREA[code],100 if code=='YOSE' else 500 if code=='SEQU' else 1000)
    frame(svg,'inset',(1086,167,780,408),(e,n),span,[sheet],g,src,AREA[code],100 if code in ('KICA','TIOG') else 25)
    svg.extend([text(1086,621,detail,29,600),text(1086,660,cap,23),
       text(1086,748,'Elevation',27,600),text(1866,748,f"{m['min']:.0f} – {m['max']:.0f} m",23,500,'#454841','end')])
    a=np.asarray(m['profile']);low,high=a[:,4].min(),a[:,4].max()
    xx=1088+a[:,0]/a[-1,0]*776;yy=936-(a[:,4]-low)/(high-low)*140
    pts=' '.join(f'{u:.1f},{v:.1f}' for u,v in zip(xx,yy))
    svg+=['<path d="M1088 936H1864M1088 796H1864" stroke="#d0d2d0" stroke-width="1"/>',
          f'<polygon points="1088,936 {pts} 1864,936" fill="#e7e9e4"/>',
          f'<polyline points="{pts}" stroke="#373b37" fill="none" stroke-width="4"/>',
          text(1088,982,'Start',22),text(1864,982,'Finish',22,400,'#191b19','end'),
          '<path d="M54 1028H1866" stroke="#d2d4d0" stroke-width="1"/>']
    for x,c,label in [(56,'#fb5a28','Race'),(232,'#484848','Source'),(444,'#c6b380','Other paths')]:
        dash='stroke-dasharray="3 7"' if label=='Source' else ''
        svg+=[f'<path d="M{x},1081 h45" stroke="{c}" stroke-width="5" {dash}/>',text(x+60,1089,label,22)]
    zone='11N'
    svg+=[text(1866,1089,'North up   /   USDA NAIP 2024   /   USGS 3DEP & NTD   /   NAD83 UTM '+zone,20,400,'#515650','end'),'</g></svg>']
    with tempfile.TemporaryDirectory() as tmp:
        png=Path(tmp)/'survey.png'
        subprocess.run(['rsvg-convert','--unlimited','-w','3840','-o',str(png)],input='\n'.join(svg).encode(),check=True)
        subprocess.run(['cwebp','-q','89','-mt','-sharp_yuv','-quiet',str(png),'-o',str(out)],check=True)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,default=HERE/'maps')
    p.add_argument('--only',nargs='+',choices=PLAY)
    opt=p.parse_args()
    opt.output.mkdir(parents=True,exist_ok=True)
    for code in opt.only or PLAY:
        print(code,flush=True)
        plot(code,opt.output/(PLAY[code]+'.webp'))

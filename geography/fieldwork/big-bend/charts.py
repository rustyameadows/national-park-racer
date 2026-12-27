"""Write scale-true research maps, including the source line and a wheel profile."""
import argparse
from pathlib import Path
from html import escape
import math
import base64
import subprocess
import tempfile
import numpy as np
from shapely.ops import substring
from paths import HERE, PLAY, read
from capture import routes
from alignment import fitted
from heights import follow
from plan import SECTORS

# Show the complete racing line, including turns and runoff where available.
PLATES={
 'BOQU':('Boquillas Canyon','boquillas',[697260,3230360,702820,3233040]),
 'CHIS':('Chisos Basin','chisos',[663400,3238200,670200,3244120]),
 'ROSS':('Ross Maxwell Scenic Drive','ross',[653270,3231400,659210,3235210]),
 'ELEN':('Santa Elena Canyon','santa',[634620,3224510,641560,3228590]),
}

def plot(code,dst):
    entry=read('profiles/options.json')[code][0]
    key=entry['key']
    g=fitted()[key]
    src=routes()[key]
    title,image,limits=PLATES[code]
    l,b,r,t=limits
    scale=min(1496/(r-l),792/(t-b))
    w,h=(r-l)*scale,(t-b)*scale
    x0=800-w/2;y0=120+(792-h)/2
    def pt(p):return (p-[l,t])*[scale,-scale]+[x0,y0]
    pic=read('imagery/register.json')['sheets'][image]
    a,bb,z,tt=pic['bounds']
    ix,iy=pt(np.array([a,tt]))
    # Feed the rasterizer an embedded map so the result has no external URL dependencies.
    image_bytes=subprocess.check_output(['magick',str(HERE/'imagery'/(image+'.webp')),'png:-'])
    data_url='data:image/png;base64,'+base64.b64encode(image_bytes).decode()
    svg=[f'<svg viewBox="0 0 1600 1200" width="1600" height="1200" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">',
         f'<title>Big Bend National Park · Texas — {escape(title)}</title>',
         '<rect width="1600" height="1200" fill="#fff"/>',
         '<g font-family="Helvetica Neue, Helvetica, sans-serif" fill="#191b19">',
         f'<text x="52" y="43" font-size="21" letter-spacing="1.5">BIG BEND NATIONAL PARK · TEXAS     /     {code}</text>',
         f'<text x="52" y="91" font-size="41" font-weight="bold">{escape(title)}</text>',
         f'<text x="1548" y="91" font-size="26" text-anchor="end">{entry["title"]}   /   {entry["length"]/1000:.2f} km</text>',
         f'<defs><clipPath id="window"><rect x="{x0}" y="{y0}" width="{w}" height="{h}"/></clipPath></defs>',
         f'<g clip-path="url(#window)"><image xlink:href="{data_url}" preserveAspectRatio="none" x="{ix}" y="{iy}" width="{(z-a)*scale}" height="{(tt-bb)*scale}"/>']
    def draw(p,color,width,opacity=1,dashed=False):
        coords=' '.join(f'{x:.2f},{y:.2f}' for x,y in p)
        dash='stroke-dasharray="6 5"' if dashed else ''
        svg.append(f'<polyline stroke="{color}" stroke-linejoin="round" stroke-linecap="round" fill="none" opacity="{opacity}" stroke-width="{width}" {dash} points="{coords}"/>')
    def line(geom,*args):draw(pt(np.asarray(geom.simplify(.28).coords)),*args)
    for other,alt in fitted().items():
        if other==key:continue
        if alt.bounds[0]>r or alt.bounds[2]<l or alt.bounds[1]>t or alt.bounds[3]<b:continue
        line(alt,'#fff7ce',2,.85)
    line(g,'white',3,.78)
    fit=substring(g,entry['start'],entry['end'])
    line(fit,'#231914',9,.68);line(fit,'#ff6934',6)
    line(src,'#f9fbff',1.35,.96,True)
    for j,station in enumerate([entry['start'],entry['end']]):
        x,y=pt(follow(g,station))
        if not(x0<x<x0+w and y0<y<y0+h):continue
        svg+= [f'<circle cx="{x}" cy="{y}" r="16" fill="#132e30" stroke="white" stroke-width="3"/>',
               f'<text x="{x}" y="{y+6}" text-anchor="middle" fill="white" font-weight="700" font-size="18">{"SF"[j]}</text>']
    bar=500 if scale*500<230 else 100
    xx=x0+29;yy=y0+h-27
    svg += [f'<path d="M{xx},{yy} h{bar*scale}" stroke="black" stroke-width="8"/>',
            f'<path d="M{xx},{yy} h{bar*scale}" stroke="white" stroke-width="4"/>',
            f'<text x="{xx}" y="{yy-13}" fill="white" stroke="#282419" stroke-width="4" paint-order="stroke" font-size="18">{bar} m</text></g>']
    profile=np.array(entry['profile'])
    x=52+1496*profile[:,0]/entry['length']
    low=math.floor(profile[:,4].min()/5)*5
    high=math.ceil(profile[:,4].max()/5)*5
    def level(z):return 1083-(z-low)*94/(high-low)
    svg+=[f'<text x="52" y="960" font-size="22">Elevation   ·   {low}–{high} m</text>',
          '<text x="1548" y="960" text-anchor="end" font-size="19">Orange · fitted line     /     Dashed · public inventory     /     Pale · surrounding paths</text>']
    draw(np.c_[x,level(profile[:,3])],'#b8b8b8',2)
    draw(np.c_[x,level(profile[:,4])],'#d9592a',3)
    for i,(s,label) in enumerate(SECTORS[code]):
        q=52+(s-entry['start'])*1496/entry['length']
        align='end' if q>1380 else 'start'
        row=1117+(i%2)*22
        svg+=[f'<path d="M{q},985 V1096" stroke="#232323" opacity=".34" stroke-width="1.2"/>',
              f'<text font-size="17" x="{q}" text-anchor="{align}" y="{row}">{escape(label)}</text>']
    svg+=['<text font-size="16" x="52" y="1178">USDA FSA · October 2024 NAIP   /   NPS, Census and USGS · 3DEP   /   NAD83 UTM 13N · north up   /   Game research</text></g></svg>']
    with tempfile.TemporaryDirectory() as tmp:
        png=Path(tmp)/'chart.png'
        subprocess.run(['rsvg-convert','--unlimited','-w','3840','-o',str(png)],input='\n'.join(svg).encode(),check=True)
        subprocess.run(['cwebp','-q','88','-mt','-sharp_yuv','-quiet',str(png),'-o',str(dst)],check=True)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,default=HERE/'maps')
    a=p.parse_args()
    a.output.mkdir(exist_ok=True,parents=True)
    for code,slug in PLAY.items():
        plot(code,a.output/(slug+'.webp'))

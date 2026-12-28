"""Comparable north-up views. Each option has an independent scale bar."""
from pathlib import Path
import argparse,tempfile,subprocess
from html import escape
import numpy as np
from charts import text,frame
from paths import AREA,PLAY,PARKS,HERE,read,routes
from plan import choices
from assess import match

def sheet(code,out):
    options=choices()[code];area=AREA[code]
    metrics=read('profiles/options.json')[code]
    count=len(options)
    width=1820/count-24;h=580.
    svg=['<svg viewBox="0 0 1920 1152" width="3840" height="2304" xmlns="http://www.w3.org/2000/svg" xmlns:xlink="http://www.w3.org/1999/xlink">',
         f'<title>{escape(PARKS[code])} · Utah · Route studies</title><rect width="1920" height="1152" fill="white"/>',
         '<g font-family="Helvetica Neue, Helvetica, sans-serif" stroke-linecap="round" stroke-linejoin="round">',
         text(62,75,PARKS[code]+'  ·  Utah',40,600),
         text(1858,74,'Route studies   /   04.'+str(list(PLAY).index(code)+1),25,500,'#575c55','end')]
    for j,(o,r) in enumerate(zip(options,metrics)):
        x=62+j*(width+24)
        g,src,*_=match(code,o,routes())
        a,b,c,d=g.bounds
        span=max((c-a)*1.26,(d-b)*1.23*width/h)
        cx,cy=(a+c)/2,(b+d)/2
        keys=[area+'-region']
        if area=='bry':keys+=['bry-amphitheater','bry-point','bry-sunset']
        if code=='HOGB':keys+=['ctr-ridge','ctr-crown','ctr-hogback','ctr-creek']
        if code=='LCYN':keys+=['ctr-deer','ctr-long','ctr-cliffs']
        if code=='BURR':keys+=['ctr-fold','ctr-turns','ctr-drop']
        if code=='HOGB':cx=max(cx,458450+span/2.)
        if code=='LCYN' and j==3:cy=min(cy,4199950-span*h/width/2)
        bar=min([50,100,200,250,500,1000,1500],key=lambda u:abs(.17-u/span))
        colour='#191b19' if j==0 else '#565d56'
        svg.extend([text(x,142,'Race' if not j else 'Alternative '+str(j),23,500,colour),
            text(x,186,r['title'],min(31,1.78*width/len(r['title'])),600)])
        frame(svg,'axis'+str(j),(x,214,width,h),(cx,cy),span,keys,g,src,area,bar)
        data=np.array(r['profile']);xx=x+data[:,0]/data[-1,0]*width
        yy=974-(data[:,4]-data[:,4].min())/np.ptp(data[:,4])*100
        points=' '.join(f'{u:.1f},{v:.1f}' for u,v in zip(xx,yy))
        svg.extend([text(x,844,('Lap' if r['ring'] else 'Stage')+f"   {r['surfaceLength']/1000:.2f} km",23,500),
                    text(x+width,844,f"{r['min']:.0f} – {r['max']:.0f} m",22,400,colour,'end'),
                    f'<polygon points="{x},974 {points} {x+width},974" fill="#eaede9"/>',
                    f'<polyline points="{points}" stroke="#373b37" fill="none" stroke-width="3.5"/>',
                    text(x,1015,'Start',19),text(x+width,1015,'Finish',19,400,colour,'end')])
    svg+=['<path d="M62 1050H1858" stroke="#d2d4d0" stroke-width="1"/>',
          text(62,1107,'Orange    Course      /      Dotted    Source      /      Sand    Explore',22),
          text(1858,1107,'North up   /   USDA NAIP 2024   /   USGS   /   UGRC SGID (modified)',22,400,'#555955','end'),'</g></svg>']
    with tempfile.TemporaryDirectory() as tmp:
        png=Path(tmp)/'options.png'
        subprocess.run(['rsvg-convert','--unlimited','-w','3840','-o',str(png)],input='\n'.join(svg).encode(),check=True)
        subprocess.run(['cwebp','-q','87','-mt','-sharp_yuv','-quiet',str(png),'-o',str(out)],check=True)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,default=HERE/'maps')
    p.add_argument('--only',nargs='+',choices=PLAY)
    a=p.parse_args()
    a.output.mkdir(exist_ok=True,parents=True)
    for k in a.only or PLAY:
        print(k,flush=True)
        sheet(k,a.output/(PLAY[k]+'-options.webp'))

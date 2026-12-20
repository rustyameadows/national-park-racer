"""Lettering painted on the small Black Rock Canyon signs.

The sign shop modules share the same print sheet. These use the red
channel below the exit sign. Source photographs are listed in
campgrounds.md. No platform fonts or runtime downloads.
"""
from PIL import Image, ImageDraw
from lettershop import LETTERS, contours, lay

# The adjacent wildlife sign and the lower half of the campground
# sign use old slab serifs. The black bar and posts use a lighter sans.
# A stroke here is in fourteenths of a cap.
PEN = {
 'a': 'M.8 6.6 C1 4 8 3.1 8 7.3 L8 12.8 Q8.2 14.7 10 13.5 M7.9 8.1 C-5 8.2 .7 18.3 8 12',
 'n': 'M0 5 L0 14 M0 7.9 C3.2 3.1 8.7 3.8 8.7 7.7 L8.7 14',
 'p': 'M0 5 L0 18 M0 8.2 C1.5 2.7 9 3.5 9 9.4 C9 14.7 1.9 16.1 0 11',
 'y': 'M0 5 L4.45 14 M9 5 L4 15 Q2 19 .3 17.8',
 'o': 'M4.55 4.85 C-1.55 4.85 -1.54 14 4.5 14 C10.55 14 10.54 4.85 4.55 4.85',
 'k': 'M0 0 L0 14 M8.1 5 L0 10.44 M3.8 8 L8.6 14',
 'l': 'M0 0 L0 14',
 'r': 'M0 5 L0 14 M0 9 Q2 3.65 6.3 5.2',
 'e': 'M.25 8.7 L8.5 8.7 C8.3 2.9 0 3.5 0 9.7 C.1 14.5 5.54 15.34 8.4 12.4',
 'c': 'M7.76 6.2 C-2 -.8 -3.11 19.1 7.92 13.1',
 'g': 'M4.4 4.69 C-.5 4.69 -.5 11.06 4.4 11 C9.4 11 9.6 4.87 4.4 4.69 M6.1 5 L9.8 4.36 M2 10.9 C-2.25 15.02 8.7 11.37 8.7 15.56 C8.3 19.2 -1.65 19 .7 14.1',
 'B': 'M0 0 L0 14 M0 0 C6.3 -.6 10 -.1 10 3.49 C10 6.97 6 6.9 0 6.8 C7.8 6.8 10.95 6.8 10.95 10.41 C10.95 14.2 7.9 14 0 14',
 'R': 'M0 14 L0 0 C6 -.32 10.2 -.17 10.2 3.68 C10.2 6.97 6.8 7.26 0 7.26 M5 7.24 L10.81 14',
 'C': 'M11.9 2 C6.24 -3.1 .1 .73 .1 7 C.1 13.96 7 16.16 12 11.9'
}
SERIF = {
 'H': 'M-2 0 L2 0 M8 0 L12 0 M-2 14 L2 14 M8 14 L12 14',
 'm': 'M-1.6 5 L0 5 M-1.83 14 L2 14 M4 14 L8 14 M10 14 L14 14',
 'A': 'M-2 14 L2 14 M8 14 L12 14',
 'B': 'M-2 0 L1 0 M-2 14 L1 14',
 'C': 'M11.9 .1 L11.9 3.84 M11.95 10.4 L11.95 13.92',
 'D': 'M-2 0 L1 0 M-2 14 L1 14',
 'F': 'M-2 14 L2 14 M-2 0 L1 0 M9 0 L9 3 M6.7 5 L6.7 9',
 'K': 'M-2 0 L2 0 M-2 14 L2 14 M7 0 L11 0 M8 14 L12 14',
 'N': 'M-1 14 L2.7 14 M-1.6 0 L1 0 M8 0 L11 0',
 'P': 'M-2 0 L1 0 M-2 14 L2 14',
 'R': 'M-2 0 L1 0 M-2 14 L2 14 M9 14 L12 14',
 'T': 'M0 0 L0 3 M10 0 L10 3 M3 14 L7 14',
 'W': 'M-1 0 L1.56 0 M8.6 0 L11.7 0',
 'c': 'M7.84 4.88 L7.84 7.52',
 'd': 'M5.8 0 L8 0 M8 14 L10.1 14',
 'f': 'M-.9 14 L3 14',
 'h': 'M-2 0 L0 0 M-2 14 L2 14 M6.1 14 L10 14',
 'i': 'M-1.5 5 L.5 5 M-1.38 14 L2.5 14',
 'k': 'M-2 0 L0 0 M-2 14 L2 14 M6.1 5 L10 5 M7 14 L10.3 14',
 'l': 'M-2 0 L0 0 M-2 14 L2 14',
 'm': 'M-1.9 5 L0 5 M-2 14 L2 14 M4 14 L8 14 M10 14 L14 14',
 'n': 'M-2 5 L0 5 M-2 14 L2 14 M7 14 L10.7 14',
 'p': 'M-2 5 L0 5 M-2 18 L2 18',
 'r': 'M-2 5 L0 5 M-2 14 L2 14',
 'u': 'M-1.5 5 L.5 5 M6.3 5 L8 5 M8 14 L10 14',
 'y': 'M-1.52 5 L1.9 5 M7.37 5 L10.42 5'
}


def title(draw, text, x, y, width, height, gap, ratio):
    # Match stroke weights after the rectangular decals are projected
    # back onto the sign face.
    em = dict(i=.9,l=.1,r=6.,t=5.1,f=5.1,m=12.,o=9.,y=9.,p=9.,B=11.,R=11.,C=12.)
    em[' ']=4.6
    lengths = [em.get(ch,8.5 if ch.islower() else 10.5) for ch in text]
    dx = width/(sum(lengths)+(len(lengths)-1)*gap)
    for ch,span in zip(text,lengths):
        if ch!=' ':
            for path,thick in [(PEN.get(ch,LETTERS[ch]),.127),(SERIF.get(ch,''),.078)]:
                for seg in contours(path):
                    pts=[(round((x+v.real*dx)*ratio),round(y+v.imag*height/14)) for v in seg]
                    draw.line(pts,255,max(2,round(thick*height)),joint='curve')
        x+=dx*(span+gap)


# Anisotropic on the page, square letters on the meshes. Leave a
# gutter around each block, including the two window silhouettes.
SUITES = {
    'body':(7,1776,1020,216),
    'horse':(8,2001,177,39),
    'yard':(198,2001,73,39),
    'top':(1056,1680,492,92),
    'wild':(1056,1782,492,258),
    'flora':(1560,1680,480,210),
    'speed':(1560,1902,102,138),
    'register':(1674,1902,184,138),
    'name':(1872,1902,168,43),
    'camp':(1872,1951,168,43),
    'dogs':(1872,2000,168,40)
}


def arrival(page):
    for key,(x,y,w,h) in SUITES.items():
        ratio={'body':.48,'wild':.89}.get(key,1.)
        panel=Image.new('L',(round(w*4*ratio),1056 if key=='body' else h*4))
        p=ImageDraw.Draw(panel)
        if key=='yard':
            # Preserve the visible strokes of an unclear inscription.
            # The blot on the left and line lengths follow gallery #2.
            p.ellipse((16,75,36,99),189)
            for v,spans in [(20,[(63,93),(98,134),(142,184),(189,223)]),
                            (68,[(61,100),(118,147),(153,190),(206,222),(230,263)]),
                            (113,[(62,111),(117,161),(167,206)])]:
                for a,b in spans:
                    for i in range(a,b,7):
                        offset=i*13%5
                        p.rectangle((i,v+offset,i+4,v+19-(i%4)),144+i*19%98)
                    p.rectangle((a,v+9,b,v+14),178)
        if key=='horse':
            title(p,'Horse Camp',32,24,645,82,5.23,ratio)
        if key=='top':
            lay(p,(0,0,4,4),'National Park Service',139,18,202,15,.17,.24)
            lay(p,(0,0,4,4),'U S Department of the Interior',187,43,298,15,.17,.27)
            for x0 in (51,71):
                p.ellipse((x0*4,195,x0*4+11,206),255)
        if key=='body':
            for j,(text,length) in enumerate([('Black Rock',605),('Canyon',418),('Campground',722)]):
                title(p,text,226,84+j*262,4*length,141,4.69,ratio)
        if key=='wild':
            for j,(text,length) in enumerate([('Keep Park',322),('Wildlife Wild',425),
                ('Do Not Feed',403),('The Animals',410)]):
                title(p,text,2*(w-length),144+j*204,4*length,116,5.14,ratio)
        if key=='flora':
            for j,(text,length) in enumerate([('GATHERING  VEGETATION',384),
                ('LIVE OR DEAD FOR FUEL',378),('OR ANY OTHER PURPOSE',356),
                ('IS PROHIBITED',237)]):
                lay(p,(0,0,4,4),text,240,33+j*48,length,25,.16,.38)
        if key=='speed':
            for j,text in enumerate(['SPEED','LIMIT','15']):
                lay(p,(0,0,4,4),text,51,[20,46,94][j],[81,68,63][j],[15,15,48][j],.18,.291)
        if key=='register':
            for j,text in enumerate(['All Campers Register','at Ranger Station']):
                lay(p,(0,0,4,4),text,92,21+17*j,158-24*j,11.3,.15,.25)
        for k,text in [('name','Black Rock Canyon'),('camp','Backcountry Camping Registration'),('dogs','No Pets On Trails')]:
            if key==k:lay(p,(0,0,4,4),text,w*.5,h*.5,w*.916,h*(.29 if key=='camp' else .421),.16,.24)
        page.paste(panel.resize((w,h),Image.Resampling.LANCZOS),(x,y))

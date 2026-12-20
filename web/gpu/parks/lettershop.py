"""Paint stencils for Joshua Tree entrance carpentry.

Centre lines in router diameters, rounded ends. The sign, lettering and
arrowhead here reproduce the actual historic structures in situ. No
download or photo is required to build the game. See sources.md.
"""
import math
import io
import re
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# The irregular changes of direction run around the face of the wood, not
# the silhouette of its shadow on the masonry. Two shallow shoulder cuts.
EDGE = [
    (81,183),(87,173),(96,169),(108,159),(118,158),(136,165),(153,173),(164,174),
    (174,171),(181,166),(185,157),(185,147),(182,137),(175,120),(175,114),
    (180,107),(193,103),(211,92),(220,89),(226,89),(241,80),(248,79),(259,81),
    (266,79),(278,72),(282,69),(288,70),(298,74),(308,75),(315,73),(322,73),
    (327,76),(335,75),(347,71),(351,72),(360,79),(372,83),(379,83),(395,94),
    (404,95),(413,99),(420,112),(426,117),(419,129),(414,143),(413,154),
    (414,161),(418,166),(427,167),(433,165),(449,172),(456,174),(463,171),
    (470,175),(478,176),(487,175),(496,170),(500,171),(505,184),(517,192),
    (521,199),(518,216),(518,229),(515,241),(516,261),(514,275),(516,297),
    (518,302),(516,316),(517,328),(512,349),(510,361),(503,375),(503,396),
    (500,410),(483,438),(481,458),(472,474),(466,501),(454,527),(447,535),
    (437,554),(431,576),(423,589),(418,606),(409,621),(399,642),(384,657),
    (380,665),(369,673),(364,682),(358,694),(353,708),(337,717),(329,729),
    (320,734),(312,745),(302,759),(295,763),(287,758),(279,754),(280,748),
    (270,739),(265,733),(258,737),(247,727),(236,715),(242,710),(235,695),
    (229,691),(222,677),(217,662),(210,657),(203,658),(194,627),(188,616),
    (181,610),(185,603),(176,588),(163,569),(156,551),(151,534),(137,514),
    (130,497),(128,469),(121,446),(120,426),(111,404),(105,385),(101,367),
    (95,356),(93,326),(90,305),(86,297),(89,270),(87,249),(79,221),(77,201)]
BOLTS = [(113,198),(495,217),(300,732)]

# A cutter follows the middle of each stroke. O, R and S are not shared
# ellipses. The large inscription has notably narrower bowls than the small one.
LETTERS = {
 'A': 'M0 14 Q2 5 5 0 Q7.7 5.4 10 14 M1.55 9.6 Q5 9.1 8.6 9.6',
 'B': 'M0 14 L0 0 C11 -2 11 7 1 6.7 C13 6 12 15 0 14',
 'C': 'M9.2 1.3 C3 -3.5 -.4 3 .2 7 C.4 12.5 4 16 9 12.7',
 'D': 'M0 0 C-.25 5 .35 10 0 14 C13.2 16 13.3 -2 0 0',
 'E': 'M9 0 Q4 -.14 .4 .12 Q-.3 6 .2 14 L9.1 14 M.2 7 L7.2 7',
 'F': 'M9 0 L0 0 L0 14 M0 7 L7 7',
 'G': 'M9.5 2 C4 -4.1 -.4 2.6 .1 7.3 C.6 17 10.7 15.6 9.9 7.9 L6 7.9',
 'H': 'M.5 0 Q-.2 7 .5 14 M9.4 0 Q9.9 5.9 9.6 14 M.5 7.7 L9.6 7.6',
 'I': 'M.36 0 Q.66 6.5 .48 14',
 'J': 'M8.6 0 C8.6 9.2 10 16.5 .3 12.85',
 'K': 'M.4 0 Q.12 6 .38 14 M9.4 0 L.35 8 M4 5.6 Q7.3 9.4 10 14',
 'L': 'M.1 0 Q-.15 8 .4 14 L9 14',
 'M': 'M0 14 L.3 0 L5 8 L9.8 0 L10.2 14',
 'N': 'M.7 14 Q-.4 7 .25 .1 C3 3.3 6.1 9.7 10 14 Q10.65 6.4 9.7 0',
 'O': 'M5 .1 C-1.7 .1 -1.3 14.2 5 14 C11.4 14 12 -.08 5 .1',
 'P': 'M.27 14 Q-.26 5 .57 .54 C13 -2.9 12.4 9.5 .3 7.72',
 'Q': 'M5 .1 C-1.7 .1 -1.3 14.2 5 14 C11.4 14 12 -.08 5 .1 M6 10 L10 15',
 'R': 'M.26 14 Q-.2 6 .42 .4 C13.2 -2 12.2 9.8 .25 7.4 M5.2 7.4 L9.94 14',
 'S': 'M8.97 1.41 C4.4 -2.35 -4.37 2.33 3.9 6.26 C15.4 10.37 6.36 17.2 .02 12.16',
 'T': 'M0 .25 Q5 -.2 10 .18 M5 .22 Q4.87 6 5.13 14',
 'U': 'M0 0 C.03 8 -1 14 5 14 C11 14 9.98 8.8 9.5 0',
 'V': 'M0 0 L5 14 L10 0', 'W':'M0 0 L2 14 L5 5 L8 14 L10 0',
 'Y': 'M0 0 L5 6.3 L10 0 M5 6.3 L5 14',
 '0': 'M5 0 C-1.6 0 -1.5 14 5 14 C11.4 14 11.6 0 5 0',
 '1': 'M2 3 L6 0 L6 14', '6': 'M8 0 C2 .7 -.3 6 .4 10 C1.5 17 10.3 14.7 9.7 9.8 C9.2 5.7 4 4 .4 9',
 '2': 'M.3 4 C.3 -.8 9.9 -1.4 9.5 4 Q9 7 1 14 L10 14',
 '3': 'M.7 2 C3 -1 9.4 -.6 9 3.5 Q8.8 7 4.3 6.7 C10.6 6.2 11 12 7 13.7 Q3 15 0 11.9',
 '4': 'M8 14 L8 0 L.1 10 L10 10',
 '7': 'M.2 .2 L9.8 .2 Q4.8 7 3.3 14',
 '8': 'M5 6.7 C-1.3 6.2 -.4 -.1 5 0 C10.5 0 11.3 6.3 5 6.7 C-1.7 6.9 -1.9 14 5 14 C11.9 14 11.5 6.8 5 6.7',
 '9': 'M2 14 C8 13.3 10.3 8 9.6 4 C8.5 -3 -.3 -.7 .3 4.2 C.8 8.3 6 10 9.6 5',
 '5': 'M9.4 .2 L1.5 .2 L.9 6.8 C9 2.6 12.1 10.3 7.2 13.4 Q3 15.4 .3 12',
 'w': 'M0 5 L2 14 L4 9 L6 14 L8 5',
 'b': 'M0 0 L0 14 M0 9 C-.1 3 8.3 3 8.3 9 C8.3 15 0 15.4 0 9',
 'd': 'M8 0 L8 14 M8 9 C8 3 .2 3 .2 9 C.2 15 8 16 8 9',
 'a': 'M8 5 L8 14 M8 9 C8 3 .2 3 .2 9 C.2 15 8 16 8 9',
 'e': 'M.1 9 Q5 9.8 8.2 8 C7 2 .1 3 .1 9 Q.5 16 7.8 13',
 'f': 'M1 14 L1 3 Q1 0 5.5 0 M0 5 L5 5',
 'h': 'M0 0 L0 14 M0 9 C0 4 8 3.5 8 9 L8 14',
 'i': 'M.5 5 L.6 14 M.5 .6 L.5 1.24',
 'm': 'M0 5 L0 14 M0 8 C0 4 6 3.4 6 8 L6 14 M6 9 C6 3.9 12 3.7 12 8 L12 14',
 'n': 'M0 5 L0 14 M0 8 C0 4.4 8 3.2 8 8 L8 14',
 'o': 'M4 5 C-1.4 5 -1.35 14 4 14 C9.49 14 9.52 5 4 5',
 'p': 'M0 5 L0 18 M0 9 C-.1 3 8.3 3 8.3 9 C8.3 15 0 15.4 0 9',
 'r': 'M.1 5 L.1 14 M.1 9 Q2 5 6.5 5',
 't': 'M2 1.1 L2 14 M0 5 L5.1 5',
 'u': 'M.2 5 L.2 10 C.2 15.7 8 15.3 8 10 M8 5 L8 14',
 's': 'M7.4 5.9 C3 3.2 -4 6.8 3.7 9.4 C12.9 11.9 5 16 .1 13.1',
 'l': 'M.5 0 L.5 14',
 'k': 'M0 0 L0 14 M7.6 5 L0 11 M3 9 L8 14',
 'c': 'M7.5 6 C-2 1 -2 17 7.8 13',
 'v': 'M.1 5 L3.9 14 L8 5',
 'y': 'M.1 5 L3.7 13 M8 5 L2 18',
 'g': 'M8 5 L8 14 Q8 20 .5 17 M8 9 C8 3 .2 3 .2 9 C.2 15 8 15 8 9',
}

def contours(commands):
    stream = iter(re.findall(r'[A-Z]|-?[\d.]+',commands))
    def point():
        return float(next(stream))+1j*float(next(stream))
    line = []
    for kind in stream:
        if kind=='M':
            if line:yield line
            line = [point()]
        elif kind=='L':
            line.append(point())
        else:
            a = line[-1]
            if kind=='Q':
                b, c = point(), point()
                for i in range(1,12):
                    t = i/11
                    line.append(a*(1-t)**2+2*b*t*(1-t)+c*t*t)
            elif kind=='C':
                b, c, d = point(), point(), point()
                for i in range(1,21):
                    t = i/20
                    line.append(a*(1-t)**3+3*b*t*(1-t)**2+3*c*t*t*(1-t)+d*t**3)
            else:raise ValueError(kind)
    if line:yield line


def lay(pen, mapping, label, x, mid, width, height, weight, space=.32):
    """Lay out by actual strokes and preserve the little changes in baseline."""
    widths = {'J':8.95,'I':1.,'i':1.,'l':1.,'m':12.,'f':5.,'r':6.,'t':5.,' ':7.}
    spans = [widths.get(c,8. if c.islower() else 10.) for c in label]
    advance = space*14
    aspect = width/(sum(spans)+advance*(len(label)-1))
    left = x-width*.5
    px = max(2,round(mapping[2]*height*weight))
    for i,(c,span) in enumerate(zip(label,spans)):
        if c!=' ':
            for line in contours(LETTERS[c]):
                v = []
                for pt in line:
                    u = left+aspect*(pt.real+.155*math.sin(i*18+pt.imag*.247))
                    y = mid+height*((pt.imag-7.)/14+.011*math.cos(i*31.512+pt.real*.065))
                    v.append((round(mapping[0]+mapping[2]*u), round(mapping[1]+mapping[3]*y)))
                pen.line(v,255,px,joint='curve')
                r = (px-1)*.5
                for a,b in (v[0],v[-1]):
                    pen.ellipse((a-r,b-r,a+r,b+r),255)
        left+=(span+advance)*aspect


def planks(pen, ss):
    # Measured box for each run of type, in a 750 by 296 rectangle.
    face = np.array([32,25,1984/750,915/296])*ss
    lay(pen,face,'ENTERING',383,35,166,23,.136,.45)
    lay(pen,face,'JOSHUA',292,100,231,47,.161,.36)
    lay(pen,face,'TREE',522,100,132,46.6,.165,.392)
    lay(pen,face,'NATIONAL',278,178,294,47,.167,.334)
    lay(pen,face,'PARK',557,178,140,47,.17,.375)
    lay(pen,face,'UNITED  STATES  DEPARTMENT  OF  THE  INTERIOR',378,236,639,13.5,.136,.406)
    lay(pen,face,'NATIONAL   PARK   SERVICE',380,266,338,13.28,.132,.482)
    reverse = np.array([32,1026,1984/750,645/296])*ss
    lay(pen,reverse,'LEAVING',375,52,201,29,.161,.49)
    lay(pen,reverse,'JOSHUA TREE',375,144,449,53,.148,.392)
    lay(pen,reverse,'NATIONAL PARK',375,238,543,54,.153,.357)
    for i,word in enumerate(['16 FT   0 IN','Left Lane','Right Lane','OPEN']):
        # Small boards on the two shade roofs and approach island.
        tr = np.array([0,0,1,1])*ss
        if i:
            lay(pen,tr,word,264+508*i,1818,392,62,.147,.313)
        else:
            for label,x,y,w,h in [('16',129,1818,88,55),('FT',218,1825,61,39),
                                  ('0',325,1818,42,55),('IN',396,1825,53,39)]:
                lay(pen,tr,label,x,y,w,h,.161,.346)

    # At the foot of the red plate. The field guides and place labels
    # use the same height and stroke alphabet as the route monuments.
    from waysides import CAPTIONS
    for i,word in enumerate(CAPTIONS):
        left=12+(i%4)*507
        top=1892+(i//4)*50
        lay(pen,tr,word,left+249,top+23,444,26,.153,.39)


# Inset painted portions of the wood. Follow the contours of the old
# cast, including the small punctuation-like cutouts and the flat bison.
RELIEF = [
 [(193,177),(202,177),(208,178),(210,173),(210,162),(213,156),(218,164),(220,164),(229,148),
  (234,157),(232,168),(235,172),(242,175),(246,186),(252,193),(246,198),(249,202),(251,204),
  (236,208),(232,212),(249,217),(259,218),(271,200),(277,209),(273,218),(276,228),(283,234),
  (281,243),(278,248),(278,263),(272,264),(267,270),(267,292),(273,295),(296,301),(303,322),
  (294,325),(288,331),(274,337),(258,350),(274,355),(272,363),(279,370),(289,373),(291,393),
  (298,404),(300,421),(295,434),(281,428),(269,423),(250,423),(244,427),(246,436),(259,439),
  (264,442),(283,443),(286,451),(278,460),(270,452),(259,453),(259,466),(244,457),(247,503),
  (286,517),(314,524),(323,518),(327,502),(325,490),(329,486),(334,497),(341,500),(349,469),
  (353,466),(357,500),(362,502),(365,491),(369,493),(370,501),(374,503),(378,500),(382,507),
  (387,511),(393,497),(397,512),(405,515),(412,494),(417,510),(420,516),(431,521),(427,530),
  (416,528),(383,528),(365,530),(360,534),(424,545),(421,549),(344,541),(318,542),(309,545),
  (321,548),(282,549),(281,544),(241,545),(242,539),(214,535),(193,530),(213,531),(220,527),
  (210,522),(189,519),(163,522),(159,512),(179,498),(190,468),(194,490),(198,489),(205,457),
  (212,465),(217,500),(222,507),(226,503),(224,460),(220,449),(199,440),(217,439),(222,436),
  (218,428),(204,426),(206,418),(223,418),(222,411),(215,403),(192,408),(185,405),(190,385),
  (210,382),(219,376),(225,377),(224,359),(221,358),(211,367),(198,365),(190,370),(175,370),
  (181,354),(177,344),(182,345),(188,343),(189,339),(180,336),(185,322),(193,329),(199,325),
  (201,317),(179,301),(182,279),(193,245),(199,257),(218,271),(215,255),(208,242),(221,244),
  (216,222),(211,213),(205,209),(214,210),(212,199),(208,193),(201,194)],
 [(229,269),(226,259),(231,253),(228,248),(234,244),(233,238),(240,230),(244,237),(243,249),
  (250,258),(245,263),(241,260),(229,262)],
 [(202,282),(222,283),(219,292),(212,294),(204,299),(200,294)],
 [(232,289),(240,282),(239,295),(235,299)],
 [(271,317),(272,310),(279,309),(284,312),(281,317)],
 [(212,341),(218,333),(224,332),(227,337),(217,342)],
 [(233,332),(236,327),(240,330),(241,347),(237,347)],
 [(223,347),(229,344),(229,353),(224,354)],
 [(234,355),(239,354),(240,396),(239,406),(235,410),(232,391),(235,379)]
]
SUMMITS = [
 [(307,409),(328,391),(345,399),(360,389),(362,386),(381,367),(398,384),(411,395),
  (428,411),(440,416),(444,425),(463,430),(475,443),(468,442),(459,436),(437,430),
  (417,419),(413,424),(410,410),(398,396),(398,412),(394,438),(387,428),(375,416),(383,395),
  (378,389),(368,394),(356,399),(350,411),(340,409),(336,426),(321,410),(318,408)],
 [(137,460),(144,455),(163,445),(176,444),(196,434),(190,443),(179,445),(175,448),(164,448)],
 [(366,534),(379,529),(423,529),(428,531),(425,538),(411,539),(423,545),(387,538)]
]
BISON = """M302 671 C291 661 280 656 271 661 Q261 658 255 663
 Q251 668 254 678 L255 689 L259 691 L261 698 L269 696 L282 705
 Q286 712 281 717 L264 717 Q280 721 298 721 L276 726 L328 728
 L318 723 L332 721 L324 716 L325 704 L323 697 Q325 693 326 687
 L332 695 Q333 680 325 676 L302 671
 M271 696 L275 690 M259 679 L260 676 M270 661 L276 670
 M290 719 Q297 711 296 697 M296 702 Q311 704 313 697
 M311 693 Q315 700 317 701 Q320 711 314 719 Q307 717 290 719"""
FACTOR = 2.65
MAP = (26, -65, FACTOR, FACTOR)


def markings(light, dark, ss):
    transform = np.array(MAP)*ss
    def mapxy(x,y):
        return round(transform[0]+transform[2]*x),round(transform[1]+transform[3]*y)
    for j, poly in enumerate(RELIEF):
        dark.polygon([mapxy(*q) for q in poly],0 if j else 255)
    for j,poly in enumerate(SUMMITS):
        light.polygon([mapxy(*q) for q in poly],254 if j<2 else 208)
    for line in contours(BISON):
        dark.line([mapxy(p.real,652+.927*(p.imag-657)) for p in line],255,round(ss*FACTOR*2.46),joint='curve')
    lay(light,transform,'NATIONAL',399,237.5,177,26,.158,.273)
    lay(light,transform,'PARK',401,281,93,26,.166,.285)
    lay(light,transform,'SERVICE',403,326,145,25,.169,.307)
    lay(light,transform,'Department',303,571,155,18.7,.142,.317)
    lay(light,transform,'of the Interior',303,603,188,18.7,.135,.279)


def aggregate(stencils):
    """A small tiling cast of the local sand-and-cement block. The two
    slope channels are prefiltered by the same mip chain as the paint."""
    from scipy.ndimage import gaussian_filter
    rng = np.random.default_rng(123110)
    def smooth(x,r):
        return gaussian_filter(x,r,mode="wrap")
    def grit():
        return rng.standard_normal((512,512),dtype='f')
    sand = grit()
    lime = smooth(grit(),.84)*2
    h = .265*sand+.481*lime+.494*smooth(grit(),2.8)
    color = .495+.101*sand+.068*lime
    # Pits range from pinpricks to a pea-sized void. Deliberately sparse.
    for r,k,w in ((.64,1.78,.28),(1.51,2.06,.43),(2.31,2.39,.54),(4.69,2.73,.35)):
        n = smooth(grit(),r)
        pits = np.clip((n/n.std()-k)*1.63,0.,1.)
        h -= (1.91+r*.37)*pits
        color -= w*pits
    h = smooth(h,.51)
    slopes = [(.5+.435*(np.roll(h,1,axis)-np.roll(h,-1,axis))) for axis in [1,0]]
    def store(channel, top, data):
        tile = np.pad(data,32,mode='wrap')
        stencils[channel].paste(Image.fromarray(np.clip(tile*255.,0,255).astype('u1')),(1456,top))
    store(1,872,slopes[0])
    store(2,872,slopes[1])
    store(1,1464,color)


def window_cast(stencils):
    """Reflect the real Joshua silhouettes on Black Rock's front glass.

    Two planes in the gap below the entrance plank on channel R.
    No runtime cubemap, readback, or extra material bindings. Positions
    are projected in the Nature Center's long-axis frame, using the same
    local trees, sizes and tilts as painted.js.
    """
    import yucca
    for slot,group in enumerate([
        [(1,14.84,-.26,1.205,.911,-36),(2,18.06,-.21,1.313,.815,92),
         (1,-5.42,-.45,1.229,.894,13),(2,-6.06,-.27,1.269,.84,62),
         (0,-19.91,-.43,1.33,.826,141),(2,-20.54,-.28,1.12,.93,38)],
        [(2,12.4,-1.03,1.4,.818,21),(1,5.9,-1.41,.991,1.,53)]
    ]):
        panel=Image.new('L',(1536,228))
        marks=ImageDraw.Draw(panel)
        for index,u,y,h,fat,deg in group:
            vertices,tris=yucca.tree(index,1)[:2]
            a=math.radians(deg+175.)
            x=(vertices[:,0]*math.cos(a)-vertices[:,2]*math.sin(a))*h*fat+u
            z=vertices[:,1]*h+y
            pts=np.stack((768+x*30,181-z*24.),-1).round().astype(int)
            for tri in pts[tris]:
                marks.polygon(tri.ravel().tolist(),fill=255)
        stencils[0].paste(panel.resize((512,76),Image.Resampling.LANCZOS),(8+slot*520,1686))


def rates(stencils):
    # Typeset only stable headings. Price columns are left off the
    # miniature so it can never be mistaken for current park fees.
    paper = Image.new('L',(1116,946))
    p = ImageDraw.Draw(paper)
    tr = np.array((0.,0.,2.,2.))
    lay(p,tr,'Joshua Tree National Park',163,21,286,16,.153,.247)
    for y,title,width in ((59,'INTERAGENCY PASSES',157),(234,'PARK PASSES',106),(362,'PASSES AND PAYMENTS',173)):
        lay(p,tr,title,14+width*.5,y,width,10.3,.169,.283)
    for j,text in enumerate(['Annual Pass','Senior Annual Pass','Senior Pass','Access','Military','Park Vehicle','Motorcycle','Per Person','Park Annual']):
        col,row=[(0,91),(0,123),(0,154),(1,91),(1,135),(0,267),(0,303),(1,267),(1,303)][j]
        width=6.423*len(text)
        left=18+274*col
        lay(p,tr,text,left+.5*width,row,width,9.2,.174,.27)
        for t in range(2):
            length=(4*j+t)%5+5
            for k in range(length):
                x=2*(left+k*15)
                h=2*(row+11+t*5)
                p.rectangle((x,h,x+7+(83*j+11*k+t)%18,h+4),115)
    stencils[2].paste(paper.resize((558,473),Image.Resampling.LANCZOS),(1466,1500))


def mask():
    """R holds plank lettering. GB hold light and dark relief on the carved wood."""
    ss = 2
    side = 2048
    stencils = [Image.new('L',(side*ss,side*ss)) for _ in range(3)]
    ink,light,dark = [ImageDraw.Draw(s) for s in stencils]
    planks(ink,ss)
    markings(light,dark,ss)
    stencils = [s.resize((side,side), Image.Resampling.LANCZOS) for s in stencils]
    # Free corners of the green and blue channels. Project the actual cut
    # outline on the blockwork to shade the seam at the foot of the relief.
    matte = Image.new('L',(568,840))
    ImageDraw.Draw(matte).polygon([(x-14,y+8) for x,y in EDGE],255)
    for i,sigma in [(1,12),(2,41)]:
        stencils[i].paste(matte.filter(ImageFilter.GaussianBlur(sigma)),(1455,0))
    aggregate(stencils)
    rates(stencils)
    window_cast(stencils)
    from blackrock_type import arrival
    arrival(stencils[0])
    data = Image.merge('RGB',stencils)
    out = io.BytesIO()
    data.save(out,format='PNG',compress_level=8)
    r, g, b = np.moveaxis(np.array(data),2,0)
    return np.frombuffer(out.getvalue(),'u1'), r, np.maximum(g,b)

"""Amboy frontage on the National Trails Highway.
The strongest source for the profiles is the 3DEP height envelope. See
XA23–XA27 for fits and V12, V19, V38, V43, V52–54 for surface studies.
"""
from desert_shop import *
from road_shop import GLYPHS
from lettershop import contours
import random

BLUE='448e9f'
MILK='f3e9d5'
PEARL='e3ddcf'
CHINA='d8dddd'
GLAZING='2f4348'
RUST='733526'
DUSK='302928'
GRAY='837f7b'
GOLD='ffda60'
COAL='17171a'
RED='bb3028'
SKY='5bbacf'
TOMATO='dc4434'
FROST='7099a1'

def layout(s):
    white='#fffced'
    s.new('upper',1050,554,'#141518','#f0bf49')
    s.font("ROY'S",525,275,889,383,.089,5.7)
    s.done()
    s.new('lower',702,550,'#479db3',white)
    s.font("MOTEL",351,154,562,171,.128,6.1)
    s.font("CAFE",351,387,485,164,.14,7.6)
    s.done()
    s.new('vacant',713,167,'#d03328',white)
    s.font("NO VACANCY",356,79,616,108,.141,5.5)
    s.done()
    s.new('cafe',976,309,'#f5f0dd','#a31e1b')
    s.font('CAFE',492,152,685,165,.244,6.31)
    s.done()
    s.new('pump',156,305,'#c8c3b2','#34302f')
    s.polygon([(9,18),(148,18),(148,72),(9,72)],'#36332e')
    for x in [36,69,104]:
        s.line([(x,39),(x+16,39)],16,'#e3d8b3')
    s.font('GALLONS',82,103,112,21,.14,4.)
    for x in [42,116]:s.disc(x,185,19,'#b13928')
    s.line([(12,249),(139,249)],34,'#ac2925')
    s.done()
    s.new('fill',191,591,'#e0d3bc','#8e221a')
    s.font("ROY'S",95,49,154,47,.168)
    for k,c in enumerate(['#aa231c','#9a2219','#a10e0f','#24604b']):
        y=87+k*111
        s.polygon([(7,y),(184,y),(184,y+105),(7,y+105)],c)
    s.font('GAS',87,146,121,45,.173,5.,white)
    s.font('DIESEL',96,471,142,37,.133,5.,white)
    s.done()
    s.new('attraction',573,233,'#563127','#ffd9a8','#d6c4a0',6,5,3)
    s.font('ROADSIDE',360,69,338,53,.127)
    s.font('ATTRACTION',359,157,352,49,.124)
    s.polygon([(13,44),(41,25),(88,34),(135,25),(164,45),(151,104),(162,159),
               (142,185),(88,202),(29,185),(14,159),(27,104)],white)
    s.font('ROUTE',89,64,104,25,.136,5.,'#252525')
    s.font('66',90,138,91,71,.147,6.,'#202226')
    s.done()
    s.new('historic',580,108,'#48251c',white)
    s.font('Route 66  AMBOY CALIFORNIA',290,37,399,23,.126)
    for y in (66,74,82):s.line([(47,y),(522,y)],2,'#bba688')
    s.done()

def glass_letters(m,text,o,w,h,c,mat,stroke=.058):
    # Raised channels and the separate, narrower gas-discharge tube.
    # A tube that is warm ochre by day emits lime-green after dark.
    advances=[.26 if l=="'" else 1 for l in text]
    gap=.406
    step=w/(sum(advances)+gap*(len(text)-1))
    x=-w*.5
    for ch,A in zip(text,advances):
        for stroke0 in contours(GLYPHS[ch]):
            raw=[o+v(x+step*i.real/10,h*(.5-i.imag/14),0)for i in stroke0]
            pts=[raw[0]]
            for t in raw[1:]:
                if np.linalg.norm(pts[-1]-t)>.027:pts.append(t)
            if len(pts)<2:continue
            if m.close:m.tube(V(pts)-Z*stroke*.51,stroke,tint(DUSK),STEEL,7,True)
            m.tube(pts,stroke*.61,tint(c),mat,8 if m.close else 5,True)
        x+=step*(A+gap)

def pylon(shop):
    dims=shop.controls['villageSigns']['neon']
    center=shop.measures['XA25']['terrainCentre_ENH_m'][1]
    orig=dims['grade_H_m']
    star=[v(n-center,h-orig,0)for n,h in dims['starTips_NH_m']]
    def frame(key):
        a,b,c,d=dims['panels_Nmin_Nmax_Hbottom_Htop_m'][key]
        return v((a+b)*.5-center,(c+d)*.5-orig,0),b-a,d-c
    offsets=[n-center for n in dims['twinStandards_N_m']]
    def build(m):
        o,w,h=frame('masonryPlinth')
        m.block(o-Y*.147,w,h+.27,1.766,'935649')
        m.block(Y*(h-.035)+X*o[0],w+.039,.076,1.847,'ad8d76')
        if m.detail:
            for side in [-1,1]:
                for i in range(4):
                    for j in range(9):
                        q=v(o[0]+(j-4)*(w/9),.088+i*.166,.893*side)
                        c=['795448','be7f6f','a39080','9b4938'][(j*31+7*i)%4]
                        m.block(q,w/9-.012,.151,.061,c)
        for x in offsets:
            m.block(v(x,4.985,0),.361,9.13,.239,PEARL,STEEL)
            if m.detail:
                m.block(v(x,1.102,0),.436,.711,.463,'d2c4b7',STEEL)
                m.block(v(x,.782,0),.476,.148,.527,PEWTER,STEEL)
        o,w,h=frame('lowWhiteCrosspiece')
        m.block(o,w,h,.319,MILK,STEEL)
        for z in [-.121,.121]:
            m.tri(*(p+Z*z for p in star),TOMATO,STEEL,z<0)
        for j,p in enumerate(star):
            t=star[j-1]
            m.face(p+Z*.121,p-Z*.121,t-Z*.121,t+Z*.121,RED,STEEL)
            if m.detail:
                for side in [-1.,1.]:
                    m.pipe(p+Z*.154*side,t+Z*.154*side,.039,'fc5039',.902,8)
        for key,name,c,depth in [('redNarrow','vacant',RED,.317),('cyanLower','lower',SKY,.492),('blackUpper','upper',COAL,.548)]:
            o,w,h=frame(key)
            m.block(o,w,h,depth,c,STEEL)
            for sign in [-1,1]:
                at=o+Z*(depth*.5+.018)*sign
                m.art(name,at,X*sign*w*.5,Y*h*.5)
                if m.detail:
                    m.span(at+X*w*.5-Y*h*.5,at-X*w*.5-Y*h*.5,.058,.075,c)
                    m.span(at+X*w*.5+Y*h*.5,at-X*w*.5+Y*h*.5,.058,.077,c)
                    if key!='redNarrow':
                        part=Bench(m.lod,m.sheet)
                        if key=='blackUpper':
                            glass_letters(part,"ROY'S",Z*.083,w*.836,h*.715,'ffe266',.912,.094)
                        else:
                            glass_letters(part,'MOTEL',Z*.068+Y*.59,w*.81,h*.332,'fff9d7',.933,.066)
                            glass_letters(part,'CAFE',Z*.068-Y*.59,w*.697,h*.317,'fffefa',.945,.061)
                        m.insert(part,at,pi if sign<0 else 0.)
                    elif m.close:
                        for x in np.arange(-w*.44,w*.46,.28):m.knob(at+X*x-Y*h*.429,.014,PEWTER)
        if m.detail:
            # Two curved lamp arms flanking the motel board.
            for x in [-1.593,1.925]:
                m.pipe(v(x,5.817,0),v(x,5.429,0),.038,PEWTER)
                m.pipe(v(x,5.533,0),v(x,5.395,0),.107,MILK)
                m.knob(v(x,5.39,0),.076,'ffdf94',.935)
    shop.model('desertStar',[87,283,1933],build)
    shop.place('desertStar',shop.location('XA25'),-pi/2-.037,
               [[x,0,.747,.82,0]for x in [-1.47,-.67,0,.75,1.47]],[[0,0,2.7,.772]])

def gable(m,o,width,depth,bottom,peak,body,roof,facade=True):
    # Vent board, exposed bargeboard and a small kick-out eave.
    w=width*.5;d=depth*.5
    m.block(o+Y*((bottom-.655)/2),width,bottom+.655,depth,body)
    for side in [-1,1]:
        end=o+Z*side*d
        m.tri(end-X*w+Y*bottom,end+X*w+Y*bottom,end+Y*peak,body,ENAMEL,side<0)
        down=v(w*side,bottom-peak,0)
        top=o+Y*peak
        m.box(top+down*.518,down*.529,Y*.069,Z*(d+.22),roof,ENAMEL)
        if m.detail:
            m.span(o+v(w*side*1.046,bottom-.101,-d-.21),o+v(w*side*1.046,bottom-.101,d+.21),.169,.077,CHINA)
            for s in [-1,1]:
                m.span(top+Z*s*(d+.225)-Y*.02,top+Z*s*(d+.225)+down*1.051-Y*.02,.141,.081,CHINA)
            if m.close:
                for z in np.arange(-d,d,.421):m.rib(top+Z*z+Y*.068,top+down*1.044+Z*z+Y*.068,Y,'dedad0',.016,.032)

def cabin(m):
    sub=Bench(m.lod,m.sheet)
    gable(sub,O,6.971,8.124,2.08,3.162,PEARL,'e0dfdb')
    m.insert(sub,O,pi/2)
    # main eave runs parallel to highway, with a forward gable over the door
    gable(m,Z*3.457,2.58,1.934,2.017,2.623,MILK,'e6e3dc')
    m.block(v(0,.881,4.425),1.113,1.975,.082,'777467')
    m.block(v(0,.894,4.471),.947,1.829,.076,'2a2c31')
    if m.detail:
        m.block(v(0,.913,4.52),.871,1.751,.02,'8198a2')
        m.knob(v(.357,.982,4.576),.052,PEWTER)
        for a in [-1,1]:
            h=v(2.509*a,1.148,3.493)
            m.block(h,1.286,1.238,.081,'32353b')
            m.block(h+Z*.037,1.145,1.157,.032,GLAZING,WINDOW)
            m.block(h-Y*.646+Z*.056,1.422,.067,.136,'928c81')
            if m.close:
                for x in [-.32,0,.32]:m.block(h+X*x+Z*.059,.033,1.142,.041,'bbbdb2')
                for y in [-.271,.113]:m.block(h+Y*y+Z*.058,1.191,.039,.042,'b7b6ae')
        for i in range(3):m.block(v(0,2.13+.078*i,4.456),.551-.059*i,.042,.06,'66838f')
        m.block(v(0,-.104,4.661),1.929,.279,.716,'b2a895')

def lobby(m,roof):
    # Two triangles folded along the diagonal ridge. The tall corner
    # is the point in front of the glass. Preserve the thin overhang.
    a,b,c,d=roof
    for p,q,r in [(a,b,c),(a,c,d)]:
        m.tri(p,q,r,CHINA,ENAMEL,True)
        m.tri(p-Y*.191,q-Y*.191,r-Y*.191,MILK)
    for i,p in enumerate(roof):
        q=roof[i-1]
        m.span(p-Y*.12,q-Y*.12,.233,.119,PEARL,ENAMEL)
        m.span(p,q,.093,.136,'246473',STEEL)
    # Each glass wall meets the plane it is under. At the near-front
    # diagonal, choose the lower of the two plane heights.
    def roofline(u):
        return min(p[1]-np.dot(n[[0,2]],(u-p)[[0,2]])/n[1]
                 for p,q,r in [(a,b,c),(a,c,d)]for n in [cross(q-p,r-p)])
    m.block(v(-.23,-.257,-.15),14.71,.854,16.99,CHINA)
    rear=[v(-6.84,0,-6.833),v(5.23,0,-6.79)]
    leaf=[v(-6.61,0,5.622),v(5.58,0,6.087)]
    for side in [-1,1]:
        p=leaf[0 if side<0 else 1]
        q=rear[0 if side<0 else 1]
        if side>0:m.span(q,p,1.17,.135,CHINA,ENAMEL)
        else:m.block(v(-6.733,.939,-.25),.383,2.866,12.85,PEARL)
    for i,(p,q)in enumerate([(leaf[0],leaf[1]),(leaf[1],rear[1]),(rear[1],rear[0])]):
        n=9 if not m.detail else [11,12,1][i]
        t=norm(q-p)
        for j in range(n):
            l=p+(q-p)*(j/n);r=p+(q-p)*((j+1)/n)
            x=roofline(l)-.096;y=roofline(r)-.096
            opaque=i==2 or i==1 and j>=8 or i==0 and j==0
            tone='dbdcd0' if opaque else GLAZING
            m.face(l,r,r+Y*y,l+Y*x,tone,ENAMEL if opaque else .617)
            if m.detail:
                m.span(l,l+Y*x,.061,.069,PEWTER,STEEL,t)
                if not opaque:
                    m.span(l+Y*2.1,r+Y*2.1,.064,.063,PEWTER)
                    m.span(l+Y*.223,r+Y*.223,.135,.11,'bbbab0')
                    if i==0 and j==6:
                        m.span(l+Z*.062+Y*1.29,r+Z*.062+Y*1.29,.045,.058,MILK)
                        m.pipe(l+X*.158+Z*.095+Y*.89,l+X*.158+Z*.095+Y*1.25,.02,PEWTER)
    for p in [v(-5.41,0,7.936),v(.044,0,8.148),v(5.369,0,8.687),v(7.157,0,2.471)]:
        m.pipe(p-Y*.231,p+Y*(roofline(p)-.101),.098,FROST,STEEL,14)
    if m.detail:
        for x in [-4.,-1.,2.,5.]:
            p=v(x,0,7.044)
            u=p+Y*(roofline(p)-.208)
            m.pipe(u,u-Y*.051,.127,'ffe298',.937,12)
        m.block(v(5.06,.276,8.044),2.691,.687,1.07,'c3bfb5')
        m.block(v(5.06,.66,8.044),2.499,.084,.931,'7c5f44')
        if m.close:
            for t in np.arange(0.,10.,.41):
                a=v(5.06+np.sin(t)*1.049,.687,8.044+cos(t)*.32)
                m.knob(a,v(.148,.135,.13),'937234',ENAMEL)


def pump(m,x,z):
    o=v(x,0,z)
    m.block(o+Y*.703,.628,1.428,.511,'be3c2e',STEEL)
    m.block(o+Y*.96,.759,.859,.611,'d3cabc',STEEL)
    m.block(o+Y*1.413,.769,.101,.627,RED)
    if m.detail:
        for k in [-1,1]:
            m.art('pump',o+v(.397*k,1.007,0),Z*(-.211*k),Y*.353)
            if m.close:
                def path(u,w):return o+v(.004,w,u*k)
                m.tube([path(.326,1.286),path(.383,1.267),path(.491,1.088),path(.624,.615),
                        path(.634,.293),path(.574,.223),path(.463,.249),path(.433,.365),
                        path(.427,.851)],.028,tint('202025'),STEEL,8)
                m.span(path(.422,.793),path(.39,1.019),.087,.064,DUSK)
                m.pipe(path(.39,1.019),path(.264,1.138),.019,PEWTER)

def cafe(shop):
    span=shop.shape('XA23')
    d=span[1]-span[0];yaw=atan2(d[2],d[0])
    def service(m):
        m.block(Y*3.804,12.196,.393,12.313,RED,STEEL)
        m.block(Y*3.569,12.04,.106,12.162,PEARL)
        for side in [-1,1]:
            for x in (-2.43,2.43):
                p=v(x,0,4.874*side)
                m.span(p-Y*.143,p+Y*3.558,.16,.177,CHINA)
                if m.detail:
                    m.block(p+Y*.318,.226,.836,.261,RED)
                    m.block(p+Y*3.389,.288,.211,.273,MILK)
            m.block(v(0,-.137,4.866*side),7.413,.548,.912,RED)
            m.block(v(0,.119,4.866*side),7.279,.043,.839,'ad988c')
            for x in (-2.9,2.9):pump(m,x,4.866*side)
        if m.detail:
            for x in np.arange(-5.74,5.91,.99):
                m.block(v(x,3.484,0),.046,.05,12.116,'aca995',STEEL)
            for x in [-3.491,0,3.491]:
                for z in [-3.71,3.71]:m.block(v(x,3.487,z),.399,.094,1.09,'fff1d5',.936)
            m.block(v(0,-.174,0),12.39,.441,12.42,'ac9e89')
    shop.model('serviceCanopy',[55,204,938],service)
    shop.place('serviceCanopy',shop.location('XA23'),yaw,
        [[j*.587,k*4.865,.376,1.46 if abs(j)==5 else .321,0]for j in range(-6,7)for k in [-1,1]],
        [[j*2.4,k*3.451,3.812,.447]for j in [-1,0,1]for k in [-1,0,1]])
    def serviceSign(m):
        m.block(Y*6.411,6.319,2.174,.328,'a3a29d',STEEL)
        for s in [-1,1]:
            m.span(v(s*1.948,3.797,0),v(s*1.948,5.403,0),.156,.157,PEWTER)
            m.art('cafe',v(0,6.41,.178*s),X*3.124*s,Y*1.015)
            if m.detail:
                for h in [5.382,7.414]:
                    m.span(v(-3.139,h,.172*s),v(3.139,h,.172*s),.052,.042,'baa48f',STEEL)
    shop.model('cafeLetters',[168,1453],serviceSign)
    shop.place('cafeLetters',shop.location('XA23.sign'),-pi/2-.026)
    def store(m):
        gable(m,O,11.798,17.92,3.032,4.879,PEARL,CHINA)
        m.block(Y*.04+Z*9.13,12.222,.592,.829,RED)
        for j in range(5):
            p=v((j-2)*2.013,1.452,8.98)
            if j==1:
                m.block(p-Y*.266,1.314,2.452,.109,RUST)
                m.block(p+Z*.066,.928,1.547,.042,GLAZING,WINDOW)
            else:
                m.block(p,1.639,1.341,.076,'604d43')
                m.block(p+Z*.063,1.431,1.202,.083,GLAZING,WINDOW)
                if m.detail:
                    m.block(p+Z*.131-Y*.605,1.752,.069,.279,'b45d43')
                    m.block(p+Z*.123,.064,1.229,.072,PEWTER)
        # Small, widely spaced openings on the pale east return are
        # visible beyond the main pylon in V57.
        m.block(v(5.906,1.441,.63),.164,1.067,1.08,RUST)
        m.block(v(6.003,1.431,.621),.068,.976,.943,'293436',WINDOW)
        m.block(v(6.067,1.431,.621),.044,.967,.049,'999085')
        m.block(v(5.95,1.183,-5.),.133,2.324,1.144,'bfb9a7')
        m.block(v(6.059,.969,-5.379),.041,.209,.052,'3e312f')
        if m.detail:
            for i in [-1,1]:
                t=v(4*i,.274,9.787)
                m.block(t,2.71,.097,.492,RUST)
                for d in [-1,1]:m.span(t+X*d*.91-Y*.436,t+X*d*.91,.081,.084,RED)
    shop.model('cafe',[53,148,1041],store)
    shop.place('cafe',shop.location('XA23.cafe'),-.035,pads(11.8,18.36,3.1,1.6),[[0,z*5.66,7.341,.613]for z in [-1,0,1]])
    def fill(m):
        m.pipe(-Y*.277,Y*5.173,.124,'a59384')
        m.pipe(-Y*.281,Y*.786,.328,RED)
        m.pipe(Y*.777,Y*.923,.329,CHINA)
        m.block(Y*2.166,.691,2.498,.556,'c4b99e')
        for i in [-1,1]:
            m.art('fill',v(0,2.184,.301*i),X*.338*i,Y*1.217)
            m.pipe(v(i*.259,3.3,0),v(i*.259,4.921,0),.044,'cfc5a6')
        m.block(Y*4.847,.818,.41,.661,'42382e')
        m.pipe(Y*5.024,Y*5.148,.252,'eee5d2')
    shop.model('fuelPrices',[60,403],fill)
    # V19, silhouette placement only. No claim about current prices.
    shop.place('fuelPrices',[4227.51,-1794.08],-pi*.5,[[0,0,.353,2.6,0]],[[0,0,.756,.73]])
    # The little prices sign is at the road edge. The white canopy-top
    # lettering has its own independent span above the pump columns.

def beds(shop):
    def plant(m):
        m.block(O,17.32,.141,2.264,'837058')
        for i in [-1,1]:
            m.block(v(0,.019,i*1.175),17.61,.289,.141,'ddd3b7')
            m.block(v(8.774*i,.019,0),.146,.282,2.44,'ddd3b7')
        if not m.detail:return
        gen=random.Random(126628)
        for x in [-6.7,-2.,1.68,7.074]:
            for j in range(21 if m.close else 10):
                root=v(x,.094,.469*cos(x*13.))
                t=face(j*2.413)
                a=root+t*gen.uniform(.118,.421)+Y*gen.uniform(.29,.648)
                side=cross(t,Y)*.067
                m.tri(root-side,a,root+side,['777039','896b39','5e772e','767347'][j%4],CANVAS)
        for j in range(32 if m.close else 8):
            m.knob(v(gen.uniform(-8.4,8.4),.079,gen.uniform(-1.,1.)),v(.154,.127,.156),'655047',BASALT)
    shop.model('median',[48,121,412],plant)
    for p in shop.controls['villageSigns']['plantingBeds_EN_m']:
        a=np.mean(shop.s.to_local(p),axis=0)
        shop.place('median',list(a),-.035,[],[[4.*k,0,2.17,.28]for k in range(-2,3)])
    def history(m):
        for i in [-1,1]:
            m.span(v(i*.556,-.279,0),v(i*.556,2.049,0),.052,.058,'666159')
        m.panel('attraction',v(0,1.679,.059),X*.871,Y*.353,.042)
        m.panel('historic',v(0,1.141,.059),X*.875,Y*.167,.037)
    shop.model('wayside',[102,476],history)
    p=shop.s.to_local(shop.controls['villageSigns']['wayside']['candidate_EN_m'])
    shop.place('wayside',list(p),-.036,[[x,0,.097,1.98,0]for x in [-.533,.533]],[[0,0,.938,.273]])

def build(shop):
    layout(shop.sheet)
    background(shop)
    pylon(shop)
    cafe(shop)
    beds(shop)
    shop.model('cabin',[61,188,943],cabin)
    for n in range(6):
        key='XA26.'+str(n+1)
        a=shop.shape(key,'ridge')
        d=a[1]-a[0]
        yaw=atan2(d[2],d[0])
        if cos(yaw)<0:yaw+=pi
        shop.place('cabin',shop.location(key),yaw,pads(8.036,6.937,2.1,1.44)+[[x,3.824,.57,2.091,0]for x in [-.817,0,.817]],
                   [[0,0,5.368,.653],[0,3.521,2.482,.653]])
    shop.model('glassLobby',[68,253,1001],lambda m:lobby(m,shop.shape('XA24')))
    shop.place('glassLobby',shop.location('XA24'),0,
               [[x-.645,z-.251,r,h,s]for x,z,r,h,s in pads(12.5,12.71,3.692,1.47)],
               [[x,z,5.216,.512]for x in [-4,0,4]for z in [-4,.4,5.5]])
    shop.model('rear',[57,166,984],lambda m:gable(m,O,6.055,12.917,2.498,3.736,PEARL,CHINA))
    shop.place('rear',shop.location('XA24.rear'),-.031,pads(6.056,12.91,2.47,1.27),[[0,0,4.42,.618]])


def background(shop):
    survey=shop.s.source('village.json')
    mast=survey['mast']
    p=shop.mark(mast['centreAtTerrain_ENH_m'])
    height=mast['highSampleAboveGround_m']
    def lattice(m):
        def section(i,y):
            return face(i*pi/2+pi*.25)*(1.73-1.132*y/height)+Y*y
        n=17 if m.detail else 9
        for j in range(4):
            left=section(j,0)
            m.span(left-Y*.48,section(j,height),.093,.073,GRAY)
            if m.detail:m.block(left,.394,.73,.399,'bcad9d')
            for i in range(n):
                a=height*i/n;b=height*(i+1)/n
                m.span(section(j,a),section(j+1,b),.04,.039,'5a5858',STEEL,Y,0)
                if m.detail:
                    m.span(section(j,b),section(j+1,a),.039,.044,'656363',STEEL,Y,0)
                    m.span(section(j,b),section(j+1,b),.054,.057,GRAY)
        u=v(-1.172,13.6,1.02)
        m.block(u,2.426,.154,2.036,'534749',STEEL)
        for j in range(3):
            m.pipe(u+v(-1.,0,.828-j*.86),u+v(-1,1.16,.828-j*.86),.026,'645851')
        m.pipe(u+v(-1,1.15,-.892),u+v(-1,1.15,.861),.029,'655855')
    shop.model('aerial',[67,208,2367],lattice)
    shop.snap('aerial',p,-.047,posts=[[x*1.21,z*1.21,.211,4.863,0]for x in [-1,1]for z in [-1,1]],shade=[[0,0,1.784,.419]])

    tank=survey['tankPlatform']
    p=shop.mark(tank['centreAtTerrain_ENH_m'])
    slab=shop.mark(tank['deckCorners_ENH_m'])-p
    high=tank['deckAboveGround_m']
    def tanks(m):
        for i,a in enumerate(slab):
            b=slab[i-1]
            m.span(a,b,.281,.259,'664835')
            m.span(a-Y*(high+.688),a,.188,.182,VENT_COLOR)
            for j in range(2):
                m.span(a-Y*high*j*.5,b-Y*high*(j+1)*.5,.119,.121,'453a31',STEEL,Y,0)
                m.span(b-Y*high*j*.5,a-Y*high*(j+1)*.5,.112,.118,'413a31',STEEL,Y,0)
                m.span(a-Y*high*j*.5,b-Y*high*j*.5,.16,.17,'4a4139')
            if m.detail:
                for f in np.arange(0,1,.145):
                    h=a+(b-a)*f
                    m.pipe(h,h+Y*1.151,.031,'544337')
                for y in [.57,1.14]:m.pipe(a+Y*y,b+Y*y,.033,'5f4f41')
            m.tri(Y*high,a,b,'745442')
        for k,body,rim in [('westRim','8d4323','71351b'),('eastTank','b3af9b','c9c2ae')]:
            item=tank[k]
            x,z=shop.s.to_local(item['centre_EN_m'])-p[[0,2]]
            r=item['radius_m'];h=item['upper_H_m']-shop.s.h-p[1]
            m.pipe(v(x,high,z),v(x,h,z),r,body,STEEL,38)
            for dr in [0,.96,1.74]:
                m.pipe(v(x,h-dr,z),v(x,h+.073-dr,z),r+.061,rim,STEEL,36)
        m.pipe(v(3,high+1.521,3.64),v(3,high+1.521,3.857),1.437,'f5f0df',STEEL,27)
        m.pipe(v(3,high+1.521,3.845),v(3,high+1.521,4.039),.192,'8d745f')
        if m.detail:
            for u in [4.,4.61]:m.pipe(v(u,-.67,4.01),v(u,10.52,4.01),.041,PEWTER)
            for y in np.arange(.29,10.53,.389):m.pipe(v(3.993,y,4.01),v(4.617,y,4.01),.027,'b9af99')
    VENT_COLOR='383534'
    shop.model('tankStand',[72,285,1518],tanks)
    shop.snap('tankStand',p,posts=[[a[0],a[2],.131,9.5,0]for a in slab],
              shade=[[a[0],a[2],1.288,.52]for a in slab]+[[0,0,6.,.358]])
    for seq,palm in enumerate(survey['palms']):
        start=shop.mark(palm['crownProjection_ENH_m'])
        height=palm['highSampleAboveGround_m']
        def fan(m):
            root=v(-.19 if seq==0 else -1.18,0,.185)
            second=root*.42+Y*height*.39
            o=Y*(height-.823)
            m.tube([root-Y*.5,root+Y*.628,second,o],[.221,.18,.157,.177],tint('76522f'),WOOD,11 if m.detail else 6,True)
            rng=random.Random(4657+seq)
            for j in range([36,22,12][m.lod]):
                a=face(j*2.41)
                b=cross(a,Y)
                dead=j%5==0 or j%4==0
                foot=o+Y*rng.uniform(-.32,.26)
                outer=foot+a*rng.uniform(.774,1.443)+Y*rng.uniform(.06,.711)
                fall=outer+a*.293-Y*rng.uniform(.159,1.085)
                if dead:outer=foot+a*.481-Y*.474;fall=outer-a*.108-Y*1.856
                ink=tint(rng.choice(['976836','87552c','997444']if dead else ['536329','5f7225','627833','334d21']))
                pieces=11 if m.close else 5 if m.detail else 1
                for k in range(pieces):
                    l=2*k/pieces-1;r=l+2/pieces
                    m.tri(foot,outer+.216*l*b,outer+.216*r*b,ink,CANVAS)
                    m.tri(outer+.216*l*b,fall+.389*(l+r)*.5*b+Y*(.181*cos(k*.675)),outer+.216*r*b,ink,CANVAS)
        name='palm'+str(seq)
        shop.model(name,[51,197,926],fan)
        shop.snap(name,start,posts=[[-.19 if seq==0 else -1.18,.185,.173,height,0]],shade=[[0,0,.936,.559]])

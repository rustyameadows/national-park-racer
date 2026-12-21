"""Interpretive signs and Amboy BLM entry. Field details follow B35,
A18, A19, A04 and A15–17. Print panels use original line art. The small
type texture is rhythm and columns, not a copy of a park brochure.
"""
from desert_shop import *
from desert_models import geode
import random

SEPIA='#342e2a'
PAPER='#fff4dd'

def columns(sheet,x,y,width,height,color,point=7,seed=61):
    hold=random.Random(seed);n=int(height//point)
    for j in range(n):
        k=hold.uniform(.4,.87) if j%8==6 else hold.uniform(.91,1.)
        if j%8==7:continue
        f=0.
        while f<k-.09:
            t=min(k,f+hold.uniform(.047,.213))
            sheet.line([(x+width*f,y+point*j),(x+width*t,y+point*j)],point*.392,color)
            f=t+hold.uniform(.014,.036)

def colors(sheet):
    sheet.new('vault',164,252,'#3b2b25',PAPER,PAPER,7,9,4)
    for x in [53,107]:
        sheet.disc(x,144,9,PAPER)
        sheet.line([(x,160),(x,187)],14)
        for d in [-1,1]:
            sheet.line([(x+6*d,182),(x+6*d,213)],8)
            sheet.line([(x+4*d,160),(x+15*d,163),(x+16*d,182)],7)
    sheet.disc(67,39,11,PAPER)
    sheet.line([(68,54),(72,85),(103,85),(116,108),(127,104)],9)
    sheet.line([(58,67),(49,71),(40,89),(45,106),(59,115),(78,112),(89,100)],8)
    sheet.done()

def info(sheet):
    sheet.new('vista',966,405,'#1f2527',PAPER)
    sheet.font('Amboy Crater',141,41,212,29,.124)
    sheet.font('National Natural Landmark',528,21,247,13,.125)
    sheet.font('Mojave Trails',836,21,147,14,.125)
    sheet.line([(21,65),(947,65)],6,'#2c839b')
    sheet.line([(21,382),(947,382)],5,'#2c839b')
    sheet.polygon([(244,152),(416,136),(523,117),(617,85),(728,77),(799,106),(924,133),(924,152)],'#65534a')
    sheet.polygon([(560,119),(610,86),(697,79),(644,105),(656,116)],'#95836a')
    for x,label in zip([34,279,509,738],['Amboy','Reptiles','Waterfowl','Rodents']):
        y=88 if x==34 else 173
        sheet.font(label,x+44,y,82,14,.115)
        columns(sheet,x,y+17,202,349-y,'#cabfad',6,x)
    sheet.done()
    sheet.new('small',432,174,'#a87c4c','#3f291c')
    sheet.font('Mojave Trails',133,27,217,23)
    columns(sheet,21,61,188,108,'#573423',8)
    columns(sheet,224,61,183,108,'#593623',8,73)
    sheet.done()
    sheet.new('volcano',724,765,'#ecdfc9',SEPIA)
    sheet.font('AMBOY CRATER',362,49,296,32,.152)
    sheet.line([(25,85),(697,85)],2.7)
    sheet.font('Trail to the Crater',158,117,247,18)
    sheet.font('Amboy Crater',476,117,178,18)
    columns(sheet,32,148,304,342,'#493b36',8,31)
    columns(sheet,382,148,304,494,'#493b36',8,32)
    for a,b,t,c in [(145,89,605,'#a99579'),(123,56,577,'#524237'),(103,37,584,'#776456'),(68,23,592,'#ae9076')]:
        sheet.polygon([(186+a*cos(u),t+b*sin(u))for u in np.arange(0,2*pi,.141)],c)
    sheet.font('Mojave Trails',552,695,166,17)
    sheet.done()
    # The upper landscape band and its tapered blue rule follow B35.
    sheet.new('blm',1172,613,'#2b2826','#fff7ea')
    sheet.polygon([(0,0),(1172,0),(1172,177),(0,177)],'#dfb780')
    sheet.polygon([(0,78),(286,90),(582,28),(747,60),(961,44),(1172,62),(1172,177),(0,177)],'#a76b43')
    sheet.polygon([(0,47),(315,114),(647,73),(787,95),(988,67),(1172,84),(1172,177),(0,177)],'#d8a670')
    sheet.polygon([(0,104),(517,103),(684,84),(944,76),(1172,105),(1172,177),(0,177)],'#e7bf91')
    sheet.polygon([(594,177),(782,88),(855,88),(1059,177)],'#b69570')
    sheet.line([(814,159),(819,130),(823,115),(827,98)],5,PAPER)
    sheet.polygon([(97,31),(195,31),(144,113)],'#294b33')
    sheet.polygon([(108,42),(183,42),(146,99)],'#f2d98d')
    sheet.polygon([(121,52),(136,54),(148,63),(161,48),(173,45),(146,94)],'#477552')
    for j,(label,w) in enumerate([('NATIONAL',176),('CONSERVATION',249),('LANDS',105)]):
        sheet.font(label,220+w*.5,43+31*j,w,21,.138,4.73,'#3e3325')
    sheet.line([(145,211),(1022,211)],6)
    sheet.font('Amboy Crater National',584,286,891,64,.149,4.46)
    sheet.font('Natural Landmark',584,388,773,64,.147,4.61)
    sheet.line([(170,459),(1002,459)],6)
    sheet.font('BUREAU OF LAND MANAGEMENT',586,504,505,24)
    sheet.font('Mojave Trails National Monument',586,549,513,23)
    sheet.done()
    sheet.new('address',910,104,'#211e1d',PAPER)
    sheet.font('16700 Crater Road Amboy CA 92304',455,51,855,57,.104)
    sheet.done()

def mounted(shop):
    # Local X is the width of the panel. The broad face normal points
    # up the arriving spur. The reverse is unlettered.
    up=shop.shape('XA04','topSpan')
    yaw=atan2(*(up[0]-up[1])[[2,0]])
    if -sin(yaw)>0:yaw+=pi
    def entry(m):
        w=1.32
        y0=.558;y1=up[0,1]
        path=[(.864,0.),(.947,.021),(1.0,.068),(w-.013,1.232),(w-.004,1.312),
              (w-.026,1.346),(w-.08,1.384),(w-.159,1.392)]
        ring=[(x,y+y0)for x,y in path]+[(-x,y+y0)for x,y in path[::-1]]
        u=1.32
        for side in [-1,1]:
            z=.125*side
            start=len(m.p)
            for x,y in ring:
                uv=m.sheet.uv('blm',[(.5+x/(2*u),1.-(y-y0)/(y1-y0))])[0]
                m.point(v(x,y,z),Z*side,rgb(PARCHMENT if side==1 else TAR),PRINT if side>0 else ENAMEL,uv)
            for n in range(1,len(ring)-1):m.f.append((start,start+n+(side<0),start+n+(side>0)))
        for i,(x,y)in enumerate(ring):
            a,b=ring[i-1]
            m.face(v(a,b,.125),v(a,b,-.125),v(x,y,-.125),v(x,y,.125),TAR,ENAMEL)
            if m.detail:m.pipe(v(a,b,.127),v(x,y,.127),.025,TAR,STEEL,7,False)
        m.panel('address',v(0,.426,.147),X*.989,Y*.124,.078,TAR)
        for x in [-.83,.83]:
            m.span(v(x,-.17,0),v(x,.756,0),.157,.131,TAR)
            if m.close:
                m.pipe(v(x,.545,.143),v(x,.583,.143),.011,'d4cbb4')
                m.pipe(v(x,.31,.143),v(x,.36,.143),.011,'d4cbb4')
        rand=random.Random(2309)
        for j in range([36,19,10][m.lod]):
            a=j*2.415
            q=.117+.577*rand.random() if j>=11 else .55+.329*rand.random()
            w=rand.uniform(.282,.777) if j<15 else rand.uniform(.107,.429)
            h=w*rand.uniform(.811,1.319)
            x=sin(a)*1.927*q
            z=cos(a)*.831*q
            if j==1:x=1.207;z=.332;h=.851
            pos=v(x,.287*h-.044,z)
            if abs(x)<.943 and z>-.06:h=min(h,.388);pos[1]*=.51
            off=len(m.ink)
            geode(m,'AMBO',min(3,m.lod+int(j>13)),j+71,pos,[w,h,w*.923])
            for i in range(off,len(m.ink)):
                r,g,b,_=m.ink[i]
                m.ink[i]=(r,g,b,BASALT)
    shop.model('amboyMarker',[49,182,968],entry)
    shop.place('amboyMarker',shop.location('XA04'),yaw,
               [[q,0,.547,1.83,0]for q in [-1,0,1]],[[0,0,2.14,.752]])
    def kiosk(m):
        m.block(v(0,-.113,0),2.94,.349,2.515,'b5aa94')
        for i in [-1.,1.]:
            post=v(.687*i,0,0)
            m.span(post-Y*.147,post+Y*2.77,.097,.103,'60382c')
            m.span(post+Y*1.048,post-Y*.046-Z*.691,.046,.042,'543326')
            m.span(post+Y*2.426,post+Y*2.426+Z*1.14,.107,.101,'734331')
            m.span(post+Y*2.426,post+Y*2.426-Z*1.14,.107,.101,'633629')
            if m.close:
                for y in [.743,1.962]:
                    for z in [0,.058]:m.knob(post+Y*y+Z*z,.018,PEWTER)
        for h in [.655,2.09]:
            m.span(v(-.737,h,0),v(.737,h,0),.099,.084,'4c3028')
        m.panel('volcano',Y*1.378+Z*.045,X*.622,Y*.65,.057,TAR)
        m.panel('volcano',Y*1.378-Z*.045,-X*.622,Y*.65,.026,TAR)
        for side in [-1,1]:
            peak=Y*2.865;end=v(0,2.484,1.14*side)
            m.slats((peak+end)*.5,X*2.827,end-peak,8 if m.detail else 2,.06,'673624',STEEL,.56)
            for x in [-1.,1.]:
                m.span(peak+X*x*.69-Y*.079,end+X*x*.69-Y*.079,.105,.09,'653421')
    shop.model('amboyGuide',[38,123,422],kiosk)
    # Ridge observed 1.3 E / 0.44 S. Two faces are legible on approach.
    ry=atan2(*shop.shape('XA13.kiosk','ridge')[0,[2,0]])
    shop.place('amboyGuide',shop.location('XA13.kiosk'),ry,
               [[u,0,.283,2.51,0]for u in [-.65,-.21,.21,.65]],[[0,0,1.491,.453]])

def walk(shop):
    way=shop.controls['overlookWalk']
    center=shop.mark(way['centre_ENH_m']);N=len(center)
    origin=center[N//2].copy()
    low=center-origin
    rails=[shop.mark(way[k+'RailTop_ENH_m'])-origin for k in ['left','right']]
    contacts=[]
    for line in rails:
        for a,b in zip(line[:-1],line[1:]):
            for f in [0,.5]:
                p=a+(b-a)*f
                contacts.append([p[0],p[2],.057,p[1],1])
    def handrail(m):
        for line in rails:
            n=2 if m.close else 3 if m.detail else 6
            for i,p in enumerate(line):
                if i%n==0 or i==N-1:
                    m.span(p-Y*1.253,p,.048,.049,'e0d8bf',STEEL,X,.038)
                    if m.close:m.block(p-Y*.818,.106,.057,.117,'b6aca0',STEEL)
                if i==N-1:continue
                q=line[i+1]
                m.span(p,q,.049,.058,'dedacc',STEEL,Y,.092 if m.close else 0)
                if m.detail:
                    m.span(p-Y*.756,q-Y*.756,.084,.046,'d5cdbb',STEEL,Y,.0)
                    m.span(p-Y*.862,q-Y*.862,.218,.131,'b0a48d',ENAMEL,Y,0)
    shop.model('lookoutRail',[114,205,397],handrail)
    shop.snap('lookoutRail',origin,posts=contacts,
              shade=[[p[0],p[2],.56,.38]for line in rails for p in line[::2]])

"""Built shade and trail utilities. Laser controls resolve the eaves,
pitches and orientation. Hardware and furniture use the reference photos.
"""
from desert_shop import *

FASCIA='533d33'
FRAME='d7ccb0'
SEAT='beb6a4'
VENT='352e2a'
CONCRETE='c9bca9'
BRONZE='64473b'
DARK='342e33'
ANGLE='4f544d'

def bench(m,at,axis,width,depth=.31,top=.475,back=False):
    tandem=cross(axis,Y)
    axis=norm(axis)
    m.slats(at+Y*top,axis*width,tandem*depth,3 if m.detail else 1,.054,SEAT,ENAMEL,.95)
    for f in [-1,1]:
        end=at+axis*f*(width*.36)
        m.span(end-Y*.14,end+Y*(top-.034),.071,.064,ANGLE)
        m.span(end+Y*(top-.051)-tandem*depth*.46,end+Y*(top-.051)+tandem*depth*.46,.05,.06,ANGLE)
        if back:m.span(end-tandem*depth*.38+Y*.34,end-tandem*depth*.77+Y*.9,.047,.064,ANGLE)
    if back:m.slats(at-tandem*depth*.695+Y*.794,axis*width,Y*.26-tandem*.067,3,.038,SEAT,ENAMEL,.93)

def table(m,origin,x):
    t=cross(x,Y)
    m.span(origin-Y*.24,origin+Y*.707,.143,.143,ANGLE,STEEL,x)
    m.slats(origin+Y*.747,x*1.99,t*.764,5 if m.detail else 1,.066,SEAT,ENAMEL,.96)
    for side in [-1,1]:
        rail=origin+x*.76*side
        m.span(rail+Y*.691-t*.38,rail+Y*.691+t*.38,.068,.055,ANGLE)
        if m.close:
            for j in range(5):m.pipe(rail+Y*.78+t*(j-2)*.151,rail+Y*.788+t*(j-2)*.151,.011,PEWTER)
        foot=origin+t*side*.684
        m.span(origin+Y*.249,foot+Y*.199,.109,.076,ANGLE)
        m.span(foot+Y*.145,foot+Y*.422,.082,.081,ANGLE)
        m.span(foot+Y*.404-x*.8,foot+Y*.404+x*.8,.064,.061,ANGLE)
        m.slats(foot+Y*.456,x*1.99,t*.296,2 if m.detail else 1,.056,SEAT,ENAMEL,.964)

def pavilion(shop,key):
    rim=shop.shape(key)
    apex=shop.shape(key,'peak')
    big=key=='XA12';fold=key=='XA08'
    name='pergola'+key
    edge=3.47 if big else 2.51 if not fold else 2.16
    n=6
    posts=[];shades=[[0,0,edge+.7,.364]]
    low=V([norm(x-X*0-Y*x[1])*edge*.88 for x in rim])
    tableAxis=norm(low[1]-low[0])
    for k,pt in enumerate(low):
        if fold and k%2:continue
        posts.append([pt[0],pt[2],.495 if big else .122,1.1 if big else 2.4,0])
    if big:
        entry=shop.mark(shop.controls['overlookWalk']['centre_ENH_m'][-1])-shop.ref(key)
        gap=int(np.argmax((low+np.roll(low,-1,axis=0))@entry))
        for k in range(n):
            a,b=low[k],low[(k+1)%n]
            for f in [.31,.5,.69]:
                if (k-gap)%6 not in (0,3):
                    o=(a*(1-f)+b*f)*.935
                    posts.append([o[0],o[2],.332,.493,1])
    else:
        for i in [-.59,0,.59]:
            posts.append([tableAxis[0]*i,tableAxis[2]*i,.555,.81,0])
    def build(m):
        # The north fold is a three-plane shade with alternating eaves.
        # Each of the other roofs has six radial standing-seam facets.
        if m.detail:
            m.pipe(-Y*.236,Y*.061,edge,CONCRETE,ENAMEL,36)
        for k in range(n):
            a,b=rim[k],rim[(k+1)%n]
            up=norm(cross(b-a,apex-a))
            if up[1]<0:up*=-1
            c=np.array([0,.082,0.])
            m.tri(a,b,apex,FASCIA,STEEL,up[1]>0 and cross(b-a,apex-a)[1]<0)
            m.tri(a-c,b-c,apex-c,FRAME,ENAMEL,cross(b-a,apex-a)[1]>0)
            m.span(a-.46*c,b-.46*c,.139,.079,FASCIA)
            m.rib(a,apex,up,BRONZE,.071,.053)
            if m.detail:
                m.span(a-Y*.125,apex-Y*.13,.078,.092,FRAME)
                m.span((a+apex)/2-Y*.135,(b+apex)/2-Y*.135,.098,.08,FRAME)
                m.span(a*.8+apex*.2-Y*.133,b*.8+apex*.2-Y*.133,.113,.091,FRAME)
                width=np.linalg.norm(b-a)
                step=max(4,round(width/(.26 if m.close else .61)))
                for v0 in np.arange(1,step)/step:
                    p=a+(b-a)*v0
                    m.rib(p,apex*.945+p*.055,up,'62483a',.036,.026)
                    if m.close:
                        m.rib(p-Y*.086,apex*.94+p*.06-Y*.086,up,'b6ab93',.018,.012)
            if fold and k%2:continue
            post=low[k]
            f=np.linalg.norm(post)/np.linalg.norm(a*[1,0,1])
            head=apex*(1-f)+a*f
            m.span(post-Y*.293,head-Y*.058,.137,.132,FRAME if not fold else DARK,STEEL,norm(post))
            if m.close:
                m.block(post+Y*.127,.168,.161,.167,'8e8270',STEEL)
                m.block(head-Y*.164,.162,.174,.18,'beaf96',STEEL)
            if big and m.detail:
                m.span(post-Y*.07,post+Y*.948,.877,.88,CONCRETE,ENAMEL,norm(post))
                m.span(post+Y*.931,post+Y*.981,.89,.89,SEAT,ENAMEL,norm(post))
                if (k-gap)%6 not in (0,3):
                    ahead=low[(k+1)%6]
                    m.span((post*.81+ahead*.19)*.935+Y*.254,(post*.19+ahead*.81)*.935+Y*.254,
                           .444,.626,SEAT,ENAMEL,Y)
        if not big and m.detail:table(m,O,tableAxis)
        if big and m.detail:
            d=(low[(gap+3)%6]+low[(gap+4)%6])*.5
            o=d*1.19
            x=norm(cross(norm(d),Y))
            up=norm(Y*.671+norm(d)*.741)
            m.panel('vista',o+Y*.916,x*.899,up*.351,.066,TAR)
            for side in [-1,1]:
                start=o+x*.692*side+norm(d)*.025
                m.span(start-Y*.454,start+Y*.88,.062,.054,TAR,STEEL)
        if m.detail:
            m.pipe(apex-Y*.002,apex+Y*.042,.099,DARK)
            if m.close:m.knob(apex+Y*.044,.043,BRONZE,STEEL)
    shop.model(name,[46,161,852 if big else 612],build)
    shop.place(name,shop.location(key),posts=posts,shade=shades)

def lean(shop,key):
    base=shop.shape(key)
    yaw=atan2(*(base[1]-base[0])[[2,0]])
    if key=='XA30':yaw+=pi
    h=base[:,1].mean()
    def shade(m):
        for a in [-1,1]:
            for b in [-1,1]:
                foot=v(a*1.158,0,b*.802)
                m.span(foot-Y*.487,foot+Y*(h-.047),.083,.085,BRONZE)
                if m.close:m.block(foot+Y*.1,.09,.21,.094,TAR,STEEL)
            m.span(v(-1.23,h-.105,.807*a),v(1.23,h-.105,.807*a),.117,.071,BRONZE)
            m.span(v(1.16*a,h-.113,-.83),v(1.16*a,h-.113,.83),.117,.077,BRONZE)
            if m.detail:
                for j in range(9):
                    m.span(v(a*1.16,1.098+j*.137,-.807),v(a*1.16,1.098+j*.137,.807),.093,.032,BRONZE,WOOD)
                    if m.close:
                        for b in [-1,1]:
                            m.knob(v(a*1.205,1.098+j*.137,b*.782),.014,'948675')
        m.slats(Y*(h-.034),X*2.704,Z*1.931,17 if m.detail else 1,.068,'74402b',WOOD,.78)
        if m.detail:bench(m,O,X,1.657,.437,.43,True)
    keyname='shade'+key
    shop.model(keyname,[27,96,437],shade)
    shop.place(keyname,shop.location(key),yaw,[[x*.765,0,.365,.867,0] for x in [-1,0,1]]+
               [[a*1.15,b*.8,.127,2.25,0]for a in [-1,1]for b in [-1,1]],[[0,0,1.788,.364]])

def vault(shop,key):
    # Gabled twin vaults at the Amboy and Kelso lots. The latter's wall
    # fittings are an interpretation. Only the roof is well constrained.
    corners=shop.shape(key)
    width=np.linalg.norm(corners[1]-corners[0])
    depth=np.linalg.norm(corners[-1]-corners[0])
    yaw=atan2(*(corners[1]-corners[0])[[2,0]])
    if cos(yaw)<0:yaw+=pi
    eave=corners[:,1].mean();high=shop.shape(key,'ridge')[:,1].mean()
    w,d=width*.5-.27,depth*.5-.39
    dark=key=='XK05'
    wall='b39f83' if dark else 'e5d5b4'
    color='7b5938'if dark else FRAME
    def build(m):
        m.block(Y*((eave-.531)/2),w*2,eave+.531,d*2,wall)
        for side in [-1,1]:
            q=v(w*.592*side,0,d)
            if m.detail:
                m.tri(v(-w,eave,d*side),v(w,eave,d*side),v(0,high-.07,d*side),wall,ENAMEL,side<0)
                m.block(q+Y*.943+Z*.028,1.185,1.907,.129,DARK)
                m.block(q+Y*.968+Z*.089,1.077,1.766,.035,BRONZE,STEEL)
                x=q-X*side*.461+Y*1.033+Z*.122
                if m.close:
                    m.pipe(x-Y*.164,x+Y*.089,.019,PEWTER)
                    for h in [.074,-.15]:m.pipe(x+Y*h,x+Y*h-Z*.053,.021,'77746a')
                m.panel('vault',v(side*.533,1.357,d+.075),X*.154,Y*.262,.033,BRONZE)
                m.block(v(1.158*side,1.74,-d-.036),.673,.24,.071,'4c4337')
                if m.close:
                    for h in np.arange(1.662,1.851,.042):m.block(v(1.158*side,h,-d-.08),.667,.018,.036,BRONZE)
            top=Y*high
            start=v(width*.5*side,eave,0)
            r=top-start
            m.box((start+top)*.5-Y*.066,r*.5,Y*.063,Z*depth*.5,FASCIA,STEEL)
            if m.detail:
                for z in np.arange(-depth*.492,depth*.494,.244 if m.close else .691):
                    m.rib(start+Z*z,top+Z*z,Y,BRONZE,.045,.036)
                for s in (-1,1):
                    m.span(v(width*.5*side,eave-.058,s*depth*.502),v(0,high-.058,s*depth*.502),.136,.045,'756655')
            a=v(side*w*.573,0,-d*.581)
            m.pipe(a+Y*(eave+.073),a+Y*(high+.352),.13,VENT,STEEL,18)
            if m.detail:
                m.pipe(a+Y*(high+.306),a+Y*(high+.372),.151,'332e31',STEEL,18)
                m.pipe(a+Y*(high+.37),a+Y*(high+.385),.096,'161512',STEEL,14)
            if m.close:
                for xx in np.arange(-w+.066,w,.139):
                    if side>0 and abs(abs(xx)-w*.592)<.617:continue
                    h=eave+(high-eave)*(1-abs(xx)/(width/2))-.16
                    m.block(v(xx,h*.5,(d+.006)*side),.019,h,.018,color)
                for z in np.arange(-d,d,.142):m.block(v((w+.006)*side,.941,z),.021,2.,.023,color)
        m.block(v(0,-.119,d+1.836),w*2,.343,4.351,SEAT)
        if not dark and m.detail:
            for x in [-1.,1.]:
                base=v(x*.931,0,d+3.457)
                m.pipe(base-Y*.15,base+Y*.852,.071,'e9dcc2')
                m.pipe(base+Y*.369,base+Y*.689,.075,'e2ac21')
                a=v(x*(w-.056),0,d+1.94)
                m.span(a,a+Y*.944,.093,.092,BRONZE,STEEL)
                m.panel('small',a+Y*.995,Z*.487*x,norm(Y-X*x)*.18,.052,BRONZE)
    shop.model('vault',[42,174,804],build)
    posts=pads(2*w,2*d,eave,.8)
    if not dark:posts+=[[x*.931,d+3.457,.103,.845,1]for x in (-1,1)]
    shop.place('vault',shop.location(key),yaw,posts,[[0,0,w+1.385,.688],[0,d,w,.325]])

def palette_vault(shop):
    q=shop.shape('XD11')
    yaw=atan2(*(q[0]-q[1])[[2,0]])
    def build(m):
        m.block(v(0,.853,0),2.921,2.81,2.04,'9b8669',BASALT)
        m.block(v(0,2.259,0),3.35,.133,2.591,'784434',STEEL)
        m.block(v(.08,2.459,0),2.58,.265,1.884,'956d56',BASALT)
        a=v(.64,0,-.08)
        m.pipe(a+Y*2.501,a+Y*3.533,.154,VENT)
        m.span(a+v(-.191,3.545,0),a+v(.182,3.657,0),.051,.391,BRONZE)
        m.block(v(-.614,1.015,1.036),1.003,2.049,.054,FASCIA)
        m.block(v(-.735,.634,2.126),1.702,1.943,.123,'b5a28a',BASALT)
        if m.detail:
            m.block(v(1.483,1.157,.008),.05,1.107,.421,'f8eab7')
            m.block(v(-1.094,1.027,1.086),.043,.298,.066,PEWTER)
            for a in [-1,1]:
                m.block(v(-.734+.876*a,.74,2.124),.081,1.842,.119,BRONZE,STEEL)
            m.block(v(-.72,1.623,2.14),1.902,.066,.151,BRONZE,STEEL)
            m.block(v(.936,.502,1.047),.37,.386,.084,'70432e')
            m.panel('vault',v(.22,1.499,1.053),X*.111,Y*.131)
            m.block(v(.39,2.313,0),.372,.11,.441,'66403b')
            m.block(v(0,-.172,1.287),3.09,.541,2.309,SEAT)
    shop.model('paletteVault',[50,167,719],build)
    shop.place('paletteVault',shop.location('XD11'),yaw,pads(2.93,2.1,2.18)+
               [[x,2.145,.19,1.61,0]for x in [-1.5,-1.18,-.84,-.53,-.26,.062]],
               [[0,0,2.4,.633],[-.714,2.06,1.156,.492]])

"""Kelso trailhead. The converging split rails, small red slash, bag
station follow J01, K11 and XK04. K36's older plaque is unlocated. The
measured opening is for Explore. Race alone gets the wider turn.
"""
from desert_shop import *
from desert_lines import rights

DRIFT='785037'
CEDAR='80583c'
PATINA='b69a72'
OAK='976839'
TAN='a88558'
END='c7a16c'
PINE='146033'
CREAM='#fffae8'

def plates(sheet):
    sheet.new('pack',231,222,'#126035',CREAM,CREAM,5,7,4)
    sheet.polygon([(12,51),(219,51),(219,155),(12,155)])
    sheet.font('PETS',116,29,93,21,.138)
    # A black leashed dog silhouette, white panel, green stock.
    for a in [[(58,76),(86,72),(104,95),(161,96),(158,124),(94,120),(83,91),(56,89)],
              [(79,89),(94,84),(83,65)],[(138,116),(158,117),(168,144),(151,144)],[(111,110),(103,144),(87,144),(96,107)]]:
        sheet.polygon(a,'#201e1c')
    sheet.line([(151,100),(173,96),(181,83)],9,'#201e1c')
    sheet.font('CLEAN UP',116,174,156,19,.148)
    sheet.font('AFTER PETS',116,199,161,16,.148)
    sheet.done()
    sheet.new('tent',274,272,'#452622',CREAM,CREAM,6,11,6)
    sheet.polygon([(59,198),(137,66),(222,198)])
    sheet.polygon([(130,198),(159,198),(144,151)],'#452622')
    sheet.line([(36,43),(235,234)],33,'#fffef0')
    sheet.line([(36,43),(235,234)],22,'#cb3226')
    sheet.done()

def peg(m,p,h,kind=0):
    # Leave endgrain, weather cracks, square fasteners and cut marks
    # visible from kart height. Avoid identical factory-cut caps.
    foot=p-.51*Y
    top=p+h*Y+.0133*X*sin(4.*kind)
    width=.091 if kind%2 else .101
    if m.close:
        for k,(a,b) in enumerate([(foot,p+.082*Y),(p+.082*Y,top-.042*Y),(top-.042*Y,top)]):
            m.pipe(a,b,width,['735034',TAN,END][k],WOOD,10)
        for k in range(4):
            d=(X*cos(k*1.66+kind)+Z*sin(k*1.66+kind))*(width+.001)
            t=top+d
            m.span(t,t-Y*(.093+.138*abs(sin(k+kind)))+X*.01,.004,.007,DRIFT,WOOD)
        m.pipe(top,top+Y*.003,width*.674,PATINA,WOOD,8)
        m.pipe(top+Y*.004,top+Y*.005,width*.566,END,WOOD,10)
    else:m.pipe(foot,top,width,TAN,WOOD,7)

def timber(m,p,q,seed):
    for j,hh in enumerate([.411,.834]):
        if not j and seed in [1,14]:continue
        a=p+Y*hh;b=q+Y*(hh+.027*sin(seed+j))
        d=norm(cross(b-a,Y))
        colors=[DRIFT,CEDAR,'724928','664020',OAK]
        m.span(a,b,.111,.085,colors[(seed+j)%5],WOOD,edge=.16)
        if m.close:
            for s in [1,-1]:
                start=a-d*.042*s
                end=b-d*.042*s
                m.span(start+Y*.045,end+Y*.045,.012,.009,TAN,WOOD,edge=0.)
                m.pipe(a+d*.085*s,a+d*.11*s,.016,'645f52',STEEL,6)
                if j==1:
                    m.span(start+(end-start)*.29,start+(end-start)*.57-.019*Y,.007,.007,'56331f',WOOD,edge=0.)

def run(shop,side,race):
    panel=shop.controls['fencing'][side+'RunBase_ENH_m']
    path=shop.mark(panel)
    route=shop.itinerary.course if race else shop.itinerary.lines[2]
    sign=-1 if side=='west' else 1
    across=rights(route.p)
    # Move only the approach shoulders for the racing grid. Use the
    # normal of each line segment in a tight turn, not world east.
    for a in path:
        xz=a[[0,2]]
        j=route.nearest(xz)
        space=sign*np.dot(xz-route.p[j],across[j])
        margin=5.71 if race else 1.43
        a[[0,2]]+=sign*across[j]*max(0.,margin-space)
        if race:a[1]=route.h[j]-shop.s.h
    focus=path.mean(0)
    shape=path-focus
    order=[];gates=[]
    for j,(a,b) in enumerate(zip(shape[:-1],shape[1:])):
        if np.linalg.norm(a-b)<.69:continue
        if not order or np.linalg.norm(order[-1]-a)>.7:order.append(a)
        if side=='west' and j==3:gates.append(len(order))
        steps=max(1,round(np.linalg.norm(b-a)/2.827))
        for i in range(steps):order.append(a+(b-a)*(i+1)/steps)
    def model(m):
        for j,p in enumerate(order):
            peg(m,p,1.037+.041*sin(j*5.036),j)
            if j and j not in gates:timber(m,order[j-1],p,j+(9 if sign==1 else 0))
    name='kelso'+side+('Wide'if race else 'Narrow')
    shop.model(name,[49,151,387],model)
    shade=[];posts=[]
    for j,p in enumerate(order):
        shade.append([p[0],p[2],.744,.58,0])
        if j and j not in gates:
            a=order[j-1]
            n=max(1,ceil(np.linalg.norm(p-a)/.614))
            for k in range(1,n):
                b=a+(p-a)*k/n
                posts.append([b[0],b[2],.213,b[1]+.841,0])
        posts.append([p[0],p[2],.168,p[1]+1.021,0])
    layer=1 if race else 2
    shop.snap(name,focus,posts=posts,shade=shade,layer=layer)
    if side=='east':
        # Align both signs with the approach. A green dispenser stands
        # forward of the wooden corner, in front of the first rail.
        a=path[3]
        if race:
            a=a+v(.44,0.,1.42)
        shop.snap('kelsoTent',a,-.568,layer=layer)
        q=a+v(-.984,0.,.426)
        shop.snap('kelsoBags',q,-.568,posts=[[0.,0.,.066,1.784,0]],shade=[[0,0,.545,.47,0]],layer=layer)

def kelbaker(shop):
    # The 2015 Achilli view resolves the lettering, arrow and dimensions
    # of the pre-work sign. The two elevated returns of XK01 bound it.
    from road_shop import GLYPHS
    from lettershop import contours
    sheet=shop.sheet
    sheet.new('duneRoad',1152,386,'#8e2c13',CREAM,'#fff6db',7,21,9)
    # Extend the park stencil's roman letters with file-cut terminals.
    terms={'K':[(0,0),(0,14),(9,0),(10,14)],'D':[(0,0),(0,14)],
           'l':[(.5,0),(.5,14)],'M':[(0,0),(0,14),(10,14),(10,0)],
           'i':[(.5,5),(.5,14)],'n':[(0,5),(0,14),(8,14)],'u':[(0,5),(8,5),(8,14)]}
    def printrow(text,cy,width):
        sizes=[4. if c in 'li' else 12. if c in 'KDM' else 10. for c in text]
        pitch=width/(sum(sizes)+1.9*len(text))
        x=637.-width*.5
        for gap,c in zip(sizes,text):
            if c!=' ':
                shift=x+pitch*(1.7 if c in 'li' else .69)
                for wire in contours(GLYPHS[c]):
                    sheet.line([(shift+p.real*pitch,cy+(p.imag-7)*4.68)for p in wire],10.6)
                for u,v0 in terms.get(c,[]):
                    y=cy+(v0-7)*4.68
                    sheet.line([(shift+(u-1.8)*pitch,y),(shift+(u+1.78)*pitch,y)],6.2)
            x+=(gap+1.9)*pitch
    printrow('Kelso Dunes',126,638)
    printrow('3 Miles',253,359)
    sheet.polygon([(161,192),(213,159),(213,181),(255,181),(255,203),(213,203),(213,225)])
    sheet.done()
    def sign(m):
        for x in [-.661,.661]:
            m.span(v(x,-.524,-.139),v(x,2.576,-.139),.107,.111,TAN,WOOD)
            if m.close:
                for j in range(8):
                    tr=.35+.17*j
                    p=v(x+.039*cos(10*j+x),tr,-.084)
                    m.span(p,p+.137*Y,.003,.004,CEDAR,WOOD)
        m.panel('duneRoad',v(0.,2.204,0.),X*1.064,Y*.356,.08,'815330',WOOD)
        for y in [1.937,2.462]:
            m.span(v(-1.014,y,-.101),v(1.014,y,-.101),.066,.057,DRIFT,WOOD)
            for side in [-1,1]:
                p=v(.661*side,y,.0)
                m.pipe(p,p+Z*.007,.022,'714d34',STEEL,10)
                m.pipe(p+.008*Z,p+.019*Z,.012,PEWTER,STEEL,6)
        if m.detail:
            for x in np.linspace(-.99,.99,12):
                for y in [1.925,2.48]:m.knob(v(x,y,.001),.006,'928477')
    shop.model('kelbakerTurn',[39,164,517],sign)
    q=shop.mark(shop.controls['kelbakerJunction']['reflectorClusterBounds_ENH_m']).mean(0)
    shop.place('kelbakerTurn',q[[0,2]],-.144,
               [[x,-.139,.123,2.58,0]for x in (-.661,.661)],
               [[x,-.139,.89,.513,0]for x in (-.661,.661)])

def build(shop):
    kelbaker(shop)
    plates(shop.sheet)
    def bags(m):
        m.block(v(0,.731,0.),.057,2.43,.048,PINE,STEEL)
        m.panel('pack',v(0,1.652,.055),X*.157,Y*.158,.021,PINE)
        m.block(v(0,1.028,.117),.314,.437,.201,'136238',STEEL)
        m.block(v(0,1.253,.117),.341,.039,.227,'1e6a3d',STEEL)
        m.panel('pack',v(0.,1.119,.22),X*.079,Y*.074,.004,PINE)
        if m.detail:
            m.block(v(0,.941,.226),.186,.064,.014,TAR)
            m.block(v(0,.907,.237),.073,.061,.027,'e1ddcc',CANVAS,.12)
            for y in [.881,1.241,1.538,1.77]:m.knob(v(0.,y,.234 if y<1.3 else .066),.009,PEWTER)
    def tent(m):
        m.panel('tent',v(0.,.944,.125),X*.172,Y*.171,.024,'543120')
    for name,fn in [('kelsoBags',bags),('kelsoTent',tent)]:
        shop.model(name,[46,151,317],fn)
    for race in [False,True]:
        for side in ['west','east']:run(shop,side,race)

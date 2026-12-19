"""Tioga Pass, east entrance. Dimensions in park metres.

The small central window faces the inbound (west) lane. The ranger
station follows the National Register nomination for building 3200.
See sources.md for image, survey and construction references.
"""
from craft import Model, norm, cross, X, Y, Z, rgb, unit
from wawona import box
import random

# Hand-painted sign strokes. Coordinates read from the approach side.
STROKES = {
    'Q':('010314344341301001','2140'),
    'A':('002440','1232'), 'E':('40000444','0222'),
    'G':('43341403011030414222',), 'I':('0444','2420','0040'),
    'L':('040040',), 'N':('00044044',), 'O':('010314344341301001',),
    'P':('000434433202',), 'S':('4414031232413000',),
    'T':('0444','2420'), 'V':('042044',), '9':('003041433414031242',),
    '4':('340242','3430'), '5':('00304132020444',),
    'B':('000434433212','32411000'), 'C':('431403011041',),
    'D':('00042443413000',), 'F':('440400','0222'), 'H':('0004','4044','0242'),
    'K':('0004','440240'), 'M':('0004224440',), 'R':('000434433202','2240'),
    'U':('040110304144',), 'W':('0410223044',), 'Y':('042244','2220'),
    '↑':('022442','2420')
}


def title(m,label,level,depth,h,dx,offset=0):
    for i,c in enumerate(label):
        for line in STROKES.get(c,()):
            def point(k):
                x=(i-.5*(len(label)-1))*dx+(int(line[k])-2)*h*.184
                y=level+(int(line[k+1])-2)*h*.25
                return X*(offset-x)+Y*y+Z*depth
            for k in range(2,len(line),2):
                a,b=point(k-2),point(k)
                t=norm(b-a)*h*.062
                m.plate((a+b)*.5,(b-a)*.5+t,X*t[1]-Y*t[0],rgb('ffedbf'),.765)


def booth():
    r=random.Random(1945)
    m=Model()
    wood=rgb('654339')
    trim=rgb('56362e')
    metal=rgb('3b6764')
    stone=rgb('c8bba5')
    pane=rgb('526974')
    box(m,Y*.009,(2.26,.365,6.88),stone,.58)
    for side in (-1,1):
        for i in range(11):
            box(m,X*1.105*side+Y*.116+Z*(i-5)*.623,(.156,.269,.617),stone*r.uniform(.82,1.17),.58)
        for x in (-.88,.88):
            b=X*x+Z*side*2.93
            m.tube([b+Y*.192,b+Y*.899],.126,rgb('f4ead0'),.225,12,True)
            m.tube([b+Y*.681,b+Y*.841],.129,rgb('f8aa38'),.23,12,False)
    box(m,Y*1.353,(1.711,2.35,3.695),trim,.121)
    for side in (-1,1):
        x=X*.877*side
        z=Z*1.859*side
        for i in range(6):
            box(m,Y*.539+z+X*(i-2.5)*.285,(.279,.693,.054),wood*r.uniform(.85,1.19),.11)
        for i in range(12):
            box(m,Y*.539+x+Z*(i-5.5)*.306,(.047,.693,.30),wood*r.uniform(.85,1.19),.11)
        for y in (.862,2.442):
            box(m,Y*y+x,(.151,.085,3.859),trim,.105)
            box(m,Y*y+z,(1.858,.085,.172),trim,.105)
        for s in (-1,1):
            box(m,Y*1.361+x*s+z,(.153,2.377,.152),wood,.085)
            b=x*s+z+Y*1.366
            box(m,b+Z*side*.084,(.074,2.224,.024),trim,.12)
        # Broad end panes, divided side lights and the counter ledge.
        box(m,Y*1.656+z,(1.609,1.503,.057),pane,.407)
        for i in (-1,0,1):
            box(m,Y*1.656+x+Z*1.15*i,(.055,1.5,1.133),pane*(.9+.09*i),.407)
        for i in (-1,1):
            box(m,Y*1.655+x+Z*.575*i,(.091,1.517,.056),trim,.123)
        box(m,Y*.94+x+X*.068*side,(.391,.069,1.246),rgb('9b7553'),.124)
        box(m,Y*2.508+z,(1.807,.117,.084),trim,.088)
        for i in range(14):
            d=-1.043+.149*i
            box(m,Y*(2.715-.168*abs(d))+Z*side*2.01+X*d,(.149,.195,.13),wood*r.uniform(.93,1.17),.118)
        # Slightly pitched standing seam roof and folded green cap.
        for i in range(11):
            u=(i+.5)*.109
            box(m,Y*(2.814-.172*u)+X*side*u,(.109,.142,4.33),metal,.261,-side*.172)
        for i in range(9):
            a=Y*2.884+Z*(i-4)*.497
            m.beam(a,a+X*side*1.206-Y*.207,.029,.027,metal*1.1,.265)
        box(m,X*.599*side+Y*2.684+Z*2.162,(1.206,.184,.08),wood*.84,.11,-side*.172)
        box(m,X*.599*side+Y*2.684-Z*2.162,(1.206,.184,.08),wood,.11,-side*.172)
        for i in (-1,1):
            box(m,X*.599*side+Y*2.784+Z*2.172*i,(1.21,.092,.092),metal,.24,-side*.172)
        box(m,X*1.182*side+Y*2.573,(.118,.198,4.29),trim,.084)
        for i in (-1,1):
            m.oval(Y*.547+X*(.748*i)+Z*1.918*side,(.052,.052,.021),rgb('d9261e'),.22)
        lamp=Y*2.508+Z*side*2.09
        box(m,lamp,(.242,.103,.164),rgb('3c3434'),.211)
        for i in (-1,1):
            arm=lamp+X*i*.182-Y*.05+Z*.115*side
            m.tube([lamp,arm],.02,rgb('725c49'),.22,7)
            m.oval(arm,(.049,.054,.046),rgb('ffe4a9'),.884)
    m.tube([Y*2.7+Z*.61,Y*3.922+Z*.61],.019,trim,.24,7,True)
    box(m,Y*2.252-Z*1.983,(1.288,.424,.094),rgb('553429'),.128)
    title(m,'TIOGA PASS',2.337,-2.035,.126,.121)
    title(m,'ELEVATION 9945',2.161,-2.035,.083,.083)
    for s in (-1,1):
        box(m,X*.506*s+Y*1.092-Z*1.932,(.457,.384,.041),rgb('ece2cb'),.249)
        box(m,X*.506*s+Y*1.092-Z*1.959,(.422,.349,.02),rgb('86462d'),.1)
    # Posts under the service window, brass fasteners and two miniature
    # placards. Keep real fee notices out of game signage.
    for s in (-1,1):
        for j in (-1,1):
            m.beam(X*s*.899+Z*j*.451+Y*.6,X*1.137*s+Z*j*.451+Y*.897,.057,.06,wood,.091)
        for y in (.88,2.393):
            m.oval(X*s*.884+Y*y-Z*1.943,(.022,.022,.013),rgb('b48641'),.276)
    title(m,'PASS',1.096,-1.972,.096,.094,-.506)
    b=X*.506+Y*1.037-Z*1.97
    for j in range(3):
        m.plate(b+Y*j*.055,X*.117,-Y*.011,rgb('f4dfa1'),.718)
    return m.output()

def course(m,r,b,w,h,depth,vertical,side,color):
    # Split faces on the outward course with individual returns, a partly
    # recessed mortar bed and a natural bevel. Front ridges are uneven.
    t,n=(X*side,Z*side) if vertical else (-Z*side,X*side)
    a,d=w*.5,h*.5
    v=min(.078,w*.14)
    rim=[(-a+v,-d),(a-v,-d),(a,-d+v),(a,d-v),(a-v,d),(-a+v,d),(-a,d-v),(-a,-d+v)]
    lip=[b+t*(x+r.uniform(-.024,.024))+Y*(y+r.uniform(-.036,.036)) for x,y in rim]
    peak=b+n*(depth*.5+.049)+Y*r.uniform(-.071,.071)+t*r.uniform(-.086,.086)
    for j,v in enumerate(lip):
        u=lip[j-1]
        front=[u+n*.058,v+n*.058,v-n*.105,u-n*.105]
        shade=r.uniform(.72,.92)
        m.quad(front,norm(cross(v-u,-n)),color*shade,.551)
        def inner(p):
            return p*.868+b*.132+n*depth*.5
        p,q=inner(u),inner(v)
        m.quad([u+n*.058,v+n*.058,q,p],norm(cross(v-u,q-u-n*.058)),color*.977,.555)
        m.quad([p,q,peak,peak],norm(cross(q-p,peak-p)),color*r.uniform(.91,1.069),.569)


def ranger():
    m=Model()
    r=random.Random(3200)
    tim=rgb('73503a')
    shingle=rgb('886a54')
    granite=[rgb(k) for k in ['827467','968777','a5947b','86756b','827b75','ab967c','736f6a']]
    glass=rgb('4b616b')
    box(m,Y*.997,(8.41,3.39,8.41),granite[1]*.67,.56)
    # A staggered course of broad, deeply jointed blocks wraps the four walls.
    for j in range(8):
        a=-4.285
        while a<4.26:
            b=min(a+r.uniform(.58,1.237),4.285)
            if b>3.912:b=4.285
            d=b-a
            btm=-.466+.427*j
            for s in (-1,1):
                w=(a+b)*.5
                for k in (0,1):
                    center=Y*btm+(s*Z*4.217+X*w if k else s*X*4.217+Z*w)
                    width=d-r.uniform(.007,.042)
                    h=r.uniform(.391,.418)
                    depth=r.uniform(.15,.329)
                    course(m,r,center,width,h,depth,k,s,r.choice(granite)*r.uniform(.921,1.05))
            a=b
    for s in (-1,1):
        for z in (-2.25,1.54):
            p=X*s*4.405+Z*z+Y*1.531
            box(m,p,(.163,1.38,1.782),tim*.76,.093)
            box(m,p+X*s*.105,(.072,1.157,1.487),glass,.407)
            for t in (-1,1):
                box(m,p+X*s*.15+Z*t*.259,(.045,1.24,.061),tim,.095)
            box(m,p+X*s*.15,(.044,.059,1.569),tim,.095)
            box(m,p+Y*.746,(.381,.308,2.226),tim,.102)
            box(m,p-Y*.7,(.416,.135,1.893),tim,.097)
        p=Z*4.372+Y*1.41-X*1.861*s
        box(m,p,(1.351,1.382,.208),tim*.8,.112)
        box(m,p+Z*.131,(1.077,1.157,.067),glass,.407)
        box(m,p+Z*.186,(.073,1.23,.053),tim,.091)
        box(m,p+Z*.186,(1.22,.069,.054),tim,.091)
        box(m,p+Y*.801,(1.683,.323,.41),tim,.093)
        for i in range(26):
            x=(i+.5)*.195
            y=5.672-x*.617
            box(m,X*s*x+Y*y,(.197,.144,10.19),shingle,.104,-s*.617)
            for side in (-1,1):
                height=max(.04,y-2.591)
                box(m,X*s*x+Y*(height*.5+2.59)+Z*4.244*side,(.198,height,.119),tim*r.uniform(.75,1.28),.103)
        for i in range(21):
            u=.242*i
            v=5.78-u*.617
            box(m,X*s*u+Y*v,(.252,.105,10.333),shingle*r.uniform(.8,1.14),.091,-s*.51)
        for i in range(15):
            e=Z*(i-7)*.702
            m.tube([e+Y*5.397,e+Y*2.299+X*s*5.157],.108,tim*.8,.103,9,True)
        for k in (1,-1):
            m.beam(Z*k*5.17+Y*5.71,Z*k*5.17+Y*2.528+X*s*5.2,.204,.193,tim,.084)
    # Low stone porch facing the pullout, two peeled posts and a central flue.
    box(m,X*1.27+Z*5.19+Y*.012,(5.65,.594,1.92),granite[1],.573)
    box(m,Z*6.33+Y*.03,(1.73,.28,.52),granite[2],.569)
    box(m,Y*1.272+Z*4.462,(1.171,2.107,.192),tim,.103)
    box(m,Y*1.703+Z*4.576,(.77,.87,.083),glass,.402)
    for side in (-1,1):
        b=X*(1.27+side*2.427)+Z*5.789
        box(m,b+Y*.42,(.564,.403,.566),granite[2],.569)
        m.tube([b+Y*.56,b+Y*2.637],[.181,.139],tim,.104,9,True)
    for i in range(11):
        box(m,Z*(4.36+i*.184)+X*1.259+Y*(3.21-i*.091),(6.106,.147,.199),shingle*r.uniform(.67,.93),.103)
    for i in range(9):
        box(m,Y*(3.152+i*.379)-X*1.45+Z*2.102,(.952,.367,1.516),r.choice(granite),.553)
    box(m,Y*6.329-X*1.45+Z*2.102,(1.115,.139,1.757),granite[3],.57)
    # The two planes in the 2019 point cloud rise 0.412 and 0.420 per
    # metre. Keep the wall courses and lintels full height. Adjust the
    # shingle runs, gable, chimney and all of their normals together.
    p,f,n,c,uv=m.output()
    roof=p[:,1]>2.4
    factor=.416/.617
    p[roof,1]=2.4+(p[roof,1]-2.4)*factor
    n[roof,1]/=factor
    n[roof]=unit(n[roof])
    return p,f,n,c,uv


def build(lib):
    lib.add('passBooth',47,[booth()])
    lib.add('passCabin',47,[ranger()])

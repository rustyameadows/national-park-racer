"""The small concrete vault and the information point at Intersection Rock.

Horizontal X right, Z toward parking. The two vent caps independently
constrain the end wall, and the pitch comes from the surveyed roof.
See sources.md for the photographs of the phone before and after renewal.
"""
from math import sin, cos, pi
from craft import Model, O, X, Y, Z, rgb, norm
from wawona import box
from quarters import STEEL, TRIM, BOARD, CAST, TIN, SILL, IVORY, DARK, bar
from gables import access_door, shutter
from waysides import STAIN, FRAME
from lettershop import LETTERS, contours

WALL=rgb('aba08e')
ROOF=rgb('847869')
PIPE=rgb('302a28')
BLUE=rgb('0e438e')
YELLOW=rgb('ffbf05')
SIGN=rgb('be160e')


def hatch(m,at,near):
    dark=rgb('211e1b')
    for y in (.236,-.115):
        p=at+Y*y
        box(m,p,(.263,.324,.031),DARK,STEEL)
        m.plate(p+.016*Z,X*.12,Y*.149,IVORY,STEEL)
        m.plate(p+.017*Z,X*.111,Y*.14,dark,STEEL)
        if not near:continue
        w=p+.019*Z
        z=w+.089*Y
        m.tube([z,z+Z*.004],.023,IVORY,STEEL,9,True)
        if y>0:
            # Access figure in the upper panel.
            m.tube([w+Y*.052,w-.046*X-.008*Y,w+.037*X-.016*Y,w+.074*X-.068*Y],
                   .012,IVORY,STEEL,5)
            ring=[w+X*(.06*cos(.87+i*.44)-.021)+Y*(.06*sin(.87+i*.44)-.045) for i in range(12)]
            m.tube(ring,.011,IVORY,STEEL,5)
        else:
            box(m,w+Y*.012,(.056,.094,.006),IVORY,STEEL)
            for s in [-1,1]:
                box(m,w+X*s*.017-Y*.062,(.021,.101,.005),IVORY,STEEL)
                m.tube([w+Y*.052+X*s*.027,w-Y*.027+X*s*.053],.009,IVORY,STEEL,5)


def vault(near):
    m=Model()
    # A shallow recessed porch. Roof rises 24 cm per metre of run.
    ridge=2.766
    eave=ridge-2.33*.243
    box(m,-Y*.173+Z*.177,(4.96,.337,4.09),rgb('c9c0b3'),CAST)
    box(m,Y*(eave-.084)*.5-Z*.314,(4.61,eave+.084,2.595),WALL,CAST)
    for k in (-1,1):
        side=X*k
        box(m,side*2.24+Y*eave*.5+Z*1.338,(.136,eave,.764),WALL,CAST)
        access_door(m,X*(k*1.467)+Z*.984,X,Z,.986,2.094,near)
        hatch(m,X*(k*.539)+Z*1.016+Y*1.272,near)
        if near:
            for j in range(7):
                box(m,X*(k*1.467)+Y*(.315+.023*j)+Z*1.081,(.568,.014,.009),PIPE,STEEL)
        for z in (-.827,.537):
            shutter(m,side*2.305+Y*1.856+Z*z,-Z*k,side,.781,.254,near)
        # Triangular end above the two steel doors, cast canopy, flashing and skylights.
        m.quad([Z*k*1.624-X*2.31+Y*eave,Z*k*1.624+X*2.31+Y*eave,
                Z*k*1.624+X*.001+Y*ridge,Z*k*1.624-X*.001+Y*ridge],Z*k,WALL,CAST)
        from_top=side-Y*.243
        up=norm(Y+side*.243)
        top=Y*ridge
        toe=top+from_top*2.694
        m.beam(top,toe,3.991,.133,ROOF,CAST,guide=Z,chamfer=.022)
        m.beam(toe-Z*2.,toe+Z*2.,.074,.127,ROOF*.92,STEEL,guide=X)
        for z in (-1.993,1.993):
            m.beam(top+Z*z,toe+Z*z,.06,.126,ROOF*1.09,CAST,guide=Z)
        p=top+from_top*1.281+Z*.297+up*.085
        m.plate(p,from_top*.598,Z*(-.504*k),TIN,TRIM)
        m.plate(p+.012*up,from_top*.546,Z*(-.458*k),rgb('a3b1b2'),TRIM)
        # Paired vents. Black ducts with a lighter screen and a metal rain cap.
        a=side*1.762-Z*1.327
        seg=16 if near else 8
        m.tube([a+Y*h for h in [2.11,3.139,3.162]],[.168,.168,.182],PIPE,STEEL,seg,True)
        m.tube([a+Y*3.16,a+Y*3.47],.153,rgb('666560'),STEEL,seg,True)
        for j in range(4):
            p=a+X*.158*cos(j*pi*.5)+Z*.158*sin(j*pi*.5)
            m.tube([p+Y*3.154,p+Y*3.48],.015,PIPE,STEEL,5)
        m.tube([a+Y*h for h in [3.46,3.487,3.537]],[.214,.214,.102],PIPE,TRIM,seg,True)
    return m.output()


def type_line(m,o,text,w,h):
    # Enamel sign. Build white strokes on the plate at their actual size.
    step=w/(len(text)*1.31-.31)
    for i,ch in enumerate(text):
        for path in contours(LETTERS[ch]):
            path=list(path)
            pts=[o+X*(step*(i*1.31+pt.real*.1)-w*.5)+Y*(.5-pt.imag/14)*h for pt in path]
            for a,b in zip(pts,pts[1:]):
                d=b-a
                t=X*d[1]-Y*d[0]
                if abs(d[0])+abs(d[1])>.00003:
                    m.plate((a+b)*.5,d*.551,norm(-t)*h*.078,IVORY,STEEL)


def phone(near):
    m=Model()
    seg=14 if near else 7
    box(m,-Y*.084,(.369,.238,.382),WALL,CAST)
    m.tube([Y*y for y in [-.08,.141,.169,2.759]],[.096,.096,.061,.061],BLUE,STEEL,seg,True)
    case=Y*1.115+.137*Z
    box(m,case,(.357,.504,.175),YELLOW,STEEL)
    box(m,case+Z*.108,(.313,.443,.066),YELLOW*.914,STEEL)
    box(m,case+Z*.144,(.291,.412,.012),YELLOW*1.136,STEEL)
    box(m,case+Y*.252,(.389,.03,.212),YELLOW*1.02,STEEL)
    if near:
        box(m,case+.163*X+.132*Z,(.025,.147,.042),PIPE,TRIM)
        for y in [-.171,.168]:
            a=case-.156*X+Y*y+.137*Z
            m.tube([a-.037*Y,a+.037*Y],.011,TIN,TRIM,7,True)
    sign=Y*2.366+.098*Z
    box(m,sign,(.336,.467,.046),SIGN,STEEL)
    p=sign+.024*Z
    # Curved white receiver and the arrow down toward the yellow box.
    grip=[p+Y*(.101+.075*sin(a))+X*(.047-.078*cos(a)) for a in [-1.23,-1.,-.689,-.312,.0,.332,.711,1.041,1.21]]
    m.tube(grip,[.019,.019,.012,.011,.01,.011,.012,.019,.019],IVORY,STEEL,6,True)
    m.plate(p-Y*.136,X*.022,Y*.029,IVORY,STEEL)
    m.quad([p-Y*.143-X*.063,p-Y*.194-X*.001,p-Y*.194+X*.001,p-Y*.143+X*.063],Z,IVORY,STEEL)
    if near:
        type_line(m,p+.002*Z-.008*Y,'EMERGENCY',.283,.042)
        type_line(m,p+.002*Z-.071*Y,'PHONE',.214,.047)
    m.tube([Y*2.74,Y*2.967],.049,FRAME,STEEL,seg,True)
    m.tube([Y*2.962,Y*3.125,Y*3.143],[.03,.021,.005],IVORY,TRIM,seg,True)
    a=norm(Y+.589*Z)
    t=norm(Z-.589*Y)
    b=Y*2.831
    m.plate(b,X*.296,t*.182,FRAME,STEEL)
    m.plate(b+.012*a,-X*.296,t*.182,TIN,TRIM)
    for k in range(8):
        m.plate(b+.014*a+X*(k-3.5)*.068,-X*.032,t*.16,rgb('172c49'),TRIM)
    return m.output()


def display(m,near,p,x,y,w,h,swatch,rect):
    # Corners on the public-domain NPS photographs, clockwise from
    # lower left on the exposed face. All frames, timbers, screws,
    # thickness and structure are geometry, even in the reverse view.
    ox,oy=swatch
    uv=[((ox+sx)/1440.,(oy+sy)/1920.) for sx,sy in rect]
    def rim(t,i,j):
        return [(1-t)*a+t*b for a,b in zip(uv[i],uv[j])]
    def at(s,t):
        return [(1-s)*a+s*b for a,b in zip(rim(t,0,3),rim(t,1,2))]
    count=7 if near else 2
    for j in range(count):
        a,b=j/count,(j+1)/count
        m.plate(p+y*h*(a+b-1)*.5,x*w*.5,y*(h*.5/count),IVORY,.852,
                [at(0,a),at(1,a),at(1,b),at(0,b)])


def board(near):
    """Two posts below a wide board. The desert sun only hits its back in the morning."""
    m=Model()
    for s in (-1,1):
        x=X*(.804*s)
        box(m,x+Y*.908,(.138,2.41,.146),STAIN,BOARD)
        box(m,x+Y*2.105,(.139,.032,.147),STAIN*.81,BOARD)
        if near:
            box(m,x-Y*.018,(.151,.161,.155),FRAME,TRIM)
            for h in [1.18,1.967]:
                p=x+Y*h-.073*Z
                m.tube([p,p-.008*Z],.018,DARK,TRIM,8,True)
                m.tube([p-.009*Z,p-.015*Z],.009,TIN,TRIM,6,True)
    for i in range(5):
        p=Y*(1.207+.194*i)+.101*Z
        box(m,p,(2.113,.193,.063),STAIN*(.82+.07*(i%3)),BOARD)
    # The 2020 page layout, down to the three red symbols.
    display(m,near,Y*1.595+.134*Z,X,Y,2.113,.973,(0,1360),
            [(29,527),(1073,483),(1071,30),(27,26)])
    if near:
        for i in (-1,1):
            for j in (-1,1):
                p=.98*X*i+Y*(1.595+j*.425)+.134*Z
                m.tube([p,p+.008*Z],[.017,.012],TIN*.67,TRIM,8,True)
    return m.output()


def valley_map(near):
    """Three-post shelter with a low four-sided cap and two return boards."""
    m=Model()
    wood=rgb('a27648')
    cap=rgb('865939')
    for x,z in [(-.512,.51),(.512,.51),(.512,-.51)]:
        q=x*X+z*Z
        box(m,q+Y*.927,(.139,2.238,.142),wood,BOARD)
        box(m,q-.041*Y,(.162,.179,.162),TIN*.69,TRIM)
        if near:
            for n in [X,Z]:
                for y in [.36,1.85]:
                    a=q+Y*y+n*.069
                    m.tube([a,a+n*.011],[.023,.021],TIN*.76,TRIM,8,True)
                    m.tube([a+n*.011,a+n*.019],.013,TIN,STEEL,6,True)
    for axis,out,flip in [(X,Z,1),(-Z,X,-1)]:
        c=Y*1.222+out*.51
        box(m,c,(1.023 if flip>0 else .118,1.466,.118 if flip>0 else 1.023),FRAME,BOARD)
        p=c+out*.081
        display(m,near,p,axis,Y,.962,1.376,(1008,32),
                [(27,483),(335,501),(322,24),(21,35)])
        for s in (-1,1):
            q=p+axis*s*.492
            m.beam(q-.703*Y,q+.703*Y,.026,.038,cap,BOARD,guide=axis)
            q=p+Y*s*.697
            m.beam(q-axis*.492,q+axis*.492,.027,.037,cap,BOARD,guide=Y)
            if near:
                for h in [.51,-.59,.11]:
                    q=p+s*axis*.49+Y*h+out*.018
                    m.tube([q,q+.005*out],.007,TIN,STEEL,6,True)
    # Leave daylight through the underside. Individual courses of
    # shakes lap toward the eaves, meeting at four raised hip boards.
    apex=Y*2.586
    for axis,out,half,run in [(X,Z,1.403,1.292),(-Z,X,1.292,1.403),
                              (-X,-Z,1.403,1.292),(Z,-X,1.292,1.403)]:
        end=out*run+Y*2.186
        edge=axis*half
        rail=end-out*.161-.098*Y
        m.beam(rail-edge*.946,rail+edge*.946,.147,.105,wood,BOARD,guide=Y)
        m.beam(end-edge,end+edge,.091,.081,wood*.936,BOARD,guide=Y)
        m.beam(apex,end+edge,.059,.064,cap,BOARD,guide=axis)
        m.beam(apex-Y*.078,end+edge-Y*.116,.112,.109,wood,BOARD,guide=axis)
        n=norm(run*Y+.4*out)
        m.quad([apex,apex,end+edge,end-edge],-n,cap*.84,BOARD)
        steps=6 if near else 2
        for j in range(steps):
            high=j/steps
            low=(j+1)/steps
            count=max(1,2*j+1) if near else 1
            for k in range(count):
                u=2*k/count-1
                v=2*(k+1)/count-1
                def at(t,a):
                    return apex*(1-t)+(end+edge*a)*t+n*(.029 if t==low else .004)
                pts=[at(low,u),at(low,v),at(high,v),at(high,u)]
                c=cap*(.98+.146*sin(j*7+k*4.61)+.092*cos(k*1.18+j))
                m.quad(pts,n,c,BOARD)
                m.quad([pts[0]-n*.028,pts[1]-n*.028,pts[1],pts[0]],out,c*.72,BOARD)
    box(m,apex,(.09,.058,.09),cap,BOARD)
    return m.output()


def build(lib):
    for key,fn in [('stationVault',vault),('stationPhone',phone),
                   ('stationNotices',board),('stationRock',valley_map)]:
        lib.add(key,56,[fn(near) for near in [True,False]])

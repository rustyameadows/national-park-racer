"""Temporary race kit, modelled after art/key-art/finish-gate.png and
bunting.png. All placements have layer 1. The park stays quiet in Explore.
The mesh is authored in physical metres. The checker band is shaded on
the graded road itself using the same two timing marks as the simulation.
"""
from desert_shop import *
from desert_lines import at,rights
import random

GOLD='e5af52'
BRASS='b27835'
TRIM='cd7841'
LIGHT='e29b65'
SPRUCE='78381d'
CYPRESS='254d3d'
GREEN='224130'
APRICOT='dc6331'
CLOTH=.647
CHECK='251f1c'
TEAL='287e7c'
BONE='fff0be'
BARK='974121'
ROPE='c99961'
HARDWARE='4b3931'
PALETTE=['e16138','eda037','63803b','ce4923','f2d796','388c8b','cc6933']

def graphics(sheet):
    # Cream lettering recessed into a curved, matt green fascia.
    sheet.new('parkway',1590,225,'#274a36','#ffedbb')
    r=random.Random(728)
    for _ in range(133):
        x,y=r.randrange(1590),r.randrange(225)
        sheet.line([(x,y),(x+r.randrange(21,182),y+r.uniform(-3,3))],r.uniform(.7,2.6),r.choice(['#2e533f','#254633','#38553d','#254638']))
    sheet.font('PARKBOUND',790,124,1408,127,.301,6.46,'#172e25')
    sheet.font('PARKBOUND',796,117,1408,127,.285,6.46,'#bb9c61')
    sheet.font('PARKBOUND',796,112,1408,127,.272,6.46,'#ffe9ad')
    sheet.done()
    for key,word in [('depart','START'),('arrive','FINISH')]:
        sheet.new(key,518,128,'#82361a','#ffedbb','#d0844d',7,13,4)
        sheet.font(word,260,66,375,56,.192,7.53)
        sheet.done()
    for k in range(2):
        sheet.new('switch'+str(k),632,316,'#d09b6f','#a62f14')
        for y in range(3):
            a=y*106
            sheet.polygon([(1,a),(632,a),(632,a+101),(0,a+103)],['#eac792','#f2d6a1','#e6c18e'][y])
        for x in [89,251,413]:
            x-=36
            p=[(x,24),(x+87,24),(x+184,158),(x+87,293),(x,293),(x+95,158)]
            if not k:p=[(632-u,w)for u,w in p]
            sheet.polygon(p)
        for _ in range(134):
            x,y=r.randrange(621),r.randrange(316)
            sheet.line([(x,y),(x+r.randrange(4,41),y+r.uniform(-.34,.78))],r.uniform(.47,1.39),'#c99162')
        sheet.done()

def pennant(m,a,b,length,tone,mark=0):
    """The top edge is sewn to the same curve as the cord. UV.y is
    distance from the hoist, so a coat of stitches moves with the felt."""
    mid=(a+b)*.5
    def point(x,y,lift=.0):
        return a+(b-a)*(.5+(x-.5)*(1.-y))+Y*(-length*y)+X*(.072*y*y)+Z*(.083*y*y+.043*y*sin(x*5.+.1)+lift)
    n=5 if m.close else 3 if m.detail else 2
    for k in range(n):
        y=k/n;t=(k+1)/n
        p=[point(0.,t),point(1.,t),point(1.,y),point(0.,y)]
        normal=norm(cross(p[2]-p[0],p[3]-p[0]))
        m.quad(p,normal,rgb(tone),CLOTH,[(0,t),(1,t),(1,y),(0,y)])
    if m.close:
        for f in [.135,.858]:
            base=point(f,0.)
            m.pipe(base-Y*.048,base+Y*.033,.019,APRICOT if f<.4 else TEAL,WOOD,6)
        # Tiny offset blanket stitches. Both rows use matching UVs.
        for edge in [0.,1.]:
            for t in np.arange(.083,.848,.128):
                s=.073/(1.-t)
                a0=edge+(1.-2.*edge)*s
                p=[point(edge,t+.021,.007),point(a0,t+.023,.007),
                   point(a0,t,.007),point(edge,t,.007)]
                m.quad(p,Z,rgb(BONE),CLOTH,[(edge,t+.021),(a0,t+.023),(a0,t),(edge,t)])
    if m.detail and mark%3==1:
        for i in range(4):
            for j in range(3):
                t=.086+.111*j
                x=.214+i*.132
                p=[point(x,t+.112,.004),point(x+.135,t+.112,.004),point(x+.135,t,.004),point(x,t,.004)]
                m.quad(p,Z,rgb(CHECK if (i+j)%2 else BONE),CLOTH,[(x,t+.112),(x+.135,t+.112),(x+.135,t),(x,t)])
    if m.detail and mark%3==2:
        for j in range(3):
            top=.06+.083*j
            w=.136+.111*j
            p=[point(.5-w,top+.19,.004+.004*j),point(.5+w,top+.19,.004+.004*j),point(.50,top,.004+.004*j)]
            i=len(m.p)
            for pt,uv in zip(p,[(.5-w,top+.19),(.5+w,top+.19),(.5,top)]):m.point(pt,Z,rgb(GREEN),CLOTH,uv)
            m.f.append([i,i+1,i+2])

def cord(m,a,b,sag,count=6):
    def p(u):
        return a+(b-a)*u-Y*(4.*u*(1.-u)*sag)
    for step in range(count):
        t=step/count;f=t+1./count
        q=p(t);r=p(f)
        m.pipe(q,r,.023,ROPE,WOOD,6,False)
        pennant(m,.928*q+.072*r,q*.08+r*.92,.51+.057*sin(5.1*step),PALETTE[step%7],step%3)

def checked(m,seat,direction,w=.644):
    rows,cols=4,6
    m.pipe(seat-Y*.763,seat+Y*.09,.026,BRASS,STEEL,7)
    m.knob(seat+Y*.116,.057,GOLD)
    def point(t,f):
        return seat+X*(w*direction*t)-Y*(w*.636*f-.107*t*sin(4.*t+.2))+Z*(.112*t*cos(t*3.35))
    for i in range(cols):
        for j in range(rows):
            a=i/cols;b=(i+1)/cols
            u=j/rows;v0=(j+1)/rows
            pp=[point(a,v0),point(b,v0),point(b,u),point(a,u)]
            nn=norm(cross(pp[1]-pp[0],pp[3]-pp[0]))*direction
            m.quad(pp,nn,rgb(CHECK if (i+j)%2 else PARCHMENT),CLOTH,[(v0,a),(v0,b),(u,b),(u,a)])

def lantern(m,q):
    m.span(q+Y*.372-Z*.232,q+Y*.372+Z*.04,.051,.048,BRASS)
    if m.close:
        hoop=[q+Y*.143+.234*(X*cos(t)+Y*sin(t))for t in np.linspace(0.,pi,10)]
        m.tube(hoop,[.021]*len(hoop),rgb(BRASS),STEEL,6)
    for j,(y,r,h,c) in enumerate([(-.244,.178,.118,BRASS),(-.305,.193,.038,GOLD),(-.156,.146,.061,BRASS),
                                  (.135,.163,.049,GOLD),(.188,.126,.071,BRASS),(.241,.088,.029,GOLD)]):
        p=q+Y*y
        m.pipe(p,p+Y*h,r,c,STEEL,12)
    m.oval(q,[.129,.208,.129],rgb('ffbe59'),.932,sides=10,segments=6)
    if m.detail:
        for s in [-1,1]:
            a=q+X*(s*.172)
            m.pipe(a-Y*.211,a+Y*.169,.017,BRASS,STEEL,6)
            m.pipe(a-Y*.113+Z*.105,a-X*s*.324+Y*.136+Z*.105,.01,GOLD,STEEL,4)

def post(m,s):
    base=X*5.211*s
    # Hewn side posts with cut bevels, iron shoes and a brass head.
    y=[-2.8,.097,.86,2.25,4.7,5.79,6.26,6.39]
    widths=[.486,.534,.522,.508,.504,.534,.499,.377]
    m.tube([base+Y*h for h in y],widths,rgb(BARK),WOOD,14 if m.detail else 8,True)
    for h,w,r,t in [(.517,.322,.552,HARDWARE),(.484,.051,.567,BRASS),(.82,.052,.558,BRASS)]:
        m.pipe(base+Y*h,base+Y*(h+w),r,t,STEEL,14 if m.detail else 8)
    if m.close:
        for a in range(10):
            angle=a*.628+.1
            n=face(angle)
            o=base+n*.556+Y*.694
            m.pipe(o,o+n*.047,.045,GOLD,STEEL,6)
        # A few irregular splits and narrow golden fibres on the sapwood.
        for i in range(12):
            t=i*2.398
            d=face(t);o=base+Y*(1.283+3.61*abs(sin(i*1.273)))+d*.501
            m.span(o,o+.63*Y,.019,.019,SPRUCE if i%2 else TRIM,WOOD,edge=0.)
    peg=base+Y*5.516
    m.pipe(peg+Z*.451,peg+Z*.721,.169,BRASS,STEEL,6)
    m.pipe(peg+Z*.71,peg+Z*.818,.208,GOLD,STEEL,6)
    lantern(m,base+Y*4.539+Z*.729)
    for b in [0.,1.34]:
        j=base+v(-.071*s,0.,b+.238)
        m.span(j-Y*.843,j+Y*1.227,.179,.208,TRIM,WOOD)
        m.pipe(j+Y*1.216,j+Y*1.272,.149,LIGHT,WOOD,7)
    for h in [.42,1.055]:
        a=base+v(-.234*s,h,.047)
        m.span(a,a+Z*1.731,.215,.154,TRIM,WOOD)
        if m.close:m.pipe(a+Z*1.73,a+Z*1.75,.046,GOLD,STEEL,6)
    checked(m,base+v(-.092*s,1.936,1.48),-s,.533)
    if m.detail:
        c=base+v(0.,3.36,.54)
        for j in [1.,-1.]:
            pt=c+Y*.14*j+X*.398*s
            m.span(pt,c-X*.362*s,.051,.054,TRIM,WOOD)
        m.tri(c+X*.384*s+Y*.132,c+X*.384*s-Y*.132,c-X*.341*s,APRICOT)
        a=c-Y*.624
        m.pipe(a,a+Z*.064,.144,TEAL if s<0 else GOLD,ENAMEL,7)
        m.pipe(a+Z*.064,a+Z*.082,.078,BONE,ENAMEL,7)


def arch(m,start):
    for sign in [-1,1]:post(m,sign)
    # Carved lintel. A single bowed log under a laminated fascia.
    def ridge(t):return 6.169-.0241*t*t
    u=np.linspace(-6.412,6.412,22 if m.detail else 10)
    spans=[v(a,ridge(a),0.)for a in u]
    m.tube(spans,[.529+.044*cos(a*1.189)for a in u],rgb('a9502b'),WOOD,14 if m.detail else 9,True)
    for sign in [-1,1]:
        q=v(sign*6.412,ridge(6.412),0.)
        n=norm(X*sign-Y*.295)
        m.pipe(q-n*.016,q+n*.047,.469,LIGHT,WOOD,12)
        if m.close:
            for i in range(7):
                m.pipe(q+n*(.047+i*.005),q+n*(.052+i*.005),.427-i*.061,TRIM if i%2==0 else LIGHT,WOOD,14)
    count=16 if m.detail else 6
    for j in range(count):
        x=-3.142+6.284*j/count;w=6.284/count
        a,b=v(x,ridge(x),.493),v(x+w,ridge(x+w),.493)
        m.span(a-X*.025,b+X*.025,1.231,.207,BARK,WOOD,edge=.03)
        for side in [-1,1]:
            m.span(a+Y*.551*side+Z*.13-X*.019,b+Y*.551*side+Z*.13+X*.019,.132,.119,TRIM,WOOD)
        m.art('parkway',(a+b)*.5+Z*.126,(b-a)*.501,Y*.489,
                   [(j/count,1),((j+1)/count,1),((j+1)/count,0),(j/count,0)])
    for side in [-1,1]:
        q=v(side*3.124,ridge(3.124),.615)
        m.span(q-Y*.598,q+Y*.598,.117,.162,TRIM,WOOD)
        for y in [-.467,.467]:
            p=q+Y*y
            m.pipe(p+Z*.036,p+Z*.199,.077,GOLD,STEEL,6)
        bell=q+Y*.633-Z*.497-X*side*.69
        m.pipe(bell,bell+Y*.391,.034,BRASS)
        m.pipe(bell+.17*Y,bell+.213*Y,.164,BRASS)
        m.oval(bell+.238*Y,[.111,.096,.111],rgb(GOLD),STEEL)
        cord(m,v(side*4.859,5.278,.048),v(side*1.199,5.673,.021),.451,7)
    base=v(0.,5.273,.236)
    m.box(base,X*1.268,Y*.352,Z*.132,SPRUCE,WOOD)
    m.panel('depart' if start else 'arrive',base+Z*.182,X*1.213,Y*.298,.042,BARK,WOOD)
    for s in [-1,1]:
        q=base+X*1.064*s
        m.pipe(q+Y*.305,q+Y*.665,.028,GOLD)
        m.knob(q+Y*.218+Z*.195,.05,GOLD)
    # Segmented sunrise and a separate jagged mountain inlay, each
    # with the thickness of a small cut block.
    o=v(0.,6.644,.155)
    for j in range(12):
        a=pi*j/12.;b=a+pi/12.-.012
        l=X*cos(a)+Y*sin(a);r=X*cos(b)+Y*sin(b)
        off=Z*.154
        m.face(o+l*.517+off,o+l*.863+off,o+r*.863+off,o+r*.517+off,APRICOT if j%3 else 'ef8644',WOOD)
        m.face(o+l*.863+off,o+l*.863-off,o+r*.863-off,o+r*.863+off,SPRUCE,WOOD)
        m.tri(o+off,o+l*.531+off,o+r*.531+off,GOLD if j%2 else 'ffce66')
    for j,x in enumerate([-1.878,-1.167,-.674,0.,.797,1.199,1.757]):
        a=v(x,6.691-.021*x*x,.349+j*.009)
        l=a-X*.504;r=a+X*.504;p=a+Y*(.189 if j%3 else .296)
        m.tri(l,r,p,CYPRESS if j%2 else GREEN,WOOD)
        m.tri(l,(l+r)*.5,p,'3c6647',WOOD)

def frame(r,d):
    c=r.course
    t=r.start+d
    x,z=at(c.p,t)
    dx,dz=at(c.p,t+1.47)-at(c.p,t-1.47)
    return v(x,np.interp(t,c.d,c.h)-r.s.h,z),atan2(dx,-dz)

def gates(shop):
    r=shop.itinerary
    for i,label in enumerate(['start','finish']):
        name=label+'Arch'
        shop.model(name,[46,151,724],lambda m:arch(m,i==0))
        anchor,yaw=frame(r,[0.,r.length][i])
        shade=[[s*5.21,z,.67+1.05*(z<.1),.71,0]for s in [-1,1]for z in [0.,1.4]]
        shop.snap(name,anchor,yaw,shade=shade,layer=1)



def stripe(m,q,r,c):
    m.pipe(q-Y*.06,q+Y*.06,r,c,ENAMEL,8 if m.detail else 5)

def peg(m,o,h,r=.062):
    m.pipe(o-Y*1.57,o+Y*h,r,BARK,WOOD,8 if m.detail else 5)
    if m.detail:
        m.pipe(o+Y*h,o+Y*(h+.036),r*.96,LIGHT,WOOD,8)
        for a in [.15,.39]:stripe(m,o+Y*a,1.037*r,BONE)
    if m.close:
        m.pipe(o+Y*.053,o+Y*.087,r*1.14,BRASS,STEEL,8)
        m.pipe(o+Y*.097,o+Y*.117,r*1.14,BRASS,STEEL,8)

def corner(m,side):
    for s in [-1,1]:
        o=X*s*.742
        peg(m,o,2.019,.091)
        if m.close:m.span(o+Y*.723,o+Y*1.294-Z*.401,.072,.112,TRIM,WOOD)
    # Tongue and groove boards, a little twist at one end.
    o=Y*1.563+Z*.126
    for j in range(3):
        v=o+Y*(j-1)*.392
        m.box(v,X*(1.197+.012*j),Y*.192,Z*.092,TRIM if j!=1 else BARK,WOOD)
        m.art('switch'+str(side),v+Z*.094,X*1.181,Y*.187,
              [(0.,1.-j/3.),(1.,1.-j/3.),(1.,(2-j)/3.),(0.,(2-j)/3.)])
        if m.detail:
            for s in [-1,1]:
                a=v+X*1.125*s+Z*.093
                m.pipe(a,a+.047*Z,.04,BRASS,STEEL,6)
    if m.close:
        for i in range(2):
            a=o-Y*.575+Z*.097+X*(i-.5)*1.92
            m.tri(a,a+Y*(.38-.226*i),a+X*.034,SPRUCE)

def ribbon(m,sign,high):
    """Two-colour, peak-cut camp colours on both sides of an open traverse."""
    h=3.18 if high else 1.943
    r=.068 if high else .056
    peg(m,O,h,r)
    pole=Y*(h+.051)
    if m.detail:
        for a in [.243,.884]:
            stripe(m,pole-Y*a,1.17*r,BRASS)
    if m.close:m.knob(pole,.092,GOLD)
    w=1.376 if high else 1.067
    a=APRICOT if sign==1 else TEAL
    def point(s,u):
        # Pole end straight, free end flicked upwards.
        return Y*(h-.126-.738*u-.23*s+.502*s*s)+X*sign*(.02+w*(1.-.18*(1.-abs(2.*u-1.)))*s)+Z*(.187*sin(s*5.4+.48*u)*s)
    for i in range(5):
        for k in range(2):
            u=k*.5;e=u+.5
            s=i*.2;t=s+.2
            tone=GOLD if i==1 else BONE if i==2 else a
            p=[point(s,e),point(t,e),point(t,u),point(s,u)]
            m.quad(p,Z,rgb(tone),CLOTH,[(e,s),(e,t),(u,t),(u,s)])
    if high:
        checked(m,Y*(h-1.136),sign,.826)
    elif m.detail:
        c=Y*.755
        m.pipe(c-Y*.159,c+Y*.171,.066,a,ENAMEL,7)

def party(m):
    a=v(-2.133,1.984,.063);b=v(2.133,2.036,-.046)
    for p in [a,b]:
        peg(m,p*([1,0,1]),p[1]+.146)
        if m.detail:stripe(m,p,.082,ROPE)
        if m.close:
            for k in range(4):
                q=p+Y*(.06-.032*k)
                m.pipe(q,q+.026*Y,.098,ROPE,WOOD,8)
    cord(m,a,b,.354,7)

def route_events(r):
    """Ordered stations on the timed part only. Look far enough ahead
    to expose an impending hook from a blind, convex approach. Don't
    try to sign the little survey jogs or point through the return line."""
    c=r.course
    def sample(t):
        return np.stack([np.interp(t+r.start,c.d,a)for a in c.p.T],axis=-1)
    def bearing(t):
        q=sample(t+5.)-sample(t-5.)
        return np.arctan2(q[...,0],-q[...,1])
    def turn_by(t):
        a=bearing(t+19.)-bearing(t-19.)
        return np.arctan2(np.sin(a),np.cos(a))
    def knots():
        # A small advance board on extreme corners. Keep left/right pairs
        # on the correct side even when the next corner follows quite close.
        t=np.arange(18.,r.length-17.,1.4)
        a=turn_by(t)
        seen=[]
        for i in np.argsort(-np.abs(a)):
            if abs(a[i])<.308:break
            cycle=1 if a[i]>0. else -1
            d=t[i]
            if any(abs(d-j)<(31 if s==cycle else 17)for j,s in seen):continue
            seen.append((d,cycle))
            yield d,cycle
            if abs(a[i])>1.048:
                yield d-12.,cycle
                seen.append((d-12.,cycle))
    busy={-1:[],1:[]}
    events=[]
    def schedule(d,s,what,clear):
        if d<9. or d>r.length-9.:return
        if any(abs(d-x)<max(space,clear)for x,space in busy[s]):return
        busy[s].append((d,clear))
        events.append((d,s,what))
    for d,s in knots():schedule(d,-s,'turn',8.)
    for s in [-1,1]:
        for d in [11.,18.,25.,r.length-11.,r.length-18.,r.length-25.]:
            schedule(d,s,'cord',6.)
    for d,name in r.sections[1:]:
        for s in [-1,1]:
            schedule(d,s,'high',7.)
            for j in [-13.,-6.,6.,13.]:
                if abs(turn_by(d+j))<.6:schedule(d+j,s,'cord',5.6)
    d=36.
    while d<r.length-28.:
        if r.s.code=='ARTD':space=116.
        elif r.s.code=='AMBO':space=86. if d<1390 else 33.
        else:space=56. if d<737 else 27.
        bend=min(1.,abs(turn_by(d+4.))/.96)
        space*=1.-.469*bend
        for s in [-1,1]:
            schedule(d,s,'high' if (d%191<space or d>r.length-130)else 'low',10.)
        d+=space
    return sorted(events)

def markers(shop):
    r=shop.itinerary
    for k in [0,1]:
        shop.model('turn'+str(k),[36,103,224],lambda m:corner(m,k))
        for style in ['high','low']:
            shop.model(style+str(k),[34,84,231],lambda m:ribbon(m,k*2-1,style=='high'))
    shop.model('cord',[32,89,178],party)
    for d,s,what in route_events(r):
        o,yaw=frame(r,d)
        inside=4.34 if r.s.code=='AMBO' else 4.57
        d0=inside if what!='turn' else inside+.507
        o=o+turn(yaw)@X*(s*d0)
        if what=='cord':
            facing=yaw+s*1.473
            label='cord'
            contact=[[-2.13,0,.446,.53,0],[2.13,0,.446,.53,0]]
        elif what=='turn':
            # Sign faces the last straight. Positive change of heading is a
            # right turn. Its board stands on the LEFT of the stage.
            p=frame(r,d-16.)[0]
            facing=direction(p-o)
            label='turn'+str(int(s<0))
            contact=[[x,0,.59,.63,0]for x in [-.74,.74]]
        else:
            facing=yaw
            label=what+str(int(s>0))
            contact=[[0,0,.436,.59,0]]
        shop.snap(label,o,facing,shade=contact,layer=1)

def build(shop):
    graphics(shop.sheet)
    gates(shop)
    markers(shop)

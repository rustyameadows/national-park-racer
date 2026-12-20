"""Colorado Desert. Branch rhythms and silhouettes are shared by every LOD."""
import random
from math import cos, sin, pi
from craft import Model, O, face, norm, X, Y, Z, rgb
from canopy import card

def ocotillo(seed,lod):
    m=Model()
    base=rgb('5e4731')
    leaf=rgb('808237')
    bloom=rgb('dd3819')
    r=random.Random(613+seed*113)
    for j in range(17):
        # Long unbranched thorny canes curve away from a very small base.
        angle=j*2.39996+r.uniform(-.29,.27)
        q=face(angle)
        b=face(angle+pi*.5)
        t=r.uniform(.21,1.32) if j>1 else .12
        extent=r.uniform(2.25,3.49)-.52*t
        drift=r.uniform(-.23,.26)
        red=r.random()<.71
        def along(s):
            return Y*(-.13+s*extent)+q*(.08+t*s*(1.43-.43*s)) + b*(drift*s*s+.04*sin(s*7+angle))
        if lod==2 and j>9:continue
        if lod==1 and j%4==3:continue
        # Short spine rings diminish near the growing tips.
        a=random.Random(571*seed+37*j)
        seg=[9,5,3][lod]
        m.tube([along(n/seg)for n in range(seg+1)],
               [(.037+.006*lod)*(1.-.69*n/seg) for n in range(seg+1)],base*.73+leaf*.31,.091,6-lod)
        if lod<2:
            count=[32,11][lod]
            for k in range(1,count+1):
                t0=k/count
                theta=k*2.399+angle
                u=face(theta);v=face(theta+1.57)
                pt=along(t0)
                lob=pt+u*a.uniform(.045,.071)+Y*a.uniform(.036,.078)
                w=v*(.014+.014*lod)
                m.quad([pt-w,pt+w,lob+.47*w,lob-.47*w],norm(v*.31+Y*.54-u),leaf*a.uniform(.7,1.18),.482)
                if lod==0 and k%2:
                    m.tube([pt,pt-u*.067-Y*.024],[.005,.0002],rgb('d8b48a'),.06,3)
        if red:
            pt=along(1.)
            top=pt+norm(Y+q*(.25+.39*t))*(.19+.041*t)
            m.tube([pt,(pt+top)*.5,top],[.012,.041+.007*lod,.009],bloom,.524,max(4,6-lod))
            if lod==0:
                for n in range(6):
                    p=pt+(top-pt)*(.17+n*.133)
                    e=p+face(angle+n*2.399)*.062+Y*.062
                    m.tube([p,e],[.008,.019],bloom*a.uniform(.96,1.4),.612,4,True)
    return m.output()

def larrea(lod):
    # Creosote. Old silver stems lean out from the sandy crown, dividing
    # into light, open fans of fine dark leaflets. Let the sand show through.
    m=Model()
    stem=rgb('877260')
    leaf=rgb('81823b')
    for i in range(14):
        r=random.Random(3471+151*i)
        a=i*2.399+r.uniform(-.39,.39)
        v=face(a)
        t=face(a+pi*.5)
        width=r.uniform(.31,1.08) if i%4 else .28
        h=r.uniform(1.27,1.56)-.394*width
        heel=v*.147-Y*.206
        joint=v*width*.532+Y*(h*.42)
        tip=v*width+Y*h+t*r.uniform(-.25,.18)
        if lod==2 and i%3==0:
            m.tube([heel,joint,tip],[.028,.016,.006],stem,.091,3)
        if not lod or lod==1 and i%2:
            m.tube([heel,.35*joint+Y*.086,joint,tip],[.025,.018,.012,.001],stem*r.uniform(.79,1.35),.091,5-lod)
        for k in range((4,3,1)[lod]):
            u=face(a+2.171*k)
            b=.32+(.65 if k==0 else r.random()*.61)
            q=joint*(1.-b)+tip*b
            p=q+u*r.uniform(.087,.28)+Y*.105
            if not lod:m.tube([q,p,p+u*.11+Y*.15],[.008,.005,.0011],stem,.117,4)
            theta=a+k*1.57
            scale=r.uniform(.27,.422)*(1.,1.3,1.84)[lod]
            w=face(theta+pi*.5)*scale*.781
            up=(u*.317+Y)*scale*1.11
            shade=leaf*r.uniform(.624,1.38)
            card(m,p-up*.53,w,up,shade,-.156,5,.48)
            if lod<2:
                card(m,p-up*.565,face(theta)*scale*.643,up*.817,shade*.79,.153,1,.42)
            if k==1 and not lod and i%3==1:
                # Tiny yellow flowers, not a continuous band of color.
                for j in range(4):
                    c=p+w*r.uniform(-.55,.64)+up*r.uniform(.031,.29)
                    m.tube([p-up*.36,c],[.003,.001],stem,.085,4)
                    m.tube([c,c+Y*.017],[.017,.01],rgb('e2b337'),.566,5,True)
    return m.output()


def bursage(index,lod):
    """Fine twigs rise in a low mound, with sand showing at the skirt.

    The white bursage has pale, dusty lobed leaves on silver fans.
    The companion brush is a wiry crown of much darker, stiff forks.
    Use the same parent stems at all three distances.
    """
    m=Model()
    salt=index==0
    tips=rgb('b7b89b' if salt else '7b793f')
    twig=rgb('b39e81' if salt else '654d3d')
    # Carry more branches than leaf cards, so an open low plant reads
    # against the sand from any approach without a straight silhouette.
    for i in range(22 if salt else 19):
        r=random.Random(15671+index*317+107*i)
        a=2.399964*i+r.uniform(-.371,.447)
        v,t=face(a),face(a+pi*.5)
        reach=(.22+.783*((i*7)%13)/12)
        length=r.uniform(.535,.709)*reach
        height=(.685 if salt else .93)*(1.-.58*reach**1.8)*r.uniform(.856,1.113)
        bend=r.uniform(-.174,.174)
        q=t*bend+v*length+Y*height
        elbow=q*.517+v*.092-Y*r.uniform(.026,.13)
        root=v*r.uniform(.037,.164)-Y*.084
        if lod==0 or (lod==1 and i%2==0):
            m.tube([root,elbow,q],[.014,.009,.0021],twig*r.uniform(.79,1.13),.106,4)
        dry=i%6==1 or not salt and i%5==3
        for j in range(5):
            branch=random.Random(911+index*2073+i*481+j*119)
            arc=a+(j-1.5)*1.43+branch.uniform(-.41,.481)
            away=face(arc)
            side=face(arc+1.571)
            pivot=elbow+(q-elbow)*(.789-.17*j)
            shoot=pivot+Y*branch.uniform(.068,.189)+away*branch.uniform(.096,.184)
            if lod==0:
                m.tube([pivot,shoot],[.0054,.0021],twig,.106,3)
                sprout=shoot+side*branch.uniform(.029,.074)+Y*branch.uniform(.041,.092)
                m.tube([shoot-(shoot-pivot)*.36,sprout],[.0032,.0016],twig*1.043,.108,3)
                if not dry:
                    for k in range(3):
                        p=shoot+(sprout-shoot)*(.33*k)
                        d=.016*face(arc+2.41*k)
                        m.plate(p+d,side*.006,d+Y*.009,tips*1.15,.617)
            if j>=(5,3,1)[lod] or (dry and j!=1):
                continue
            size=branch.uniform(.128,.207)*(1.,1.25,1.92)[lod]
            w=side*size
            rise=(Y+away*.51)*size*1.74
            pigment=tips*branch.uniform(.761,1.174) if not dry else twig
            card(m,shoot-rise*.516,w,rise,pigment,-.135,1 if salt else 5,.46)
            if lod==0 and j%2==0:
                card(m,shoot-rise*.44,away*size*.711,rise*.712,tips*.885,.15,5,.51)
    return m.output()


def thicket(index,lod):
    """Silvery exposed branches, seedling-green tips and an ochre upper layer.

    Short twig forks grow through the sides as well as the top of the
    clump. Silhouettes overlap and cross so the crown reads at kart height.
    """
    m=Model()
    twig=rgb(('918776','806a52','967854')[index])
    tips=rgb(('aba590','808447','b19a63')[index])
    dry=rgb(('c1b5a0','b6ac8e','c7ae78')[index])
    for i in range(27 if index!=2 else 21):
        r=random.Random(19761+i*947+index*7149)
        a=i*2.39996+r.uniform(-.145,.145)
        v,t=face(a),face(a+pi*.5)
        spread=(.138+.855*((i*5)%17)/16.)
        rise=1.-.613*spread**2
        h=rise*r.uniform(.81,1.127)
        root=v*r.uniform(.021,.291)-Y*.118
        heel=v*(spread*.249)+Y*.148+t*r.uniform(-.085,.071)
        hook=v*(spread*.62)+t*r.uniform(-.16,.09)+Y*h*.55
        reach=v*spread*r.uniform(.79,.993)+t*r.uniform(-.11,.11)+Y*h
        ink=twig*r.uniform(.632,1.19)
        open_stems=i%5==1 or index==0 and i%3==2
        if lod==2 and i%4==0:
            m.tube([root,hook,reach],[.031,.017,.006],ink,.121,3)
        if not lod or lod==1 and i%2:
            m.tube([root,heel,hook,reach],[.021,.016,.012,.0037],ink,.121,4)
        for j in range((6,4,1)[lod]):
            branch=random.Random(1499*i+271*j+index*3699)
            turn=a+j*2.217+branch.uniform(-.61,.61)
            out=face(turn)
            side=face(turn+1.571)
            u=.918-j*.142
            p=hook+(reach-hook)*u
            q=p+Y*branch.uniform(.087,.193)+out*branch.uniform(.094,.264)
            elbow=(q+p)*.5+t*branch.uniform(-.061,.085)
            end=q+out*branch.uniform(.086,.165)+Y*branch.uniform(.029,.195)
            tone=branch.uniform(.77,1.24)
            stain=dry*tone if open_stems else ink*1.098
            if not lod:
                m.tube([p,elbow,q,end],[.0075,.0063,.0045,.0016],stain,.095,3)
                for k in (-1,1):
                    b=elbow*.27+q*.73 if k<0 else .71*elbow+.29*q
                    stem=b+side*k*branch.uniform(.076,.233)+Y*branch.uniform(.011,.239)
                    m.tube([b,stem],[.0046,.0015],stain*.876,.094,3)
                    m.tube([b*.452+stem*.548,stem-out*.063+Y*.092],[.0033,.0012],dry*tone,.123,3)
            elif lod==1 and j<2:
                m.tube([p,q,end],[.009,.006,.0019],stain,.138,3)
            if open_stems and j>1:continue
            size=branch.uniform(.191,.316)*(1.,1.3,1.923)[lod]
            w=side*size
            up=(Y+out*.473)*size*1.642
            shade=(dry if open_stems else tips)*tone
            card(m,q-up*.623,w,up,shade,.175,3 if open_stems else (0,5,7)[index],.37)
            if not lod and j<4:
                card(m,q-up*.526,out*size*.843,up*.789,shade*.947,-.17,7,.42)
    return m.output()


def skirt(lod):
    """A pair of yucca crowns with bent straw skirts and folded blades."""
    m=Model()
    for n,(core,s) in enumerate(((X*.12+Y*.588,.786),(-X*.48+Z*.22+Y*.391,.561))):
        m.tube([core*.312-Y*.328,core],[s*.227,s*.193],rgb('746046'),.134,6)
        count=(148,73,34)[lod]
        for j in range(count):
            r=random.Random(822+j*331+n*89)
            a=2.39996*j+r.uniform(-.15,.15)
            v,t=face(a),face(a+pi*.5)
            age=(j+.5)/count
            angle=.114+age*2.23+r.uniform(-.089,.089)
            seek=v*sin(angle)+Y*cos(angle)
            width=s*r.uniform(.017,.034)*(1.,1.34,1.94)[lod]
            length=r.uniform(.791,1.139)*s
            p=core+v*s*(.086+.05*age)
            dry=age>.693
            if dry:
                center=p+v*length*.39-Y*length*.19
                end=center+v*length*.146-Y*length*.72
            else:
                center=p+seek*length*.594+Y*.02
                end=p+length*seek+t*r.uniform(-.031,.04)
            front=norm(Y*sin(angle)-v*cos(angle))
            ink=rgb('ac875a' if dry else '7c803b')*r.uniform(.57,1.37)
            start=len(m.p)
            for q in (0,1,2):
                if q==0:o,w,shade=p,width*.614,.437
                if q==1:o,w,shade=center,width,1.
                if q==2:o,w,shade=end,.001,1.42
                m.point(o-t*w,front-.386*t,ink*(.84*shade),.62,(0.,q*.5))
                if not lod:m.point(o+front*w*.341,front,ink*shade,.62,(.5,q*.5))
                m.point(o+t*w,front+.386*t,ink*(shade*1.088),.62,(1.,q*.5))
                if q:
                    step=2 if lod else 3
                    k=start+(q-1)*step
                    for l in range(k,k+step-1):m.strip(l,l+1,l+step+1,l+step)
            if not lod and j%6==0 and not dry:
                blade=end-center
                a=center+t*width+blade*.26
                b=center+t*width*.53+blade*.58
                m.tube([a,a+t*.028+Y*.036,b+t*.031,b],[.001,.0016,.0013,.001],rgb('dfbf7e'),.62,3)
    return m.output()


def wash_tree(seed,lod):
    m=Model();r=random.Random(1501*seed+130)
    # The green-barked palo verde and ash-grey smoke tree have very
    # different silhouettes in the same sandy wash.
    green=seed==0
    limb=rgb('76803a' if green else '6a5346')
    leaf=rgb('839242' if green else '969891')
    height=1. if green else .773
    root=Y*.295+X*.068
    m.tube([-Y*.277,O,root,Y*.69-X*.044],[.228,.197,.146,.118],limb*.731,.116,8-lod,True)
    for j in range(10):
        a=j*2.399+r.uniform(-.31,.31)
        q=face(a);v=face(a+1.571)
        spread=r.uniform(.63,2.06) if j else .23
        h=r.uniform(2.113,3.24)*height-.384*spread
        outer=q*spread+Y*h
        elbow=q*spread*.34+Y*(h*.72)+v*r.uniform(-.31,.31)
        knee=(elbow+outer)*.5+q*r.uniform(-.27,.24)+Y*.126
        start=root-Y*r.uniform(-.24,.204)
        m.tube([start,elbow,knee,outer],[.104,.067,.045,.016],limb*r.uniform(.72,1.08),.1,6-lod)
        rnd=random.Random(j*751+seed)
        for i in range(7 if lod<2 else 4):
            u=face(i*2.399+a)
            eye=outer+u*rnd.uniform(.24,.71)+Y*rnd.uniform(.13,.69)
            twig=elbow if i%3==0 else knee
            wrist=.452*twig+.548*eye+Y*.191+u*.081
            if lod!=2:
                m.tube([twig,wrist,eye],[.039,.018,.005],limb*rnd.uniform(.87,1.23),.108,5-lod)
            num=[4,2,1][lod]
            sharp=random.Random(j*531+i*71+seed)
            for k in range(num):
                ang=a+.933*i+k*2.399
                lateral=face(ang)
                p=eye+lateral*.318+Y*sharp.uniform(-.21,.451)
                size=sharp.uniform(.437,.636)*(1.,1.3,1.94)[lod]
                if not lod:m.tube([eye,p],[.012,.002],limb*1.21,.103,4)
                w=face(ang+.97)*size*.64
                b=(lateral*.604+Y*.96)*size
                tint=leaf*sharp.uniform(.63,1.37)
                card(m,p-b*.61,w,b,tint,-.26,(k%2)*4+1,.34)
                if lod<2:card(m,p-b*.75,lateral*.697*size,b*.87,tint*.752,.16,6,.29)
                if green and not lod and k==0 and sharp.random()<.43:
                    card(m,p-b*.335,w*.39,b*.56,rgb('f5cc52'),-.18,2,.64)
    return m.output()

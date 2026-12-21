"""The two rail corridors are visual context. Keep them out of the road
network and race. At the Amboy grade crossing the three measured track
axes govern. Beyond the local intensity study the number of active
tracks, sidings and join positions are interpretive.
"""
from desert_shop import *
from desert_lines import lengths,at,evenly,fillet,rights,blur
from scipy.ndimage import percentile_filter

def lines(r):
    if not r.rails:return []
    s=r.s;main=r.rails[0];length=lengths(main)[-1]
    amboy=s.code=='AMBO'
    # The Usg38 centre near Amboy is a little north of the main pair.
    # Register the two long traces and add the third on the yard throat.
    p=evenly(main,1.35)
    u=lengths(p)
    sources=[]
    if amboy:
        d=np.interp(u,[0,1700,3200,4250,5300,6030,6550,6810,7100,7950,8340],
                         [.46,.271,.44,.56,.319,.02,.28,.27,.42,.1,.02])
        for n,delta in enumerate([0.,4.35,8.604]):
            off=d+delta
            if n==2:
                off=np.interp(u,[6450,6540,6650,6730,6817,7102,7395,7536,8150,8214],[4.61,8.64,8.885,8.893,8.75,9.4,9.5,9.4,8.3,4.71])
            q=p+rights(p)*off[:,None]
            track=s.source('field-controls.json')['crossing']['tracks_EN_m'][2-n]
            a,b=s.to_local(track)
            along=(b-a)/np.linalg.norm(b-a)
            across=along[::-1]*[-1,1]
            diff=(a-q)@across
            q+=np.outer(diff*np.clip((89.-abs(u-6670.39))/49.,0.,1.),across)
            sources.append((q if n!=2 else q[u>=6450],True))
        sources.append((fillet(r.refs(1194083),5.2,1.34),False))
    else:
        sources=[(p,False),(fillet(r.refs(1308884),7.7,1.35),False)]
    result=[]
    for pts,through in sources:
        t=lengths(pts)
        q=np.arange(0.,t[-1]-.19,8.54)
        if through:
            # Place abutting concrete panels at the highway. Keep the full
            # measured rail spacing, even at the two oblique pavement edges.
            offset=(pts-[3530.78,-1520.51])@np.array([.782,.624])
            u0=np.interp(0.,offset,t)
            q=np.r_[q[q<u0-10.41],u0-5.31,u0+5.31,q[q>u0+10.41]]
        points=at(pts,q)
        bank=rights(pts)
        values=np.max(s.sample(pts[:,None]+bank[:,None]*np.array([-1.22,0.,1.22])[None,:,None],fallback=True),axis=1)
        # A bare-earth gap through a culvert is not a dip in the tracks.
        upper=percentile_filter(values,70,27,mode='nearest')
        z=blur(upper,10.,mode='nearest')-s.h
        if through:
            # Make one flat, traversable crossing in the highway.
            w=np.hypot(pts[:,0]-3530.,pts[:,1]+1520.62)
            z+=np.clip((54.-w)/32.,0,1)*(-8.514-z)
        h=np.interp(q,t,z)
        assert np.isfinite(h).all()
        result.append(np.rint(np.column_stack([points,h])*100.).astype(int).ravel().tolist())
    return result

# The track stamp repeats over fourteen ties. Pitch and length are set
# per instance so adjacent station samples share a rail head.
def stock(m):
    length=8.54
    def strip(z,y,w,h,c,mat=STEEL):
        m.block(v(0.,y,z),length+.029,h,w,c,mat)
    strip(0,-.298,3.728,.512,'534e49',BASALT)
    for side in (-1,1):
        a=side*1.862*Z-Y*.045
        b=side*2.484*Z-Y*.214
        m.tile((a+b)*.5,X*4.281,(a-b)*side*.5,'675a52',BASALT)
    if m.detail:
        # Sloped, broken ballast edges. Use shifted rows, so they do not
        # repeat in lockstep with the sleepers.
        for k in range(128 if m.close else 37):
            side=-1. if k%2==0 else 1.
            b=(sin(k*1.771)*.147+cos(k*4.195)*.263)
            x=length*((k*.381966011)%1.-.5)
            h=-.058-.204*max(0.,b+.136)
            o=v(x,h,(1.871+b)*side)
            r=.064+.049*(.5+.5*cos(k*1.384))
            col=['6e5845','594a40','665d54','87746b','9a8a75','554337'][k%6]
            m.tri(o-X*r-Z*r,o+Y*r,o+X*(.89*r)-Z*r,col,BASALT)
            m.tri(o-Z*r-X*r,o+Z*r,o+Y*r,col,BASALT)
            m.tri(o+Z*r,o+X*(.89*r)-Z*r,o+Y*r,col,BASALT)
    if not m.detail:
        strip(0.,-.041,2.57,.052,'675445',WOOD)
    else:
        for j in range(14):
            x=length*((j+.5)/14.-.5)
            c=('785b44','735741','674536','836551','635044')[j%5]
            m.block(v(x,-.048,0.),.228,.149,2.619,c,WOOD)
            if m.close:
                for side in [-1,1]:
                    m.block(v(x,.03,.753*side),.212,.025,.29,'40302b',STEEL)
                    for k in [-1,1]:m.block(v(x,.047,side*.753+.102*k),.038,.045,.043,'574433',STEEL)
    for sign in [-1,1]:
        z=.751*sign
        if m.detail:
            strip(z,.039,.165,.031,'543524')
            strip(z,.078,.034,.089,'5f3728')
            strip(z,.124,.081,.038,'564036')
        strip(z,.145,.077,.017 if m.detail else .122,'b4aca0')

ZINC='979490'
ARM='f5efdf'
SOOT='302f30'
WHITE='fffae9'
GLASS='9f1c14'
RED='ad2718'

def concrete(m):
    # Slab planks with separate check rails and narrow flangeways.
    m.block(-Y*.067,8.568,.135,4.332,'82786c')
    for row,(z,width) in enumerate([(0,1.245),(.0,-1.)]):
        centers=[(z,width)] if row==0 else [(-1.467,1.317),(1.467,1.317)]
        for a,w in centers:
            count=8 if m.detail else 1
            for j in range(count):
                x=((j+.5)/count-.5)*8.54
                m.block(v(x,.007,a),8.54/count-.013,.048,w,['b8aea1','b0a597','aa9b8a','b6ae9f'][j%4])
    for b in [-1,1]:
        m.block(v(0,.022,.751*b),8.562,.048,.078,'827161',STEEL)
        m.block(v(0,.023,.645*b),8.562,.019,.055,'5d483b',STEEL)

def lamps(m,p):
    m.span(p-X*.612,p+X*.612,.075,.084,ZINC)
    for sg in [-1,1]:
        q=p+X*.372*sg+Z*.092
        m.pipe(q-Z*.259,q,.169,SOOT,STEEL,12)
        m.pipe(q,q+Z*.033,.244,'191817',ENAMEL,20)
        m.pipe(q+Z*.031,q+Z*.044,.142,'6f241a',WINDOW,16)
        if m.detail:
            m.pipe(q+Z*.04,q+Z*.054,.117,GLASS,WINDOW,15)
            for a,b in zip(np.linspace(-1.18,1.18,9)[:-1],np.linspace(-1.18,1.18,9)[1:]):
                def arc(t):return q+Y*(.176*cos(t))+X*(.176*sin(t))
                m.face(arc(a),arc(b),arc(b)+Z*.204,arc(a)+Z*.204,SOOT,STEEL)

def mast(m):
    # Looking along the approaching lane, mast on the driver's right.
    m.block(Y*.039,.829,.426,.838,'b7b2a3')
    m.pipe(Y*.192,Y*7.317,.118,ZINC,STEEL,13)
    m.pipe(Y*.19,Y*.384,.216,'6b635c',STEEL,12)
    for h in [1.03,1.19,2.49,4.73,5.713,6.513,7.01]:
        m.pipe(Y*h,Y*(h+.095),.159,'716865',STEEL,12)
    for h in [5.75,6.58]:m.span(v(.2,h,0.),v(-5.06,h,0.),.083,.099,ZINC)
    for j in range(6):
        x=-j*.82-.143
        m.span(v(x,5.75,0.),v(x,6.58,0.),.051,.051,ZINC)
        if m.detail:m.span(v(x,5.75,0.),v(x-.82,6.58,0.),.055,.048,ZINC)
    lamps(m,v(-3.018,5.618,.04))
    lamps(m,v(0.,2.254,.115))
    back=Bench(m.lod,m.sheet)
    lamps(back,v(0.,2.254,.115))
    m.insert(back,O,pi)
    m.pipe(Y*7.04,Y*7.26,.173,'514b49',STEEL)
    m.pipe(Y*7.256,Y*7.297,.212,'554f48',STEEL)
    m.block(v(-.32,1.128,.371),.637,.623,.382,'949091',STEEL)
    m.pipe(v(-.342,1.117,.512),v(-.342,1.117,.656),.21,SOOT,STEEL)
    # Two raised arms. The motion and gate state are scenic only.
    p=v(-.369,1.12,.714)
    for j in range(11):
        q=p+v(-.053,j*.471,0.)-X*(j*.027)
        m.span(q,q+v(-.027,.477,0.),.076,.118,ARM if j%2==0 else RED,ENAMEL)
        if m.detail and j in [2,6,10]:m.knob(q+Z*.059,.05,RED)
    for sg in [-1,1]:
        d=norm(X+Y*(sg*.523))
        h=cross(Z,d)
        center=v(0.,4.024,.226+sg*.028)
        m.panel('rr' if sg>0 else 'rx',center,d*.816,h*.112,.042)
    m.panel('tracks',v(0.,2.924,.312),X*.419,Y*.168,.049)
    if m.close:
        for y in np.arange(.7,5.63,.321):m.span(v(.13,y,-.141),v(.515,y,-.141),.027,.029,ZINC)
        for x in [.133,.521]:m.pipe(v(x,.49,-.14),v(x,5.95,-.14),.024,ZINC)

def build(shop):
    shop.model('crossingTies',[36,162,730],stock)
    if shop.s.code!='AMBO':return
    sheet=shop.sheet
    for key,label in [('rr','RAIL ROAD'),('rx','CROSSING'),('tracks','3 TRACKS')]:
        sheet.new(key,328,57 if key!='tracks' else 92,'#efe9d6','#241e1a')
        if key=='rr':
            sheet.font('RAIL',71,28,119,34,.161,track=5.)
            sheet.font('ROAD',253,28,119,34,.161,track=5.)
        else:sheet.font(label,164,45 if key=='tracks' else 28,295,46 if key=='tracks' else 35,.153)
        sheet.done()
    shop.model('crossingConcrete',[34,143,513],concrete)
    shop.model('crossMast',[48,201,975],mast)
    for bar in shop.controls['highwayPaint']['XA22']['stopBars_EN_m']:
        a,b=shop.s.to_local(bar)
        right=norm(v(a[0]-b[0],0.,a[1]-b[1]))
        if a[1]<-1521:
            a=b
            right=-right
        forward=cross(Y,right)
        point=v(a[0],0.,a[1])+right*2.433+forward*3.625
        shop.place('crossMast',point[[0,2]],atan2(right[2],right[0]),[(0.,0.,.438,7.318,0)],[(0.,0.,1.42,.613)])

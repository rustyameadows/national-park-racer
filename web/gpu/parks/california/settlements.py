"""Roof surveys and local props. Repeated details are game interpretations."""
import numpy as np
from country import read,xy
from places import Frame,gable,bench,shelter,windows
from geometry import column,place,grid,plank

CHALK='efe4c8'
WALL=['e4deca','b9ced1','eee7d6','d2c4a6','94acaa','a1543c','e6c38c','f0e1ca','859696']
ROOF=['535a59','815e49','69605c','775e50','605c59','454f52','764937']


def site(g,p,x,z,yaw=0):
    return Frame(g,[x,float(p.field(x,z)),z],yaw)


def rim(f,w,d):
    v=[]
    for sign in (-1,1):
        x=np.linspace(-.5*w,.5*w,2+int(w/1.32))
        z=np.linspace(-.5*d,.5*d,2+int(d/1.32))[1:-1]
        v.extend([f.p(x,0,sign*d*.5),f.p(sign*w*.5,0,z)])
    return np.vstack(v)


def clear(g,p,f,w,d,h):
    # Reserve a little eave beyond the contact ring. A thin rectangle in
    # the laser classification may be an awning or a carport over a path.
    for factor in (1.,.94,.89,.835,.78):
        width,depth=w*factor,d*factor
        pts=rim(f,width,depth)[:,[0,2]]
        gap=p.area.gap(pts)
        if gap.min()<.49 or p.area.gap(f.o[None,[0,2]])[0]<.25:continue
        heights=p.field(*pts.T)
        if heights.max()-heights.min()>max(6.,h*1.07):continue
        f.o[1]=np.median(heights)
        contacts=rim(f,width-.87,depth-.87)
        g.solid(contacts,.77,h,base=min(-1.45,heights.min()-f.o[1]-.34))
        g.pads.append((f.o[0],f.o[2],np.hypot(width,depth)*.5+.68))
        return width,depth,gap.min(),max(1.43,f.o[1]-heights.min()+1)
    return None


def tank(f,w,h,town):
    # Timber trestles and a short, hoop-bound tank above the cross ties.
    g=f.g
    h=max(6.8,h)
    wall='8a6b4f' if town else 'f0e8ce'
    wood='654836'
    r=w*.52
    top=h-w*.168
    deck=top-min(.43*h,w*.96)
    for sign in (-1,1):
        for t in (-1,1):
            x,z=sign*.86*r,t*.86*r
            f.post((1.19*x,-3,1.19*z),(x,deck,z),.34,wood,kind=8)
            f.post((1.16*x,.41,1.16*z),(-x,deck-.62,z),.16,'997153')
            f.post((1.16*x,.41,1.16*z),(x,deck-.62,-z),.17,'70472b')
        f.box(0,deck-.37,sign*r*.86,w*1.26,.51,.39,wood)
    f.box(0,deck-.089,0,w*1.13,.29,w*1.15,'a3815a')
    if town and h>11.:
        f.box(0,deck*.38-1,0,w*.93,deck*.76+2.1,w*.93,'ad8760')
        windows(f,0,deck*.43,w*.465,.91,1.27)
    g.group('tank',place(f.p(0,deck,0),[w,top-deck,w],f.yaw,wall))
    g.group('tank-cap',place(f.p(0,top,0),[w,w*.168,w],f.yaw,'7d5647' if town else 'bd583d'))
    for b in np.linspace(deck+.27,top-.28,4):
        g.group('hoop',place(f.p(0,b,0),[w,.092,w],f.yaw,'523f33'),end=520)


def lantern(g,f,h):
    # Granite station below the main plateau. Gallery, watch room and
    # ventilator follow the cylindrical tower profile. The lamp is an
    # emissive game material, without a navigational flash code.
    g.models['tower']=[(column([(-3.,2.77),(.81,2.63),(8.46,2.39),(9.27,2.52),
                           (9.43,2.64),(9.63,2.54),(9.68,.01)],18,5),0,0)]
    g.models['light-cap']=[(column([(0,.01),(0,2.2),(.21,2.23),(.93,.79),(1.11,.53),
                                  (1.22,.45),(1.26,.04)],16,20),0,0)]
    g.models['lens']=[(column([(0,1.63),(2.39,1.63)],16,43),0,0)]
    for key,y,color in [('tower',0,'bab4a9'),('light-cap',h-1.31,'434348'),('lens',h-3.68,'e3be64')]:
        g.group(key,place(f.p(0,y,0),tint=color))
    for y,w,dy,col in [(9.52,5.38,.16,'6b624c'),(9.98,4.78,.95,'bdafa1'),
                       (10.68,4.81,.38,'513e38'),(11.12,6.,.24,'4d4644')]:
        g.group('tank',place(f.p(0,y,0),[w,dy,w],tint=col))
    for r,y0,y1 in [(1.65,h-3.68,h-1.18),(2.78,11.16,12.11)]:
        a=np.linspace(0,np.pi*2,15)
        x,z=r*np.sin(a),r*np.cos(a)
        f.post((x,y0,z),(x,y1,z),.094,'492e24',end=1700)
        f.post((x[:-1],y1,z[:-1]),(x[1:],y1,z[1:]),.077,'3c3633',end=1320)
    f.box(0,h+.43,0,.23,.98,.23,'38302c')


def gallery(f,p,side,z,w,trim,accent):
    # Narrow painted false front. An exterior stair, covered boardwalk
    # and shallow balcony give the street its broken line of white rails.
    out=1.78*side
    f.box(0,2.99,z+out*.55,w+.07,.18,2.072,accent,20,end=550)
    f.box(0,2.817,z+out*1.06,w+.1,.248,.15,trim,end=450)
    f.box(0,.256,z+out*.51,w,.203,1.95,'a18b71',end=465)
    # Set the deck on stanchions down to the ACTUAL sloped game earth.
    # On the downhill face let the stair return parallel to the building.
    xx=np.linspace(-w*.461,w*.461,2+round(w*.32))
    y0=p.field(*f.p(xx,0,z+out*.90)[:,[0,2]].T)-f.o[1]
    base=np.minimum(-.32,y0-.38)
    f.post((xx,base,z+out*.90),(xx,.29,z+out*.90),.211,'7f654c',end=514)
    f.box(0,.095,z+out,w,.201,.168,'9a8061',end=466)
    f.g.solid(f.p(xx,base,z+out*.9),.16,.36-base,base=-.16)
    # Cap any deep foundation with slatted skirting.
    if np.min(y0)<-.42:
        rise=-np.min(y0)+.79
        pickets=np.linspace(-w*.485,w*.485,2+round(w*5.3))
        f.box(pickets,.18-rise*.5,z+out*.846,.153,rise,.129,'786248',end=199)
        f.box(0,-.064,z+out*.89,w,.202,.148,'75624f',end=429)
    for hand in (-1.,1.):
        x=hand*w*.32
        f.box(x,1.16,z+out*.995,w*.34,.118,.121,trim,end=355)
        f.box(hand*np.linspace(.154*w,.482*w,2+round(w*1.72)),
              .737,z+out*.995,.078,.833,.089,trim,end=209)
    lip=z+side*2.372
    f.box(0,.22,lip,1.23,.25,1.058,'a3876d',end=347)
    apron=f.p(0,0,lip)
    low=float(p.field(*apron[[0,2]])-f.o[1])
    f.box(0,low*.5-.019,lip,1.19,abs(low)+.43,.981,'75583c',end=333)
    hand=1. if y0[-1]>y0[0] else -1.
    # Test the whole run rather than choosing a fixed number of treads.
    for step in range(max(3,int((w*.48-.75)/.271))):
        center=hand*(.73+step*.271)
        pt=f.p(center,0,lip)
        bed=float(p.field(*pt[[0,2]])-f.o[1])-.28
        top=.204-.171*step
        if bed>=top:break
        f.box(center,(top+bed)/2,lip,.284,top-bed,1.045,'7e6852',end=310)
        f.box(center,top,lip,.302,.076,1.103,'b8a285',end=202)
        if not step%3:
            f.box(center,top+.383,lip+side*.49,.079,.895,.089,trim,end=202)
        f.post((center-.146*hand,top+.925,lip+side*.49),
               (center+.146*hand,top+.742,lip+side*.49),.105,trim,end=244)
    for x in [-w*.44,w*.44]:
        f.box(x,1.41,z+out*.928,.139,3.24,.129,trim,end=411)
        f.post((x,2.318,z+out*.928),(x-.488*np.sign(x),2.78,z+out*.928),
               .095,trim,end=243)
        f.post((x,2.322,z+out*.928),(x,2.78,z+out*.629),.089,trim,end=205)
    for h in (3.18,3.99):
        f.box(0,h,z+out,w-.06,.093,.127,trim,end=388)
        for x in (-w*.486,w*.486):
            f.box(x,h,z+.5*out,.129,.093,1.81,trim,end=341)
    xx=np.linspace(-w*.485,w*.485,1+round(w/.227))
    f.box(xx,3.601,z+out,.072,.846,.079,trim,end=179)
    for x in (-w*.486,w*.486):
        f.box(x,3.568,z+side*np.linspace(.119,1.78,9),.076,.864,.07,trim,end=162)


def fence(g,p,f,w,d,side,trim):
    """Short picket returns either side of the path to the front door."""
    z=side*(d*.5+2.838)
    for hand in (-1.,1.):
        x=hand*np.linspace(1.41,w*.467,1+round((w*.467-1.41)/.206))
        pts=f.p(x,0,z)
        q=pts[:,[0,2]]
        if p.area.gap(q).min()<1.21:continue
        h=p.field(*q.T)-f.o[1]
        if np.ptp(h)>.97:continue
        f.box(x,h+.39,z,.127,1.06,.086,trim,end=144)
        for lift in (.137,.685):
            f.post((x[:-1],h[:-1]+lift,z+.057),(x[1:],h[1:]+lift,z+.057),.087,trim,end=175)
        f.box(x[::9],h[::9]+.364,z,.159,1.392,.146,trim,end=266)
        g.solid(f.p(x[::2],h[::2],z),.189,.977)
        g.pads.extend((r[0],r[1],.468) for r in q[::4])


def block(f,p,w,d,h,drop,wall,roof,trim,detail,store=False,sur=False):
    # Local X follows the long ridge. Roadside shopfronts have a false
    # front and awning. Other eaves end in a simple clapboard gable.
    if d>w:
        f=Frame(f.g,f.o,f.yaw+np.pi*.5)
        w,d=d,w
    peak=min(h*.36,d*.29,3.9)
    hh=h-peak
    f.box(0,(hh-drop)/2,0,w,hh+drop,d,wall,45)
    f.box(0,.02-drop/2,0,w+.08,drop+.54,d+.08,'8b7e70',5,end=790)
    gable(f,w,d,hh,peak,roof,wall,eave=.37)
    if not detail:return
    for side in (-1,1):
        z=side*(d*.5+.089)
        for x in (-w*.5+.076,w*.5-.076):
            f.box(x,hh*.5,z-.08*side,.185,hh,.15,trim,end=455)
        f.box(0,hh-.167,z,w+.13,.19,.22,trim,end=470)
        if store and side*f.ez[2]>.06:
            f.box(0,h-peak*.46,z,w+.053,peak*1.16,.29,wall,45)
            f.box(0,h+peak*.12,z,w+.36,.237,.476,trim,end=800)
            f.box(0,h+peak*.12-.335,z,w+.191,.076,.45,trim,end=473)
            gallery(f,p,side,z,w,trim,roof)
        count=max(1,min(8,int(w/2.38)))
        xs=np.linspace(-w*.5,w*.5,count*2+1)[1::2]
        for level in range(max(1,min(3,int(round(hh/3.24))))):
            y=1.74+level*3.08
            if y+.52>hh:continue
            if level==0:
                x=xs[count//2];xx=np.delete(xs,count//2)
                f.box(x,1.22,z,1.26,2.44,.165,trim,end=575)
                f.box(x,1.17,z+.063*side,1.031,2.31,.12,'69402f' if sur else '335154',end=465)
                f.box(x,1.71,z+.128*side,.76,.82,.046,'283639',11,end=311)
                f.box(x+.408,.95,z+.169*side,.081,.081,.122,'c69a48',5,end=101)
                f.box(x,2.49,z+.097*side,1.406,.117,.271,trim,end=269)
                if not store and not sur:
                    walk=f.p(x,0,z+side*.603)
                    if p.area.gap(walk[None,[0,2]])[0]>.51:
                        soil=min(-.209,float(p.field(*walk[[0,2]])-f.o[1])-.21)
                        f.box(x,(.136+soil)/2,z+side*.467,1.64,.136-soil,1.078,'8e7b67',end=457)
                        f.box(x,.179,z+.337*side,1.67,.146,.688,'bba990',end=277)
                        f.box(x,.054,z+.62*side,1.73,.132,.693,'a5957e',end=201)
            else:xx=xs
            if len(xx):
                span=1.72 if store and level==0 else 1.04
                f.box(xx,y,z,span+.218,1.61,.154,trim,end=610)
                f.box(xx,y,z+side*.079,span,1.42,.098,'344b52',11,end=620)
                f.box(xx,y,z+side*.126,.063,1.4,.052,trim,end=211)
                f.box(xx,y+.06,z+side*.126,span,.072,.052,trim,end=211)
                f.box(xx,y-.78,z+side*.148,span+.27,.102,.238,trim,end=312)
                f.box(xx,y+.828,z+side*.159,span+.327,.117,.211,trim,end=310)
                for dh in (.361,-.321):
                    f.box(xx,y+dh,z+side*.126,span,.037,.032,trim,end=84)
        if d>3.75:
            x=(w*.5+.05)*side
            cut=np.linspace(-d*.5,d*.5,2*min(6,int(d/2.46))+1)[1::2]
            for j in range(max(1,min(3,int(round(hh/3.32))))):
                y=1.64+3.08*j
                if y+.51>hh:continue
                f.box(x,y,cut,.128,1.68,1.22,trim,end=495)
                f.box(x+side*.067,y,cut,.083,1.47,1.04,'37474c',11,end=505)
                f.box(x+side*.122,y,cut,.063,1.446,.069,trim,end=232)
                f.box(x+side*.122,y+.13,cut,.063,.073,1.04,trim,end=232)
                f.box(x+side*.064,y+.829,cut,.249,.118,1.353,trim,end=297)
            if peak>1.28:
                f.box(x,h-peak*.636,0,.203,1.03,.897,trim,end=487)
                f.box(x+side*.064,h-peak*.636,0,.148,.915,.77,'394951',11,end=443)
    if min(w,d)>6.82 and h>5.4:
        f.box(w*.29,hh+.43,-d*.21,.77,peak+.84,.85,'974f39',5)
        f.box(w*.29,hh+.86+peak*.5,-d*.21,.95,.28,.99,'b46748',5,end=1450)


def homes(g,p,rows):
    town=p.area.zone=='men'
    n=0;ts=0
    for i,row in enumerate(rows):
        x,z=xy(p.area.zone,row['center'])
        f=site(g,p,x,z,-np.deg2rad(row['rotation']))
        tag=row['group']
        lo,typ,hi=row['rise']
        w,d=row['size']
        h=row.get('roofHeight',np.clip(hi*.7+typ*.3,2.9,13.46))
        if not town and tag=='tower':h=6.99
        spec=clear(g,p,f,w,d,h)
        if not spec:
            assert town,(tag,'path conflict')
            continue
        w,d,gap,drop=spec
        n+=1
        if tag=='tank' or row.get('tall',False):
            tank(f,min(w,d)*.84,h if not town else hi,town)
            ts+=1
            continue
        if town:
            wall=WALL[(i*11+tag)%len(WALL)]
            roof=ROOF[(i*3+tag)%len(ROOF)]
            shop=gap>2.9 and gap<24 and z>35 and w>8.5 and h>5.52 and i%4
            block(f,p,w,d,h,drop,wall,roof,CHALK,gap<142,store=shop)
            if w>=d and not shop and 9.2<w<19 and 3.97<gap<11.6 and i%3==1:
                fence(g,p,f,w,d,1 if f.ez[2]>0 else -1,CHALK)
        else:
            wall='8e7a65' if tag=='quarters' else 'afa292' if tag=='tower' else 'eee4cd'
            roof='514d48' if tag in ('quarters','tower','workshop') else 'ac4432'
            block(f,p,w,d,h,drop,wall,roof,CHALK,True,sur=True)
            if tag=='tower':lantern(g,f,row['roofHeight'])
            if tag=='quarters':
                # Cross-gable breaking the long roof of the high house.
                h0=h*.661
                wing=Frame(g,f.p(-.8,0,d*.3),f.yaw+np.pi*.5)
                wing.box(0,h0*.48,0,d*.72,h0*1.13,w*.45,wall,5)
                gable(wing,d*.72,w*.45,h0*1.024,h-h0,roof,wall,eave=.31)
                for xx in (-.25*w,.35*w):
                    f.box(xx,h-.97,-.14*d,.94,4.12,.89,'87513a',5)
            if tag=='workshop':
                # Slim steel signal mast on the southern end.
                mast=Frame(g,f.p(0,0,7.88),f.yaw)
                for dx in [-1,1]:
                    for dz in [-1,1]:
                        mast.post((dx,-3.,dz),(.24*dx,24,.24*dz),.118,'989189',kind=5)
                        y=np.arange(.5,23.,2.)
                        mast.post((dx*(1-y*.032),y,dz*(1-y*.032)),
                                  (-dx*(1-(y+2)*.032),y+2,dz*(1-(y+2)*.032)),.064,'afa799',kind=5,end=965)
                mast.edge(0,0,0,1.,24.)
                g.pads.append((mast.o[0],mast.o[2],2.))
    print('footprints',n,'of',len(rows),'tanks',ts,flush=True)

def guard(g,p,x0,n0,small):
    x,z=xy('leo',[x0,n0])
    f=site(g,p,x,z,.13 if not small else -.57)
    w,d,h=(2.21,1.86,1.34) if small else (5.75,4.72,3.04)
    col='238aba' if small else 'c3b5a0'
    trim='204760' if small else '564036'
    g.pads.append((x,z,w+2.))
    for s in [-1,1]:
        for t in [-1,1]:
            xx=s*.37*w;zz=t*.37*d
            f.post((xx*1.24,-2.2,zz),(xx,h,zz),.16,trim)
            f.post((xx*1.17,-.15,zz),(-xx,h,zz),.11,trim)
            f.edge(xx*1.09,-2.,zz,.22,h+2.4)
        if not small:f.box(w*.57*s,h+.56,0,.083,.98,d*1.36,trim)
    f.box(0,h-.062,0,w*1.18,.19,d*1.38,trim)
    f.box(0,h+.51,0,w,1.12,d,col)
    f.box(0,h+1.55,0,w,.95,d,'1d4552',11)
    for s in [-1,1]:
        for t in [-1,1]:
            f.box(s*w*.49,h+1.5,t*d*.49,.152,1.35,.152,trim)
        f.box(0,h+1.5,s*d*.5,.125,1.33,.121,trim)
    f.box(0,h+2.16,0,w*1.32,.24,d*1.51,col)
    for xx in [-.52,.52]:f.post((xx,-.3,-d*.76-1.77),(xx,h,-d*.67),.08,'baa275')
    for i in np.arange(0.,1.,.14):
        f.box(0,i*h,-d*.76-1.77+i*(d*.09+1.77),1.18,.084,.32,'d4bf88')
    g.solid(f.p(0,0,0),w*.44,h+2.25,base=-2.)
    if not small:
        f.box(0,h*.5-1,0,w*.91,h+2,d*.9,'ae9f8a',5)
        f.box(0,h+3.86,0,.1,3.92,.1,'c8c2ac')
        f.box(.855,h+5.36,0,1.66,.87,.067,'bc4332',end=1100)
        f.box(.855,h+4.495,0,1.62,.78,.072,'f1bb37',end=940)


def pitches(g,p):
    # A scattering of seasonal tents under the sycamores. Select benches
    # alongside the mapped loop, leaving the creek and steeps clear.
    rng=np.random.default_rng(48239)
    r=p.area.by['camp']
    for j,s in enumerate(np.arange(188.,1019.,19.6)):
        offset=rng.uniform(7.5,13.)*(1 if j%4 else -1)
        q=r.pos(s,offset)
        f=site(g,p,q[0],q[2],r.bearing(s)+rng.uniform(-.31,.31))
        pos=rim(f,6.4,4.7)[:,[0,2]]
        u=p.field(*pos.T)
        if p.area.gap(pos).min()<1.1 or np.ptp(u)>1.31 or u.min()<r.pos(s)[1]-1.6:continue
        pitch=Frame(g,f.p(-1.36,.0,0),f.yaw-.23)
        c=['377cad','e79b35','6e8762','b95934','367083'][j%5]
        shade='253f46'
        g.pads.append((q[0],q[2],4.52))
        # Rounded, folded fly over a recessed dark vestibule.
        sides=np.array([[1.41,-.37],[1.3,.51],[.83,1.51],[.28,1.75],
                        [-.27,1.75],[-.97,1.42],[-1.28,.54],[-1.41,-.35]])
        t=np.array([-1.52,-1.27,-.55,.51,1.28,1.6])[:,None]
        fan=np.array([.79,.96,1.,1.,.94,.81])[:,None]
        x,h=sides.T
        mesh=pitch.p(fan*x,fan*h,t)
        tint=['194767',c,c,'ece8c4',c,c,shade]
        for a,colour in enumerate(tint):g.static(grid(mesh[:,a:a+2],colour,1),end=386)
        for i in [0,-1]:
            middle=np.repeat(pitch.p(0,.31,t[i,0])[None,:],len(x),0)
            g.static(grid(np.stack([mesh[i],middle]),c if i==0 else shade,1),end=386)
        for j0 in [1,-2]:
            for a,b in zip(mesh[j0],mesh[j0,1:]):g.beam(a,b,.042,'cdc599',end=195)
        pitch.edge(0,0,0,1.26,1.5)
        f.box(1.71,.77,0,1.18,.134,2.27,'a16f44',end=482)
        f.box(1.82,1.012,.414,.65,.41,.44,'eac946',end=194)
        f.box(1.82,1.24,.414,.685,.096,.46,'f5e8c2',end=184)
        for side in [-1,1]:
            f.box(1.71+side*.827,.492,0,.33,.118,2.16,'9c6437',end=404)
            f.box(1.71,.19,side*.71,.19,1.11,.195,'653d2b',end=339)
            f.edge(1.71,0,side*.58,.74,.84)


def gate(g,p):
    r=p.area.by['causeway']
    i=23
    q=r.pos(i)
    f=Frame(g,q,r.bearing(i))
    for x in (-2.,2.):
        f.box(x,.38,0,.213,2.41,.22,'8d5a38')
        f.box(x,1.61,0,.254,.131,.249,CHALK)
    for y in (.43,1.26):f.box(0,y,0,4.12,.114,.126,CHALK)
    f.post((-1.94,.44,0),(1.94,1.27,0),.117,'bd9566')
    f.box(0,1.26,.12,.97,.71,.122,'aa3624')
    f.box(0,1.26,.19,.77,.22,.062,CHALK)
    f.edge(np.linspace(-2.,2.,9),0,0,.38,1.56)
    # Edge markers on the road approaching the foot of the hill.
    s=np.arange(33,r.axis[-1]-5,18.)
    for side in [-2.25,2.25]:
        g.beam(r.pos(s,side,-1.2),r.pos(s,side,1.1),.137,'826443',end=550)
        g.beam(r.pos(s,side,1.08),r.pos(s,side,1.17),.148,'eae3c6',end=512)
    g.pads.append((q[0],q[2],4.))


def furniture(g,p):
    k=p.area.zone
    if k=='sur':gate(g,p)
    if k=='leo':
        guard(g,p,321408.2,3768728.3,False)
        guard(g,p,321526.,3768822.,True)
        pitches(g,p)
    def seat(key,s,offset):
        r=p.area.by[key]
        v=r.pos(s,offset)
        f=site(g,p,v[0],v[2],r.bearing(s)+np.pi*np.sign(offset)*.5)
        q=rim(f,2.18,1.24)[:,[0,2]]
        h=p.field(*q.T)
        if h.min()>1.28 and np.ptp(h)<.67 and p.area.gap(q).min()>1.:
            bench(f)
            g.pads.append((v[0],v[2],2.2))
    for args in {'men':[('bluffs',379,3.88),('window',520,-3.89),('heeser',1522,5.83)],
                 'red':[('grove',331,3.47),('grove',1201,-3.96),('lower',538,-3.69)],
                 'sur':[('sand',29,5.82)],'leo':[('point',24,4.29)]}[k]:seat(*args)
    if k=='red':
        for key,s,side in [('parking',43,7.3),('groveLot',28,7.36)]:
            r=p.area.by[key]
            for t in [side,-side]:
                v=r.pos(s,t)
                f=site(g,p,v[0],v[2],r.bearing(s)+np.sign(t)*np.pi*.5)
                q=rim(f,5.5,3.4)[:,[0,2]]
                if np.ptp(p.field(*q.T))>.93 or p.area.gap(q).min()<.55:continue
                g.pads.append((v[0],v[2],4.))
                shelter(f,w=5.01,depth=2.54,h=2.69,rise=.83)
                break

def install(g,p):
    k=p.area.zone
    for name,profile,kind in [('tank',[(0,.495),(1,.495),(1,.01)],8),
                              ('tank-cap',[(0,.008),(0,.57),(1,.029)],20),
                              ('hoop',[(0,.508),(1,.508)],8)]:
        g.models[name]=[(column(profile,18,kind),0,0)]
    if k in ('men','sur'):
        g.models['box45']=[(plank(45),0,0)]
        homes(g,p,read('data/roofs.json')['village' if k=='men' else 'light'])
    furniture(g,p)

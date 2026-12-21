"""Roadside details for the south entrance, First Hill and the Palette.

Use the ENH fits in artists/roadside.json. Control points, uncertain
dimensions and historic sign faces live together there. No date-specific
road conditions are implied. Trail parking stripes are an interpretation
of the diagonal stalls in E20. The kerb trace itself is measured.
"""
from desert_shop import *
from desert_lines import at,lengths
import random

IRON='352e2b'
EDGE='8a7062'
WOODEN='70412b'
RIM='d4c19d'
ROCK='af8e71'

def labels(s):
    dark='#523e33';cream='#ecdcba'
    s.new('entry',694,303,'#544033',cream,'#c4ab84',5,22,10)
    s.polygon([(65,101),(553,101),(553,53),(655,151),(553,250),(553,203),(65,203)])
    s.font('ENTRANCE',309,152,446,68,.16,5.6,dark)
    rng=random.Random(57)
    for _ in range(360):
        x,y=rng.uniform(0,694),rng.uniform(0,303)
        s.line([(x,y),(x+rng.uniform(-.7,3.),y-.42)],rng.random()*1.9,'#987f65')
    s.done()
    s.new('access',881,202,'#623c28','#fff1cf','#eddfbc',8,18,7)
    s.polygon([(40,99),(126,42),(126,75),(218,75),(218,122),(126,122),(126,157)])
    s.font('Artist Drive',532,99,531,75,.136,5.7)
    s.done()
    s.new('lengths',876,202,'#f8f2e0','#251f1d','#3e392f',7,16,6)
    s.font('LENGTH RESTRICTION',434,58,645,42,.156)
    s.font('25 ft. Maximum Length',434,135,709,44,.141)
    s.done()
    s.new('speed25',394,505,'#f6f2e6','#232223','#252323',12,13,9)
    s.font('SPEED',198,87,288,68,.167)
    s.font('LIMIT',198,191,240,70,.15,7.9)
    s.font('25',198,369,248,148,.143,6.1)
    s.done()
    s.new('five',818,283,'#653d2b','#fff5d7','#f7eacd',8,23,8)
    s.font("Artist's Palette",409,92,657,65,.133,5.73)
    s.font('5 mi',406,202,166,55,.14)
    s.done()

def support(m,o,h,width=.129,light=False):
    m.span(o-Y*1.043,o+Y*h,width,width*.873,IRON if light else WOODEN,STEEL if light else WOOD)
    if m.close and not light:
        p=o+Y*h
        m.pipe(p-Y*.009,p+Y*.003,width*.41,FIR,WOOD,8)
        for i in range(7):
            q=o+Z*width*.436+X*(i-3)*width*.12+Y*.063
            m.span(q,q+Y*(h-.134),.004,.007,'956143' if i%2 else '603920',WOOD,edge=0.)
    if light and m.close:
        for a in np.arange(.09,1.14,.058):
            p=o+Y*a+Z*width*.445
            m.pipe(p,p+Z*.003,.009,'131516',STEEL,6,False)
    if m.detail:m.block(o+Y*.026,width*1.46,.22,width*1.51,EDGE,STEEL)

def mount(m,k,w,h,y,centres,z=.078):
    m.sheet.plate(m,k,0.,y,z,w,h,m.lod,min(.052,h*.101))
    if m.detail:
        for x in centres:
            for d in [-1,1]:
                a=v(x,y+d*h*.37,z)
                m.pipe(a-Z*.027,a+Z*.011,.019 if h<.5 else .025,IRON,STEEL,8)
                m.pipe(a+Z*.011,a+Z*.019,.013,PEWTER,STEEL,6)

def arrow(m):
    # Two blades with a small exposed offset. No unobserved message.
    support(m,O,1.292,.097)
    mount(m,'entry',.674,.303,1.192,[0.],.06)
    m.box(v(-.026,1.192,-.056),X*.328,Y*.148,Z*.009,'a2998e',STEEL)

def board(m,index):
    if index==0:
        for x in [-.717,.717]:support(m,X*x,2.178,.148)
        mount(m,'access',2.33,.542,1.977,[-.717,.717])
        mount(m,'lengths',2.319,.529,1.324,[-.717,.717])
    elif index==1:
        support(m,O,1.995,.079,True)
        mount(m,'speed25',.732,.928,1.622,[0.],.059)
    else:
        for x in [-.676,.676]:support(m,X*x,1.693,.134)
        mount(m,'five',2.132,.74,1.441,[-.676,.676])
        if m.detail:
            for x in [-.676,.676]:
                p=X*x+Y*.765+Z*.075
                m.box(p,X*.178,Y*.112,Z*.017,'71472d',ENAMEL)
                if m.close:
                    m.pipe(p,p+Z*.033,.022,PEWTER,STEEL,6)

def arm(m,upper,lower,disc):
    a,b=upper
    c,d=lower
    axis=norm(b-a)
    for top,bottom in zip([a,b],[c,d]):
        m.pipe(bottom-Y*.653,top+Y*.059,.052,IRON,STEEL,10)
        m.pipe(top+Y*.061,top+Y*.067,.047,EDGE,STEEL,9)
        m.pipe(top-Y*.408,top-Y*.367,.053,RIM,ENAMEL,8)
    m.pipe(a-axis*.385,b+axis*.057,.055,IRON,STEEL,11)
    m.pipe(a+Y*.009,d+Y*.066,.028,IRON,STEEL,7)
    for t in [.247,.701]:
        p=(1-t)*a+t*b
        m.pipe(p-axis*.051,p+axis*.05,.056,RIM,ENAMEL,10)
        q=(1-t)*a+t*(d+Y*.066)
        m.pipe(q-axis*.033,q+axis*.032,.029,RIM,ENAMEL,7)
    if not disc:return
    # A small stop plate hangs on the outside of the swung-open arm.
    p=(a+b)*.5-Y*.23
    n=norm(cross(axis,Y))
    if n[0]>0:n=-n
    m.pipe(p+n*.056,p+n*.091,.445,'817968',STEEL,8)
    m.pipe(p+n*.092,p+n*.101,.276,'932219',ENAMEL,24)
    m.box(p+n*.105,axis*.156,Y*.043,n*.004,'faf1de')
    for h in [-.197,.197]:
        q=p+n*.111+Y*h
        m.pipe(q,q+n*.018,.015,PEWTER,STEEL,6)

def access(shop,fields):
    labels(shop.sheet)
    shop.model('arrowIn',[26,86,234],arrow)
    o=shop.mark(fields['entry']['position_ENH_m'])
    shop.snap('arrowIn',o,.826,posts=[[0,0,.093,1.34,0]],shade=[[0,0,.42,.81,0]])
    for i,guide in enumerate(fields['offLane']):
        o=shop.mark(guide['position_ENH_m'])
        key=['badwaterTurn','limit','fiveMiles'][i]
        shop.model(key,[38,114,323],lambda m:board(m,i))
        x=[.717,.0,.676][i]
        feet=[0.]if i==1 else [-x,x]
        shop.snap(key,o,[2.7,1.27,1.243][i],
                  posts=[[x,0,.101,1.96,0]for x in feet],
                  shade=[[x,0,.531,.672,0]for x in feet])
    for k,g in enumerate(fields['gates']):
        key='arm'+str(k)
        hi=shop.mark(g['topAxis_ENH_m'])
        low=shop.mark(g['ground_ENH_m'])
        foot=np.mean(low,axis=0)
        shop.model(key,[37,98,261],lambda m:arm(m,hi-foot,low-foot,k==0))
        shop.snap(key,foot,posts=[[x,z,.092,1.,1]for x,y,z in low-foot],
                  shade=[[x,z,.45,.61,0]for x,y,z in low-foot])


def curb_line(s,fields):
    return s.to_local(np.array(fields['firstHill']['kerb_ENH_m'])[:,:2])

def stalls(s,plate,fields):
    a=curb_line(s,fields)
    # 60 degree dividers against the southeast edge. Their spacing and
    # length are estimates. Leave the approach to the footway clear.
    d=lengths(a)[-1]
    for t in np.linspace(2.27,d-2.12,19):
        p=at(a,t)
        if np.linalg.norm(p-s.to_local(s.source('field-controls.json')['firstHill']['footwayApronIntersection_EN_m']))<2.:continue
        u=norm(at(a,t+.29)-at(a,t-.29))
        v=u[::-1]*[-1,1]
        plate.line([p-v*.265,p-u*2.10-v*4.031],.106,(255,206,0))

def kerb(m,p):
    for j in range(4):
        a=p[0]+(p[1]-p[0])*(j*.25+.001)
        b=p[0]+(p[1]-p[0])*((j+1)*.25-.001)
        m.span(a-Y*.108,b-Y*.108,.474,.209,'625755',BASALT,Y,.047)
        m.span(a+Y*.129,b+Y*.129,.061,.202,'7a6d63',BASALT,Y,.104)
        if m.close:
            d=norm(b-a)
            m.span(a+Y*.104,a+Y*.104+d*.025,.061,.21,'544846',BASALT)

def shoulder(shop,fields):
    from desert_models import geode
    a=curb_line(shop.s,fields)
    h=np.array(fields['firstHill']['kerb_ENH_m'])[:,2]
    for i in range(len(a)-1):
        key='kerb'+str(i)
        p=np.c_[a[i:i+2,0],h[i:i+2]-shop.s.h,a[i:i+2,1]]
        center=np.mean(p,axis=0)
        size=np.linalg.norm(p[1]-p[0])
        shop.model(key,[21,84,217],lambda m:kerb(m,p-center))
        shop.place(key,[center[0],center[2]],
                   shade=[[x,z,.351,.425,0] for x,_,z in np.linspace(p[0],p[1],1+int(size/.48))-center])
    w=shop.mark(fields['spur']['shoulderBand_ENH_m'])[:,[0,2]]
    rng=random.Random(834)
    d=1.03
    for i in range(8):
        name='palestone'+str(i)
        def shape(m):
            geo=Model()
            geode(geo,'ARTD',m.lod,16+i,O,[.72+.15*cos(i),.646+.154*sin(4*i),.516])
            # Retain the frost cracks as stone in the prop material set.
            p,f,n,c,uv=geo.output()
            c[:,3]=BASALT
            m.insert((p,f,n,c,uv),Y*.056)
        shop.model(name,[33,87,179],shape)
    while d<lengths(w)[-1]:
        x,z=at(w,d)
        shop.place('palestone'+str(rng.randrange(8)),[x,z+rng.uniform(-.267,.267)],.38+rng.uniform(-.6,.6),
                   posts=[[0,0,.301,.26,1]],shade=[[0,0,.492,.8,0]])
        d+=rng.uniform(1.36,2.96)

def build(shop):
    fields=shop.s.source('roadside.json')
    access(shop,fields)
    shoulder(shop,fields)

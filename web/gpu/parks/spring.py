"""Small areas of spring growth. A point is in metres.

References: the canes immediately right of the South sign in Brad Sutton's
photo, Paul Martinez's flowering ocotillo and Shay Spatz's poppies and
Arizona lupines near Cottonwood. See sources.md. Different levels of detail
use the same root, stem arcs and flower positions.
"""
import random
from math import pi,sin
from craft import Model,Y,face,tangent,cross,norm,rgb

SILVER = rgb('879658')
GRASS = rgb('699040')
ROSE = rgb('f03617')
FIRE = rgb('ff641d')
BARK = rgb('755136')


def petal(m,p,t,w,bend,tint,alpha,detail=True):
    """One thin folded blade, or one fluted petal of a cup."""
    n = norm(cross(t,w))
    if detail:
        k = p+t*.61+bend*.42
        r = p+t+bend
        mid = len(m.p)
        for j,(u,s,lean) in enumerate([(p,.08,-.61),(k,1.,-.24),(r,.56,.56)]):
            for side in [-1,1]:
                m.point(u+w*(s*side),norm(n+lean*norm(t)+side*norm(w)*.29),
                        tint*(.71+j*.19),alpha,(.5+side*.5,.5*j))
        for i in (mid,mid+2):
            m.f.extend([[i,i+2,i+1],[i+1,i+2,i+3]])
    else:
        end=p+t+bend
        m.quad([p-.21*w,end-w,end+w,p+.21*w],n,tint,alpha)


def plume(m,tip,up,j,lod):
    # The ring of dangling tubes opens first at the base. The buds
    # near the point are smaller and more orange.
    a = random.Random(j+711)
    u,b = tangent(up)
    t = up*a.uniform(.217,.319)
    m.tube([tip-up*.013,tip+t*.32,tip+t*.76,tip+t],
           [r*(1.+lod*.36) for r in (.012,.023,.018,.005)],ROSE,.69,5 if not lod else 4)
    count = (23,11,4)[lod]
    for k in range(count):
        f = k/count
        ang = j*1.79+k*2.399
        q = u*sin(ang+.5*pi)+b*sin(ang)
        p = tip+t*(.013+f*.941)
        span = (.075-.047*f)*a.uniform(.715,1.06)
        ray = norm(q+up*(.19+1.83*f))
        t1 = p+span*ray+up*.017
        tint = ROSE*(1.-f)+FIRE*f
        if not lod:
            opened = 1.-f**3
            m.tube([p,t1-ray*.018,t1-ray*.006,t1],
                   [.0045,.008,.008+.004*opened,.005+.011*opened],tint,.71,5,True,(.566,1.12))
            if k%2==0 and f<.86:
                side = norm(cross(up,ray))
                m.tube([t1,t1+ray*.017+side*.005],[.0021,.00093],rgb('ffab32'),.79,3)
                m.tube([t1,t1+ray*.023-side*.003],[.0016,.0008],rgb('ffd052'),.79,3)
        else:
            m.tube([p,t1],[.013,.023+.004*lod],tint,.71,3)


def ocotillo(lod):
    m = Model()
    # angle, height, outward spread, lean across the plane, flowering
    habit = [(5,3.23,.34,-.19,1),(35,3.13,.61,.21,1),(92,2.69,.73,-.21,1),
             (124,2.35,1.02,-.22,1),(161,2.22,1.04,.21,0),(203,3.15,.84,-.33,1),
             (255,2.42,.82,.39,1),(283,3.03,.35,-.17,1),(326,2.74,.78,-.39,1),
             (117,1.97,1.19,.24,1),(313,1.69,.97,.16,0),(214,1.9,1.18,.38,1),
             (265,2.74,.53,.12,0),(48,2.51,1.08,-.09,1),(22,2.21,.98,-.26,1),
             (159,2.98,.62,.16,1),(249,2.09,.78,.11,1),(64,3.49,.39,-.17,1),
             (211,1.47,.84,.22,0),(158,2.48,.41,.18,0),(68,1.84,.89,.17,0),
             (0,1.35,.62,.19,1),(303,2.01,.58,.22,0),(199,3.46,.31,-.16,0)]
    for j,(az,h,reach,turn,red) in enumerate(habit):
        if lod==2 and not red and j>8:continue
        angle = az*pi/180.
        u,v = face(angle),face(angle+.5*pi)
        r = random.Random(392+j)
        bend = r.uniform(-.25,.29)
        def at(t):
            radius = .085+reach*t+sin(pi*t)*bend+sin(t*9.17+angle)*.037
            twist = turn*(.39*t+.61*t*t)+sin(t*12.+j)*.03
            return u*radius+v*twist+Y*(-.12+h*t)
        segments = (13,7,4)[lod]
        parts = [i/segments for i in range(segments+1)]
        m.tube([at(t) for t in parts],[(.036-.026*t)*(1+.24*lod) for t in parts],
               BARK*.64+GRASS*.39,.13,(7,5,4)[lod])
        count = (52,21,7)[lod]
        tint = GRASS*r.uniform(.78,1.23)+rgb('2c180a')
        for k in range(2,count+1):
            s=(k+r.uniform(-.22,.14))/count
            orient=angle+2.3999*k
            q,w=face(orient),face(orient+.5*pi)
            size = r.uniform(.038,.061)*(1.+.44*lod)
            p=at(s)+q*(.027-.019*s)
            if not lod and k%2:
                m.tube([p,p+.058*q-.025*Y],[.004,.0002],rgb('ddb983'),.097,3)
            if k%4 or j%3:
                for side in ([1,-1] if not lod else [1]):
                    petal(m,p,(q+side*.48*w)*size*.71+Y*size,w*size*(.319+.105*lod),
                          -Y*.009,tint*(.72+.37*s+r.uniform(-.125,.092)),.47,lod==0)
        if red:
            plume(m,at(1.),norm(at(1.)-at(.85)),j,lod)
    return m.output()


def patch(purple,lod):
    m = Model()
    for j in range(7 if purple else 13):
        r = random.Random(856+j)
        angle=j*2.399
        ray,side=face(angle),face(angle+1.57)
        spread=.11+.52*(j/13)**.66
        h=r.uniform(.22,.43)+(.102 if purple else 0)
        stem=ray*spread*.64-Y*.046
        elbow=stem+ray*(spread*.206)+Y*h*.564
        cup=stem+ray*(spread*.368)+Y*h
        size=r.uniform(.91,1.18)*(1.+lod*.261)
        m.tube([stem,elbow,cup],[.008,.005,.0038],SILVER,.28,4-lod//2)
        if lod<2:
            for a in range(2 if lod else 5):
                q=face(a*2.399+angle)
                w=face(a*2.399+angle+1.57)
                t=r.uniform(.042,.176)
                p=stem+Y*t+ray*t*.29
                for k in ([-1,0,1] if not lod else [0]):
                    petal(m,p,(q+w*k*.519)*.103+Y*.108,w*.021*size,-Y*.037,
                          GRASS*.45+SILVER*.49,.52,lod==0)
        if purple:
            top=cup+Y*.226
            m.tube([cup,top],(.008 if not lod else .017),rgb('7660a4'),.725,4)
            for k in range((23,12,5)[lod]):
                f=k/(23,12,5)[lod]
                q=face(k*2.39+angle)
                w=face(k*2.39+angle+1.57)
                c=cup+Y*.216*f
                lilac=rgb('c268cb')*(1.-f)+rgb('8249bc')*f
                petal(m,c,(q*.04+Y*.047)*(1-.25*f),w*.017*size,Y*.011,lilac,.73,not lod)
                if lod==0:
                    petal(m,c+Y*.014,q*.031,w*.009,Y*.023,rgb('ffcded'),.76,False)
            continue
        up=norm(Y+.48*side*sin(j)+ray*spread*.77)
        t,b=tangent(up)
        if lod==0:m.oval(cup+up*.013,[.017,.013,.017],rgb('e79717'),.741,sides=6,segments=3)
        for n in range(4):
            d=(t,b,-t,-b)[n]
            w=(-b,t,b,-t)[n]
            petal(m,cup,d*.045*size+up*.022*size,w*.043*size,
                  up*(.021 if j%3 else .039),rgb('ffbd08') if n%2 else rgb('ffd21a'),.772,lod<2)
    return m.output()


def build(lib):
    lib.add('whip',57,[ocotillo(n) for n in range(3)])
    for name,purple in [('poppy',False),('lupine',True)]:
        lib.add(name,57,[patch(purple,n) for n in range(3)])

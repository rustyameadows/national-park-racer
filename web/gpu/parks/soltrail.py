"""Hand laid Olympic trail furniture. Geometry in metres.

The shelter is aligned in park coordinates, with the open arm to the west.
Easting runs along +X and southing along +Z. The road signs face local -Z.
"""
from random import Random
from craft import Model,X,Y,Z,rgb,norm
from entrance import title
from wawona import box

hemlock=rgb('906742')
dark=rgb('43332b')
cedar=rgb('785742')
brass=rgb('d9b078')
end=rgb('b5875a')

def shelter():
    # NPS inventory 07000712. The main room is 11 by 24 ft 6 in.
    # The open cross gable and porch are 10 ft square.
    m=Model()
    r=Random(1939)
    w,d=11*.3048/2,24.5*.3048/2
    t=10*.3048/2
    foot=-w-2*t
    def log(a,b,radius,tone=hemlock):
        v=norm(b-a)
        length=.096
        m.tube([a-v*length,a,b,b+v*length],[radius*.63,radius,radius*.991,radius*.59],
               tone*r.uniform(.79,1.095),.19,10,True)
        for base,sign in [(a,-1),(b,1)]:
            tip=base+sign*v*length
            m.tube([tip,tip+sign*v*.004],radius*.57,end*r.uniform(.57,.93),.61,8,True)
    # The round log corners overlap in alternating courses.
    box(m,-Y*.51,(w*2+.21,1.041,d*2+.21),rgb('6d6754'),.66)
    for i in range(10):
        y=Y*(.128+i*.216)
        log(y+X*w-Z*(d+.245),y+X*w+Z*(d+.245),.135,cedar*(.44+.17*abs(i-5)*.29))
        for side in [-1,1]:
            p=y+Z*side*d+Y*.088
            log(p-X*(w+.235),p+X*(w+.25),.131)
            a=y-X*w
            log(a+Z*side*(t-.095),a+Z*side*(d+.236),.135)
    for side in [-1,1]:
        for level in [.45,1.33]:
            # Timber bunk frames inside each return.
            p=Y*level+Z*side*(d-.71)
            for j in range(6):
                box(m,p+Z*((j-2.5)*.181),(w*2-.17,.07,.172),cedar*.7,.21)
            log(p-X*1.52-Z*side*.54-Y*.096,p+X*1.52-Z*side*.54-Y*.096,.084,dark)
        for sign in [-1,1]:
            o=X*sign*1.41+Z*side*(d-1.182)
            log(o+Y*.09,o+Y*1.59,.073,dark)
        p=X*foot+Z*side*t
        box(m,p-Y*.276,(.48,1.08,.48),rgb('74705a'),.64)
        log(p+Y*.29,p+Y*2.242,.178,end)
        log(p+Y*2.282-X*.55,-w*X+t*Z*side+Y*2.282,.157)
        log(Y*2.31+w*side*X-(d+.51)*Z,Y*2.31+w*side*X+(d+.51)*Z,.139)
    # The continuous boarding closes the gaps between the tapered gable logs.
    # A light lip of moss catches the weather on the porch face.
    for side in [-1,1]:
        for j in range(19):
            u=(j-9)*w/9
            y=2.23
            height=3.65-.67*abs(u)-y
            box(m,X*u+Y*(y+height/2)+Z*side*(d-.092),(.195,height+.04,.078),dark,.124)
    for j in range(19):
        u=(j-9)*t/9
        height=3.65-.67*abs(u)-2.23
        box(m,X*(foot+.069)+Y*(2.23+height/2)+Z*u,(.081,height+.04,.194),dark,.124)
    # Thin tapered vertical logs line each gable, including the porch.
    for base,along,half in [(X*foot,Z,t),(Z*d,X,w),(-Z*d,X,w)]:
        for j in range(19):
            u=(j-9)*half/9
            p=base+along*u
            y=2.278 if along is Z else 2.197
            h=3.577-.698*abs(u)
            m.tube([p+Y*(y-.076),p+Y*(y+.039),p+Y*h],[.027,.104,.105],
                   r.choice([cedar,hemlock,hemlock*.83,rgb('787440')]),.18,7,True)
    # Tuck two valleys together. Every shake has a butt edge and a
    # short overlap. Trim the west roof of the hall under the cross gable.
    for porch in [False,True]:
        along= X if porch else Z
        across= Z if porch else X
        start=foot-.64 if porch else -d-.62
        finish=0 if porch else d+.62
        log(along*start+Y*3.483,along*finish+Y*3.483,.127,dark)
        for side in [-1,1]:
            def at(q,h):
                return along*q+Y*(3.631-.685*h)+across*h*side
            for j in range(round((finish-start)/.627)+1):
                q=start+(finish-start)*j/round((finish-start)/.627)
                extent=2.19
                if porch:extent=min(-q,extent)
                if side==-1 and not porch:extent=min(abs(q),extent)
                if extent>.15:log(at(q,0)-Y*.119,at(q,extent)-Y*.119,.083,cedar)
            for i in range(9):
                a=i*.246
                b=a+.26
                left=start
                n=round((finish-left)/.274)
                for j in range(n):
                    q=left+(finish-left)*(j+.5)/n
                    if porch and q>-.23 and i>0:continue
                    if porch and -q+.226<a:continue
                    if not porch and side==-1 and abs(q)+.228<a:continue
                    b1=min(b,r.uniform(2.157,2.22))
                    p=at(q,a)+Y*(.047 if porch else .0)
                    q1=at(q,b1)+Y*((.047 if porch else .0)+r.uniform(.021,.046))
                    material=r.choice([rgb('5e4d42'),rgb('423933'),rgb('675143'),rgb('5a5044'),rgb('473d33')])
                    m.beam(p,q1,(finish-left)/n+.003,.048,material,.139,along,.037)
        m.beam(along*start+Y*3.71,along*finish+Y*3.71,.249,.061,dark,.182,across)
    # Small raised, capped roof vent over the porch in the NPS photograph.
    box(m,-X*3.02+Y*3.759,(.582,.62,.591),cedar,.12)
    for side in [-1,1]:
        a=-X*3.02+Y*4.17
        m.beam(a,a+Z*.52*side-.16*Y,1.1,.06,dark,.1,X)
    # A low curb log follows the bank down the side of the opening.
    log(-X*5.81-Y*.08-Z*2.17,-X*9.6+Y*.059-Z*2.68,.204,cedar)
    # Windfall and exposed roots across the dirt below the porch.
    log(-X*5.9-Y*.017+Z*1.93,-X*8.79+Y*.116+Z*2.34,.171,hemlock)
    for k in range(5):
        a=-X*(5.82+.716*k)-Z*2.1-Y*.025
        ps=[a]
        for j in range(7):
            ps.append(ps[-1]+Z*r.uniform(.35,.65)+X*r.uniform(-.33,.27)+Y*r.uniform(-.009,.013))
        m.tube(ps,[.084,.075,.063,.052,.055,.043,.024,.013],hemlock*.74,.16,6,True)
    return m.output()

def trailboard():
    # The small covered map stand and separate low arrow board bracket
    # the path to the forest. Keep the diagram original and non-navigational.
    m=Model()
    r=Random(191)
    for sign in [-1,1]:
        x=sign*.879*X
        m.beam(x-Y*.69,x+Y*2.39,.167,.167,cedar,.16,X)
        m.beam(x+1.918*Y,x+2.311*Y-Z*.457,.098,.109,hemlock,.15,X)
        m.beam(x+2.298*Y-.653*Z,x+2.298*Y+.653*Z,.129,.123,hemlock,.16,X)
        a=Y*2.765
        b=2.332*Y+Z*.723*sign
        m.beam(a,b,2.445,.075,cedar,.11,X)
        for i in range(12):
            for j in range(3):
                p=a+(b-a)*(j/3)+X*((i-5.5)*.201)+Y*.066
                q=p+(b-a)*.353+Y*.031
                m.beam(p,q,.204,.059,dark*r.uniform(.84,1.42),.17,X)
        for k in [-1,1]:
            m.beam(a+X*1.216*k,b+X*1.216*k,.062,.142,hemlock,.1,X)
    box(m,Y*1.428,(1.728,1.471,.135),cedar,.128)
    box(m,Y*1.427-Z*.08,(1.478,1.244,.059),dark,.147)
    title(m,'SOL DUC',1.91,-.113,.125,.156)
    box(m,Y*1.333-Z*.118,(1.319,.907,.017),rgb('dbc9a4'),.72)
    for i in range(8):
        c=rgb('86a57e') if i%2==0 else rgb('b4b179')
        a=X*(r.uniform(-.128,.291))+Y*(1.041+i*.084)-Z*.135
        b=a-X*r.uniform(.178,.424)+Y*r.uniform(-.13,.17)
        m.plate((a+b)*.5,(b-a)*.5,Y*.042,c,.74)
    for points,c in [([(.43,1.73),(.25,1.49),(.01,1.44),(-.25,1.25),(-.5,.96)],'6b8785'),
                 ([(.13,1.76),(.21,1.49),(-.27,1.39),(-.33,1.18),(-.19,.997)],'ae5433')]:
        path=[X*u+Y*v-Z*.145 for u,v in points]
        m.tube(path,.011,rgb(c),.78,5,True)
    for i in range(5):
        box(m,X*.502+Y*(1.04+.05*i)-Z*.148,(.181,.014,.009),dark,.78)
    return m.output()

def pointer():
    m=Model()
    m.beam(-Y*.578,Y*1.356,.158,.143,hemlock,.164,X)
    for y,label in [(1.327,'SOL DUC FALLS'),(1.083,'↑   TRAIL')]:
        box(m,Y*y-Z*.122,(1.68,.222,.087),dark,.129)
        title(m,label,y,-.169,.106,.108)
        for side in [-1,1]:
            p=Y*y+X*side*.77-Z*.166
            m.tube([p,p-Z*.019],.016,brass,.25,6,True)
    return m.output()

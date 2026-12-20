"""Buildings on the Black Rock campground loop.

Use the centre of the Nature Center roof as the origin. X points west
along its long wall, +Z runs down the entry stairs and zero height is
the concrete porch at 1229.17 m. See campgrounds.md for the survey.
"""
from math import sin, cos, pi, ceil
import numpy as np
from craft import Model, X,Y,Z,O,norm,rgb,cross,face
from wawona import box
from quarters import (bar, triangle, sconce, GLASS, STEEL, CAST, TRIM, PLASTER, BOARD,
                      LIGHT, IVORY, DARK, TIN, SAND, GLAZE)
from campgrounds import screw, rail, polygon
from desks import recycle, label
from facilities import opening, decal, light
from gables import gable

PINE=rgb('704d36')
BOARDING=rgb('65493b')
WAX=rgb('54382b')
SHADOW=rgb('352923')
RAKE=rgb('9c3d2a')
ROSE=rgb('b24d36')
CHEEK=rgb('d5bd98')
STEP=rgb('b6a388')
SEAL=rgb('241d1b')
IRON=rgb('383135')
RED=rgb('8f3e31')
STAIN=rgb('7c4c34')
OXIDE=rgb('653529')
TAN=rgb('c3aa85')
CENTER=-.96
RIDGE=4.45
GABLE=5.475
PANORAMA=.035
SLOPE=.369
Z0=-.28


def cornice(m,near):
    # The two planes of the cross gable meet the long ridge in a V.
    # Stop each standing seam at its valley. The shaded soffit is visible
    # from a low camera looking up through the open truss.
    origin=X*CENTER+Y*RIDGE+Z*Z0
    def fold(t,n,depth,run,front,crossing=False):
        step=.371
        count=round(depth/step)
        def pt(x,z,y=0):
            return origin+t*x+n*z+Y*(y-SLOPE*z)
        normal=norm(Y+SLOPE*n)
        def skin(l,r,lo,hi,dye):
            a,b,c,d=pt(l,0),pt(r,0),pt(r,hi),pt(l,lo)
            def cover(offset,axis,color,finish):
                vertices=[v-Y*offset for v in [a,b,c,d]]
                if np.linalg.norm(vertices[0]-vertices[-1])<.001:vertices.pop()
                if len(vertices)==4:
                    m.quad(vertices,axis,color,finish)
                else:
                    triangle(m,vertices,axis,color)
            cover(0,normal,dye,STEEL)
            cover(.103,-normal,SHADOW,BOARD)
        # A cross slope ends at the valley, then stretches to the eave.
        # Its transverse coordinate is distance along the porch, so the
        # first triangular field ends at the verge of the cross gable.
        cuts=[0.,depth]
        if front and not crossing:cuts.insert(1,GABLE)
        if crossing:cuts.insert(1,run)
        if near:
            cuts=sorted(set(cuts+[depth*i/count for i in range(1,count)]))
        for i,(l,r) in enumerate(zip(cuts,cuts[1:])):
            # Each roof owns the shorter run from the shared ridge.
            valley=crossing or (front and l<GABLE)
            lo,hi=(min(l,run),min(r,run)) if valley else (run,run)
            skin(l,r,lo,hi,ROSE*(1+.031*sin(i*1.774)))
            if not near:continue
            a,b=pt(r,0,.004),pt(r,hi,.004)
            if np.linalg.norm(b-a)<.057:continue
            m.plate((a+b)*.5+normal*.017,t*.012,(b-a)*.5,ROSE*1.19,TRIM)
            for side in (-1,1):
                q=(a+b)*.5+side*t*.014+normal*.008
                m.plate(q,normal*.01-t*side*.002,(b-a)*.5,RAKE*.87,STEEL)
            if i%3==1:
                m.tube([b-normal*.016-n*.071,b+normal*.023-n*.071],.011,DARK,STEEL,5,True)
        def rim(a,b,tint):
            m.beam(a-.076*Y,b-.076*Y,.161,.08,tint,STEEL,guide=Y,chamfer=.066)
            if near:
                m.beam(a-.164*Y,b-.164*Y,.033,.066,tint*.554,BOARD,guide=Y)
                m.beam(a+.01*Y,b+.01*Y,.029,.092,tint*1.21,TRIM,guide=Y)
        rim(pt(depth,0),pt(depth,run),RAKE)
        rim(pt(run if crossing else GABLE if front else 0,run),pt(depth,run),RAKE)
        if crossing:
            # Raking fascia and open timber truss over the entry.
            a,b=pt(depth-.123,0,-.156),pt(depth-.123,run,-.156)
            m.beam(a,b,.145,.157,BOARDING,BOARD,guide=Y)
        if near:
            for v in np.arange(.37,depth,.647):
                finish=run
                if (crossing and v<run) or (front and not crossing and v<GABLE):continue
                a,b=pt(v,finish-.843,-.153),pt(v,finish-.07,-.153)
                m.beam(a,b,.119,.065,WAX,BOARD,guide=Y)
    for side in (-1,1):
        t=X*side
        depth=16.92-CENTER*side
        fold(t,Z,depth,5.65,True)
        fold(t,-Z,depth,5.70,False)
        fold(Z,t,7.48,GABLE,True,True)
        a,b=origin,origin+(t+Z-SLOPE*Y)*GABLE
        m.beam(a+.018*Y,b+.018*Y,.048,.168,RAKE*.869,TRIM,guide=Y)
        # The narrow strip of main roof outside each valley line.
        a=b-.165*Y
        m.beam(a,a+(Z-SLOPE*Y)*.175,.137,.079,SHADOW,BOARD,guide=Y)
    for axis,left,right in [(X,-16.92-CENTER,16.92-CENTER),(Z,0,7.48)]:
        a,b=origin+axis*left,origin+axis*right
        m.beam(a+.02*Y,b+.02*Y,.083,.213,RAKE*1.076,TRIM,guide=Y)
    if near:
        for x,z,h,r in [(-12,-3.6,.37,.067),(8.91,-3.72,.54,.1),(14.07,1.65,.42,.061),(-7.56,-1.07,.41,.047)]:
            a=X*x+Z*(z+Z0)+Y*(RIDGE-abs(z)*SLOPE)
            m.tube([a-Y*.11,a+Y*.09],[r*2.,r],RAKE*.76,STEEL,9,True)
            m.tube([a,a+Y*h],r,OXIDE,STEEL,9,True)
            m.tube([a+Y*h,a+Y*(h+.04)],[r*1.33,r*.8],RED,TRIM,9,True)


def walls(m,near):
    box(m,-Y*.413-Z*.231,(32.12,.836,9.32),rgb('806d57'),CAST)
    # End walls follow the actual 0.369 rise. Maintain a lower shadow
    # line where the exposed rafters cross the horizontal clapboards.
    for side in (-1,1):
        t,n=X*side,Z*side
        f=Z*(4.436 if side>0 else -4.891)
        m.plate(f+Y*1.306,t*16.07,Y*1.322,WAX,BOARD)
        if near:
            for j in range(14):
                h=.189
                p=f+Y*(j+.5)*h+n*.009
                color=BOARDING*(.929+.061*cos(j*2.01))
                m.plate(p,t*16.074,Y*.095-n*.013,color,BOARD)
                m.plate(p-Y*.093,t*16.074,n*.014,SHADOW*.731,BOARD)
        a=X*16.07*side
        mid=a+Z*Z0
        t=-Z*side
        for j in range(23 if near else 1):
            h=.189 if near else 2.49
            z=min(4.62,(RIDGE-.173-h*(j+.49))/SLOPE)
            if z<=.097:continue
            p=mid+Y*(j+.5)*h+a*.00056
            m.plate(p,t*z,Y*(h*.5015)-X*(.013*side),BOARDING*(.943+.061*cos(j*2.01)),BOARD)
            if near:m.plate(p-Y*.093,t*z,X*(.014*side),SHADOW*.732,BOARD)
        triangle(m,[mid-Z*4.72+Y*2.45,mid+Z*4.72+Y*2.45,mid+Y*4.35],X*side,SHADOW)
        box(m,mid+Y*1.22-X*side*.091,(.16,2.52,9.22),WAX,BOARD)
        for z in (-4.858,4.423):
            box(m,a+Y*1.278+Z*z,(.118,2.65,.135),BOARDING*1.14,BOARD)
    # Fill triangle behind the cross gable. The open end remains clear.
    p=X*CENTER+Z*4.436
    triangle(m,[p-X*5.1+Y*2.49,p+X*5.1+Y*2.49,p+Y*4.342],Z,WAX)
    if near:
        for j in range(14,23):
            h=.189
            w=(RIDGE-.13-h*(j+.49))/SLOPE
            if w<.073:continue
            m.plate(p+Y*(j+.5)*h+Z*.009,X*w,Y*.095-Z*.013,BOARDING*.823,BOARD)
        # Corner rain leaders and brass expansion bands.
        for x,z in [(-15.74,4.49),(15.74,-4.945),(6.33,4.49),(-7.78,4.49)]:
            a=X*x+Z*z
            s=1 if z>0 else -1
            m.tube([a+s*Z*.313+Y*.121,a+s*Z*.04+Y*.226,a+s*Z*.04+2.02*Y,
                    a+s*Z*.78+Y*2.181],.041,BOARDING,STEEL,8,True)
            for h in (.47,1.86):
                m.tube([a+s*Z*.04+Y*h,a+s*Z*.04+Y*(h+.044)],.048,STAIN,STEEL,8,True)


def pane(m,p,t,n,w,h,near,window=True,pale=False):
    # A dark frame, clay red bead and deep sill around each opening.
    bar(m,p+n*.039,t,n,w+.139,h+.149,.089,SEAL,STEEL)
    bar(m,p+n*.072,t,n,w+.099,h+.112,.066,RED,TRIM)
    bar(m,p+n*.116,t,n,w+.028,h+.036,.026,SEAL,STEEL)
    if window:
        bar(m,p+n*.128,t,n,w,h,.013,GLAZE if not pale else rgb('54656a'),PANORAMA if n[2]>.9 and not pale else GLASS)
        bar(m,p+n*.154,t,n,.043,h+.021,.054,SEAL,STEEL)
    if near:
        for sign in (-1,1):
            bar(m,p+n*.142+t*(.5*w*sign),t,n,.029,h+.038,.033,OXIDE,TRIM)
            bar(m,p+n*.143+Y*(.5*h*sign),t,n,w,.027,.034,OXIDE,TRIM)
        bar(m,p-Y*(.5*h+.059)+n*.137,t,n,w+.142,.023,.157,RAKE*.956,STEEL)
        bar(m,p-Y*(.5*h+.07)+n*.21,t,n,w+.142,.018,.02,OXIDE,STEEL)
        if pale:
            for j in range(1,round(w/.092)):
                q=p+n*.136+t*(j*.092-w*.5)
                m.plate(q,t*.043-n*.007,Y*(h*.493),rgb('b6afa2')*(.81+.059*sin(j*.66)),PLASTER)
        if window:
            # Thin divider on the lower third and the small latching handle.
            if h>1.45:bar(m,p-Y*(h*.212)+n*.147,t,n,w,.027,.036,SEAL,STEEL)
            bar(m,p-Y*(h*.19)+n*.189,t,n,.016,.127,.026,STAIN,TRIM)


def entry(m,x,near):
    a=X*x+Z*4.531
    box(m,a+Y*1.078,(1.067,2.156,.103),WAX*.73,BOARD)
    box(m,a+Y*1.035+Z*.058,(.928,2.052,.071),BOARDING*1.166,BOARD)
    box(m,a+Y*1.534+Z*.096,(.78,.897,.022),SEAL,STEEL)
    box(m,a+Y*1.534+Z*.109,(.711,.83,.013),GLAZE,PANORAMA)
    box(m,a+Y*.02+Z*.077,(1.002,.041,.265),TIN,STEEL)
    if not near:return
    for i in (-1,1):
        box(m,a+Y*1.534+Z*.126+i*Y*.139,(.751,.027,.038),WAX,BOARD)
        box(m,a+Y*1.534+Z*.126+i*X*.116,(.024,.863,.038),WAX,BOARD)
        m.beam(a+Y*.165+Z*.113+X*.34*i,a+Y*.934+Z*.113-X*.34*i,.064,.027,
               STAIN,BOARD,guide=Y,chamfer=.051)
        box(m,a+Z*.111+Y*(.555+i*.398),(.793,.056,.024),STAIN,BOARD)
        box(m,a+Z*.112+Y*.556+X*(i*.376),(.052,.811,.031),STAIN,BOARD)
    p=a-X*.399+Y*1.045+Z*.121
    box(m,p,(.071,.215,.018),SEAL,STEEL)
    m.tube([p+Y*.057,p+Z*.046+Y*.057],.023,TIN,TRIM,7,True)
    m.tube([p+Y*.039+Z*.045,p+Z*.092+Y*.025,p+Z*.096+X*.133+Y*.023],.016,
           TIN*.8,TRIM,7,True)
    for y in (.237,1.06,1.873):
        b=a+X*.466+Y*y+Z*.118
        m.tube([b,b+Y*.126],.014,TIN*.731,STEEL,7,True)


def trailmap(m,p,w,h,near,lean=0):
    def area(x,y,z,width,height,tint):
        q=p+X*x+(Y-Z*lean)*y+Z*z
        m.plate(q,X*(width*.5),(Y-Z*lean)*(height*.5),tint,PLASTER)
    if lean:
        m.beam(p-(Y-Z*lean)*(h*.5),p+(Y-Z*lean)*(h*.5),w+.032,.076,WAX,BOARD,guide=X)
    else:box(m,p,(w+.103,h+.103,.074),SEAL,STEEL)
    area(0,0,.051,w,h,rgb('eadab1'))
    area(0,h*.433,.054,w,h*.137,rgb('292c26'))
    if not near:return
    # PARKBOUND visitor map. Trace the campground roads on the wall
    # panel and one easel. The other easel shows a silhouette of the hills and trees.
    detail=lean and p[0]>1.96
    def draw(screen):
        pts=[]
        for x,z in screen:
            v=(.322-z*.619)*h
            pts.append(p+X*((x-.5)*w*.873)+(Y-Z*lean)*v+Z*.061)
        return pts
    def print_line(line,r,ink):
        m.tube(draw(line),r,ink,TRIM,4)
    if detail:
        # View looking northwest over the row of hills.
        skyline=[(.04,.43),(.17,.29),(.33,.404),(.428,.32),(.514,.339),(.601,.241),
                 (.709,.19),(.772,.225),(.82,.301),(.884,.264),(.956,.351)]
        for (a,b),(c,d) in zip(skyline,skyline[1:]):
            m.quad(draw([(a,b),(c,d),(c,.796),(a,.796)]),norm(Z+Y*lean),rgb('a8916b'),TRIM)
        a,b=draw([(.15,.687),(.89,.687)])
        m.beam(a+Z*.008,b+Z*.008,.043,.012,rgb('796649'),TRIM,guide=Y)
        for x in (.22,.49,.72):
            q=draw([(x,.66)])[0]+Z*.013
            m.tube([q,q+.158*(Y-Z*lean)],.007,SHADOW,TRIM,5)
            for k in [-1,1]:
                a=q+.074*(Y-Z*lean)
                b=a+X*(.024*k)+.018*Y
                m.tube([a,b,b+.037*(Y-Z*lean)],.006,SHADOW,TRIM,4)
    else:
        area(-.013*w,-.014*h,.053,w*.269,h*.558,rgb('ccc894'))
        # North at top. Label shortened because the folding cases overlap.
        for points in [
         [(95,319),(197,314),(199,434),(192,536),(184,581),(83,605),(110,394),(95,319)],
         [(142,318),(138,372),(143,474),(122,589)],
         [(202,436),(293,461),(334,494),(345,585),(290,620),(220,613),(180,584)],
         [(192,547),(274,544),(305,558),(345,535)],
         [(214,607),(205,668),(166,817),(181,906),(245,891),(261,806),(335,687),(367,606)],
         [(124,582),(110,751),(105,794),(171,824),(229,893),(398,884),(468,813),(567,706),(580,673),(576,559)],
         [(268,621),(251,690),(213,765),(193,837),(240,888)],
         [(335,494),(369,430),(402,382),(481,342),(550,307),(641,231)],
         [(345,588),(395,615),(445,598),(484,588),(526,565),(576,561),(577,496),(567,448),(588,317),(550,306)],
         [(470,345),(455,439),(431,536),(447,597),(393,716),(409,873)],
         [(515,324),(509,422),(484,549),(505,576),(508,674),(457,803)]]:
            print_line([((x-55)/610,(z-209)/738)for x,z in points],.0057*min(w,h),rgb('725d47'))
        a=draw([(.348,.479)])[0]+Z*.011
        m.tube([a,a+Z*.009],.023,rgb('a23221'),TRIM,9,True)
    for i in range(3):
        for j in range(2):
            area((j*2-1)*w*.233,h*(-.366-.029*i),.057,w*(.357-.027*i),.008,rgb('877e69'))
    if not lean:
        label(m,p+Y*(h*.432)+Z*.057,'BLACK ROCK',w*.62,h*.052)
        for x in (-1,1):screw(m,p+X*x*(w*.5+.023)+Z*.037)


def bulletin(m,x,w,near):
    p=X*x+Y*1.336+Z*4.54
    box(m,p,(w,1.3,.085),WAX,BOARD)
    box(m,p+Z*.049,(w-.081,1.195,.05),DARK,BOARD)
    if near:
        for i in range(5):
            for j in (-1,1):
                b=p+Z*.082+Y*(j*.263+.016*sin(i*6.7))+X*(w*(i-2)*.179)
                c=(rgb('ded9bf') if (i+j*3)%4 else TAN)
                m.plate(b,X*(w*.079),Y*.236,c,PLASTER)
                m.plate(b+Z*.005+Y*.136,X*(w*.055),Y*.012,DARK,PLASTER)
                for k in range(5):
                    m.plate(b+Z*.008+Y*(.062-.042*k),X*w*(.044+.012*sin(k*2.14)),Y*.004,PINE,PLASTER)
                if j<0 and i==2:
                    m.plate(b+Z*.012-Y*.052,X*(w*.068),Y*.137,rgb('768c7c'),PLASTER)
        box(m,p+Z*.121,(.042,1.25,.054),SEAL,STEEL)
        for s in (-1,1):box(m,p+Z*.094+Y*.61*s,(w,.039,.071),WAX,BOARD)
    else:
        box(m,p+Z*.087,(w-.219,.995,.012),rgb('c6c4ab'),PLASTER)


def facade(m,near):
    # Current paint from the west parking approach. The older view from
    # the opposite corner supplies the opening rhythm and porch geometry.
    for x,w,y,h in [(-13.97,1.94,1.534,1.019),(-10.22,1.87,1.54,1.042),
                    (-7.68,1.45,1.53,1.034),(-4.54,2.03,1.15,1.89),
                    (6.626,1.78,1.519,1.054),(10.281,1.94,1.531,1.038),
                    (14.014,1.92,1.54,1.049)]:
        pane(m,X*x+Y*y+Z*4.436,X,Z,w,h,near,True,x==-4.54)
    for x in (-2.735,-.376):
        entry(m,x,near)
    trailmap(m,-1.559*X+1.534*Y+Z*4.541,.89,.956,near)
    bulletin(m,1.796,2.109,near)
    sconce(m,X*.417+Y*1.843+Z*4.578,X,Z,near)
    sconce(m,X*12.12+Y*2.084+Z*4.482,X,Z,near)
    entry(m,4.199,near)
    if near:
        for x in [2.57,1.37]:
            trailmap(m,X*x+Y*.683+Z*6.013,1.061,1.205,near,.367)
        box(m,X*.412+Y*1.304+Z*4.518,(.182,.115,.113),TIN,STEEL)
        for x in (-2.38,.394,-13.17):
            m.tube([X*x+Y*1.923+Z*4.499,X*x+Y*2.553+Z*4.499],.019,WAX,STEEL,6)
    for side in (-1,1):
        t,n=-Z*side,X*side
        for z in (-2.29,2.44):
            pane(m,Z*z+Y*1.524+n*16.08,t,n,1.756,1.044,near)
    for i,x in enumerate([-13.69,-9.55,-6.94,.521,6.31,12.654]):
        pane(m,X*x+Y*1.529-Z*4.91,-X,-Z,1.71,1.041,near,True,i==4)
    opening(m,-X*3.86-Z*4.986,-X,-Z,.924,2.083,WAX,near)
    opening(m,X*9.24-Z*4.986,-X,-Z,.917,2.083,WAX,near)


def porch(m,near):
    # Front approach. A level three-metre porch, six risers and a
    # continuous west sidewalk, edged in cream concrete block.
    p=X*CENTER
    box(m,p+Z*5.683-Y*.397,(10.325,.794,2.805),STEP,CAST)
    box(m,p+Z*5.73-Y*.081,(10.371,.158,2.707),CHEEK,CAST)
    box(m,p+Z*7.048-Y*.329,(10.287,.41,.114),CHEEK*.873,CAST)
    for i in range(6):
        z=7.078+(i+.5)*.587
        y=-(i+1)*.18
        q=X*(-1.181)+Z*z+Y*y
        box(m,q-Y*.141,(3.815,.282,.594),STEP*(1-.018*sin(i*2.71)),CAST)
        if near:
            rail(m,q+Z*.277-Y*.021,3.784,.041,.064,STEP*1.15)
            box(m,q+Z*.304-Y*.059,(3.782,.031,.01),STEP*.724,CAST)
    for u in [-3.127,.765]:
        # The rear course is buried and the visible joint count grows
        # toward the bottom step.
        b=X*u+Z*8.91
        box(m,b-Y*.467,(.211,1.608,3.986),CHEEK*.756,CAST)
        box(m,b+Y*.375,(.244,.084,4.006),CHEEK,CAST)
        if near:
            for i in range(8):
                for j in range(-5,6):
                    x=j*.396+(i%2)*.198
                    lo=max(x-.198,-1.995)
                    hi=min(x+.198,1.995)
                    if hi-lo<.059:continue
                    q=b+Y*(.228-i*.196)+Z*(.5*(lo+hi))
                    box(m,q,(.217,.193,hi-lo-.005),CHEEK*(.962+.041*sin(i*6.97-j*1.162)),CAST)
    if near:
        box(m,p+Z*7.107-Y*.007,(3.64,.022,.072),STEP*1.21,CAST)
        for x in [-5.02,-2.96,-.63,1.55,3.91]:
            m.plate(X*x+Y*.004+Z*5.897,X*.005,Z*1.176,SHADOW,CAST)
        for z in (7.36,8.904,10.46):
            for x in [-3.123,.765]:
                m.plate(X*x+Y*.419+Z*z,X*.117,Z*.004,SHADOW*1.22,PLASTER)
    # Center rail, including its short horizontal returns.
    b=X*(-1.172)
    path=[(6.354,0),(6.354,.91),(6.371,.951),(6.418,.974),(7.002,.974),
          (7.085,.956),(10.475,-.084),(10.574,-.101),(11.03,-.101),
          (11.114,-.127),(11.16,-.195),(11.16,-1.167)]
    m.tube([b+Z*z+Y*y for z,y in path],.032,IRON,STEEL,9 if near else 5,True)
    if near:
        for z,y in [(6.36,0),(11.16,-1.105)]:
            c=b+Z*z+Y*y
            m.tube([c-Y*.037,c+Y*.049],.073,IRON,STEEL,9,True)
    # Flagstaff gable with dark truss and paired posts.
    q=p+Z*6.951
    rail(m,q+Y*2.444,10.083,.183,.149,WAX,BOARD)
    for i in (-1,1):
        t=q+X*(4.932*i)
        box(m,t+Y*1.237,(.109,2.481,.102),WAX,BOARD)
        box(m,t+Y*.115,(.131,.252,.13),OXIDE,STEEL)
        a=t-X*(.883*i)
        box(m,a+Y*1.425,(.081,2.841,.097),BOARDING,BOARD)
        m.beam(t-Z*.051+Y*2.462,q+Y*4.276-Z*.051,.155,.159,BOARDING,BOARD,guide=Y)
        if near:
            m.beam(t+Y*2.36,t+Y*2.36-Z*2.53,.135,.114,WAX,BOARD,guide=Y)
            for y in (.108,.216,2.39):screw(m,t+Y*y+Z*.076,Z,.012)
            for j in range(7):
                x=(.31+j*.6)*i
                a=q+X*x+Y*(4.267-abs(x)*SLOPE)
                box(m,a-1.31*Z,(.551,.045,2.493),WAX*(.86+.04*j),BOARD)
    box(m,q+Y*3.35,(.073,1.81,.109),PINE,BOARD)
    box(m,q+Y*2.296+Z*.069,(1.432,.228,.145),PINE,BOARD)
    if near:
        m.tube([q+Z*.116+X*d+Y*h for d,h in [(-2.532,2.494),(-.616,2.494),(-.469,2.443),(-.183,2.443),
                                                (-.059,2.512),(-.059,2.894)]],.012,IRON,STEEL,6)
        box(m,q-Z*1.066+Y*3.201,(.34,.11,.287),DARK,STEEL)
        box(m,q-Z*1.066+Y*3.13,(.277,.06,.256),IVORY,LIGHT)
        for x in (0,.89,1.91):
            box(m,p+X*x+Z*7.102-Y*.19,(.021,.121,.016),WAX,BOARD)


def annex(m,near):
    # Level approach from west end, shallow wrapped curb at opposite end.
    polygon(m,[(4.146,4.317),(16.287,4.317),(16.287,2.38),(18.712,2.38),(18.39,4.61),
               (17.991,5.454),(17.18,6.133),(16.47,6.53),(15.632,6.691),(4.146,6.691)],
            -.051,.629,STEP)
    box(m,8.203*X+9.49*Z-Y*.354,(2.544,.65,1.229),CHEEK,CAST)
    box(m,8.203*X+9.49*Z+Y*.026,(2.587,.114,1.258),rgb('796152'),CAST)
    box(m,2.752*X+11.045*Z-1.17*Y,(4.022,.568,1.296),STEP,CAST)
    # Power unit and conduit on the short gable.
    a=X*16.638+Z*.031
    box(m,a+Y*2.68,(1.133,.933,1.53),rgb('847465'),STEEL)
    box(m,a+Y*2.624+X*.552,(.133,.846,1.42),rgb('a3917c'),STEEL)
    box(m,a+Y*2.81-X*.43,(.577,1.178,1.42),SHADOW,STEEL)
    b=X*16.932+Z*2.916
    box(m,b+Y*.398,(.579,.99,1.136),rgb('ccbea0'),STEEL)
    if near:
        for x in [4.471,6.452,8.451,10.493,12.55,14.558,16.369]:
            m.plate(X*x+Z*5.577-Y*.047,X*.007,-Z*1.111,PINE,CAST)
        for i in range(18):
            p=a+X*.628+Y*(2.264+i*.042)
            m.plate(p,Y*.018+X*.016,Z*.654,rgb('8b8075'),STEEL)
        for t in (-.05,.05):
            p=X*16.183+Z*(.528+t)
            m.tube([a-X*.217+Z*(.492+t)+Y*2.22,p+Y*2.14,p+Y*.194,
                    b+Z*(-.523+t)+Y*.153],.023,SEAL,STEEL,7)
        p=b+X*.304+Y*.421-Z*.094
        m.tube([p-X*.048,p],.366,IRON,STEEL,18,True)
        for i in range(13):
            h=.054*(i-6)
            d=(.363**2-h*h)**.5
            bar(m,p+X*.008+Y*h,Z,X,2*d,.013,.014,TIN,STEEL)
        c=X*19.35+Z*.72
        m.tube([c-Y*.55,c+Y*1.341],.038,IRON,STEEL,7,True)
        for s in (-1,1):
            d=X*8.202+Z*(9.49+.616*s)
            for v in (-.216,-.403,-.581):
                m.plate(d+Y*v,X*1.274,Y*.0033,STEP*.724,PLASTER)


def nature(near):
    m=Model()
    cornice(m,near)
    walls(m,near)
    facade(m,near)
    porch(m,near)
    annex(m,near)
    return m.output()


def recovery(near):
    m=Model()
    for x,color in [(-.771,rgb('b9ad91')),(0,rgb('bba987')),(.771,rgb('33566a'))]:
        p=X*x
        box(m,p+Y*.512,(.713,1.08,.689),color,STEEL)
        for y,c in [(.044,color*.767),(.961,IRON),(1.096,IRON*1.3)]:
            box(m,p+Y*y,(.727,.059,.708),c,TRIM)
        box(m,p+Y*.979+Z*.341,(.611,.169,.058),SEAL,STEEL)
        box(m,p+Y*1.088+Z*.34,(.738,.063,.179),IRON,STEEL)
        if near:
            m.plate(p+Z*.349+Y*.703,X*.293,Y*.089,IVORY,PLASTER)
            recycle(m,p+Y*.376+Z*.352,.139)
            label(m,p+Y*.704+Z*.358,'RECYCLE',.461,.082,IRON)
            for side in [-1,1]:
                screw(m,p+Y*.571+X*.267*side+Z*.344)
                box(m,p+Y*.521+X*.332*side,(.023,.839,.712),color*.76,TRIM)
    # Front-wheel rack to the west of the bins.
    for i in range(4):
        a=X*(1.512+i*.25)
        m.tube([a+Z*.452,a+Z*.452+Y*.649,a+Z*.404+Y*.712,a-Z*.356+Y*.712,
                a-Z*.419+Y*.623,a-Z*.419],.017,TIN,TRIM,6,True)
    for s in (-1,1):
        a=X*1.89+Z*(s*.371)
        rail(m,a+Y*.039,1.01,.071,.062,IRON,STEEL)
    return m.output()


def pole(near):
    m=Model()
    polygon(m,[(-.942,-.793),(.81,-.739),(.963,-.51),(1.01,.666),
               (.864,.78),(-.941,.809),(-1.029,.631)],.322,.853,STEP)
    box(m,.34*Y,(1.98,.089,1.552),TAN,CAST)
    m.tube([Y*.361,Y*.53,Y*.694],[.154,.148,.08],rgb('938d84'),STEEL,9,True)
    m.tube([Y*.52,Y*7.53,Y*8.178],[.061,.039,.037],TIN,TRIM,9,True)
    if near:
        m.oval(Y*8.212,(.069,.07,.069),rgb('cc9b45'),TRIM,sides=10,segments=7)
        m.tube([Y*1.33+X*.061,Y*1.33+X*.109,Y*1.574+X*.109],.013,TIN,STEEL,6,True)
        for s in [-1,1]:
            m.tube([Y*1.38+X*.095+Z*(s*.009),Y*8.147+X*.078+Z*(s*.039)],.005,TIN,TRIM,4)
        for i in range(4):
            m.tube([Y*.377+face(i*pi*.5)*.191,Y*.403+face(i*pi*.5)*.191],.047,IRON,STEEL,6,True)
    return m.output()


def return_wall(near):
    # A two-stretcher run of split-face CMU. Section is one metre from
    # middle of joint to middle of joint, slab surface at local zero.
    m=Model()
    box(m,-Y*.681,(1.01,1.21,.241),rgb('a89474'),CAST)
    box(m,-Y*.041,(1.003,.082,.297),CHEEK*.98,CAST)
    if near:
        for i in range(6):
            for j in range(3):
                x=-.5+.501*j-.252*(i%2)
                low,high=max(-.5,x),min(.5,x+.5)
                if high-low<.01:continue
                b=X*(.5*(low+high))-Y*(.189+i*.196)
                box(m,b,(high-low-.003,.192,.268),CHEEK*(.965+.032*sin(18.3*i+j)),CAST)
    return m.output()


def build(lib):
    for name,fn in [('House',nature),('Pole',pole),('Reuse',recovery),('Wall',return_wall)]:
        lib.add('black'+name,56,[fn(near) for near in (True,False)])

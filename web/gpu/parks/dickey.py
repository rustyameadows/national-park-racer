"""Dickey River bridge on Mora Road, looking down the road to Rialto.

The local X axis points toward the east approach. Length and width
follow HAER WA-166. Height and heading come from the bridge deck
returns on USGS 47124H5306. See mora.js and sources.md.
"""
from craft import Model, X, Y, Z, rgb, unit
from wawona import box

HALF = 112 * .3048
WIDTH = 30.5 * .3048
GIRDER = rgb('8f8877')
WING = rgb('a19988')
DECK = rgb('948e84')
RAIL = rgb('948878')
IRON = rgb('534b43')


def beam(m,x,y,z,span,w,h,tint,ink):
    box(m,X*x+Y*y+Z*z,(span,h,w),tint,ink)


def crossing():
    m=Model()
    # Crown the wheel lanes together, with continuous curb castings at
    # either edge. Use separate road panels for the lit top and soffit.
    run=2*HALF/36
    for i in range(36):
        x=-HALF+(i+.5)*run
        beam(m,x,-.115,0,run+.0003,WIDTH,.23,DECK,.02)
        beam(m,x,-.627,0,run+.002,WIDTH-1.1,.805,GIRDER,.253)
        for side in (-1,1):
            beam(m,x,.105,4.41*side,run+.0002,.459,.21,rgb('b9b39f'),.216)
            beam(m,x,-.236,4.452*side,run+.002,.39,.081,GIRDER,.225)
            for center,thick in ((.48,.148),(.792,.127),(1.102,.126)):
                beam(m,x,center,4.268*side,run+.001,.144,thick,RAIL,.615)
                beam(m,x,center+thick*.44,4.252*side,run+.001,.176,.029,rgb('b3a68c'),.6)
    # Side posts, base plates, bolted joints and reflectors.
    for i in range(25):
        x=(i/12-1)*(HALF-.21)
        for side in (-1,1):
            v=4.414*side
            beam(m,x,.24,v,.369,.307,.066,IRON,.55)
            beam(m,x,.718,v,.169,.182,.95,RAIL,.59)
            beam(m,x,1.198,v,.197,.203,.041,rgb('b9b098'),.59)
            beam(m,x,.67,v,.058,.205,.812,rgb('6a6359'),.575)
            for z in (-.132,.132):
                beam(m,x+z,.285,v,.048,.061,.051,IRON,.57)
            if i%4==0:
                beam(m,x,.747,4.161*side,.09,.066,.19,IRON,.57)
                beam(m,x,.784,4.165*side,.097,.072,.071,rgb('ffd86d'),.94)
            if i%12==0:
                for y in (.48,.79,1.104):
                    beam(m,x,y,4.184*side,.522,.044,.133,IRON,.539)
                    for t in (-.162,.162):
                        beam(m,x+t,y,4.155*side,.041,.021,.043,rgb('d4b996'),.64)
    # The west pier sits above the drift line. The feet carry down into
    # the riverbed so at low water there is no exposed seam.
    for side in (-1,1):
        x=HALF/3*side
        beam(m,x,-1.316,0,1.19,8.27,.637,GIRDER,.245)
        for z in (-2.85,0,2.85):
            m.tube([X*x+Z*z-Y*8.29,X*x+Z*z-Y*1.44],[.58,.57],GIRDER,.26,12,True)
        for z in (-3.,-1.5,0.,1.5,3.):
            beam(m,x,-1,z,.805,1.144,.39,IRON,.5)
        # Expansion joint and flared approach rails.
        beam(m,(HALF-.18)*side,.003,0,.076,8.54,.006,IRON,.575)
        beam(m,(HALF-.355)*side,-2.491,0,.624,WIDTH,4.624,WING,.276)
        for flank in (-1,1):
            anchor=X*(HALF-.07)*side+Z*4.35*flank
            for j in range(4):
                point=anchor+X*side*(1.42*j+.44)+Z*flank*.123*j
                box(m,point-Y*.283,(.233,2.06,.178),RAIL,.559)
                box(m,point+Y*.757,(.245,.061,.215),rgb('96836b'),.55)
            for y in (.39,.507,.612):
                a=anchor+Y*y-Z*.102*flank
                b=a+X*5.59*side+Z*.463*flank
                m.beam(a,b,.111,.14,RAIL,.648)
            pos=anchor+X*.079*side+Y*.984
            box(m,pos,(.054,.647,.292),IRON,.575)
            box(m,pos+X*.03*side,(.015,.606,.266),rgb('f3ac37'),.884)
            for y in (-.191,0,.191):
                m.plate(pos+X*.04*side+Y*y,Y*.041,(Z+Y*.61*flank)*.13,rgb('322e2a'),.548)
    p,f,n,c,uv=m.output()
    xx=p[:,0]
    p[:,1]-=.002062*xx+.00119657*xx**2
    n[:,0]+=(.002062+.00239314*xx)*n[:,1]
    return p,f,unit(n),c,uv


def build(lib):
    lib.add('dickey',48,[crossing()])

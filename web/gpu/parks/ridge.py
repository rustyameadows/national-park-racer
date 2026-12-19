"""Hand-laid masonry for the switchbacks and weathered trail benches.

The stones follow a rising cap. Course boundaries step independently of the
paving so the crown breaks the light at the scale of individual stones.
"""
import random
from craft import Model, X, Y, Z, rgb
from wawona import box
from glacier import stone

BED = rgb('554e46')
BASALT = tuple(rgb(col) for col in ('73695a','8a7d6e','a8957d','96775c','8b8274','b6a087','73685f','928578'))
CEDAR = rgb('936848')
STEEL = rgb('443b33')


def wall(seed, fine=True):
    r=random.Random(seed)
    m=Model()
    box(m,-.294*Y,(2.035,1.847,.442),BED,.59,.194)
    if not fine:
        box(m,.657*Y,(2.046,.16,.591),BASALT[3],.579,.194)
        return m.output()
    # Both front and back have returns. The second face is exposed where
    # the wall feathers out into a hillside, or if approached on foot.
    for side in (-1,1):
        for j in range(4):
            a=-.329+.236*j
            b=a+.236
            left=-1.016
            while left<1:
                right=min(1.016,left+r.uniform(.353,.663))
                if 1.016-right<.21:
                    right=1.016
                def p(x,y):
                    return X*x*side+Y*(y+x*side*.194)+Z*side*(.231-.049*y+r.uniform(-.017,.013))
                stone(m,r,p(left,a),p(right,a),p(right,b),p(left,b),Z*side,r.choice(BASALT))
                left=right
    left=-1.02
    while left<1:
        right=min(1.02,left+r.uniform(.48,.773))
        if 1.02-right<.32:
            right=1.02
        mid=(right+left)*.5
        box(m,X*mid+Y*(.674+mid*.194),(right-left-.008,r.uniform(.121,.151),r.uniform(.57,.625)),r.choice(BASALT)*1.07,.57,.194)
        left=right
    return m.output()


def bench():
    m=Model()
    for side in (-1,1):
        x=side*.64
        for end in (-1,1):
            box(m,X*x+.068*Y+end*.151*Z,(.094,.688,.087),STEEL,.263)
        box(m,X*x+Y*.405,(.077,.069,.481),STEEL,.27)
    for i in range(3):
        z=(i-1)*.156
        box(m,Y*.47+z*Z,(1.793,.065,.145),CEDAR*(.924+i*.073),.052)
        for side in (-1,1):
            m.tube([X*side*.64+z*Z+Y*y for y in (.501,.507)],.012,STEEL,.24,7,True)
    return m.output()


def build(lib):
    for i in range(3):
        lib.add('ridgeCourse'+str(i),47,[wall(661+i),wall(661+i,False)])
    lib.add('ridgeBench',47,[bench()])

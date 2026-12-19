"""Twin Tanks. The roof, board proportions and mix of split rails and dark
trail markers follow Preston Jordan's NPS photo. The display is a game-scale
illustration. It does not reproduce the backpacking registration form.
"""
from craft import Model,X,Y,Z,rgb
from wawona import box
from entrance import title
import random

walnut=rgb('594437')
cedar=rgb('b48754')
iron=rgb('342e29')
cream=rgb('f8e1a9')
paper=rgb('d1bc94')
paint=rgb('3d3027')
ochre=rgb('ce8545')

def register():
    m=Model()
    # Tall posts, independent ridge, soft metal apron, diagonal braces.
    for side in (-1,1):
        foot=X*side*.442
        m.beam(foot-Y*.46,foot+Y*2.37,.128,.135,walnut,.12,X)
        m.beam(foot+Y*1.931,foot+Y*2.298-Z*.432,.083,.091,walnut,.11,X)
        m.beam(foot+Y*2.29-Z*.654,foot+Y*2.29+Z*.654,.125,.083,walnut,.12,X)
        p=Y*2.636
        q=Y*2.305+Z*side*.66
        m.beam(p,q,1.86,.078,walnut,.15,X,.014)
        m.beam(p+.045*Y,q+.045*Y,1.91,.024,rgb('51483c'),.29,X,.007)
        for end in (-1,1):
            m.beam(p+X*.947*end,q+X*.947*end,.052,.126,paint,.136,X)
        for j in range(9):
            a=X*(j-4)*.221+Y*.062
            m.beam(p+a,q+a,.013,.023,iron,.243,X)
    m.beam(-X*.976+Y*2.694,X*.976+Y*2.694,.071,.077,iron,.26,Z)
    box(m,Y*1.431,(.848,1.257,.12),paint,.08)
    box(m,Y*1.439-Z*.062,(.74,1.12,.016),rgb('ad7950'),.14)
    # Small hand-drawn topographic panel. Four bands and a winding trail.
    box(m,X*(-.141)+Y*1.665-Z*.074,(.389,.573,.012),paper,.735)
    for i in range(5):
        box(m,X*(.18+.02*(i%2))+Y*(1.89-i*.08)-Z*.081,(.306-.034*(i%2),.024,.012),cream,.735)
    for j in range(4):
        x=-.277+.085*j
        for i in range(3):
            a=X*(x+.031*(i%2))+Y*(1.41+.145*i)-Z*.084
            b=X*(x+.031*((i+1)%2))+Y*(1.56+.145*i)-Z*.084
            m.beam(a,b,.009,.011,rgb('8e8c54'),.761,Z)
    for i,c in enumerate(['d19b42','595a3f','f4e6c2','755642']):
        box(m,X*((i-1.5)*.181)+Y*1.205-Z*.082,(.157,.216,.021),rgb(c),.736)
    title(m,'TWIN TANKS',2.075,-.074,.071,.071)
    title(m,'TRAILHEAD',.935,-.077,.064,.067)
    box(m,-X*.523+Y*1.03-Z*.186,(.287,.473,.291),iron,.269)
    box(m,-X*.523+Y*1.01-Z*.339,(.24,.311,.01),cream,.735)
    box(m,-X*.523+Y*1.249-Z*.211,(.313,.049,.314),paint,.23)
    for k in range(4):
        box(m,-X*.523+Y*(.937+k*.053)-Z*.349,(.194,.009,.008),paint,.722)
    return m.output()

def sign():
    m=Model()
    m.beam(-Y*.33,Y*1.51,.113,.105,walnut,.1,X)
    box(m,Y*1.384-Z*.078,(1.078,.462,.067),paint,.098)
    title(m,'↑  RIDING AND',1.513,-.116,.051,.065,.042)
    title(m,'HIKING TRAIL',1.439,-.116,.051,.059,-.041)
    title(m,'↑  ARCH ROCK',1.334,-.116,.068,.069,.042)
    title(m,'NATURE TRAIL',1.247,-.116,.054,.057,-.043)
    for side in (-1,1):
        a=X*.491*side+Y*1.39
        m.tube([a-Z*.112,a-Z*.123],.015,rgb('997d59'),.22,6,True)
    return m.output()

def fence():
    m=Model()
    r=random.Random(115)
    for j in range(3):
        a=Z*(j-1)*2.24
        m.beam(a-Y*.415,a+Y*(1.16+.031*r.random()),.163,.156,cedar*.87,.125,X,.18)
        if j:
            for i in range(2):
                foot=Y*(.385+i*.472)
                m.beam(a+foot-X*.018,a+foot-Z*2.24+Y*.019,.101,.131,cedar*(.78+.41*r.random()),.098,X,.22)
        for i in range(2):
            o=a+Y*(.385+i*.472)
            m.tube([o-X*.09,o+X*.09],.019,iron,.254,7,True)
    return m.output()

def fixtures(lib):
    for name,model in [('Board',register),('Post',sign),('Rail',fence)]:
        lib.add('twin'+name,47,[model()])

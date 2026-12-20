"""Joshua Tree's paired Mission 66 signs, in park metres.

+X is the reader's right and +Z is towards the reader. The lower, outgoing
plaque faces back into the park. The wing walls run towards the outside of
the park on *both* sides. See sources.md for the entrance inventory.
"""
import numpy as np
from craft import Model, rgb, norm, X, Y, Z
from wawona import box
import lettershop, cutwork

# Ink 55. Masonry uses continuous metric coordinates, even on the arc.
BRICK = .70
STONE = .58
METAL = .22
WOOD = .12
PAINT = .763
BUFF = rgb('b08b72')
IRON = rgb('604436')
CREAM = rgb('fff0ca')
TREAD = .1016
BLOCK = TREAD*4


def wall(m, center, width, depth, bottom, top, color=BUFF):
    """Solid blockwork with a shallow, slightly projecting mortar cap."""
    mid = center + Y*((bottom+top)*.5)
    h = (top-bottom)*.5
    for axis, across, d, w in ((Z, X, depth, width), (X, -Z, width, depth)):
        for s in (-1, 1):
            o = mid+axis*(d*.5*s)
            uv = [[u, v] for u, v in ((0, bottom), (w, bottom), (w, top), (0, top))]
            m.plate(o, across*(w*.5*s), Y*h, color, BRICK, uv)
    box(m, center+Y*top, (width+.012, .036, depth+.014), color*1.056, STONE)


def courses(m, center, width, depth, base, high, tint, near, finish=.589):
    """Split-face units on a warm mortar bed. End blocks turn the corners."""
    if not near:
        wall(m,center,width,depth,base,high,tint)
        return
    seed = np.random.default_rng(round((center[0]+5)*722))
    # Recess the mortar behind the block faces. Real bevels at the heel and
    # sides keep the columns from reading as boxes with a grid on them.
    box(m,center+Y*((base+high)*.5),(width-.009,high-base-.008,depth-.009),tint*.969,.538)
    count = round((high-base)/TREAD)
    height = (high-base)/count
    for i in range(count):
        step = height*(i+.5)+base
        for j,(out,dir,length) in enumerate(((Z,X,width),(-Z,-X,width),(X,-Z,depth),(-X,Z,depth))):
            mid = center+out*((depth if j<2 else width)*.5)+Y*step
            field = round(length/BLOCK)
            half = (i+j//2)%2
            ends = np.linspace(0.,length,field+1)-length*.5
            if half:
                ends = np.r_[ends[0],(ends[1:]+ends[:-1])*.5,ends[-1]]
            for left,right in zip(ends,ends[1:]):
                # A few hundredths across exposed faces or they read as cobbles.
                t = seed.normal(.0002,.001)
                face = mid+dir*((left+right)*.5)+out*t
                b = tint*seed.uniform(.958,1.042)
                u = (right-left)*.5-seed.uniform(.0016,.00255)
                v = height*.5-seed.uniform(.0017,.0026)
                bevel = seed.uniform(.00166,.00248)
                def rectangle(dx,dy,z):
                    return [face+dir*x*dx+Y*y*dy+out*z for x,y in [(-1,-1),(1,-1),(1,1),(-1,1)]]
                top = rectangle(u-bevel,v-bevel,.0)
                back = rectangle(u+.0021,v+.0022,-.0071)
                m.quad(top,out,b,finish)
                for k in range(4):
                    a = [back[k-1],back[k],top[k],top[k-1]]
                    m.quad(a,norm(np.cross(a[1]-a[0],a[3]-a[0])),b*.969,finish)
    box(m,center+Y*(high-.005),(width+.004,.019,depth+.004),tint*.986,.569)


def sign(enter, near, letters, badge):
    m=Model()
    width = 4.775 if enter else 3.658
    deep = 1.118
    pier = 1.374 if enter else 1.16
    left = width-pier
    high = 2.54 if enter else 1.524
    low = 2.224 if enter else 1.404
    footing = X*(-.5*pier)
    center = X*(left*.5)
    # The cast footing and the masonry above it have different weathering.
    box(m,Y*-.233,(width+.026,.547,deep+.038),rgb('989083'),.545)
    courses(m,center,pier,deep,.023,high,BUFF*.992,near,.617 if enter else .589)
    courses(m,footing,left,deep*.94,.029,.598,BUFF,near)
    courses(m,footing-Z*.023,left-.009,.49,.594,low,BUFF*1.018,near)
    cutwork.planks(m,enter,near,letters)
    if enter:
        cutwork.relief(m,badge,near)
        # Service hatch and conduit in the original sign.
        if near:
            p = center+Y*.247-Z*.576
            box(m,p,(.271,.246,.042),IRON,.22)
            box(m,p-Z*.024,(.236,.214,.035),IRON*1.216,.22)
            m.tube([p+X*.101-Y*.115-Z*.041,p+X*.101+Y*.115-Z*.041],.014,IRON,.22,8,True)
            b = X*(-.5*width+.025)+Y*.192
            m.tube([b,b-X*.102],.024,IRON,METAL,7,True)
    return m.output()


# Samples from the entrance aerial and elevation returns. U is outward
# from the centre of the inscription unit, V toward the public road.
# Fit each arc separately. In particular the West exit has a long tangent.
ARMS = {
    'WestIn': [(2.34,0.),(5.28,.44),(7.04,1.18),(8.43,2.65),(9.24,4.23),(10.3,6.67),(10.50,8.87)],
    'WestOut': [(1.81,0.),(4.74,.34),(7.17,1.5),(8.86,3.34),(10.02,5.29),(10.49,7.71),
                (10.42,11.36),(10.34,16.74)],
    'NorthIn': [(2.35,0.),(4.46,.31),(6.36,.81),(7.96,1.81),(9.46,3.61),(10.56,5.61),
                (10.86,7.71),(10.86,9.11)],
    'NorthOut': [(1.79,0.),(3.71,.31),(6.06,1.31),(7.96,3.11),(9.06,5.51),(9.46,7.31),(9.56,9.01)],
    'SouthIn': [(2.36,0.),(4.43,.35),(6.85,1.72),(9.37,3.78),(10.5,5.94),(11.2,10.08)],
    'SouthOut': [(1.78,0.),(4.3,.62),(6.47,1.64),(7.85,3.26),(9.46,6.12),(9.67,8.78),(9.67,10.19)]
}
# West descends in whole 4 inch courses. Approximate the observed steps.
STEPS = {'WestIn':[(10,1),(17,1),(22,1),(26,1),(29,1),(32,1)],
         'WestOut':[(3,1),(6,2),(10,1),(14,1),(19,1),(24,1),(29,1),(33,1),
                    (38,1),(41,1),(44,1),(47,1),(50,1)]}


def wing(key,near):
    from scipy.interpolate import CubicSpline
    path = np.asarray(ARMS[key])
    length = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(path,axis=0),axis=1))]
    count = round(length[-1]/BLOCK)
    run = length[-1]/count
    f = CubicSpline(length,path,bc_type=((1,[1.,0.]),(1,[0.,1.])))
    sign = 1 if key.endswith('In') else -1
    def center(i):
        x,z=f(i*run)
        return np.array([x,0.,sign*z])
    def point(i,d,y):
        dx,dz = f(i*run,1)
        lateral = norm(np.array([-dz,0.,sign*dx]))
        return center(i)+Y*y+lateral*d
    def steps(i):
        return sum(n for j,n in STEPS.get(key,()) if i>=j)
    def high(i):
        return (6-steps(i))*TREAD
    def face(p,tint,code,uv=None):
        n=norm(np.cross(p[1]-p[0],p[3]-p[0]))
        m.quad(p,n,tint,code,uv)
    m = Model()
    rand = np.random.default_rng(84+count)
    width = .1016
    # Follow the mortar bed around the full radius. Top blocks take the
    # sun on actual chamfers. Ends turn and drop into the next lift.
    for j in range(count):
        h = high(j)
        for side in (-1,1):
            a,b = (j,j+1) if side*sign>0 else (j+1,j)
            uv = [(i*run,v) for i,v in [(a,h-1.31),(b,h-1.31),(b,h),(a,h)]]
            face([point(u/run,side*width,v) for u,v in uv],BUFF,BRICK,uv)
        u = (.113 if near else .11)
        if j and high(j-1)>h:
            face([point(j,r,v) for r,v in [(-u,h),(-u,high(j-1)+.008),(u,high(j-1)+.008),(u,h)]],BUFF*.945,STONE)
        if near:
            # Eased cap, white at the outer drip and darker at the recess.
            cap=[(-u,h-.008),(-u,h+.011),(-u+.007,h+.018),(u-.007,h+.018),(u,h+.011),(u,h-.008)]
            b = rand.uniform(.971,1.03)*BUFF
            for i,(p,q) in enumerate(zip(cap,cap[1:])):
                face([point(j,*p),point(j+1,*p),point(j+1,*q),point(j,*q)],b*(.91 if i in (0,4) else 1.018),STONE)
        else:
            face([point(j,-u,h),point(j+1,-u,h),point(j+1,u,h),point(j,u,h)],BUFF,STONE)
    top = high(count)+.121
    courses(m,center(count),.6096,.6096,top-1.2,top,BUFF,near)
    # Export exactly this centreline and stepped height to wheel contact.
    end = center(count)
    contacts = [[*np.round(center(i)[[0,2]],3),.167,round(high(i)+.018,3)]
                for i in np.arange(0,count,.5)]
    contacts.append([round(end[0],3),round(end[2],3),.364,round(top+.009,3)])
    return m.output(),contacts


def build(lib):
    stencil, deck, shield = lettershop.mask()
    for key,front in [('gateEntry',True),('gateExit',False)]:
        lib.add(key,55,[sign(front,near,deck,shield) for near in (True,False)])
    # Reuse the complete relief and UVs at the porch and the approach
    # panel. The offset is the centre of the outline at its mounting plane.
    medallions=[]
    for near in (True,False):
        m=Model()
        cutwork.relief(m,shield,near)
        piece=m.output()
        piece[0][:]-=(1.66,1.52,.548)
        medallions.append(piece)
    lib.add('gateArrow',55,medallions)
    walls = {}
    for key in ARMS:
        fine,contacts = wing(key,True)
        shell,_ = wing(key,False)
        walls['gate'+key]=contacts
        lib.add('gate'+key,55,[fine,shell])
    return stencil,walls

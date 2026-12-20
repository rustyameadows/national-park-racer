"""Carved relief on the field signs. All lengths are in metres.

The close setting has the cutter's actual recess. An undecimated paint
mask survives both settings so the words stay crisp as the driver moves.
"""
import numpy as np
from scipy.ndimage import gaussian_filter, map_coordinates, maximum_filter, minimum_filter
from scipy.spatial import Delaunay
from craft import rgb, norm, cross, X, Y, Z
from lettershop import EDGE, BOLTS, MAP
from wawona import box

IRON = rgb('47322a')
HEX = rgb('5a5551')
PAINT = rgb('9b6059')


def ring(center, size, n):
    theta = np.arange(n)*np.pi*2/n
    return np.column_stack((np.cos(theta),np.sin(theta)))*size+center


def inside(points, curve):
    test = np.zeros(len(points),bool)
    x,y = points.T
    for (a,b),(c,d) in zip(curve, np.roll(curve,-1,axis=0)):
        if b!=d:
            test ^= ((y>b)!=(y>d)) & (x<(y-b)*(c-a)/(d-b)+a)
    return test


def rim(m, center, size, z, near, light=False):
    a = np.array([center[0],center[1],z])
    # Bore, countersink, washer, six flats on the nut, then a short stud.
    if near:
        sides = 18
        for d, color, radius, t, n in ((.013,rgb('1a1211'),.991,.003,sides),
                                       (.011,rgb('353027'),.825,.0023,sides),
                                       (.007,HEX*.78 if light else IRON*.55,.604,.006,6),
                                       (.004,IRON*.52,.302,.0043,12)):
            b = a-d*Z
            m.tube([b-t*Z,b],radius*size,color,.231,n,True)
        # Recess walls face inwards, so both the bore and the bevel catch light.
        for level, depth, out, inner, dye in ((0,.002,1.,.86,IRON),(.002,.016,.86,.838,IRON*.63)):
            top, bottom = [ring((0,0),size*s,sides) for s in (out,inner)]
            def pos(arc, j, p):
                return a+arc[j,0]*X+arc[j,1]*Y-p*Z
            for i in range(sides):
                e = [pos(top,i-1,level),pos(bottom,i-1,depth),pos(bottom,i,depth),pos(top,i,level)]
                m.quad(e,norm(cross(e[1]-e[0],e[2]-e[0])),dye,.205)
    else:
        m.tube([a-Z*.002,a+Z*.002],size,IRON*.421,.219,8,True)


def carve(m, border, holes, front, tint, code, tex_origin, step, channel, near, cut):
    # Project one authored outline into face space. Refine only an annulus
    # about the lettering, with a second loop around the countersinks.
    poly = np.asarray(border,float)
    def keep(p):
        test = inside(p,poly)
        for center,r in holes:
            test &= ((p[:,0]-center[0])**2+(p[:,1]-center[1])**2>(.992*r)**2)
        return test
    verts = [poly]
    if near:
        for center,r in holes:
            verts.append(ring(center,r,18))
        uv = poly*step+tex_origin
        u,v = np.maximum(0, np.floor(uv.min(0))-2).astype(int)
        right, bottom = np.minimum(2048,np.ceil(uv.max(0))+2).astype(int)
        mask = channel[v:bottom,u:right]
        # Sample the cutting tool's round shoulder. The largest steps are
        # in the sign field. Text and the bison have their own finer pitch.
        jump = 4 if code>.4 else 5
        small = gaussian_filter(mask.astype('f')/255.,1.15)[::jump,::jump]
        yy,xx = np.where(maximum_filter(small,3)-minimum_filter(small,3)>.059)
        ij = np.column_stack((xx,yy))*jump+np.array([u+.5,v+.5])
        bg_y,bg_x = np.mgrid[v+16:bottom:37,u+11:right:37]
        coarse = np.column_stack((bg_x.ravel(),bg_y.ravel()))
        ij = np.concatenate((ij,coarse))
        core = (ij-tex_origin)/step
        high = keep(core)
        for center,r in holes:
            high &= np.sum((core-center)**2,axis=1)>(r+.003)**2
        verts.append(core[high])
    xy = np.vstack(verts)
    uv = xy*step+tex_origin
    d = np.zeros(len(xy))
    if near:
        # The groove is visible from the side and casts its own shadows.
        yx = uv[:,::-1].T-.5
        d = -cut*map_coordinates(channel,yx,order=1,output='f')/255.
        d[:len(xy)-len(verts[-1])] = 0
    points = np.column_stack((xy,d+front))
    faces = Delaunay(xy).simplices
    faces = faces[keep(xy[faces].mean(1))]
    n = np.zeros_like(points)
    a,b,c = (points[faces[:,j]] for j in range(3))
    normal = np.cross(b-a,c-a)
    normal /= np.maximum(1.e-11,np.linalg.norm(normal,axis=1,keepdims=True))
    for j in range(3):
        np.add.at(n,faces[:,j],normal)
    n[:,2] += 1.36
    n /= np.linalg.norm(n,axis=1,keepdims=True)
    k0 = len(m.p)
    for p,g,tex in zip(points,n,uv/2048):
        m.point(p,g,tint,code,tex)
    m.f.extend((faces+k0).tolist())
    for center,r in holes:
        rim(m,center,r,front,near,code>.4)


def relief(m, channel, near):
    # Scallops, ridge at the back and broad irregular chamfer along the face.
    center = np.array([1.663,1.527])
    size = np.array([.001862,-.001812])
    at = np.array([301.,411.])
    edge = np.array(EDGE,dtype=float)
    # Tiny round-over on the arris. Keep the profile through the two
    # notches and the flat transitions on the long side intact.
    points = np.stack([.831*edge+.169*np.roll(edge,j,axis=0)
                       for j in [1,-1]],axis=1).reshape((-1,2))
    curve = (points-at)*size+center
    z = .686
    offset = np.array(MAP[:2])+np.array(MAP[2:])*(at-center/size)
    bore = [((p-at)*size+center,.01275) for p in np.array(BOLTS)]
    carve(m,curve,bore,z,PAINT,.45,offset,np.array(MAP[2:])/size,channel,near,.0048)
    t = np.roll(curve,-1,axis=0)-np.roll(curve,1,axis=0)
    side = np.column_stack((-t[:,1],t[:,0]))
    side /= np.maximum(.00001,np.linalg.norm(side,axis=1,keepdims=True))
    width = (1+.237*np.sin(points[:,0]*.078)+.113*np.cos(points[:,1]*.1))[:,None]
    for i in range(len(points)):
        def edge(j, depth, w):
            a,b = curve[j]+side[j]*w*width[j]
            return np.array([a,b,z-depth])
        for front,back,w,d,dye in [(0.,.013,0.,.009,1.09),(.013,.025,.009,.012,1.01),
                                   (.025,.119,.012,.012,.927),(.119,.138,.012,.007,.71)]:
            face = [edge(i-1,front,w),edge(i,front,w),edge(i,back,d),edge(i-1,back,d)]
            m.quad(face,norm(cross(face[1]-face[0],face[3]-face[0])),PAINT*dye,.486)


def planks(m, entry, near, channel):
    x = -.687 if entry else -.58
    w = 2.4384 if entry else 1.98
    h = 1.1176 if entry else .663
    y = 1.392 if entry else 1.
    rows = [0.,.205,.47,.74,1.] if entry else [0.,.326,.672,1.]
    top = y+h*.5
    origin = np.array([x-w*.5,top])
    size = np.array([1984/w,(-915 if entry else -645)/h])
    offset = np.array([32,25 if entry else 1026])-origin*size
    depth = .349
    # The exposed edges of the plank carry a thin, uneven glint of old varnish.
    box(m,X*x+Y*y+Z*.235,(w-.051,h-.026,.061),IRON*.57,.131)
    for i,(lo,hi) in enumerate(zip(rows,rows[1:])):
        a,b = top-h*hi+.0028,top-h*lo-.0028
        left,right = x-w*.5+(i%3)*.0013,x+w*.5-(i%2)*.0018
        cy = (a+b)/2
        tint = rgb(('413a39','3e3738','443c3b','3b3537')[i])
        z = depth+[.001,-.003,.002,.0007][i]
        border = [[left+.003,a],[right-.003,a],[right,a+.003],[right,b-.003],
                  [right-.003,b],[left+.003,b],[left,b-.003],[left,a+.003]]
        bolts = [((x+s*w*.367,cy),.0185) for s in [-1,1]]
        carve(m,border,bolts,z,tint,.12,offset,size,channel,near,.008)
        for j,p in enumerate(border):
            q = border[j-1]
            def line(pt,t,d):
                return np.array([pt[0]+np.sign(pt[0]-x)*t,pt[1]+np.sign(pt[1]-cy)*t,z-d])
            for a0,b0,d0,d1,mul in [(0,.00194,0,.004,1.32),(.00194,.00194,.004,.108,.884)]:
                f = [line(p,a0,d0),line(q,a0,d0),line(q,b0,d1),line(p,b0,d1)]
                m.quad(f,norm(cross(f[1]-f[0],f[3]-f[0])),tint*mul,.145)
        if near:
            for pos,_ in bolts:
                stem = np.array([pos[0],pos[1],-.268])
                m.tube([stem,stem-Z*.009],.022,HEX,.22,14,True)
                m.tube([stem-Z*.008,stem-Z*.024],.013,IRON,.22,6,True)

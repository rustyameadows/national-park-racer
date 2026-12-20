"""Desert shrubs rooted where the sand collects between granite blocks.

One airy gray tangle and one denser fan with green leaflets. Keep actual
silhouettes on the medium model, especially in the very narrow clefts.
"""
from math import pi
from random import Random
from canopy import card
from craft import Model, Y, face, rgb, norm


def thicket(green, lod):
    m=Model()
    branch=rgb('736553' if green else '9b8d79')
    leaf=rgb('898344' if green else 'a4936e')
    for j in range(12):
        r=Random(389+j*51+297*green)
        side=face(j*2.39996)
        out=face(j*2.39996+.5*pi)
        root=side*(.019*j)-Y*.085
        reach=.06+.046*j
        peak=(1.31 if green else 1.56)-.042*j
        foot=side*reach*.761+out*r.uniform(-.19,.19)+Y*peak*.42
        head=side*reach+out*r.uniform(-.24,.24)+Y*peak*.78
        stem=branch*r.uniform(.57,.97)
        knee=root*.66+foot*.34-side*.083
        elbow=foot*.414+head*.586+out*r.uniform(-.093,.121)
        if lod==0:
            m.tube([root,knee,foot,elbow,head],[.041,.028,.021,.014,.011],stem,.098,6)
        elif lod==1:
            m.tube([root,foot,head],[.039,.025,.012],stem,.098,4)
        elif j%2:
            m.tube([root,head],[.048,.017],stem,.098,4)
        for i in range((8,4,2)[lod]):
            a=i*2.4+j*.767
            ray=face(a)
            base=(head,elbow,foot)[i%3]
            knuckle=base+Y*r.uniform(.111,.342)+(side+ray)*.093
            tip=knuckle+Y*r.uniform(.087,.291)+ray*.124+out*r.uniform(-.11,.11)
            if lod<2:
                m.tube([base,knuckle,tip],[.013,.009,.0036] if lod==0 else [.016,.011,.007],stem*1.22,.099,4)
            if not lod:
                for t in [-1,1]:
                    n=norm(ray*t-.41*side+Y*r.uniform(.2,1.6))*.164
                    start=knuckle if t==1 else .477*tip+.523*knuckle
                    m.tube([start,start+n+out*.042,start+n*1.38+Y*.087],
                           [.0081,.0044,.002],stem*1.51,.106,3)
            if green or i==0 or i==4:
                w=(.193 if green else .086)*(1+.48*lod)
                card(m,tip-Y*w*.41,ray*w*.84,(Y+side*.511)*w*1.39,
                     leaf*r.uniform(.73,1.25),r.uniform(-.34,.419),1 if green else 5,.367)
                if green:
                    card(m,knuckle-Y*w*.227,face(a+.882)*w*.974,
                         (Y+out*.279)*w*1.221,leaf*.836,.19,5,.32)
    return m.output()


def build(lib):
    for i,name in enumerate(('dryTwigs','leafFan')):
        lib.add(name,35,[thicket(i,n) for n in range(3)])

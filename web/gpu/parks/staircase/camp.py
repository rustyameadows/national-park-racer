"""The little Utah campsite. The spur, tent and furnishings are fiction.
Furniture uses the same local metre and morning light as the drive in.
"""
from camping import base, canvas, chair, lantern
from geometry import column, transform, place
from controls import CAMP
from country import xy

def slickrock(g,p):
    x,z=xy('ctr',CAMP)
    g.pads.append((x+1.4,z+.35,7.85))
    tent=base(g,p,x,z,-1.196)
    canvas(tent)
    # Folding chair facing the massif with the lamp just off its arm.
    q=tent.p(1.802,0.,2.731)
    seat=base(g,p,q[0],q[2],-1.721)
    chair(seat)
    q=seat.p(-.724,0.,.291)
    chest=base(g,p,q[0],q[2],-1.532)
    chest.box(0,.15,0,.646,.455,.437,'b63b22',9,end=321)
    chest.box(0,.391,0,.691,.077,.469,'ffe1a8',9,end=295)
    chest.box(0,.244,.23,.189,.073,.037,'f9d9a6',9,end=160)
    chest.box(0,.363,.244,.07,.118,.033,'3d4337',9,end=160)
    chest.edge(0,0,0,.333,.42)
    lantern(chest,-.153,.432,.025)
    q=chest.p(.155,.429,-.033)
    cup=column([(0,.039),(.097,.048),(.106,.051),(.106,.046),(.093,.041),(.032,.038)],13,9,'579f9b')
    g.static(transform(cup,place(q)),end=129)
    chest.box(.215,.485,-.034,.043,.029,.025,'579f9b',9,end=111)
    # The bed of the spur is out of frame from the chair.
    pt=tent.p(-1.791,0.,3.2)
    mat=base(g,p,pt[0],pt[2],-1.1)
    for i,c in enumerate(['32413f','d3a25a','b84825','e6ae63','f3cf95','215557','edc791','b34428','e6ac54','32413f']):
        mat.box(0,-.023,(i-4.5)*.107,1.51,.09,.109,c,9,end=245)

def install(g,p):
    if p.area.zone=='ctr':slickrock(g,p)

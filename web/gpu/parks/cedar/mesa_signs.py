"""Cedar Mesa field signs. See fieldwork/cedar-mesa for the plate register.

The green board is the *historical* Mokee summit board, including spelling.
Locations represent approaches. No claim to present-day surveying of posts.
The little relief map uses the game centreline, not a highway routing guide.
"""
import numpy as np
from math import atan2,sin,cos,pi
from alignment import roads,stations,interpolate
from road_shop import Sheet,highway

# width, height, base, post offsets, timber
TYPES={
 'mokee':(1.94,1.411,1.24,[-.609,.609],False),
 'mile':(2.481,1.28,1.57,[-.641,.641],False),
 'three':(2.481,1.28,1.57,[-.641,.641],False),
 'godsLeft':(2.77,.646,1.57,[0],False),
 'godsRight':(2.77,.646,1.57,[0],False),
 'muley':(1.94,.492,1.412,[0],True),
 'register':(2.105,1.411,1.01,[-.938,.938],True),
 'point':(1.498,.94,1.059,[-.539,.539],True)
}
def signs():
    s=Sheet()
    white='#f6f5da'
    brown='#693c24'
    s.panel('mokee',(0,0,1000,728),'#124437','#f7f4eb','#f7f4eb',2,23,10)
    s.font('MOKEE DUGWAY',500,116,865,74,.166,5.68)
    s.font('ELEV. 6425 FT.',500,281,810,74,.161,5.6)
    s.font('1100 FT. DROP',500,443,741,74,.151,5.43)
    s.font('NEXT 3 MILES',500,602,737,74,.152,5.66)
    # Small scars in the enamel retained as a few engraved marks.
    for x,y,d in [(72,11,21),(31,27,7),(152,309,16),(249,306,8),(756,306,7),
                  (861,306,13),(489,73,5),(109,412,4),(820,559,4),(927,561,4)]:
        s.line([(x-d*.7,y+d*.44),(x+d*.636,y-d*.6)],d*.897,'#a79975')
        s.line([(x-d*.29,y+d*.23),(x+d*.4,y-d*.34)],d*.446,'#514230')
    s.done()
    for i,(key,line) in enumerate([('mile','1 MILE'),('three','3 MILES')]):
        s.panel(key,(1016,8+i*534,1024,528),'#f4aa14','#1f1c19','#241c15',11,29,11)
        s.font('10% GRADES',596,106,687,80,.133)
        s.font('5',70,234,40,76,.137)
        s.font('M.P.H.',180,247,131,44,.156,3.6)
        s.font('SWITCHBACKS',533,233,493,59,.135)
        s.font('NARROW GRAVEL ROAD',512,350,899,60,.138)
        s.font(line,512,453,290 if i else 255,58,.126,5.38)
        # A truck over a descending wedge and the double-reversal glyph.
        s.polygon([(70,82),(202,155),(70,155)])
        s.polygon([(105,32),(169,71),(152,99),(87,61)])
        s.polygon([(160,92),(174,77),(189,90),(192,110),(186,118),(159,102)])
        for pt in [(102,66),(139,89),(168,105)]:
            s.line([pt,(pt[0]+1,pt[1])],18)
        s.line([(830+75*t/64,274-71*sin(t*pi/64))for t in range(65)],17)
        s.line([(905+53*t/64,274-12*t/64+9*sin(t*pi/64)-30*(t/64)**4)for t in range(65)],17)
        s.polygon([(927,228),(958,184),(986,228)])
        s.done()
    for n,(key,title,side) in enumerate([('godsLeft','Valley of the Gods',-1),
                                            ('godsRight','Valley of the Gods',1),
                                            ('muley','Muley Point',1)]):
        s.panel(key,(8,748+241*n,992,231),brown,white,white,8,18,10)
        x=497+337*side
        s.polygon([(x+a*side,116+b)for a,b in [(-95,-14),(14,-14),(-1,-58),(78,0),(-1,58),(14,14),(-95,14)]])
        s.font(title,497-100*side,113,603 if n<2 else 566,75 if n<2 else 83,.126,4.2)
        s.done()
    s.panel('register',(1016,1088,1024,686),'#60351e','#fbe3a0','#a16837',14,8,8)
    s.font('BLM - MONTICELLO',512,75,624,43,.154,5.39)
    s.font('VALLEY OF THE GODS',512,607,797,50,.139)
    # A folded field diagram inset. It shows the entire west-east drive
    # along with the two highway junctions. The insert is an adaptation.
    s.polygon([(106,134),(918,134),(918,537),(106,537)],'#d5b477')
    route=roads()
    lo=np.array([645.,-4680])
    def points(k):
        q=route[k][2]
        return list(map(tuple,(q[::7]-lo)*[.0315,.0257]+[331,163]))
    for index in [3,5,6,7]:s.line(points(index),6,'#59543c')
    s.line(points(4),10,'#9d4123')
    for x,y in [points(4)[0],points(4)[-1]]:s.line([(x,y),(x+1,y+1)],22,'#4c3325')
    s.font('261',269,383,70,24,.124,4.,brown)
    s.font('163',749,392,76,28,.124,4.,brown)
    s.done()
    s.panel('point',(8,1480,880,552),brown,white,white,15,16,9)
    s.font('VEHICLE TRAVEL',440,106,707,51,.14)
    s.font('ON DESIGNATED',440,196,706,51,.14)
    s.font('ROADS ONLY',440,283,538,51,.14)
    s.line([(68,347),(813,347)],6)
    s.font('IMPASSABLE',440,409,542,43,.14)
    s.font('WHEN WET',440,478,461,43,.14)
    s.done()
    return s

def library(kit):
    s=signs()
    for name,(w,h,y,posts,wood) in TYPES.items():
        kit.add(name,59,[highway(s,name,w,h,y,posts,l,wood)for l in range(2)],[51,379])
    return s.data()

# (name, road, station, direction, right offset, skew)
# Positions relative to photo-checked junctions, in metres. Keep a
# pullout free beside the two map cases. One mile back = south of fork.
LEDGER=[
    ('three',1,5397,1,6.1,.024),
    ('muley',1,5562,1,5.85,-.035),
    ('mokee',2,59,1,5.54,-.024),
    ('mile',6,9578,1,6.16,-.015),
    ('point',0,7949,-1,5.61,.071),
    ('godsLeft',3,782,1,6.33,.022),
    ('godsRight',6,10272,1,6.27,-.017),
    ('register',4,60,1,6.69,.691),
    ('godsRight',7,2236,1,6.04,-.023),
    ('godsLeft',5,76,-1,6.15,.023),
    ('register',4,26211,-1,5.08,.48)
]
def anchors():
    r=roads()
    sites=[]
    for name,idx,d,sign,right,skew in LEDGER:
        road=r[idx][2]
        a,b,c=interpolate(road,[d-sign*4,d,d+sign*4])
        t=(c-a)/np.linalg.norm(c-a)
        x,z=b+right*np.array([-t[1],t[0]])
        # +Z is the front of each panel. Yaw positive from +X to +Z.
        angle=atan2(t[0],-t[1])+skew
        w,h,y,posts,wood=TYPES[name]
        sites.append((name,round(float(x),3),round(float(z),3),round(angle,5),posts,h+y,.129 if wood else .075))
    return sites

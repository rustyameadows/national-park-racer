"""Small public buildings and observation furniture, in the district's local metres.

Compare the 2023 visitor, walnut, apron and tower flights with the NPS
exteriors. Window counts, roof sections and individual blocks are authored.
There are no reconstructions of archaeological sites or ceremonial imagery.
"""
import numpy as np

from country import smooth
from geometry import grid, rgb, place, column
from places import Frame, bench, windows
from signs import label
from limestone import spire

def floor(p,x,z):
    return float(p.field(np.array([x]),np.array([z]))[0])

def frame(g,p,x,z,yaw=0,radius=6):
    g.pads.append((x,z,radius))
    return Frame(g,[float(x),floor(p,x,z),float(z)],yaw)

def exterior(f,w,d,h,stone,cap,wood,sign=None):
    # Deep shaded porch, clerestory glass and low flat roofs.
    f.box(0,h*.5-1.2,0,w,h+2.4,d,stone,5,end=1740)
    f.box(0,h,0,w+1.1,.41,d+1.33,wood,end=1750)
    f.box(0,h+.23,0,w+1.16,.13,d+1.39,cap,5,end=1790)
    f.box(0,h-.042,d*.5+1.4,w+.81,.37,3.9,wood,end=916)
    f.box(0,h+.152,d*.5+1.4,w+.86,.056,3.96,cap,5,end=916)
    f.box(0,-.826,d*.5+1.51,w+.74,1.74,4.09,'ba9e79',5,end=693)
    n=max(4,round(w/3.5))
    x=np.linspace(-w/2+.5,w/2-.5,n+1)
    f.box(x,(h-1)*.5,d*.5+2.71,.24,h+1,.24,wood,end=490)
    for a,b in zip(x,x[1:]):
        c=(a+b)*.5
        if abs(c)<1.94:
            f.box(c,1.31,d*.5+.05,b-a-.35,2.52,.18,'254145',9,end=421)
            f.box(c,1.31,d*.5+.17,.075,2.63,.094,'e3c589',end=267)
        else:
            f.box(c,h*.57,d*.5+.06,b-a-.29,h*.44,.18,'483428',end=457)
            f.box(c,h*.57,d*.5+.156,b-a-.44,h*.396,.04,'52686a',9,end=449)
            f.box(c,h*.57,d*.5+.184,.089,h*.43,.08,'44322a',end=349)
        f.box(c,h-.55,d*.5+2.49,.29,.38,2.27,wood,end=336)
    for s in [-1,1]:
        f.box(s*w*.5,h*.59,0,.086,1.32,d*.69,'324c52',9,end=578)
        for i in np.arange(-.33*d,.34*d,1.28):
            f.box(s*(w*.5+.052),h*.59,i,.09,1.44,.117,wood,end=414)
    for i in np.arange(-d*.5+.62,d*.5,.87):
        f.edge(np.arange(-w*.5+.43,w*.5,.87),-.67,i,.65,h+1)
    if sign:
        f.box(0,h,3.46+d*.5,min(w*.91,15.2),1.06,.158,'523926',end=629)
        label(f,sign,0,h,3.558+d*.5,.47,min(w*.86,14.36),'ffe7bb')

def tower(g,p):
    # Silhouette at Desert View, rim height 21.3 metres above the footing.
    # Finish the public walk short of the stone walls. The approach has a
    # lower circular room. Neither the interior nor its art is modelled.
    f=frame(g,p,12581.,-2149.,-.41,17)
    rng=np.random.default_rng(1932)
    def drum(center,profile,n,c,detail):
        model=column(profile,n,5,c,phase=0,ruffle=.012,seed=int(center[0]*11))
        key='tower-'+str(detail)
        g.models[key]=[(model,0.,0.)]
        g.group(key,place(center),end=6850)
        g.solid([center],profile[1][1],profile[-1][0],base=-3.)
        for a in np.arange(.14,profile[-1][0]-.24,.28):
            radius=np.interp(a,*np.array(profile[1:-1]).T)
            count=round(radius*7.95)
            t=np.arange(count)*(2*np.pi/count)+rng.uniform(0,.37)
            outward=radius+rng.uniform(-.068,.032,len(t))
            loc=center+np.c_[-np.sin(t)*outward,rng.uniform(a-.041,a+.041,len(t)),np.cos(t)*outward]
            tint=rgb(c)*rng.uniform(.72,1.16,(len(t),1))
            size=np.c_[rng.uniform(.56,.8,len(t)),rng.uniform(.2,.31,len(t)),rng.uniform(.16,.23,len(t))]
            g.group('box5',place(loc,size,t,tint),end=419 if detail else 317)
    drum(f.o,[(-4,5.16),(0,5.14),(4.4,4.8),(13,4.37),(17.62,4.16),(20.1,4.12),(21.3,4.07),(21.33,.001)],32,'be875b',1)
    room=f.p(1.5,0,9)
    drum(room,[(-3,6.5),(0,6.43),(3.7,6.28),(4.48,6.41),(4.51,.01)],28,'b9875c',0)
    for y,r,count,w,h in [(5.14,4.85,5,.67,1.),(9.17,4.64,5,.79,1.11),
                            (13.95,4.47,7,.82,1.33),(18.67,4.25,11,1.25,1.67)]:
        for theta in np.arange(count)*np.pi*2/count+y:
            s=Frame(g,f.o,theta)
            s.box(0,y,r,w+.21,h+.29,.43,'c99c70',5,end=2356)
            s.box(0,y,r+.23,w,h,.058,'3a302a',9,end=2098)
            s.box(0,y,r+.278,w*.69,h*.76,.065,'294047',9,end=769)
            s.box(0,y+h*.59,r+.13,w+.47,.23,.63,'d8b183',5,end=1795)
    angles=np.arange(0,np.pi*2,.392699)
    g.box(f.o+np.c_[-3.9*np.sin(angles),np.full(len(angles),21.25),3.9*np.cos(angles)],
          [1.26,.54,.5],'c48c62',angles,5,end=3612)

def install(g,p):
    zone=p.area.zone
    if zone=='walnut':
        # The footway runs along the east side of the forecourt.
        exterior(frame(g,p,-398,1805,2.94,17),20,13,4.14,'c3a677','a0927a','603f2b','WALNUT CANYON')
        exterior(frame(g,p,-386,1821,2.94,14),17,8.7,3.44,'bda272','8f826d','71513a')
    elif zone=='loop':
        exterior(frame(g,p,8301,-4805,-1.34,17),23,10.5,3.48,'ad6645','ded0b6','865035','WUPATKI')
        exterior(frame(g,p,8299,-4790,-1.35,9),10,8,3.04,'a45c3e','d5c6aa','895032')
    else:
        tower(g,p)
        spire(g)
        exterior(frame(g,p,12615,-2062,1.28,14),19,12.2,4.26,'c49b73','897257','734629','DESERT VIEW')
    # Standing maps and a simple resting place at the paved edges.
    for key,s,side,name in [('rimWalk',145,-1,'RIM TRAIL'),('bonito',98,1,'BONITO LAVA FLOW'),
        ('cinderTurn',18,-1,'SUNSET CRATER'),('pointWalk',40,1,'GRANDVIEW POINT'),
        ('moranWalk',26,1,'MORAN POINT'),('lipanWalk',18,1,'LIPAN POINT'),('towerWalk',333,1,'DESERT VIEW')]:
        if key not in p.area.by:continue
        r=p.area.by[key]
        x,_,z=r.pos(s,side*(r.half+2.64))
        f=frame(g,p,x,z,r.bearing(s)+1.57*side,3.14)
        f.box([-.86,.86],.51,0,.18,2.16,.2,'603717',end=319)
        f.box(0,1.44,0,2.3,.68,.15,'543522',end=410)
        f.box(0,1.44,.085,2.21,.6,.07,'20443c',end=410)
        label(f,name,0,1.44,.134,.188,2.04,'ffde98')
        f.edge(np.array([-.86,.86]),0,0,.12,1.8)
        x,_,z=r.pos(s-6,side*(r.half+2.19))
        if p.area.gap(np.array([[x,z]]))[0]>2:bench(frame(g,p,x,z,r.bearing(s)+1.57*side,2.38))

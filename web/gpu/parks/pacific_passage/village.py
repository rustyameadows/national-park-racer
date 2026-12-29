"""The transition from open fields to Main Street.

Approximate roof centres, long axes, yard bands and oval extents taken
from the 2023 pra-wayside sheet. Local X=east, Z=south. Classroom,
service and storage details are fictional. No business signs, private
interiors or tourist stops on the school grounds.
"""
from math import ceil
import numpy as np
from geometry import grid
from buildings import (House, PALE, TRIM, BLACK, SASH, WOOD, RED, DARK,
                       PAINT, SLATE, TIN, RUST, approach, windbreak, fence)

CLOUD='dbcdb0'
GLASS='425964'
HONEY='c89656'
BAY='45676a'
DOVE='bbbfb9'
COAL='333938'
GREEN='8f9977'


def lot(g,p,x,z,w,l,tint='8b8677'):
    a,b=np.meshgrid(np.linspace(x-.5*w,x+.5*w,ceil(w/1.31)+1),
                    np.linspace(z+.5*l,z-.5*l,ceil(l/1.31)+1))
    y=p.field(a,b)+.082
    y[[0,-1],:]-=.145
    y[:,[0,-1]]-=.145
    g.static(grid(np.stack([a,y,b],-1),tint,6))
    gap=min(w,l,17.)*.87
    for i in np.linspace(x-w*.5+gap*.47,x+w*.5-gap*.47,max(1,ceil(w/gap))):
        for j in np.linspace(z-l*.5+gap*.47,z+l*.5-gap*.47,max(1,ceil(l/gap))):
            g.pads.append((i,j,gap*.772))


def shop(g,p,x,z,yaw,w,l,h,wall,top,peak=True,awning=None):
    """Place a road-facing entrance, windows, gable or parapet."""
    f=House(g,p,x,z,yaw)
    f.foot(0,0,w,l,h,1.24)
    f.box([0,h*.5-1.42,0],[w,h+2.84,l],wall)
    f.box([0,-.973,0],[w+.188,2.64,l+.16],'827d72',5)
    if peak:
        f.gable(0,0,h,w,l,min(2.67,.212*w),top,wall,detail=102)
    else:
        f.box([0,h,0],[w+.46,.504,l+.514],top)
        f.box([0,h+.441,0],[w-.883,.635,l-.883],TIN,end=788)
        f.box([.2*w,h+.898,.177*l],[2.04,.74,2.81],DOVE,end=561)
    for sign in (-1,1):
        for dx in (-.5*w,.5*w):
            f.box([dx,h*.5-.27,sign*.5*l],[.164,h+.54,.175],PALE,end=604)
        f.box([0,h-.362,sign*.5*l],[w,.227,.163],PAINT,end=567)
        n=max(2,round(l/4.61))
        u=np.linspace(2.-l*.5,l*.5-2.,n)
        f.box(np.c_[u*0+.5*w*sign,u*0+2.423,u],[.146,1.653,1.823],GLASS,end=580)
        f.box(np.c_[u*0+.5*w*sign,u*0+1.602,u],[.31,.117,2.021],PALE,end=502)
        if h>6.49:
            f.box(np.c_[u*0+.5*w*sign,u*0+5.38,u],[.154,1.262,1.666],GLASS,end=581)
        side=sign*(.5*l+.046)
        for dx in [w*.286,-w*.286]:
            f.window(dx,side,1.31,min(w*.244,2.82),1.87)
            if h>6.49:f.window(dx,side,4.81,1.66,1.32)
    d=l*.5
    f.box([0,1.58,d+.091],[1.824,3.29,.164],PALE,end=580)
    f.box([0,1.605,d+.197],[1.54,3.,.093],BAY,end=547)
    f.box([0,2.14,d+.259],[1.187,1.43,.06],GLASS,end=485)
    f.box([-.577,1.53,d+.291],[.055,.83,.068],HONEY,end=209)
    f.box([0,.067,d+.59],[2.52,.629,1.465],DOVE,5,end=510)
    if awning:
        for s in [-1,1]:
            f.box([w*s*.424,1.487,d+1.7],[.17,4.096,.177],PALE,end=402)
            g.solid(f.loc([w*s*.424,0,d+1.7]),.18,3.64)
        f.patch([[[-.5*w,3.75,d],[.5*w,3.75,d]],
                 [[-.5*w,3.41,d+2.05],[.5*w,3.41,d+2.05]]],awning,end=589)
        f.box([0,3.266,d+2.08],[w+.04,.391,.167],awning,end=603)
        f.box([0,3.097,d+2.088],[w+.06,.099,.202],PALE,end=532)


def school(g,p):
    # Two straights and semicircular ends with separate running lanes.
    cx,cz=92.,-230.
    lot(g,p,cx,cz,94,186,'7e9556')
    def line(r):
        arc=np.linspace(0,np.pi,83)
        along=np.linspace(0,1,75)[1:-1]
        return np.vstack([np.c_[cx+r*np.cos(arc),cz+49.2+r*np.sin(arc)],
            np.c_[cx-r+along*0,cz+49.2-98.4*along],
            np.c_[cx-r*np.cos(arc),cz-49.2-r*np.sin(arc)],
            np.c_[cx+r+along*0,cz-49.2+98.4*along],[[cx+r,cz+49.2]]])
    def band(r1,r2,tint,lift):
        q=np.stack([line(r) for r in np.linspace(r1,r2,max(2,1+ceil(r2-r1)))],axis=1)
        g.static(grid(np.stack([q[:,:,0],p.field(q[:,:,0],q[:,:,1])+lift,q[:,:,1]],-1),tint,6))
    band(31.9,40.4,'ae564b',.137)
    for r in np.linspace(32.,40.3,7):band(r-.061,r+.061,PALE,.17)
    for z in np.linspace(-285,-175,13):
        a=np.linspace(68.,116.,62)
        q=np.c_[a,p.field(a,a*0+z)+.123,a*0+z]
        g.beam(q[:-1],q[1:],.107,'ded8c4',.049,end=383)
    for z in [-285.,-175.]:
        f=House(g,p,92,z,0)
        f.rail([0,-.45,0],[0,3.2,0],.149,HONEY)
        f.rail([-2.96,3.2,0],[2.96,3.2,0],.139,PALE)
        for x in (-2.96,2.96):f.rail([x,3.2,0],[x,7.88,0],.11,PALE)
        g.solid(f.at,.22,3.25)
    for x in (49.,135.):
        side=1 if x<cx else -1
        for i in range(5):
            a=x-i*.78*side
            f=House(g,p,a,-235,0)
            f.box([0,.37*i-.28,0],[.817,1.396,53.],SLATE)
            f.box([0,.37*i+.434,0],[.794,.139,53.],TIN)
            f.foot(0,0,.81,53.,.37*i+.49)
        for z in [-281.,-179.]:
            f=House(g,p,x,z,0)
            f.rail([0,-.59,0],[0,16.,0],.246,SLATE)
            f.box([0,16.,0],[.47,1.153,3.66],COAL)
            for j in range(5):f.box([side*.233,16.,(j-2)*.69],[.211,.71,.484],PAINT)
            g.solid(f.at,.29,16.)
    for x,z,w,l,h in [(130,-383,27,40,9.1),(165,-347,42,23,7.7),(203,-358,34,16,5.3),
                      (166,-299,28,32,7.8),(157,-229,13,20,5.4),(92,-390,27,15,4.7)]:
        shop(g,p,x,z,0,w,l,h,DOVE,SLATE,False)
    lot(g,p,227,-301,99,44)
    approach(g,p,[(314,-272),(227,-272),(201,-290)],6.71)
    fence(g,p,[(143,-141),(143,-315),(43,-315),(43,-145),(120,-145)],2)


def yard(g,p):
    """Storage bays and trailers lining Terry Road."""
    lot(g,p,120,-39,252,165,'908d82')
    for x,z0,d in [(173,-122,31.),(221,-110,39.)]:
        for i in range(7):
            z=z0+i*15.14
            f=House(g,p,x,z,0)
            f.box([0,1.12,0],[d,4.38,9.4],DOVE)
            f.foot(0,0,d,9.4,3.37)
            f.box([0,3.433,0],[d+.643,.386,10.1],RED)
            for side in (-1,1):
                q=np.linspace(-d*.5+2.,d*.5-2.,round(d/4.27))
                f.box(np.c_[q,q*0+1.524,q*0+side*4.702],[3.371,2.78,.137],TIN,end=450)
                f.box(np.c_[q,q*0+1.68,q*0+side*4.796],[.7,.128,.106],COAL,end=244)
    rng=np.random.default_rng(8293)
    for x in (23.,56.,92.,127.):
        for z in np.arange(-117,34.,7.49):
            if rng.random()<.211:continue
            z+=rng.uniform(-.69,.69)
            yaw=rng.choice([0,180])+rng.uniform(-3.,3.)
            d=rng.uniform(6.4,11.6)
            f=House(g,p,x,z,yaw)
            f.foot(0.,0.,d,2.49,3.11)
            f.box([0,1.793,0],[d,2.486,2.49],PAINT)
            f.box([.1,3.077,0],[d-.41,.219,2.387],PALE,end=659)
            f.box([d*.162,3.27,0],[1.28,.334,.919],TIN,end=433)
            f.box([-.5*d,2.,0],[.114,1.21,2.32],GLASS,end=484)
            for side in (-1,1):
                for offset in (-1,1):
                    f.box([.123*d+offset*.44,.38,side*1.031],[.784,.78,.343],BLACK,end=426)
                    f.box([offset*.261*d,2.24,side*1.24],[1.497,.82,.111],GLASS,end=479)
                f.box([0,1.366,side*1.248],[d,.24,.115],BAY,end=509)
    fence(g,p,[(3,-126),(146,-126),(146,41),(27,29),(5,25)],2)
    fence(g,p,[(172,41),(172,6),(250,6)],2)
    approach(g,p,[(156,65),(156,-40),(149,-130)],6.24)


def main_street(g,p):
    school(g,p)
    yard(g,p)
    for spec in [
        # Terry Road intersection and east side, moving north
        (284,58,8,33,16,5.8,PALE,SLATE,False,BAY),
        (242,22,0,22,16,4.7,DOVE,COAL,False),
        (239,-1,-1,24,12,5.3,CLOUD,SLATE,False),
        (297,8,-89,12,20,5.6,'83999e',SLATE,True,RUST),
        (292,-20,-89,14,15,5.4,CLOUD,RED,True),
        (292,-52,-89,15,19,5.9,PAINT,SLATE,True),
        (273,-53,0,8,20,4.,DOVE,SLATE,True),
        (341,40,90,12,16,4.4,RED,DARK,True),
        (355,7,91,11,21,4.1,PALE,TIN,True),
        (350,-17,87,13,17,5.2,WOOD,SLATE,True),
        (386,33,91,11,23,4.7,PAINT,SLATE,True),
        (348,-168,91,24,15,4.7,PALE,RUST,True,BAY),
        (345,-205,89,16,19,4.65,CLOUD,SLATE,True),
        (347,-236,92,15,22,5.5,DOVE,SLATE,True,HONEY),
        (352,-260,90,22,23,4.2,PAINT,SLATE,False),
        (349,-295,89,18,27,5.3,'97a69b',DARK,True,HONEY),
        (348,-321,89,16,22,4.5,PALE,COAL,True),
        (346,-360,91,16,17,4.21,PAINT,DARK,False,BAY),
        (368,-402,90,18,30,5.6,DOVE,BAY,False),
        (415,-304,90,18,18,5.08,WOOD,DARK,True),
        (416,-346,90,20,18,5.66,PAINT,RED,True),
        # Town side of the road
        (276,-183,0,13,21,4.79,GREEN,SLATE),
        (264,-231,2,12,17,5.41,PALE,DARK),
        (242,-253,0,14,14,4.1,PAINT,SLATE),
        (211,-233,1,16,19,6.71,CLOUD,SLATE),
        (203,-254,1,14,13,4.46,PAINT,SLATE)]:
        shop(g,p,*spec)
    for a in [(384,-188,53,45),(386,-298,23,132),(280,26,49,24),
              (277,-232,28,18),(395,66,69,29)]:
        lot(g,p,*a)
    for pts,w in [([(318,-145),(346,-144),(371,-153),(387,-186)],6.4),
                  ([(317,-229),(380,-229),(385,-306),(386,-363)],7.1),
                  ([(317,-382),(380,-382),(386,-303)],5.1),
                  ([(319,-5),(377,-5),(408,-8),(409,36)],5.76),
                  ([(314,32),(270,31),(236,46),(201,41)],5.48),
                  ([(318,-215),(269,-211),(212,-216),(172,-215)],5.71),
                  ([(354,85),(365,67),(424,67)],7.37)]:
        approach(g,p,pts,w)
    for i,(a,b,n) in enumerate([
        ((303,-142),(305,-196),5),((298,-282),(294,-379),10),
        ((252,-325),(256,-392),7),((260,-136),(151,-138),8),
        ((423,-354),(426,-183),12),((324,-117),(344,-107),3),
        ((390,-122),(421,-122),4),((306,-69),(275,-79),4),
        ((234,-197),(181,-194),6),((245,86),(182,82),5),
        ((-12,37),(-67,29),7)]):
        windbreak(g,p,a,b,n,6440+i)

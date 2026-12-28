"""Bridgework in station coordinates. Deck heights, width, bank, render
and solid clearance all follow Country. Piers and finishes are authored.
"""
import numpy as np
from geometry import grid, rgb

def rail(g,r,s,u,h,width,depth,col,kind=9,end=840):
    # Keep the joints buried inside each of the squared posts.
    q=r.pos(s,u,h)
    v=np.diff(q,axis=0)*.014
    g.beam(q[:-1]-v,q[1:]+v,width,col,depth=depth,kind=kind,end=end)

def boards(g,r,start,end):
    # Cambered floorboards, a continuous bridge soffit and two stringers.
    n=round((end-start)/.235)
    ds=(end-start)/n
    s=start+ds*(np.arange(n)+.5)
    rng=np.random.default_rng(608)
    base=rgb('c49965')*rng.uniform(.74,1.08,(len(s),1))
    g.beam(r.pos(s,-1.25,-.019),r.pos(s,1.25,-.019),ds-.012,base,
           depth=.109,end=634)
    s=np.linspace(start-.08,end+.08,27)
    rail(g,r,s,0.,-.146,2.28,.148,'462618',8,713)
    for sign in (-1,1):
        at=1.149*sign
        rail(g,r,s,.9*sign,-.317,.149,.389,'6c422b',8,609)
        rail(g,r,s,at,.192,.129,.311,'925935',8,615)
        # End yokes under the two cables. Hangers pick up floor loads
        # at the same joints on both sides of the sagging deck.
        span=np.linspace(start,end,15)
        q=r.pos(span,at)
        g.beam(q-[0,.19,0],q+[0,1.221,0],.108,'996135',kind=8,end=680)
        g.solid(q,.076,1.213,-.17)
        ends=q[[0,-1]]
        g.beam(ends-[0,1.49,0],ends+[0,2.91,0],.218,'663c25',end=691)
        g.beam(ends+[0,2.84,0],ends+[0,2.94,0],.25,'474339',kind=9,end=420)
        for h in (.49,.729,.926):
            rail(g,r,span,at,h,.037,.037,'463c34',9,325)
        rail(g,r,span,at,1.18,.126,.108,'d7a369',8,650)
        high=1.38+1.36*((span-start)/(end-start)*2-1)**2
        rail(g,r,span,at,high,.074,.074,'413f32',9,785)
        g.beam(q+[0,1.186,0],r.pos(span,at,high),.048,'494a47',kind=9,end=440)
        for st,j in [(start,-1),(end,1)]:
            root=r.pos(st+j*2.47,at*1.54,-.28)
            g.beam(root,r.pos(st,at,2.68),.068,'59422d',kind=9,end=482)
            g.box(root,[.49,.92,.52],'95806c',kind=5,end=482)
    for at in (start,end):
        g.beam(r.pos(at,-1.39,2.79),r.pos(at,1.39,2.79),.18,'7c4e31',end=674)

def bridge(g,r,start,end,name):
    width=float(np.interp((start+end)/2.,r.axis,r.width))
    deck=width+.215
    span=np.linspace(start-.11,end+.11,1+round((end-start)/1.69))
    # A rectangular girder was flat across the road while the surface
    # follows the surveyed crossfall. Build both lips on the same bank,
    # with a continuous top, underside and end faces below the asphalt.
    rings=np.stack([r.pos(span,u,h) for u,h in [(-deck,-.063),(deck,-.063),
                                                (deck,-.484),(-deck,-.484)]],axis=1)
    for j in range(4):
        g.static(grid(rings[:,[j,(j+1)%4]],'927c68',5),end=1540)
    for i in (0,-1):
        g.static(grid(rings[i,[0,1,3,2]].reshape(2,2,3),'8c7159',5),end=1540)
    for u in np.linspace(-deck+.516,deck-.516,6 if name in ("river","wash") else 4):
        rail(g,r,span,u,-.823,.369,.882,'554032',9,1220)
        rail(g,r,span,u,-1.27,.544,.165,'74513c',9,1370)
    for sign in (-1,1):
        edge=sign*(width-.016)
        # The trail to Lower Calf Creek Falls starts on the left of
        # the loop, against its upstream abutment. Leave a gate in the rail.
        gaps=[(start,end)]
        if name=='loop' and sign<0:gaps=[(start,593.54),(597.87,end)]
        for l,h in gaps:parapet(g,r,l,h,edge)
    supports=[start+.87,end-.87]
    if name=='river':supports+=[start+13.52,end-13.52]
    for i,at in enumerate(supports):
        if i<2:
            g.beam(r.pos(at,-deck,-3.61),r.pos(at,deck,-3.61),1.18,'81634e',depth=6.51,kind=5,end=1500)
        else:
            g.beam(r.pos(at,-deck+.14,-1.54),r.pos(at,deck-.14,-1.54),1.26,'917967',depth=.582,kind=5,end=1512)
            for u in [-deck+.92,0.,deck-.92]:
                q=r.pos(at,u,-1.81)
                g.beam(q-[0,7.,0],q,.86,'997962',kind=5,end=1406)
                g.solid(q[None],.394,.0,-7.)

def parapet(g,r,start,end,edge):
    span=np.linspace(start,end,1+round((end-start)/1.69))
    rail(g,r,span,edge,.051,.38,.19,'c7ac87',5,1220)
    rail(g,r,span,edge,.603,.117,.198,'867667',9,860)
    rail(g,r,span,edge,.866,.113,.102,'baa891',9,873)
    rail(g,r,span,edge*.995,.69,.139,.037,'d0b996',9,638)
    # Posts sit on a continuous curb. Densify the actual contacts
    # so a kart cannot pass between the bars of a parapet.
    bars=np.linspace(start,end,int((end-start)/2.63)+2)
    q=r.pos(bars,edge)
    g.beam(q,q+[0,.9,0],.135,'695c52',kind=9,end=680)
    g.solid(r.pos(np.linspace(start,end,1+int((end-start)/.332)),edge),.173,.868,-.23)
    for at in (start,end):
        a=r.pos(at,edge,.16)
        g.box(a,[.364,1.74,.46],'977356',angle=r.bearing(at),kind=5,end=920)
        g.box(a+[0,.883,0],[.378,.129,.496],'fdd070',angle=r.bearing(at),kind=9,end=580)

def install(g,p):
    if p.area.zone=='bry':return
    for name,(road,a,b) in p.area.spans.items():
        if name=='walk':boards(g,road,a,b)
        else:bridge(g,road,a,b,name)

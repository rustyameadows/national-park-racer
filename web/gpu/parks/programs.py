"""Ranger program buildings at Indian Cove and Cottonwood.

Both have a deep raised face. Each concrete return steps down twice before
the rear corner. The screens close behind slatted steel shutters by day.
"""
from math import pi, cos, sin
from craft import Model, X, Y, Z, O, rgb, norm, cross
from wawona import box
from quarters import STEEL, TRIM, CAST, GLASS, IVORY, TIN, DARK
from queen import CEMENT, IRON, FRAME
from campgrounds import screw,rail
from facilities import light,opening


def solar(m,p,near):
    t=X
    r=norm(Z+Y*.46)
    n=norm(Y-Z*.46)
    for s in [-1,1]:
        a=p+t*s*.821
        b=t*.774
        h=r*.469
        color=rgb('38465a')
        m.quad([a-b-h,a-b+h,a+b+h,a+b-h],n,color,GLASS)
        m.quad([a+b-h,a+b+h,a-b+h,a-b-h],-n,FRAME,STEEL)
        for side in (-1,1):
            m.beam(a+b*side+h,a+b*side-h,.038,.066,TIN,TRIM,guide=t)
            m.beam(a+b+h*side,a-b+h*side,.038,.066,TIN,TRIM,guide=r)
            foot=a+t*(side*.63)+r*.39-n*.034
            m.beam(foot,foot-Y*.461,.053,.063,IRON,STEEL)
        if not near:continue
        for i in range(1,10):
            m.plate(a+b*(i*.2-1)+n*.004,t*.004,h,TIN*.71,TRIM)
        for i in range(1,6):
            m.plate(a+h*(i/3.-1)+n*.005,b,r*.005,TIN*.71,TRIM)


PLASTER=.166
ROLLER=.249


def stage(near,cove=True):
    m=Model()
    w,d,h=(6.71,3.97,4.264) if cove else (7.02,4.56,3.836)
    a,b=w*.5,d*.5
    plaster=rgb('c78f72') if cove else rgb('e0bb96')
    color=rgb('cf9a66') if cove else rgb('debc92')
    flag=rgb('a27a5c') if cove else rgb('bb916e')
    # Dark reveal round a segmented roller. The small lamps above the
    # door use a curved housing, pale lens, porcelain base and conduit.
    z=Z*b
    W=w*.626 if cove else w*.747
    H=h*.712
    box(m,-.213*Y,(w+.011,.495,d+.008),CEMENT*.922,CAST)
    recess=.212
    box(m,(h*.5-.061)*Y+Z*(b-.455),(w-.003,h+.12,.91-recess),plaster,PLASTER)
    box(m,Y*(h*.5-.61)-Z*.14,(w-.121,h-1.002,d-.416),plaster*.904,PLASTER)
    box(m,Y*(H*.5)+z-Z*.084,(W+.144,H+.03,.062),flag*.572,STEEL)
    box(m,Y*(H*.5)+z-Z*.049,(W,H-.015,.041),color,ROLLER)
    if near:
        n=round(H/.106)
        for j in range(1,n):
            y=j*H/n
            m.plate(Y*y+z-Z*.0275,X*W*.5,Y*.007,color*.776,STEEL)
            m.plate(Y*(y+.012)+z-Z*.026,X*W*.5,Y*.005,color*1.08,TRIM)
        rail(m,z+Y*.092-Z*.018,W+.03,.08,.039,flag*.694,STEEL)
        for side in (-1,1):
            a1=X*(side*W*.448)+z+Y*.21-Z*.019
            m.tube([a1-X*.087,a1-X*.086+Z*.048,a1+X*.086+Z*.048,a1+X*.086],.015,IRON,TRIM,7)
            for y in (.42,H*.55,H-.302):
                screw(m,Y*y+z-X*(W*.478*side)-Z*.028,Z,.013)
    for s in [-1,1]:
        n=X*s
        box(m,z+n*((W+w)*.25+.003)+Y*(h*.5)-Z*.214,
            ((w-W)*.5-.006,h,.424),plaster,PLASTER)
        rail(m,z+n*(W*.5+.046)+Y*H*.5-Z*.022,.096,H,.067,flag*.971,STEEL)
        # Smaller parapets return toward the side door. Don't close the
        # shadow line around the cap with one flat colour across the box.
        for pos,start,ht in [(-b,-b+d*.34,h-1.146),(-b+d*.34,b-1.179,h-.618)]:
            p=n*(a-.19)+Z*((pos+start)*.5)
            box(m,p+Y*(ht*.5-.044),(.38,ht+.09,start-pos),plaster*.986,PLASTER)
            if near:box(m,p+Y*ht,(.399,.062,start-pos+.016),plaster*1.04,PLASTER)
        if near:
            light(m,n*(a+.009)+Z*(b-.58)+Y*(h-.505),-Z*s,n,.234,.186,True,True)
            # Hairline control joint across each cheek, at a shared height.
            box(m,n*(a+.002)+Y*(H*.406)+Z*.002,(.004,.013,d-.01),flag,PLASTER)
            box(m,n*(W+w)*.25+z+Y*(H*.406),((w-W)*.5,.013,.005),flag,PLASTER)
    box(m,z+Y*((h+H)*.5)-Z*.219,(W+.027,h-H,.44),plaster*1.013,PLASTER)
    rail(m,z+Y*(H+.029)-Z*.018,W+.033,.058,.063,flag,STEEL)
    box(m,z+Y*(h*.5-.069)-Z*.797,(w,h+.094,.764),plaster*.983,PLASTER)
    box(m,z+Y*h-Z*.608,(w+.051,.069,1.264),plaster*1.051,PLASTER)
    box(m,-Z*(b-.096)+Y*(h*.5-.604),(w-.2,h-1.136,.193),plaster*.94,PLASTER)
    box(m,-Z*.34+Y*(h-1.12),(w-.18,.132,d-.59),flag,PLASTER)
    for j in ([-2.408,-.818,.818,2.408] if cove else [-2.18,-.728,.728,2.18]):
        p=z+X*j+Y*(H+(h-H)*.362)
        box(m,p+Z*.029,(.097,.189,.083),flag*.782,STEEL)
        if near:
            t=norm(-Y*.75+Z)
            m.tube([p+Z*.026+Y*.036,p+Z*.113+Y*.036,p+Z*.113+Y*.036+t*.043],
                   [.04,.058,.064],FRAME,STEEL,9,True)
            m.tube([p+Z*.113+Y*.036+t*.044,p+Z*.113+Y*.036+t*.052],.056,IVORY,TRIM,9,True)
    if cove:
        opening(m,X*a-Z*.755+.04*Y,-Z,X,.922,2.133,rgb('7d6e5b'),near)
        solar(m,-Z*.685+Y*(h-.852),near)
    else:
        # Low wing around the north side of the Cottonwood apron.
        box(m,-X*(a+.153)+Z*.713+Y*.224,(.215,.485,3.038),plaster*.935,PLASTER)
        if near:box(m,-X*(a+.153)+Z*.713+Y*.462,(.229,.021,3.046),plaster,PLASTER)
    slab=3.339 if cove else 4.107
    box(m,z+Z*(slab*.5)+Y*(-.109),(w+.434,.311,slab+.023),CEMENT*.96,CAST)
    if near:
        for j in [-1,1]:
            box(m,z+Z*(slab*.5)+X*(j*w*.249)+Y*.046,(.016,.002,slab),flag*.722,CAST)
    return m.output()


def bollard(near):
    m=Model()
    cap=rgb('31302d')
    m.tube([Y*h for h in [-.161,.057,.084]],[.17,.17,.138],CEMENT*.87,CAST,10,True)
    m.tube([Y*h for h in [.06,.096,.457,.475]],[.085,.066,.066,.089],cap,STEEL,10,True)
    m.tube([Y*.475,Y*.536],.081,rgb('b8b19b'),TRIM,9,True)
    m.tube([Y*h for h in [.532,.557,.583,.598]],[.096,.091,.066,.027],cap,STEEL,11,True)
    if near:
        for i in range(4):
            x=cos(pi*.5*i)
            z=sin(pi*.5*i)
            screw(m,(X*x+Z*z)*.117+Y*.082,Y,.012)
    return m.output()


def build(lib):
    for key,fn in (('Cove',stage),('Desert',lambda n:stage(n,False)),('Beacon',bollard)):
        lib.add('pitch'+key,56,[fn(n) for n in (True,False)])

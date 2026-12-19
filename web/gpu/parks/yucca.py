"""Mojave trees with persistent fork points and hanging leaf skirts.

The hand-drawn centre lines below stay put across all three levels of
detail. Each limb begins partway up the older trunk. Dimensions in metres.
"""
from craft import Model,face,cross,norm,X,Y,Z,O,rgb,sin,cos,pi,tangent
import numpy as np
import random
# centre line, basal width, rosette size (zero denotes a broken branch).
KNEE=[
 ([(0,-.23,0),(.01,.51,.06),(.21,1.05,.05),(.42,1.59,-.03),(.48,2.21,.09),(.44,2.81,.22),(.55,3.54,.24)],.242,.66),
 ([(.42,1.59,-.03),(.03,1.75,-.23),(-.38,2.03,-.42),(-.56,2.43,-.45),(-.5,3.13,-.51)],.144,.71),
 ([(.03,.77,.06),(-.29,1.06,.34),(-.91,1.15,.83),(-1.28,1.41,.93),(-1.43,2.04,1.08),(-1.38,2.32,1.12)],.166,.63),
 ([(.48,2.21,.09),(.92,2.19,-.04),(1.46,2.32,.05),(1.68,2.77,.01),(1.83,3.25,.05)],.133,.592),
 ([(1.47,2.29,.05),(1.71,2.34,-.24),(1.85,2.73,-.64)],.091,.418),
 ([(-.38,2.03,-.42),(-.62,2.,-.68),(-.75,1.92,-1.08)],.096,0)]
GIANT=[
 ([(0,-.31,0),(-.085,.47,0),(-.045,1.44,-.08),(.07,1.91,-.11),(-.083,2.54,-.27),(-.18,3.35,-.37),(-.05,4.01,-.47),(.19,4.72,-.67)],.315,.758),
 ([(.07,1.91,-.11),(-.54,2.29,.36),(-1.18,2.52,.69),(-1.65,2.83,.92),(-1.68,3.61,.99),(-1.57,3.85,1.02)],.195,.755),
 ([(-1.18,2.52,.69),(-1.42,2.53,.3),(-1.67,2.74,-.15),(-1.67,3.27,-.21)],.129,.627),
 ([(-.045,1.44,-.08),(.64,1.89,-.34),(1.2,2.25,-.53),(1.61,2.92,-.53),(1.64,3.84,-.57)],.173,.71),
 ([(1.2,2.25,-.53),(1.64,2.42,-.03),(1.87,2.65,.52),(1.94,3.07,.81)],.131,.614),
 ([(-.18,3.35,-.37),(-.52,3.6,-.84),(-.82,3.94,-1.19),(-.85,4.22,-1.22)],.135,.53),
 ([(-.083,2.54,-.27),(.34,2.99,.14),(.44,3.18,.63),(.31,3.83,.89)],.17,.67),
 ([(.44,3.18,.63),(.81,3.17,.92),(1.,3.54,1.26)],.092,.581),
 ([(-.045,1.44,-.08),(-.27,1.64,-.69),(-.52,1.58,-1.29),(-.52,1.96,-1.71)],.148,0)]
TWINS=[
 ([(0,-.18,0),(.01,.41,-.06),(.21,1.32,0),(.15,1.67,.18),(-.23,1.94,.37),(-.61,2.27,.42),(-.86,3.07,.38),(-.93,3.73,.28)],.192,.718),
 ([(.15,1.67,.18),(.66,2.03,.05),(1.08,2.33,-.14),(1.16,2.62,-.23),(1.13,3.16,-.36)],.129,.786),
 ([(-.86,3.07,.38),(-1.28,3.14,.32),(-1.49,3.53,.21)],.094,.499)]
CROOK=[
 ([(0,-.25,0),(.21,.76,.13),(.82,.921,-.08),(1.37,.94,-.14),(1.78,1.14,-.17),(1.94,1.59,-.071),(2.03,2.21,.14)],.232,.73),
 ([(.21,.76,.13),(-.09,1.01,.39),(-.46,1.63,.67),(-.39,2.34,.67),(-.46,2.66,.84)],.173,.79),
 ([(-.46,1.63,.67),(-.67,1.73,.56),(-.97,1.89,.23),(-1.21,2.38,-.24)],.133,.659),
 ([(1.37,.94,-.14),(1.43,1.23,-.43),(1.51,1.79,-.76),(1.42,1.93,-.83)],.116,.612)]
YOUNG=[
 ([(0,-.17,0),(-.14,.59,-.07),(-.081,1.17,.05),(.0,1.83,.14),(-.02,2.18,.07)],.161,.791)]
def tree(variant,lod):
    m=Model()
    bark=rgb('705033')
    profile=[KNEE,GIANT,TWINS,CROOK,YOUNG][variant]
    for i,(line,width,size) in enumerate(profile):
        q=random.Random(6532+413*variant+7*i).uniform
        t=np.linspace(0,1,len(line))
        radii=width*(1-.32*t-.18*t*t)
        if i==0:radii[0]*=1.29
        m.tube(line,radii,bark*q(.78,1.14),.123,[11,7,4][lod],not size)
        end=np.array(line[-1]);dir=norm(end-np.array(line[-2]))
        # Faceted longitudinal fissures in the lower trunk.
        if lod==0:
            for j in range(len(line)-1):
                A=np.array(line[j]);B=np.array(line[j+1]);along=B-A
                if (B[1]>end[1]-.44 and size) or i>0 and j==0:continue
                a,b=tangent(along)
                for k in range(12):
                    angle=2.4*k
                    v=a*cos(angle)+b*sin(angle);w=a*sin(angle)-b*cos(angle)
                    p=A+along*q(.0,.25)+v*radii[j]*1.014
                    s=B+v*radii[j+1]*1.006
                    d=w*q(.011,.033)
                    m.quad([p-d,p+d,s+d*.21,s-d*.21],v,bark*q(.58,1.22),.12)
        if size==0:continue
        axis=norm(dir*.45+Y*.55)
        a,b=tangent(axis)
        dead=rgb('a67c4e')
        skirt=.64 if variant==4 else .47
        if lod<2:
            # A shaggy skirt of sun-bleached dead blades around the living crown.
            n=[105,24][lod]
            for j in range(n):
                az=j*2.39996
                d=a*cos(az)+b*sin(az);w=a*sin(az)-b*cos(az)
                start=end-axis*q(.012,skirt)*size+d*width*.47
                end0=start+d*q(.123,.448)*size-Y*q(.45,1.04)*size
                point=start*.57+end0*.43+d*q(.039,.127)*size
                tint=dead*q(.479,1.17)
                dw=w*q(.017,.043)*size*(1+lod)
                z=len(m.p)
                for v,sg,f in [(start,0,.513),(point,1,1.17),(end0,0,.86),(point,-1,.76)]:
                    m.point(v+dw*sg,d,tint*f,.182,(.5+sg*.5,v[1]))
                m.strip(z,z+1,z+2,z+3)
        else:m.tube([end-Y*size*.78,end],[.18,.28],dead*.688,.17,4)
        tint=rgb(['8f9742','809247','91a755','93984c','86963d'][variant])
        count=[145,58,22][lod]
        for j in range(count):
            t=(j+.33)/count
            az=j*2.39996+q(-.131,.131)
            d=a*cos(az)+b*sin(az);w=a*sin(az)-b*cos(az)
            phi=t*1.844+q(-.077,.133)
            length=q(.779,1.173)*size
            aim=axis*cos(phi)+d*sin(phi)
            left=norm(axis*sin(phi)-d*cos(phi))
            A=end+(.11*d-.17*axis)*size
            mid=A+(aim*.431+Y*.069)*length
            B=A+aim*length+w*q(-.066,.079)*length
            color=(tint if t<.84 else dead)*q(.761,1.263)
            delta=w*(.021+.029*t)*[1.,1.45,2.079][lod]*size
            z=len(m.p)
            m.point(A,d,color*.34,.648,(.5,0.))
            m.point(mid+delta,norm(left+w*.121),color*.77,.648,(1.,.5))
            m.point(B,norm(left+d*.46),color*1.23,.648,(.5,1.))
            m.point(mid-delta,norm(left-w*.18),color*.91,.648,(0.,.5))
            if lod==0:
                m.point(mid+left*.031,norm(left+Y*.127),color*1.148,.654,(.5,.5))
                for k in range(4):m.f.append((z+k,z+(k+1)%4,z+4))
            else:m.strip(z,z+1,z+2,z+3)
    return m.output()

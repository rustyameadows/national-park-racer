"""Mojave trees with persistent fork points and hanging leaf skirts.

The hand-drawn centre lines below stay put across all three levels of
detail. Each limb begins partway up the older trunk. Dimensions in metres.
"""
from craft import Model,cross,norm,Y,rgb,sin,cos,pi,tangent
from scipy.interpolate import CubicHermiteSpline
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


def wood(m,line,width,tip,main,index,lod):
    """Transport the bark around the fork without flipping its grain."""
    path=np.array(line,float)
    # A chord-length cubic holds all junctions fixed at every distance.
    delta=np.diff(path,axis=0)
    lengths=np.linalg.norm(delta,axis=1)
    knots=np.r_[0.,np.cumsum(lengths)]
    delta/=lengths[:,None]
    tangents=np.vstack([delta[0],(delta[:-1]+delta[1:])*.5,delta[-1]])
    spline=CubicHermiteSpline(knots,path,tangents,axis=0)
    count=(4,2,1)[lod]
    coords=np.r_[(knots[:-1,None]+np.arange(count)[None,:]*lengths[:,None]/count).ravel(),knots[-1]]
    centres=spline(coords)
    slopes=spline(coords,1)
    sides=((30,12,6) if main else (18,8,4))[lod]
    tone=rgb('6c5c4c')*(.98+.056*sin(index*3.82))
    first,_=tangent(slopes[0])
    # Keep a complete set of UVs on each side of the bark join. A single
    # period wraps the stem. Old bark opens more near the foot.
    for j,(o,axis,arc) in enumerate(zip(centres,slopes,coords)):
        axis=norm(axis)
        second=norm(cross(axis,first));first=cross(second,axis)
        at=arc/coords[-1]
        a=len(m.p)
        collar=(.37 if main else .24)*max(0.,1-arc/(.68 if main else width*1.92))**2
        core=width*(.918-.263*at-.196*at*at+collar+.02*cos(5.6*arc+index))
        for k in range(sides+1):
            phase=k*2*pi/sides
            groove=phase+.053*sin(arc*3.91+index)+.034*sin(arc*7.71-phase*2)
            ridge=cos(5*groove+.81*sin(arc*2.41))*.047+.037*cos(3*phase+arc*1.6)
            furrow=max(0.,sin((12 if main else 7)*groove+index))**3
            r=core*(1.+ridge-.072*furrow)
            radial=first*cos(phase)+second*sin(phase)
            drift=second*cos(phase)-first*sin(phase)
            n=norm(radial+axis*(.047+collar*.43)+drift*.181*sin(7*groove+.47*arc))
            p=o+radial*r
            if not tip and j+1==len(centres):
                p+=axis*core*(.26*sin(phase*3.1)+.41*cos(phase*2))
            old=.71+.29*min(1.,arc*3.31) if not main else .81+.19*min(1.,arc*1.91)
            dye=tone*(old+.53*ridge-.244*furrow+.038*sin(arc*6.51+phase))
            m.point(p,n,dye,.039,(k/sides*(2 if main else 1),arc))
            if j and k:
                b=a+k
                m.strip(b-sides-2,b-sides-1,b,b-1)
        if not tip and j+1==len(centres):
            c=len(m.p)
            m.point(o-axis*core*.27,axis,tone*.51,.039,(.5,arc-.24))
            for k in range(sides):
                m.f.append([c,a+k,a+k+1])
    if lod:return
    # Old leaf bases are ridges lifting out of the branch surface, never
    # flat strips passing through a bend. Fold ragged tips toward the foot.
    base=len(m.p)-(sides+1)*len(coords)-int(not tip)
    q=random.Random(943+index*187).uniform
    for j in range(2,len(coords)):
        age=1.-coords[j]/coords[-1]
        for l in range(6 if main else 4):
            k=int((l*(sides/(6 if main else 4))+j*7+q(0,2)))%sides
            i=base+j*(sides+1)+k
            normal=norm(m.n[i]+m.n[i+1])
            axis=norm(slopes[j]);side=norm(cross(normal,axis))
            start=.5*(m.p[i]+m.p[i+1])-.004*normal
            length=min(.73*width,coords[j]-coords[j-2])*q(.36,.947)
            if age<.34:length*=2.18
            middle=start-.46*length*axis+normal*q(.006,.017)
            dye=(.7*m.ink[i][0]/tone[0]+.3)*tone*q(.76,1.07)
            half=width*q(.042,.113)
            w=side*half
            end=start-axis*length+normal*length*q(.107,.272)+w*q(-.88,.87)
            s0=.5*(m.uv[i][0]+m.uv[i+1][0])
            slide=half*(2 if main else 1)/(2*pi*width)
            b=len(m.p)
            for pt,shade,uv in [(start-w,.81,(0.,0.)),(start+w,.94,(1.,0.)),
                                (middle+w,.97,(1.,.5)),(middle-w,1.06,(0.,.5)),
                                (end,.74,(.5,1.)),(middle+normal*.008,1.128,(.5,.5))]:
                m.point(pt,norm(normal+.11*axis),dye*shade,.039,
                        (s0+(uv[0]*2-1)*slide,coords[j]-uv[1]*length))
            for k0,k1 in [(0,1),(1,2),(2,4),(4,3),(3,0)]:
                m.f.append([b+k0,b+k1,b+5])


def tree(variant,lod,profile=None):
    m=Model()
    if profile is None:profile=[KNEE,GIANT,TWINS,CROOK,YOUNG][variant]
    for i,(line,width,size) in enumerate(profile):
        q=random.Random(6532+413*variant+7*i).uniform
        wood(m,line,width,size,i==0,variant*13+i,lod)
        end=np.array(line[-1]);dir=norm(end-np.array(line[-2]))
        if size==0:continue
        axis=norm(dir*.45+Y*.55)
        a,b=tangent(axis)
        dead=rgb('937253')
        skirt=.88 if variant==4 else .57+.22*(.5+.5*sin(variant*7.32+i*2.1))
        if lod<2:
            # A shaggy skirt of sun-bleached dead blades around the living crown.
            n=[105,24][lod]
            for j in range(n):
                az=j*2.39996
                d=a*cos(az)+b*sin(az);w=a*sin(az)-b*cos(az)
                start=end-dir*q(.012,skirt)*size+d*width*.37
                end0=start+d*q(.123,.448)*size-Y*q(.45,1.04)*size
                point=start*.57+end0*.43+d*q(.039,.127)*size
                tint=dead*q(.481,1.25)
                dw=w*q(.017,.043)*size*(1+lod)
                z=len(m.p)
                for v,sg,f in [(start,0,.513),(point,1,1.17),(end0,0,.86),(point,-1,.76)]:
                    m.point(v+dw*sg,d,tint*f,.182,(.5+sg*.5,v[1]))
                m.strip(z,z+1,z+2,z+3)
        else:m.tube([end-Y*size*.78,end],[.18,.28],dead*.688,.17,4)
        tint=rgb(['888c4d','77834e','869b55','8a9051','7f8b44'][variant])
        count=[178,61,22][lod]
        for j in range(count):
            t=(j+.33)/count
            az=j*2.39996+q(-.131,.131)
            d=a*cos(az)+b*sin(az);w=a*sin(az)-b*cos(az)
            phi=t*1.948+q(-.093,.122)
            length=q(.779,1.173)*size
            aim=axis*cos(phi)+d*sin(phi)
            left=norm(axis*sin(phi)-d*cos(phi))
            A=end+(.11*d-.17*axis)*size
            mid=A+(aim*.431+Y*.069)*length
            B=A+aim*length+w*q(-.066,.079)*length
            color=(tint if t<.91 else dead)*q(.778,1.211)
            delta=w*(.021+.029*t)*[1.,1.45,2.079][lod]*size
            z=len(m.p)
            m.point(A,d,color*.34,.648,(.5,0.))
            m.point(mid+delta,norm(left+w*.121),color*.77,.648,(1.,.5))
            m.point(B,norm(left+d*.46),color*1.23,.648,(.5,1.))
            m.point(mid-delta,norm(left-w*.18),color*.91,.648,(0.,.5))
            if lod==0:
                m.point(mid+left*.019,norm(left+Y*.127),color*1.148,.654,(.5,.5))
                for k in range(4):m.f.append((z+k,z+(k+1)%4,z+4))
            else:m.strip(z,z+1,z+2,z+3)
    return m.output()

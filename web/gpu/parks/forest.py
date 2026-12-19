"""Hand drawn profiles for the wet sides of the Olympics and the Sierra.

Each level keeps the same leaders, crotches and major branches. A spruce
uses the same needle sprays in the distance, without the close twig mesh.
Positions and scales in metres. Ink is sRGB. Alpha is the material ID.
"""
import math,random
from craft import Model,face,norm,X,Y,Z,O,rgb,cos,sin,pi,cross

def spray(m,start,end,sidew,tint,cell=3,up=.33):
    # Four corners are lifted off the limb. A single top-down normal would
    # make the undersides unnaturally dark behind the driver's head.
    u=(cell%2)*.5+.004
    v=(cell//2)*.5+.004
    r=end-start
    e=norm(cross(sidew,r))
    if e[1]<0:e=-e
    e=norm(e*.55+Y*up+norm(r)*.22)
    left=norm(e-norm(sidew)*.3)
    right=norm(e+norm(sidew)*.3)
    j=len(m.p)
    m.point(start-sidew,left,tint*.77,.94,(u,v+.492))
    m.point(start+sidew,right,tint*.74,.94,(u+.492,v+.492))
    m.point(end+sidew,right,tint*1.12,.94,(u+.492,v))
    m.point(end-sidew,left,tint*1.18,.94,(u,v))
    m.strip(j,j+1,j+2,j+3)

def foot(m,r,axis,height,w,bark,lod,coast):
    u=r.uniform
    rings=[(-1.23,1.64),(.07,1.59),(.46,1.27),(1.56,1.04),(3.08,.949),(5.74,.78),
           (height*.51,.57),(height*.74,.33),(height*.958,.112),(height,.015)]
    levels=[[0,1,2,3,4,5,6,7,8,9],[0,2,4,6,7,9],[0,4,7,9],[0,7]][lod]
    sides=[16,9,6,3][lod]
    for i,t in enumerate(levels):
        h,thick=rings[t]
        a=len(m.p)
        for b in range(sides):
            theta=2*pi*b/sides
            out=face(theta)
            f=.92+.079*cos(theta*3.0)+.046*sin(theta*7.)
            root=(.28+.29*sin(theta*7.)) * max(0.,1.-abs(h)*.49)
            tone=(.58+.31*(1+.16*sin(theta*5))+.16*(b%2))*u(.898,1.025)
            ink=bark*tone
            if coast and h<1.6:ink=ink*.6+rgb('5c5c2c')*.4
            pos=axis(h)+out*(thick*f+root)*w
            m.point(pos,norm(out+Y*(.04+root*.46)),ink,.12,(b/sides,h*.264))
            if i:
                left=a+b;right=a+(b+1)%sides
                m.strip(left-sides,left,right,right-sides)
    if lod>1:return
    for j in range(8 if not lod else 4):
        angle=j*2.399+u(-.181,.181);d=face(angle)
        length=w*u(2.52,4.29)
        a=u(.574,1.14)*w
        m.tube([axis(0)+Y*a*1.8+d*(.6*w),axis(0)+d*w*1.41+Y*a*.46,
                axis(0)+d*length*.67+face(angle+.98)*w*.31,axis(0)+d*length-Y*.36],
               [w*.27,w*.489,w*.238,w*.091],bark*u(.65,.98),.16,8 if not lod else 5)
    if lod:return
    for k in range(18):
        h=1.14+k*.366+u(-.09,.19);a=k*2.4+u(-.33,.3);d=face(a)
        start=axis(h)+d*w*.773
        end=start+d*u(.04,.19)+Y*u(-.04,.17)
        m.tube([start,end],[.123,.054],bark*u(.795,1.22),.12,5,True)
        if coast and k%3==0:
            spray(m,end,end-Y*u(.39,1.71),face(a+1.57)*u(.14,.29),rgb('9caa43'),2)

def evergreen(variant,lod,coast):
    # Length and reach of the crown whorls, from the lower skirt upwards.
    profiles=[
     (24.2,4.64,4.34,.56, [1.,.84,1.11,.958,.96,1.,.83,.86,.77,.71,.63,.55,.48,.34,.27,.13]),
     (19.4,2.37,3.40,.39, [.84,1.,.88,1.11,.99,.93,.71,.87,.66,.71,.65,.66,.45,.38,.24,.18]),
     (25.4,8.16,4.96,.62, [.71,.94,.77,1.,.93,.87,.96,.87,.89,.65,.64,.54,.39,.42,.21,.13])
    ]
    H,start,width,w,profile=profiles[variant]
    m=Model()
    seed=(2813 if coast else 5616)+variant*173
    r=random.Random(seed);u=r.uniform
    bark=rgb((['754628','95583d','633921'] if coast else ['944d2a','71402c','965333'])[variant])
    leaf=rgb((['436636','557939','30563a'] if coast else ['506a32','475f36','5c7332'])[variant])
    lean=face(u(0,pi*2))*u(.42,1.43)
    def axis(y):return Y*y+lean*(y/H)**2+Z*.124*sin(y*.52)
    foot(m,random.Random(seed-7),axis,H,w,bark,lod,coast)
    if lod<=1:
        for k in range(9+variant*2):
            theta=k*2.38
            d=face(theta)
            y=2.57+(start-1.42)*k/(9+variant*2)
            mid=axis(y)+d*w*1.6
            end=axis(y)+d*w*(2.13+.83*sin(k*8.))+Y*(.29-.23*cos(4.1*k))
            m.tube([axis(y),mid,end],[.17,.086,.023],bark*.76,.13,5 if lod==0 else 3)
    for j,f in enumerate(profile):
        t=j/16
        rot=j*2.399+u(-.265,.265)
        h=start+(H-start)*t
        n=6 if j<10 else 5
        for i in range(n):
            angle=rot+pi*2*i/n+u(-.327,.234)
            length=width*f*u(.64,1.24)
            dy=u(-.26,.21)*length+.86*t*t
            drop=(.13+.26*(i%3==1))*(1.0-.63*t)*length
            rise=h+u(-.39,.39)
            if lod==3 and (j%2 or i%2 or (j==0 and i==4)):continue
            if lod==2 and i%3==2:continue
            d=face(angle);side=face(angle+1.571)
            anchor=axis(rise-.14)
            radial=anchor+d*(w*.94*(1-t))
            tip=anchor+d*length+Y*dy
            mid=anchor+d*length*.53+Y*(dy*.54-drop*.66)
            size=min(1.21,length*.387+.261)
            shade=leaf*(.778+.31*t+.136*sin(j*7+i*1.43))
            if lod>=2:
                # The skirt is scalloped by the same taper as the near tree.
                # Deliberate upturned tips catch the late western light.
                w0=1.36 if lod==3 else .841
                spray(m,anchor-Y*(drop*.63),tip+d*(.55*size)+Y*.24,
                      (side+Y*(-.53 if i%2 else .72))*(size*w0),shade*1.06,3)
                spray(m,radial-Y*.72,tip+d*(.59*size)+Y*.47,Y*(w0*size),shade*.87,3)
                if lod<3:spray(m,mid-Y*(drop*.54),tip+d*size*.69,(side-Y*.98)*size*.87,shade,1)
                continue
            if lod==0:
                m.tube([anchor,radial+d*.17,mid,tip],[.137*(1.-t*.79),.096*(1.-t*.61),.064*(1.-t*.55),.013],
                       bark*.81,.12,5)
            elif j<9:
                m.tube([anchor,tip],[.093*(1.-t*.76),.02],bark*.733,.12,3)
            randoms=random.Random(seed+211*j+1261*i)
            v=randoms.uniform
            spray(m,radial-Y*.22,tip+d*(.38*size)+Y*.21,side*size*(.77 if not lod else 1.23),shade*.81,3)
            spray(m,mid-Y*.27,tip+d*size*.74,Y*size*.83,shade*.87,3)
            for b in range(4 if not lod else 2):
                v0=(b+.4)/(4 if not lod else 2)
                a=radial*(1-v0)+tip*v0-Y*drop*.55*sin(v0*pi)
                for sign in (-1,1):
                    t1=v(.52,.89)
                    width2=(1.26-.55*v0)*size*(1. if not lod else 1.22)
                    shoot=norm(d*.731+side*t1*sign)
                    end=a+shoot*(width2*1.27)+Y*v(-.44,.28)
                    tangent=norm(cross(Y,shoot)+Y*v(-.81,.74))
                    spray(m,a-d*.19,end,tangent*(width2*.61),shade*v(.91,1.22),1 if b%2 else 3)
                    if not lod:
                        spray(m,a+shoot*.19-Y*.03,end-Y*v(.194,.72),norm(Y+tangent*.32)*(size*.48),shade*.912,1)
                        if j<=5 and coast and v(0,1)<.28:
                            spray(m,end,end-Y*v(.377,1.54),side*v(.091,.26),rgb('9ca944')*v(.73,1.),2)
    for i in range(4):
        spray(m,axis(H-2.1),axis(H+.47)+face(1.57*i)*.31,face(1.57*i)*.64,leaf*1.24,3)
    return m.output()

def hardwood(variant,lod,coast):
    # Broad overlapping crowns on splayed trunks. Lower burls and hanging
    # moss only in the maritime forest. Sierra crowns are smaller and warmer.
    seed=(8461 if coast else 1479)+variant*45
    r=random.Random(seed)
    m=Model()
    bark=rgb('765234' if coast else '735139')
    H=[15.6,18.67,16.4][variant];w=[.61,.81,.76][variant]
    leaf=rgb((['73a139','729735','89a447'] if coast else ['9ca743','89a448','8aa03f'])[variant])
    lean=face(r.uniform(0,6.28))*r.uniform(.51,1.66)
    def axis(y):return Y*y+lean*(y/H)**1.4 if y>0 else Y*y
    foot(m,random.Random(seed+18),axis,H,w,bark,lod,coast)
    for j in range(10):
        a=2.4*j+r.uniform(-.19,.227)
        d=face(a);side=face(a+1.57)
        h=H*(.286+.058*j)
        length=(5.65-j*.254)*r.uniform(.74,1.14)
        mid=axis(h)+d*length*.61+Y*1.19
        end=axis(h)+d*length+Y*r.uniform(3.94,5.41)
        if lod<3:
            m.tube([axis(h),mid,end],[w*(.53-.024*j),w*.244,.117],bark*.832,.134,[8,5,3][lod])
        for k in range(4):
            if lod==3 and k%2:continue
            u=random.Random(seed+153*j+241*k).uniform
            base=mid*(1.-k*.255)+end*(k*.255)
            tip=base+face(a+(-1)**k*u(.56,1.33))*u(1.14,2.69)+Y*u(1.71,3.72)
            if lod<2:m.tube([base,tip],[.153,.053],bark,.11,5)
            if not lod and coast:
                for sign in (-1,1):
                    root=base+side*sign*.42
                    spray(m,root,root-Y*u(.72,3.69),d*u(.26,.61),rgb('a4ab42')*u(.64,1.1),2)
            n=[17,6,3,2][lod];length2=[1.68,2.07,2.33,3.14][lod]
            for i in range(n):
                theta=2.4*i+j*1.46+k
                b=face(theta);L=length2*u(.86,1.27)
                width=face(theta+1.57)*L*.73
                center=tip+b*u(.32,1.26) if lod<2 else tip-Y*.66
                A=center-Y*u(.44,1.17)
                B=center+Y*L*u(.26,1.27)+b*L*u(.42,1.23)
                spray(m,A,B,width+Y*L*u(-.43,.56),leaf*u(.66,1.08),0,.294)
    return m.output()

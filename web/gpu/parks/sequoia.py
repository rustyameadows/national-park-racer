"""Mariposa Grove. Trees in metres, with individual crown and bole studies.

The Giant and the California Tunnel Tree have different trunk sections.
Widths through the lower ten metres follow fits to the 2019 lidar. The
opening, furrows, fire scars, limbs and sprays are hand modelled.
"""
import math
from random import Random
import numpy as np
from craft import Model,face,cross,norm,X,Y,Z,O,rgb,sin,cos,pi
from forest import spray

# Height, bole radius, displacement of the centre east and south.
GIANT=[
    (-1.2,4.76,0,0),(.15,4.65,0,0),(.68,4.54,0,0),(1.41,4.32,0,0),
    (1.89,4.15,0,0),(2.48,3.86,0,0),(3.14,3.56,0,0),(4.12,3.23,0,0),
    (5.08,2.95,.06,.01),(6.8,2.82,.07,.09),(8.1,2.71,.02,.18),
    (10.2,2.61,-.09,.31),(12.5,2.58,-.28,.61),(15.4,2.49,-.6,.92),
    (18.4,2.37,-.77,1.32),(22.1,2.23,-1.15,1.39),(27.8,2.02,-1.7,1.71),
    (34.,1.91,-2.15,1.7),(41.,1.53,-2.7,.9),(49.,1.15,-2.45,.4),
    (55.,.62,-2.7,.3),(61.,.33,-2.52,.08),(62.16,.07,-2.25,.3)]
TUNNEL=[
    (-1.15,3.87,0,0),(.05,3.77,0,0),(.69,3.52,0,0),(1.26,3.33,0,0),
    (1.71,3.,0,0),(2.14,2.82,0,0),(2.58,2.62,0,0),(2.92,2.51,0,0),
    (3.17,2.456,0,0),(3.38,2.398,0,0),(3.55,2.36,0,0),(3.62,2.35,0,0),
    (4.47,2.24,0,0),(5.2,2.13,.02,0),(6.6,1.97,.09,0),(9.4,1.74,.25,.07),
    (12.,1.68,.29,.27),(16.,1.58,.12,.59),(20.,1.43,.22,.61),
    (26.,1.39,-.04,1.06),(35.,1.21,-.32,1.71),(43.,.88,-.58,2.21),
    (52.,.67,-1.03,2.49),(59.,.42,-1.19,2.72),(66.,.14,-1.1,2.84),(69.1,.04,-.9,2.93)]
# A slightly loose silhouette on the root flare, deep ridges in the lower bark,
# then smoother, narrower strips by the crown.
def cut(y):
    return np.interp(y,[-1.15,.12,1.71,2.58,2.92,3.17,3.38,3.55,3.62],
                     [1.41,1.35,1.26,1.25,1.19,1.082,.89,.48,0.])
def tree_axis(rows,y):
    h,r,x,z=np.asarray(rows).T
    return Y*y+X*np.interp(y,h,x)+Z*np.interp(y,h,z),np.interp(y,h,r)
def sculpture(m,kind,rows,lod):
    halves=kind==1
    count=((136,63,23) if kind==0 else (105,47,22) if halves else (85,43,17))[lod]
    walnut=rgb('aa5435') if kind==0 else rgb('a45937') if halves else rgb('ae5c3c')
    for side in ([-1,1] if halves else [1]):
        previous,ends=None,None
        for row,(y,r,dx,dz) in enumerate(rows):
            if lod==2 and row%2 and row!=len(rows)-1 and (not halves or y>4.):continue
            axis=np.array([dx,y,dz])
            width=cut(y) if halves else 0
            reach=1.-min(1.,max(0.,y-2.)/7.)
            a0,a1=0,2*pi
            offset=.46*min(1.,max(0.,(15-y)/10))
            lateral=offset+side*width
            if halves:
                phi=math.acos(lateral/r)
                a0,a1=(-phi,phi) if side==1 else (phi,2*pi-phi)
            base=len(m.p)
            points=[]
            for i in range(count+1):
                a=a0+(a1-a0)*i/count
                b=a+.042*sin(.42*y+1.4*kind+2*a)+.017*sin(7*a+y*.19)
                root=(.18*max(0.,cos(7*a+sin(a*4)*.533+kind))**4+.06*sin(11*a+.61)+.039*cos(5*a+1.8))
                rib=sin(18*b+2.1*sin(7*b)+kind)+.71*sin(29*b+1.61)+.43*sin(59*b+sin(4*a))
                seam=max(0.,cos(24*b+1.33*sin(3*a)))**7
                rugose=1+root*math.exp(-max(y,0)*.39)+.024*rib-.038*seam
                if halves and y<10:
                    rugose=1+(rugose-1)*min(1.,min(i,count-i)*13/count)
                p=axis+face(a)*(r*rugose)
                points.append((a,p))
                burn=0.
                if kind==0:
                    # North and southwest scars narrow as they climb.
                    for centre,height,span in [(2.54,6.29,.43),(3.37,3.89,.28),(4.97,8.39,.37),(.76,4.06,.29)]:
                        d=abs(a-centre+.026*sin(y*1.33))+.43*max(0.,y/height)**1.12
                        burn=max(burn,min(1.,max(0.,(span+.036-d)*11.)))
                    p-=face(a)*burn*(.26+.085*sin(23*a))
                warm=walnut*(1.-burn)+rgb('3c2823')*burn
                warm=warm*(1.014+.079*rib-.19*seam+.081*sin(a*8+y*.32))
                warm=warm*(1-.38*math.exp(-max(.0,y)*.8))
                m.point(p,Y,warm,.032,(a*.159,y*.049))
            for i,(a,p) in enumerate(points):
                prev=points[i-1 if i else (0 if halves else count-1)][1]
                nxt=points[i+1 if i<count else (count if halves else 1)][1]
                slope=Y+.14*X*min(.7,dx)+face(a)*(-.07-.39*reach)
                normal=norm(cross(slope,nxt-prev))
                m.n[base+i]=norm(normal*.71+face(a)*.29)
                if previous is not None and i:m.strip(previous+i-1,base+i-1,base+i,previous+i)
            previous=base
            if not halves or y>3.62:continue
            # Close each cheek from the front lip to the back, leaving
            # actual negative space. Top rows meet over the wheel line.
            left,right=sorted([points[0][1],points[-1][1]],key=lambda p:p[2])
            level=len(m.p)
            for k in range(13):
                t=k/12
                p=left*(1.-t)+right*t
                p[0]+=side*width*.066*sin(pi*t)*sin(6*t+1.3*y)
                n=norm(-X*side*min(1.,width*1.9)-Y*min(1.,max(0.,(y-2.47)*.89)))
                light=.98-.43*sin(pi*t)
                col=rgb('7c422c') if k in (0,12) else rgb('b27a4d')
                m.point(p,n,col*light*(.84+.085*sin(y*7.4+t*1.93)),.112,(t,.1*y))
                if ends is not None and k:
                    q=[level+k-1,level+k,ends+k,ends+k-1]
                    m.strip(*(q[::-1] if side==1 else q))
            ends=level

def canopy(m,kind,rows,lod):
    # Nearest branches of the Grizzly Giant reach southwest. Its broken
    # skyline is quite different from the clean spire of the tunnel tree.
    branches=[
        (15.8,1.99,7.98,1.03,4.16),(16.21,5.54,5.3,.73,6.31),(18.4,2.96,8.12,.72,3.19),
        (19.7,1.55,6.83,.62,3.13),(20.56,.58,6.58,.61,3.16),(21.02,3.77,7.,.56,5.59),
        (26.38,2.86,8.88,.77,3.41),(26.7,3.81,9.94,.76,8.12),(27.7,2.01,7.8,.72,3.8),
        (28.25,5.53,7.01,.72,6.3),(29.6,.76,7.1,.57,3.9),(31.05,1.38,7.75,.54,4.08)
    ] if kind==0 else []
    bark=rgb('995032') if not kind else rgb('974e2f')
    tone=rgb('5b7a43') if kind==1 else rgb('698147')
    h=rows[-1][0]
    q=Random(953+kind*953)
    for j in range(49):
        height=(32.6 if kind==0 else 14.3 if kind==1 else 22.6)
        f=j/49.
        crown=(height+(h-height-2.3)*f)
        length=(5.98 if kind==0 else 4.21 if kind==1 else 5.13)*(1.12-f**3*.66)*q.uniform(.7,1.18)
        branches.append((crown,2.4*j+q.uniform(-.48,.38),length,.49*(1-f*.67),q.uniform(1.91,4.35)))
    for j,(y,a,length,girth,rise) in enumerate(branches):
        if lod==2 and j>15 and j%2:continue
        u=Random(4337+j*93).uniform
        start,r=tree_axis(rows,y)
        out=face(a)
        side=face(a+pi*.5)
        start+=out*r*.65
        shoulder=start+out*(length*.36)+side*u(-.9,.92)+Y*u(-.09,.64)
        middle=shoulder+out*(.39*length)+Y*rise*.46+side*u(-1.06,1.03)
        tip=middle+out*(.25*length)+Y*rise*.54
        if lod<2 or j<12:
            m.tube([start,shoulder,middle,tip],np.array([1.15,.838,.439,.12])*girth,bark,.122,
                   (12,7,5)[lod] if j<12 else (6,4,3)[lod],True)
        # Upright forks and short downward sprays catch the backlight.
        for k in range((5,3,2)[lod]):
            e=1 if k%2 else -1
            v=u(-.38,.75)*out+e*side
            sag=u(-.68,.71)
            anchor=(middle+tip)*.5 if k==0 else middle if k==1 else shoulder if k==2 else tip
            high=anchor+v*u(1.16,2.92)+Y*(u(1.12,3.59)+sag)
            if not lod:
                m.tube([anchor,anchor*.45+high*.55-Y*.68,high],[girth*.333,girth*.17,.033],bark*.79,.121,5)
            light=tone*u(.78,1.11)
            if kind==0 and j<6:light*=.84
            scale=(1.06,1.56,2.36)[lod]*(1.-max(y/h-.8,0)*2)
            for t in range((6,4,3)[lod]):
                n=face(a+t*2.41+.37*j)
                d=face(a+t*2.41+.37*j+pi*.5)
                b=high+n*(.11*t)
                spray(m,b-Y*1.71*scale,b+Y*.82*scale+n*1.43*scale,(d+.37*Y)*scale*1.264,
                      light*(.86+.056*t),(j+t)%4,.45)
                if lod==0:
                    spray(m,b+n*.9-Y*.57,b+n*2.63+Y*.21,(Y+d*.54)*.85,light*.94,(j+t+1)%4)
    if lod==2:return
    for j in range(16):
        a=j*2.4+kind
        d=face(a)
        centre,r=tree_axis(rows,4+j*.82)
        if kind==1 and j<5:continue
        anchor=centre+d*r*.938
        cusp=anchor+d*(.37+.31*sin(j*.87)+.21)+Y*.12
        m.tube([anchor,cusp,(anchor+cusp)*.5+d*.78+Y*(.16+.37*sin(j*.91))],
               [.259,.165,.122],bark*.58,.13,7,True)

def evergreen(kind,lod):
    m=Model()
    if kind==0:rows=GIANT
    elif kind==1:rows=TUNNEL
    else:rows=[(y*1.05,r*.674,x*(-.56),z*.54)for y,r,x,z in GIANT]
    sculpture(m,kind,rows,lod)
    canopy(m,kind,rows,lod)
    return m.output()

def build(lib,detail):
    for key,shape in [('grovePost',pale),('groveRail',rails),('groveBoard',panel),('grovePlaque',wayside)]:
        lib.add(key,52,[shape()])
    for index,key in enumerate(('sequoiaGiant','sequoiaTunnel','sequoiaGrace')):
        lib.add(key,36,[evergreen(index,2)])
        detail.add(key,36,[evergreen(index,k)for k in (0,1)])

def pale():
    m=Model()
    # Cedar post with two recessed square pockets and iron pins.
    m.beam(-Y*.51,Y*1.017,.174,.167,rgb('98704f'),.073,X,.16)
    for y in (.36,.791):
        m.beam(Y*(y-.083),Y*(y+.083),.182,.121,rgb('674836'),.13,X)
        m.tube([Y*y-Z*.099,Y*y+Z*.099],.020,rgb('453328'),.59,7,True)
    return m.output()

def rails():
    m=Model()
    for y,w in [(.36,.096),(.791,.108)]:
        m.beam(Y*y-X*.501,Y*y+X*.501,.136,w,rgb('b18e68'),.127,Y)
    return m.output()

def panel():
    m=Model()
    from entrance import title
    ink=rgb('473222')
    for sign in [-1,1]:
        d=X*sign*1.64
        m.beam(d-Y*.52,d+Y*1.517,.188,.209,rgb('805139'),.162,X)
        m.beam(d+Y*1.52,d+Y*1.62,.194,.221,rgb('604433'),.151,X)
        m.tube([d-Y*.08,d+Y*.107],.175,rgb('62503a'),.126,8,True)
    for y in [.788,1.006,1.224,1.442]:
        m.beam(-X*1.55+Y*y,X*1.55+Y*y,.219,.159,ink,.126,Y,.058)
    for x0 in [-1.485,1.485]:
        for y in [.82,1.424]:
            m.tube([x0*X+Y*y-Z*.066,x0*X+Y*y-Z*.102],.021,rgb('ae8d63'),.644,6,True)
    title(m,'MARIPOSA GROVE',1.24,-.086,.155,.175)
    title(m,'OF GIANT SEQUOIAS',.927,-.086,.123,.13)
    return m.output()

def wayside():
    m=Model()
    for y in (-.481,.481):
        q=X*y
        m.beam(q-Y*.31,q+Y*.8,.118,.119,rgb('69513b'),.16,X)
    p=Y*.82
    plate=norm(Z*.773+Y*.374)
    m.beam(p-X*.686,p+X*.686,.683,.092,rgb('5e4531'),.175,plate)
    n=cross(plate,X)
    m.plate(p+n*.047,-X*.625,plate*.302,rgb('d7c7a1'),.57)
    m.plate(p+n*.052+X*.389,-X*.211,plate*.276,rgb('47523d'),.67)
    m.plate(p+n*.053+plate*.239-X*.232,-X*.33,plate*.024,rgb('8e4130'),.64)
    for k in range(6):
        w=.317-.032*cos(k*5.)
        m.plate(p+n*.055+plate*(.13-k*.059)-X*(w-.091),-X*w,plate*.009,rgb('6e6653'),.6)
    # A small sectional drawing of a sequoia on each interpretive panel.
    for j in range(5):
        o=p+n*(.058+.001*j)+X*.392
        m.tube([o-n*.002,o+n*.005],.175-.034*j,rgb('ddba83')*(.88+.074*(j%2)),.73,17,True)
    return m.output()

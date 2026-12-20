"""Small-batch roadsigns, with custom stroke lettering and folded edges.

One square print sheet for an entire district. Dimensions are in metres,
with the readable face toward local +Z. Materials use the field kit's tag
59. All geometry is original. The stencil alphabet is shared with Joshua.
"""
import io
import math
import numpy as np
from PIL import Image, ImageDraw

from lettershop import LETTERS, contours
from craft import X, Y, Z, rgb, Model

EXTRA = {
 'X':'M0 0 L10 14 M10 0 L0 14', 'Z':'M0 0 L10 0 L0 14 L10 14',
 '-':'M0 7 L7 7', '.':'M.5 13.25 L.55 13.4',
 '%':'M.1 14 L11.9 0 M2 0 C-1.1 0 -1 4.5 2 4.5 C5.3 4.5 5.3 0 2 0 M10 9.6 C7 9.6 7 14 10 14 C13 14 13 9.6 10 9.6',
 "'":'M.2 0 L0 2.7',
 'x':'M.5 5 L8 14 M7.8 5 L.5 14',
 'j':'M4 5 L4 14 Q4 18 0 17 M4 .1 L4 .2',
}
GLYPHS={**LETTERS,**EXTRA}
ADVANCE={'J':9,'I':1.1,'i':1.,'l':1.,'m':12.,'r':6.,'t':5.,' ':6.2,
         '1':5.7,'%':12.,'.':1.5,"'":1.5,'-':7.,'j':4.,'M':11.,'W':14.}

class Sheet:
    size=2048
    ss=3
    def __init__(self):
        self.pixels=Image.new('RGB',(self.size,self.size),(63,51,40))
        self.rects={}
    def panel(self,name,rect,fill,ink,frame=None,inset=10,curve=28,thick=11):
        x,y,w,h=rect
        assert name not in self.rects and min(x,y)>=0 and x+w<=self.size and y+h<=self.size
        assert all(x>=a+c or y>=b+d or x+w<=a or y+h<=b for a,b,c,d in self.rects.values())
        self.rects[name]=rect
        self.key=name
        self.ink=ink
        s=self.ss
        self.art=Image.new('RGB',(s*w,s*h),fill)
        self.pen=ImageDraw.Draw(self.art)
        if frame:
            self.pen.rounded_rectangle([s*inset,s*inset,s*(w-inset),s*(h-inset)],s*curve,outline=frame,width=s*thick)
    def line(self,points,w,color=None):
        p=[(round(x*self.ss),round(y*self.ss))for x,y in points]
        size=round(w*self.ss)
        ink=color or self.ink
        self.pen.line(p,ink,width=size,joint='curve')
        r=size*.5
        for x,y in (p[0],p[-1]):
            self.pen.ellipse((x-r,y-r,x+r,y+r),ink)
    def polygon(self,points,color=None):
        self.pen.polygon([(round(x*self.ss),round(y*self.ss)) for x,y in points],color or self.ink)
    def font(self,s,cx,cy,width,height,weight=.132,track=4.95,color=None):
        widths=[ADVANCE.get(c,8. if c.islower() else 10.) for c in s]
        step=width/(sum(widths)+track*(len(s)-1))
        x=cx-width*.5
        for c,advance in zip(s,widths):
            if c!=' ':
                for line in contours(GLYPHS[c]):
                    self.line([(x+step*(v.real-(1.2 if c=='1' else 0)),cy+height*(v.imag/14-.5)) for v in line],
                              height*weight,color)
            x+=step*(advance+track)
    def done(self):
        x,y,w,h=self.rects[self.key]
        self.pixels.paste(self.art.resize((w,h),Image.Resampling.LANCZOS),(x,y))
    def data(self):
        buf=io.BytesIO()
        self.pixels.save(buf,format='PNG')
        return np.frombuffer(buf.getvalue(),dtype='u1')
    def plate(self,m,name,x,y,z,width,height,lod,radius=.04):
        u,v,du,dv=self.rects[name]
        tint=rgb('fffefd')
        rim=rgb('bbaea0')
        w,h=width/2,height/2
        def uv(a,b):
            return ((u+2+(du-4)*(.5+a/width))/self.size,(v+2+(dv-4)*(.5-b/height))/self.size)
        if lod:
            m.plate(X*x+Y*y+Z*z,X*w,Y*h,tint,.813,[uv(a*w,b*h) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]])
            m.plate(X*x+Y*y+Z*(z-.014),-X*w,Y*h,rim,.56)
            return
        start=X*x+Y*y+Z*z
        loop=[]
        for side,(dx,dy) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
            for t in range(6):
                a=math.pi*.5*(side+t/5.)
                loop.append(((w-radius)*dx+radius*math.cos(a),(h-radius)*dy+radius*math.sin(a)))
        for sign,d,tone,surface in [(1,0.,tint,.813),(-1,-.019,rim,.56)]:
            k=len(m.p)
            m.point(start+Z*d,Z*sign,tone,surface,uv(0,0))
            for i,(a,b) in enumerate(loop):
                m.point(start+X*a+Y*b+Z*d,Z*sign,tone,surface,uv(a,b))
                j=k+1+(i+1)%len(loop)
                m.f.append((k,k+1+i,j) if sign>0 else (k,j,k+1+i))
        for j,(a,b) in enumerate(loop):
            c,d=loop[j-1]
            normal=np.array([b-d,c-a,0.])
            normal/=np.linalg.norm(normal)
            near=start+X*c+Y*d
            far=start+X*a+Y*b
            m.quad([near-Z*.019,far-Z*.019,far,near],normal,rim,.58)

def fitting(m,v,size=.023):
    m.tube([v,v+Z*.004],size,rgb('776552'),.52,12,True)
    m.tube([v+Z*.002,v+Z*.012],size*.629,rgb('b4ae93'),.55,6,True)
    m.tube([v+Z*.012,v+Z*.014],size*.348,rgb('646359'),.48,6,True)

def highway(sheet,name,width,height,bottom,posts,lod,timber=False):
    m=Model()
    cap=bottom+height
    steel=rgb('b8b3a5')
    brace=rgb('928d7d')
    sheet.plate(m,name,0,bottom+.5*height,.023,width,height,lod,min(.061,.08*height))
    for x in posts:
        foot=X*x-Z*(.081 if timber else .066)
        if timber:
            m.beam(foot-Y*.76,foot+Y*(cap+.072),.16,.16,rgb('885431'),.243,X,.15)
            if not lod:
                m.beam(foot+Y*(cap+.045),foot+Y*(cap+.096),.168,.166,rgb('65412d'),.22,X)
                m.beam(foot-Y*.145,foot+Y*.144,.174,.174,rgb('4d3628'),.25,X)
        else:
            m.beam(foot-Y*.8,foot+Y*(cap-.049),.075,.084,steel,.54,X)
            if not lod:
                m.beam(foot-Y*.14,foot+Y*.16,.097,.11,brace,.52,X)
                for sign in (-1,1):
                    edge=foot+Z*.042+X*.036*sign
                    m.beam(edge+Y*.156,edge+Y*(cap-.056),.014,.023,steel,.57,X)
                for y in np.arange(.21,bottom-.023,.076):
                    m.tube([foot+Z*.041+Y*y,foot+Z*.043+Y*y],.008,rgb('383d3c'),.419,7,True)
        if not lod:
            for step in (.13,.87):
                point=X*x+Y*(bottom+height*step)
                fitting(m,point+Z*.023)
                if not timber:
                    m.beam(point-Z*.022,point+Z*.003,.112,.073,brace,.51,X)
                    m.tube([point-Z*.103,point-Z*.131],.018,brace,.51,6,True)
    if not lod and width>1.38:
        for y in (cap-.058,bottom+.056):
            a=Y*y-Z*.006
            m.beam(a-X*width*.468,a+X*width*.468,.021,.017,steel,.62,Y)
    return m.output()

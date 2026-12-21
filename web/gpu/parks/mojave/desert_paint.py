"""Ground stencils. Fit a few high-resolution stamps to measured edge,
paint and apron controls. No photographs are sampled into the stamps.
The 3-channel mip chain encodes pavement, old white and highway yellow.
"""
import io
import numpy as np
from PIL import Image,ImageDraw

EMPTY=(128,0,0)
ASPHALT=(255,0,0)
SAND=(0,0,0)
WHITE=(255,247,0)
YELLOW=(255,0,244)

class Plate:
    scale=3
    def __init__(self,box,ppm):
        l,t,r,b=box
        self.origin=np.array([l,t])
        self.rect=[l,t,r-l,b-t]
        self.ppm=ppm
        self.size=((r-l)*ppm,(b-t)*ppm)
        self.image=Image.new('RGB',tuple(x*self.scale for x in self.size),EMPTY)
        self.draw=ImageDraw.Draw(self.image)
    def map(self,p):
        return [tuple(x)for x in np.round((np.array(p)-self.origin)*(self.ppm*self.scale)-.5).astype(int)]
    def polygon(self,p,tone=ASPHALT):
        self.draw.polygon(self.map(p),fill=tone)
    def line(self,p,width,tone=WHITE):
        self.draw.line(self.map(p),fill=tone,width=max(1,round(self.ppm*width*self.scale)),joint='curve')
    def shield(self,anchor,degrees,w,h):
        # Opposed white stencils at the Amboy services. The edge and
        # the counters of the hand-painted sixes have slightly different wear.
        angle=np.radians(degrees)
        mat=np.array([[np.cos(angle),np.sin(angle)],[-np.sin(angle),np.cos(angle)]])
        def q(uv):return anchor+(np.array(uv,dtype=float)*[w,h])@mat
        def stroke(vertices,width):self.line(q(vertices),width,WHITE)
        edge=[(0.,.483),(.147,.438),(.331,.413),(.421,.376),(.476,.314),(.481,.22),
              (.449,.136),(.412,.054),(.412,-.037),(.446,-.14),(.486,-.203),(.397,-.418),
              (.286,-.392),(.186,-.389),(.108,-.407),(.039,-.444),(0.,-.475)]
        stroke([(-x,z)for x,z in edge[:0:-1]]+edge,.068)
        six=[(.12,-.088),(.103,-.126),(.046,-.146),(-.032,-.134),(-.095,-.07),(-.127,.03),
             (-.125,.132),(-.098,.198),(-.044,.235),(.052,.231),(.101,.202),(.132,.134),
             (.124,.062),(.098,.012),(.034,-.023),(-.046,-.016),(-.11,.039)]
        for x in [-.167,.167]:stroke([(x+a,b+.043)for a,b in six],.134)
        for j,parts in enumerate([
            [[(0,1),(0,0),(.7,0),(1,.1),(1,.37),(.69,.5),(0,.5)],[(.5,.5),(1,1)]],
            [[(.3,0),(.7,0),(1,.22),(1,.79),(.7,1),(.3,1),(0,.8),(0,.2),(.3,0)]],
            [[(0,0),(0,.78),(.3,1),(.68,1),(1,.78),(1,0)]],
            [[(0,0),(1,0)],[(.5,.0),(.5,1)]],
            [[(1,0),(0,0),(0,1),(1,1)],[(0,.5),(.8,.5)]]
        ]):
            for curve in parts:stroke([(-.33+.141*j+.093*x,-.299+.141*z)for x,z in curve],.043)
    def finish(self):
        return self.image.resize(self.size,Image.Resampling.BOX)

class Pavement:
    def __init__(self,s,size):
        self.s=s
        self.field=s.source('field-controls.json')
        self.pages=[]
        self.atlas=Image.new('RGB',size,EMPTY)
    def put(self,page,x,y):
        w,h=self.atlas.size
        u,v=page.size
        assert x>=0 and y>=0 and x+u<=w and y+v<=h,(x,y,u,v)
        assert all(x+u<=r[4]*w+.01 or y+v<=r[5]*h+.01 or
                   x>=(r[4]+r[6])*w-.01 or y>=(r[5]+r[7])*h-.01 for r in self.pages)
        self.pages.append(page.rect+[x/w,y/h,u/w,v/h])
        self.atlas.paste(page.finish(),(x,y))
    def stack(self,page,value):
        page.polygon(self.s.to_local(value['outer_EN_m']))
        for ring in value.get('islands_EN_m',[]):page.polygon(self.s.to_local(ring),SAND)
    def amboy(self):
        fc=self.field
        tile=Plate((789,-1626,885,-1570),16)
        self.stack(tile,fc['aprons']['XA06'])
        for key in ('throughStrokes_EN_m','slantedStrokes_EN_m'):
            for p in fc['parkingLines'][key]:
                tile.line(self.s.to_local(p),.103,(255,204,0))
        self.put(tile,0,0)
        tile=Plate((1185,-1705,1260,-1630),6)
        self.stack(tile,fc['aprons']['XA05'])
        self.put(tile,1576,0)
        # One edge of the double-yellow is interrupted at the access turn.
        # These are continuous strokes between the measured dashes only.
        for key,box,ppm,x,y in [('XA03',(1394,-1983,1426,-1958),24,0,928),
                                  ('XA22',(3512,-1540,3548,-1503),19,811,928)]:
            tile=Plate(box,ppm)
            a=fc['highwayPaint'][key]
            for k in ['whiteRight_EN_m','whiteLeft_EN_m']:
                for line in a[k]:tile.line(self.s.to_local(line),.137)
            centers=[]
            for line in a['yellowCentre_EN_m']:
                v=self.s.to_local(line)
                centers.extend(v)
                o=(v[1]-v[0])[::-1]*[-1,1]
                o*=.122/np.linalg.norm(o)
                for e in [-1,1]:tile.line(v+e*o,.114,YELLOW)
            if key=='XA03':
                tile.line(centers[1:3],7.17,ASPHALT)
                tile.line(self.s.to_local(a['whiteLeft_EN_m'][0]),.137)
                tile.line(self.s.to_local(a['spurStopBar_EN_m']),.322)
            else:
                tile.line(centers[1:3],7.14,ASPHALT)
                for p in a['stopBars_EN_m']:tile.line(self.s.to_local(p),.308)
            self.put(tile,x,y)
        tile=Plate((4219,-1785,4231,-1776),40)
        for shield in fc['highwayPaint']['XA27']['whiteRouteShields']:
            tile.shield(self.s.to_local(shield['centre_EN_m']),shield['travelHeading_grid_deg'],
                        shield['approx_inscribed_width_m'],shield['approx_inscribed_length_m'])
        self.put(tile,1550,509)
        # A second pair brackets the Crater Road junction at unequal
        # distances. It is separate from the two in front of the café.
        for j,shield in enumerate(fc['highwayPaint']['XA03']['whiteRouteShields']):
            p=self.s.to_local(shield['centre_EN_m'])
            x,z=map(round,p)
            tile=Plate((x-4,z-4,x+4,z+4),48)
            tile.shield(p,shield['travelHeading_grid_deg'],shield['approx_inscribed_width_m'],shield['approx_inscribed_length_m'])
            self.put(tile,1540,874+396*j)
    def kelso(self):
        tile=Plate((1837,2111,1917,2149),6)
        self.stack(tile,self.field['trailheadApron'])
        self.put(tile,8,12)
        tile=Plate((6347,1066,6428,1113),7)
        tile.polygon(self.s.to_local(self.field['kelbakerJunction']['gravelMouth_EN_m']))
        self.put(tile,8,249)
    def artists(self):
        from desert_death import stalls
        detail=self.s.source('roadside.json')
        tile=Plate((1398,-368,1720,-236),6)
        self.stack(tile,self.field['palette'])
        tile.line(self.s.to_local(np.array(detail['spur']['returnBar_ENH_m'])[:,:2]),.341,(255,213,0))
        self.put(tile,8,8)
        tile=Plate((-769,3394,-672,3487),9)
        self.stack(tile,self.field['southEntry'])
        self.put(tile,8,825)
        tile=Plate((1312,3088,1457,3234),10)
        self.stack(tile,self.field['firstHill'])
        stalls(self.s,tile,detail)
        self.put(tile,8,1672)
    def finish(self):
        a=io.BytesIO()
        self.atlas.save(a,format='PNG',compress_level=8)
        return np.frombuffer(a.getvalue(),'u1'),self.pages

def stencils(s):
    size={'AMBO':(2048,1664),'KELS':(592,592),'ARTD':(1984,3136)}
    sheet=Pavement(s,size[s.code])
    getattr(sheet,s.name)()
    return sheet.finish()

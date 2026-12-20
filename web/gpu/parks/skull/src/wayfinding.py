"""Original sign plates drawn against the park photographs and our metre plan. No web fonts, emblems or baked photographs."""
import cairo, math
import numpy as np
atlas=2048
SERIF='Nimbus Roman';GOTHIC='Nimbus Sans';BOLD='Nimbus Sans Narrow'
umber='61392f';cream='fff6da';night='342522';ink='282a23'
def tile(key):
 if key<24:return (512*(key%4),256*(key//4),512,256)
 v=key-24
 return 128*(v%16),1536+64*(v//16),128,64
def uv(key):
 x,y,w,h=tile(key)
 a,b,c,d=(np.array([x+3,y+3,x+w-3,y+h-3])/atlas).tolist()
 return [[a,d],[c,d],[c,b],[a,b]]
def paint():
 from journey import base,road,camp_roads
 work=cairo.ImageSurface(cairo.FORMAT_RGB24,atlas*2,atlas*2)
 g=cairo.Context(work);g.scale(2,2)
 def color(s):
  g.set_source_rgb(*[int(s[i:i+2],16)/255 for i in (0,2,4)])
 def rect(x,y,w,h,s,line=0):
  color(s);g.rectangle(x,y,w,h);g.set_line_width(line)
  if line:g.stroke()
  else:g.fill()
 def start(k,back=umber,border=True):
  g.restore();g.save();x,y,w,h=tile(k);g.translate(x,y);g.scale(w/512,h/256)
  g.rectangle(0,0,512,256);g.clip()
  rect(0,0,512,256,back)
  if border:rect(12,12,488,232,cream,5.)
 def label(s,x,y,sz,maxw=477,font=SERIF,strong=0,c=cream,justify=.5):
  g.save();g.translate(x,y);g.select_font_face(font,0,strong);g.set_font_size(sz)
  xx,yy,w,h,_,_=g.text_extents(s);scale=min(1.,maxw/max(w,1));g.scale(scale,1)
  g.move_to(-xx-w*justify,-yy-h*.5)
  color(c);g.show_text(s);g.restore()
 def arrow(x,y,r=1.,a=0):
  g.save();g.translate(x,y);g.rotate(a*math.pi/180);g.scale(r,r)
  color(cream);g.move_to(-40,-10)
  for p in [(-1,-10),(-13,-25),(1,-39),(41,0),(1,39),(-13,25),(-1,10),(-40,10)]:g.line_to(*p)
  g.close_path();g.fill();g.restore()
 def trace(m,s,w):
  color(s);g.set_line_width(w);g.move_to(*m[0])
  for p in m[1:]:g.line_to(*p)
  g.stroke()
 g.save()
 start(0)
 label('Skull Rock',256,80,107,439);label('Trail',256,184,100,418)
 start(1)
 label('Skull',190,78,99,293);label('Rock',190,178,99,293);arrow(399,87,.97)
 start(2)
 label('Skull Rock',356,83,69,233)
 label('300 FT AHEAD',354,169,44,254,GOTHIC)
 arrow(67,96,.85,-90);rect(136,71,74,106,cream,2);label('P',172,128,87,67,GOTHIC,1)
 start(3)
 label('Skull Rock',214,81,89,336);label('Nature Trail',214,177,86,340);arrow(430,95,.82,-90)
 start(4)
 label('Jumbo Rocks',256,83,82,435);label('Campground',256,175,86,439)
 start(5)
 label('Amphitheater',208,124,108,344);arrow(430,128,.8,-90)
 start(6,night)
 label('Restroom',256,123,124,429,GOTHIC,1)
 start(7,night)
 label('P',110,128,175,129,GOTHIC,1);label('Parking',322,125,112,282,GOTHIC,1)
 start(8,'b42f21',False)
 label('STOP',256,128,175,438,GOTHIC,1)
 start(9,night)
 label('Discovery',256,83,94);label('Trail',256,179,94)
 start(10)
 label('Jumbo Rocks',259,79,90,404);label('Campground',217,177,83,357);arrow(436,171,.81,180)
 start(11)
 label('Jumbo Rocks',259,79,90,404);label('Campground',217,177,83,357);arrow(436,171,.81)
 start(12,'ecd7aa',False)
 rect(9,8,494,238,'412d27',5.)
 label('Jumbo Rocks',24,38,38,279,SERIF,1,night,0)
 label('CAMPGROUND',483,37,17,167,GOTHIC,1,night,1)
 rect(24,65,464,2,night)
 for rd in camp_roads:
  trace(rd[::2,:2]*[.42,.52]+[372,-179],'95653c',2.24)
 trace(road[(road[:,0]<-670)&(road[:,1]<754)][::2]*[.42,.52]+[372,-179],night,3.2)
 label('N',458,93,18,26,GOTHIC,1,night)
 for l in range(5):rect(28,167+l*11,83-l%2*19,3,'92754c')
 start(13,'f3dfa7',False)
 rect(0,0,512,61,'333529')
 label('Skull Rock Nature Trail',23,34,39,425,SERIF,1,cream,0)
 for i,c in enumerate(['d4b788','b59568','84623c']):
  p=np.array([[18,192],[46,146+12*i],[70,149+19*i],[120,76+33*i],[148,91+32*i],[174,81+39*i],[206,134+19*i],[252,103+27*i],[278,112+27*i],[309,102+29*i],[362,145+17*i],[386,130+19*i],[397,144+20*i],[421,108+25*i],[468,124+24*i],[498,169+12*i],[498,199],[18,199]])
  color(c)
  for a,b in p:g.line_to(float(a),float(b))
  g.close_path();g.fill()
 for l in range(3):rect(24,211+l*10,193,3,'92754c')
 label('1.7 miles',466,220,24,126,GOTHIC,1,night,1)
 for key,name in enumerate(['Joshua tree','Mojave yucca','Creosote bush','Granite'],14):
  start(key,'eedac2',False);rect(0,0,512,71,night)
  label(name,23,39,46,409,SERIF,1,cream,0)
  for l in range(5):rect(28,102+l*22,181-l%2*29,5,'9a815e')
  rect(259,89,227,141,'c69761')
  if key==17:
   for i in range(3):
    color(['a16749','b97b59','dfa572'][i]);g.arc(315+49*i,179,45+19*(i%2),0,math.pi*2);g.fill()
  else:
   for i in range(-3,4):
    x=374+i*23;y=115+(i*i)*6
    trace([(374,230),(x,172+i*i*3),(x,y)],ink,7)
    for j in range(-4,5):trace([(x,y+14),(x+j*6,y-17+j*j*2)],'43492c',4.)
 # The tall sign by the two payment slots. Pictograms only where fine
 # instructions are too small to resolve in the registration view.
 start(18,'693f37',False)
 rect(18,5,476,246,'e5d4b5',3.1)
 rect(20,165,474,84,'4a332e')
 trace([(105,82),(260,30),(413,82),(105,82)],cream,7.)
 trace([(258,31),(258,82),(327,82)],cream,5.)
 rect(94,96,324,3,cream)
 label('i',248,126,43,123,SERIF,1)
 for j in range(6):rect(77,177+11*j,303-44*(j%3),3,'dcc6aa')
 start(19,'235368')
 label('Recycle',258,122,113,419,GOTHIC,1)
 # The red reservation tag in the later roadside view of site 93.
 start(20,'a5291e',False)
 label('RESERVED',256,61,83,479,GOTHIC,1)
 rect(14,115,484,110,'ede0bb')
 for k in (21,22,23):
  start(k,night);label(['1 – 9','17 – 26','42 – 65'][k-21],210,129,99,291,GOTHIC,1);arrow(405,128,1)
 for i in range(124):
  start(i+24,night,False)
  label(str(i+1),256,129,199,389,GOTHIC,1)
 # Last four small tiles share the packed page with the site numbers.
 def circle(x,y,r,c):
  color(c);g.arc(x,y,r,0,2*math.pi);g.fill()
 def access(u,v,w,h):
  g.save();g.translate(u,v);g.scale(w/130,h/130)
  circle(53,16,12,cream)
  g.set_line_width(9);color(cream);g.arc(49,81,36,.13*math.pi,1.37*math.pi);g.stroke()
  trace([(47,32),(54,72),(94,72),(108,106),(122,102)],cream,10)
  trace([(53,51),(87,51)],cream,8);g.restore()
 start(148,'204472')
 access(9,27,175,200)
 label('RESERVED',333,84,51,276,GOTHIC,1)
 label('CAMPING',333,162,51,258,GOTHIC,1)
 start(149,'302e29')
 access(104,11,302,113)
 for ix in (171,334):
  g.save();g.translate(ix,138);g.scale(1.72,.44)
  circle(0,17,19,cream)
  rect(-19,43,38,96,cream)
  for s in (-1,1):
   rect(-8+12*s,125,16,70,cream);rect(-7+36*s,46,13,77,cream)
  g.restore()
 trace([(15,128),(497,128)],cream,4)
 start(150,'244679')
 access(38,13,436,230)
 start(151,night)
 label('INFORMATION',256,126,128,448,GOTHIC,1)
 g.restore()
 out=cairo.ImageSurface(cairo.FORMAT_RGB24,atlas,atlas)
 q=cairo.Context(out);q.scale(.5,.5);q.set_source_surface(work)
 q.get_source().set_filter(cairo.FILTER_BEST);q.paint()
 out.write_to_png('web/signs.png')
if __name__=='__main__':paint()

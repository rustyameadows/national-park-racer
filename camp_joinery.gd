extends RefCounted
## Small-scale joinery for the travel karts. Distances here are measured in
## the sprung body frame. The nose points toward -Z. Wheels stay independent.
const Cast := preload("res://trail_racers.gd")
const ENAMEL := 0
const HIDE := 1
const METAL := 2
const TWILL := 3
const GLASS := 6
const BULB := 8
const TIMBER := 10
const GOLD := "d59949"
const HONEY := "eba658"
const BRASS := "b67b42"
const IVORY := "ffe4af"
const LINEN := "ede0b9"
const OAK := "a7613c"
const HICKORY := "70412b"
const BELT := "87422a"
const RUSSET := "ba6139"
const COPPER := "ba6740"
const INK := "2a2023"
const IRON := "57433a"
const ALUMINUM := "c5b7a3"
const PINE := "31504b"
const CHILI := "bc3c24"
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const FRONT := Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD)
const TOP := Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
const STARBOARD := Basis(Vector3.FORWARD,Vector3.UP,Vector3.RIGHT)
const PORT := Basis(Vector3.BACK,Vector3.UP,Vector3.LEFT)
const SIDES := [-1.,1.]
var c:Node3D
var id:int
var close:bool

func _init(car:Node3D,number:int)->void:
	c=car
	id=number
	close=not c._distant

func _grain(col:String,amount:float)->String:
	return (Color(col)*amount).to_html(false)

func _rod(a:Vector3,b:Vector3,r:float,col:=BRASS,m:=METAL,tip:=-1.)->void:
	c._tube(a,b,r,col,m,tip)

func _peg(p:Vector3,axis:Vector3,r:float,len:float,col:=GOLD,m:=METAL)->void:
	c._tube(p-axis*.003,p+axis*len,r,col,m)

func _ball(p:Vector3,r:Vector3,col:String,m:=METAL,b:=Basis.IDENTITY)->void:
	c._ball(p,r,col,m,b)

func _dot(p:Vector3,r:float,col:=BRASS,m:=METAL)->void:
	c._ball(p,Vector3.ONE*r,col,m)

func _hoop(p:Vector3,b:Basis,r:float,size:float,col:String,m:=METAL)->void:
	# The local Z basis points out of the ring.
	var n:=12 if not close else clampi(roundi(200.*r),16,36)
	c._grid(n,6 if close else 4,func(u:float,v:float):
		var d:=b.x*cos(u*TAU)+b.y*sin(u*TAU)
		return p+d*(r+size*cos(v*TAU))+b.z*size*sin(v*TAU),col,m)

func _box(p:Vector3,h:Vector3,col:String,m:=ENAMEL,rad:=.014,b:=Basis.IDENTITY)->void:
	# Shared corner radius for all faces, with matching tangent normals on
	# adjacent patches. The extra samples resolve highlights on large casework.
	var r:=minf(rad,.92*minf(h.x,minf(h.y,h.z)))
	if not close and r<.018:r=0.
	var rounded:=close and r>.021
	var steps:=5 if rounded else (3 if r>0. else 1)
	var inner:=h-Vector3.ONE*r
	var coords:=[-1.,-.5,0.,0.,.5,1.] if rounded else ([-1.,0.,0.,1.] if r>0. else [-1.,1.])
	for axis in 3:
		var a:=(axis+1)%3
		var d:=(axis+2)%3
		for side:float in SIDES:
			var normal:=PackedVector3Array()
			c._grid(steps,steps,func(u:float,v:float):
				var dir:=Vector3.ZERO
				dir[axis]=side
				dir[a]=side*coords[roundi(u*steps)]
				dir[d]=coords[roundi(v*steps)]
				var q:=Vector3.ZERO
				q[axis]=inner[axis]*side
				q[a]=side*(1. if u>.5 else -1.)*inner[a]
				q[d]=(1. if v>.5 else -1.)*inner[d]
				dir=dir.normalized()
				if r>0.:normal.append(b*dir)
				return p+b*(q+dir*r),col,m,false)
			if r>0.:
				var field:PackedVector3Array=c._geo[m][1]
				var start:=field.size()-normal.size()
				for i in normal.size():field[start+i]=normal[i]

func _beam(a:Vector3,b:Vector3,w:float,d:float,col:String,m:=TIMBER,up:=Vector3.UP)->void:
	var z:=(b-a).normalized()
	var x:=up.cross(z).normalized()
	if x.is_zero_approx():x=X
	_box((a+b)*.5,Vector3(w,d,a.distance_to(b)*.5),col,m,.009,Basis(x,z.cross(x),z))

func _wire(path:PackedVector3Array,r:float,col:String,m:=METAL,ref:=Z)->void:
	# Parallel curve normals in the drawing plane avoid flared cable elbows.
	var a:=PackedVector3Array()
	var b:=PackedVector3Array()
	for i in path.size():
		var axis:=(path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]).normalized()
		var s:=ref.cross(axis).normalized()
		if s.is_zero_approx():s=(Y if absf(axis.y)<.9 else X).cross(axis).normalized()
		a.append(s)
		b.append(axis.cross(s))
	c._grid(7 if close else 4,path.size()-1,func(u:float,v:float):
		var i:=roundi(v*(path.size()-1))
		return path[i]+(a[i]*cos(TAU*u)+b[i]*sin(TAU*u))*r,col,m)

func _loop(p:Vector3,b:Basis,half:Vector2,r:float,col:String,m:=METAL)->void:
	var pts:=PackedVector3Array()
	for j in 5:
		var sign_x:=1. if j%4 in [0,3] else -1.
		var sign_y:=1. if j%4 in [0,1] else -1.
		var center:=p+b.x*(half.x-2.*r)*sign_x+b.y*(half.y-2.*r)*sign_y
		for k in (1 if j==4 else 4):
			var a:=PI*.5*(j+k/3.)
			pts.append(center+2.*r*(cos(a)*b.x+sin(a)*b.y))
	_wire(pts,r,col,m,b.z)

func _seam(start:Vector3,end:Vector3,col:=LINEN,r:=.0022,pitch:=.024)->void:
	if not close:return
	var n:=maxi(1,int(start.distance_to(end)/pitch))
	for i in n:
		_rod(start.lerp(end,(i+.13)/n),start.lerp(end,(i+.69)/n),r,col,TWILL)

func _buckle(p:Vector3,w:=.032,b:=Basis.IDENTITY,col:=GOLD)->void:
	if close:
		_loop(p,b,Vector2(w*1.14,w*.9),w*.185,col)
		_rod(p-b.x*w,p+b.x*w,w*.144,col)
		_rod(p,p+b.y*.85*w+b.z*w*.15,w*.111,col)
	else:
		_box(p,Vector3(w*1.2,w,.009),col,METAL,.007,b)
		_box(p+b.z*.008,Vector3(w*.78,w*.5,.005),BELT,HIDE,.004,b)

func _headlight(p:Vector3,r:float,axis:=FRONT,metal:=BRASS)->void:
	var d:=axis.z
	_ball(p-d*.417*r,Vector3(.965,.965,.745)*r,metal,METAL,axis)
	_rod(p,p+d*r*.41,r,metal,METAL,r*.926)
	_peg(p+d*r*.4,d,r*.811,.006,"e48a2f" if id==Cast.MAPLE else "fff2ce",ENAMEL if id==Cast.MAPLE else BULB)
	if close:
		_hoop(p+d*r*.44,axis,.863*r,.085*r,"edbf83")
		for j:int in range(-4,5) if id not in [Cast.MAPLE,Cast.VEGA] else []:
			var x:=.154*j
			var q:=p+d*(.41+.18*sqrt(1.-x*x))*r+axis.x*r*x
			var span:=axis.y*(sqrt(.59-x*x)*r)
			_rod(q-span,q+span,.0025,"ffdf95",METAL)
		if id in [Cast.MAPLE,Cast.VEGA]:
			var amber:="a3511b" if id==Cast.MAPLE else "723f21"
			_ball(p+d*.433*r,Vector3(.807,.807,.17)*r,amber,ENAMEL,axis)
			_hoop(p+d*.439*r,axis,.831*r,.092*r,"523425")
			_ball(p+d*.541*r+(axis.y-axis.x)*.319*r,Vector3(.122,.071,.023)*r,"ffddb0",ENAMEL,axis)
			_ball(p+d*.559*r+axis.y*.311*r,Vector3(.049,.043,.014)*r,IVORY,ENAMEL,axis)
		else:_ball(p+d*.413*r,Vector3(.807,.807,.24)*r,"ffe1a2",GLASS,axis)
		if id==Cast.MICA:
			for j in range(-4,5):
				var y:=.154*j
				var q:=p+d*(.41+.18*sqrt(1.-y*y))*r+axis.y*r*y
				var span:=axis.x*(sqrt(.59-y*y)*r)
				_rod(q-span,q+span,.0019,"8e6a49",METAL)

func _rear_lamp(p:Vector3,r:=.054)->void:
	if not close:
		_peg(p,Z,r,.034,BRASS)
		_ball(p+Z*.037,Vector3(.852,.852,.29)*r,"d72312",BULB)
		return
	# Rubber gasket, spun brass shade and an inset prismatic red lens.
	var size:=r*1.173
	_peg(p,Z,size,.012,IRON)
	_rod(p+Z*.01,p+Z*.034,r*1.12,"b98252",METAL,r*.961)
	var center:=p+Z*.034
	_hoop(center,Basis.IDENTITY,r*.922,.0058,"efb675")
	_peg(center,Z,r*.826,.004,INK)
	c._grid(40,7,func(u:float,v:float):
		var q:=.792*(1.-v*.97)
		var depth:=.34-.353*q*q+.032*cos(u*TAU*10.)*minf(1.,q*3.)
		var ray:=X*cos(TAU*u)+Y*sin(TAU*u)
		return center+r*(ray*q+Z*depth),"b8160d",BULB)
	_hoop(center+Z*.251*r,Basis.IDENTITY,r*.506,.0029,"e64c26",ENAMEL)
	_ball(center+Z*.364*r+Y*.211*r-X*.167*r,Vector3(.18,.07,.026)*r,"ffe1b9",ENAMEL)
	for s:float in SIDES:
		_peg(center+r*.95*s*X,Z,.0048,.006,ALUMINUM)

# Mounting points for sewn-on patches, painted roundels and license numerals.
func _print(p:Vector3,b:Basis,poly:Array,col:String,m:=HIDE)->void:
	# Convex foil pieces and printed scraps. The center fan follows the
	# polygon winding, so reflected motifs still face out from their mount.
	var pivot:=Vector2.ZERO
	var area:=0.
	var n:=poly.size()
	for i in n:
		pivot+=poly[i]
		area+=poly[i].cross(poly[(i+1)%n])
	pivot/=float(n)
	c._grid(n,1,func(u:float,v:float):
		var i:=roundi(u*n)%n
		var pt:=pivot.lerp(poly[i if area<0. else (n-i)%n],v)
		return p+b.x*pt.x+b.y*pt.y,col,m)

func _stamp(p:Vector3,b:Basis,diameter:float,col:String)->void:
	for i in 4:
		var v:=Vector2.from_angle(i*PI*.5)
		var t:=v.orthogonal()
		_print(p,b,[v*diameter,diameter*(v*.19+t*.16),Vector2.ZERO,diameter*(v*.19-t*.16)],col,METAL)

func _pine(p:Vector3,b:Basis,w:float,col:String)->void:
	for i in 3:
		var a:=w*(.43-.097*i)
		var root:=p+b.y*w*(.26*i-.453)+b.z*(.00018*i)
		_print(root,b,[Vector2(-a,0.),Vector2(a,0.),Vector2(0.,w*.504)],col)

func _mountain(p:Vector3,w:float,b:Basis,dusk:=false)->void:
	_box(p,Vector3(w,.71*w,.004),IVORY,HIDE,.002,b)
	var a:=p+b.z*.005
	_box(a,Vector3(.865*w,.575*w,.002),"bc5531" if dusk else "739aa5",HIDE,.001,b)
	_peg(a+b.x*(.43 if not dusk else -.416)*w+b.y*.27*w,b.z,.21*w if dusk else .152*w,.003,"ffdb88" if dusk else "ffc253",ENAMEL)
	for j in 2:
		var foot:=a+b.z*(.004+j*.002)-b.y*.58*w
		var tip:=Vector2(((.61*j-.21)*w)*(-1. if dusk else 1.),w*(.96-.31*j))
		var x:=.872*w
		var hue:=("7e4137" if not j else "dd873c") if dusk else ("525969" if not j else "6d8041")
		_print(foot,b,[Vector2(-x,0.),Vector2(x,0.),tip],hue)
		if close and not j:
			var left:=tip.lerp(Vector2(-x,0.),.29)
			var right:=tip.lerp(Vector2(x,0.),.22)
			_print(foot+b.z*.001,b,[left,tip,right,Vector2(tip.x+.028*w,tip.y-.297*w)],LINEN)
	if close:
		for j in 3:
			_pine(a+b.z*(.008+.00068*j)+b.x*w*(-.677+j*.201)-b.y*w*(.164+j*.094),b,w*(.841-j*.213),"183c30")

func _worn(p:Vector3,b:Basis,w:float,col:String)->void:
	if not close:return
	for i in 9:
		var a:=float(i+1)
		var d:=Vector2(w*(.012+.031*absf(cos(a*5.73))),.001+.002*absf(sin(2.62*a)))
		var center:=p+b.x*(sin(a*4.53)*w)+b.y*(.006*sin(8.26*a))+b.z*(.00012*i)
		_print(center,b,[Vector2(-d.x,d.y),Vector2(d.x,0.),Vector2(-d.x*.3,-d.y)],col)

func _digit(p:Vector3,b:Basis,value:int,unit:float,col:String)->void:
	# Painted numerals use one connected stroke to avoid beveled overlap.
	var strokes:=[
		[0,5,2,4,2.5,2,2.5,-2,2,-4,0,-5,-2,-4,-2.5,-2,-2.5,2,-2,4,0,5,2,4],
		[-2,3,0,5,0,-5],
		[-2.5,2.5,-2,4,0,5,2,4.5,2.5,3,2.25,1.6,-2.5,-4.25,-2.5,-5,2.9,-5],
		[-2.5,4,0,5,2,4.5,2.6,3,2.3,1.5,.6,0,-.7,0,.7,0,2.3,-1,2.6,-3,1.8,-4.5,0,-5,-2.6,-4],
		[1.4,-5,1.4,5,-2.8,-1,-2.8,-1.5,3.4,-1.5],
		[2.6,5,-2,5,-2,.3,0,1,2,.4,2.6,-1.6,2.4,-3.6,1,-5,-1,-5,-2.6,-4],
		[2.4,4.5,1,5,-1,4.7,-2.3,2.6,-2.5,0,-2.5,-3,-1.6,-4.6,0,-5,1.9,-4.4,2.6,-2.4,2,.2,.25,.9,-2.5,-.4],
		[-3,5,2.4,5,-1.4,-5],
		[0,0,-2,1,-2.6,3,-1.8,4.7,0,5,1.8,4.7,2.6,3,2,1,0,0,-2,-1,-2.6,-3,-1.8,-4.7,0,-5,1.8,-4.7,2.6,-3,2,-1,0,0],
		[-2.4,-4.5,-1,-5,1,-4.7,2.3,-2.6,2.5,0,2.5,3,1.6,4.6,0,5,-1.9,4.4,-2.6,2.4,-2,-.2,-.25,-.9,2.5,.4]]
	var stroke:Array=strokes[value]
	var count:=int(stroke.size()/2)
	for i in range(1,count):
		var x0:=Vector2(stroke[2*i-2],stroke[2*i-1])
		var x1:=Vector2(stroke[2*i],stroke[2*i+1])
		var dir:=(x1-x0).normalized()
		var approx:=Vector2(dir.y,-dir.x)
		c._grid(1,1,func(u:float,v:float):
			var q:=x0.lerp(x1,v)+approx*(u-.5)*1.8+dir*(v-.5)*.91
			return p+unit*(b.x*(q.x+.102*q.y)+b.y*q.y)+.00008*i*b.z,col,HIDE,false)

func _plate(p:Vector3,num:String,b:=Basis.IDENTITY)->void:
	var w:=.124 if num.length()>1 else .095
	_box(p,Vector3(w,.083,.019),IRON,METAL,.013,b)
	_box(p+.018*b.z,Vector3(w-.008,.075,.007),IVORY,ENAMEL,.006,b)
	for s:float in SIDES:
		var stud:=p+b.x*(w-.025)*s+b.z*.024
		if close:
			_peg(stud,b.z,.009,.002,"836445")
			_peg(stud+b.z*.002,b.z,.0068,.004,"e2a458")
			_rod(stud+b.z*.006-(b.x+b.y)*.0034,stud+b.z*.006+(b.x+b.y)*.0034,.0012,IRON)
		else:_peg(stud,b.z,.007,.004,BRASS)
	if close:
		_loop(p+b.z*.024,b,Vector2(w-.011,.073),.003,"ce9351")
		_loop(p+b.z*.0245,b,Vector2(w-.016,.068),.0016,BELT)
	for i in num.length():
		_digit(p+b.z*.026+b.x*(i-(num.length()-1)*.5)*.072,b,int(num[i]),.0097,INK)

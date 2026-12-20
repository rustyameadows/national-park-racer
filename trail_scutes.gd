extends RefCounted
## Tortoise plates. Lay a staggered field along the curved body, then
## bisect the gap to each neighbour. A low dome and a rolled edge give
## each scale a tangent and a real highlight when the arm turns.
const SKIN:=16
var c
var rng:=RandomNumberGenerator.new()

func _init(car)->void:
	c=car
	rng.seed=7178

func _cell(points:Dictionary,at:Vector2i)->PackedVector2Array:
	var poly:=PackedVector2Array([Vector2(-1.,-1.),Vector2(1.,-1.),Vector2(1.,1.),Vector2(-1.,1.)])
	for j in range(-1,2):
		for i in range(-1,2):
			if i==0 and j==0:continue
			var dir:Vector2=points[at+Vector2i(i,j)]-points[at]
			var h:=dir.length_squared()*.5
			var clipped:=PackedVector2Array()
			var a:=poly[-1]
			for b in poly:
				var da:=a.dot(dir)-h
				var db:=b.dot(dir)-h
				if (da<0.)!=(db<0.):clipped.append(a.lerp(b,da/(da-db)))
				if db<0.:clipped.append(b)
				a=b
			poly=clipped
	var arc:=PackedVector2Array()
	for i in poly.size():
		var p:=poly[i]
		arc.append(p.lerp(poly[i-1],.161))
		arc.append(p.lerp(poly[(i+1)%poly.size()],.161))
	return arc

func _field(columns:int,rows:int,shape:Callable,pigment:Callable,clockwise:bool)->void:
	var points:={}
	for y in range(-1,rows+1):
		for x in range(-1,columns+1):
			var zig:=.5*posmod(y,2)
			points[Vector2i(x,y)]=Vector2(x+zig+rng.randf_range(-.237,.237),y+rng.randf_range(-.178,.178))
	var g:Array=c._geo[SKIN]
	for y in rows:
		for x in columns:
			var index:=Vector2i(x,y)
			var uv:Vector2=points[index]
			var origin:Vector3=shape.call(uv)
			var paint:Color=pigment.call(origin,uv)
			if paint.a<.0004:continue
			var height:=paint.a
			paint.a=1.
			var a:Vector3=shape.call(uv+Vector2(.01,.0))-origin
			var b:Vector3=shape.call(uv+Vector2(.0,.01))-origin
			var n:=a.cross(b).normalized()
			var cell:=_cell(points,index)
			var steps:=cell.size()
			var border:=PackedVector3Array()
			if clockwise:
				cell.reverse()
				n=-n
			for v in cell:
				border.append(shape.call(uv+v*.972))
			var dye:=paint.darkened(rng.randf_range(-.029,.028))
			var first:int=g[0].size()
			c._grid(steps,3,func(u,v):
				var j:=roundi(u*steps)%steps
				var d:=roundi(3.*v)
				var rise:float=[-.47,.504,.961,1.043][d]
				var inset:float=[.0,.097,.278,1.][d]
				return border[j].lerp(origin,inset)+n*height*rise,
				"ffffff",SKIN)
			for k in range(first,g[0].size()):
				var j:=(k-first)/(steps+1)
				g[1][k]=(n*.672+g[1][k]*.328).normalized()
				g[2][k]=dye.darkened([.108,.042,-.007,-.022][j])

func face_plates(face)->void:
	# A few large frontal plates resolve into smaller scales on the temples.
	var point:=func(uv:Vector2)->Vector3:
		var a:float=(uv.x-13.)*.117
		return face._point(PI-a,(uv.y-4.53)*.038)
	var surface:=func(p:Vector3,uv:Vector2)->Color:
		var t:Color=face._coat(p)
		var avoid:=Vector2((absf(p.x)-.171)/.117,(p.y-.027)/.099).length()
		var border:=Vector2(p.x/.206,p.y/.104).length()
		var mask:=smoothstep(.86,1.19,avoid)*smoothstep(.799,1.24,border)
		mask*=smoothstep(-.142,.042,p.y)*(1.-smoothstep(.172,.216,p.y))
		mask*=1.-smoothstep(1.22,1.515,absf((uv.x-13.)*.117))
		t=t.lightened(.019*mask)
		t.a=.00246*mask
		return t
	_field(27,11,point,surface,true)

func knee(k:Vector3,s:float,w:float,tint:String)->void:
	var place:=func(uv:Vector2)->Vector3:
		var a:=s*(uv.x*.334-.399)
		var t:=uv.y*.287-.706
		var n:=Vector3(sin(a)*cos(t),sin(t),-cos(a)*cos(t))
		return k+n*Vector3(.937,1.042,1.01)*w
	var shade:=func(_p:Vector3,uv:Vector2)->Color:
		var dye:=Color(tint).lightened(.081)
		dye.a=.00458*smoothstep(-.57,1.19,uv.y)*(1.-smoothstep(5.,6.7,uv.y))
		return dye
	_field(11,7,place,shade,s>0.)

func forearm(s:float,arm:Callable,tint:String)->void:
	var place:=func(uv:Vector2)->Vector3:
		return arm.call(s*(uv.x*.376-.866),.449+uv.y*.069)
	var shade:=func(_p:Vector3,uv:Vector2)->Color:
		var dye:=Color(tint).lightened(.074)
		dye.a=.00499*smoothstep(-.48,1.83,uv.y)*(1.-smoothstep(4.7,7.11,uv.y))
		return dye
	_field(13,8,place,shade,s<0.)

const HORN:=15
const CENTER:=Vector3(0.,.194,.064)
const RADIUS:=Vector3(.422,.449,.308)

func _shell_point(q:Vector2,t:float)->Vector3:
	var u:=q.x
	var v:=q.y
	var ray:=Vector3(sin(u),sin(v)*cos(u),cos(v)*cos(u))
	return CENTER+ray*RADIUS+t*(ray/RADIUS).normalized()

func _panel(edges:PackedVector2Array,fine:bool)->void:
	var origin:=Vector2.ZERO
	for q in edges:origin+=q/edges.size()
	var detail:=5 if fine else 2
	var n:=edges.size()*detail
	var ink:Array=c._geo[HORN]
	var first:int=ink[0].size()
	var levels:=[.991,.98,.936,.893,.815,.781,.747,.663,.57,.526,.492,.364,.336,.277,.0] if fine else [.983,.869,.521,.0]
	var height:=[-.0021,.0019,.0075,.011,.013,.0114,.0137,.015,.017,.015,.0172,.0184,.0171,.0193,.021] if fine else [-.001,.009,.014,.021]
	var fan:=PackedVector2Array()
	for i in edges.size():
		var lo:=edges[i-1].lerp(edges[i],.5)
		var hi:=edges[i].lerp(edges[(i+1)%edges.size()],.5)
		for j in detail:
			var t:=float(j)/detail
			var q:=lo.lerp(edges[i],t).lerp(edges[i].lerp(hi,t),t)
			fan.append(q.lerp(lo.lerp(edges[i],2.*t) if t<.5 else edges[i].lerp(hi,2.*t-1.),.77))
	var rows:=levels.size()
	var variation:=rng.randf_range(-.069,.066)
	c._grid(n,rows-1,func(u,v):
		var j:=roundi(v*(rows-1))
		var p:=fan[roundi(u*n)%n]
		var q:=origin.lerp(p,levels[j])
		return _shell_point(q,height[j]),"c46234",HORN)
	for j in rows:
		var r:float=levels[j]
		var bands:=smoothstep(.034,.108,r-.73)-smoothstep(.093,.126,r-.73)
		var tone:=Color("d98040").lerp(Color("b35b30"),r*.766)
		tone=tone.lerp(Color("713720"),smoothstep(.924,1.,r)).lerp(Color("ebb766"),bands*.74)
		var rings:float=1. if fine and j in [5,9,12] else .0
		for i in n+1:
			var mark:=.983*sin(5.*TAU*i/n+.86*r)+.401*cos(13.*TAU*i/n)
			ink[2][first+j*(n+1)+i]=tone.darkened(variation+.091*rings+mark*.026)

func shell()->void:
	var fine:bool=c._hero and not Engine.get_main_loop().get_meta("webgpu",false)
	c._ball(CENTER,RADIUS,"8b4025",HORN)
	var tier:=.553
	for row in range(-2,3):
		var y:=row*tier
		_panel(PackedVector2Array([
			Vector2(-.209,y-tier*.5),Vector2(.209,y-tier*.5),Vector2(.403,y),
			Vector2(.209,y+tier*.5),Vector2(-.209,y+tier*.5),Vector2(-.403,y)]),fine)
	for side:float in [-1.,1.]:
		for row in range(-2,2):
			var y:=row*tier
			var border:=PackedVector2Array([
				Vector2(.403*side,y),Vector2(.912*side,y),Vector2(1.13*side,y+tier*.5),
				Vector2(.912*side,y+tier),Vector2(.403*side,y+tier),Vector2(.209*side,y+tier*.5)])
			if side<0.:border.reverse()
			_panel(border,fine)
		for row in range(-2,3):
			var y:=row*tier
			var border:=PackedVector2Array([
				Vector2(.912*side,y),Vector2(1.13*side,y-tier*.5),Vector2(1.46*side,y-tier*.5),
				Vector2(1.46*side,y+tier*.5),Vector2(1.13*side,y+tier*.5)])
			if side<0.:border.reverse()
			_panel(border,fine)
	var profile:=[Vector2(.853,-.082),Vector2(.943,-.061),Vector2(.985,-.027),
		Vector2(1.022,-.024),Vector2(1.038,-.007),Vector2(1.031,.022),Vector2(1.006,.028),Vector2(.973,.071)]
	var belt:Array=c._geo[HORN]
	var start:int=belt[0].size()
	var steps:=192 if fine else 48
	c._grid(steps,profile.size()-1,func(u,v):
		var a:float=u*TAU
		var q:Vector2=profile[roundi(v*(profile.size()-1))]
		var joint:float=.011*pow(absf(cos(11.*a)),12.)
		return CENTER+Vector3(RADIUS.x*cos(a)*(q.x-joint),RADIUS.y*sin(a)*(q.x-joint),q.y),
		"da8344",HORN)
	for j in profile.size():
		for i in steps+1:
			var hue:=Color("aa5129") if j in [0,1,6,7] else Color("f4b25e")
			belt[2][start+j*(steps+1)+i]=hue.darkened(.28*pow(absf(cos(11.*TAU*i/steps)),22.))

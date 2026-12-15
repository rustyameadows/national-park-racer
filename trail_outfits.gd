extends RefCounted
## Fitted costumes, articulated arms, toes and tail motion for the traveling cast.
const Cast := preload("trail_racers.gd")
const ENAMEL:=0
const LEATHER:=1
const METAL:=2
const CLOTH:=3
const FUR:=5
const BRASS:="ecad51"
const INK:="27212b"
var c:Node3D
var id:int
var jacket:String
var fur:String
var tail:Node3D

func _init(car:Node3D,number:int)->void:
	c=car
	id=number
	jacket=c._coat
	fur=c._fur

func rod(a:Vector3,b:Vector3,r:float,col:String=BRASS,m:=METAL)->void:
	c._tube(a,b,r,col,m)

func bead(p:Vector3,r:float,col:String=BRASS,m:=METAL)->void:
	c._ball(p,Vector3.ONE*r,col,m)

func box(p:Vector3,span:Vector3,col:String,m:=ENAMEL,b:=Basis.IDENTITY,rounding:=.32)->void:
	# A hand-rounded block, with soft corners that catch the studio key light.
	var n:=12 if c._distant else 20
	c._grid(n,n/2,func(u,v):
		var arc:float=(v-.5)*(PI-.0002)
		var a:float=TAU*u
		var x:=sin(a)
		var z:=cos(a)
		var r:=pow(cos(arc),rounding)
		var local:=Vector3(r*signf(x)*pow(absf(x),rounding),signf(arc)*pow(absf(sin(arc)),rounding),r*signf(z)*pow(absf(z),rounding))
		return p+b*(span*local),col,m)

# Driver-local coordinates measured from the seat pan.
# Radii are fitted to the individual seats. Deep chests on the bear, bison
# and goat roll out over the lap. A high shoulder keeps the belt visible.
const SHAPE:=[
	Vector3(.523,.456,.39), Vector3(.269,.297,.245), Vector3(.574,.49,.419),
	Vector3(.341,.355,.268), Vector3(.364,.38,.311), Vector3(.216,.334,.216),
	Vector3(.274,.341,.258), Vector3(.304,.349,.256), Vector3(.302,.369,.251),
	Vector3(.537,.475,.395), Vector3(.352,.384,.296), Vector3(.264,.289,.267)]
const RIG:=[.348,.181,.381,.282,.264,.153,.183,.241,.231,.374,.235,.181]
const RISE:=[.305,.248,.293,.296,.273,.247,.234,.286,.259,.293,.262,.213]
const ARMS:=[.161,.076,.197,.094,.108,.054,.077,.077,.106,.19,.105,.071]
const FEET:=[.131,.076,.136,.075,.075,.066,.081,.084,.128,.145,.106,.057]
const SIDES:=[-1.,1.]
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
var _drive:=0.
var _fan:Array[Node3D]=[]
var _feet:Array[Node3D]=[]
var _forearms:Array[Node3D]=[]
var _hinges:Array[Vector3]=[]
var _knuckles:Array[MeshInstance3D]=[]
var _seat_center:=Vector3.ZERO
var _r:=Vector3.ZERO

func shoulder(s:float)->Vector3:
	return Vector3(s*RIG[id],RISE[id],-.059)

func seat()->void:
	box(Vector3(0,.442,.104),Vector3(.325,.059,.31),"8b4e2b",LEATHER,Basis.IDENTITY,.42)
	if not c._distant:
		for j in range(-3,4):
			c._ball(Vector3(.079*j,.48,.113),Vector3(.049,.032,.287),"b57340",LEATHER)

func _torso_point(u:float,v:float)->Vector3:
	var x:=sin(u)*cos(v)
	var y:=sin(v)
	var z:=cos(u)*cos(v)
	var plump:=id in [Cast.MAPLE,Cast.GUS,Cast.KIP,Cast.VEGA]
	var waist:=1.-.176*y if plump else 1.-.264*y
	var p:=Vector3(x*waist,y,z*waist)
	if id in [Cast.GUS,Cast.KIP]:
		p*=1.+.033*sin(u*13.+v*3.)*sin(v*11.+sin(3.*u))+.018*cos(19.*u-9.*v)
	return _seat_center+_r*p

func _breast(p:Vector3)->String:
	var center:=(_seat_center-p)/_r
	var on_front:=center.z>.65 and absf(center.x)<.53-.22*center.y+.035*cos(p.y*81.)
	if on_front and id in [Cast.JUNE,Cast.FERN,Cast.RIFF,Cast.DASH,Cast.SCOUT,Cast.RIO]:
		return Cast.TINTS[id][4]
	if id==Cast.SCOUT and sin(32.*p.y+15.*p.z)+sin(29.*p.x-28.*p.z)>1.53:return "704028"
	return fur

# Blend the throat patch into the neck itself. Rigid cylinders read as a
# separate stick whenever a nod lifts the chin away from the chest.
func _neckline(g:Array)->void:
	var high:float=Cast.HEAD_Y[id]-.611
	var top:=Vector3(0.,high,-.094)
	var w:float=minf(.217,_r.x*.758)
	if id==Cast.SCOUT:w=.261
	if id==Cast.RIO:w=.067
	var tint:=id in [Cast.JUNE,Cast.RIO,Cast.DASH,Cast.FERN,Cast.RIFF,Cast.SCOUT]
	var chest:=Color(Cast.TINTS[id][4])
	var torso:=Color(fur)
	var start:int=g[0].size()
	var n:=24 if c._hero else 12
	var steps:=12 if c._hero else 5
	var line:=func(u:float,v:float):
		var radius:=.911+.309*cos(PI*v)+.271*smoothstep(.56,.851,v)
		if id==Cast.RIO:radius+=.91*(1.-smoothstep(.05,.439,v))
		var center:=_seat_center.lerp(top,v)+Z*.037*sin(v*PI)
		return center+Vector3(sin(u),.0,cos(u))*radius*w
	c._grid(n,steps,func(u,v):return line.call(u*TAU,v),fur,FUR)
	if not tint:return
	for j in steps+1:
		for i in n+1:
			var k:=start+j*(n+1)+i
			var f:=smoothstep(.697,.871,-cos(i*TAU/n)+.048*sin(8.*j+1.465*i))
			if id==Cast.SCOUT and sin(36.*j/steps+1.1*sin(7.*i/n))>.78:g[2][k]=torso.darkened(.215).lerp(chest,f)
			else:g[2][k]=torso.lerp(chest,f)
	if c._hero:
		var rng:=RandomNumberGenerator.new()
		rng.seed=28367+id
		for i in 741:
			var t:=rng.randf_range(.179,.809)
			var u:=rng.randf()*TAU
			var p:Vector3=line.call(u,t)
			var normal:=Vector3(sin(u),.0,cos(u))
			var hue:=torso.lerp(chest,smoothstep(.701,.841,-normal.z))
			c._artist._fiber(g,p,normal,rng.randf_range(.03,.073),.0037,-Y+Z*.184,
				hue.darkened(rng.randf_range(-.073,.075)),rng.randf_range(-1.,1.),false)
	if id==Cast.RIO:
		for j in 22:
			var u:=PI+.82*sin(j*1.9)
			var v:Vector3=line.call(u,.299+j*.021)
			c._artist.tuft(v+Z*.017,v+Vector3(v.x*.366,-.109,-.013),.019,"ffedc6" if j%3 else "ae6434")
		for s:float in SIDES:
			for i in 5:
				var v:=Vector3(s*(.061+.019*i),.404,-.067-.011*i)
				c._artist.tuft(v,v+Vector3(.031*s,-.109,-.079),.038,"a8482c" if i%2 else "eea65f")

# Tapered, bent tufts wind into little irregular corkscrews over the broad
# fleece. Their orientation and shaded roots stay fixed to each limb.
func _fleece(g:Array,root:Vector3,n:Vector3,dye:Color,drift:Vector3,seed_i:int)->void:
	var tangent:=drift.slide(n).normalized()
	if tangent.is_zero_approx():return
	var x:=tangent.cross(n)
	var width:=.0041+.0016*sin(seed_i*1.32)
	var phase:=seed_i*2.731
	var length:=.145+.041*sin(phase*.873)
	var loop:=.018+.006*cos(phase)
	var base:int=g[0].size()
	for j in 9:
		var f:=j/8.
		var a:=phase+TAU*1.321*f
		var t:=sqrt(f)
		var at:=root+n*(length*.328*t+.011*sin(a)*t)+tangent*(f*length*.80+loop*sin(a)*t)+x*loop*t*cos(a)
		var axis:=x*cos(a)+tangent*sin(a)
		var w:=(axis*.605+x*.398)*width*(1.-.857*f*f)
		var normal:=(n+.284*axis).normalized()
		var col:=dye.darkened(.175-.269*f+.047*cos(a))
		g[0].append(at-w)
		g[0].append(at+w)
		g[1].append(normal)
		g[1].append(normal)
		g[2].append(col)
		g[2].append(col)
		if j:
			var k:=base+(j-1)*2
			g[3].append_array(PackedInt32Array([k,k+2,k+1,k+1,k+2,k+3]))

func _dress_body()->void:
	var g:Array=c._geo[FUR]
	var start:int=g[2].size()
	c._grid(39 if c._hero else 18,26 if c._hero else 12,
		func(u,v):return _torso_point(u*TAU,(v-.5)*(PI-.001)),fur,FUR)
	for i in range(start,g[2].size()):
		var p:Vector3=g[0][i]
		var falloff:=.108*maxf(.0,1.-4.*p.y)
		g[2][i]=Color(_breast(p)).darkened(falloff)
	_neckline(g)
	if c._hero and id not in [Cast.MICA,Cast.PIP]:
		var heavy:=id in [Cast.KIP,Cast.GUS]
		var rng:=RandomNumberGenerator.new()
		rng.seed=7291*id+302
		for i in (3400 if heavy else 1040):
			var u:=TAU*rng.randf()
			var v:=rng.randf_range(-1.21,.944)
			var p:=_torso_point(u,v)
			var n:=((p-_seat_center)/_r).normalized()
			var length:=rng.randf_range(.07,.148) if heavy else rng.randf_range(.027,.071)
			var dye:=Color(_breast(p)).darkened(rng.randf_range(-.063,.122))
			var drift:=Vector3(.43*sin(9.*u+v),-1.,.34*cos(u*7.1+3.*v))
			c._artist._fiber(g,p,n,length,.0071 if heavy else .004,
					drift,dye,rng.randf_range(-1.4,1.4),heavy)
			if heavy and i%4==0:_fleece(g,p,n,dye,drift,i)
			if heavy and i%3==0:
				c._artist._fiber(g,p,n,length*1.55,.0026,
					drift+X*.17,dye.lightened(.084),-.75,true)

# Build a continuous belt over the shoulder. A fitted strip keeps seams at
# uniform spacing as the strap passes from the back to the breast.
func _sling_at(t:float)->Vector3:
	# Tuck both ends into the back panel, extending the strap fully around
	# the shoulder. Interpolate offsets for the denser mane on Gus and Kip.
	var a:=t*PI*.52
	var sign_x:=1. if id==Cast.MAPLE else -1.
	var lift:=.262 if id==Cast.JUNE else (.331 if id==Cast.MAPLE else .372)
	var rise:=.118 if id==Cast.JUNE else .084
	var h:=lift+rise*sin(a)
	var v:=asin(clampf((h-_seat_center.y)/_r.y,-1.,1.))
	var n:=Vector3(sin(a)*sign_x,0.,-cos(a))
	var p:=_torso_point(PI-sign_x*a,v)
	var offset:=.023
	if id in [Cast.KIP,Cast.GUS]:
		p=_seat_center+_r*n*cos(v)*(1.-.176*sin(v))
		p.y=h
		offset=.048
	if id==Cast.JUNE:
		# Follow the throat where it protrudes past the small body.
		var neck_y:=clampf((p.y-_seat_center.y)/.595,0.,1.)
		var center:=Vector3(0.,h,.013-.107*neck_y+.037*sin(PI*neck_y))
		var radius:=_r.x*.758*(.911+.309*cos(PI*neck_y))
		if (p-center).length()<radius:p=center+n*radius
		offset=.022
	return p+n*(offset-.056*smoothstep(1.78,2.46,absf(a)))

func _sling()->void:
	var w:float=.052 if id!=Cast.JUNE else .032
	var dye:String={Cast.MAPLE:"de943c",Cast.JUNE:"874928",Cast.GUS:"683419",Cast.KIP:"884528"}[id]
	var count:=42 if c._hero else 17
	var handed:=1. if id==Cast.MAPLE else -1.
	var thread:="efc380" if id==Cast.MAPLE else "c49161"
	var path:=func(t:float):return _sling_at((t-.5)*3.212)
	var normal:=func(t:float)->Vector3:
		var rad:float=(t-.5)*3.212*PI*.52
		return Vector3(handed*sin(rad),0.,-cos(rad))
	c._grid(12 if c._hero else 6,count,func(u,t):
		var p:Vector3=path.call(t)
		var n:Vector3=normal.call(t)
		var f:float=sin(TAU*u*handed)
		var h:float=cos(TAU*u)
		return p+Y*signf(f)*pow(absf(f),.37)*w+n*signf(h)*pow(absf(h),.39)*.011,
		dye,CLOTH if id==Cast.MAPLE else LEATHER)
	if not c._hero:return
	for i in count:
		var t:=float(i)/count
		var n:Vector3=normal.call(t)
		var p:Vector3=path.call(t)
		var q:Vector3=path.call(t+1./count)
		for side:float in SIDES:
			for j in 2:
				var shift:=Y*w*side*.763+n*.012
				rod(p.lerp(q,j*.5)+shift,p.lerp(q,(j+.685)*.5)+shift,.00167,thread,CLOTH)
	var mid:=.681 if id in [Cast.JUNE,Cast.MAPLE] else .726
	var center:Vector3=path.call(mid)
	var z:Vector3=normal.call(mid)
	var x:Vector3=Y.cross(z)
	for side:float in SIDES:
		var v:=center+z*.015
		rod(v+Y*w*side-x*.057,v+Y*w*side+x*.057,.009,"cca46c")
		rod(v+x*.057*side-Y*w,v+x*.057*side+Y*w,.01,"e4b46b")
	rod(center+z*.024,center+x*.064+z*.02,.006,"f4c57c")

# A life vest, a pair of pack straps and an embroidered field shirt.
func _uniform()->void:
	var life:=id==Cast.PIP
	var coat:=id==Cast.MICA
	var band: String="302725" if life else ("d74422" if not coat else "aa865b")
	var base:=Vector3(0,.29,-.01)
	if life or coat:
		var r:=_r*Vector3(1.065,.703,1.11)
		var tone:="d5532b" if life else "cdb082"
		c._ball(base,r,tone,CLOTH)
		for j in 2:
			var m:=.155+j*.236
			var w:=.896 if j==0 else .931
			c._rim(Vector3(0,m,-.015),Vector3(w*r.x,0,w*r.z),.014,"a53414" if life else "b79b77",CLOTH)
		for j in 4:
			bead(Vector3(0,.204+j*.068,-r.z-.01),.013,INK if life else BRASS)
	if coat:
		# Warm plastron below the rolled shirt hem.
		c._ball(Vector3(.0,.041,-.041),Vector3(.32,.196,.251),"be8347",LEATHER)
		for s:float in SIDES:
			var pocket:=Vector3(s*.134,.291,-.257)
			var b:=Basis(Y,-s*.396)
			box(pocket,Vector3(.074,.069,.014),"c5a97c",CLOTH,b)
			box(pocket+Y*.052-Z*.014,Vector3(.075,.02,.012),"dfc59b",CLOTH,b)
			bead(pocket+Y*.026-Z*.025,.009,BRASS)
			box(Vector3(.128*s,.448,-.233),Vector3(.108,.04,.019),"ecdbb1",CLOTH,b*Basis(Z,.248*s))
			var badge:=pocket+Y*.088-Z*.016
			c._tube(badge,badge-.017*b.z,.039,"28694d" if s<0 else "ce7430",CLOTH)
			if c._hero:
				for i in range(-1,2):
					rod(badge+b*Vector3(-.024,.013*i-.004*i*i,-.019),badge+b*Vector3(.024,.013*i-.004*i*i,-.019),.0037,"f4d594",CLOTH)
		return
	# The chest and back meet a continuous waist belt, even during a lean.
	var center:=Vector3(.0,.29,-.01) if life else _seat_center
	var rx:=.364 if life else .315
	var ry:=.225 if life else .257
	var rz:=.265 if life else .225
	var w:=.047 if life else .042
	var strap:=func(s:float,v:float)->Vector3:
		var t:=lerpf(-1.895,1.895,v)
		var x:=.172+.016*cos(2.*t)
		return center+Vector3(x*s,ry*cos(t),-rz*sin(t))
	for s:float in SIDES:
		c._grid(12 if c._hero else 7,20 if c._hero else 9,func(u,v):
			var p:Vector3=strap.call(s,v)
			var n:Vector3=(p-center)*Vector3(0.,1.,1.)
			var a:float=sin(TAU*u)
			var h:float=cos(TAU*u)
			return p+X*signf(a)*pow(absf(a),.347)*w+n.normalized()*signf(h)*pow(absf(h),.478)*.012,band,CLOTH)
		var point:Vector3=strap.call(s,.795)
		var frame:=Basis(X,.433)
		box(point,Vector3(.054,.04,.022),BRASS if not life else INK,LEATHER,frame)
		box(point-frame.z*.015,Vector3(.042,.024,.016),band,CLOTH,frame)
		if c._hero:
			for i in 21:
				var a:Vector3=strap.call(s,i/21.)
				var b:Vector3=strap.call(s,(i+.59)/21.)
				var shift:=X*w*s*.72+((a-center)*Vector3(.0,1.,1.)).normalized()*.012
				rod(a+shift,b+shift,.0018,"894635" if life else "ffac59",CLOTH)
	var waist:Vector3=strap.call(1.,1.)
	c._rim(Vector3(0.,waist.y,center.z),Vector3(rx,0.,rz*1.12),.024,band,CLOTH)

func _shell()->void:
	# Each scute has a beveled amber rim and an inset field. The contour
	# rings grow outward from the center following the shell curvature.
	var origin:=Vector3(0,.199,.115)
	var r:=Vector3(.403,.465,.266)
	c._ball(origin,r,"783d23",LEATHER)
	for j in 5:
		for k in 5:
			var a:float=-.98+.49*j
			var b:float=(k-2)*.591+.124*(j%2)
			var axes:=Basis(Y,b)*Basis(X,-a)
			var tone:String=["cc7436","bd672e","c46930"][(j+k)%3]
			var ring_count:=4 if c._hero else 1
			for level in ring_count:
				var width:=.989-.238*level
				var col:String=[tone,"db8a47","bc682d","d27835"][level]
				c._grid(12 if c._hero else 6,3 if c._hero else 2,func(u,v):
					var h:float=u*6.
					var lo:=floorf(h)
					var f:=h-lo
					var p:=Vector2.from_angle(lo*PI/3.+PI*.5)
					p=p.lerp(Vector2.from_angle((lo+1.)*PI/3.+PI*.5),f)*width*(1.-v*.994)
					var pt:Vector3=(axes*Vector3(.313*p.x,.281*p.y,1.)).normalized()
					return origin+r*pt+pt*(.005+level*.005+.019*sqrt(v)),col,LEATHER)
	c._rim(origin,Vector3(.395,0,.46),.031,"e39d58",LEATHER,Basis(X,PI*.5))

func torso()->void:
	_r=SHAPE[id]
	_seat_center=Vector3(0.,_r.y-.135,.013)
	if id==Cast.MICA:_shell()
	_dress_body()
	if id in [Cast.MAPLE,Cast.JUNE,Cast.KIP,Cast.GUS]:_sling()
	if id in [Cast.PIP,Cast.RIFF,Cast.MICA]:_uniform()
	for s:float in SIDES:_legs(s)

func _foot_x(s:float)->float:
	return (.364 if id in [Cast.MAPLE,Cast.GUS,Cast.KIP] else .27)*s

func _legs(s:float)->void:
	var w:float=FEET[id]
	var x:=_foot_x(s)
	var thigh:=Vector3(.68*x,.047,.012)
	var knee:=Vector3(x,.072,-.201)
	if id==Cast.RIO:
		# High, folded bird leg ending in a banded tarsus.
		c._ball(thigh,Vector3(.109,.097,.161),"ffedc9",FUR,Basis(X,-.163))
		c._tube(thigh,knee,.079,"ffdda9",FUR,.051)
		if c._hero:
			for j in 6:
				var p:=thigh+Vector3(s*.067,.036+.019*cos(j),j*.026-.128)
				c._artist.tuft(p,p+Vector3(.052*s,-.099,.083),.043,"f8ddab" if j%2 else "fff2d3")
		var ankle:=Vector3(.267*s,-.085,-.357)
		c._tube(knee,ankle,.033,"d8854e",LEATHER,.024)
		if c._hero:
			for k in 8:
				var a:=k/9.
				c._tube(knee.lerp(ankle,a),knee.lerp(ankle,a+.042),.035-.009*a,"ebaf79",LEATHER)
		for k:float in [-1.,0.,1.]:
			var toe:=ankle+Vector3(k*.041,-.018,-.091)
			c._tube(ankle,toe,.017,"d69957",LEATHER,.012)
			c._tube(toe,toe+Vector3(k*.017,-.012,-.022),.012,"986449",LEATHER,.002)
		return
	c._ball(thigh.lerp(knee,.57),Vector3(w*1.165,w*1.356,w*1.55),fur,FUR,Basis(X,-.198))
	c._ball(knee,Vector3(w*.937,w*1.042,w*1.01),fur,FUR)
	var foot:=Vector3(x,-.089,-.345)
	c._tube(knee,foot,w*.923,fur,FUR,w*.754)
	if id==Cast.MICA and c._hero:
		for i in 4:
			for j in 4:
				var a:=.356+i*.39
				var b:=.16+j*.34
				var d:=Vector3(s*cos(a)*sin(b),cos(b),-sin(a)*sin(b))
				c._ball(knee+d*w,Vector3(.032,.024,.033),"adb06b",LEATHER)
	if c._hero and id in [Cast.MAPLE,Cast.JUNE,Cast.SCOUT,Cast.KIP,Cast.GUS,Cast.RIFF,Cast.FERN]:
		var rng:=RandomNumberGenerator.new()
		rng.seed=345+id
		for j in 288:
			var a:=rng.randf_range(-.789,1.54)
			var b:=rng.randf_range(-1.29,1.23)
			var n:=Vector3(s*cos(a)*cos(b),sin(b),sin(a)*cos(b))
			var root:=thigh.lerp(knee,.57)+Vector3(w*1.165,w*1.356,w*1.55)*n
			c._artist._fiber(c._geo[FUR],root,n,.023+.041*rng.randf(),.004,-Y+Z*.296,Color(fur),rng.randf()-.5,false)

func _foot(s:float)->void:
	var w:float=FEET[id]
	var hoof:=id in [Cast.GUS,Cast.KIP,Cast.DASH]
	if hoof:
		for j:float in SIDES:
			var p:=Vector3(.396*j,-.027,-.116)*w
			c._ball(p,Vector3(.467,.679,.996)*w,c._glove,LEATHER,Basis(Y,-j*.115))
		return
	if id==Cast.VEGA:
		# Three dark toes curl over the front edge of the pedal. A shorter
		# hind toe braces the heel on the return stroke.
		c._ball(Vector3(0.,-.031,.0),Vector3(.055,.046,.057),fur,FUR)
		for j:float in [-1.,.0,1.]:
			var knuckle:=Vector3(j*.031,-.046,-.073+.017*absf(j))
			var tip:=knuckle+Vector3(j*.013,-.012,-.038)
			c._tube(Vector3(j*.019,-.024,.0),knuckle,.023,INK,LEATHER,.019)
			bead(knuckle,.02,"373038",LEATHER)
			c._tube(knuckle,tip,.018,"362e33",LEATHER,.013)
			c._tube(tip,tip+Vector3(.005*j,-.022,-.012),.014,"52433d",LEATHER,.002)
		c._tube(-Y*.038,Vector3(.026*s,-.068,.064),.021,INK,LEATHER,.008)
		return
	var pad:=id in [Cast.MAPLE,Cast.SCOUT,Cast.RIFF]
	var center:=Vector3(0.,.0,-.011)
	var coat:String=fur if pad else c._glove
	c._ball(center,Vector3(.876,1.036,1.065)*w,coat,FUR)
	if pad:
		var tilt:=Basis(X,.376)
		c._ball(center+tilt*Vector3(0,-.093,-.988)*w,Vector3(.454,.46,.112)*w,"704032",LEATHER,tilt)
	if c._hero:
		for j in range(-1,2):
			var offset:=Vector3(j*.422,.587,-.684)*w
			c._ball(center+offset,Vector3(.283,.354,.324)*w,coat,FUR)
			if pad:
				c._ball(center+offset-Z*.307*w,Vector3(.163,.203,.081)*w,"8c503e",LEATHER)
			if id in [Cast.MAPLE,Cast.MICA,Cast.RIFF]:
				c._tube(center+offset+Vector3(0,.205,-.19)*w,center+offset+Vector3(0,.407,-.436)*w,.011,"79604a",LEATHER,.0015)

func _sleeve(s:float,a:Vector3,b:Vector3,elbow:Vector3,w:float,upper:bool)->void:
	var hoof:=id in [Cast.GUS,Cast.KIP,Cast.DASH]
	var heavy:=id in [Cast.GUS,Cast.KIP]
	var color:=fur
	if id==Cast.PIP:color="8c4b2d"
	var skin:=LEATHER if id==Cast.MICA else FUR
	var steps:=10 if c._hero else 5
	var begin:=0. if upper else .453
	var end_u:=.523 if upper else 1.
	var g:Array=c._geo[skin]
	var first:int=g[0].size()
	var sides:=22 if c._hero else 12
	var silhouette:=func(u:float,v:float)->Vector3:
		var spine:=a.lerp(elbow,v).lerp(elbow.lerp(b,v),v)
		var axis:=(elbow-a).lerp(b-elbow,v).normalized()
		var across:=Y.cross(axis).normalized()
		var up:=axis.cross(across)
		var rad:=w*(1.018+.16*sin(v*PI)-(.55 if hoof else .375)*v*v)
		if heavy:rad*=1.+.054*cos(7.*u+3.*sin(8.*v))+.025*sin(8.*u-7.*v)
		return spine+(-across*sin(u)+up*cos(u))*rad
	c._grid(sides,steps,func(u,v):return silhouette.call(u*TAU,lerpf(begin,end_u,v)),color,skin)
	if upper:
		c._ball(a,Vector3.ONE*w,color,skin)
		var hinge:=a.lerp(elbow,.5).lerp(elbow.lerp(b,.5),.5)
		c._ball(hinge,Vector3.ONE*w*(1.046 if not hoof else 1.021),color,skin)
	if id in [Cast.FERN,Cast.RIFF,Cast.SCOUT,Cast.RIO]:
		for v in range(steps+1):
			var t:=lerpf(begin,end_u,float(v)/steps)
			var limit:=.442 if id==Cast.FERN else .68
			var weight:=smoothstep(limit-.13,limit+.192,t)
			var dye:=Color(fur).lerp(Color(c._glove),weight)
			for j in range(sides+1):
				var i:=first+v*(sides+1)+j
				g[2][i]=dye.darkened(.215 if id==Cast.SCOUT and sin(22.*t+1.2*sin(7.*j/sides))>.79 else .0)
	if upper and id==Cast.MICA:
		var turn:=a.lerp(elbow,.378).lerp(elbow.lerp(b,.378),.378)
		var end:=turn.lerp(elbow,.133)
		c._tube(a,turn,.136,jacket,CLOTH,.122)
		c._ball(a,Vector3(.136,.144,.151),jacket,CLOTH)
		c._tube(turn,end,.138,"f3dfb7",CLOTH,.129)
	if not upper and id==Cast.MICA and c._hero:
		for i in 5:
			for j in 6:
				var u:=s*(j*.46-.083)
				var v:=.492+.092*i+.033*(j%2)
				var mid:Vector3=silhouette.call(u,v)
				var n:Vector3=(mid-a.lerp(elbow,v).lerp(elbow.lerp(b,v),v)).normalized()
				var basis:=Basis(Quaternion(Y,n))
				c._ball(mid,Vector3(.026,.005,.026),"adb66f" if i%2 else "a2ae64",LEATHER,basis)
	if c._hero and id!=Cast.MICA:
		var rng:=RandomNumberGenerator.new()
		rng.seed=8297*id+(781 if s<0 else 157)
		for i in (925 if heavy else 331):
			var u:=rng.randf()*TAU
			var v:=rng.randf_range(begin,minf(end_u,.921))
			var pt:Vector3=silhouette.call(u,v)
			var spine:=a.lerp(elbow,v).lerp(elbow.lerp(b,v),v)
			var n:=(pt-spine).normalized()
			var length:=rng.randf_range(.045,.132) if heavy else rng.randf_range(.018,.046)
			var dye:=Color(color)
			if id in [Cast.FERN,Cast.RIFF,Cast.RIO]:
				dye=dye.lerp(Color(c._glove),smoothstep(.436,.765,v))
			var drift:=Vector3(.083*s,-.615,-1.)
			if heavy and i%6==0:_fleece(g,pt,n,dye,drift,i+int(13*s))
			if heavy:drift+=Vector3(.116,.49*sin(21.*v+7.*u),1.15*cos(9.*v-7.*u))
			c._artist._fiber(g,pt,n,length,.008 if heavy else .0034,drift,
				dye.darkened(rng.randf_range(-.08,.116)),rng.randf_range(-1.33,1.33),heavy)

func _wing(s:float,a:Vector3)->void:
	# Two overlapping ranks of flight feathers run from the outer elbow.
	# Curved quills, dark roots and light edges follow the raised wing.
	var dark:=id==Cast.VEGA
	var g:Array=c._geo[FUR]
	var hinge:=_hinges[-1]
	var count:=6 if c._hero else 4
	for row in (2 if c._hero else 1):
		for i in count:
			var t:=float(i)/(count-1)
			var span:=.322 if dark else .297
			var radius:float=ARMS[id]
			var h:=radius*(.841-1.44*t)
			var offset:=radius*sqrt(maxf(.0,1.-pow(h/radius,2)))
			var base:=a.lerp(hinge,.616)+Vector3(s*offset*.74,h,-.035+.024*t-.014*row)
			var tip:=base+Vector3(s*(.061+.014*row),-.052-.083*t,span+.035*t-.119*row)
			var col:String=(["312d33","242027","322c33"] if dark else ["b7502b","c05c32","9f4028"])[(i+row)%3]
			var edge:=Color("574e50" if dark else "f8be6b")
			var middle:=base.lerp(tip,.483)+X*s*(.058+.047*row)+Y*.029
			var sides:=8 if c._hero else 6
			var steps:=9 if c._hero else 5
			var start:int=g[2].size()
			c._grid(sides,steps,func(u,v):
				var p:=base.lerp(middle,v).lerp(middle.lerp(tip,v),v)
				var axis:=(middle-base).lerp(tip-middle,v).normalized()
				var across:=Y.cross(axis).normalized()
				var rise:=axis.cross(across)
				var w:=.0318*pow(maxf(.001,sin(PI*pow(v,.872))),.625)
				return p+(rise*cos(TAU*u)-across*sin(TAU*u)*.362)*w,col,FUR)
			for y in range(steps+1):
				var u:=float(y)/steps
				for x in range(sides+1):
					var mix:=pow(absf(cos(TAU*x/sides)),6.)
					var shade:=(.068-.1*u)+.095*row
					var k:=start+y*(sides+1)+x
					g[2][k]=Color(col).darkened(shade).lerp(edge,.63*mix*u+.17*u)

# Both pieces are authored in the same coordinate space. Solve the arm
# triangle in chassis space every time the wrist or shoulder moves. Only
# reach beyond full extension stretches either bone, along its local axis.
func _pin_segment(base:Vector3,tip:Vector3,p:Vector3,q:Vector3)->Transform3D:
	var ray:=tip-base
	var aim:=q-p
	var axis:=ray.normalized()
	var direction:=aim.normalized()
	var basis:=Basis(Quaternion(axis,direction))
	var extra:=direction*(aim.length()/ray.length()-1.)
	basis.x+=extra*axis.x
	basis.y+=extra*axis.y
	basis.z+=extra*axis.z
	return Transform3D(basis,p-basis*base)

func pin_arm(k:int,a:Vector3,b:Vector3,bend:=0.,open:=-1.)->void:
	var side:=1. if k else -1.
	var root:=shoulder(side)
	var tip:=Vector3(.235*side,.226,-.535)
	var hinge:=_hinges[k]
	var upper:=root.distance_to(hinge)
	var lower:=tip.distance_to(hinge)
	var orig:=(tip-root).normalized()
	var reach:=(b-a).length()
	if reach<.015:
		b=a+orig*.015
		reach=.015
	var dir:=(b-a)/reach
	var pole:=(hinge-root).slide(orig).normalized()
	pole=Quaternion(orig,dir)*pole
	pole=pole.rotated(dir,bend*side*.684)
	var limit:=upper+lower
	var dist:=clampf(reach,absf(upper-lower)+.018,limit)
	var axis:=(dist*dist+upper*upper-lower*lower)/(2.*dist)
	var arc:=sqrt(maxf(.00001,upper*upper-axis*axis))
	var joint:=a+dir*axis*reach/dist+pole*arc
	var proximal:=_pin_segment(root,hinge,a,joint)
	var distal:=_pin_segment(hinge,tip,joint,b)
	c._arms[k].transform=proximal
	_forearms[k].transform=proximal.affine_inverse()*distal
	if not _knuckles.is_empty():
		var grip:Vector3=c._tiller.transform*tip
		var release:=smoothstep(.067,.318,b.distance_to(grip)) if open<0. else clampf(open,.0,1.)
		_knuckles[k].set_blend_shape_value(0,release)

func arm(s:float)->void:
	var a:=shoulder(s)
	var b:=Vector3(.235*s,.226,-.535)
	var w:float=ARMS[id]
	var bird:=id in [Cast.VEGA,Cast.RIO]
	var hoof:=id in [Cast.GUS,Cast.KIP,Cast.DASH]
	var shell:=id==Cast.MICA
	var skin:=LEATHER if shell or hoof else FUR
	var glove:String=c._glove
	var offset:=.209 if id in [Cast.KIP,Cast.GUS,Cast.MAPLE] else .151
	var elbow:=a.lerp(b,.468)+Vector3(offset*s,-.148,.022)
	_hinges.append(a.lerp(elbow,.5).lerp(elbow.lerp(b,.5),.5))
	var lower:Node3D=c._part(c._arms[-1],"Forearm",Vector3.ZERO)
	_forearms.append(lower)
	_sleeve(s,a,b,elbow,w,false)
	_hand(s,b,w,hoof,skin,glove)
	c._commit(lower)
	if not hoof:_articulate(lower,s,b,w,skin,glove)
	c._begin()
	_sleeve(s,a,b,elbow,w,true)
	if bird:_wing(s,a)

func _hand(s:float,b:Vector3,w:float,hoof:bool,skin:int,glove:String)->void:
	# Thumb rests inside the rim. Curled digits overlap the far face and
	# the exposed hoof cleft follows the angle of the tiller.
	var size:=clampf(w*.818,.057,.099)
	if hoof:
		for side:float in SIDES:
			var p:=b+Vector3(.364*side,.0,-.12)*size
			c._ball(p,Vector3(.478,.774,1.001)*size,glove,LEATHER,Basis(Y,-side*.104))
			if c._hero:c._ball(p+Y*.017-Z*.047,Vector3(.033,.049,.054),Color(glove).lightened(.068).to_html(false),LEATHER)
		return
	c._ball(b,Vector3(1.,.937,.976)*size,glove,skin)
	if id in [Cast.MAPLE,Cast.RIFF,Cast.PIP,Cast.SCOUT,Cast.FERN] and c._hero:
		var pad:="80452e" if id in [Cast.MAPLE,Cast.RIFF,Cast.FERN] else "a96143"
		c._ball(b+Vector3(.0,-.846,-.139)*size,Vector3(.49,.132,.419)*size,pad,LEATHER)

# Alternate knuckle positions share one indexed mesh. A raised paw spreads
# the thumb and three tips, then curls back onto the rim as the grip returns.
func _fingers(s:float,b:Vector3,size:float,skin:int,glove:String,amount:float)->void:
	var bird:=id in [Cast.VEGA,Cast.RIO]
	for j in 3:
		var x:float=(j-1)*(.535+.247*amount)
		var z:=.861 if j==1 else .717
		var p:=b+Vector3(s*x,.246-amount*.107,-z-amount*(.372 if j==1 else .282))*size
		var frame:=Basis(Y,-s*(j-1)*(.194+.174*amount))*Basis(X,-.38-.948*amount)
		var digit:=Vector3(.34,.763,.337) if bird else Vector3(.377,.619,.434)
		c._ball(p,digit*size,glove,skin,frame)
		if id in [Cast.MAPLE,Cast.RIFF,Cast.MICA,Cast.SCOUT] and c._hero:
			var nail:="98705b" if id!=Cast.SCOUT else "b77b4e"
			var angle:=Basis(Y,-s*(j-1)*(.194+.174*amount))
			c._tube(p+angle*Vector3(.0,.211,-.378)*size,p+angle*Vector3(.0,.003,-.757)*size,size*.126,nail,LEATHER,.0022)
		if c._hero and id in [Cast.MAPLE,Cast.PIP,Cast.RIFF,Cast.SCOUT,Cast.FERN]:
			var pad:="864b36" if id in [Cast.MAPLE,Cast.RIFF,Cast.FERN] else "b66a54"
			c._ball(p+frame*Vector3(0.,-.48,-.129)*size,Vector3(.198,.132,.194)*size,pad,LEATHER,frame)
	var thumb:=b+Vector3(-s*(.716+.253*amount),.531-.386*amount,.155-.108*amount)*size
	c._ball(thumb,Vector3(.483,.525,.648)*size,glove,skin,Basis(Y,s*(.298+.591*amount)))

func _articulate(lower:Node3D,s:float,b:Vector3,w:float,skin:int,glove:String)->void:
	var size:=clampf(w*.818,.057,.099)
	c._begin()
	_fingers(s,b,size,skin,glove,.0)
	var held:Array=c._geo.duplicate()
	c._begin()
	_fingers(s,b,size,skin,glove,1.)
	var mesh:=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Spread")
	for i in held.size():
		var g:Array=held[i]
		if g[0].is_empty():continue
		var shape:Array=c._geo[i]
		assert(g[0].size()==shape[0].size())
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=g[0]
		arrays[Mesh.ARRAY_NORMAL]=g[1]
		arrays[Mesh.ARRAY_COLOR]=g[2]
		arrays[Mesh.ARRAY_INDEX]=g[3]
		var opened:=[]
		opened.resize(Mesh.ARRAY_MAX)
		opened[Mesh.ARRAY_VERTEX]=shape[0]
		opened[Mesh.ARRAY_NORMAL]=shape[1]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[opened])
		mesh.surface_set_material(mesh.get_surface_count()-1,c._mats[i])
	var grip:=MeshInstance3D.new()
	grip.name="Grip"
	grip.mesh=mesh
	grip.extra_cull_margin=.096
	lower.add_child(grip)
	_knuckles.append(grip)

func _path(t:float)->Vector3:
	match id:
		Cast.PIP:return Vector3(.178*t,.041+.21*t+.054*sin(t*TAU),1.142*t)
		Cast.RIFF:return Vector3(-.465*smoothstep(.0,.35,t)-.072*t,.038+.383*t+.162*sin(PI*t),t*1.09)
		Cast.FERN:return Vector3(-.391*smoothstep(.396,1.,t),.038-.173*smoothstep(.486,1.,t)+.046*sin(TAU*t),1.29*t)
		_:return Vector3(0,0,.318*t)

func _plume(t:float,u:float)->Vector3:
	var d:=(_path(t+.001)-_path(t-.001)).normalized()
	var x:=Y.cross(d).normalized()
	var y:=d.cross(x)
	var radius:=.239*pow(maxf(.0005,sin(PI*pow(t,1.528))),.634)
	if id==Cast.RIFF:radius=.113*pow(maxf(.001,sin(PI*t)),.358)
	if id==Cast.PIP:radius=.166*pow(maxf(.001,sin(PI*pow(t,.785))),.366)
	return _path(t)+(y*cos(u)*(.847 if id==Cast.PIP else 1.)-x*sin(u))*radius

func _tail_color(t:float,u:float)->String:
	if id==Cast.RIFF and floori(t*9.+.084*sin(3.*u))%2:return "35292a"
	if id==Cast.FERN and t>.677+.034*sin(3.*u)+.019*cos(7.*u):return "fff3d9"
	return fur

func _quill(index:int)->void:
	var plume:Node3D=c._part(tail,"Vane",Vector3.ZERO)
	_fan.append(plume)
	c._begin()
	var sign_y:float=signf(index)
	var k:=absf(index)
	var length:=1.403-.115*k
	var height:=.633-.079*k
	var col:String=["cb602a","ecc186","dd8535","ad471b"][int(k)]
	var curve:=func(t:float)->Vector3:
		return Vector3(index*(.156*t+.036*sin(t*PI)),height*t-.115*sin(t*PI)+.044*sign_y*t,length*t)
	var axes:=Basis(Z,index*.286)
	var start:int=c._geo[FUR][0].size()
	var steps:=27 if c._hero else 10
	var sides:=10 if c._hero else 7
	c._grid(sides,steps,func(u,t):
		var p:Vector3=curve.call(t)
		var veins:float=1.-.154*pow(absf(cos(32.*t+2.6*index)),16.)
		var radius:float=.092*pow(maxf(.001,sin(PI*pow(t,1.283))),.603)*veins
		return p+axes*Vector3(-sin(u*TAU)*radius,.261*cos(u*TAU)*radius,.0),col,FUR)
	var cols:PackedColorArray=c._geo[FUR][2]
	for i in range(steps+1):
		var t:=float(i)/steps
		var tone:=Color(col)
		if t>.741:tone=Color("fff0c7")
		elif t>.68:tone=tone.darkened(.313)
		for j in range(sides+1):cols[start+i*(sides+1)+j]=tone
	c._geo[FUR][2]=cols
	if c._hero:
		for i in 8:
			rod(curve.call(i/8.)+Y*.022,curve.call((i+1.)/8.)+Y*.022,.0045,"f1c780",CLOTH)
	c._commit(plume)

func build_tail()->void:
	if id!=Cast.RIO:
		for s:float in SIDES:
			var x:=_foot_x(s)
			var level:float=-.085 if id in [Cast.RIFF,Cast.VEGA,Cast.PIP] else -.069
			var foot:Node3D=c._part(c._driver,"Heel",Vector3(x,level,-.344))
			_feet.append(foot)
			c._begin()
			_foot(s)
			c._commit(foot)
	if id not in [Cast.PIP,Cast.RIFF,Cast.FERN,Cast.SCOUT,Cast.RIO]:return
	tail=c._part(c._driver,"Tail",Vector3(0,.168,.22))
	c._begin()
	c._tube(Vector3(0,0,-.12),Vector3(0,0,.047),.087,fur,FUR,.059)
	if id==Cast.RIO:
		tail.position.y=.24
		c._commit(tail)
		for index in range(-3,4):_quill(index)
		return
	if id==Cast.SCOUT:
		c._tube(Vector3.ZERO,Vector3(0,0,.196),.057,fur,FUR,.079)
		bead(Vector3(0,0,.226),.097,fur,FUR)
		bead(Vector3(0,.033,.273),.058,"593121",FUR)
		if c._hero:
			for j in 224:
				var v:=sin(j*71.731)
				var n:=Vector3(sin(j)*cos(v),sin(v),cos(j)*cos(v))
				c._artist._fiber(c._geo[FUR],Z*.226+n*.092,n,.045,.003,Z-Y,Color(fur),v,false)
	else:
		var g:Array=c._geo[FUR]
		var steps:=42 if c._hero else 18
		var sides:=23 if c._hero else 11
		var start:int=g[2].size()
		c._grid(sides,steps,func(u,t):return _plume(t,u*TAU),fur,FUR)
		for i in range(steps+1):
			for j in range(sides+1):
				g[2][start+i*(sides+1)+j]=Color(_tail_color(float(i)/steps,float(j)/sides*TAU))
		if c._hero:
			var rng:=RandomNumberGenerator.new()
			rng.seed=3715+id
			for i in (2650 if id==Cast.FERN else 1346):
				var u:=rng.randf()*TAU
				var t:=rng.randf_range(.075,.997)
				var p:=_plume(t,u)
				var n:=(p-_path(t)).normalized()
				var axis:=(_path(t+.005)-_path(t-.005)).normalized()
				var dye:=Color(_tail_color(t,u)).darkened(rng.randf_range(-.06,.093))
				var length:=rng.randf_range(.061,.129) if id==Cast.FERN else rng.randf_range(.028,.072)
				c._artist._fiber(g,p,n,length,.0045,axis-Y*.17,dye,rng.randf_range(-1.,1.),false)
	c._commit(tail)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	_drive=t
	if tail:
		var wag:=sin(t*(5.2 if id==Cast.PIP else 3.52)+id*2.)
		tail.rotation.x=-.051+.021*pace-.033*load-.12*air+.031*wag
		tail.rotation.y=.087*wag-.11*steer+.063*hit
		tail.rotation.z=-.04*pace+.078*brake+.031*wag
		for i in _fan.size():
			var k:=float(i-3)
			_fan[i].rotation=Vector3(.042*pace*sin(t*12.7+k*.918),k*.0096*air,.021*k*steer)
	for i in _feet.size():
		_feet[i].rotation=Vector3(.094*brake-.055*pace+.108*air,0.,.027*steer)

# Secondary motion stays additive to road inertia. The short bobtail
# needs more angular travel than Fern's brush for a readable reaction.
func emote(energy:float,fan:float,tuck:float)->void:
	var beat:=sin(_drive*14.+id)
	if tail:
		var amp:=1.9 if id==Cast.SCOUT else .61
		tail.rotation.x+=amp*(.147*tuck-.184*energy+.051*beat*energy)
		tail.rotation.y+=amp*(.236*fan+.105*beat*energy)
		tail.rotation.z+=amp*.124*fan
		for i in _fan.size():
			var k:=float(i-3)
			_fan[i].rotation.y+=k*(.046*energy+.027*fan)
			_fan[i].rotation.x-=energy*.092*cos(_drive*17.+k*.89)
			_fan[i].rotation.z+=k*.078*energy
	for i in _feet.size():
		var foot:=_feet[i]
		var side:=1. if i else -1.
		foot.rotation.x+=energy*(.248+.145*side*beat)-.136*tuck
		foot.rotation.y-=side*.126*energy
		foot.rotation.z+=.105*fan
	if id==Cast.VEGA:
		for m in c._ribbons:
			m.set_shader_parameter("scarf_rise",.17*energy+.125*fan)

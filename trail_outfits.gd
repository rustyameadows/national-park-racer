extends RefCounted
## The seat and cargo move with the chassis. Sleeves stretch between the
## steering rim and each character’s shoulders, with independent trailing tails.
const Cast := preload("trail_racers.gd")
const ENAMEL:=0
const LEATHER:=1
const METAL:=2
const CLOTH:=3
const FUR:=5
const GLASS:=6
const BRASS:="ecad51"
const SILVER:="d4e3de"
const OAK:="9f562f"
const BELT:="66321f"
const IVORY:="fff0c7"
const INK:="27212b"
const TRIMS:=["ffc257","fff0ce","faebbb","ecb66d","c5e3fb","142a45","f8d7aa","d39b4f","f7df9d","f0e9d0","dfc9af","e8521c"]
var c:Node3D
var id:int
var body:String
var trim:String
var jacket:String
var fur:String
var tail:Node3D

func _init(car:Node3D,number:int)->void:
	c=car
	id=number
	body=c._red
	trim=TRIMS[id]
	jacket=c._coat
	fur=c._fur

func rod(a:Vector3,b:Vector3,r:float,col:String=BRASS,m:=METAL)->void:
	c._tube(a,b,r,col,m)

func bead(p:Vector3,r:float,col:String=BRASS,m:=METAL)->void:
	c._ball(p,Vector3.ONE*r,col,m)

func ring(p:Vector3,r:float,w:float,col:String,m:=METAL,b:=Basis.IDENTITY)->void:
	c._rim(p,Vector3(r,0.,r),w,col,m,b)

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
const SHAPE:=[
	Vector3(.403,.425,.325), Vector3(.251,.301,.219), Vector3(.473,.449,.349),
	Vector3(.308,.348,.247), Vector3(.312,.339,.243), Vector3(.222,.334,.213),
	Vector3(.256,.339,.223), Vector3(.278,.326,.224), Vector3(.293,.354,.235),
	Vector3(.455,.461,.332), Vector3(.263,.323,.204), Vector3(.237,.274,.221)]
const RIG:=[.294,.201,.32,.239,.216,.161,.187,.206,.252,.343,.195,.188]
const ARMS:=[.137,.077,.166,.092,.089,.065,.081,.079,.095,.157,.086,.058]
const FEET:=[.117,.081,.127,.071,.069,.063,.081,.083,.105,.115,.08,.052]
const SIDES:=[-1.,1.]
func shoulder(s:float)->Vector3:
	var x:float=RIG[id]
	return Vector3(s*x,.255 if id!=Cast.RIO else .203,-.051)

func seat()->void:
	box(Vector3(0,.442,.104),Vector3(.325,.059,.31),"8b4e2b",LEATHER,Basis.IDENTITY,.42)
	if not c._distant:
		for j in range(-3,4):
			c._ball(Vector3(.079*j,.48,.113),Vector3(.049,.032,.287),"b57340",LEATHER)

func _strap_line(a:Vector3,b:Vector3,w:float,color:String,surface:int=LEATHER)->void:
	var ray:=b-a
	var e:=Basis(Quaternion(Vector3.UP,ray.normalized()))
	box((a+b)*.5,Vector3(w,ray.length()*.52,.011),color,surface,e)
	if c._hero:
		for side:float in SIDES:
			var x:=e*Vector3(w*.76*side,0.,-.013)
			for i in 8:
				rod(x+a.lerp(b,i/8.),x+a.lerp(b,(i+.55)/8.),.0016,"eacf91",CLOTH)

func _shell()->void:
	# Tortoise carapace and individually raised scutes over the low seat.
	var origin:=Vector3(0,.199,.124)
	var r:=Vector3(.356,.437,.237)
	c._ball(origin,r,"753b22",LEATHER)
	for j in 6:
		for k in 5:
			var a:float=-.99+.391*j
			var b:float=(k-2)*.66-.14
			var basis:=Basis(Vector3.RIGHT,-a)*Basis(Vector3.UP,b)
			var p:=origin+r*basis.z
			var gold:String=["d78139","b85e2d","cf6b32"][(j+k)%3]
			c._ball(p,Vector3(.116,.109,.041),gold,LEATHER,basis)
			if c._hero:c._ball(p+basis.z*.022,Vector3(.086,.078,.024),"de9044",LEATHER,basis)
	c._rim(origin,Vector3(.36,0,.448),.025,"e4ac5c",LEATHER,Basis(Vector3.RIGHT,PI*.5))

func torso()->void:
	var r:Vector3=SHAPE[id]*Vector3(1.055,1.,1.074)
	var center:=Vector3(0,r.y-.111,.004)
	var chest:String=Cast.TINTS[id][4]
	if id==Cast.MICA:_shell()
	# Narrow line from breast to skull, visible between head turns.
	var high:float=Cast.HEAD_Y[id]-.61
	var neck:float=minf(.213,r.x*.77)
	if id==Cast.RIO:neck=.073
	c._tube(center,Vector3(0.,high,-.094),neck*1.13,fur,FUR,neck*.89)
	c._ball(center,r,fur,FUR)
	c._ball(Vector3(.0,-.035,.027),r*Vector3(.88,.0,.93)+Vector3.UP*.139,fur,FUR)
	if id in [Cast.JUNE,Cast.PIP,Cast.DASH,Cast.FERN,Cast.RIFF,Cast.KIP,Cast.SCOUT,Cast.RIO]:
		c._ball(center+Vector3(0,.046,-r.z*.626),Vector3(r.x*.694,r.y*.781,r.z*.445),chest,FUR)
	if id==Cast.RIO:
		c._tube(center+Vector3(0,.073,-.1),Vector3(0,high,-.137),.068,chest,FUR,.044)
		for j in 5:
			c._artist.tuft(Vector3(-.05+j*.025,.55,-.128),Vector3(-.09+j*.044,.374,-.177),.03,"fff0c2")
	if id in [Cast.MAPLE,Cast.GUS,Cast.JUNE,Cast.KIP]:
		var dye: String=["d79239","94462b","713920","875135"][ [Cast.MAPLE,Cast.JUNE,Cast.GUS,Cast.KIP].find(id)]
		var last:=Vector3.ZERO
		for i in 9:
			var a:=float(i)/8.-.5
			var v:=Vector3(a*r.x*1.59,r.y*.88*a,0)
			v.z=-r.z*sqrt(maxf(.03,1.-pow(v.x/r.x,2)-pow(v.y/r.y,2)))-(.027 if id!=Cast.JUNE else .043)
			if i>0:_strap_line(last,center+v,.044 if id!=Cast.JUNE else .031,dye)
			last=center+v
		var buckle:=center+Vector3(.051,.024,-r.z-.042)
		box(buckle,Vector3(.056,.044,.012),BRASS,METAL,Basis(Vector3.BACK,.55))
		box(buckle-Vector3.BACK*.011,Vector3(.043,.031,.006),dye,LEATHER,Basis(Vector3.BACK,.55))
	if id in [Cast.PIP,Cast.RIFF,Cast.MICA]:
		var life:=id==Cast.PIP
		var cloth: String=jacket if id!=Cast.RIFF else fur
		if id!=Cast.RIFF:
			c._ball(center+Vector3(0,.002,-.008),r*Vector3(1.074,.949,1.147),cloth,CLOTH)
		for s:float in SIDES:
			var upper:=center+Vector3(.174*s,.234,-.133)
			var chest_point:=center+Vector3(.166*s,.06,-.25)
			var lower:=center+Vector3(.135*s,-.114,-.229)
			var band: String="292426" if life else ("e36027" if id==Cast.RIFF else "bfa275")
			_strap_line(upper,chest_point,.045,band,CLOTH)
			_strap_line(chest_point,lower,.044,band,CLOTH)
			box(chest_point+Vector3.UP*.037,Vector3(.048,.031,.017),BRASS if not life else INK,LEATHER)
			if id==Cast.MICA:
				bead(chest_point+Vector3(.056*s,.014,-.021),.026,"2b705b" if s>0 else "df7d2d",ENAMEL)
				box(center+Vector3(.127*s,-.046,-.248),Vector3(.072,.039,.014),"c7ab83",CLOTH)
		for j in 3:
			bead(center+Vector3(0,(j-1)*.074,-.282),.014,BRASS if not life else INK)
	if id in [Cast.MAPLE,Cast.GUS,Cast.KIP,Cast.RIFF,Cast.FERN,Cast.PIP,Cast.SCOUT,Cast.JUNE,Cast.VEGA]:
		_pile(0,1350 if id in [Cast.GUS,Cast.KIP] else 660,
			func(u:float,v:float)->Array:
				var n:=Vector3(sin(u)*cos(v),sin(v),cos(u)*cos(v))
				return [center+r*n,n],true)
	for s:float in SIDES:_legs(s)

func _legs(s:float)->void:
	var w:float=FEET[id]
	var x:=.27*s if id not in [Cast.MAPLE,Cast.GUS,Cast.KIP] else .34*s
	var thigh:=Vector3(.68*x,.047,.012)
	var knee:=Vector3(x,.042,-.214)
	var shoe:=Vector3(x,-.092,-.352)
	if id==Cast.RIO:
		c._ball(thigh,Vector3(.119,.082,.153),"fff0d2",FUR)
		c._tube(thigh,knee,.056,"ffdda9",FUR,.032)
		c._tube(knee,shoe,.031,"d38d4d",LEATHER,.023)
		for k in [-1.,0.,1.]:
			c._tube(shoe,shoe+Vector3(k*.036,-.019,-.103),.016,"ce9446",LEATHER,.008)
		return
	c._tube(thigh,knee,w*1.26,fur,FUR,w)
	c._ball(knee,Vector3(w,w,w),fur,FUR)
	c._tube(knee,shoe,w*.91,fur,FUR,w*.79)
	var foot_color:String=c._glove
	c._ball(shoe,Vector3(.89,1.07,1.2)*w,foot_color,FUR)
	if id==Cast.MAPLE:
		c._ball(shoe+Vector3(0,-.006,-.133),Vector3(.043,.047,.012),"874732",LEATHER)
		for j in 3:
			c._ball(shoe+Vector3((j-1)*.039,.066,-.11),Vector3(.019,.023,.018),"9e553a",LEATHER)

func arm(s:float)->void:
	var a:=shoulder(s)
	var b:=Vector3(.235*s,.255,-.504)
	var w:float=ARMS[id]
	var bird:=id in [Cast.VEGA,Cast.RIO]
	var hoof:=id in [Cast.GUS,Cast.KIP,Cast.DASH]
	var shell:=id==Cast.MICA
	var skin:=LEATHER if shell else FUR
	var elbow:=a.lerp(b,.49)+Vector3(.071*s,-.058,.01)
	var color:=fur
	var glove: String=c._glove
	# A continuous rounded elbow with a fatter shoulder tapering into the grip.
	var steps:=10 if c._hero else 6
	c._grid(19 if c._hero else 10,steps,func(u:float,v:float):
		var spine:=a.lerp(elbow,v).lerp(elbow.lerp(b,v),v)
		var axis:=(elbow-a).lerp(b-elbow,v).normalized()
		var across:=Vector3.UP.cross(axis).normalized()
		var up:=axis.cross(across)
		var rad:float=w*(1.+.15*sin(v*PI)-.41*v*v)
		return spine+(-across*sin(u*TAU)+up*cos(u*TAU))*rad,color,skin)
	c._ball(a,Vector3.ONE*w,color,skin)
	if bird:
		for j in 4:
			c._artist.tuft(a+Vector3(.05*s,.043-j*.027,.044),b+Vector3((.015+.018*j)*s,.021-j*.019,.032+.059*j),w*.52,fur,.61)
	if shell:
		c._tube(a,elbow,.123,jacket,CLOTH,.109)
		c._tube(elbow,elbow.lerp(b,.133),.121,"ecdcaa",CLOTH,.119)
		if c._hero:
			for i in 4:
				var mid:=elbow.lerp(b,.215+.14*i)
				for j in 3:
					var angle:=j*.57
					c._ball(mid+Vector3(s*cos(angle)*.08,.08*sin(angle),0),Vector3(.017,.023,.024),"a6ac68",LEATHER)
	if not (bird or shell or id==Cast.DASH):
		_pile(12 if s<0 else 13,720 if id in [Cast.GUS,Cast.KIP] else 350,
			func(angle:float,v:float)->Array:
				var spine:=a.lerp(elbow,v).lerp(elbow.lerp(b,v),v)
				var axis:=(elbow-a).lerp(b-elbow,v).normalized()
				var across:=Vector3.UP.cross(axis).normalized()
				var n:=across*sin(angle)+axis.cross(across)*cos(angle)
				return [spine+w*(1.+.15*sin(v*PI)-.41*v*v)*n,n],false)
	var size:=clampf(w*.81,.054,.093)
	c._ball(b,Vector3(1.,.91,.93)*size,glove,LEATHER if hoof else skin)
	var digits:=2 if hoof else 3
	for j in digits:
		var x:float=(j-(digits-1)*.5)*size*.56
		var p:=b+Vector3(s*x,.29*size,-size*.76)
		c._ball(p,Vector3(.41,.54,.44)*size,glove,LEATHER if hoof else skin)
		if id in [Cast.MAPLE,Cast.RIFF] and c._hero:
			c._tube(p+Vector3(0,.012,-.029),p+Vector3(0,-.018,-.043),.011,"9b775c",LEATHER,.003)
	if not hoof:
		c._ball(b+Vector3(-s*.66,.54,.17)*size,Vector3(.47,.54,.47)*size,glove,skin)

func _pile(seed_index:int,count:int,geometry:Callable,torso_part:bool)->void:
	if c._distant:return
	var rng:=RandomNumberGenerator.new()
	rng.seed=8297*id+479*seed_index+15
	var heavy:=id in [Cast.GUS,Cast.KIP]
	var dye:=Color(fur)
	for i in count:
		var v:=rng.randf_range(-1.2,1.) if torso_part else rng.randf_range(.02,.86)
		var root:Array=geometry.call(rng.randf()*TAU,v)
		var length:=rng.randf_range(.061,.132) if heavy else rng.randf_range(.021,.058)
		c._artist._fiber(c._geo[FUR],root[0],root[1],length,.008 if heavy else .004,
			Vector3(.0,-1.,.38),dye.darkened(rng.randf_range(-.055,.075)),rng.randf_range(-1.,1.),heavy)

func _path(t:float)->Vector3:
	match id:
		Cast.PIP:return Vector3(.213*t,.064+.192*t+.062*sin(t*TAU),1.041*t)
		Cast.RIFF:return Vector3(-.465*smoothstep(.0,.35,t)-.072*t,.038+.383*t+.162*sin(PI*t),t*1.09)
		Cast.FERN:return Vector3(.066*t+.24*t*t,.063+.099*t+.06*sin(1.53*PI*t),1.242*t)
		_:return Vector3(0,0,.318*t)

func build_tail()->void:
	if id not in [Cast.PIP,Cast.RIFF,Cast.FERN,Cast.SCOUT,Cast.RIO]:return
	tail=c._part(c._driver,"Tail",Vector3(0,.168,.22))
	c._begin()
	c._tube(Vector3(0,0,-.12),Vector3(0,0,.047),.087,fur,FUR,.059)
	if id==Cast.RIO:
		tail.position.y=.24
		for k in range(-3,4):
			var end:=Vector3(.117*k,.701-.069*abs(k),1.405-.083*abs(k))
			var col: String=["cf6b28","fbcd87","eaa143","b95624"][abs(k)]
			c._artist.tuft(Vector3.ZERO,end,.068,col,.39)
			c._artist.tuft(end*.824,end*1.04,.054,"ffe2ad",.34)
			if c._hero:rod(Vector3.ZERO,end*.94,.005,"dfac61",CLOTH)
	elif id==Cast.SCOUT:
		c._tube(Vector3.ZERO,Vector3(0,0,.193),.057,fur,FUR,.079)
		bead(Vector3(0,0,.224),.091,fur,FUR)
		bead(Vector3(0,.027,.27),.053,INK,FUR)
	else:
		var count:=9 if id==Cast.RIFF else 5
		for j in count:
			var col:=fur
			if id==Cast.RIFF and j%2:col=INK
			if id==Cast.FERN and j>=count-2:col=IVORY
			c._grid(12 if c._distant else 21,5,func(u:float,v:float):
				var t:float=(v+j)/count
				var d:=(_path(t+.001)-_path(t-.001)).normalized()
				var x:=Vector3.UP.cross(d).normalized()
				var y:=d.cross(x)
				var radius:=.189*pow(maxf(.001,sin(PI*pow(t,1.49))),.622)
				if id==Cast.RIFF:radius=.106*pow(maxf(.001,sin(PI*t)),.387)
				if id==Cast.PIP:radius=.149*pow(1.-t*.986,.628)
				return _path(t)+(y*cos(u*TAU)*(.72 if id==Cast.PIP else 1.)-x*sin(u*TAU))*radius,col,FUR)
	c._commit(tail)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	if tail:
		var wag:=sin(t*(5.2 if id==Cast.PIP else 3.52)+id*2.)
		tail.rotation.x=-.051+.021*pace-.033*load-.12*air+.031*wag
		tail.rotation.y=.087*wag-.11*steer+.063*hit
		tail.rotation.z=-.04*pace+.078*brake+.031*wag

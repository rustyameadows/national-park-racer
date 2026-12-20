extends RefCounted
## Local-space clearance for the steering rim and hand poses. The face is
## asymmetric. A round skull, broad cheeks and a snout turn together as a
## racer looks back. Evaluate in head space so neither a turn nor an emote
## can leave the gripping paw trapped in a cheek.
const Cast=preload("trail_racers.gd")
var size:Vector3
var nose:Vector3
var offset:Vector3
var palm:float
var scale:float
var chin:=Vector3.ZERO
var jaw:=Vector3.ZERO
var curve:=false

func _init(id:int,hand:float)->void:
	scale=Cast.HEAD_SCALE[id]
	palm=hand
	size=Cast.SKULL[id]
	if id in [Cast.MAPLE,Cast.JUNE,Cast.PIP,Cast.MICA]:size.x*=1.071
	elif id in [Cast.RIFF,Cast.SCOUT,Cast.FERN]:size.x*=1.216
	elif id in [Cast.KIP,Cast.GUS]:size+=Vector3(.023,.006,.023)
	if id==Cast.MAPLE:
		chin=Vector3(0.,-.226,-.284)
		jaw=Vector3(.241,.144,.188)
	elif id==Cast.PIP:
		chin=Vector3(0.,-.194,-.267)
		jaw=Vector3(.172,.119,.152)
	var face:Vector4=Cast.SNOUT[id]
	curve=face.x>0.
	if curve:
		offset=Vector3(.0,face.w,-size.z+.106)
		nose=Vector3(face.x*1.02,face.y*.931,.106+face.z)

func _exit(p:Vector3,direction:Vector3,axes:Vector3)->float:
	var a:=p/axes
	var c:=a.length_squared()-1.
	if c>=.0:return .0
	var b:=direction/axes
	var u:=a.dot(b)
	var v:=b.length_squared()
	return (sqrt(u*u-c*v)-u)/v

func _room(p:Vector3,step:Vector3,gap:float)->float:
	if p.y< -gap-size.y-.04:return .0
	var pad:=Vector3.ONE*gap
	var move:=_exit(p,step,size+pad)
	if curve and p.z<offset.z+nose.z+gap:
		move=maxf(move,_exit(p-offset,step,nose+pad))
	if jaw.y>0.:move=maxf(move,_exit(p-chin,step,jaw+pad))
	return move

func tuck(face:Transform3D,hub:Transform3D,tip:Vector3,rim:float)->Vector3:
	# Let the neck recoil away from the occupied wheel on a deep hunch.
	# Both wrists stay pinned to the rim. The seat stays on the chassis.
	var inv:=face.affine_inverse()
	var down:=Vector3(.0,-.822,-.569)
	var step:=inv.basis*down
	var limit:=.0
	for s:float in [-1.,1.]:
		var p:=inv*(hub*(tip+Vector3.RIGHT*rim*s))
		limit=maxf(limit,_room(p,step,(palm*1.54+.012)/scale))
	return -down*limit

func arc(face:Transform3D,grip:Vector3,side:float,spread:float,weight:float)->Vector3:
	var inv:=face.affine_inverse()
	var out:=(grip-face.origin+Vector3.RIGHT*side*.171).normalized()
	var turn:=inv.basis*out
	var radius:=(palm*(1.55+.54*spread)+.019)/scale
	var amt:=_room(inv*grip,turn,radius)
	return grip+out*amt*smoothstep(.0,.167,weight)

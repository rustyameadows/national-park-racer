extends RefCounted
## Joint space at the steering rim. Local X runs along the radius, T up
## the rim and N towards the driver's shoulder. Each phalanx stays on
## its own side of the tube when the wheel turns. The same vertices spread
## into an open hand for a wave, a recoil or an item throw.
const X:=Vector3.RIGHT
const N:=Vector3(0.,.5553,.8317)
const T:=Vector3(0.,.8317,-.5553)
const LEATHER:=1
const KERATIN:=15
const SKIN:=16
const FUR:=5
const MAPLE:=0
const GUS:=2
const PIP:=3
const VEGA:=4
const DASH:=5
const FERN:=6
const RIFF:=7
const MICA:=8
const KIP:=9
const SCOUT:=10
const RIO:=11
var c
var id:int
var s:float
var size:float
var glove:String
var surface:int
var hero:bool
var release:float

func _init(kart:Node3D,side:float,arm:float)->void:
	c=kart
	id=c._rival
	s=side
	size=clampf(arm*.841,.062,.109)
	glove=c._glove
	if id==MICA:glove="a0a45f"
	surface=SKIN if id==MICA else FUR
	hero=c._hero and not Engine.get_main_loop().get_meta("webgpu",false)

func _point(radial:float,up:float,axial:float)->Vector3:
	return size*(X*s*radial+T*up+N*axial)

func _soft(p:Vector3,r:Vector3,hue:String,finish:int,angle:=.0)->void:
	var frame:=Basis(X,T,N)*Basis(Vector3.UP,s*angle)
	c._ball(p,r*size,hue,finish,frame)

func _bend(a:Vector3,b:Vector3,d:Vector3,e:Vector3,r:float,end:float,hue:String,finish:int)->void:
	var steps:=16 if hero else 6
	var around:=12 if hero else 6
	var path:=PackedVector3Array()
	var frame:Array[Basis]=[]
	var widths:=PackedFloat32Array()
	var ink:Array=c._geo[finish]
	var first:int=ink[0].size()
	for i in steps+1:
		var t:=float(i)/steps
		var p:=a.bezier_interpolate(b,d,e,t)
		var tangent:=a.bezier_derivative(b,d,e,t).normalized()
		var x:Vector3=frame[-1].x.slide(tangent).normalized() if i else T.slide(tangent).normalized()
		if x.is_zero_approx():x=X.slide(tangent).normalized()
		frame.append(Basis(x,tangent,x.cross(tangent)))
		path.append(p)
		var radius:=lerpf(r,end,pow(t,.926))
		var joint:=1.-.059*exp(-pow(16.*(t-.527),2.))+.082*exp(-pow(12.*(t-.389),2.))
		widths.append(radius*joint*sqrt(maxf(.0,1.-pow(t,9.)))*size)
	c._grid(around,steps,func(u,v):
		var j:=roundi(v*steps)
		var h:=widths[j]
		return path[j]+frame[j]*Vector3(sin(u*TAU)*h,.0,cos(u*TAU)*h*.91),
		hue,finish)
	for k in range(first,ink[0].size()):
		var f:float=(k-first)/(around+1)/float(steps)
		var tone:=.118-.157*f+.061*exp(-pow(21.*(f-.527),2.))
		ink[2][k]=Color(hue).darkened(tone)

func _digit(j:int,bird:bool)->void:
	var length:=1. if j==0 else .837
	var width:float=.236 if bird else .281 if id not in [MICA,RIFF] else .245
	var yy:float=j*(.499 if bird else .534)
	var span:=.025/size+width*.89
	var a:=_point(.432,yy*.837,.667)
	var b:=_point(span*1.66,yy,.341)
	var d:=_point(span*1.21,yy,-span*1.87)
	var e:=_point(-.337*length,yy,-span*.866)
	var curl:=_point(-.152,.0,.076)
	# Extend the index feathers into a fan. The wrist remains at the end
	# of the forearm in both targets.
	b=b.lerp(_point(.353,yy*.954,.068),release)
	d=d.lerp(_point(-.09,yy*1.32,-.974),release)
	e=e.lerp(_point(-.249,yy*1.51,-1.864*length),release)
	var color:=glove
	if bird:color="32282a" if id==VEGA else "d88d4f"
	var finish:=SKIN if bird else surface
	_bend(a,b,d,e,width*1.12,width*.842,color,finish)
	if not hero:return
	var tip:=a.bezier_interpolate(b,d,e,.846)
	var axis:=a.bezier_derivative(b,d,e,.824).normalized()
	if id in [MAPLE,RIFF,MICA,SCOUT,VEGA,RIO]:
		var nail:="886047" if id in [MAPLE,RIFF,SCOUT] else "815737" if id==MICA else "624637"
		var root:=tip-N*(size*.194)
		var point:=e+axis*size*.097+curl.lerp(_point(-.082,.0,-.061),release)
		_bend(root,root+axis*size*.18,point-N*size*.098,point,.093,.018,nail,KERATIN)
	if id in [MAPLE,PIP,RIFF,SCOUT,FERN]:
		var pad:="724534" if id in [MAPLE,RIFF,FERN] else "ad6e51"
		_soft(tip+N*(size*.127),Vector3(.188,.137,.148),pad,LEATHER)
	if id==MICA or bird:
		for k in 3:
			var u:=.298+.134*k
			var top:=a.bezier_interpolate(b,d,e,u)
			var n:=a.bezier_derivative(b,d,e,u).normalized().cross(T)*s
			_soft(top+n*size*.21,Vector3(.111,.172,.091),"b4b56d" if id==MICA else color,SKIN)

func _hoof()->void:
	# The cleft tracks the rim. A burnished lip runs around the forward
	# half of each toe and the little dewclaws catch light at the wrist.
	_soft(_point(.127,.0,.734),Vector3(.629,.792,.653),glove,LEATHER)
	for toe:float in [-1.,1.]:
		var at:=_point(.011,toe*(.337+.13*release),-.11)
		var frame:=Basis(X,T,N)*Basis(X,.141*toe+.101*release*toe)*Basis(Vector3.UP,s*.137)
		var g:Array=c._geo[KERATIN]
		var start:int=g[0].size()
		var rows:=14 if hero else 7
		var n:=22 if hero else 10
		c._grid(n,rows,func(u,v):
			var a:float=u*TAU
			var radius:=pow(maxf(.0,sin(v*PI)),.498)
			var ring:float=radius*(1.+.039*exp(-pow((v-.176)*25.,2.)))
			var tip:float=sin(a)*.677*ring*(1.+.284*v)
			var y:float=cos(a)*.363*ring
			return at+frame*(Vector3(tip+s*.261*v,y,(v-.468)*1.768)*size),glove,KERATIN)
		for i in range(start,g[0].size()):
			var f:float=(i-start)/(n+1)/float(rows)
			g[2][i]=Color(glove).lightened(.116*exp(-pow((f-.197)*23.,2.))+.036*f)
		if hero:
			_soft(_point(.414,toe*.327,.938),Vector3(.207,.176,.36),glove,KERATIN,.48)

func draw(open:float)->void:
	release=open
	if id in [GUS,DASH,KIP]:
		_hoof()
		return
	var bird:=id in [VEGA,RIO]
	var palm:=_point(.071,.0,.843)
	_soft(palm,Vector3(.746,.883,.607),glove,surface)
	if id in [MAPLE,SCOUT,RIFF,FERN,PIP]:
		var pad:="794633" if id in [MAPLE,RIFF,FERN] else "b96948"
		_soft(palm-N*size*.485,Vector3(.392,.441,.166),pad,LEATHER)
	for j in range(-1,2):_digit(j,bird)
	var a:=palm+_point(-.329,-.13,.0)
	var b:=_point(-1.,-.054,.51)
	var d:=_point(-.829-.133*release,.495+.294*release,.129)
	var e:=_point(-.467-.638*release,.551+.312*release,-.218)
	_bend(a,b,d,e,.363,.246,glove,surface)

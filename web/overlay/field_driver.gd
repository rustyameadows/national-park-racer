extends RefCounted
## An optional demonstration driver. Feeds the same two axes as player input.
## Neither the ground nor the kart's transform has access to this line.
const Rover=preload("res://explore/rover.gd")
const L:=2751.671
var points:=PackedVector2Array()
var pace:PackedFloat32Array
var station:=.0
var span:=L
var spacing:=.4
var seek_again:=0
var error:=.0
var index:=0
var clock:=.0
var lap:=.0
var reverse:=0.
var stall:=0.
var turns:=0
var direction:=1
var wheel:=.0
var gas:=.0
var active:=false
const ORIGIN:=Vector2(10320.,1800.)
var lookout:=false
var open_road:=false
var giant:=false
var title:="Skull Rock Trail"
func _init(site:JavaScriptObject,entrance:=false,road:=false):
	open_road=road
	lookout=entrance
	active=true
	var input:=JavaScriptBridge.js_buffer_to_packed_byte_array(site.look if entrance else site.tour).to_float32_array()
	pace=JavaScriptBridge.js_buffer_to_packed_byte_array(site.slow if entrance else site.pace).to_float32_array()
	if entrance:span=input[input.size()-1]*pace.size()/float(pace.size()-1)
	if road:
		giant=site.stop.mode=="giant"
		title=str(site.title)
		span=site.span
	spacing=span/float(pace.size()-int(road))
	var offset:=Vector2.ZERO if road else ORIGIN
	for i in pace.size():points.append(offset+Vector2(input[i*3],input[i*3+1]))
func at(d:float)->Vector2:
	var n:=points.size()
	if open_road:
		var t:=clampf(d/spacing,.0,float(n-1))
		var k:=mini(floori(t),n-2)
		return points[k].lerp(points[k+1],t-k)
	var u:=fposmod(d,span)*n/span
	var i:=floori(u)%n
	return points[i].lerp(points[(i+1)%n],u-floorf(u))
func heading(d:float)->float:return Rover.angle(at(d+1.35)-at(d-.63))
func locate(p:Vector2,anywhere:=false)->void:
	var n:=points.size()
	var least:=INF
	var prev:=index
	var reach:=23 if active else 41
	var best:=index
	for i in range(0 if anywhere else index-reach,n if anywhere else index+reach+1):
		if open_road and (i<0 or i>=n):continue
		var ix:=posmod(i,n)
		var d:=p.distance_squared_to(points[ix])
		if d<least:
			least=d
			best=ix
	if not anywhere and not active and least>55.:
		# A long excursion is fine. Keep the nearest return point up to date.
		seek_again-=1
		if seek_again<=0:
			locate(p,true)
			seek_again=15
			return
	index=best
	error=sqrt(least)
	station=spacing*index
	if open_road:lap=station
	elif not anywhere:lap+=wrapf(float(index-prev),-n*.5,n*.5)*spacing
func reset(p:Vector2)->void:
	locate(p,true)
	lap=station if open_road else .0
	stall=0.;reverse=0.;turns=0
	wheel=.0;gas=.0
func steer(r:Rover,dt:float)->Vector2:
	clock+=dt
	var v:=absf(r.speed)
	var push:=1. if direction>0 else -1.
	var lead:=clampf(.672+v*.283,.85,3.62)
	var q:=at(station+push*lead)
	var a:=angle_difference(r.heading,Rover.angle(q-r.pos))
	var slip:=angle_difference(r.heading,Rover.angle(r.velocity)) if v>1. else .0
	var rack:=clampf((.71-.558*smoothstep(.2,11.,v))*v,.41,2.1)
	var steer_to:=(a-.196*slip)*maxf(1.18,2.06*v/lead)/rack
	var feed:=pace[index]
	for k in range(0,17,3):
		if open_road and index+direction*k>=pace.size():break
		feed=minf(feed,sqrt(sq(pace[posmod(index+direction*k,pace.size())])+2.*3.21*k*spacing))
	feed*=clampf(1.07-.726*absf(a)-.178*error,.267,1.)
	var target:=feed*clampf(1.+r.grade*.43,.81,1.28)
	wheel=clampf(steer_to,-1.,1.)
	gas=clampf(target/(11.23 if r.surface==5 else 9.4),.099,1.)
	if v>feed+1.:gas=.0
	if v<.27 and r.ground.region and r.ground.region.pendingEdge(r.pos.x,r.pos.y):
		# A pending surface is a wait. Never perform a recovery turn on it.
		stall=.0
		reverse=.0
		return Vector2(.0,gas)
	if v<.27 and clock>1. and reverse<=.0:stall+=dt
	else:stall=0.
	if stall>.48:reverse=.61;turns+=1;stall=.0
	if reverse>.0:
		reverse-=dt
		wheel=-signf(wheel)*.746
		gas=-.63
	return Vector2(wheel,gas)
static func sq(x:float)->float:return x*x
func sights(camera,driver:Rover,dt:float)->void:
	var f:=.0
	var angle:float=camera.bearing
	var lift:=.0
	var lens:=.0
	var d:=station
	if active and giant and d>span-18.:
		f=smoothstep(span-18.,span-3.,d)
		angle=Rover.angle(Vector2(-1568.,26804.5)-driver.pos)
	elif active and not open_road:
		if lookout and d<54.:
			var front:=Vector2(44.6,-11.5)+ORIGIN-driver.pos
			f=(.63+.37*smoothstep(11.,31.,d))*(1.-smoothstep(36.5,48.9,d))
			angle=Rover.angle(front)
			lift=.065+.145*smoothstep(12.,32.,d)
			lens=-5.6+24.2*smoothstep(20.,36.,d)
		elif not lookout and d>428. and d<535.:
			f=.896*smoothstep(433.,469.,d)*(1.-smoothstep(481.,518.,d))
			angle=Rover.angle(Vector2(-251.,315.)+ORIGIN-driver.pos)
			lift=.083
			lens=-4.
		elif not lookout and d>1754. and d<1877.:
			f=.85*smoothstep(1764.,1790.,d)*(1.-smoothstep(1821.,1867.,d))
			angle=Rover.angle(Vector2(-568.,331.)+ORIGIN-driver.pos)
			lift=.115
			lens=-7.
		elif not lookout and d>2660.:
			f=.69*smoothstep(2670.,2710.,d)*(1.-smoothstep(2744.,2751.,d))
			angle=Rover.angle(Vector2(44.7,-10.4)+ORIGIN-driver.pos)
			lift=.055
			lens=-6.
		f*=smoothstep(.0,.85,clock)
	camera.glance(f,angle,lift,lens,dt)

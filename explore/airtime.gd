extends RefCounted
## Explore integrates the tire plane in park metres. A ledge can recede
## underneath the kart without changing its altitude or its momentum.
const GRAVITY:=15.8
const HOP:=5.17
const BOOST_HOP:=5.83
const EXTRA_LIFT:=5.48
const FALL_LIMIT:=14.
const GRACE:=.105

var y:=.0
var floor_y:=.0
var vy:=.0
var active:=false
var rebounding:=false
var rolled_off:=false
var age:=.0
var peak:=.0
var lift:=.0
var last_push:=-10.
var last_takeoff:=-10.
var last_landing:=-10.
var last_drop:=.0
var power:=.0
var gesture:=-1.
var last_airtime:=.0
var launch_no:=0
var force:=.0
var _spring:=.0
var _slope_speed:=.0
var _last_step:=.0

func reset(h:float)->void:
	y=h
	floor_y=h
	vy=.0
	active=false
	rebounding=false
	rolled_off=false
	age=.0
	peak=h
	lift=.0
	last_push=-10.
	last_takeoff=-10.
	last_landing=-10.
	last_drop=.0
	power=.0
	gesture=-1.
	last_airtime=.0
	launch_no=0
	force=.0
	_spring=.0
	_slope_speed=.0
	_last_step=-10.

func _start(vertical:float,now:float,edge:bool,bounce:bool)->void:
	active=true
	rolled_off=edge
	rebounding=bounce
	age=.0
	peak=y
	vy=vertical
	_spring=.0
	if not bounce:
		power=.0
		gesture=-1.
		launch_no+=1
		last_takeoff=now

func can_jump(now:float)->bool:
	return now-last_push>=.5 and (not active or (rolled_off and age<=GRACE))

func salute()->bool:
	# A fresh press in the air changes only the rider. Consume it even
	# when close to a landing, so a hold can never jump on touchdown.
	if not active or rebounding or gesture>=.0:return false
	gesture=age
	return true

func jump(now:float,boost:bool,charge:=.0)->bool:
	# A little grace after rolling off a lip. Never stack impulses by
	# tapping in midair, or let a long drift hold do a second jump.
	if not can_jump(now):return false
	last_push=now
	var run_up:=clampf(_slope_speed*.62,-.58,3.35)
	var added:=clampf(charge,.0,1.)
	_start((BOOST_HOP if boost else HOP)+run_up+added*EXTRA_LIFT,now,false,false)
	power=added
	return true

func integrate(dt:float,now:float)->void:
	if not active and _spring>.0 and now-last_landing>=.058:
		# Rebound relative to the moving contact plane. A fast run into
		# a rising bank can add 7 m/s of vertical travel all by itself.
		_start(_spring+clampf(_slope_speed,-5.,8.),now,false,true)
	if not active:return
	age+=dt
	var acceleration:=GRAVITY
	if vy<.0 and not rebounding:
		# A soft descent on long drops. No thrust or glider state.
		acceleration*=1.-.28*smoothstep(.25,.92,age)
	var end_v:=maxf(-FALL_LIMIT,vy-dt*acceleration)
	y+=(vy+end_v)*.5*dt
	vy=end_v
	peak=maxf(peak,y)

# Use only the support at the new horizontal position. Impact is measured
# relative to that surface, so a sloping landing can run out smoothly.
func meet(h:float,travel:float,dt:float,now:float,stepped:bool)->void:
	var dy:=h-floor_y
	floor_y=h
	var distance_rate:=travel/dt
	var grade_speed:=clampf(dy/dt,-distance_rate,distance_rate)
	if not active:
		var release:=_slope_speed-grade_speed
		var crest:=distance_rate>2.35 and release>2.1 and (_slope_speed>1.15 or grade_speed< -2.45)
		var drop:=dy<-.148 and travel>.00001
		# Leaving the far edge of a narrow rock can follow the landing
		# within a single tick. The cooldown only filters shallow crests.
		if drop or (crest and not stepped and now-_last_step>.09 and now-last_landing>.092):
			_start(clampf(_slope_speed,-4.8,5.3),now,true,false)
			integrate(dt,now)
		else:
			if stepped:_last_step=now
			_slope_speed=lerpf(_slope_speed,.0 if stepped else grade_speed,1.-exp(-dt*24.))
			vy=_slope_speed
			y=h
			lift=.0
			return
	lift=maxf(.0,y-h)
	# The maximum spring arc on even ground is 17 cm. More daylight
	# means a second lip has fallen away underneath the rebound.
	if rebounding and lift>.24:
		rebounding=false
		rolled_off=true
		last_takeoff=now
		vy=minf(vy,3.75)
	if y>h+.00001:return
	# The falling tire plane has crossed the surface this tick.
	y=h
	lift=.0
	active=false
	rolled_off=false
	var closing:=maxf(.0,grade_speed-vy)
	if not rebounding and (age>.09 or closing>3.):
		last_drop=maxf(.0,peak-y)
		last_landing=now
		last_airtime=age
		force=clampf((closing-.78)*.098,.10,1.)
		# One bounded rebound. Store the impulse until the springs have
		# compressed. A second touchdown doesn't fire a second burst.
		if closing>7.65 and last_drop>1.56:
			_spring=clampf((closing-5.9)*.45,1.14,2.32)
	rebounding=false
	_slope_speed=clampf(grade_speed,-5.,4.)
	vy=_slope_speed
	_last_step=now

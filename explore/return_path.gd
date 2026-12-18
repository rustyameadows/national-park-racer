extends RefCounted
## Short, local history of places where all four tires could be parked.
## No route projection, journal changes or connection to map bookmarks.
const Ground=preload("ground.gd")
const LIMIT:=14
var points:Array[Vector3]=[]
var origin:=Vector3.ZERO
var serial:=0
var reason:=""
var waiting:=.0
var _delay:=.0
var last_return:=-10.
var _sample:=.0
var _since:=.0
var _anchor:=Vector2.INF

func reset(p:Vector2,heading:float)->void:
	origin=Vector3(p.x,p.y,heading)
	points.clear()
	points.append(origin)
	reason=""
	waiting=.0
	last_return=-10.
	_sample=.0
	_since=.0
	_anchor=Vector2.INF

func watch(g:Ground,p:Vector2,heading:float,now:float,dt:float,grounded:bool,pressed:bool,blocked:bool)->void:
	if waiting>.0:return
	# Under continuous power, watch net progress. A driver can still back
	# out, turn out, or simply park beside a tree for as long as desired.
	if not pressed or not grounded or not blocked or _anchor.distance_squared_to(p)>.42*.42:
		_anchor=p
		_since=.0
	else:
		_since+=dt
		if _since>=2.15:request("Wedged",.12)
	if now<_sample or not grounded or blocked:return
	_sample=now+.142
	if g.gap(p)<2.6 or not g.safe(p,.69) or g.support(p)<.87:return
	if not g.field.shoreline.is_empty() and g.field.water_level(p)>.21:return
	var recent:=points.back() as Vector3
	if p.distance_squared_to(Vector2(recent.x,recent.y))<1.5*1.5:return
	points.append(Vector3(p.x,p.y,heading))
	if points.size()>LIMIT:points.pop_front()

func request(why:String,delay:float)->void:
	if waiting>.0:return
	reason=why
	waiting=delay
	_delay=delay

func fade(now:float)->float:
	if waiting>.0:return 1.-smoothstep(.0,minf(.15,_delay),waiting)
	return 1.-smoothstep(.0,.29,now-last_return)

func best(g:Ground,p:Vector2,backoff:=.0)->Vector3:
	for j in range(points.size()-1,-1,-1):
		var point:=points[j]
		var q:=Vector2(point.x,point.y)
		if p.distance_squared_to(q)<backoff*backoff:continue
		if g.safe(q,.402):return point
	# A player may have started at the water or on a narrow footway.
	if backoff>.0:return best(g,p)
	var candidate:=g.landing(Vector2(origin.x,origin.y),.414)
	if candidate.is_finite():return Vector3(candidate.x,candidate.y,origin.z)
	return origin

func finish(g:Ground,p:Vector2,now:float)->Vector3:
	var target:=best(g,p,2.1)
	# There may be no earlier sample yet if a trip began beside a wall.
	# Look for firm ground behind the driver first, never across a wall.
	if p.distance_squared_to(Vector2(target.x,target.y))<1.9*1.9:
		var here:=Vector2(target.x,target.y)
		for turn:float in [.0,.55,-.55,1.14,-1.14]:
			var step:=Vector2(-sin(target.z+turn),cos(target.z+turn))*.42
			var q:=here
			var clear:=true
			for i in 6:
				q+=step
				if not g.safe(q,.41) or g.field.water_level(q)>.21 or g.gap(q)<.72:
					clear=false
					break
			if clear:
				target=Vector3(q.x,q.y,target.z)
				break
	# Trim the failed approach so a second rescue cannot move forward.
	var index:=points.find(target)
	if index>=0:points.resize(index+1)
	else:
		points.clear()
		points.append(target)
	_since=.0
	_anchor=Vector2.INF
	last_return=now
	waiting=.0
	serial+=1
	return target

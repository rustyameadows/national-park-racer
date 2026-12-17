extends SceneTree
## Offline authoring tool. Run from an imported desktop project with
## godot --headless --script res://geography/explore/scatter.gd
## This tests the real park, including the station, banks and fallen trees.
## The web and desktop games consume the same checked locations. A pair
## of approaches per area lets the next visitor lose something elsewhere.
const Visit=preload("res://explore/visit.gd")
const Rover=preload("res://explore/rover.gd")
const Ground=preload("res://explore/ground.gd")
var v:Visit
var g:Ground
var park:String
var fails:=0

func _init()->void:call_deferred("run")
func run()->void:
	if DisplayServer.get_name()!="headless":
		quit(1)
		return
	for k:String in ["JOTR","OLYM","YOSE"]:
		park=k
		set_meta("code",park)
		set_meta("explore",true)
		set_meta("drive_explore",true)
		change_scene_to_file("res://corner.tscn")
		await scene_changed
		v=current_scene.visit
		v.set_process(false)
		v.sound.stop()
		g=v.trail.ground
		generate()
		await process_frame
	quit(mini(fails,1))

var rng:=RandomNumberGenerator.new()
var sites:Array=[]
var occupied:=PackedVector2Array()
var start:Vector2
var desk:Vector2

func room(p:Vector2,gap:float)->bool:
	if g.gap(p)<5. or p.distance_to(desk)<20. or p.distance_to(start)<18.:return false
	for other in occupied:
		if p.distance_squared_to(other)<gap*gap:return false
	return true

func reachable(p:Vector2,a:Vector2)->bool:
	if g.gap(a)<3. or not g.safe(a,.49) or not g.safe(p,.50):return false
	var h:=g.height(p)
	if absf(g.height(a)-h)>2.1:return false
	# Include wheel clearance between the map's assist point and the find.
	for j in range(1,13):
		if not g.safe(p.lerp(a,j/13.),.406):return false
	var r:=Rover.new(g)
	var yaw:=Rover.angle(p-a)
	r.place(a,yaw,true)
	for j in 86:
		r.advance(1./30.,Vector2.DOWN,false,false,yaw)
		if r.pos.distance_to(p)<1.10:return true
	return false

func approach(p:Vector2,along:Vector2)->Vector2:
	if not g.safe(p,.51) or g.normal(p,.9).y<.92:return Vector2.INF
	for yaw:float in [.0,PI,.36,-.36,1.4,-1.4,2.48,-2.48,.83,-.83]:
		var a:=p-along.rotated(yaw)*8.
		if reachable(p,a):return a
	return Vector2.INF

func road_kind(p:Vector2)->bool:
	return g.field.material(p) in [1,2,3,5,6]

func add_pair(label:String,p:Vector2,along:Vector2,space:float,source:String,first:=Vector2.INF)->bool:
	if not first.is_finite() and not room(p,space):return false
	var a:=first if first.is_finite() else approach(p,along)
	if not a.is_finite():return false
	if first.is_finite() and not reachable(p,a):
		push_error("Blocked original find in "+park+" "+label)
		fails+=1
	var q:=Vector2.INF
	var b:=Vector2.INF
	# First try the same alignment, then a neighbouring clear shoulder.
	for j in 54:
		var side:=1. if j%2==0 else -1.
		var bearing:=.0 if j<4 else rng.randf_range(-.43,.43) if j<17 else rng.randf_range(-PI,PI)
		q=p+along.rotated(bearing)*side*rng.randf_range(9.,16.)
		if source=="welcome" and sites.is_empty():
			q=base(v.finds.entrance(v.trail)+(-20.-j if j%2==0 else 38.+j))
		if not room(q,19.) or (j<22 and not road_kind(q)):continue
		if source=="loop" and g.nearest(q).z>2.4:continue
		if source=="road" and g.field.street_at(q)==null:continue
		b=approach(q,along)
		if b.is_finite():break
	if not b.is_finite():return false
	var row:=[label,source]
	for pt:Vector2 in [p,a,q,b]:
		row.append(roundi(pt.x*100.))
		row.append(roundi(pt.y*100.))
	sites.append(row)
	occupied.append(p)
	occupied.append(q)
	return true

func base(s:float)->Vector2:
	return Rover.flat(v.trail.at(s))/g.scale_m

func direction(s:float)->Vector2:
	return (base(s+2.)-base(s-2.)).normalized()

func generate()->void:
	sites.clear()
	occupied.clear()
	rng.seed=park.hash()
	start=v.here()
	desk=v.finds.window
	var s0:float=v.finds.entrance(v.trail)
	var first_stop:float=v.stops[2 if park=="OLYM" else 0].s
	if park=="JOTR":first_stop-=12.
	var names:Array={
		"JOTR":["Hidden Valley","Hidden Valley lookout","Intersection Rock access"],
		"OLYM":["Hall of Mosses","Mossy arch","Hoh Mini-Loop"],
		"YOSE":["Cook’s Meadow","Half Dome lookout","Sentinel Bridge"]
	}[park]
	var side_path:Vector2=g.field.labels[names[2]]
	var heading:=deg_to_rad(g.field.BEARINGS[park][names[2]])
	var locations:=[base(s0+8.45),base(first_stop),side_path+Rover.forward(heading)*9.4]
	var starts:=[base(s0),base(first_stop-8.),side_path]
	for i in 3:
		var p:Vector2=locations[i]
		var a:Vector2=starts[i]
		if not add_pair(names[i],p,(p-a).normalized(),.0,"welcome",a):
			push_error("No safe alternate for "+park+" "+str(i))
			fails+=1
	# Every mapped excursion from the field map should offer a chance find.
	for label:String in g.field.labels:
		var anchor:Vector2=g.field.labels[label]
		var along:=Rover.forward(deg_to_rad(g.field.BEARINGS[park][label]))
		for d:float in [9.,-9.,16.,-16.]:
			if add_pair(label,anchor+along*d,along,26.,"spur"):break
	# Vary spacing and side. Leave clear views at the station and landings.
	var s:=v.finds.entrance(v.trail)+41.
	var end:=s+g.length
	while s<end:
		var p:=base(s)
		var along:=direction(s)
		var name_:=park
		var best:=INF
		for stop:Dictionary in v.stops:
			var gap:=absf(wrapf(stop.s-s,-g.length*.5,g.length*.5))
			if gap<best:
				name_=stop.title
				best=gap
		var side:=rng.randf_range(-1.17,1.17)
		if add_pair(name_,p+along.orthogonal()*side,along,24.,"loop"):
			s+=rng.randf_range(32.,49.)
		else:s+=5.
	# Surveyed roads, including split approaches and the campground loops.
	var tested:={}
	for cell:Array in g.field.streets.values():
		for seg in cell:
			if tested.has(seg):continue
			tested[seg]=true
			var a:Vector2=seg.a
			var b:Vector2=seg.b
			var along:=a.direction_to(b)
			var length:=a.distance_to(b)
			var steps:=maxi(1,ceili(length/15.))
			for j in steps:
				var p:=a.lerp(b,(j+.5)/steps)+along.orthogonal()*rng.randf_range(-2.2,2.2)
				if not room(p,54.):continue
				add_pair(seg.title,p,along,54.,"road")
	# The half-metre survey mask also contains narrow trails with no road
	# centreline. Check adjacent ground, not only marked carriageways.
	for x in range(14,g.field.extent-14,6):
		for z in range(14,g.field.extent-14,6):
			var p:=g.bounds.position+Vector2(x,z)
			if not (g.field.material(p) in [1,2,3]) or not room(p,57.):continue
			var d:=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
			add_pair("",p,d,57.,"path")
	# Small, safe diversions beyond the tread. Both ends must pass the
	# physical approach check and sit on dry, fairly level open ground.
	var pool:=occupied.duplicate()
	for p in pool:
		for i in 2:
			var dir:=Vector2.RIGHT.rotated(rng.randf_range(-PI,PI))
			var q:=p+dir*rng.randf_range(38.,78.)
			if not room(q,46.) or g.field.material(q)!=0 or g.field.density(q)>.62:continue
			if add_pair("",q,dir,46.,"clearing"):break
	var counts:={}
	var lines:=PackedStringArray()
	for row:Array in sites:
		counts[row[1]]=counts.get(row[1],0)+1
		lines.append(JSON.stringify(row))
	var dest:=OS.get_environment("SITES_OUT")
	if dest.is_empty():dest="res://explore"
	var file:=FileAccess.open(dest.path_join(park+"_finds.dat"),FileAccess.WRITE)
	file.store_string("[\n"+",\n".join(lines)+"\n]\n")
	file.close()
	print("SUMMARY ",park," ",sites.size()," pairs ",counts," missing ",g.missing)

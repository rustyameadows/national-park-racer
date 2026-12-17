extends Node3D
## A separate, untimed activity in the free visit. Locations are local east /
## south metres on the survey grid. Only this node scales them for rendering.
const Rover=preload("rover.gd")
const Act=preload("res://racer_acting.gd")
const Outpost=preload("ranger_station.gd")
const Props=preload("ranger_props.gd")
const Sound=[preload("dispatch.wav"),preload("stow.wav"),preload("patch.wav")]
const Book=preload("field_book.gd")
const DESK:=-1
const NONE:=-2
const POOL:=10
const RANGE_M:=62.
const REST_M:=78.
const DROP_RADIUS:=2.08
const PICK_RADIUS:=1.62
enum {REPORT, FOUND, RETURNED}
# Buildings are game scenery, separate from the field's real place labels.
# Each entry gives the centre of the enclosure, outward normal, and the
# reference for the architecture, not a claim about the real building's GPS.
const POSTS:={
	"JOTR":[Vector2(248.185,169.709),Vector2(-.982313,.18725),"Cottonwood · 1964"],
	"OLYM":[Vector2(-76.421,34.016),Vector2(-.575629,.817711),"Hoh · early 1920s"],
	"YOSE":[Vector2(-191.3741,3.6449),Vector2(-.987818,-.155611),"Yosemite Village · 1920s"]
}
var v:Node
var code:String
var book:=Book.new()
var sites:Array
var points:=PackedVector2Array()
var kinds:=PackedInt32Array()
var window:Vector2
var window_start:Vector2
var resting:={}
var travel:=.0
var last_scan:=Vector2.INF
var nearby:Array[int]=[]
var desk:Outpost
var kit:Props
var meshes:Array[Mesh]=[]
var props:Array[MeshInstance3D]=[]
var lights:Array[MeshInstance3D]=[]
var return_light:MeshInstance3D
var flying:MeshInstance3D
var effect:MeshInstance3D
var speaker:=AudioStreamPlayer.new()
var target:=NONE
var show_home:=true
var picked_request:=false
var tip:=NONE
var last_tip:=-1
var event:=REPORT
var elapsed:=.0
var banner:=.0
var announce:=.42
var last_pick:=-1
var delivery:={}
var clock:=.0
var flash_origin:=Vector3.ZERO
var fly_from:=Vector3.ZERO
var focus:=NONE
var focus_origin:=Vector3.ZERO

static func entrance(trail:RefCounted)->float:
	# Start on the long, level stretch before the bend in the Hoh.
	return trail.length*.19-15. if trail.code=="OLYM" else .0

func available(i:int)->bool:
	return i>=0 and i<sites.size() and book.turns[i]>=0

func point(i:int)->Vector2:
	return window if i==DESK else points[i]

func _coord(i:int,offset:int)->Vector2:
	return Vector2(sites[i][offset],sites[i][offset+1])*.01

func approach(i:int)->Vector2:
	if i==DESK:return window_start
	return _coord(i,4+4*(book.turns[i]&1))

func _set_site(i:int)->void:
	var turn:=absi(book.turns[i])
	var first:int=Book.FIRST[code][i] if i<3 else (i*7+code.hash()%11+int(i/12.))%Book.KINDS.size()
	kinds[i]=(first+turn*5)%Book.KINDS.size()
	points[i]=_coord(i,2+4*(turn&1))

func _locations()->void:
	# Authored once against actual Rover collisions, not sampled at runtime.
	# The centimetre coordinates include a safe approach for both variants.
	window=POSTS[code][0]+POSTS[code][1].normalized()*3.35
	# Face the window from out front. The old start on the entrance line
	# could score a second, replenished item on the way to a hand-in.
	window_start=window+POSTS[code][1].normalized()*7.6
	sites=JSON.parse_string(FileAccess.get_file_as_string("res://explore/"+code+"_finds.dat"))
	book.open(code,sites.size())
	if book.migrated:book.keep()
	points.resize(sites.size())
	kinds.resize(sites.size())
	for i in sites.size():
		_set_site(i)
		if not available(i):resting[i]=.0

func _instance()->MeshInstance3D:
	var item:=MeshInstance3D.new()
	item.material_override=kit.surface
	item.visible=false
	kit.add_child(item)
	return item

func _place(light:MeshInstance3D,at:Vector2)->void:
	var ground:RefCounted=v.trail.ground
	var up:Vector3=ground.normal(at,.64)
	var x:=Vector3.RIGHT.slide(up).normalized()
	light.basis=Basis(x,up,x.cross(up))
	light.position=Rover.vector(at,ground.height(at)+.042)

func setup(visit:Node)->void:
	v=visit
	code=v.host.code
	_locations()
	var g:RefCounted=v.trail.ground
	scale=Vector3.ONE*g.scale_m
	speaker.volume_db=-7.
	add_child(speaker)
	desk=Outpost.new()
	add_child(desk)
	desk.dress(v.host,POSTS[code][0],POSTS[code][1])
	var clearing:=desk.to_global(Vector3(.0,.0,2.37))
	for plant in [v.obstructions[0],v.cover_plants.material]:
		plant.set_shader_parameter("window_clearance",Vector4(clearing.x,clearing.y,clearing.z,2.12*g.scale_m))
	kit=Props.new()
	add_child(kit)
	kit.prepare(desk.surface)
	for kind:String in Book.KINDS:meshes.append(kit.belonging(kind))
	for i in 3:desk.rack(i,meshes[0],kit.surface)
	_update_shelf()
	# A find is data until the player comes close. Reuse the same meshes
	# in the landscape, in the pickup animation and behind the counter.
	for i in POOL:
		props.append(_instance())
		lights.append(kit.beacon(false))
		lights[i].visible=false
	return_light=kit.beacon(true)
	_place(return_light,window)
	flying=_instance()
	effect=kit.sparkles()
	visible=false
	if book.quiet or (book.ever_saved and not book.migrated and not book.bag):announce=-1.

func _update_shelf()->void:
	for i in 3:
		var slot:=desk.shelf[i]
		slot.visible=i<book.shelf.size()
		if slot.visible:
			slot.mesh=meshes[book.shelf[i]]
			slot.position.y=1.44-slot.scale.y*slot.mesh.get_aabb().position.y

func route()->int:
	if target!=NONE:return target
	return DESK if book.bag and show_home else NONE

func toggle_radio()->void:
	book.quiet=not book.quiet
	announce=-1. if book.quiet else .15
	banner=.0
	if book.quiet:speaker.stop()
	book.keep()

func choose(i:int)->void:
	if i==NONE and book.bag and route()==DESK:show_home=false
	if i==DESK:show_home=true
	target=i if available(i) or i==DESK else NONE
	banner=.0
	announce=-1.
	if target!=NONE:_cue(REPORT)

func quick_note()->bool:
	return event==FOUND and (book.bag>1 or book.returned>0)

func _cue(which:int)->void:
	tip=NONE
	event=which
	elapsed=.0
	banner=5.7 if which==REPORT else 4.6
	if which==FOUND:banner=2.75 if book.bag==1 and not book.returned else 1.75
	announce=-1.
	if not book.quiet:
		speaker.stream=Sound[which]
		speaker.play()

func _radio_tip()->void:
	# One passing call per request, only if the player is already near the
	# right kind. It never sets a route or displaces a personal map pin.
	if book.quiet or target!=NONE or elapsed<11. or travel<45.:return
	if not v.ui.visible or last_tip==book.bonuses or book.requested() or v.pin.is_finite():return
	for i in nearby:
		if kinds[i]!=book.request():continue
		var d:float=points[i].distance_to(v.here())
		if d<12. or d>44.:continue
		_cue(REPORT)
		banner=3.8
		tip=i
		last_tip=book.bonuses
		break

func _pick(i:int)->void:
	last_pick=kinds[i]
	picked_request=last_pick==book.request() and not book.requested()
	book.stow(last_pick)
	# Keep the displaced find out of view. A reload cannot put the
	# original back, and waiting at a marker cannot score a second time.
	book.turns[i]=-(book.turns[i]%Book.PERIOD+1)
	resting[i]=travel
	if target==i or (picked_request and target>=0 and kinds[target]==last_pick):target=NONE
	book.keep()
	_cue(FOUND)
	flying.mesh=meshes[last_pick]
	fly_from=Rover.vector(points[i],v.trail.ground.height(points[i])+.66)
	flash_origin=fly_from
	last_scan=Vector2.INF
	if v.has_kart:v.rover.emote=Act.PICK

func _deliver()->void:
	delivery=book.deliver()
	show_home=true
	if target==DESK:target=NONE
	_update_shelf()
	book.keep()
	_cue(RETURNED)
	flash_origin=return_light.position+Vector3.UP*.72
	if v.has_kart:v.rover.emote=Act.WIN if delivery.earned else Act.LAP

func _refresh(now:Vector2)->void:
	# Require real movement after pickup and ample distance from BOTH
	# positions before replenishing. This also keeps new finds off camera.
	var changed:=false
	for i:int in resting.keys():
		if travel-resting[i]<28.:continue
		if _coord(i,2).distance_squared_to(now)<REST_M*REST_M:continue
		if _coord(i,6).distance_squared_to(now)<REST_M*REST_M:continue
		book.turns[i]=-book.turns[i]
		_set_site(i)
		resting.erase(i)
		changed=true
	if changed:book.keep()

func _scan(now:Vector2)->void:
	if last_scan.distance_squared_to(now)<25.:return
	last_scan=now
	nearby.clear()
	for i in sites.size():
		if not available(i) or points[i].distance_squared_to(now)>RANGE_M*RANGE_M:continue
		nearby.append(i)
	nearby.sort_custom(func(i:int,j:int)->bool:
		return points[i].distance_squared_to(now)<points[j].distance_squared_to(now))
	for j in POOL:
		if j>=nearby.size():
			props[j].visible=false
			lights[j].visible=false
			continue
		var i:=nearby[j]
		_place(lights[j],points[i])
		props[j].mesh=meshes[kinds[i]]

func _crosses(p:Vector2,radius:float,previous:Vector2,now:Vector2)->bool:
	var near:=Geometry2D.get_closest_point_to_segment(p,previous,now)
	if near.distance_squared_to(p)>radius*radius:return false
	return absf(v.trail.ground.height(near)-v.trail.ground.height(p))<=1.18

func advance(dt:float,previous:Vector2,now:Vector2)->void:
	# Only a physical movement step can score. Never join the endpoints
	# of a jump, free camera flight, guided ride or park change.
	if not v.roaming or v.survey or v.mode_map or v.postcard or v.returning:return
	clock+=dt
	elapsed+=dt
	banner=maxf(banner-dt,.0)
	if announce>.0:
		announce-=dt
		if announce<=.0 and not book.quiet:_cue(REPORT)
	var step:=previous.distance_to(now)
	if step<.0001:return
	travel+=step
	if last_scan.distance_squared_to(now)>=25.:
		if not resting.is_empty():_refresh(now)
		_scan(now)
		_radio_tip()
	if (book.bag or target==DESK) and _crosses(window,DROP_RADIUS,previous,now):
		if book.bag:_deliver()
		else:choose(NONE)
		return
	for i in nearby:
		if _crosses(points[i],PICK_RADIUS,previous,now):
			_pick(i)
			return

func suggestions(here:Vector2)->PackedInt32Array:
	# Only a few hints belong on the map. Everything else is discoverable
	# just by exploring, even with the radio off and no destination set.
	var options:Array[int]=[]
	for i in sites.size():
		if available(i):options.append(i)
	options.sort_custom(func(i:int,j:int)->bool:
		return points[i].distance_squared_to(here)<points[j].distance_squared_to(here))
	var rows:=PackedInt32Array()
	var request:=book.request()
	if not book.requested():
		for i in options:
			if kinds[i]==request:
				rows.append(i)
				break
	if target>=0 and not rows.has(target):rows.append(target)
	for i in options:
		if rows.size()>=3:break
		if not rows.has(i):rows.append(i)
	while rows.size()<3:rows.append(NONE)
	rows.append(DESK)
	return rows

func show_world()->void:
	visible=v.roaming
	if not visible:return
	var accents:bool=not v.postcard and not v.survey and v.ui.visible
	var here:Vector2=v.here()
	_scan(here)
	var viewer:Vector3=v.camera.position/v.trail.scale_m
	var best:=42.*42.
	focus=NONE
	return_light.visible=accents and book.bag>0 and here.distance_squared_to(window)<75.*75.
	if return_light.visible:
		return_light.material_override.set_shader_parameter("beat",clock)
		if here.distance_squared_to(window)<best and not v.camera.is_position_behind(return_light.global_position):
			best=here.distance_squared_to(window)
			focus=DESK
			focus_origin=return_light.global_position
	var bonus:=book.request() if not book.requested() else -1
	for j in mini(nearby.size(),POOL):
		var i:=nearby[j]
		var light:=lights[j]
		var item:=props[j]
		var p:=points[i]
		var d:=here.distance_squared_to(p)
		light.visible=accents
		item.visible=accents
		if not accents:continue
		light.material_override.set_shader_parameter("beat",clock)
		light.material_override.set_shader_parameter("bonus",kinds[i]==bonus)
		if d<best and not v.camera.is_position_behind(light.global_position):
			best=d
			focus=i
			focus_origin=light.global_position
		var angle:=Rover.angle(Rover.flat(viewer)-p)
		var yaw:float=PI-angle+.31*sin(clock*1.7+i)
		item.rotation=Vector3(.08*sin(clock*2.2),yaw,.075*cos(clock*1.9))
		item.position=light.position+Vector3.UP*(.61+.075*sin(clock*2.84+i))
	flying.visible=accents and event==FOUND and elapsed<.41
	if flying.visible:
		var body:=Rover.vector(here,v.rover.floor_y+.85)
		var u:=elapsed/.41
		flying.position=fly_from.lerp(body,u)+Vector3.UP*(sin(u*PI)*.48)
		flying.scale=Vector3.ONE*maxf(.01,1.-u*u)
		flying.rotation.y=PI-Rover.angle(Rover.flat(viewer)-here)+3.5*u
	effect.visible=accents and event!=REPORT and elapsed<.86
	if effect.visible:
		effect.position=flash_origin
		effect.material_override.set_shader_parameter("beat",elapsed)
	desk.light(clock,v.host.night,v.host.weather)

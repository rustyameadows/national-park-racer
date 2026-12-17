extends Node3D
## A separate, untimed activity in the free visit. Locations are local east /
## south metres on the survey grid. Only this node scales them for rendering.
const Rover=preload("rover.gd")
const Act=preload("res://racer_acting.gd")
const Outpost=preload("ranger_station.gd")
const Props=preload("ranger_props.gd")
const Sound=[preload("dispatch.wav"),preload("stow.wav"),preload("patch.wav")]
const Book=preload("field_book.gd")
const DESK:=3
const ALL:=Book.ALL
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
# One find near the entrance, one near a lookout and one off the loop.
# Last values are an approach distance from the surveyed viewpoint and
# the mapped side path. The alternate start always remains a little drive away.
const JOBS:={
	"JOTR":[
		["hat","Sun hat","Hidden Valley","A gust took a visitor’s hat at the first bend.","That hat has seen twelve summers!","Desert sun"],
		["bottle","Blue canteen","Hidden Valley lookout","Look for a blue canteen near the valley view.","Its owner recognized the dent in the lid.","Rock garden"],
		["camera","Trail camera","Intersection Rock access","A camper left a camera by the access road.","Their whole trip is still on that roll!","Joshua tree"]
	],
	"OLYM":[
		["pack","Rain pack","Hall of Mosses","Someone left a yellow pack beside the trail.","A dry pair of socks, just in time!","Sword fern"],
		["glasses","Binoculars","Mossy arch","A birdwatcher lost binoculars near the arch.","Now they can finish their bird count.","Old growth"],
		["bottle","Blue canteen","Hoh Mini-Loop","Check the Mini-Loop for a missing canteen.","A little hiker has their lucky bottle back.","Raindrop"]
	],
	"YOSE":[
		["camera","Red camera","Cook’s Meadow","A red camera slipped out by the first turn.","Their first photo of Half Dome is safe!","Half Dome"],
		["hat","Sun hat","Half Dome lookout","A family lost a hat near the Half Dome view.","One less sunburn in the family!","Meadow bloom"],
		["glasses","Binoculars","Sentinel Bridge","Look for binoculars near Sentinel Bridge.","Their grandfather made that leather strap.","Merced River"]
	]
}
var v:Node
var code:String
var jobs:Array
var position_list:=PackedVector2Array()
var approaches:=PackedVector2Array()
var desk:Outpost
var kit:Props
var props:Array[MeshInstance3D]=[]
var lights:Array[MeshInstance3D]=[]
var effect:MeshInstance3D
var speaker:=AudioStreamPlayer.new()
var bag:=0
var done:=0
var patches:=0
var target:=0
var quiet:=false
var tracking:=false
var saved:=true
var ever_saved:=false
var event:=REPORT
var elapsed:=.0
var banner:=.0
var announce:=.42
var last_pick:=-1
var delivery:=0
var clock:=.0
var flash_origin:=Vector3.ZERO
var fly_from:=Vector3.ZERO
var focus:=-1

static func entrance(trail:RefCounted)->float:
	# Start on the long, level stretch before the bend in the Hoh.
	return trail.length*.19-15. if trail.code=="OLYM" else .0

static func count(bits:int)->int:
	return (bits&1)+((bits>>1)&1)+((bits>>2)&1)

func available(i:int)->bool:
	return i>=0 and i<DESK and ((bag|done)&(1<<i))==0

func _point(s:float)->Vector2:
	return Rover.flat(v.trail.at(s))/v.trail.scale_m

func _locations()->void:
	var start:=entrance(v.trail)
	var on_loop:float=v.stops[2 if code=="OLYM" else 0].s
	# At the exact valley stop the falling grade puts the canteen behind
	# the driver's hat. Keep it on the level approach to the same lookout.
	if code=="JOTR":on_loop-=12.
	var spur:String=jobs[2][2]
	var side:Vector2=v.trail.ground.field.labels[spur]
	var heading:=deg_to_rad(v.trail.ground.field.BEARINGS[code][spur])
	var station:Vector2=POSTS[code][0]
	var normal:Vector2=POSTS[code][1].normalized()
	var first:=_point(start)
	position_list=PackedVector2Array([_point(start+8.45),_point(on_loop),side+Rover.forward(heading)*9.4,station+normal*3.35])
	approaches=PackedVector2Array([first,_point(on_loop-8.),side,first.lerp(position_list[DESK],.47)])

func setup(visit:Node)->void:
	v=visit
	code=v.host.code
	jobs=JOBS[code]
	_locations()
	var g:RefCounted=v.trail.ground
	scale=Vector3.ONE*g.scale_m
	speaker.volume_db=-7.
	add_child(speaker)
	_read()
	desk=Outpost.new()
	add_child(desk)
	desk.dress(v.host,POSTS[code][0],POSTS[code][1])
	var clearing:=desk.to_global(Vector3(.0,.0,2.37))
	for plant in [v.obstructions[0],v.cover_plants.material]:
		plant.set_shader_parameter("window_clearance",Vector4(clearing.x,clearing.y,clearing.z,2.12*g.scale_m))
	kit=Props.new()
	add_child(kit)
	kit.prepare(desk.surface)
	for i in DESK:
		var prop:=kit.belonging(jobs[i][0])
		props.append(prop)
		desk.rack(i,prop.mesh,kit.surface)
	for i in DESK+1:
		var at:=position_list[i]
		var beacon:=kit.beacon(i==DESK)
		var up:Vector3=g.normal(at,.64)
		var across:=Vector3.RIGHT.slide(up).normalized()
		beacon.basis=Basis(across,up,across.cross(up))
		beacon.position=Rover.vector(at,g.height(at)+.042)
		lights.append(beacon)
	effect=kit.sparkles()
	_update_shelf()
	_auto()
	visible=false

func _auto()->void:
	tracking=false
	target=DESK
	if bag:return
	for i in DESK:
		if available(i):
			target=i
			return

func _update_shelf()->void:
	for i in DESK:
		desk.shelf[i].visible=bool(done&(1<<i))

func _read()->void:
	var state:=Book.read(code)
	done=state&ALL
	bag=((state>>3)&ALL)&~done
	patches=Book.collection(state)
	quiet=bool(state&512)
	ever_saved=state!=0
	for i in DESK:
		if bag&(1<<i):last_pick=i

func _save()->void:
	# Only per-park item flags and the radio preference. No identity, GPS
	# history or network request. A private browser may deny local storage.
	ever_saved=true
	saved=Book.write(code,done,bag,patches,quiet)

func guiding()->bool:
	# Muting unsolicited dispatches must not silence a route the player
	# has requested explicitly, or hide the way back with a full bag.
	return not quiet or tracking or bag!=0

func toggle_radio()->void:
	quiet=not quiet
	tracking=false
	announce=-1. if quiet else .2
	banner=.0
	if quiet:speaker.stop()
	_save()

func again()->void:
	if done!=ALL:return
	done=0
	_update_shelf()
	delivery=0
	last_pick=-1
	_auto()
	_save()
	announce=.2
	banner=.0
	event=REPORT

func choose(i:int)->void:
	target=i if available(i) else DESK
	tracking=true
	announce=.12
	banner=.0
	if quiet:_cue(REPORT)

func _cue(which:int)->void:
	event=which
	elapsed=.0
	banner=7.6 if which==REPORT else 4.2 if which==FOUND else 5.4
	announce=-1.
	if not quiet:
		speaker.stream=Sound[which]
		speaker.play()

func _pick(i:int)->void:
	bag|=1<<i
	last_pick=i
	target=DESK
	_save()
	_cue(FOUND)
	fly_from=props[i].position
	flash_origin=fly_from
	if v.has_kart:v.rover.emote=Act.PICK

func _deliver()->void:
	delivery=bag
	done|=bag
	patches|=bag
	bag=0
	last_pick=-1
	_update_shelf()
	_save()
	_auto()
	_cue(RETURNED)
	flash_origin=lights[DESK].position+Vector3.UP*.72
	if done!=ALL:announce=banner+.65
	if v.has_kart:v.rover.emote=Act.WIN if done==ALL else Act.LAP

func advance(dt:float,previous:Vector2,now:Vector2)->void:
	# This segment is one actual Rover update. Never connect the endpoints
	# of a teleport, camera flight, map click, guided ride or park change.
	if not v.roaming or v.survey or v.mode_map or v.postcard or v.returning:return
	clock+=dt
	elapsed+=dt
	banner=maxf(banner-dt,.0)
	if announce>.0:
		announce-=dt
		if announce<=.0 and not quiet and (done!=ALL or bag):_cue(REPORT)
	if previous.distance_squared_to(now)<.00000001:return
	var motion:=now-previous
	for i in DESK+1:
		if i==DESK:
			if not bag:continue
		elif not available(i):continue
		var p:=position_list[i]
		var u:=clampf((p-previous).dot(motion)/motion.length_squared(),0.,1.)
		var near:=previous+motion*u
		var radius:=DROP_RADIUS if i==DESK else PICK_RADIUS
		if near.distance_squared_to(p)>radius*radius:continue
		if absf(v.trail.ground.height(near)-v.trail.ground.height(p))>1.18:continue
		if i==DESK:_deliver()
		else:_pick(i)
		break

func show_world()->void:
	visible=v.roaming
	if not visible:return
	var accents:bool=not v.postcard and not v.survey and v.ui.visible
	var viewer:Vector3=v.camera.position/v.trail.scale_m
	var body:=Rover.vector(v.here(),v.rover.floor_y+.85)
	var dist:=INF
	focus=-1
	for i in DESK+1:
		var p:=position_list[i]
		var d:float=v.here().distance_to(p)
		var station:=i==DESK
		var wanted:=bool(bag) if station else available(i)
		var sign_on:=wanted and accents
		var light:=lights[i]
		light.visible=sign_on and d<75.
		if light.visible:light.material_override.set_shader_parameter("beat",clock)
		if sign_on and d<dist and d<42.:
			dist=d
			focus=i
		if station:continue
		var item:=props[i]
		var flying:=event==FOUND and i==last_pick and elapsed<.41 and accents
		item.visible=accents and (available(i) or flying) and viewer.distance_squared_to(light.position)<135.*135.
		if not item.visible:continue
		var angle:=Rover.angle(Rover.flat(viewer)-p)
		var yaw:float=PI-angle+.31*sin(clock*1.7+i)
		item.rotation=Vector3(.08*sin(clock*2.2),yaw,.075*cos(clock*1.9))
		item.position=light.position+Vector3.UP*(.61+.075*sin(clock*2.84+i))
		item.scale=Vector3.ONE
		if flying:
			var u:=elapsed/.41
			item.position=fly_from.lerp(body,u)+Vector3.UP*(sin(u*PI)*.48)
			item.scale=Vector3.ONE*maxf(.01,1.-u*u)
			item.rotation.y+=u*3.5
	effect.visible=accents and event!=REPORT and elapsed<.86
	if effect.visible:
		effect.position=flash_origin
		effect.material_override.set_shader_parameter("beat",elapsed)
	desk.light(clock,v.host.night,v.host.weather)

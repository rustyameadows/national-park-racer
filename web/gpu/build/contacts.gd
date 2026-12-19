extends SceneTree
## Offline capture of the compatibility renderer's real drivable footprint.
## Record after static scenery and crossings, before the ranger desk adds its
## own collision. Visits build that interactive structure in either renderer.
var out:String
var stage:Node
var recorded:=false

func _initialize()->void:
	call_deferred("build")

func build()->void:
	var args:=OS.get_cmdline_user_args()
	out=args[2]
	if not ProjectSettings.load_resource_pack(args[1],true):
		push_error("Cannot mount walk surface")
		quit(1)
		return
	set_meta("code",args[0])
	set_meta("driver",0)
	set_meta("explore",true)
	set_meta("webgpu",args.size()>3)
	seed(2026)
	stage=load("res://corner.tscn").instantiate()
	root.add_child(stage)
	if recorded:drive()
	stage.free()
	quit(0 if recorded else 1)

func record_terrain(visit:Node)->void:
	var g:RefCounted=visit.trail.ground
	var f:=FileAccess.open(out,FileAccess.WRITE)
	var unique:={}
	for tile in g.tiles.values():unique[tile]=true
	# Preserve the landing and ranger station during initial setup. A remote
	# arrival only needs these patches before the first physics update.
	var start:=FileAccess.open(out+".starts",FileAccess.WRITE)
	var trail:RefCounted=visit.trail
	var at:Vector3=trail.at(visit.Finds.entrance(trail))
	var desk:Vector2=visit.Finds.POSTS[g.code][0]*g.scale_m
	start.store_buffer(PackedFloat32Array([g.scale_m,at.x,at.z,desk.x,desk.y]).to_byte_array())
	start.close()
	f.store_32(unique.size())
	for tile in unique:
		var side:int=tile.side+2
		assert(tile.jump==side+1 and tile.vertices.size()==side*side)
		f.store_32(side)
		f.store_buffer(tile.vertices.to_byte_array())
	# Duplicated entries along cell edges keep their exact insertion order.
	# Contact tie breaking and the height of a tire on a chip depend on it.
	var info:=[g.solids,g.chips,g.caps,g.num_solids,visit.stops]
	f.store_var(info)
	f.close()
	recorded=not unique.is_empty() and g.num_solids>0 and visit.stops.size()>0
	print("Contact capture ",g.code," ",unique.size()," meshes ",g.num_solids," solids ",visit.stops.size()," viewpoints")

# Start at twenty-four points around each home circuit and send the same
# throttle, steering, boost and hop inputs to the two versions of Rover.
func drive()->void:
	var trail:RefCounted=stage.trail
	var poses:=PackedFloat32Array()
	var rover:RefCounted=stage.visit.rover
	for n in 24:
		var s:float=trail.length*n/24.
		var xy:Vector2=rover.flat(trail.at(s))/trail.scale_m
		rover.place(xy,rover.angle(rover.flat(trail.face(s))),true)
		for i in 240:
			var steer:=sin((n+i*.07)*.44)*.48
			var fast:bool=rover.update_boost(1./60.,1.,i==45,i>=45 and i<83)
			var hop:=i>=79 and i<97
			rover.advance(1./60.,Vector2(steer,1.),fast,hop,rover.heading,float(n%2))
			poses.append_array(PackedFloat32Array([rover.pos.x,rover.pos.y,rover.floor_y,
				rover.heading,rover.speed,rover.surface,rover.air.active,rover.returns.waiting]))
	var f:=FileAccess.open(out+".drive",FileAccess.WRITE)
	f.store_buffer(poses.to_byte_array())
	f.close()

extends SceneTree
## Mount the real scene and exercise the same 60 Hz update as an interactive lap.
## Run from the Godot project with --headless --script res://tests/contact.gd.
const Stage := preload("res://corner.gd")
const Maple := preload("res://maple.gd")
const Spray := preload("res://dust.gd").Spray
const CELL := 1.25
var stage: Stage
var car: Maple
var radii := PackedFloat32Array()
var triangles := PackedVector3Array()
var cells := {}
var failures := PackedStringArray()

func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)


# Query the meshes mounted on the scene tree, independently of the suspension
# ray sampler. A missing triangle is a real miss, never the query point's Y.
func _index_road() -> void:
	for element in stage.route_props.get_children():
		if not element is MeshInstance3D or element.material_override != stage.route_props._cork:
			continue
		var base := triangles.size()
		triangles.append_array(element.global_transform * element.mesh.get_faces())
		for i in range(base, triangles.size(), 3):
			var a := triangles[i]
			var b := triangles[i+1]
			var c := triangles[i+2]
			var lo := a.min(b).min(c)/CELL
			var hi := a.max(b).max(c)/CELL
			for x in range(floori(lo.x), floori(hi.x)+1):
				for z in range(floori(lo.z), floori(hi.z)+1):
					var key := Vector2i(x, z)
					if not cells.has(key):
						cells[key] = []
					cells[key].append(i)


func _height(p: Vector3) -> float:
	var cell := Vector2i(floori(p.x/CELL), floori(p.z/CELL))
	var top := -INF
	for i: int in cells.get(cell, []):
		var hit = Geometry3D.segment_intersects_triangle(p+Vector3.UP*.55, p-Vector3.UP*.55,
				triangles[i], triangles[i+1], triangles[i+2])
		if hit != null:
			top = maxf(top, hit.y)
	return top


# Recover the actual tread envelope from tire vertices and the mounted scale.
# Front and rear tires share meshes but have different effective radii.
func _measure_radii() -> void:
	for k in 4:
		var tire := car._tire_meshes[k]
		var radius := 0.0
		for v: Vector3 in tire.mesh.get_faces():
			var delta := tire.global_basis * v
			radius = maxf(radius, delta.slide(car._wheels[k].global_basis.x.normalized()).length())
		radii.append(radius)
	print("Mounted tire radii ", radii)


# Count only new births within the player's two contact sweeps. A rival may
# still emit elsewhere, and previously emitted particles should keep moving.
func _births(batch: Spray, before: int, previous: PackedVector3Array) -> int:
	var count := 0
	var cursor := before
	while cursor != batch.cursor:
		var i := cursor*20
		var p := Vector3(batch.buffer[i+3], batch.buffer[i+7], batch.buffer[i+11])
		for k in 2:
			var nearest := Geometry3D.get_closest_point_to_segment(p, previous[k], car.contacts[k])
			if p.distance_to(nearest) < 0.2:
				count += 1
				break
		cursor = (cursor+1) % batch.mesh.instance_count
	return count


# The ramp rejoins a banked road. Test both sides of that seam even if
# auto drive took the jump and never ran over the main side of the join.
func _merge() -> void:
	var race := stage.race
	var rig: RefCounted = stage.gear[0]
	var end: float = stage.route.paths[2][-8]
	var probes := 0
	var worst := 0.0
	var where := ""
	race.branch[0] = 0
	race.air_height[0] = 0.0
	race.hop_height[0] = 0.0
	race.items.stagger[0] = -1.0
	for pass_data: Vector2 in [Vector2(-2.037,.327), Vector2(3.04,.17), Vector2(.05,-.3)]:
		race.lane[0] = pass_data.x
		race.slip[0] = pass_data.y
		var d := race.touchdown+5.
		while d < end:
			race.meters[0] = d
			rig.update(car,0,stage.route,race,stage.route_props.tread)
			for k in 4:
				var hub := car._wheels[k]
				var bottom := hub.global_position-hub.global_basis.y.normalized()*radii[k]
				var gap := absf(bottom.y-_height(bottom))
				if gap > worst:
					worst = gap
					where = "station %.3f, lane %.3f, wheel %d" % [d,pass_data.x,k]
				probes += 1
			d += .073
	print("Ramp merge %d tire probes, largest gap %.6f at %s" % [probes,worst,where])
	_check(probes>1000 and worst<.012,"A tire lost the main road under the ramp merge")


func _run() -> void:
	stage = Stage.new()
	root.add_child(stage)
	stage.capturing = true
	stage.waiting = false
	var race := stage.race
	race.automatic = true
	race.alternate = true
	car = stage.field[0]
	_index_road()
	_measure_radii()
	var probes := 0
	var misses := 0
	var front_overhang := 0
	var rear_overhang := 0
	var turns := 0
	var impacts := 0
	var sand := 0
	var fly_ticks := 0
	var land_tick := -1
	var rebound := 0
	var takeoff := -1
	var max_patch := 0.0
	var min_gap := INF
	var max_gap := -INF
	var max_rebound := 0.0
	var worst := ""
	var air_births := 0
	var air_ruts := 0
	var landed_dust := 0
	var overhang_dust := 0
	var active_ruts := 0
	var max_lift := 0.0
	var sum_gap := 0.0
	var car_dust := stage.dust
	# Traffic can legitimately close a fork on lap one. Keep checking the
	# mounted tires through subsequent laps until both cuts have run.
	for tick in 13000:
		var lap_before := race.completed
		var puff_start: int = car_dust.powder.cursor
		var stone_start: int = car_dust.stones.cursor
		var previous := car.contacts.duplicate()
		stage._step()
		var d := fposmod(race.meters[0],race.total)
		var branch := race.branch[0]
		var jumping := branch == 2 and d > race.flyout and d < race.touchdown
		var landing := "land" in race.events
		if tick%60 == 0 or landing or "bump" in race.events:
			stage._move()
		if race.time < race.countdown:
			continue
		if landing:
			land_tick = tick
		if jumping:
			if takeoff < 0:
				takeoff = tick
			fly_ticks += 1
			max_lift = maxf(max_lift, race.air_height[0])
			var new_births := _births(car_dust.powder, puff_start, previous)+_births(car_dust.stones, stone_start, previous)
			if new_births or stage.ruts.last[0].is_finite():
				print("Flight tick ",tick," d ",d," height ",race.air_height[0]," births ",new_births," rut ",stage.ruts.last[0]," rear terrain ",_height(car.contacts[0]))
			air_births += new_births
			for k in 2:
				if stage.ruts.last[k].is_finite():
					air_ruts += 1
			continue
		if branch == 1:
			sand += 1
		if absf(race.corner_g[0]) > 0.55:
			turns += 1
		if "bump" in race.events:
			impacts += 1
		if stage.ruts.last[0].is_finite() and stage.ruts.last[1].is_finite():
			active_ruts += 1
		var settling := land_tick >= 0 and tick-land_tick < 26
		var supported_rears := 0
		for k in 4:
			var hub := car._wheels[k]
			var bottom := hub.global_position-hub.global_basis.y.normalized()*radii[k]
			max_patch = maxf(max_patch, bottom.distance_to(car.contacts[k]))
			var surface := _height(bottom)
			if not is_finite(surface):
				# The center crosses each gap edge before the trailing axle.
				# Count partial support separately at the two physical lips.
				if branch == 2 and k >= 2 and d <= race.flyout and race.flyout-d < 1.8:
					front_overhang += 1
					continue
				if branch == 2 and k < 2 and d >= race.touchdown and d-race.touchdown < 1.8:
					rear_overhang += 1
					continue
				misses += 1
				if misses < 12:
					print("No surface at ",tick," station ",d," wheel ",k," branch ",branch)
				continue
			if k < 2:
				supported_rears += 1
			var gap := bottom.y-surface
			if absf(gap) > maxf(max_gap, -min_gap):
				worst = "tick %d  wheel %d  station %.3f" % [tick, k, d]
			min_gap = minf(min_gap, gap)
			max_gap = maxf(max_gap, gap)
			sum_gap += gap
			probes += 1
			if settling:
				rebound += 1
				max_rebound = maxf(max_rebound, absf(gap))
		if settling and tick-land_tick < 5:
			var births := _births(car_dust.powder, puff_start, previous)+_births(car_dust.stones, stone_start, previous)
			landed_dust += births
			if supported_rears == 0:
				overhang_dust += births
		if race.completed==race.LAPS or (race.completed>lap_before and sand>0 and land_tick>0):
			break
	print("Mounted laps %d  %.3fs  cornering ticks %d  bumps %d  sand ticks %d" % [race.completed,race.clock,turns,impacts,sand])
	print("Tread rays %d  misses %d  gap min/mean/max %.6f / %.6f / %.6f  worst %s" % [probes, misses, min_gap, sum_gap/maxi(1,probes), max_gap, worst])
	print("Peak hub-to-patch radius error %.6f  peak post-landing tread error %.6f" % [max_patch, max_rebound])
	print("Flight %d through %d  apex %.3f  dust births %d  rut anchors %d  first five landing ticks %d particles" % [takeoff, land_tick-1, max_lift, air_births, air_ruts, landed_dust])
	print("Ramp overhangs  front %d rear %d tire samples  rear dust before support %d" % [front_overhang, rear_overhang, overhang_dust])
	_check(race.completed >= 1 and turns > 10 and impacts > 0 and sand > 10, "Missing lap, corner, bump or sand coverage")
	_check(probes > 1000 and misses == 0, "Missing ground under a mounted tire")
	_check(min_gap > -0.018 and max_gap < 0.012 and max_patch < 0.01, "Tire envelope detached from the tread or contact patch")
	_check(fly_ticks > 5 and max_lift > 1.0 and land_tick > takeoff and rebound > 40, "Missing jump, landing or recovery coverage")
	_check(max_rebound < 0.018, "A wheel lost contact during landing recovery")
	_check(air_births == 0 and air_ruts == 0, "Airborne kart emitted dust or left a connected tire trail")
	_check(overhang_dust == 0, "Rear tires threw dirt before settling on the landing strip")
	_check(landed_dust > 0 and active_ruts > 100, "Grounded tire effects were not exercised")
	_merge()
	for message in failures:
		printerr("FAIL  ", message)
	quit(0 if failures.is_empty() else 1)

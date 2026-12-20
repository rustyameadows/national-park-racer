extends SceneTree
# Read all hero rigs in the same part order used in web/overlay/web_scene.gd.
# The release uses driver-global part and morph indices in otherwise local files.
const Racer = preload("res://maple.gd")

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [1, 2]:
		printerr("Supply the path to cast-poses.json after --")
		quit(2)
		return
	var drivers: Array = []
	var portraits: Array = []
	for id in 12:
		seed(2026)
		var driver := Racer.new()
		root.add_child(driver)
		driver.build(true, id, true)
		# Grid idle, after the opening glance. Pip blinks at 1.888 s.
		var time := 1.70 if id == 3 else 1.85
		driver.pose(time, 0.0, 0.0)
		var poses: Array = []
		var weights: Array = []
		walk(driver, poses, weights)
		drivers.append({"version": 1, "driver": id, "time": time, "poses": poses, "weights": weights})
		print(Racer.NAMES[id], ": ", poses.size(), " parts, ", weights.size(), " morph weights")
		if args.size() == 2:
			# Match model_studio.gd's still portrait and exact cockpit visibility.
			var glance: float = [.104,-.092,.026,.252,-.077,.108,-.091,.128,.147,-.044,-.052,.081][id]
			driver.acting.reset()
			driver.pose(87./60., 0., 0.)
			driver._head.rotation.y -= glance
			driver._head.rotation.x -= .027
			driver._artist.emote(.0,-glance,.029,.048,.0,.0)
			var rest: Array = []
			var face: Array = []
			walk(driver,rest,face)
			driver._driver.visible = false
			for arm in driver._arms:
				arm.visible = false
			var cockpit: Array = []
			walk(driver,cockpit,[])
			var hidden: Array = []
			for i in cockpit.size():
				if cockpit[i].is_empty():
					hidden.append(i)
			portraits.append({"id":id, "poses":rest, "weights":face, "hidden":hidden})
		driver.free()
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		printerr("Could not write driver poses")
		quit(1)
		return
	file.store_string(JSON.stringify({"version": 1, "drivers": drivers}, "", true, true) + "\n")
	file.close()
	if args.size() == 2:
		var studio := FileAccess.open(args[1], FileAccess.WRITE)
		if studio == null:
			quit(1)
			return
		studio.store_string(JSON.stringify(portraits, "", true, true) + "\n")
		studio.close()
	quit()

func walk(node: Node, poses: Array, weights: Array) -> void:
	if node is MeshInstance3D and node.mesh:
		var t: Transform3D = node.global_transform
		var x := t.basis.x
		var y := t.basis.y
		var z := t.basis.z
		var p := t.origin
		poses.append([x.x,y.x,z.x,p.x, x.y,y.y,z.y,p.y, x.z,y.z,z.z,p.z] if node.is_visible_in_tree() else [])
		for i in node.mesh.get_blend_shape_count():
			weights.append(node.get_blend_shape_value(i))
	for child in node.get_children():
		walk(child, poses, weights)

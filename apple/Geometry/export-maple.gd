extends SceneTree
# Capture the same depth-first traversal and body-relative transforms as
# web/overlay/web_scene.gd. In the release cast, all vertices are part-local.
# Run with the project root as --path and the JSON destination after --.
var poses: Array = []
var weights: Array = []

func _initialize() -> void:
	call_deferred("capture")

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Supply the path to maple-pose.json after --")
		quit(2)
		return
	seed(2026)
	var driver = load("res://maple.gd").new()
	root.add_child(driver)
	driver.build(true, 0, true)
	# After the opening glance, before the 2.016 s blink. Keep the wheels at rest.
	driver.pose(1.85, 0.0, 0.0)
	walk(driver)
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null or poses.is_empty():
		printerr("Could not export Maple's rest pose")
		quit(1)
		return
	file.store_string(JSON.stringify({"version": 1, "driver": 0, "time": 1.85, "poses": poses, "weights": weights}, "", true, true) + "\n")
	file.close()
	print("Maple: ", poses.size(), " parts, ", weights.size(), " morph weights")
	quit()

func walk(node: Node) -> void:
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
		walk(child)

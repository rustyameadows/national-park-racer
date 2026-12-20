extends SceneTree
## Bind the actual cast buffers without a running simulation. Keep the same
## mesh traversal order as extract.gd and web_scene.gd. A driver is the root.
const Kart := preload("res://maple.gd")

func _initialize() -> void:
	call_deferred("build")

func pose(t: Transform3D) -> Array:
	var b := t.basis
	var p := t.origin
	return [b.x.x,b.y.x,b.z.x,p.x, b.x.y,b.y.y,b.z.y,p.y, b.x.z,b.y.z,b.z.z,p.z]

func joint(n: Node3D, root_car: Node3D, indices: Dictionary, joints: Array) -> int:
	if indices.has(n):
		return indices[n]
	var parent_id := -1
	if n != root_car:
		parent_id = joint(n.get_parent_node_3d(),root_car,indices,joints)
	var label := String(n.name)
	if label.begins_with("@"):
		label = n.get_class()+"_"+str(n.get_index())
	var index := joints.size()
	joints.append({"parent":parent_id,"label":label,"local":pose(n.transform)})
	indices[n] = index
	return index

func build() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		push_error("Pass the rig output path")
		quit(1)
		return
	seed(2026)
	var drivers := []
	var actor := 0
	var cursor := 0
	for who in Kart.NAMES.size():
		var car := Kart.new()
		root.add_child(car)
		car.build(true,who,true)
		var parts := []
		var joints := []
		var ids := {}
		var start := actor
		var weight_start := cursor
		var weights := []
		for mesh:MeshInstance3D in car.find_children("*","MeshInstance3D",true,false):
			var j := joint(mesh,car,ids,joints)
			var channels := []
			var first := cursor
			for i in mesh.get_blend_shape_count():
				channels.append(String(mesh.mesh.get_blend_shape_name(i)))
				weights.append(mesh.get_blend_shape_value(i))
				cursor += 1
			var part := {"actor":actor,"joint":j,"visible":mesh.is_visible_in_tree(),
					"matrix":pose(mesh.global_transform)}
			if channels:
				part["firstWeight"] = first
				part["channels"] = channels
			parts.append(part)
			actor += 1
		drivers.append({"id":who,"name":Kart.NAMES[who],"start":start,"parts":parts,
				"joints":joints,"weightStart":weight_start,"weights":weights})
		car.free()
	var asset := {"version":1,"actors":actor,"weights":cursor,"drivers":drivers}
	var file := FileAccess.open(args[0],FileAccess.WRITE)
	if not file:
		push_error("Cannot write rig data")
		quit(1)
		return
	file.store_string(JSON.stringify(asset,"\t",true,true)+"\n")
	file.close()
	print("Initial driver transforms ",actor,"  Shape weights ",cursor)
	quit()

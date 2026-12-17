extends SceneTree
var distant:=false
var car: Node3D
var sink:FileAccess
var tris:=0
func _init():
	call_deferred("go")
func go():
	for view in ["raw","far"]:
		distant=view=="far"
		bake(view)
	quit()
func bake(view:String):
	for i in 12:
		car=preload("maple.gd").new()
		get_root().add_child(car)
		car.build(true,i)
		car.pose(4.15,0.,0.)
		car._body.transform=Transform3D.IDENTITY
		car._driver.transform=Transform3D(Basis.IDENTITY,car.DRIVER_SEAT)
		car._head.rotation=Vector3.ZERO
		car._head.position=Vector3(0,car.Cast.HEAD_Y[i]-car.DRIVER_SEAT.y,-.095)
		for t in car._rollers:t.rotation=Vector3.ZERO
		sink=FileAccess.open("../"+view+"/"+str(i)+".raw",FileAccess.WRITE)
		tris=0
		gather(car,0,car)
		print(i," ",tris," t ",Time.get_ticks_msec())
		sink.close()
		car.free()
func gather(node: Node3D,group:int,origin:Node3D):
	if not node.visible:return
	if node==car._driver:
		group=1
		origin=node
	if node==car._head:
		group=2
		origin=node
	if node in car._rollers:
		group=3+car._rollers.find(node)
		origin=node
	if node is MeshInstance3D:
		var tr:=(car if distant else origin).global_transform.affine_inverse()*node.global_transform
		var mesh:Mesh=node.mesh
		for idx in mesh.get_surface_count():
			var m:Material=node.get_active_material(idx)
			if not m:continue
			var surface=m.get_shader_parameter("surface") if m is ShaderMaterial else 0
			var a:=mesh.surface_get_arrays(idx)
			if not a[0] or not a[1] or not a[3] or not a[12]:
				print("skipped",node)
				continue
			sink.store_32(group)
			sink.store_32(int(surface) if surface!=null else 0)
			sink.store_32(a[0].size())
			sink.store_32(a[12].size())
			sink.store_buffer((tr*a[0]).to_byte_array())
			var ref:=Transform3D(tr.basis.inverse().transposed(),Vector3.ZERO)
			sink.store_buffer((ref*a[1]).to_byte_array())
			sink.store_buffer(a[3].to_byte_array())
			sink.store_buffer(a[12].to_byte_array())
			tris+=a[12].size()/3
	for ch in node.get_children():
		if ch is Node3D:gather(ch,group,origin)

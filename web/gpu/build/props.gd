extends SceneTree
func _init():
	var dir=OS.get_cmdline_user_args()[0]
	var pickup=load("res://pickups.gd").new()
	var badge=load("res://trail_badges.gd").image(7)
	badge.clear_mipmaps()
	badge.convert(Image.FORMAT_RGBA8)
	print("pin ",badge.get_size())
	badge.save_png(dir+"/badge.png")
	var ff=FileAccess.open(dir+"/pin.bin",FileAccess.WRITE)
	var arrays=pickup._coin().surface_get_arrays(0)
	for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
		var vals=arrays[k]
		if vals==null:
			ff.store_32(0)
			continue
		print("data ",k," ",vals.size())
		ff.store_32(vals.size())
		ff.store_buffer(vals.to_byte_array())
	ff.close()
	pickup.free()
	quit()

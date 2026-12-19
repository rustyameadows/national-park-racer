extends SceneTree
func _init():
	var tex=load("res://atlas/grove_foliage.gd").new().texture()
	var image=tex.get_image()
	image.clear_mipmaps()
	image.convert(Image.FORMAT_RGBA8)
	print("dimensions ",image.get_width(),",",image.get_height())
	FileAccess.open(OS.get_cmdline_user_args()[0],FileAccess.WRITE).store_buffer(image.get_data())
	quit()

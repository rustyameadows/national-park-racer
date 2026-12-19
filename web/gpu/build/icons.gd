extends SceneTree
func _init():
	var atlas=Image.create(256*8,256,false,Image.FORMAT_RGBA8)
	for i in 8:
		var pic=load("res://trail_badges.gd").image(i)
		pic.clear_mipmaps()
		pic.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(pic,Rect2i(0,0,256,256),Vector2i(i*256,0))
	quit(atlas.save_png(OS.get_cmdline_user_args()[0]))

extends SceneTree
## Render the same artwork as the field journal into a 3 x 3 CSS sprite.
## godot --path . --script web/patch_sheet.gd -- /absolute/path/to/patches.png
class Sheet extends Control:
	var art:=preload("res://explore/field_patches.gd").new()
	func _draw()->void:
		art.u=self
		for j in 3:
			for i in 3:art.patch(Vector2(64.+i*128.,62.+j*128.),59.,["JOTR","OLYM","YOSE"][j],i)

func _init()->void:
	call_deferred("capture")

func capture()->void:
	var layer:=SubViewport.new()
	layer.size=Vector2i(384,384)
	layer.disable_3d=true
	layer.transparent_bg=true
	root.add_child(layer)
	var art:=Sheet.new()
	layer.add_child(art)
	art.size=layer.size
	layer.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var path:=OS.get_cmdline_user_args()[0]
	var err:=layer.get_texture().get_image().save_png(path)
	print("Patch sheet ",path," ",error_string(err))
	quit(int(err!=OK))

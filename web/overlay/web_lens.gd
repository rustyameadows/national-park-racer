extends RefCounted
## The native look uses HDR glow. Capture bright practical lights and sky
## into a separate quarter-width texture on WebGL, without filtering the HUD.
static func resolve(host:Node,source:SubViewport,lens:ShaderMaterial,explore:bool,side:=-1)->void:
	var highlights:=SubViewport.new()
	highlights.size=source.size/4
	highlights.disable_3d=true
	highlights.gui_disable_input=true
	highlights.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	host.add_child(highlights)
	# No stretch filter over the HUD. Reallocate both render targets when
	# the browser changes the canvas drawing buffer (e.g. full screen).
	var viewport:=host.get_viewport()
	if side<0:
		viewport.size_changed.connect(func():source.size=Vector2i(viewport.get_visible_rect().size))
	source.size_changed.connect(func():
		highlights.size=source.size/4
	)
	var bright:=TextureRect.new()
	bright.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bright.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	bright.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bright.texture=source.get_texture()
	var pick:=ShaderMaterial.new()
	pick.shader=preload("res://web_highlights.gdshader")
	bright.material=pick
	highlights.add_child(bright)
	var finish:=TextureRect.new()
	finish.mouse_filter=Control.MOUSE_FILTER_IGNORE
	finish.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	finish.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	finish.texture=source.get_texture()
	lens.shader=preload("res://speed.gdshader")
	lens.set_shader_parameter("lights",highlights.get_texture())
	lens.set_shader_parameter("exploring",explore)
	finish.material=lens
	host.add_child(finish)
	if side>=0:
		finish.anchor_left=.5*side
		finish.anchor_right=.5*(side+1)

extends RefCounted
## One course, one field of karts and two half-width render targets. Effects
## which face the lens (pickup cards, sparks) need their own visibility layers.
const Chase:=preload("chase.gd")
const Race:=preload("race.gd")
const FX:=[1<<15,1<<16]
const CARS:=[1<<17,1<<18]
const CPU:=1<<19
var other:=Chase.new()
var motor:=preload("music.gd").new()
var frames:Array[SubViewport]=[]
var right_head:SpotLight3D
var right_amber:SpotLight3D
var second_powers:Node3D
var second_pins:Node3D
var character:=0

func configure(host:Node,who:int,first_pad:int,second_pad:int)->void:
	character=who
	host.controls.bind_device(first_pad)
	other.controls.bind_device(second_pad)
	other.auto_gas=host.get_tree().get_meta("partner_gas",false)
	other.camera.near=.23
	other.camera.far=66500.
	for side in 2:
		var view:Chase=host.chase if side==0 else other
		var frame:=SubViewport.new()
		frame.name="RaceLeft" if side==0 else "RaceRight"
		frame.msaa_3d=host.get_viewport().msaa_3d if not host.get_tree().get_meta("lite",false) else Viewport.MSAA_DISABLED
		frame.gui_disable_input=true
		frame.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		host.add_child(frame)
		frame.add_child(view.camera)
		view.camera.make_current()
		frames.append(frame)
	_resize(host.get_viewport())
	host.get_viewport().size_changed.connect(_resize.bind(host.get_viewport()))

func _resize(viewport:Viewport)->void:
	var extent:=Vector2i(viewport.get_visible_rect().size)
	if extent.x<4 or extent.y<2:return
	var half:=extent.x>>1
	frames[0].size=Vector2i(half,extent.y)
	frames[1].size=Vector2i(extent.x-half,extent.y)

func display(host:Node,side:int)->void:
	var rect:=TextureRect.new()
	rect.mouse_filter=Control.MOUSE_FILTER_IGNORE
	rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	rect.texture=frames[side].get_texture()
	host.add_child(rect)
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.anchor_left=.5*side
	rect.anchor_right=.5*(side+1)

func reset(r:Race)->void:
	r.add_player(character)
	other.slot=r.partner.slot
	other.reset(r)

static func layer(node:Node,mask:int)->void:
	if node is GeometryInstance3D:node.layers=mask
	for child in node.get_children():layer(child,mask)

func build(host:Node)->void:
	host.music.motion_gain=.65
	motor.motion_gain=.65
	motor.motor_only=true
	host.music.add_child(motor)
	if not host.capturing:motor.build()
	other.camera.environment=host.camera.environment
	right_head=host.head.duplicate()
	right_amber=host.amber.duplicate()
	host.world.add_child(right_head)
	host.world.add_child(right_amber)
	second_powers=preload("powers.gd").new()
	host.world.add_child(second_powers)
	second_powers.build()
	host.powers.view_slot=0
	second_powers.view_slot=other.slot
	second_pins=preload("pickups.gd").new()
	host.world.add_child(second_pins)
	second_pins.build()
	for i in host.race.DRIVERS:
		layer(host.field[i],CARS[0] if not i else CARS[1] if i==other.slot else CPU)
	layer(host.powers,FX[0])
	layer(second_powers,FX[1])
	for side in 2:
		var view:Chase=host.chase if side==0 else other
		layer(view.camera,FX[side])
		var pins:Node=host.pickups if side==0 else second_pins
		pins.view_slot=view.slot
		pins.visibility_layer=FX[side]
		layer(pins,FX[side])
	relight(host)

func relight(host:Node)->void:
	if not right_head:return
	right_head.visible=host.head.visible
	right_head.light_energy=host.head.light_energy
	right_amber.visible=host.amber.visible
	right_amber.light_energy=host.amber.light_energy
	if other.lens.shader:other.lens.set_shader_parameter("evening",host.night)

func near(r:Race,index:int)->bool:
	var d:=fposmod(r.meters[index]-r.meters[other.slot]+r.total*.5,r.total)-r.total*.5
	return absf(d)<155. or r.branch[index]!=r.branch[other.slot] and absf(d)<260.

func pose(host:Node)->void:
	var r:Race=host.race
	other.render(r,host.gear,false,right_head,right_amber)
	# Keep both spotlights when the drivers separate. The glow from shared
	# power effects needs only one light per source in close quarters.
	second_powers.pose(r.time,host.field,other.camera)
	if other.camera.position.distance_squared_to(host.camera.position)<625.:
		for lamp in second_powers.lamps:lamp.visible=false
	second_pins.pose(r.time,host.field,other.camera)
	for side in 2:
		var view:Chase=host.chase if side==0 else other
		var seat:=r.player(view.slot)
		var rival:=r.partner if side==0 else r.lead
		var mask:int=1|CARS[side]
		if seat.finish_rank:
			view.portrait(r,host.field[view.slot],r.time-r.finish_at[view.slot]+host.encore)
		else:
			mask|=CPU|FX[side]
			if not rival.finish_rank:mask|=CARS[1-side]
		view.camera.cull_mask=mask

extends Node3D
## PARKBOUND • Boulder Nightshift. Same controller, course and fixed simulation tick
## for interactive play, auto drive and the frame-by-frame capture.
const FPS:=60
const Trip=preload("trip.gd")
const Weather=preload("forecast.gd")
const Basin=preload("lighting/basin.gd")
var basin:Basin
var forecast:=Weather.new()
var code:="JOTR"
var trail:RefCounted
var visit:Node
var driver:=0
var difficulty:=1
var rear_grid:=false
const Chase:=preload("chase.gd")
const Split:=preload("split_view.gd")
var chase:=Chase.new()
var split:Split
var auto_gas:bool:
	get:return chase.auto_gas
	set(value):chase.auto_gas=value
var encore:=.0
const Controls=preload("kart_controls.gd")
var controls:=chase.controls
var pad:int:
	get:return controls.pad
var orbit:=chase.orbit
var mouse_look:=false
var mouse_at:=Vector2.ZERO
var haptics:=true
var rescue_fx:=preload("rescue_fx.gd").new()
var weather:=0
var bryce:=false
var regional:=false
var muted_at_start:=false
var canyon:Node3D
var pickups:=preload("pickups.gd").new()
var route:RefCounted=preload("route.gd").new()
var race:=preload("race.gd").new(route)
var camera:=chase.camera
var world:Node3D
var wind:Node3D
var field:Array[Node3D]=[]
var crafted:=true
var dust:Node3D
var daylight:DirectionalLight3D
var route_props:Node3D
var powers:Node3D
var ruts:=preload("ruts.gd").new()
var gear:Array[RefCounted]=[]
var cam_close:=false
var cam_low:bool:
	get:return chase.cam_low
	set(value):chase.cam_low=value
var attention:=.0
var chaser:=true
var bodies:=PackedVector4Array()
var directions:=PackedVector4Array()
var music:=preload("music.gd").new()
var hud:=preload("hud.gd").new()
var capturing:=false
var waiting:=false
var paused:=false
var map_open:=false
var hud_before_map:=true
var closing:=false
var carry:=0.
var surge:float:
	get:return chase.surge
	set(value):chase.surge=value
var once:=false
var silent:=false
var touring:=true
var lens:=chase.lens

var night:=false
var head:=SpotLight3D.new()
var amber:=SpotLight3D.new()
var fill:DirectionalLight3D
var skyart:ShaderMaterial
var horizon:Node3D

func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	capturing="capture" in args or "angles" in args or "shots" in args or "test" in args or "still" in args
	once="once" in args
	touring="tour" in args or get_tree().get_meta("autodrive",false)
	cam_low="low" in args
	cam_close="close" in args
	bryce=get_tree().get_meta("bryce","bryce" in args)
	var requested:=str(args[args.find("park")+1]) if "park" in args else ("BRCA" if bryce else "JOTR")
	code=Trip.STOPS[Trip.index(get_tree().get_meta("code",requested))].code
	driver=get_tree().get_meta("driver",posmod(int(args[args.find("driver")+1]),12) if "driver" in args else 0)
	weather=get_tree().get_meta("weather",posmod(int(args[args.find("weather")+1]),4) if "weather" in args else 0)
	bryce=code=="BRCA"
	regional=not code in ["BRCA","JOTR"]
	if code!="JOTR":
		route=preload("bryce/route.gd").new() if bryce else preload("atlas/route.gd").new(code)
		race=preload("race.gd").new(route)
	difficulty=clampi(get_tree().get_meta("difficulty",int(args[args.find("level")+1]) if "level" in args else 1),0,2)
	race.difficulty=difficulty
	race.pilots.driver=driver
	haptics=get_tree().get_meta("rumble",true)
	night=get_tree().get_meta("night","night" in args)
	race.items.enabled=get_tree().get_meta("items",not "plain" in args)
	race.set_boosts(get_tree().get_meta("boosts",not "driving" in args))
	race.alternate="alt" in args or night
	_prepare_view(args)
	camera.near=.23
	camera.far=66500.
	# The visitor follows the original trail in metres, independent of the race.
	if (get_tree().get_meta("explore",false) or "explore" in args) and code in ["JOTR","OLYM","YOSE"]:
		trail=preload("explore/trail.gd").new(code,route)
		camera.near=.065
		_build()
		visit=preload("explore/visit.gd").new()
		add_child(visit)
		visit.start(self)
		set_process(false)
		set_process_unhandled_input(false)
		set_process_unhandled_key_input(false)
		get_tree().auto_accept_quit=false
		print("PARKBOUND Explore ",code," • ",trail.length," m")
		return
	_build()
	if not split:
		var finish:=ColorRect.new()
		finish.mouse_filter=Control.MOUSE_FILTER_IGNORE
		finish.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lens.shader=preload("speed.gdshader")
		finish.material=lens
		add_child(finish)
	if split:
		hud.free()
		hud=preload("split_hud.gd").new()
	add_child(hud)
	hud.build(self)
	hud.visible=not "clean" in args
	add_child(music)
	waiting=not (split or capturing or "tour" in args or once or get_tree().has_meta("autodrive"))
	rear_grid=get_tree().get_meta("rear_grid","rear-grid" in args)
	auto_gas=get_tree().get_meta("auto_gas","auto-gas" in args)
	if rear_grid:race.back_row()
	if split:
		split.reset(race)
		split.build(self)
	race.automatic=get_tree().get_meta("autodrive",not waiting and not split)
	silent=AudioServer.is_bus_mute(0)
	controls.using_pad=not Input.get_connected_joypads().is_empty()
	_release_controls()
	_arm_grid()
	_reset_carriers()
	_move()
	print("PARKBOUND Relay • ",snapped(route.length/route.scale_m,.1)," m • built in ",Time.get_ticks_msec()," ms")
	if "grid" in args:
		waiting=true
	if capturing:
		await _film(args)
	else:
		get_tree().auto_accept_quit=false
		if not waiting:music.build()

func _prepare_view(args:PackedStringArray)->void:
	var tree:=get_tree()
	var who:=int(tree.get_meta("split_driver",-1))
	if "duo" in args and args.find("duo")+1<args.size():who=int(args[args.find("duo")+1])
	if tree.get_meta("explore",false) or "explore" in args:who=-1
	if who>=0 and who<race.DRIVERS and who!=driver:
		var first:=int(tree.get_meta("pad_left",0))
		var second:=int(tree.get_meta("pad_right",1))
		if first!=second:
			split=Split.new()
			split.configure(self,who,first,second)
			for side in 2:split.display(self,side)
			return
	add_child(camera)

func _film(args:PackedStringArray)->void:
	var folder:=ProjectSettings.globalize_path("user://chase/" if "chase" in args else "user://frames/")
	if "park" in args:folder+=code+"/"
	DirAccess.make_dir_recursive_absolute(folder)
	var raw:FileAccess
	if "raw" in args:raw=FileAccess.open(folder+"lap.rgb",FileAccess.WRITE)
	var table:=FileAccess.open(folder+"lap.csv",FileAccess.WRITE)
	var sections:=FileAccess.open(folder+"sections.csv",FileAccess.WRITE)
	table.store_line("frame,speed,drift,boost,skid,loose,air,hit,near_left,near_right,closing,brake,cues,water,wash,damp,frost,bank_depth,out_time")
	sections.store_line("frame,section,meters")
	var stop:=-1
	if "still" in args:stop=int(args[args.find("still")+1])
	for j in 3:
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
	var i:=-1
	var poslog:=FileAccess.open(folder+"lapdist.csv",FileAccess.WRITE)
	poslog.store_line("frame,d")
	var previous:=-1
	var end:=int(args[args.find("end")+1]) if "end" in args else 17800
	var start_from:=int(args[args.find("from")+1]) if "from" in args else 0
	var shots:=PackedInt32Array()
	if "shots" in args:
		for n in args[args.find("shots")+1].split(","):shots.append(int(n))
	while i<end:
		i+=1
		_step()
		poslog.store_line("%d,%.5f"%[i,race.meters[0]])
		table.store_line("%d,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%s,%.4f,%.4f,%.4f,%.4f,%.4f,%.4f"%[i,race.speed[0],race.drift,surge,race.skid[0],race.loose[0],gear[0].air,race.hit[0],race.near_left,race.near_right,race.closing,race.brake[0]," ".join(race.events),race.water[0],race.wash[0],race.damp,race.frost,race.bank_depth[0],race.out_time[0]])
		if previous!=race.section:
			previous=race.section
			sections.store_line("%d,%s,%.1f"%[i,route.TITLES[previous],race.meters[0]])
			print("PARKBOUND ",route.TITLES[previous]," ",i)
		if race.completed==1 and end==17800:end=i+108
		if i<start_from:continue
		if not shots.is_empty() and not shots.has(i):continue
		if stop>=0 and i!=stop:continue
		if "angles" in args and i not in [0,300,500,631,723,751,778,819,855,913,945,958,1050,1420,1640,1780,2540,2680,3770,4330,4420,4480,4560,4650,4700,5850,6290,7433]:continue
		if "test" in args and (i%150!=0 and not i in [290,500,610,782,948,1104,1284,1590,1728,1735,1960,2000,2056,2415,2624,2656,2678,2699,2718,2735,2745,2759,2773,2786,2804,2817,2833,2880,2915,2960,3297,3672]):continue
		await get_tree().process_frame
		_move()
		await RenderingServer.frame_post_draw
		var image:=get_viewport().get_texture().get_image()
		var err:=OK
		if raw:
			image.convert(Image.FORMAT_RGB8)
			raw.store_buffer(image.get_data())
			err=raw.get_error()
		else:err=image.save_png(folder+"H%04d.png"%i)
		if err!=OK:
			push_error("Cannot save to "+folder)
			get_tree().quit(1)
			return
		if i%600==0:print("Frame ",i," at ",Time.get_ticks_msec(),"ms")
		if stop>=0 or (not shots.is_empty() and i>=shots[-1]):break
	if raw:raw.close()
	poslog.close()
	table.close()
	sections.close()
	print("PARKBOUND Saved ",i+1," ticks. Laps ",race.laps," • Sand ",race.sand_count," jump ",race.jump_count)
	get_tree().call_deferred("quit")

func _step()->void:
	chase.sample(race,race.lead)
	if not controls.look.is_zero_approx() or controls.rear:touring=false
	if split:split.other.sample(race,race.partner)
	var p:=race.lead
	race.advance(p.pedal,p.steer,p.hop,p.burst,p.action,p.reverse)
	chase.accelerate(race)
	if split:split.other.accelerate(race)
	_motion_tick()
	if not capturing:
		for id in race.events:music.cue(id)
		if split:
			for id in race.partner.cues:
				if not race.events.has(id):music.cue(id)
		if haptics:
			chase.rumble(race,gear)
			if split:split.other.rumble(race,gear)

func _silence_pad()->void:
	chase.silence()
	if split:split.other.silence()

func _hold_audio(on:bool)->void:
	music.hold(on)
	if split:split.motor.hold(on)

func _process(delta:float)->void:
	if closing or capturing or waiting or paused or map_open:return
	if race.finished():
		# The standings freeze on the stripe. Finish the acting on a
		# separate clock without advancing laps, items, smoke or collisions.
		if encore<3.7:
			encore+=minf(delta,.1)
			for i in race.DRIVERS:
				var performer:=field[i]
				if not performer.visible or not is_finite(race.finish_at[i]):continue
				var chassis:=gear[i]
				performer.ride(race.time+encore,chassis.odo,race.wheel[i],chassis.spring.x,chassis.spring.y,chassis.spring.z,.0,.0,.0,.0,chassis.grime,chassis.stroke,chassis.spins)
			if split:
				split.pose(self)
				hud.queue_redraw()
			else:_finish_photo(encore)
		return
	carry+=minf(delta,.12)
	while carry>=race.H and not race.finished():
		_step()
		carry-=race.H
	_move()
	music.follow(race,0,gear[0].air,chase.surge)
	if split:
		var right:=split.other
		split.motor.follow(race,right.slot,gear[right.slot].air,right.surge)
	if race.finished() and once:
		print("PARKBOUND finish ",code," ",race.laps," pickups ",race.items.pickups," effects ",race.items.effects," boosts ",race.items.boosts," tags ",race.items.total_tags," blocks ",race.items.total_blocks," wakes ",race.items.total_wakes)
		_finish()

# Freeze the official result and cut to a portrait beside the time card.
# The camera sits toward the road center to avoid railings and spectators.
func _finish_photo(elapsed:float)->void:
	var car:=field[0]
	var s:float=-1. if race.lane[0]>.0 else 1.
	var road:Basis=route.facing(race.meters[0],race.branch[0])
	var dolly:=smoothstep(.0,3.,elapsed)
	var angle:=s*(.48-.21*dolly)
	var axis:Vector3=road*Vector3(sin(angle),0.,-cos(angle))
	var eye:=car.global_position+Vector3.UP*1.06
	var distance:=4.61-.36*dolly
	camera.position=eye+axis*distance+Vector3.UP*(.39+.25*dolly)
	camera.look_at(eye)
	var ratio:=get_viewport().get_visible_rect().size.aspect()
	camera.fov=rad_to_deg(2.*atan(1.76/distance*maxf(1.,1.63/ratio)))
	# Shift the frustum so the result panel leaves the whole kart visible.
	camera.h_offset=-1.32*minf(1.41,maxf(1.,ratio/1.74))
	for i in range(1,field.size()):
		var delta_pos:=field[i].global_position-car.global_position
		if delta_pos.dot(axis)>.12 and delta_pos.length()<distance+1.42:field[i].visible=false

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and not capturing and not trail:_finish()
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and not trail and not capturing:
		_release_controls()
		if not OS.has_feature("web") and is_node_ready() and not paused:_pause()

func _finish()->void:
	if closing:return
	closing=true
	_silence_pad()
	music.stop()
	if split:split.motor.stop()
	var deadline:=Time.get_ticks_msec()+130
	while Time.get_ticks_msec()<deadline:
		await get_tree().process_frame
	get_tree().quit()

func _begin(auto:bool)->void:
	if map_open:_toggle_map()
	waiting=false
	paused=false
	carry=0.
	surge=0.
	var powered:=race.items.enabled
	var charged:=race.items.boosts_enabled
	race=preload("race.gd").new(route)
	if rear_grid:race.back_row()
	race.items.enabled=powered
	race.set_boosts(charged)
	race.difficulty=difficulty
	race.pilots.driver=driver
	if split:split.reset(race)
	_release_controls()
	_arm_grid()
	_time_of_day()
	race.automatic=auto
	race.alternate=night
	_reset_carriers()
	music.build()
	_hold_audio(false)
	_move()

func _select_park()->void:
	if closing:return
	closing=true
	_silence_pad()
	get_tree().set_meta("code",code)
	get_tree().set_meta("driver",driver)
	get_tree().set_meta("night",night)
	get_tree().set_meta("weather",weather)
	get_tree().set_meta("items",race.items.enabled)
	get_tree().set_meta("boosts",race.items.boosts_enabled)
	get_tree().set_meta("difficulty",difficulty)
	get_tree().set_meta("selecting",true)
	music.stop()
	if split:split.motor.stop()
	get_tree().change_scene_to_file("res://menu.tscn")

func _arm_grid()->void:
	controls.arm_grid()
	if split:split.other.controls.arm_grid()

func _release_controls()->void:
	if race:
		race.lead.release()
		if race.partner:race.partner.release()
	if split:split.other.controls.release()
	controls.release()
	mouse_look=false
	_silence_pad()

func _center_camera(view:Chase=chase)->void:
	view.controls.reset_look()
	mouse_look=false
	view.orbit.reset(.0,true,false)

func _toggle_map()->void:
	if waiting or paused or race.finished():return
	_release_controls()
	map_open=not map_open
	if map_open:
		hud_before_map=hud.visible
		hud.visible=true
	else:hud.visible=hud_before_map
	_hold_audio(map_open)
	hud.queue_redraw()

func _pause()->void:
	if waiting or race.finished():return
	if map_open:_toggle_map()
	_release_controls()
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parkMenu()",true)
		return
	paused=not paused
	_hold_audio(paused)

func _split_input(event:InputEvent)->void:
	var view:=chase if controls.accepts(event.device) else split.other
	var button:=view.controls.observe(event)
	if not event is InputEventJoypadButton or not event.pressed or button<0:return
	if map_open:
		if button in [JOY_BUTTON_BACK,JOY_BUTTON_B]:_toggle_map()
		elif button==JOY_BUTTON_START:_pause()
		return
	if race.finished():
		if encore<.8:return
		if button in [JOY_BUTTON_A,JOY_BUTTON_START]:_begin(false)
		elif button==JOY_BUTTON_B:_select_park()
		return
	if button==JOY_BUTTON_START:
		_pause()
		return
	if paused or race.player(view.slot).finish_rank:return
	match button:
		JOY_BUTTON_BACK:_toggle_map()
		JOY_BUTTON_RIGHT_STICK:_center_camera(view)
		JOY_BUTTON_DPAD_UP:view.cam_low=not view.cam_low
		JOY_BUTTON_DPAD_DOWN:
			var seat:=race.player(view.slot)
			seat.automatic=not seat.automatic
		JOY_BUTTON_Y:view.controls.queue(Controls.FAST)
		JOY_BUTTON_LEFT_SHOULDER:view.controls.queue(Controls.ACTION)
		JOY_BUTTON_RIGHT_SHOULDER:view.controls.queue(Controls.SLIDE)

func _unhandled_input(event:InputEvent)->void:
	if capturing or closing:return
	if split and (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		_split_input(event)
		return
	var button:=controls.observe(event)
	var finished:=race.finished()
	if map_open:
		if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:_toggle_map()
		if event is InputEventJoypadButton and event.pressed:
			if button in [JOY_BUTTON_BACK,JOY_BUTTON_B]:_toggle_map()
			elif button==JOY_BUTTON_START:_pause()
		return
	if event is InputEventMouse and not waiting and not paused and not finished:
		var view:=split.other if split and split.other.controls.binding==Controls.KEYBOARD else chase
		if event is InputEventMouseButton:
			if event.pressed and event.button_index==MOUSE_BUTTON_LEFT and hud.hit_map(event.position):
				_toggle_map()
				return
			if event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				mouse_look=event.pressed
				mouse_at=event.position
			if event.pressed and event.button_index==MOUSE_BUTTON_MIDDLE:_center_camera(view)
		elif event is InputEventMouseMotion and mouse_look:
			var delta:Vector2=(event.position-mouse_at)*.0033*1280./maxf(1.,get_viewport().get_visible_rect().size.x)
			mouse_at=event.position
			view.orbit.input(delta.x,-delta.y,.0)
			touring=false
		return
	if not event is InputEventJoypadButton or not event.pressed:return
	var proxy:=InputEventKey.new()
	proxy.pressed=true
	if waiting or paused or finished:
		match button:
			JOY_BUTTON_A,JOY_BUTTON_START:proxy.keycode=KEY_P if paused else KEY_ENTER
			JOY_BUTTON_B:proxy.keycode=KEY_B
			JOY_BUTTON_X:proxy.keycode=KEY_I
			JOY_BUTTON_Y:proxy.keycode=KEY_F2 if paused else KEY_G
			JOY_BUTTON_LEFT_STICK:proxy.keycode=KEY_U
			JOY_BUTTON_DPAD_RIGHT:proxy.keycode=KEY_T
			_:return
	else:
		match button:
			JOY_BUTTON_START:proxy.keycode=KEY_ESCAPE
			JOY_BUTTON_BACK:proxy.keycode=KEY_M
			JOY_BUTTON_RIGHT_STICK:proxy.keycode=KEY_R
			JOY_BUTTON_DPAD_UP:proxy.keycode=KEY_Z
			JOY_BUTTON_DPAD_DOWN:proxy.keycode=KEY_G
			JOY_BUTTON_Y:controls.queue(Controls.FAST)
			JOY_BUTTON_LEFT_SHOULDER:controls.queue(Controls.ACTION)
			JOY_BUTTON_RIGHT_SHOULDER:controls.queue(Controls.SLIDE)
			_:return
	if proxy.keycode!=KEY_NONE:_unhandled_key_input(proxy)

func _unhandled_key_input(event:InputEvent)->void:
	if capturing or closing or not event.is_pressed() or event.is_echo():return
	if map_open:
		if event.keycode in [KEY_M,KEY_ESCAPE,KEY_B]:_toggle_map()
		elif event.keycode==KEY_P:_pause()
		return
	var view:=split.other if split and split.other.controls.binding==Controls.KEYBOARD else chase
	var seat:=race.player(view.slot)
	if split and view.controls.binding!=Controls.KEYBOARD and event.keycode in [KEY_E,KEY_SPACE,KEY_SHIFT,KEY_W]:return
	match event.keycode:
		KEY_ESCAPE:
			if waiting or race.finished():_select_park()
			else:_pause()
		KEY_B:
			if waiting or paused or race.finished():
				_select_park()
				return
		KEY_I:
			if race.items.boosts_enabled and (waiting or paused or race.finished()):
				race.items.enabled=not race.items.enabled
				if paused:race.items.clear_board(race.time)
		KEY_F:
			weather=(weather+1)%4
			_time_of_day()
		KEY_N:
			night=not night
			race.alternate=night
			_time_of_day()
		KEY_U:
			haptics=not haptics
			get_tree().set_meta("rumble",haptics)
			_silence_pad()
		KEY_H:hud.visible=not hud.visible
		KEY_C:touring=not touring
		KEY_T:
			view.auto_gas=not view.auto_gas
			if OS.has_feature("web"):JavaScriptBridge.eval("window.parkAutoGas("+str(view.auto_gas)+","+str(view!=chase)+")",true)
			if view==chase:get_tree().set_meta("auto_gas",auto_gas)
		KEY_Z:view.cam_low=not view.cam_low
		KEY_M:_toggle_map()
		KEY_K:
			silent=not silent
			AudioServer.set_bus_mute(0,silent)
		KEY_G:
			if waiting or race.finished():_begin(true)
			else:
				seat.automatic=not seat.automatic
				_silence_pad()
		KEY_R:_center_camera(view)
		KEY_F2:_begin(false if split else race.automatic)
		KEY_E:
			if not paused:view.controls.queue(Controls.ACTION)
		KEY_SHIFT:
			if not paused:view.controls.queue(Controls.FAST)
		KEY_SPACE:
			if not paused:view.controls.queue(Controls.SLIDE)
		KEY_ENTER,KEY_W:
			if waiting or race.finished():_begin(false)
		KEY_P:_pause()
	if not closing and (paused or waiting or event.keycode in [KEY_I,KEY_F,KEY_N]):_move()

func _light(ray:Vector3,tint:Color,energy:float) -> DirectionalLight3D:
	var light:=DirectionalLight3D.new()
	world.add_child(light)
	light.look_at(ray,Vector3.UP)
	light.light_color=tint
	light.light_energy=energy
	return light


func _build() -> void:
	world = Node3D.new()
	add_child(world)
	var noise := FastNoiseLite.new()
	noise.seed=5153
	noise.frequency=.034
	noise.fractal_octaves=5
	var texture := noise.get_seamless_image(512,512)
	texture.generate_mipmaps()
	var grain := ImageTexture.create_from_image(texture)
	var env := Environment.new()
	var sky := Sky.new()
	var day := ShaderMaterial.new()
	skyart=day

	day.shader = preload("sky.gdshader")
	day.set_shader_parameter("sunrise", preload("sunrise.png"))
	day.set_shader_parameter("grain",grain)
	sky.sky_material = day
	sky.radiance_size=Sky.RADIANCE_SIZE_256
	env.background_mode = Environment.BG_SKY
	env.sky=sky
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color=Color("ffefea")
	env.ambient_light_sky_contribution=.34
	env.ambient_light_energy=.56
	env.fog_enabled=true
	env.fog_density=.00057
	env.fog_light_color=Color("a481ad")
	env.fog_sky_affect=0.
	env.fog_sun_scatter=.001
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure=.912
	env.tonemap_white=5.25
	env.ssao_enabled=true
	env.ssao_radius=1.45
	env.ssao_intensity=2.6
	env.ssao_power=1.75
	env.ssao_detail=.67
	env.ssao_light_affect=.26
	env.glow_enabled=true
	env.glow_blend_mode=Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity=.041
	env.glow_strength=1.05
	env.glow_hdr_threshold=1.46
	env.adjustment_enabled=true
	env.adjustment_saturation=1.004
	env.adjustment_contrast=1.08
	camera.environment=env
	daylight=_light(Vector3(-1.,-.49,.24),Color("ffdfb3"),2.04)
	daylight.light_specular=.65
	daylight.shadow_enabled=true
	daylight.directional_shadow_max_distance=240. if not trail else (142. if code=="OLYM" else 181.)
	daylight.directional_shadow_blend_splits=true
	daylight.shadow_bias=.018
	daylight.shadow_normal_bias=.47
	daylight.light_angular_distance=.54 if code=="JOTR" else .83
	if code=="JOTR":
		daylight.directional_shadow_split_1=.057
		daylight.directional_shadow_split_2=.152
		daylight.directional_shadow_split_3=.39
		daylight.shadow_blur=.79
	fill=_light(Vector3(.52,-.55,-.82),Color("ffd3b7"),.38)
	fill.light_specular=.45

	dust=preload("dust.gd").new()
	world.add_child(dust)
	dust.build(grain,crafted)
	world.add_child(ruts)
	ruts.build(grain)
	basin=Basin.new(code)
	if code!="JOTR":
		canyon=preload("bryce/course.gd").new() if bryce else preload("atlas/course.gd").new()
		world.add_child(canyon)
		if trail:canyon.build(route,grain,crafted,trail)
		else:canyon.build(route,grain,crafted)
		route_props=canyon.route_props
		horizon=canyon.horizon
		if regional:basin.add(canyon.land.surface)
	else:
		for resource in [preload("horizon.gd"),preload("terrain.gd"),preload("landmarks.gd"),preload("pines.gd")]:
			var landscape:Node3D=resource.new()
			world.add_child(landscape)
			if trail:landscape.build(route,grain,trail)
			else:landscape.build(route,grain)
			if "mat" in landscape and landscape.mat is ShaderMaterial:
				basin.add(landscape.mat)
				landscape.mat.set_shader_parameter("valley",basin.valley)
			if landscape.has_method("set_night"):horizon=landscape
		route_props=preload("roadside.gd").new()
		world.add_child(route_props)
		if not trail:route_props.build(route,grain,crafted)
		if not trail:
			wind=preload("wind.gd").new()
			world.add_child(wind)
			wind.build(route)
			var plants := preload("flora.gd").new()
			world.add_child(plants)
			plants.build(route,route_props.tread)
	if trail:
		# No gates, pickups, alternate lanes or simulation step in a visit.
		for attachment in [rescue_fx,pickups,hud,music]:attachment.free()
		world.add_child(head)
		world.add_child(amber)
		world.add_child(forecast)
		forecast.build(self,grain)
		_time_of_day()
		return
	for i in race.DRIVERS:
		var car := preload("maple.gd").new()
		world.add_child(car)
		var who:=(i+driver)%12
		car.build(crafted,who,split!=null and split.character==who)
		field.append(car)
		for paint:ShaderMaterial in car._mats:basin.add(paint,true)
		for fabric:ShaderMaterial in car._ribbons:basin.add(fabric,true)
	basin.track(route_props._cork)

	powers=preload("powers.gd").new()
	world.add_child(powers)
	powers.build()
	world.add_child(rescue_fx)
	rescue_fx.build()
	world.add_child(pickups)
	pickups.build()
	world.add_child(head)
	head.spot_range=46.
	head.spot_angle=32.
	head.light_specular=.68
	head.spot_angle_attenuation=1.75
	head.light_color=Color("ffdda0")
	head.light_specular=.38
	world.add_child(amber)
	amber.spot_range=11.
	amber.spot_angle=47.
	amber.spot_angle_attenuation=1.52
	amber.light_color=Color("ffca89")
	world.add_child(forecast)
	forecast.build(self,grain)
	_time_of_day()

func _time_of_day()->void:
	var e:=camera.environment
	skyart.set_shader_parameter("night",1. if night else 0.)
	if is_instance_valid(horizon) and horizon.has_method("set_night"):horizon.set_night(1. if night else 0.)
	head.light_energy=12.3 if night else 0.
	amber.light_energy=4.4 if night else .68
	e.ambient_light_sky_contribution=.26 if not night else .43
	e.ambient_light_color=Color("8595ff" if night else "c7ccff")
	e.ambient_light_energy=.318 if night else .411
	e.fog_light_color=Color("302e64" if night else "9675a5")
	e.fog_density=.00119 if night else .00102
	e.tonemap_exposure=.951 if night else .907
	e.glow_intensity=.127 if night else .061
	e.glow_hdr_threshold=.91 if night else 1.21
	daylight.look_at(Vector3(-.87,-.68,.43) if night else Vector3(.92,-.42,-.18))
	daylight.light_color=Color("91baff" if night else "ffca87")
	daylight.light_energy=.764 if night else 2.51
	fill.look_at(Vector3(.83,-.44,-.23) if night else Vector3(-.32,-.68,.72))
	fill.light_color=Color("928ae1" if night else "ffb6a2")
	fill.light_energy=.087 if night else .187
	if canyon:canyon.lighting(e,daylight,fill,night)
	if code=="JOTR" and not night:
		daylight.look_at(Vector3(.92,-.245,-.18))
		daylight.light_color=Color("ffd5a3")
		daylight.light_energy=2.81
		e.ambient_light_color=Color("bbcbff")
		e.ambient_light_energy=.40
		e.fog_light_color=Color("ad96b1")
		e.fog_density=.00079
		e.glow_intensity=.065
		e.tonemap_exposure=.924
	if bryce and not night:e.sky.sky_material.set_shader_parameter("sun_vector",daylight.global_basis.z)
	skyart.set_shader_parameter("sun_vector",daylight.global_basis.z)
	forecast.refresh()
	if trail and trail.desert:
		var tint:=e.fog_light_color.srgb_to_linear()
		var fog:=Vector4(tint.r,tint.g,tint.b,e.fog_density)
		trail.desert.set_shader_parameter("basin_air",fog)
		horizon.material.set_shader_parameter("basin_air",fog)
	var state:=Weather.mode(code,weather)
	var wet:=1. if state=="Rain" else .79 if state=="Sun shower" else .18 if state in ["Forest mist","Lake mist","Sea fog"] else .0
	var snow:=.91 if state=="Snow" else .0
	if regional:canyon.climate(snow,wet,night,state)
	if not trail:
		route_props._cork.set_shader_parameter("wet",wet)
		route_props._cork.set_shader_parameter("snow",snow)
		route_props._cork.set_shader_parameter("night",float(night))
	else:
		head.light_energy=0.
		amber.light_energy=0.
	basin.relight(night,wet,snow)
	if not night:
		fill.light_energy*=.70
		e.ambient_light_energy*=.91
	if split:split.relight(self)
	race.damp=wet
	race.frost=snow
	race.grit=1. if state in ["Sand gusts","Cinder gusts","Gypsum drift"] else .0



func _reset_carriers()->void:
	chase.reset(race)
	dust.reset()
	rescue_fx.reset()
	ruts.reset()
	encore=.0
	camera.h_offset=.0
	for car in field:car.acting.reset()
	gear.clear()
	bodies.resize(race.DRIVERS)
	directions.resize(race.DRIVERS)
	for i in race.DRIVERS:gear.append(preload("suspension.gd").new())
	_motion_tick()

func _motion_tick()->void:
	var d:=race.meters[0]
	var path:=race.branch[0]
	for i in race.DRIVERS:
		var car:=field[i]
		var rig:=gear[i]
		# Stop culling at the driver's hip. Both karts stay opaque through
		# passes, including when one kart is a little behind the other.
		var gap:float=fposmod(race.meters[i]-d+route.length*.5,route.length)-route.length*.5
		car.visible=absf(gap)<155. or path!=race.branch[i] and absf(gap)<260.
		if split:
			if is_finite(race.finish_at[i]):car.visible=race.player(i)!=null
			elif not car.visible:car.visible=split.near(race,i)
		if not car.visible:
			rig.at_rest=true
			continue
		car.acting.watch(race,i)
		rig.update(car,i,route,race,route_props.tread)
		if race.out_time[i]!=.0:
			rescue_fx.pose(race,car,rig,i)
			continue
	chase.track(race,field)
	if split:split.other.track(race,field)
	rescue_fx.tick(race.time)
	dust.tick(race.time,field)
	ruts.tick(race,field,night)

func _move()->void:
	var d:=race.meters[0]
	var t:=race.time
	var path:=race.branch[0]
	var eye:Vector3=route.track(d,path,race.lane[0])
	var up:=Vector3.UP
	chase.render(race,gear,capturing,head,amber)
	var count:=0
	for i in race.DRIVERS:
		var car:=field[i]
		if not car.visible or race.out_time[i]>.0:continue
		var rig:=gear[i]
		var p:Vector3=rig.ground
		var f:Vector3=rig.forward
		bodies[count]=Vector4(p.x,p.y,p.z,minf(1.2,race.air_height[i]))
		directions[count]=Vector4(f.x,f.y,f.z,1.)
		count+=1
	route_props._cork.set_shader_parameter("positions",bodies)
	route_props._cork.set_shader_parameter("tangents",directions)
	route_props._cork.set_shader_parameter("shadow_count",count)
	ruts.pose(t)
	if not split and race.automatic and touring and not waiting and race.completed==0 and not race.absent(0):
		_scenic(d)
	if cam_close:
		var r:Basis=route.facing(d,path)
		camera.position=eye+r*Vector3(2.27,.945,3.34)
		camera.look_at(eye+up*.795)
		camera.fov=37.8
	if wind:wind.animate(t)
	route_props.animate(t)
	dust.pose(t,field,camera)
	powers.pose(t,field,camera)
	forecast.pose(t)
	route_props._cork.set_shader_parameter("clock",t)
	if regional and canyon.has_method("animate"):canyon.animate(t)
	pickups.pose(t,field,camera)
	if split:split.pose(self)
	elif race.finished():_finish_photo(encore)
	hud.queue_redraw()

# Auto-drive cutaways. In a manual race the player stays on the chase camera.
func _scenic(d:float)->void:
	var station:float=route.gps[int(fposmod(d,route.length)/route.step)]
	if d<0. or d>route.length:return
	var anchor:=field[0].position
	if canyon:canyon.scenic(camera,d if regional else station,anchor)
	elif station>306. and station<394.:
		var f:=smoothstep(306.,394.,station)
		camera.position=route.geo(576697.-47.*f,3764097.+28.*f,1314.-21.*f)
		camera.fov=45.
		camera.look_at(anchor+Vector3.UP*(19.-11.*f))
	elif station>574. and station<652.:
		var f:=smoothstep(574.,652.,station)
		camera.position=route.geo(576471.-19.*f,3764210.-11.*f,1305.+6.*f)
		camera.fov=41.
		camera.look_at(anchor.lerp(route.geo(576428.,3764233.,1276.),.37))
	elif station>929. and station<972. and race.branch[0]==2:
		var f:=clampf((station-929.)/43.,0.,1.)
		camera.position=route.geo(576364.+21.*f,3764045.-13.*f,1291.+1.*f)
		camera.fov=33.
		camera.look_at(anchor+Vector3.UP*1.35)
	elif station>1110. and station<1182.:
		var f:=smoothstep(1110.,1182.,station)
		camera.position=route.geo(576606.-12.*f,3763995.+21.*f,1296.+11.*f)
		camera.fov=26.
		camera.look_at(anchor+Vector3.UP*4.)

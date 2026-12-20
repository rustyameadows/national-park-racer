extends Node
const Guides={"JOTR":preload("jotr.gd"),"OLYM":preload("olym.gd"),"YOSE":preload("yose.gd")}
const Trail=preload("trail.gd")
var host:Node3D
var trail:Trail
var guide:Node3D
var stops:Array
var camera:Camera3D
const Trip=preload("res://trip.gd")
const HOLD:=13.
var sound:=preload("breeze.gd").new()
var _rescue_fade:=ColorRect.new()
var ui:=preload("journal.gd").new()
var park:Dictionary
var position_m:=0.
var clock:=0.
var pace:=0.
var bearing:=Vector3.FORWARD
var yaw:=0.
var pitch:=0.
var zoom:=1.
var selected:=-1
var running:=true
var total_m:=0.
var hold:=.0
var mode_map:=false
var complete:=false
var index:=0
var time_left:=.0
var notice:=""
const Controls=preload("res://kart_controls.gd")
var controls:Controls
var paused:=false
var hud_before_pause:=true
var pad_ui:=false
var dragging:=false
var drag_at:=Vector2.ZERO
var visited:=0
var obstructions:Array[ShaderMaterial]=[]
var postcard:=false
var returning:=false
var has_kart:=false
var miniature:Node3D
var start_at:=.0
var last_origin:=Vector3.ZERO
var last_basis:=Basis.IDENTITY
var last_fov:=60.
var blend:=0.
var photo_path:=""

const Rover=preload("rover.gd")
const Lookout=preload("lookout.gd")
const Act=preload("res://racer_acting.gd")
var rover:Rover
var rig:=Lookout.new()
const Tracks=preload("tracks.gd")
var tracks:Tracks
var cover_plants:=preload("underfoot.gd").new()
var roaming:=false
var captured:=false
var hold_capture:=false
var view_press:=.0
var guide_press:=.0
const MENU_HOLD:=.46
const Overlook=preload("overlook.gd")
var survey:Overlook
var previous:={}
var prior_ui:=true
var zoom_goal:=1.
var look_goal:=Vector2.ZERO
var pin:=Vector2.INF
var nearby:=Vector4.ZERO
var journey:=preload("journey.gd").new()
# Only this short tail is rewound with Return to last spot.
var path_to_here:=PackedVector2Array()
var trigger_held:=false
var edge_warning:=.0
var _front:=Vector2.ZERO
const Finds=preload("lost_found.gd")
var finds:=Finds.new()

func start(stage:Node3D)->void:
	host=stage
	controls=host.controls
	controls.release()
	trail=host.trail
	camera=host.camera
	guide=Guides[host.code].new()
	host.world.add_child(guide)
	guide.build(host)
	if host.canyon:
		obstructions.append(host.canyon.meadow.mat)
		obstructions.append(host.canyon.grove.material)
		if host.code=="OLYM":obstructions.append(host.canyon.special._mat)
	else:
		obstructions.append(guide.scrub)
		obstructions.append(guide.stones)
	stops=guide.stops
	for stop in stops:stop.s=trail.meters(stop.d)
	stops.sort_custom(func(a,b):return a.s<b.s)
	if trail.boards.size():
		var deck:=preload("boardwalk.gd").new()
		host.world.add_child(deck)
		deck.build(trail)
	trail.ground.field.crossings.build(host.world,trail.ground)
	park=Trip.STOPS[Trip.index(host.code)]
	visited=get_tree().get_meta("seen_"+host.code,0)
	add_child(sound)
	sound.build(host)
	# A recovery is part of the world, even with the journal HUD hidden.
	_rescue_fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_rescue_fade.visible=false
	add_child(_rescue_fade)
	_rescue_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	ui.build(self)
	pad_ui=not Input.get_connected_joypads().is_empty()
	rover=Rover.new(trail.ground)
	tracks=Tracks.new(host,rover)
	host.world.add_child(cover_plants)
	cover_plants.build(trail.ground,obstructions[0])
	var args:=OS.get_cmdline_user_args()
	running=get_tree().get_meta("guided","guided" in args) and not "manual" in args
	has_kart=get_tree().get_meta("drive_explore",not running and not "foot" in args)
	if has_kart:_build_car()
	host.world.add_child(finds)
	finds.setup(self)
	host._time_of_day()
	var tree:=get_tree()
	var title:String=tree.get_meta("start_here","")
	var choose:bool=tree.get_meta("choose_on_map",false)
	if tree.has_meta("start_here"):tree.remove_meta("start_here")
	if tree.has_meta("choose_on_map"):tree.remove_meta("choose_on_map")
	if running:
		show_stop(0,true)
	elif trail.ground.field.labels.has(title) and travel_to(trail.ground.field.labels[title]):
		previous={}
		time_left=.0
	else:
		# The south fork at Olympic starts on a steep bank. Begin higher
		# in the rain forest. Keep the guide's first viewpoint unchanged.
		relocate(Finds.entrance(trail))
	start_at=position_m
	view(0.)
	if choose and roaming:_set_map(true)

func _build_car()->void:
	if miniature:return
	miniature=preload("res://maple.gd").new()
	host.world.add_child(miniature)
	miniature.build(true,host.driver)
	miniature.acting=preload("rider.gd").new(host.driver,rover,rig)
	for mat in miniature._mats+miniature._ribbons:host.basin.add(mat,true)
	host._time_of_day()

func mark(text:String,duration:=2.45)->void:
	notice=text
	time_left=duration

func spot(i:int)->Vector2:
	return Rover.flat(stops[i].eye)/trail.scale_m

func here()->Vector2:
	if roaming:return rover.pos
	if selected>=0:return spot(selected)
	return Rover.flat(trail.at(position_m))/trail.scale_m

func _navigation(force:=false)->void:
	var p:=here()
	if not force and _front.distance_squared_to(p)<.09:return
	_front=p
	nearby=trail.ground.nearest(p)
	if roaming:
		position_m=nearby.w
		pace=rover.speed
		edge_warning=trail.ground.gap(p)
	if roaming and has_kart and rover.returns.waiting>.0:return
	journey.record(p)
	if roaming and has_kart and rover.air.active:return
	if path_to_here.is_empty() or path_to_here[-1].distance_squared_to(p)>6.25:
		path_to_here.append(p)
		if path_to_here.size()>640:path_to_here=path_to_here.slice(64)
	if pin.is_finite() and p.distance_to(pin)<2.8:
		var title:=trail.ground.field.label_at(pin)
		pin=Vector2.INF
		mark("You reached your pin" if title.is_empty() else "Arrived at "+title)

func next_stop(direction:=1)->int:
	if selected>=0:return posmod(selected+direction,stops.size())
	if direction>0:
		for j in stops.size():
			if stops[j].s>position_m+.00001:return j
		return 0
	for j in range(stops.size()-1,-1,-1):
		if stops[j].s<position_m-.00001:return j
	return stops.size()-1

func nearest()->int:
	var best:=13.
	var which:=-1
	var p:=here()
	for i in stops.size():
		var d:=p.distance_to(spot(i))
		if d<best:
			which=i
			best=d
	return which

func _reset_view()->void:
	controls.look=Vector2.ZERO
	yaw=0.
	pitch=0.
	zoom=1.
	zoom_goal=1.
	look_goal=Vector2.ZERO

func _pivot()->void:
	last_origin=camera.position
	last_basis=camera.basis
	last_fov=camera.fov
	blend=.68

func _remember()->void:
	# Only a voluntary jump or guide handoff replaces this bookmark.
	# Looking through the five views never loses the original position.
	if not roaming:return
	var at:=rover.pos
	var facing:=rover.heading
	if not rover.on_footing():
		var good:=rover.returns.best(trail.ground,at)
		at=Vector2(good.x,good.y)
		facing=good.z
	previous={"at":at,"heading":facing,"drive":has_kart,
		"driver_view":rig.driver_view,"yaw":rig.yaw,"pitch":rig.pitch,"zoom":rig.zoom,
		"manual":rig.manual,"path":path_to_here.duplicate()}

func return_to_spot()->void:
	if previous.is_empty():return
	var saved:=previous
	previous={}
	_remember()
	_set_map(false)
	has_kart=saved.drive
	if has_kart:_build_car()
	rig.driver_view=saved.driver_view
	journey.lift()
	path_to_here=saved.path
	_free(saved.at,saved.heading)
	rig.yaw=saved.yaw
	rig.desired=saved.yaw
	rig.pitch=saved.pitch
	rig.elevation=saved.pitch
	rig.zoom=saved.zoom
	rig.scale=saved.zoom
	rig.manual=saved.manual
	view(.0)
	mark("Back at your previous spot")

func show_stop(i:int,auto_stop:=false)->void:
	_remember()
	var stop:Dictionary=stops[i]
	if auto_stop and clock>.01 and camera.position.distance_to(stop.eye)<6.:_pivot()
	else:blend=0.
	_set_map(false)
	roaming=false
	rover.halt()
	tracks.clear()
	selected=i
	index=i
	position_m=stop.s
	visited|=1<<i
	get_tree().set_meta("seen_"+host.code,visited)
	bearing=trail.face(position_m,3.)
	pace=0.
	hold=HOLD
	running=auto_stop
	complete=false
	_reset_view()
	if not auto_stop:
		total_m=0.
		start_at=position_m
		journey.lift()
		path_to_here.clear()
	_navigation(true)
	view(0.)

func leave_stop()->void:
	if selected!=-1 and camera.position.distance_to(trail.at(position_m))<6.:_pivot()
	else:blend=0.
	selected=-1
	pace=0.
	hold=0.
	_reset_view()

func resume()->void:
	# Explicit opt-in is the only transition that projects the visitor
	# onto the guide. It starts at the closest part of the real line.
	if roaming:
		_remember()
		_navigation(true)
		if nearby.z>4.:
			mark("Guide resumed on the trail")
			journey.lift()
			path_to_here.clear()
		roaming=false
		rover.halt()
		tracks.clear()
		pace=0.
		bearing=trail.face(position_m,3.)
		blend=0.
		total_m=0.
		start_at=position_m
	if complete:
		total_m=0.
		start_at=position_m
	complete=false
	if selected>=0:leave_stop()
	_reset_view()
	running=true
	_set_map(false)
	view(0.)

func _free(p:Vector2,h:float)->void:
	roaming=true
	running=false
	complete=false
	selected=-1
	blend=.0
	hold=.0
	pace=.0
	total_m=.0
	_reset_view()
	rover.place(p,h,has_kart)
	tracks.clear()
	rig.reset(h,has_kart)
	if miniature:miniature.acting.reset()
	_navigation(true)
	start_at=position_m

func take_over()->void:
	if roaming:return
	# Leave a viewpoint at the actual camera footprint (including the
	# Maple Grove spur), heading where the visitor was looking.
	var p:=here()
	var h:=Rover.angle(Rover.flat(-camera.basis.z))
	var slope:=asin(clampf(-camera.basis.z.y,-.99,.99))
	var moving_guide:=running and selected<0
	var old_pace:=pace
	var guided_kart:=has_kart and selected<0
	var orbit_angle:=yaw
	var orbit_pitch:=pitch
	if guided_kart:h=Rover.angle(Rover.flat(trail.face(position_m,.88)))
	_free(p,h)
	if guided_kart and absf(orbit_angle)+absf(orbit_pitch)>.0001:
		# Taking the wheel while looking sideways must not steer off the trail.
		rig.input(orbit_angle,orbit_pitch,.0)
		rig.yaw=rig.desired
		rig.pitch=rig.elevation
	if not has_kart:
		rig.pitch=clampf(slope,-.46,.51)
		rig.elevation=rig.pitch
	if moving_guide:
		rover.velocity=Rover.forward(h)*minf(4.,old_pace)
		rover.speed=rover.velocity.length()

func _capture(on:bool)->void:
	captured=on
	dragging=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	ui.pointer=Vector2(-1,-1)

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		_return(true)
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree():
		_capture(false)
		hold_capture=false
		release_controls()
		if rover:rover.halt()

func _return(quitting:=false)->void:
	if returning:return
	returning=true
	_capture(false)
	sound.stop()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)
	var tree:=get_tree()
	# Drain the streamed ambience before freeing the playback resources.
	await tree.create_timer(.19,true,false,true).timeout
	if quitting:
		tree.quit()
		return
	tree.set_meta("code",host.code)
	tree.set_meta("selecting",true)
	tree.set_meta("explore",false)
	tree.change_scene_to_file.call_deferred("res://menu.tscn")

func take_photo()->void:
	if postcard or mode_map or returning:return
	postcard=true
	finds.show_world()
	var was:bool=ui.visible
	ui.hide()
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
	if OS.has_feature("web"):
		ui.visible=was
		postcard=false
		if image!=null and not image.is_empty():
			JavaScriptBridge.download_buffer(image.save_png_to_buffer(),"PARKBOUND-"+host.code+".png","image/png")
			mark("Postcard ready")
		return
	var base:="user://Postcards/"
	var result:=DirAccess.make_dir_recursive_absolute(base)
	if result==OK and image!=null and not image.is_empty():
		var subject:String=stops[selected].title.replace(" ","-") if selected>=0 else park.trail.replace(" ","-")
		var stem:String=base+host.code+"-"+subject+"-"+Time.get_datetime_string_from_system().replace(":","-")
		photo_path=stem+".png"
		var seq:=0
		while FileAccess.file_exists(photo_path):
			seq+=1
			photo_path=stem+"-"+str(seq)+".png"
		result=image.save_png(photo_path)
	else:result=FAILED
	ui.visible=was
	postcard=false
	notice="Saved to "+ProjectSettings.globalize_path(base) if result==OK else "Couldn’t save postcard"
	time_left=4.

func relocate(s:float)->void:
	_remember()
	_set_map(false)
	journey.lift()
	path_to_here.clear()
	var station:=fposmod(s,trail.length)
	# A guide can pass along a narrow ridge. For a map jump or rescue,
	# use the closest point that supports a parked kart on both axles.
	var radius:=.42 if has_kart else .27
	for j in 65:
		var shift:=ceilf(j*.5)*.4*(-1. if j%2 else 1.)
		var test:=fposmod(s+shift,trail.length)
		if trail.ground.safe(Rover.flat(trail.at(test))/trail.scale_m,radius):
			station=test
			break
	bearing=trail.face(station,2.)
	_free(Rover.flat(trail.at(station))/trail.scale_m,Rover.angle(Rover.flat(bearing)))
	position_m=station
	start_at=station
	view(0.)

func travel_to(p:Vector2)->bool:
	var g:=trail.ground
	if not g.bounds.has_point(p) or g.field.deep(p):
		mark("Choose dry ground inside the map")
		return false
	var choose:=g.landing(p,.42 if has_kart else .27,survey!=null)
	if not choose.is_finite():
		mark("Too steep or crowded. Pick a more open spot.")
		return false
	var h:=Rover.angle(Rover.flat(-camera.basis.z))
	var title:=g.field.label_at(p)
	if survey:h=survey.yaw
	elif pin.is_finite() and pin.distance_to(choose)>3.:h=Rover.angle(pin-choose)
	elif g.field.BEARINGS[host.code].has(title) and g.field.labels[title].distance_to(p)<.1:
		h=deg_to_rad(g.field.BEARINGS[host.code][title])
	elif g.field.material(choose)>=5:
		# Start looking down the road. Steering remains completely free.
		var road:=g.field.street_at(choose)
		if road:
			var tangent:=(road.b-road.a).normalized()
			if g.gap(choose+tangent*120.)<g.gap(choose-tangent*120.):tangent=-tangent
			h=Rover.angle(tangent)
	_remember()
	_set_map(false)
	_ground_view()
	journey.lift()
	path_to_here.clear()
	_free(choose,h)
	view(0.)
	if not title.is_empty():mark(title if choose.distance_to(p)<.1 else "Near "+title)
	elif choose.distance_to(p)>.1:mark("Placed on nearby open ground")
	else:mark("Free drive" if has_kart else "On foot")
	return true

func return_to_trail()->void:
	var near:=trail.ground.nearest(here())
	relocate(near.w)
	mark("Back on the trail")

func toggle_vehicle()->void:
	if not rover.on_footing():
		mark("Find solid ground to step out",1.4)
		return
	release_controls()
	# Preserve the exact ground point through a change of perspective.
	var at:=here()
	var facing:=Rover.angle(Rover.flat(-camera.basis.z))
	if not has_kart and not trail.ground.safe(at,.414):
		mark("Move to flatter, open ground to drive")
		return
	has_kart=not has_kart
	if has_kart:_build_car()
	_free(at,facing)
	if has_kart:miniature.acting.cue(Act.GRID,clock)
	view(0.)

func _set_map(show:bool)->void:
	if mode_map==show:return
	release_controls()
	mode_map=show
	if mode_map:
		time_left=.0
		prior_ui=ui.visible
		ui.visible=true
		hold_capture=captured
		_capture(false)
		var nearby_stop:=nearest() if roaming else -1
		index=selected if selected>=0 else (nearby_stop if nearby_stop>=0 else next_stop())
		_navigation(true)
		ui.dispatch.opened=false
		ui.open_map()
	else:
		ui.visible=prior_ui
		# Pointer lock requires a fresh user gesture on the web.
		if hold_capture and not OS.has_feature("web"):_capture(true)
		hold_capture=false

func toggle_map()->void:
	_set_map(not mode_map)

func _ground_view()->void:
	if not survey:return
	survey.atmosphere(camera.environment,true)
	if host.code=="OLYM":host.canyon.grove.above_trees(false)
	survey=null
	release_controls()

func toggle_survey()->void:
	if not roaming or mode_map:return
	if not survey and not rover.on_footing():
		mark("Find solid ground before flying",1.4)
		return
	dragging=false
	rover.halt()
	pace=.0
	release_controls()
	time_left=.0
	if survey:
		_ground_view()
	else:
		survey=Overlook.new(trail.ground,camera.position/trail.scale_m,-camera.basis.z,has_kart)
		survey.read_light(camera.environment)
	view(.0)

func _survey_action(key:Key)->void:
	match key:
		KEY_TAB,KEY_B,KEY_ESCAPE,KEY_BACKSPACE:
			if key==KEY_ESCAPE and captured:_capture(false)
			toggle_survey()
		KEY_M:
			toggle_survey()
			toggle_map()
		KEY_R:survey.reset(rover.heading)
		KEY_SPACE,KEY_G:
			if survey.target.is_finite():
				pin=survey.target
				mark("Pinned    /    Return to follow the marker",1.6)
			else:mark("Aim at ground inside the map")
		KEY_ENTER:
			if survey.target.is_finite():travel_to(survey.target)
			else:mark("Aim at ground inside the map")

func _act(key:Key)->void:
	if key==KEY_P:
		_pause()
		return
	if survey and not key in [KEY_H,KEY_O,KEY_N,KEY_F,KEY_C,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT]:
		_survey_action(key)
		return
	if ui.dispatch.act(key):return
	if key==KEY_U:
		return_to_spot()
		return
	if mode_map:
		match key:
			KEY_M,KEY_ESCAPE,KEY_B:toggle_map()
			KEY_A,KEY_W,KEY_LEFT,KEY_UP,KEY_Q:
				ui.pad_target=false
				index=posmod(index-1,stops.size())
			KEY_D,KEY_S,KEY_RIGHT,KEY_DOWN,KEY_E:
				ui.pad_target=false
				index=posmod(index+1,stops.size())
			KEY_ENTER,KEY_SPACE:ui.select_cursor()
			KEY_R:ui.open_map()
			KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:ui.zoom(ui.pointer if ui.pad_target else Vector2.INF,1.)
			KEY_MINUS,KEY_KP_SUBTRACT:ui.zoom(ui.pointer if ui.pad_target else Vector2.INF,-1.)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:show_stop(key-KEY_1)
			KEY_BACKSPACE:_return()
			KEY_T:return_to_trail()
			KEY_G,KEY_TAB:resume()
			KEY_X:
				pin=Vector2.INF
				time_left=.0
		return
	match key:
		KEY_ESCAPE:
			if captured:_capture(false)
			else:_pause()
		KEY_B,KEY_BACKSPACE:_return()
		KEY_M:toggle_map()
		KEY_H:ui.visible=not ui.visible
		KEY_R:
			controls.reset_look()
			if roaming:rig.reset(rover.heading if has_kart else rig.yaw,has_kart,false)
			else:_reset_view()
		KEY_C:_capture(not captured)
		KEY_T:return_to_trail()
		KEY_O:take_photo()
		KEY_N:
			host.night=not host.night
			host._time_of_day()
			if survey:survey.read_light(camera.environment)
		KEY_F:
			host.weather=(host.weather+1)%4
			host._time_of_day()
			if survey:survey.read_light(camera.environment)
			mark("Simulated weather   /   "+preload("res://forecast.gd").mode(host.code,host.weather))
		KEY_SHIFT:
			if roaming:controls.queue(Controls.FAST)
		KEY_V:toggle_vehicle()
		KEY_Z:
			if roaming and has_kart:
				rig.switch_view()
				view(.0)
				mark("Driver’s view" if rig.driver_view else "Chase view",1.5)
		KEY_TAB,KEY_G,KEY_SPACE:
			if key==KEY_TAB and roaming:toggle_survey()
			elif key==KEY_SPACE and roaming:controls.queue(Controls.JUMP if has_kart else Controls.SLIDE)
			elif running:
				running=false
				pace=.0
			elif not roaming or key!=KEY_SPACE:resume()
		KEY_ENTER:
			if selected>=0:take_over()
			elif nearest()>=0 and not running:show_stop(nearest())
			elif running:take_over()
			elif not roaming:resume()
		KEY_Q,KEY_E:
			if not roaming:show_stop(next_stop(-1 if key==KEY_Q else 1))
			elif key==KEY_E:ui.dispatch.toggle()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:show_stop(key-KEY_1)
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:look(0.,0.,.15)
		KEY_MINUS,KEY_KP_SUBTRACT:look(0.,0.,-.15)
	if not returning and not roaming and key!=KEY_R:view(.0)

func release_controls()->void:
	if rover:
		rover.cancel_boost()
		rover.cancel_jump()
	controls.release()
	dragging=false
	ui.panning=false
	view_press=.0
	guide_press=.0
	trigger_held=true

func _pause()->void:
	release_controls()
	if captured:_capture(false)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.parkMenu()",true)
		return
	paused=not paused
	if paused:
		hud_before_pause=ui.visible
		ui.visible=true
	else:ui.visible=hud_before_pause
	ui.queue_redraw()

func _paused_action(key:Key)->void:
	match key:
		KEY_ENTER,KEY_ESCAPE,KEY_P:_pause()
		KEY_B,KEY_BACKSPACE:_return()
		KEY_N,KEY_F,KEY_PLUS,KEY_MINUS:_act(key)
		KEY_O:
			if not mode_map:
				_pause()
				take_photo()
	ui.queue_redraw()

func _pad_action(button:int,pressed:bool)->void:
	if not pressed:
		if button==JOY_BUTTON_DPAD_UP and view_press>.0:
			view_press=.0
			if not paused and not mode_map and not survey:_act(KEY_Z if has_kart else KEY_ENTER)
		elif button==JOY_BUTTON_DPAD_DOWN and guide_press>.0:
			guide_press=.0
			if not paused and not mode_map and not survey:_act(KEY_G)
		return
	pad_ui=true
	if button==JOY_BUTTON_START:
		_pause()
		return
	if paused:
		_paused_action({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_B,JOY_BUTTON_X:KEY_O,
			JOY_BUTTON_DPAD_LEFT:KEY_N,JOY_BUTTON_DPAD_RIGHT:KEY_F,JOY_BUTTON_DPAD_UP:KEY_PLUS,JOY_BUTTON_DPAD_DOWN:KEY_MINUS}.get(button,KEY_NONE))
		return
	# R3 is never an action, toggle or travel shortcut, even on the map.
	if button==JOY_BUTTON_RIGHT_STICK:
		controls.reset_look()
		_act(KEY_R)
		return
	if button==JOY_BUTTON_BACK:
		_act(KEY_M)
		return
	if mode_map:
		_act({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_X,JOY_BUTTON_Y:KEY_G,
			JOY_BUTTON_LEFT_STICK:KEY_U,JOY_BUTTON_DPAD_LEFT:KEY_LEFT if ui.dispatch.opened else KEY_T,
			JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E,JOY_BUTTON_DPAD_RIGHT:KEY_L,
			JOY_BUTTON_DPAD_UP:KEY_EQUAL,JOY_BUTTON_DPAD_DOWN:KEY_MINUS}.get(button,KEY_NONE))
		return
	if survey:
		_act({JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_X:KEY_O,JOY_BUTTON_Y:KEY_G,
			JOY_BUTTON_DPAD_UP:KEY_EQUAL,JOY_BUTTON_DPAD_DOWN:KEY_MINUS}.get(button,KEY_NONE))
		return
	if not roaming:
		match button:
			JOY_BUTTON_A,JOY_BUTTON_B:take_over()
			JOY_BUTTON_LEFT_SHOULDER:_act(KEY_Q)
			JOY_BUTTON_RIGHT_SHOULDER:_act(KEY_E)
			JOY_BUTTON_DPAD_DOWN:_act(KEY_G)
			JOY_BUTTON_LEFT_STICK:_act(KEY_V)
			JOY_BUTTON_X:_act(KEY_O)
		return
	match button:
		JOY_BUTTON_LEFT_STICK:_act(KEY_V)
		JOY_BUTTON_DPAD_UP:view_press=.001
		JOY_BUTTON_DPAD_DOWN:guide_press=.001
		JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER:
			if has_kart:controls.queue(Controls.JUMP)
		JOY_BUTTON_Y:controls.queue(Controls.FAST)

func _input(e:InputEvent)->void:
	if returning or postcard:return
	var button:=controls.observe(e)
	if e is InputEventJoypadMotion:return
	if e is InputEventKey and e.pressed and not e.echo:
		pad_ui=false
		if paused:_paused_action(e.keycode)
		else:_act(e.keycode)
	elif e is InputEventJoypadButton:
		_pad_action(button,e.pressed)
	elif paused:
		if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
			_paused_action(ui.hit(ui.convert(e.position)))
		elif e is InputEventMouseMotion:
			ui.pointer=ui.convert(e.position)
			ui.queue_redraw()
	elif e is InputEventMouse:
		var p:Vector2=ui.convert(e.position)
		if not captured:ui.pointer=p
		if mode_map:
			if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT and ui.hit(p):
				pad_ui=false
				_act(ui.hit(p))
			else:
				if e is InputEventMouseButton:pad_ui=false
				ui.map_input(e,p)
			get_viewport().set_input_as_handled()
			return
		if e is InputEventMouseButton:
			pad_ui=false
			if e.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
				dragging=false
				if e.pressed:
					var key:int=ui.hit(p) if ui.visible and not captured and e.button_index==MOUSE_BUTTON_LEFT else KEY_NONE
					if key:_act(key)
					elif not captured:
						dragging=true
						drag_at=e.position
			if e.pressed and not mode_map:
				if e.button_index==MOUSE_BUTTON_WHEEL_UP:look(.0,.0,.13)
				if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:look(.0,.0,-.13)
				if e.button_index==MOUSE_BUTTON_MIDDLE:_act(KEY_R)
		elif e is InputEventMouseMotion and (dragging or captured) and not mode_map:
			var factor:=.0033*1280./maxf(1.,get_viewport().get_visible_rect().size.x)
			# Emulated touch motion can report duplicated relative movement.
			# A locked mouse has no cursor position so keep raw deltas there.
			var offset:Vector2=e.relative if captured or not OS.has_feature("web") else e.position-drag_at
			drag_at=e.position
			look(offset.x*factor,-offset.y*factor)
	else:return
	get_viewport().set_input_as_handled()

func look(x:float,y:=.0,z:=.0)->void:
	if survey:
		survey.input(x,y,z)
		return
	if roaming:
		rig.input(x,y,z)
		return
	if selected>=0 and absf(x)+absf(y)+absf(z)>.0001:running=false
	look_goal.x=wrapf(look_goal.x+x/zoom,-PI,PI)
	look_goal.y=clampf(look_goal.y+y/zoom,-1.42,1.42)
	zoom_goal=clampf(zoom_goal*exp(z),.72,3.7)

func _exit_tree()->void:
	if captured:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(sound):sound.stop()

func _process(delta:float)->void:
	if returning or paused or postcard or get_tree().get_meta("web_blur",false):return
	if not OS.has_feature("web") and not get_window().has_focus():return
	var dt:=minf(delta,.1)
	controls.sample(dt)
	if controls.using_pad:pad_ui=true
	time_left=maxf(0.,time_left-dt)
	if mode_map:
		ui.map_stick(dt,controls.left)
		var pressed:=controls.rt>.55
		if pressed and not trigger_held and ui.pad_target:ui.select_cursor(true)
		trigger_held=pressed
		sound.update(dt,.0,false)
		ui.queue_redraw()
		return
	# Tap a direction for its usual action. Holding it consumes the tap,
	# even if switching mode requires a safe landing first.
	if view_press>.0:
		if not controls.down(JOY_BUTTON_DPAD_UP):view_press=.0
		else:
			view_press+=dt
			if view_press>=MENU_HOLD:
				view_press=.0
				toggle_survey()
				return
	if guide_press>.0:
		if not controls.down(JOY_BUTTON_DPAD_DOWN):guide_press=.0
		else:
			guide_press+=dt
			if guide_press>=MENU_HOLD:
				guide_press=.0
				_act(KEY_L)
				return
	var walking:=survey!=null or not has_kart
	var move:=controls.travel.y if walking else controls.drive
	var side:=controls.travel.x if walking else controls.steer
	var tapped:=controls.take(Controls.FAST)
	var fast:=controls.boost
	var jump_edge:=controls.take(Controls.JUMP)
	var brake:=controls.take(Controls.SLIDE) or controls.drift
	if not walking:
		move=controls.explore_throttle()
		brake=false
		if roaming:
			fast=rover.update_boost(dt,move,tapped,fast)
			if move<.0:rover.cancel_jump()
			else:rover.jump_input(dt,jump_edge,controls.jump_held)
		var reverse:=controls.reversing(dt,rover.speed)
		if move<.0 and rover.speed<=.12 and not reverse:
			move=.0
			brake=true
	look(controls.look.x*dt,controls.look.y*dt*.82)
	advance(dt,move,fast,side,brake,controls.lift)
	clock+=dt
	sound.update(dt,.0 if has_kart else pace,rover.surface==2 if roaming else board(position_m)>.0,rover if roaming and not survey else null)
	view(dt)
	ui.queue_redraw()

func advance(dt:float,move:=.0,fast:=false,side:=.0,brake:=false,lift:=.0)->void:
	if survey:
		survey.step(dt,Vector2(side,move),lift,fast)
		return
	if not roaming and (absf(move)>.001 or absf(side)>.001):take_over()
	if roaming:
		var from:=rover.pos
		var serial:=rover.returns.serial
		var aloft:=rover.air.active
		# Walking follows the lens. In a kart the lens follows the new heading.
		if not has_kart:rig.turn(dt,rover)
		rover.advance(dt,Vector2(side,move),fast,brake,rig.yaw,1. if host.forecast._wet else .0)
		if rover.returns.serial!=serial:
			tracks.clear()
			rig.reset(rover.heading,has_kart)
			if miniature:miniature.acting.reset()
			journey.lift()
			# Rewind the rescue tail. The map still shows the approach.
			var nearest_sample:=-1
			for i in range(path_to_here.size()-1,maxi(-1,path_to_here.size()-20),-1):
				if path_to_here[i].distance_squared_to(rover.pos)<6.25:
					nearest_sample=i
					break
			if nearest_sample>=0:path_to_here.resize(nearest_sample+1)
			else:path_to_here.clear()
			_navigation(true)
			mark("Back on dry ground" if rover.returns.reason=="Water" else "Back on solid ground",1.7)
			from=rover.pos
		if has_kart:rig.turn(dt,rover)
		# Let the radio clock run, but never sweep a pickup or delivery
		# across a rescue, from midair or in deep water.
		if aloft or rover.air.active or rover.returns.waiting>.0:from=rover.pos
		finds.advance(dt,from,rover.pos)
		pace=rover.speed
		bearing=Rover.vector(Rover.forward(rover.heading),.0)
		_navigation()
		return
	if selected>=0:
		if running:
			hold-=dt
			if hold<=0.:leave_stop()
		return
	var next:=next_stop()
	var gap:float=fposmod(stops[next].s-position_m,trail.length)
	var wanted:=.0
	if running:
		var dot:=trail.face(position_m,1.8).dot(trail.face(position_m+5.2,1.8))
		wanted=lerpf(1.8,5.45,smoothstep(-.35,.97,dot))*smoothstep(.0,8.,gap)+.62
	pace=move_toward(pace,wanted,dt*(7. if running else 9.))
	var step:=pace*dt
	if running and total_m+step>=trail.length-.01:
		position_m=start_at
		total_m=trail.length
		running=false
		complete=true
		pace=0.
		return
	if running and step>=gap-.0001:
		total_m+=gap
		show_stop(next,true)
		return
	if running:total_m+=step
	position_m=fposmod(position_m+step,trail.length)
	if not running and absf(step)>.0:
		start_at=position_m
		total_m=0.
	bearing=bearing.slerp(trail.face(position_m+minf(2.,absf(pace)*.32),3.),1.-exp(-dt*6.)).normalized()

func board(s:float)->float:
	for span in trail.boards:
		if s>=span.x and s<=span.y:return .075+.19*smoothstep(0.,2.4,minf(s-span.x,span.y-s))
	return 0.

func view(dt:float)->void:
	if survey:
		if miniature:
			miniature.visible=has_kart and survey.eye.distance_to(Rover.vector(rover.pos,rover.floor_y+.45))>.78
			if miniature.visible:rover.ride(miniature,dt,clock)
		survey.atmosphere(camera.environment)
		if host.code=="OLYM":
			host.canyon.grove.above_trees(survey.altitude>(4. if host.canyon.grove.upper_view else 8.))
		camera.position=survey.eye*trail.scale_m
		camera.basis=Basis.looking_at(survey.direction)
		camera.fov=61./survey.zoom
		_environment()
		return
	if roaming:
		if has_kart:
			rover.ride(miniature,dt,clock)
		rig.frame(rover,dt,controls.rear and has_kart)
		if miniature:miniature.visible=rig.show_kart
		camera.position=rig.eye*trail.scale_m
		camera.basis=Basis.looking_at(rig.direction)
		camera.fov=rig.lens
		yaw=rig.yaw
		pitch=rig.pitch
		zoom=rig.zoom
		_environment()
		return
	var rate:=1.-exp(-dt*29.)
	yaw=lerp_angle(yaw,look_goal.x,rate)
	pitch=lerpf(pitch,look_goal.y,rate)
	zoom=lerpf(zoom,zoom_goal,1.-exp(-dt*15.))
	var eye:Vector3
	var vec:Vector3
	var fov:=62.
	var on_kart:=selected<0 and has_kart
	if miniature:miniature.visible=on_kart
	if selected>=0:
		var stop:Dictionary=stops[selected]
		eye=stop.eye
		vec=(stop.target-eye).normalized()
		fov=stop.fov
	else:
		var m:=trail.scale_m
		var p:=trail.at(position_m)
		var low:=(trail.at(position_m-1.2).y+2.*p.y+trail.at(position_m+1.2).y)*.25
		var horizon:=(trail.at(position_m+4.).y-trail.at(position_m-2.).y)/(6.*m)
		vec=(bearing+Vector3.UP*(clampf(horizon*.64,-.26,.25)-.094)).normalized()
		eye=Vector3(p.x,low+(1.62+board(position_m))*m,p.z)
		if on_kart:
			var a:=trail.at(position_m-.44)
			var b:=trail.at(position_m+.44)
			var turn:=clampf(trail.face(position_m-.8).signed_angle_to(trail.face(position_m+1.),Vector3.DOWN)*1.7,-1.,1.)
			miniature.position=p+Vector3.UP*(board(position_m)+.028)*m
			miniature.basis=Basis.looking_at((b-a).normalized()).scaled(Vector3.ONE*.54)
			miniature.ride(clock,position_m*m/.54,turn,0.,turn*.03,0.,0.,0.,0.,pace*m/.54,0.,PackedFloat32Array(),PackedFloat32Array())
			eye=trail.at(position_m-1.87)+Vector3.UP*(1.16+board(position_m-1.87))*m
			vec=(miniature.position+Vector3.UP*1.25-eye).normalized()
			fov=52.
	var h:=atan2(vec.x,-vec.z)+yaw
	var v:=clampf(asin(clampf(vec.y,-1.,1.))+pitch,-1.53,1.53)
	var dir:=Vector3(sin(h)*cos(v),sin(v),-cos(h)*cos(v))
	if on_kart and (controls.rear or absf(yaw)+absf(pitch)>.0001):
		# A guided ride has a moving driver too. Rotate about that driver,
		# keeping observation stops and walking free to look from one spot.
		var m:=trail.scale_m
		var pivot:=miniature.position+Vector3.UP*1.25
		var boom:=pivot.distance_to(eye)/m
		if controls.rear:
			h=atan2(vec.x,-vec.z)+PI
			v=-.235
		dir=rig.ray(h,clampf(v,-1.25,-.03))
		eye=pivot-dir*trail.ground.clear_arm(pivot/m,-dir,boom,false)*m
	var target:=Basis.looking_at(dir)
	blend=maxf(0.,blend-dt)
	var u:=smoothstep(.0,.68,blend)
	camera.position=eye.lerp(last_origin,u)
	camera.basis=target.slerp(last_basis,u)
	camera.fov=lerpf(clampf(fov/zoom,12.,87.),last_fov,u)
	_environment()

func _environment()->void:
	var fade:=rover.returns.fade(rover.time) if roaming and not survey else .0
	_rescue_fade.visible=fade>.0
	if _rescue_fade.visible:_rescue_fade.color=Color(.032,.092,.097,fade)
	trail.wheel_light(rover,roaming and has_kart and miniature and miniature.visible)
	trail.ground.stand.refresh(Rover.flat(camera.position)/trail.scale_m)
	if host.code=="OLYM" and not survey and host.weather==0 and not host.night:
		# Let the opposite ridge show through on the open floodplain.
		# Preserve the Hoh canopy conditions at every guided stop.
		var vista:=smoothstep(180.,590.,nearby.z) if roaming else .0
		var env:=camera.environment
		env.fog_density=lerpf(.00088,.00022,vista)
		env.fog_light_color=Color("bad7d7").lerp(Color("96b8d0"),vista)
		if env.volumetric_fog_enabled:env.volumetric_fog_density=lerpf(.0052,.0018,vista)
	var cover:=obstructions[0]
	var p:Vector3=Rover.vector(rover.pos,rover.floor_y+.42 if has_kart else rig.eye.y-.78)*trail.scale_m
	var center:=rover.pos
	if survey:
		p=camera.position
		center=survey.point
	var body:=Vector4(p.x,p.y,p.z,float(roaming))
	cover_plants.visible=roaming and (not survey or survey.altitude<38.)
	if cover_plants.visible:cover_plants.refresh(center,body,camera.position,host.race.frost,host.race.damp)
	cover.set_shader_parameter("visitor",body)
	cover.set_shader_parameter("lens_eye",camera.position)
	for m in obstructions:
		m.set_shader_parameter("roaming",roaming)
		if not roaming:continue
		m.set_shader_parameter("viewer",camera.position)
		m.set_shader_parameter("focus",p if has_kart else camera.position)
	if host.canyon:host.canyon.animate(clock)
	if guide.has_method("animate"):guide.animate(clock)
	host.forecast.pose(clock)
	tracks.present(clock,roaming,camera)
	finds.show_world()

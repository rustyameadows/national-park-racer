extends Node
const PadKeys:=preload("pad_keys.gd")
var host:Node
var studio:Control
var priming:=true
var elapsed:=0.
var handle:JavaScriptObject
var scene_port:RefCounted
func _ready()->void:
	host=get_parent()
	process_priority=100
	PadKeys.setup()
	process_mode=Node.PROCESS_MODE_ALWAYS
	handle=JavaScriptBridge.create_callback(_command)
	var win:=JavaScriptBridge.get_interface("window")
	win.parkControl=handle
	if not is_instance_valid(studio):
		await host.ready
		if not get_tree().get_meta("webgpu",false):
			await preload("web_prime.gd").new().fill(host)
		# Accept a held throttle when the starting lights come on.
		# Explore, pause, map and focus changes require fresh presses.
		_release()
		if not host.trail:
			host._arm_grid()
	else:
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		if not is_instance_valid(studio) or studio.is_queued_for_deletion():return
	if get_tree().get_meta("webgpu",false):
		scene_port=preload("web_scene.gd").new(self)
		scene_port.submit(0.)
	priming=false
	JavaScriptBridge.eval("window.parkReady()",true)

# A key released over a DOM dialog is not delivered to the canvas.
# Release only gameplay inputs. Do not leave throttle or look latched.
func _release()->void:
	for code in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		KEY_X, KEY_SPACE, KEY_SHIFT, KEY_Q, KEY_E, KEY_ENTER, KEY_TAB]:
		if Input.is_key_pressed(code):
			var up:=InputEventKey.new()
			up.keycode=code
			up.physical_keycode=code
			up.pressed=false
			Input.parse_input_event(up)
	if is_instance_valid(studio) or not is_instance_valid(host):return
	if host.trail:
		if not is_instance_valid(host.visit):return
		var v=host.visit
		v._capture(false)
		v.hold_capture=false
		v.release_controls()
	else:host._release_controls()

func _command(event:Array)->void:
	match str(event[0]):
		"flick":
			if priming or get_tree().paused or is_instance_valid(studio) or not host.trail:return
			var v=host.visit
			if not is_instance_valid(v) or v.mode_map or v.survey or not v.has_kart or not v.roaming:return
			if v.rover.charging or v.controls.jump_held:return
			v.controls.queue(v.Controls.JUMP)
		"prompts":
			PadKeys.change(str(event[1]),bool(event[2]))
			if is_instance_valid(studio):
				studio._pad=PadKeys.active
				studio.queue_redraw()
			elif host.trail and is_instance_valid(host.visit):
				host.visit.pad_ui=PadKeys.active
				host.visit.ui.queue_redraw()
		"mute":AudioServer.set_bus_mute(0,bool(event[1]))
		"auto_gas":
			if not is_instance_valid(studio) and not host.trail:host.auto_gas=bool(event[1])
		"partner_gas":
			if host.get("split"):host.split.other.auto_gas=bool(event[1])
		"seats":
			if host.get("split") and get_tree().paused and int(event[1])!=int(event[2]):
				host.controls.bind_device(int(event[1]))
				host.split.other.controls.bind_device(int(event[2]))
		"region":
			if scene_port and scene_port.visit:
				_release()
				host.visit.arrive(Vector2(float(event[1]),float(event[2])),float(event[3]),event.size()>4 and bool(event[4]))
		"trail_contacts":
			if scene_port and scene_port.visit:
				var g=host.visit.trail.ground
				g.finish_restore()
				host.visit.ui.relief=g.field.relief
		"trail_map":
			if scene_port and scene_port.visit:
				_release()
				host.visit._set_map(true)
		"destination":
			if scene_port and scene_port.visit:
				host.visit.pin=Vector2(float(event[1]),float(event[2]))
				host.visit.mark("Destination pinned")
		"touch":get_tree().set_meta("touch",bool(event[1]))
		"new_renderer":
			if not scene_port or not get_tree().paused:return
			# Bind the existing karts and the terrain contacts to the new device.
			# Submit a stationary frame before the player is allowed to resume.
			var clock:float=scene_port.clock
			scene_port=preload("web_scene.gd").new(self)
			scene_port.clock=clock
			scene_port.submit(.0)
		"pause":
			_release()
			get_tree().paused=bool(event[1])
		"blur":
			get_tree().set_meta("web_blur",true)
			_release()
			get_tree().paused=true
		"focus":
			get_tree().set_meta("web_blur",false)
			_release()
			get_tree().paused=bool(event[1])
		"pointer_up","unlock":
			if is_instance_valid(studio) or not is_instance_valid(host):return
			if not host.trail:
				host.mouse_look=false
				return
			var v=host.visit
			if not is_instance_valid(v):return
			v.dragging=false
			v.ui.panning=false
			if event[0]=="unlock" and v.captured:v._capture(false)
		"key":
			var e:=InputEventKey.new()
			e.keycode=OS.find_keycode_from_string(str(event[1]))
			e.pressed=bool(event[2])
			Input.parse_input_event(e)

func _process(dt:float)->void:
	if priming:return
	if scene_port:scene_port.submit(dt)
	elapsed+=dt
	if elapsed<.35 or not is_instance_valid(host):return
	elapsed=0.
	var state:=""
	var metric:float
	if is_instance_valid(studio):
		state="studio"
		metric=studio.driver
	elif host.trail:
		var v=host.visit
		if not v:return
		state="map" if v.mode_map else ("air" if v.survey else ("drive" if v.has_kart else "walk") if v.roaming else "tour")
		metric=float(v.here().length())
	else:
		state="finish" if host.race.finished() else ("map" if host.map_open else "pause" if host.paused else "race")
		metric=host.race.time
	var win:=JavaScriptBridge.get_interface("window")
	win.parkTick(state,Engine.get_frames_per_second(),metric)

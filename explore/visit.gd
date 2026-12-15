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
var pad:=-1
var pad_ui:=false
var dragging:=false
var visited:=0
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

func start(stage:Node3D)->void:
	host=stage
	trail=host.trail
	camera=host.camera
	guide=Guides[host.code].new()
	host.world.add_child(guide)
	guide.build(host)
	stops=guide.stops
	for stop in stops:stop.s=trail.meters(stop.d)
	stops.sort_custom(func(a,b):return a.s<b.s)
	if trail.boards.size():
		var deck:=preload("boardwalk.gd").new()
		host.world.add_child(deck)
		deck.build(trail)
	park=Trip.STOPS[Trip.index(host.code)]
	visited=get_tree().get_meta("seen_"+host.code,0)
	add_child(sound)
	sound.build(host)
	add_child(ui)
	ui.build(self)
	pad_ui=not Input.get_connected_joypads().is_empty()
	running=get_tree().get_meta("guided",true) and not "manual" in OS.get_cmdline_user_args()
	if running:
		show_stop(0,true)
	else:
		bearing=trail.face(0.,3.)
	start_at=position_m
	look(0.)
	view(0.)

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
	for i in stops.size():
		var d:float=absf(wrapf(stops[i].s-position_m,-trail.length*.5,trail.length*.5))
		if d<best:
			which=i
			best=d
	return which

func _reset_view()->void:
	yaw=0.
	pitch=0.
	zoom=1.

func _pivot()->void:
	last_origin=camera.position
	last_basis=camera.basis
	last_fov=camera.fov
	blend=.68

func show_stop(i:int,auto_stop:=false)->void:
	var stop:Dictionary=stops[i]
	if auto_stop and clock>.01 and camera.position.distance_to(stop.eye)<6.:_pivot()
	else:blend=0.
	pace=0.
	selected=i
	index=i
	position_m=stop.s
	visited |= 1 << i
	get_tree().set_meta("seen_"+host.code,visited)
	bearing=trail.face(position_m,3.)
	hold=HOLD
	running=auto_stop
	complete=false
	mode_map=false
	_reset_view()
	if not auto_stop:
		total_m=0.
		start_at=position_m
	view(0.)

func leave_stop()->void:
	if selected!=-1 and camera.position.distance_to(trail.at(position_m))<6.:_pivot()
	else:blend=0.
	selected=-1
	pace=0.
	hold=0.
	_reset_view()

func resume()->void:
	if complete:
		total_m=0.
		start_at=position_m
	complete=false
	if selected>=0:leave_stop()
	_reset_view()
	running=true
	mode_map=false

func _notification(what:int)->void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and is_inside_tree():
		_return(true)
	elif what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		dragging=false

func _return(quitting:=false)->void:
	if returning:return
	returning=true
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
	var was:bool=ui.visible
	ui.hide()
	await RenderingServer.frame_post_draw
	var image:=get_viewport().get_texture().get_image()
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
	leave_stop()
	blend=0.
	mode_map=false
	running=false
	complete=false
	position_m=fposmod(s,trail.length)
	total_m=0.
	start_at=position_m
	bearing=trail.face(position_m,2.)
	view(0.)

func toggle_map()->void:
	mode_map=not mode_map
	index=selected if selected>=0 else next_stop()
	dragging=false
	ui.visible=true

func _act(key:Key)->void:
	if mode_map:
		match key:
			KEY_M,KEY_ESCAPE,KEY_B:toggle_map()
			KEY_A,KEY_W,KEY_LEFT,KEY_UP,KEY_Q:index=posmod(index-1,stops.size())
			KEY_D,KEY_S,KEY_RIGHT,KEY_DOWN,KEY_E:index=posmod(index+1,stops.size())
			KEY_ENTER,KEY_SPACE:show_stop(index)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:show_stop(key-KEY_1)
			KEY_BACKSPACE:_return()
		return
	match key:
		KEY_ESCAPE,KEY_B,KEY_BACKSPACE:_return()
		KEY_M:toggle_map()
		KEY_H:ui.visible=not ui.visible
		KEY_R:_reset_view()
		KEY_P:take_photo()
		KEY_N:
			host.night=not host.night
			host._time_of_day()
		KEY_F:
			host.weather=(host.weather+1)%4
			host._time_of_day()
			notice="Simulated weather   /   "+preload("res://forecast.gd").mode(host.code,host.weather)
			time_left=2.
		KEY_V:
			if selected>=0:
				leave_stop()
				running=false
			has_kart=not has_kart
			if has_kart and not miniature:
				miniature=preload("res://maple.gd").new()
				host.world.add_child(miniature)
				miniature.build(true,host.driver)
				for mat in miniature._mats+miniature._ribbons:host.basin.add(mat,true)
				host._time_of_day()
			_reset_view()
		KEY_TAB,KEY_SPACE:
			if running:
				running=false
				pace=0.
			else:resume()
		KEY_ENTER:
			if selected<0 and nearest()>=0 and not running and not complete:show_stop(nearest())
			else:resume()
		KEY_Q,KEY_E:show_stop(next_stop(-1 if key==KEY_Q else 1))
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:show_stop(key-KEY_1)
		KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:look(0.,0.,.15)
		KEY_MINUS,KEY_KP_SUBTRACT:look(0.,0.,-.15)
	if not returning:view(.0)

func _input(e:InputEvent)->void:
	if returning or postcard:return
	if e is InputEventKey and e.pressed and not e.echo:
		pad_ui=false
		_act(e.keycode)
	elif e is InputEventJoypadButton and e.pressed:
		pad_ui=true
		var keys:={JOY_BUTTON_A:KEY_ENTER,JOY_BUTTON_B:KEY_ESCAPE,JOY_BUTTON_START:KEY_M,JOY_BUTTON_BACK:KEY_BACKSPACE,
			JOY_BUTTON_Y:KEY_SPACE,JOY_BUTTON_X:KEY_P,JOY_BUTTON_LEFT_SHOULDER:KEY_Q,JOY_BUTTON_RIGHT_SHOULDER:KEY_E,
			JOY_BUTTON_RIGHT_STICK:KEY_R,JOY_BUTTON_LEFT_STICK:KEY_V,JOY_BUTTON_DPAD_UP:KEY_UP if mode_map else KEY_EQUAL,
			JOY_BUTTON_DPAD_DOWN:KEY_DOWN if mode_map else KEY_MINUS,JOY_BUTTON_DPAD_LEFT:KEY_LEFT if mode_map else KEY_N,
			JOY_BUTTON_DPAD_RIGHT:KEY_RIGHT if mode_map else KEY_F}
		_act(keys.get(e.button_index,KEY_NONE))
	elif e is InputEventMouse:
		var p:Vector2=ui.convert(e.position)
		ui.pointer=p
		if e is InputEventMouseButton:
			pad_ui=false
			if e.button_index==MOUSE_BUTTON_LEFT:
				dragging=false
				if e.pressed:
					var key:int=ui.hit(p) if ui.visible else KEY_NONE
					if key:_act(key)
					elif mode_map:
						var s:=ui.on_line(p)
						if s>=0.:relocate(s)
					else:dragging=true
			if e.pressed and not mode_map:
				if e.button_index==MOUSE_BUTTON_WHEEL_UP:look(.0,.0,.13)
				if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:look(.0,.0,-.13)
				if e.button_index==MOUSE_BUTTON_RIGHT:_reset_view()
		elif e is InputEventMouseMotion and dragging and not mode_map:
			look(-e.relative.x*.0034,e.relative.y*.0034)
	else:return
	get_viewport().set_input_as_handled()

func look(x:float,y:=.0,z:=.0)->void:
	if selected>=0 and absf(x)+absf(y)+absf(z)>.0001:running=false
	yaw=wrapf(yaw+x/zoom,-PI,PI)
	pitch=clampf(pitch+y/zoom,-1.42,1.42)
	zoom=clampf(zoom*exp(z),.72,3.7)

func _axis(k:JoyAxis)->float:
	if pad<0:return 0.
	var value:=Input.get_joy_axis(pad,k)
	return signf(value)*maxf(0.,(absf(value)-.17)/.83)

func _exit_tree()->void:
	if is_instance_valid(sound):sound.stop()

func _process(delta:float)->void:
	if returning or postcard:return
	var dt:=minf(delta,.1)
	var devices:=Input.get_connected_joypads()
	pad=devices[0] if not devices.is_empty() else -1
	time_left=maxf(0.,time_left-dt)
	var move:=.0
	var fast:=false
	if not mode_map and get_window().has_focus():
		var ahead:float=host.key(KEY_W)-host.key(KEY_S)
		move=clampf(ahead-_axis(JOY_AXIS_LEFT_Y),-1.,1.)
		fast=host.key(KEY_SHIFT)>0. or _axis(JOY_AXIS_TRIGGER_RIGHT)>.2
		var dx:float=host.key(KEY_D)+host.key(KEY_RIGHT)-host.key(KEY_LEFT)-host.key(KEY_A)+_axis(JOY_AXIS_RIGHT_X)
		var dy:float=host.key(KEY_UP)-host.key(KEY_DOWN)-_axis(JOY_AXIS_RIGHT_Y)
		look(dx*dt*1.48,dy*dt*1.04)
	if not mode_map:advance(dt,move,fast)
	clock+=dt
	sound.update(dt,0. if mode_map or has_kart else pace,board(position_m)>0.)
	view(dt if not mode_map else 0.)
	ui.queue_redraw()

func advance(dt:float,move:=.0,fast:=false)->void:
	if absf(move)>.001:
		if selected>=0:leave_stop()
		complete=false
		running=false
		total_m=0.
		start_at=position_m
	if selected>=0:
		if running:
			hold-=dt
			if hold<=0.:leave_stop()
		return
	var next:=next_stop()
	var gap:float=fposmod(stops[next].s-position_m,trail.length)
	var wanted:=move*(6.5 if fast else 1.62)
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
	var target:=Basis.looking_at(dir)
	blend=maxf(0.,blend-dt)
	var u:=smoothstep(.0,.68,blend)
	camera.position=eye.lerp(last_origin,u)
	camera.basis=target.slerp(last_basis,u)
	camera.fov=lerpf(clampf(fov/zoom,12.,87.),last_fov,u)
	if host.canyon:host.canyon.animate(clock)
	if guide.has_method("animate"):guide.animate(clock)
	host.forecast.pose(clock)

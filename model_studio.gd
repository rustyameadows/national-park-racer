extends Control
## Same procedure, materials and seated pose as the running game. Only the
## environment and camera change. The cockpit view hides the occupant.
signal closed(driver:int)
const Car:=preload("res://maple.gd")
const BLOCK:=preload("res://Lato-Black.ttf")
const FAST:=preload("res://Lato-HeavyItalic.ttf")
const INK:=Color("10323b")
const AMBER:=Color("ffbc42")
const PAPER:=Color("fff1d0")
const Acting=Car.Acting
var moment:=-1
var moment_time:=.0
const VIEWS:=["Racer","Face","Tire","Cockpit","Nose","Badge","Eyes","Tread"]
const EYES:=Car.Cast.EYE_Y
# Turn the same rig through each view without changing the pose.
const POSE_NAMES:=["Hero","Front","Left","Rear","Rear 3/4","Right","Top","Chase"]
const HERO_YAW:=[-42.,42.,39.,-48.,-36.,-44.,37.,-33.,-38.,43.,29.,-56.]
const HERO_PITCH:=[1.7,4.,2.7,1.6,2.3,3.,3.,3.,2.1,1.,2.1,3.]
const HEIGHT:=[1.037,1.157,1.198,1.065,1.098,1.128,1.148,1.099,1.079,1.189,1.169,1.169]
var angle:=0
var world:=Node3D.new()
var floor_finish:=ShaderMaterial.new()
var camera:=Camera3D.new()
var car:Car
var driver:=0
var view:=0
var zoom:=1.
var yaw:=0.
var pitch:=0.
var focus:=Vector3.ZERO
var span:=1.
var clean:=false
var _hover:=-1
var _pad:=false
var _hits:Array[Rect2]=[]

func open(id:int)->void:
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	_pad=not Input.get_connected_joypads().is_empty()
	lights()
	resized.connect(_position)
	choose(id)

func soft(at:Vector3,tint:String,power:float,shadows:=false):
	var l:=DirectionalLight3D.new()
	world.add_child(l)
	l.light_color=Color(tint)
	l.light_energy=power
	l.shadow_enabled=shadows
	l.light_specular=.69
	l.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	l.directional_shadow_max_distance=28.
	l.shadow_bias=.05
	l.shadow_normal_bias=.7
	l.light_angular_distance=3.
	l.look_at(-at)

func lights()->void:
	add_child(world)
	world.add_child(camera)
	var e:=Environment.new()
	e.background_mode=Environment.BG_COLOR
	e.background_color=Color("c3bcae")
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color=Color("fff6eb")
	e.ambient_light_energy=.285
	e.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure=.976
	e.tonemap_white=4.3
	e.ssao_enabled=true
	e.ssao_radius=.49
	e.ssao_intensity=3.65
	e.ssao_power=1.64
	e.ssao_detail=.68
	e.ssao_light_affect=.24
	camera.environment=e
	camera.near=.05
	camera.far=54.
	camera.make_current()
	soft(Vector3(.84,1.46,-.69),"ffedda",2.12,true)
	soft(Vector3(-.95,.45,-.61),"d4e1fa",.36)
	soft(Vector3(-.56,.73,1.25),"fff2d3",2.41,true)
	var plane:=MeshInstance3D.new()
	var sweep:=PlaneMesh.new()
	sweep.size=Vector2(96,96)
	# Diffuse contact under the static model in a white sweep. Project the
	# four actual hub centers onto the floor in choose(). The directional
	# lights cast the longer, moving shadows independently.
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
uniform vec4 axle[4];
uniform vec3 backdrop:source_color;
float falloff(vec2 p){
	return exp(-dot(p,p));
}
void fragment(){
	vec2 p=vec2((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xz);
	float ao=.87*falloff((p+vec2(0.,.05))/vec2(.63,1.03));
	for(int k=0;k<4;k++){
		vec2 q=(p-axle[k].xy)/axle[k].zw;
		float patch=.705*falloff(q)+.282*falloff(q*.46);
		ao=1.-(1.-ao)*(1.-patch);
	}
	float fade=smoothstep(1.5,7.5,length(p));
	ALBEDO=vec3(.33,.295,.245)*(1.-ao)*(1.-fade);
	EMISSION=backdrop*fade;
	ROUGHNESS=.86;
	SPECULAR=.095;
}
"""
	floor_finish.shader=shader
	floor_finish.set_shader_parameter("backdrop",e.background_color)
	plane.mesh=sweep
	plane.position.y=-.001
	plane.material_override=floor_finish
	plane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	world.add_child(plane)
	camera.keep_aspect=Camera3D.KEEP_WIDTH

func choose(id:int)->void:
	if car:car.free()
	driver=posmod(id,Car.NAMES.size())
	car=Car.new()
	world.add_child(car)
	car.build(true,driver)
	portrait()
	var centers:=PackedVector4Array()
	for p in car._rest:
		centers.append(Vector4(p.x,p.z,.184 if p.z>0. else .15,.139))
	floor_finish.set_shader_parameter("axle",centers)
	frame(view)
	if moment>=0:play_moment(moment)

func frame(index:int)->void:
	view=posmod(index,VIEWS.size())
	var origin:=Vector3(0.,HEIGHT[driver],.038)
	var heading:float=[HERO_YAW[driver],0.,90.,180.,217.,-90.,180.,180.][angle]
	var elevation:float=[HERO_PITCH[driver],4.,4.,4.,16.,4.,89.98,21.][angle]
	if angle==6:origin=Vector3(0.,.9,.087)
	var width:=3.19 if angle in [0,2,4,5] else 3.04
	if angle==6:width=4.04
	if angle==7:width=3.68
	if driver==11 and angle in [2,5,6]:
		width+=.12
		origin.z+=.13
	if driver in [2,5,9,10,11]:width+=.145
	if angle==0:width+=.204
	elif angle==4:
		width+=.33
		origin.y+=.02
	elif angle in [1,2,3,5]:width+=.20
	# Subject center, elevation, azimuth, horizontal span at focus (36 mm sensor).
	var shots:=[
		[origin,elevation,heading,width],
		[Vector3(0.,EYES[driver]+.015,-.095),10.,15.,1.46],
		[Vector3(-.799,.332,.708),14.,119.,1.09],
		[Vector3(0.,.775,-.225),42.,153.,1.57],
		[Vector3(0.,.588,-.95),14.,16.,1.51],
		[Vector3(0.,.532,1.065),10.,167.,1.43],
		[Vector3(-.128,EYES[driver]+.021,Car.Cast.EYE_Z[driver]*.83),7.,42.,.75],
		[Vector3(-.77,.355,.673),19.,154.,1.02]]
	var shot:Array=shots[view]
	focus=shot[0]
	pitch=deg_to_rad(shot[1])
	yaw=deg_to_rad(shot[2])
	span=shot[3]
	zoom=1.
	car._driver.visible=view!=3
	for arm in car._arms:arm.visible=view!=3
	_position()
	queue_redraw()

func next_angle()->void:
	angle=(angle+1)%POSE_NAMES.size()
	frame(0)

func _position()->void:
	if not car or size.y<1.:return
	var aspect:=size.x/size.y
	var fit:=maxf(1.,aspect*(.829 if view==0 else .75)/(.8 if not clean else 1.))
	if view==0 and moment>=0:fit*=1.13
	var dir:=Vector3(-sin(yaw)*cos(pitch),sin(pitch),-cos(yaw)*cos(pitch))
	var lens:=169. if view==0 else 95.
	var distance:=span*lens/36.
	if view==0 and angle!=0:
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=span*fit/zoom
	else:
		camera.projection=Camera3D.PROJECTION_PERSPECTIVE
		camera.fov=clampf(rad_to_deg(2.*atan(18./lens*fit/zoom)),1.,150.)
	camera.position=focus+dir*distance
	camera.look_at(focus)
	camera.reset_physics_interpolation()

# Preview a gesture at its native race timing. Changing angle leaves the
# gesture running. Changing character replays the same beat on their rig.
func play_moment(i:int)->void:
	moment=posmod(i,Acting.TITLES.size())
	moment_time=.0
	var s:=signf(-sin(yaw))
	car.acting.cue(moment,6.,s,true)
	if view==3:frame(0)
	else:_position()
	queue_redraw()

func portrait()->void:
	car.pose(87./60.,0.,0.)
	# A gentle turn toward the photo camera. Keep that very same pose
	# when orbiting, so the two side views are true turnarounds.
	var glance:float=[.104,-.278,.026,.252,-.077,.108,-.091,.128,.147,-.044,-.052,.081][driver]
	car._head.rotation.y-=glance
	car._head.rotation.x-=.027
	car._artist.emote(.0,-glance,.029,.048,.0,.0)

func rest()->void:
	moment=-1
	car.acting.reset()
	portrait()
	queue_redraw()

func _change_zoom(factor:float)->void:
	zoom=clampf(zoom*factor,.65,5.)
	_position()
	queue_redraw()

func _act(button:int)->void:
	match button:
		0:choose(driver-1)
		1:choose(driver+1)
		2:
			set_process_input(false)
			closed.emit(driver)
			queue_free()
		3:
			angle=0
			rest()
			frame(view)
		12:play_moment(moment+1)
		13:play_moment(moment-1 if moment>=0 else -1)
		14:play_moment(maxi(0,moment))
		_:if button>=4:frame(button-4)

func _input(e:InputEvent)->void:
	if not car:return
	var action:=-1
	if e is InputEventMouse:
		_pad=false
		_hover=-1
		if not clean:
			for i in _hits.size():
				if _hits[i].has_point(e.position):_hover=i
		if e is InputEventMouseMotion:
			if e.button_mask&MOUSE_BUTTON_MASK_LEFT:
				yaw-=e.relative.x*.007
				pitch=clampf(pitch+e.relative.y*.007,.035,1.54)
				_position()
			elif e.button_mask&MOUSE_BUTTON_MASK_RIGHT:
				var delta:=Vector3(-e.relative.x,e.relative.y,0.)*span/maxf(1.,size.y*zoom)
				focus+=camera.basis*delta
				focus=focus.clamp(Vector3(-1.3,.07,-1.5),Vector3(1.3,2.3,1.5))
				_position()
		elif e is InputEventMouseButton and e.pressed:
			match e.button_index:
				MOUSE_BUTTON_WHEEL_UP:_change_zoom(1.14)
				MOUSE_BUTTON_WHEEL_DOWN:_change_zoom(1./1.14)
				MOUSE_BUTTON_LEFT:action=3 if e.double_click and _hover<0 else _hover
	elif e is InputEventKey and e.pressed:
		_pad=false
		match e.keycode:
			KEY_LEFT,KEY_A:action=0
			KEY_RIGHT,KEY_D:action=1
			KEY_ESCAPE,KEY_Z:if not e.echo:action=2
			KEY_R,KEY_0:action=3
			KEY_E:
				if not e.echo:action=12
			KEY_Q:
				if not e.echo:action=13
			KEY_SPACE:
				if not e.echo:action=14
			KEY_V:
				if not e.echo:next_angle()
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7,KEY_8:action=4+e.keycode-KEY_1
			KEY_UP,KEY_EQUAL,KEY_PLUS,KEY_KP_ADD:_change_zoom(1.14)
			KEY_DOWN,KEY_MINUS,KEY_KP_SUBTRACT:_change_zoom(1./1.14)
			KEY_H:
				if not e.echo:
					clean=not clean
					_position()
	elif e is InputEventJoypadMotion and e.axis in [JOY_AXIS_RIGHT_X,JOY_AXIS_RIGHT_Y] and absf(e.axis_value)>.19:
		_pad=true
	elif e is InputEventJoypadButton and e.pressed:
		_pad=true
		match preload("kart_controls.gd").menu_button(e):
			JOY_BUTTON_LEFT_SHOULDER:action=0
			JOY_BUTTON_RIGHT_SHOULDER:action=1
			JOY_BUTTON_B:action=2
			JOY_BUTTON_X:action=3
			JOY_BUTTON_Y:next_angle()
			JOY_BUTTON_A:action=12
			JOY_BUTTON_LEFT_STICK:action=14
			JOY_BUTTON_DPAD_LEFT:frame(view-1)
			JOY_BUTTON_DPAD_RIGHT:frame(view+1)
			JOY_BUTTON_DPAD_UP:_change_zoom(1.14)
			JOY_BUTTON_DPAD_DOWN:_change_zoom(1./1.14)
	else:return
	get_viewport().set_input_as_handled()
	_act(action)
	queue_redraw()

func _process(dt:float)->void:
	if not car:return
	if moment>=0 and moment_time<car.acting.length+.27:
		moment_time+=minf(dt,.085)
		car.pose(6.+moment_time,0.,0.)
	if not _pad:return
	var pads:=Input.get_connected_joypads()
	if pads.is_empty():return
	var stick:=Vector2(Input.get_joy_axis(pads[0],JOY_AXIS_RIGHT_X),Input.get_joy_axis(pads[0],JOY_AXIS_RIGHT_Y))
	if stick.length()<.19:return
	yaw-=dt*stick.x*2.2
	pitch=clampf(pitch+dt*stick.y*2.2,.035,1.54)
	_position()

func _type(s:String,mid:Vector2,h:int,col:Color,italic:=false)->void:
	var face:Font=FAST if italic else BLOCK
	h=maxi(7,h)
	var w:=face.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
	draw_string(face,(mid+Vector2(-w*.5,.35*h)).round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,h,col)

func _button(s:String,mid:Vector2,width:float,z:float,active:=false)->void:
	var area:=Rect2(mid-Vector2(width*.5,19.)*z,Vector2(width,38.)*z)
	var hot:=_hits.size()==_hover
	_hits.append(area)
	draw_rect(area,AMBER if active else Color("26605e") if hot else INK)
	_type(s,mid,roundi(15*z),INK if active else PAPER)

func _draw()->void:
	_hits.clear()
	if clean or not car:return
	var z:=minf(size.x/1140.,size.y/720.)
	var x:=size.x*.5
	var y:=size.y-37.*z
	draw_rect(Rect2(0,0,size.x,65.*z),INK)
	draw_rect(Rect2(0,size.y-74.*z,size.x,74.*z),INK)
	_type("MODEL STUDIO",Vector2(95,32)*z,roundi(16*z),AMBER)
	var hint:String=(("Y" if _pad else "V")+"   /   "+(POSE_NAMES[angle] if view==0 else "Angle"))
	_type(hint,Vector2(235,32)*z,roundi(15*z),PAPER)
	_type(Car.NAMES[driver],Vector2(x,32*z),roundi(28*z),PAPER,true)
	_button("‹   Prev" if not _pad else "LB",Vector2(x-145*z,32*z),98,z)
	_button("Next   ›" if not _pad else "RB",Vector2(x+145*z,32*z),98,z)
	_button("Back    Esc" if not _pad else "Back    B",Vector2(size.x-78*z,32*z),122,z)
	_button("Reset    R" if not _pad else "Reset    X",Vector2(size.x-78*z,y),122,z)
	for i in VIEWS.size():
		_button(("%d   "%(i+1) if not _pad else "")+VIEWS[i],Vector2((57+87*i)*z,y),85,z,i==view)
	var title:String="Emotes" if moment<0 else "%02d   %s"%[moment+1,Acting.TITLES[moment]]
	var mid:=size.x-260*z
	_button(("A   " if _pad else "E   ")+title+"   ›",Vector2(mid,y),202,z,moment>=0)
	_button("‹   Q" if not _pad else "‹",Vector2(mid-127*z,y),48,z)
	_button("Replay   Space" if not _pad else "Replay   L3",Vector2(size.x-242*z,32*z),165,z)
	if size.x>1440*z:
		_type("Drag to turn    /    H to hide" if not _pad else "Stick to turn",Vector2(835*z,y),roundi(14*z),Color("afe0cb"))

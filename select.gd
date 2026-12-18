extends Control
## A travel desk. One coordinate system for the printed page, its keyboard
## shortcuts and hit tests. No race scene or 3D assets are needed to open it.
signal chosen(park_index:int, driver_index:int, night:bool, weather:int, items:bool, auto_drive:bool)
const Trip:=preload("res://trip.gd")
const Forecast:=preload("res://forecast.gd")
const Cast:=preload("res://trail_racers.gd")
const Badges:=preload("res://trail_badges.gd")
const Print:=preload("res://roadprint.gd")
const BLOCK:=preload("res://Lato-Black.ttf")
const FAST:=preload("res://Lato-HeavyItalic.ttf")
const SPECIES:=["Black bear","Jackrabbit","Bison","River otter","Raven","Pronghorn","Red fox","Raccoon","Desert tortoise","Mountain goat","Bobcat","Roadrunner"]
const NUMBERS:=["07","2","3","4","5","6","8","9","1","10","11","12"]
const POWER:=["Canopy","Firefly Trail","Gust","Stone Skipper","Tumbleweed","Aurora Run","Sunburst"]
const WHAT:=["Block a hit and resist bumps.","Accelerate and leave a fast slipstream.","Surge forward and shove rivals aside.","Aim ahead to spin a rival out.","Trip up the kart on your tail.","Ride a protected run back to the pack.","Use after boosting to refill up to two charges."]
const INK:=Color("10323b")
const DEEP:=Color("091f2b")
const PINE:=Color("174951")
const MINT:=Color("9ed4bf")
const PAPER:=Color("fff1d0")
const AMBER:=Color("ffbc42")
const ORANGE:=Color("e9552a")
const APRICOT:=Color("f39247")
const TEAL:=Color("24706d")
const COLORS:=["419595","df733e","608489","45845e","779fd4","cb6856","d24d3b","4e86b3","88a64f","47988c","ae624d","b28a45"]
const PAGE:=Vector2(1280,720)
const POST:=Vector2(409,352)
const ANGLE:=-.014
const WALK:=Rect2(582,125,159,47)
const VISITS:=[0,3,2]
const COVER:=["JOTR","OLYM","YOSE"]
var _exploring:=false
enum { DRIVE, ON_FOOT, GUIDED }
const VISIT_MODES:=["drive","foot","guided"]
var _travel:=DRIVE
const VisitorField=preload("explore/field.gd")
const ORIGIN_LEFT:=Rect2(197,479,66,66)
const ORIGIN_RIGHT:=Rect2(725,479,66,66)
const START_MAP:=Rect2(904,483,313,59)
var _entry:=[0,0,0]
var _trails:Array[Texture2D]=[]
const FieldBook=preload("res://explore/field_book.gd")
var _patch_art:=preload("res://explore/field_patches.gd").new()
var _sewn:=[0,0,0]
var _rt_held:=false
const OVERVIEW:=Rect2(593,23,178,41)
const LEFT:=Rect2(811,448,200,56)
const RIGHT:=Rect2(1023,448,211,56)
const BADGES:=Rect2(810,516,424,60)
const WATCH:=Rect2(812,603,167,73)
const RACE:=Rect2(992,603,241,73)
const START_SLOT:=Rect2(78,417,164,39)
const STUDIO:=Rect2(856,223,111,34)
const RIVALS:=Rect2(997,23,236,41)
const LEVELS:=preload("pilots.gd").LEVELS
var _level:=1
const HELP:=Rect2(810,23,166,41)
var _park:=0
var _driver:=0
var _night:=false
var _weather:=0
var _items:=true
var _boosts:=true
var _lt_held:=false
var _pad:=false
var _ready_to_race:=false
var _help:=false
var _atlas:=false
var _powers:=false
var _focus:=0
var _origin:=Vector2.ZERO
var _angle:=0.
var _clock:=0.
var _page_age:=0.
var _kart_age:=0.
var _direction:=1
var _mouse:=Vector2(-1,-1)
var _hover:=""
var _places:Array[Texture2D]=[]
var _portraits:Array[Texture2D]=[]
var _karts:Array[Texture2D]=[]
var _etched:=PackedVector2Array()
var _crest:Texture2D
var _sunset:Texture2D
var _paper:Texture2D
var _boxes:Dictionary={}
var _contours:Array[PackedVector2Array]=[]
var _keyframes:=0.
var _nightprint:Texture2D

func build(park_index:int,driver_index:int,night:bool,weather:int,items:bool)->void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat=CanvasItem.TEXTURE_REPEAT_DISABLED
	_park=posmod(park_index,Trip.STOPS.size())
	_driver=posmod(driver_index,Cast.NAMES.size())
	_weather=posmod(weather,4)
	_boosts=get_tree().get_meta("boosts",true)
	_items=items and _boosts
	_level=get_tree().get_meta("difficulty",1)
	_night=night
	_pad=not Input.get_connected_joypads().is_empty()
	if _portraits.is_empty():
		_crest=Print.print_texture(Print.CREST)
		_sunset=Print.print_texture(Print.SUNSET)
		_nightprint=Print.print_texture(Print.starlight())
		_paper=Print.paper()
		for id in 12:
			_portraits.append(_image("res://paddock/face_%d.png"%id))
			_karts.append(_image("res://paddock/kart_%d.png"%id))
		var substitute:Texture2D
		for stop in Trip.STOPS:
			var shot:=_image("res://postcards/%s.jpg"%stop.code)
			if not shot:
				if not substitute:substitute=Print.print_texture(Print.DAWN)
				shot=substitute
			_places.append(shot)
		for id in Badges.ART.size():Badges.texture(id)
		# Gentle contour lines engraved on the table, behind the page.
		for corner in [Vector2(85,437),Vector2(1275,117),Vector2(851,926)]:
			for row in 20:
				var curve:=PackedVector2Array()
				for i in 121:
					var a:=i*TAU/120.
					var r:=81.+row*19.+(27.+.52*row)*sin(a*5.+corner.x)+8.*cos(a*8.+row*.13)
					curve.append(corner+Vector2(cos(a)*1.36,sin(a))*r)
				_contours.append(curve)
	_chart()
	_page_age=1.
	_kart_age=1.
	_ready_to_race=true
	_help=false
	_atlas=false
	_powers=false
	queue_redraw()

func _image(path:String)->Texture2D:
	if ResourceLoader.exists(path):
		var source:=load(path) as Texture2D
		if source==null:return null
		var data:=source.get_image()
		if data!=null and not data.has_mipmaps() and not data.is_compressed():
			if data.get_format()==Image.FORMAT_RGB8:data.convert(Image.FORMAT_RGBA8)
			data.generate_mipmaps()
			return ImageTexture.create_from_image(data)
		return source
	if FileAccess.file_exists(path):
		# Running directly from an unimported development checkout.
		var pic:=Image.load_from_file(path)
		if pic:
			if pic.get_format()==Image.FORMAT_RGB8:pic.convert(Image.FORMAT_RGBA8)
			pic.generate_mipmaps()
			return ImageTexture.create_from_image(pic)
	return null

func _chart()->void:
	_etched.clear()
	var pts:=Trip.line(Trip.STOPS[_park].code)
	if pts.size()<2:return
	var low:=Vector2.INF
	var high:=-Vector2.INF
	for v in pts:
		low=low.min(v)
		high=high.max(v)
	var extent:=high-low
	var scale_map:=minf(130./maxf(1.,extent.x),76./maxf(1.,extent.y))
	for point in pts:
		var xy:Vector2=(point-.5*(high+low))*scale_map+Vector2(659.,530.)
		if _etched.is_empty() or _etched[-1].distance_squared_to(xy)>.35:_etched.append(xy)
	if _etched.size()>=2:_etched.append(_etched[0])

func _process(delta:float)->void:
	if not _ready_to_race or not is_visible_in_tree():return
	_clock+=delta
	_kart_age+=delta
	_page_age+=delta
	_keyframes+=delta
	if _keyframes>=1./30.:
		_keyframes=fmod(_keyframes,1./30.)
		queue_redraw()

func _zoom()->float:
	return minf(size.x/PAGE.x,size.y/PAGE.y)

func _convert(position_px:Vector2)->Vector2:
	return (position_px-size*.5)/maxf(_zoom(),.001)+PAGE*.5

func _page(p:=Vector2.ZERO,a:=0.)->void:
	var z:=_zoom()
	_origin=(size-z*PAGE)*.5+p*z
	_angle=a
	draw_set_transform(_origin,a,Vector2(z,z))

func _slot(id:int)->Vector2:
	return Vector2(846+70.8*(id%6),318.+78.*floori(id/6.))

func _stamp(id:int)->Rect2:
	return Rect2(48+id*55.8,629,49,48)

func _badge(id:int)->Vector2:
	return Vector2(977+37.7*id,546)

func _at(p:Vector2)->String:
	if _exploring:
		for i in 3:
			if _trail_box(i).has_point(p):return "trail"+str(i)
		if Rect2(1081,42,134,48).has_point(p):return "walk"
		for i in VISIT_MODES.size():
			if _mode_box(i).has_point(p):return VISIT_MODES[i]
		if _travel!=GUIDED:
			if ORIGIN_LEFT.has_point(p):return "earlier"
			if ORIGIN_RIGHT.has_point(p):return "later"
			if START_MAP.has_point(p):return "start_map"
		if Rect2(904,584,313,63).has_point(p):return "depart"
		return ""
	if _help:return "guide"
	if _powers:return "powerlist"
	if _atlas:
		for i in Trip.STOPS.size():
			if _card(i).has_point(p):return "stop"+str(i)
		if Rect2(1064,30,152,55).has_point(p) or not Rect2(30,22,1220,676).has_point(p):return "index"
		return ""
	if WALK.has_point(p):return "walk"
	if OVERVIEW.has_point(p):return "index"
	if RIVALS.has_point(p):return "rivals"
	if HELP.has_point(p):return "guide"
	if STUDIO.has_point(p) or Rect2(989,65,245,205).has_point(p):return "studio"
	if RACE.has_point(p):return "race"
	if WATCH.has_point(p):return "watch"
	if LEFT.has_point(p):return "time"
	if RIGHT.has_point(p):return "weather"
	if BADGES.has_point(p):
		for i in POWER.size():
			if p.distance_to(_badge(i))<19.:return "token"+str(i)
		return "items"
	for i in Cast.NAMES.size():
		if _slot(i).distance_to(p)<35.:return "face"+str(i)
	for i in Trip.STOPS.size():
		if _stamp(i).grow(3.).has_point(p):return "stop"+str(i)
	if Rect2(883,94,63,32).has_point(p):return "back" if p.x<914. else "forward"
	var q:=POST+(p-POST).rotated(-ANGLE)
	if START_SLOT.has_point(q):return "grid"
	if q.distance_to(Vector2(60,294))<32.:return "prev"
	if q.distance_to(Vector2(758,294))<32.:return "next"
	return ""

func _activate(label:String)->void:
	if label=="walk":
		_exploring=not _exploring
		_focus=maxi(0,VISITS.find(_park))
		_hover=""
		if _exploring:
			_patch_art.u=self
			for i in COVER.size():_sewn[i]=FieldBook.collection(FieldBook.read(COVER[i]))
		if _trails.is_empty():
			for place in COVER:_trails.append(_image("res://explore/"+place+".jpg"))
	elif label in ["depart","start_map"]:
		_ready_to_race=false
		get_tree().set_meta("start_here",_entry_title() if _travel!=GUIDED else "")
		get_tree().set_meta("choose_on_map",label=="start_map")
		get_tree().set_meta("explore",true)
		get_tree().set_meta("guided",_travel==GUIDED)
		get_tree().set_meta("drive_explore",_travel==DRIVE)
		chosen.emit(VISITS[_focus],_driver,_night,_weather,_items,false)
		return
	elif label=="powerlist" or label.begins_with("token"):
		_powers=not _powers
		_hover=""
	elif label=="index":
		_focus=_park
		_atlas=not _atlas
		_hover=""
	elif label=="studio":
		var room:=preload("res://model_studio.gd").new()
		_hover=""
		hide()
		get_parent().add_child(room)
		room.closed.connect(_return_from_studio,CONNECT_ONE_SHOT)
		room.open(_driver)
	elif label=="guide":
		_help=not _help
	elif label=="race" or label=="watch":
		_ready_to_race=false
		get_tree().set_meta("explore",false)
		chosen.emit(_park,_driver,_night,_weather,_items,label=="watch")
		return
	elif label=="rivals":
		_level=(_level+1)%LEVELS.size()
		get_tree().set_meta("difficulty",_level)
	elif label=="time":_night=not _night
	elif label=="weather":_weather=posmod(_weather+1,4)
	elif label=="grid":
		get_tree().set_meta("rear_grid",not get_tree().get_meta("rear_grid",false))
	elif label=="items":
		# Full race → earned boosts only → driving only.
		if _items:_items=false
		elif _boosts:_boosts=false
		else:
			_items=true
			_boosts=true
		get_tree().set_meta("boosts",_boosts)
	elif label=="prev" or label=="next" or label.begins_with("stop"):
		_direction=-1 if label=="prev" else 1
		var id:=int(label.substr(4)) if label.begins_with("stop") else posmod(_park+_direction,Trip.STOPS.size())
		if id!=_park:
			if label.begins_with("stop"):_direction=-1 if id<_park else 1
			_park=id
			_page_age=0.
			_chart()
	elif label=="back" or label=="forward" or label.begins_with("face"):
		var id:=int(label.substr(4)) if label.begins_with("face") else posmod(_driver+(-1 if label=="back" else 1),Cast.NAMES.size())
		if id!=_driver:
			_driver=id
			_kart_age=0.
	queue_redraw()

func _return_from_studio(id:int)->void:
	_driver=id
	_kart_age=0.
	show()
	queue_redraw()

func _input(event:InputEvent)->void:
	if not _ready_to_race or not is_visible_in_tree():return
	var label:=""
	if event is InputEventMouse:
		_pad=false
		_mouse=_convert(event.position)
		_hover=_at(_mouse)
		mouse_default_cursor_shape=CURSOR_POINTING_HAND if _hover!="" else CURSOR_ARROW
		if event is InputEventMouseButton and event.pressed:
			match event.button_index:
				MOUSE_BUTTON_LEFT:label=_hover
				MOUSE_BUTTON_RIGHT:label="walk" if _exploring else "guide" if _help else ("index" if _atlas else ("powerlist" if _powers else "rivals"))
				MOUSE_BUTTON_WHEEL_UP:label="prev" if _mouse.x<793. else "back"
				MOUSE_BUTTON_WHEEL_DOWN:label="next" if _mouse.x<793. else "forward"
	elif event is InputEventKey and event.pressed:
		_pad=false
		_hover=""
		match event.keycode:
			KEY_ESCAPE:
				if _exploring:label="walk"
				elif _help:label="guide"
				elif _atlas:label="index"
				elif _powers:label="powerlist"
				elif not event.echo:
					get_viewport().set_input_as_handled()
					get_tree().quit()
					return
			KEY_F3:label="grid"
			KEY_E:label="walk"
			KEY_BRACKETLEFT,KEY_COMMA:
				if _exploring:label="earlier"
			KEY_BRACKETRIGHT,KEY_PERIOD:
				if _exploring:label="later"
			KEY_M:
				if _exploring:label="start_map"
			KEY_Z:label="studio"
			KEY_C:label="index"
			KEY_P:label="powerlist"
			KEY_F1,KEY_SLASH,KEY_QUESTION:label="guide"
			KEY_LEFT,KEY_A:label="prev"
			KEY_RIGHT,KEY_D:label="next"
			KEY_UP,KEY_W:label="back"
			KEY_DOWN,KEY_S:label="forward"
			KEY_N:label="time"
			KEY_F:label="weather"
			KEY_I:label="items"
			KEY_Q:label="rivals"
			KEY_ENTER,KEY_KP_ENTER:label="race"
			KEY_TAB:label="watch"
		if event.echo and label not in ["prev","next","back","forward"]:label=""
	elif event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_LEFT and (Input.is_joy_known(event.device) or Input.get_joy_name(event.device)=="Game Controller Hub"):
		if event.axis_value<.20:_lt_held=false
		if event.axis_value<.67 or _lt_held:return
		_lt_held=true
		_pad=true
		label="grid"
	elif event is InputEventJoypadMotion and event.axis==JOY_AXIS_TRIGGER_RIGHT and (Input.is_joy_known(event.device) or Input.get_joy_name(event.device)=="Game Controller Hub"):
		if event.axis_value<.20:_rt_held=false
		if event.axis_value<.67 or _rt_held:return
		_rt_held=true
		_pad=true
		_hover=""
		label="walk"
	elif event is InputEventJoypadButton and event.pressed:
		_pad=true
		_hover=""
		match preload("kart_controls.gd").menu_button(event):
			JOY_BUTTON_DPAD_LEFT:label="prev"
			JOY_BUTTON_DPAD_RIGHT:label="next"
			JOY_BUTTON_DPAD_UP:label="back"
			JOY_BUTTON_DPAD_DOWN:label="forward"
			JOY_BUTTON_LEFT_SHOULDER:label="time"
			JOY_BUTTON_RIGHT_SHOULDER:label="weather"
			JOY_BUTTON_X:label="items"
			JOY_BUTTON_A:label="race"
			JOY_BUTTON_Y:label="watch"
			JOY_BUTTON_START:label="guide"
			JOY_BUTTON_LEFT_STICK:label="powerlist"
			JOY_BUTTON_RIGHT_STICK:label="studio"
			JOY_BUTTON_BACK:label="index"
			JOY_BUTTON_B:label="walk" if _exploring else "guide" if _help else ("index" if _atlas else ("powerlist" if _powers else "rivals"))
	else:return
	get_viewport().set_input_as_handled()
	if _exploring:
		match label:
			"walk":_activate("walk")
			"prev","next":_focus=posmod(_focus+(-1 if label=="prev" else 1),3)
			"back","forward","watch":_travel=posmod(_travel+(-1 if label=="back" else 1),3)
			"drive","foot","guided":_travel=VISIT_MODES.find(label)
			"race","depart":_activate("depart")
			"start_map","items":
				if _travel!=GUIDED:_activate("start_map")
			"earlier","later","time","weather":
				if _travel!=GUIDED:
					var locations:int=VisitorField.BEARINGS[COVER[_focus]].size()+1
					_entry[_focus]=posmod(_entry[_focus]+(-1 if label in ["time","earlier"] else 1),locations)
			_:
				if label.begins_with("trail"):_focus=int(label.substr(5))
		queue_redraw()
	elif _help:
		if label in ["guide","race"]:_activate("guide")
	elif _powers:
		if label in ["powerlist","race"]:_activate("powerlist")
	elif _atlas:
		if _hover.begins_with("stop"):_focus=int(_hover.substr(4))
		match label:
			"index":_activate("index")
			"prev":_focus=posmod(_focus-1,13)
			"next":_focus=posmod(_focus+1,13)
			"back":_focus=(12 if _focus<4 else (_focus-4))
			"forward":_focus=(0 if _focus==12 else mini(_focus+4,12))
			_:
				if label=="race" or label.begins_with("stop"):
					var target:=_focus
					_activate("index")
					_activate("stop"+str(target))
		queue_redraw()
	elif label!="":_activate(label)

func _ink(words:String,x:float,y:float,h:int,col:=PAPER,fast:=false,anchor:=0,max_width:=0.)->void:
	var face:Font=FAST if fast else BLOCK
	# Rasterize all lettering at display resolution, even when the page
	# itself is rotated or enlarged on a high-density window.
	var z:=_zoom()
	h=maxi(5,roundi(h*z))
	max_width*=z
	var length:=face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
	while max_width>0 and length>max_width and h>5:
		h-=1
		length=face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x
	draw_set_transform(_origin,_angle)
	draw_string(face,Vector2(x*z-length*.5*anchor,y*z).round(),words,HORIZONTAL_ALIGNMENT_LEFT,-1,h,col)
	draw_set_transform(_origin,_angle,Vector2(z,z))

func _box(area:Rect2,c:Color,r:=6,bc:=Color.TRANSPARENT,b:=0)->void:
	var id:=Vector4i(c.to_rgba32(),r,bc.to_rgba32(),b)
	if not _boxes.has(id):
		var panel:=StyleBoxFlat.new()
		panel.bg_color=c
		panel.set_border_width_all(b)
		panel.border_color=bc
		panel.set_corner_radius_all(r)
		panel.corner_detail=10
		_boxes[id]=panel
	draw_style_box(_boxes[id],area)

func _round(center:Vector2,r:float,c:Color)->void:
	draw_circle(center,r,c,true,-1.,true)

func _cap(key:String,x:float,y:float,w:=27.,active:=false)->void:
	var c:=AMBER if active else PAPER
	_box(Rect2(x-w*.5,y-11,w,23),Color("0c2935"),5,c,1)
	_ink(key,x,y+5,13,c,false,1,w-5.)

func _arrow(p:Vector2,right:bool,hot:bool)->void:
	var s:=1. if right else -1.
	_round(p+Vector2(0,4),26,Color("091c28a0"))
	_round(p,26,INK)
	_round(p,23 if hot else 21,AMBER if hot else PAPER)
	draw_polyline(PackedVector2Array([p+Vector2(-4*s,-9),p+Vector2(5*s,0),p+Vector2(-4*s,9)]),INK,5.,true)

func _tree(p:Vector2,h:float,ink:Color)->void:
	var points:=PackedVector2Array()
	for v in [Vector2(-.23,0),Vector2(-.11,-.31),Vector2(-.18,-.29),Vector2(-.07,-.56),Vector2(-.13,-.53),Vector2(0,-1.),Vector2(.13,-.53),Vector2(.07,-.56),Vector2(.18,-.29),Vector2(.11,-.31),Vector2(.23,0)]:points.append(p+v*h)
	draw_colored_polygon(points,ink)

func _background()->void:
	draw_rect(Rect2(Vector2.ZERO,size),DEEP)
	var z:=_zoom()
	var cover:=Rect2(_convert(Vector2.ZERO),size/z)
	_page()
	var hues:=[Color("245956"),Color("164d51"),Color("0b2734"),Color("103240")]
	if _night:hues=[Color("193a49"),Color("202949"),Color("111933"),Color("132238")]
	draw_polygon(PackedVector2Array([cover.position,Vector2(cover.end.x,cover.position.y),cover.end,Vector2(cover.position.x,cover.end.y)]),PackedColorArray(hues))
	for line in _contours:draw_polyline(line,Color("86ccb81a"),1.,true)
	draw_texture_rect(_paper,cover,true,Color("cfe8da0b"))
	draw_texture_rect(_crest,Rect2(42,9,102,72),false)
	_ink("PARKBOUND",147,68,51,DEEP,true)
	_ink("PARKBOUND",147,65,51,ORANGE,true)
	_ink("PARKBOUND",147,61,51,PAPER,true)
	for i in 3:
		var x:=462.-5.*i
		var y:=36.+8.*i
		draw_colored_polygon(PackedVector2Array([Vector2(x,y),Vector2(x+93-i*17,y+1),Vector2(x-2,y+5)]),[PAPER,AMBER,ORANGE][i])
	_box(OVERVIEW,INK,21,MINT if _hover!="index" else AMBER,1)
	_ink("All courses",608,50,18,AMBER if _hover=="index" else PAPER)
	_cap("Back" if _pad else "C",736,43,44.)
	_box(HELP,INK,21,MINT if _hover!="guide" else AMBER,1)
	_ink("Controls",829,50,18,AMBER if _hover=="guide" else PAPER)
	_cap("Start" if _pad else "F1",941,43,44.)

func _photo(pic:Texture2D,area:Rect2,light:=Color.WHITE)->void:
	var src:=pic.get_size()
	var aspect:=area.size.x/area.size.y
	var fit:=Vector2(minf(src.x,src.y*aspect),minf(src.y,src.x/aspect))
	draw_texture_rect_region(pic,area,Rect2((src-fit)*.5,fit),light)

func _postcard()->void:
	var shift:=(1.-smoothstep(0.,.24,_page_age))*_direction
	var tilt:=ANGLE+shift*.022
	var card:=Rect2(48.,102.,722.,501.)
	_page(POST-POST.rotated(.012),.012)
	_box(Rect2(card.position+Vector2(2,9),card.size).grow(3.),Color("061d2d98"),9)
	_box(card,Color("b3653c"),7)
	_box(card.grow(-8.),Color("dfa662"),5)
	_page(POST-POST.rotated(tilt)+Vector2(20.*shift,-8.*absf(shift)),tilt)
	_box(Rect2(card.position+Vector2(2,8),card.size),Color("0d22368f"),8)
	_box(Rect2(card.position+Vector2(0,3),card.size),Color("dca86b"),6)
	_box(card,PAPER,6)
	draw_texture_rect(_paper,card,true,Color("fff2bc15"))
	_photo(_places[_park],Rect2(60,114,698,359))
	var stop:Dictionary=Trip.STOPS[_park]
	_box(Rect2(78,131,152,36),Color("102f39ec"),18)
	_ink("COURSE",94,154,14,PAPER)
	_ink("%02d"%(_park+1),174,155,18,AMBER,true,1)
	_ink("/ 13",193,154,14,PAPER)
	_arrow(Vector2(60,294),false,_hover=="prev")
	_arrow(Vector2(758,294),true,_hover=="next")
	var status:="NATIONAL MONUMENT" if stop.code=="SUCR" else "NATIONAL PARK"
	_ink(stop.park.to_upper()+" "+status+"    /    "+stop.state.to_upper(),74,500,16,TEAL,false,0,492.)
	_ink(stop.title,72,551,49,INK,true,0,495.)
	_ink(stop.trail,75,581,18,Color("375b58"),false,0,364.)
	_ink("3 LAPS",557,580,15,Color("a2462b"),false,2)
	var hot:=_hover=="grid"
	var position_label:="Start 12th" if get_tree().get_meta("rear_grid",false) else "Start 5th"
	_box(START_SLOT,AMBER if hot else INK,19,PAPER,1.6)
	_ink(position_label,94,443,18,INK if hot else PAPER,true)
	_cap("LT" if _pad else "F3",214,436,30.)
	for i in 3:
		for j in 5:
			draw_rect(Rect2(477+j*4,569+i*4,4,4),Color("a2462b") if (j+i)%2==0 else PAPER)
	for i in 13:draw_line(Vector2(580,487+i*8),Vector2(580,491+i*8),Color("b39c73"),1.5)
	if _etched.size()>1:
		draw_polyline(_etched,TEAL,3.4,true)
		_round(_etched[0],6.9,PAPER)
		_round(_etched[0],5.7,ORANGE)
		_round(_etched[0],2.1,PAPER)
	_ink("%.2f km / lap"%stop.distance,659,589,15,INK,false,1)
	_page()
	for i in _places.size():
		var r:=_stamp(i)
		var active:=i==_park
		var hovered:=_hover=="stop"+str(i)
		if active or hovered:r.position.y-=5.
		_box(Rect2(r.position+Vector2(1,4),r.size),Color("061f2b"),4)
		_box(r,AMBER if active else (PAPER if hovered else Color("87ac9e")),4)
		_photo(_places[i],r.grow(-4 if active else -2),Color.WHITE if active or hovered else Color("cfdadd"))
		if active:
			var p:=r.get_center()+Vector2(0,34)
			draw_colored_polygon(PackedVector2Array([p+Vector2(-7,5),p+Vector2(0,-2),p+Vector2(7,5)]),AMBER)

func _line(a:Vector2,b:Vector2,c:Color,w:=1.)->void:
	draw_line(a,b,c,w,true)

func _driver_panel()->void:
	var pop:=1.-smoothstep(0.,.25,_kart_age)
	# Illustration on the back half of the map, behind the real cutout.
	draw_texture_rect(_nightprint if _night else _sunset,Rect2(929,65,393,210),false)
	if _night:
		for i in 27:
			var star:=Vector2(990.+fposmod(i*91.56,310.),16.+fposmod(58.727*i,108.))
			var r:=1.+.62*sin(i*1.8+_clock*1.7)
			_round(star,r,PAPER)
			if i%6==3:
				_line(star-Vector2(0,4.*r),star+Vector2(0,4.*r),PAPER,1.)
				_line(star-Vector2(2.5*r,0),star+Vector2(2.5*r,0),PAPER,1.)
	_breeze()
	for i in 14:
		var x:=979.+i*22.
		var h:=19.+(27.+18.*cos(i*1.25))*(.64+.36*cos(i*.57))
		_tree(Vector2(x,227),h,Color("123c42"))
	_tree(Vector2(1241,229),91,INK)
	_tree(Vector2(1223,231),58,INK)
	_tree(Vector2(973,238),47,INK)
	_tree(Vector2(954,237),29,INK)
	_ink("DRIVER",813,116,14,AMBER)
	_cap("↑",899,110,26.,_hover=="back")
	_cap("↓",930,110,26.,_hover=="forward")
	_ink(Cast.NAMES[_driver],809.,175.,53,PAPER,true)
	_ink(SPECIES[_driver],814.,205.,20,MINT)
	_ink(["All-rounder","Quick start","High speed","Nimble","Fast drifts","Top speed","Agile","Drift expert","Quick recovery","Strong launch","Precise","Sprinter"][_driver],814.,281.,16,AMBER)
	_round(Vector2(831,240),18.,PAPER)
	_round(Vector2(831,240),16.,Color(Cast.TINTS[_driver][0]))
	_round(Vector2(831,240),14.,PAPER)
	_ink(NUMBERS[_driver],831,247,18,INK,true,1)
	_box(STUDIO,AMBER if _hover=="studio" else INK,17,AMBER,1)
	_ink("Studio",867,246,18,INK if _hover=="studio" else PAPER,true)
	_cap("RS" if _pad else "Z",949,240,24.,_hover=="studio")
	if _karts[_driver]:
		var x:=1110.+pop*27.
		var y:=141.-sin(pop*PI)*10.+sin(_clock*2.)*1.25
		_page(Vector2(1097.,249.),0.)
		for i in 5:
			var el:=PackedVector2Array()
			for j in 40:
				el.append(Vector2(cos(j*PI/20.)*(138-i*8),sin(j*PI/20.)*(19.-i*2.)))
			draw_colored_polygon(el,Color("0513203b"))
		_page()
		draw_texture_rect(_karts[_driver],Rect2(x-158,y-158,316,316),false)
	for i in Cast.NAMES.size():
		var center:=_slot(i)
		var hot:=_hover=="face"+str(i)
		var active:=i==_driver
		var r:=30.+(2. if active or hot else 0.)
		if hot:center.y-=3.
		_round(center+Vector2(0,3),r+1.,DEEP)
		_round(center,r,AMBER if active else (PAPER if hot else Color("507f78")))
		_round(center,r-(2. if not active else 3.),INK)
		_round(center,r-5.,Color("ffb337") if active else Color(COLORS[i]).lerp(INK,.08 if hot else .35))
		var d:=Vector2.ONE*(73. if active else 67.)
		if _portraits[i]:
			draw_texture_rect(_portraits[i],Rect2(center-d*.5,d),false)
		else:_ink(Cast.NAMES[i],center.x,center.y+5,16,PAPER,true,1,49.)
		if active:
			var tick:=center+Vector2(23,21)
			_round(tick,10.,INK)
			_round(tick,8.5,AMBER)
			draw_polyline(PackedVector2Array([tick+Vector2(-4,0),tick+Vector2(-1,3),tick+Vector2(5,-4)]),INK,2.5,true)

func _sun(at:Vector2)->void:
	_round(at,7.,AMBER)
	for i in 8:
		var d:=Vector2.from_angle(i*TAU/8.)
		_line(at+10.*d,at+14.*d,AMBER,2.5)

func _cloud(p:Vector2,ink:Color)->void:
	_round(p+Vector2(-8.,1.),5.,ink)
	_round(p+Vector2(-1.,-2.),8.,ink)
	_round(p+Vector2(8.,0.),6.,ink)
	draw_rect(Rect2(p+Vector2(-8,0),Vector2(16,6)),ink)

func _condition()->void:
	for entry in [[LEFT,"time"],[RIGHT,"weather"],[BADGES,"items"]]:
		var hot:bool=_hover==entry[1]
		_box(entry[0],Color("1b5254") if hot else INK,10,AMBER if hot else Color("50827b"),2)
	var morning:=Vector2(839,476)
	if _night:
		_round(morning,11.,PAPER)
		_round(morning+Vector2(5,-4),9.,Color("1b5254") if _hover=="time" else INK)
		_round(morning+Vector2(10,-9),2.,AMBER)
	else:_sun(morning)
	_ink("Night" if _night else "Day",864,483,20)
	_cap("LB" if _pad else "N",981,476,31)
	var p:=Vector2(1053,474)
	var mode:=Forecast.mode(Trip.STOPS[_park].code,_weather)
	if _weather==0:
		_sun(p+Vector2(1,1))
	elif mode=="Snow":
		for i in 6:
			var d:=Vector2.from_angle((i+.5)*PI/3)
			_line(p,p+d*14.,PAPER,2.)
			for side in [-1,1]:_line(p+d*7.,p+d*10.+d.orthogonal()*side*4.,PAPER,2.)
	elif mode=="Rain":
		_cloud(p+Vector2(0,-1),MINT)
		for i in 3:
			var drop:=p+Vector2(7.*(i-1),8)
			_line(drop,drop+Vector2(-3,5),MINT,2.)
	else:
		_cloud(p,PAPER)
		_line(p+Vector2(-11,10),p+Vector2(10,10),MINT,2.)
	if _weather==1:
		_ink("LOCAL",1077,471,11,AMBER)
		_ink(mode,1077,491,18,PAPER,false,0,104.)
	else:_ink(mode,1077,483,20)
	_cap("RB" if _pad else "F",1205,476,31)
	_cap("X" if _pad else "I",837,546,26)
	var format:="Full race" if _items else "Boosts only" if _boosts else "Driving only"
	_ink(format,860,552,17,AMBER if _items else MINT,false,0,99.)
	for i in POWER.size():
		var hot:=_hover=="token"+str(i)
		var d:=Vector2.ONE*(45 if hot else 35)
		draw_texture_rect(Badges.texture(i),Rect2(_badge(i)-d*.5-Vector2(0,3 if hot else 0),d),false,Color.WHITE if _items or hot else Color("ffffff56"))

func _actions()->void:
	var active:=_hover=="race"
	var watch:=_hover=="watch"
	var go:=RACE
	var see:=WATCH
	if watch:see.position.y-=3.
	if active:go.position.y-=3.
	for button in [WATCH,RACE]:
		var floor_box:Rect2=button
		floor_box.position.y+=6.
		_box(floor_box,Color("a84522") if button==RACE else Color("0a1e2a"),12)
	_box(see,TEAL if watch else PINE,12,PAPER if watch else MINT,2)
	_cap("Y" if _pad else "Tab",851,see.position.y+36.,43)
	_ink("Watch",886,see.position.y+45.,25,PAPER,true)
	_box(go,Color("ffd46b") if active else AMBER,12,Color("ffe18a"),2)
	# A chequered edge like an enamel lap counter.
	for i in 4:
		for j in 6:
			if (j+i)%2==0:
				draw_rect(Rect2(1185+9*i,go.position.y+10+j*9,9,9),Color("af4b2445"))
	_box(Rect2(1011,go.position.y+23.,55,27),INK,5)
	_ink("A" if _pad else "Enter",1038.,go.position.y+41.,15,PAPER,false,1)
	_ink("Race",1081.,go.position.y+49.,37,INK,true)
	draw_polyline(PackedVector2Array([Vector2(1195,go.position.y+25.),Vector2(1206,go.position.y+36.),Vector2(1195,go.position.y+47.)]),INK,5.,true)

func _tip()->void:
	var label:=""
	var secondary:=""
	var p:=_mouse
	if _hover.begins_with("token"):
		var id:=int(_hover.substr(5))
		label=POWER[id]
		secondary=WHAT[id]
		p=_badge(id)+Vector2(0,-20)
	elif _hover.begins_with("face"):
		var id:=int(_hover.substr(4))
		label=Cast.NAMES[id]+"   •   "+SPECIES[id]
		p=_slot(id)-Vector2(0,29)
	elif _hover.begins_with("stop"):
		var id:=int(_hover.substr(4))
		label=Trip.STOPS[id].park
		p=_stamp(id).get_center()-Vector2(0,30)
	elif _hover=="rivals":
		label="Rivals"
		secondary=["Room to learn the course.","Close racing and tactical passes.","Precise lines and late overtakes."][_level]
		p=Vector2(1115,156)
	elif _hover=="items":
		label="Race format"
		secondary="Mystery items and earned boosts." if _items else "Earn boosts from drifts, drafts and passes." if _boosts else "Just steering, drifting and slipstreams."
	elif _hover=="watch":
		label="Auto drive"
		secondary="Press "+("D-pad down" if _pad else "G")+" while racing to take the wheel."
	elif _hover=="weather":
		label="Weather"
		secondary="Fair   /   Local   /   Rain   /   Snow"
	if label=="":return
	var w:=maxf(BLOCK.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x,BLOCK.get_string_size(secondary,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+32.
	var x:=clampf(p.x,22.+.5*w,1258.-.5*w)
	var y:=p.y-17.
	var h:=65. if secondary!="" else 40.
	_box(Rect2(x-w*.5,y-h,w,h),Color("071e29fa"),9,MINT,1)
	_ink(label,x,y-h+26.,16,AMBER,false,1)
	if secondary!="":_ink(secondary,x,y-14,15,PAPER,false,1)

func _guide()->void:
	draw_rect(Rect2(_convert(Vector2.ZERO),size/_zoom()),Color("041520cd"))
	_box(Rect2(124,67,1032,586),PAPER,16)
	_box(Rect2(132,75,1016,570),Color.TRANSPARENT,12,Color("c3ae81"),2)
	draw_texture_rect(_crest,Rect2(160,90,88,62),false)
	_ink("Controls",262,138,42,INK,true)
	if _boosts:_ink("Hold a drift through a turn. Release for a kick at levels 1, 2 or 3.",478,132,16,TEAL,false,0,491.)
	_ink("Close",1003,127,18,TEAL)
	_cap("B" if _pad else "Esc",1090,120,50)
	var left:=[
		["Accelerate","W","A"],["Brake / reverse","S","B"],["Steer","A D","Left stick"],
		["Hop • hold to drift","Space","R / RB"],["Use an item","E","L / LB"],["Boost","Shift","ZL / ZR / Y"],
		["Auto drive","G","D-pad ↓"],["Pause","P / Esc","Start"],["Look around","Drag / arrows","Right stick"]
	]
	if not _items:left[4]=["Map","M","View"]
	if not _boosts:left[5]=["Auto gas","T","D-pad →"]
	var right:=[
		["Course","←   →","D-pad ← →"],["Driver","↑   ↓","D-pad ↑ ↓"],["Day or night","N","LB"],
		["Forecast","F","RB"],["Race format","I","X"],["Race","Enter","A"],["Watch","Tab","Y"],["Controls","F1","Start"],["All courses","C","Back"]
	]
	for j in 2:
		var x:=165.+497.*j
		_ink("ON THE ROAD" if j==0 else "BEFORE THE RACE",x,191,16,TEAL)
		_ink("KEYBOARD",x+291,191,14,TEAL,false,2)
		_ink("GAMEPAD",x+454,191,14,TEAL,false,2)
		_line(Vector2(x,204),Vector2(x+454,204),APRICOT,3.)
		var entries:=left if j==0 else right
		for i in entries.size():
			var y:=235.+38.*i
			_ink(entries[i][0],x,y,18,INK)
			_ink(entries[i][1],x+291,y,18,TEAL,true,2)
			_ink(entries[i][2],x+454,y,18,TEAL,true,2)
			_line(Vector2(x,y+11),Vector2(x+454,y+11),Color("d7c4a0"))
	_ink("X   Look back       R / R3   Center       Z / ↑   Change view",165,586,17,TEAL)
	_ink("T   Auto gas     F2   Restart      B   Leave when paused",165,616,16,INK)
	_ink("E   /   RT     Explore          P   /   L3     Item guide",661,586,17,TEAL)
	_ink("Q / B   Rivals       F3 / LT   Start 5th or 12th",661,616,16,INK)

func _draw()->void:
	if _places.is_empty() or _zoom()<=.001:return
	_background()
	_postcard()
	_driver_panel()
	_condition()
	_actions()
	_box(RIVALS,INK,21,AMBER if _hover=="rivals" else MINT,1)
	_ink("Rivals",1015,50,18,PAPER)
	_ink(LEVELS[_level],1083,50,18,AMBER,true)
	_cap("B" if _pad else "Q",1200,43,32.)
	_box(WALK,AMBER if _hover=="walk" else INK,24,PAPER,2)
	_ink("Explore",601,156,23,INK if _hover=="walk" else PAPER,true)
	_cap("RT" if _pad else "E",711,148,33)
	if _exploring:_trail_guide()
	elif _help:_guide()
	elif _powers:_power_guide()
	elif _atlas:_index()
	else:_tip()

func _breeze()->void:
	if _weather==0:return
	var climate:=Forecast.mode(Trip.STOPS[_park].code,_weather)
	var rain:=climate=="Rain" or climate=="Sun shower"
	var snow:=climate=="Snow" or climate=="Gypsum drift"
	var mist:=climate.ends_with("mist") or climate=="Sea fog" or climate=="Steam"
	var leaf:=climate=="Leaf fall"
	for i in (5 if mist else (43 if rain or snow else 18)):
		var k:=fposmod(i*.784,1.)
		var y:=fposmod(i*17.61+_clock*((201. if rain else 31.)+12.*k),175.)
		var x:=fposmod(i*39.693+_clock*(-49.+12.*k + (37. if snow else 0.)),296.)
		var opacity:=sin(PI*x/296.)*sin(PI*y/175.)
		var p:=Vector2(x+983.,y+21.)
		if rain:_line(p,p+Vector2(-3.,12.),Color("defcfa")*(.4+.52*k)*Color(1.,1.,1.,opacity),1.65)
		elif snow:_round(p+Vector2(sin(i+_clock)*5.,0),1.4+k*1.9,Color(1.,1.,.92,opacity*.95))
		elif mist:_line(p-Vector2(38.,0.),p+Vector2(38.,0.),Color(.8,.88,1.,opacity*.6),3.+3.*k)
		elif leaf:
			var a:=Vector2.from_angle(i*5.7+_clock*1.7)*6.
			var b:=a.orthogonal()*.47
			draw_colored_polygon(PackedVector2Array([p+a,p+b,p-a,p-b]),Color(1.,.28+k*.45,.13,opacity))
		else:
			_line(p,p+Vector2(8.+11.*k,1.),Color(1.,.73,.42,opacity*.68),2.)

func _card(i:int)->Rect2:
	if i==12:return Rect2(63,583,1154,83)
	return Rect2(63+(i%4)*292,103+160*floori(i/4.),278,147)

func _index()->void:
	draw_rect(Rect2(_convert(Vector2.ZERO),size/_zoom()),Color("031620db"))
	_box(Rect2(30,22,1220,676),INK,20,MINT,2)
	draw_texture_rect(_paper,Rect2(40,32,1200,656),true,Color("fff2bc0c"))
	draw_texture_rect(_crest,Rect2(59,32,73,53),false)
	_ink("All courses",146,73,35,PAPER,true)
	_ink("12 NATIONAL PARKS     /     1 NATIONAL MONUMENT",366,68,15,MINT)
	_ink("Close",1089,69,18,PAPER)
	_cap("B" if _pad else "Esc",1186,62,49.)
	for i in Trip.STOPS.size():
		var stop:Dictionary=Trip.STOPS[i]
		var hot:=i==_focus
		var card:=_card(i)
		var p:=card.position
		if hot:_box(card.grow(5.),AMBER,10)
		_box(card,PAPER,6)
		var hero:=Rect2(p+Vector2(6,6),Vector2(266,85))
		if i==12:hero.size.y=71.
		_photo(_places[i],hero)
		_box(Rect2(p+Vector2(12,12),Vector2(36,24)),INK,6)
		_ink("%02d"%(i+1),p.x+30,p.y+30,16,AMBER if hot else PAPER,true,1)
		if i==12:
			_ink("BONUS",p.x+297,p.y+35,18,Color("af4b24"))
			_ink("MONUMENT",p.x+297,p.y+57,14,Color("af4b24"))
			_ink(stop.park+"   /   "+stop.state,p.x+435,p.y+35,22,INK,true)
			_ink(stop.title+"    •    "+stop.trail,p.x+435,p.y+60,16,TEAL)
			_ink("%.2f km"%stop.distance,p.x+1106,p.y+48,19,INK,true,2)
		else:
			_ink(stop.park,p.x+13,p.y+116,21,INK,true,0,255.)
			_ink(stop.title,p.x+14,p.y+137,14,TEAL,false,0,182.)
			_ink("%.2f km"%stop.distance,p.x+263,p.y+137,14,INK,true,2)
		if i==_park:
			var c:=hero.end-Vector2(21.,hero.size.y-21.)
			_round(c,14.,INK)
			_round(c,11.,AMBER)
			draw_polyline(PackedVector2Array([c+Vector2(-6,-1),c+Vector2(-2,4),c+Vector2(6,-5)]),INK,3.,true)

func _power_guide()->void:
	draw_rect(Rect2(_convert(Vector2.ZERO),size/_zoom()),Color("031620cc"))
	_box(Rect2(238,57,804,606),PAPER,16)
	_box(Rect2(246,65,788,590),Color.TRANSPARENT,12,Color("c3ae81"),2)
	_ink("Trail items",282,125,40,INK,true)
	_ink("Close",898,119,18,TEAL)
	_cap("B" if _pad else "Esc",982,113,50)
	draw_texture_rect(Badges.texture(Badges.MYSTERY),Rect2(282,134,32,32),false)
	_ink("Pick up a random item. Press "+("L / LB" if _pad else "E")+" to use it. Aurora Run is available in 7th–12th.",325,156,18,TEAL,false,0,671.)
	for i in POWER.size():
		var y:=210.+64.*i
		_line(Vector2(280,y-32),Vector2(996,y-32),Color("d7c4a0"))
		draw_texture_rect(Badges.texture(i),Rect2(282,y-25,50,50),false)
		_ink(POWER[i],354,y+7,23,INK,true)
		_ink(WHAT[i],548,y+6,18,TEAL,false,0,447.)

func _entry_title()->String:
	if _entry[_focus]==0:return ""
	return VisitorField.BEARINGS[COVER[_focus]].keys()[_entry[_focus]-1]

func _trail_box(i:int)->Rect2:
	return Rect2(65+i*392,131,367,324)

func _mode_box(i:int)->Rect2:
	return Rect2(65.+i*201.,584,190,63)

func _trail_guide()->void:
	# All three photographs are rendered from the actual trail cameras.
	draw_rect(Rect2(_convert(Vector2.ZERO),size/_zoom()),Color("092732f9"))
	_ink("Explore",62,79,57,PAPER,true)
	_ink("Choose a park",287,78,24,MINT)
	_ink("Drive or walk to play Lost & Found and earn patches. Follow park rules when visiting in person.",66,111,19,PAPER)
	_box(Rect2(1081,42,134,48),PINE,24,AMBER if _hover=="walk" else MINT,1)
	_ink("Back",1103,73,19,PAPER)
	_cap("B" if _pad else "Esc",1181,66,41)
	for i in 3:
		var stop:Dictionary=Trip.STOPS[VISITS[i]]
		var b:=_trail_box(i)
		var focus:=_focus==i
		var hot:=_hover=="trail"+str(i)
		var x:=b.position.x
		_box(b,AMBER if focus else PAPER,10,AMBER if focus or hot else MINT,3)
		if _trails[i]:_photo(_trails[i],Rect2(x+8,139,351,196))
		var dx:=.0
		for j in 3:
			if _sewn[i]&(1<<j):
				_patch_art.patch(Vector2(x+39.+dx,303.),22.,COVER[i],j)
				dx+=42.
		_box(Rect2(x+20,151,145,29),INK,15)
		_ink("%.2f km across"%(VisitorField.WIDTH[COVER[i]]*.001),x+92,172,16,PAPER,false,1)
		_ink(stop.state.to_upper(),x+22,362,15,PINE)
		_ink(stop.park,x+20,402,39,INK,true)
		_ink(["Hidden Valley","Hoh Rain Forest","Yosemite Valley"][i],x+22,433,20,PINE)
		if focus:
			_round(Vector2(x+330,383),19,INK)
			draw_polyline(PackedVector2Array([Vector2(x+321,382),Vector2(x+328,389),Vector2(x+340,376)]),PAPER,4.,true)
	if _travel==GUIDED:
		_ink(Trip.STOPS[VISITS[_focus]].trail,65,514,30,AMBER,true)
		_ink("Five guided views     /     Take over at any point",1214,514,22,MINT,false,2)
	else:
		var entry:=_entry_title()
		var title:String=Trip.STOPS[VISITS[_focus]].trail if entry.is_empty() else entry
		var count:int=VisitorField.BEARINGS[COVER[_focus]].size()+1
		_ink("Start at",65,519,25,MINT,true)
		_box(Rect2(229,483,527,58),PINE,12)
		_arrow(ORIGIN_LEFT.get_center(),false,_hover=="earlier")
		_arrow(ORIGIN_RIGHT.get_center(),true,_hover=="later")
		_cap("LB" if _pad else "[",282,511,37)
		_cap("RB" if _pad else "]",705,511,37)
		_ink(title,494,520,25,PAPER,true,1,371.)
		_ink("%d / %d"%[_entry[_focus]+1,count],831,519,18,MINT,false,1)
		_box(START_MAP,PINE,10,AMBER if _hover=="start_map" else MINT,2)
		_cap("X" if _pad else "M",948,511,37)
		_ink("Choose on map",1081,520,23,PAPER,true,1)
	draw_line(Vector2(65,562),Vector2(1217,562),Color("467072"),1.)
	for i in VISIT_MODES.size():
		var selected:=_travel==i
		var b:=_mode_box(i)
		var hot:bool=_hover==VISIT_MODES[i]
		_box(b,PAPER if selected else PINE,10,AMBER if hot else PAPER if selected else MINT,2)
		_ink(["Free drive","On foot","Guided visit"][i],b.get_center().x,624,24,INK if selected else PAPER,true,1)
	var tip:=[
		"A   Gas     B   Brake / reverse     Right stick   Look     View   Map     LB   Lost & Found     Hold LB   Fly" if _pad else "W S   Drive and reverse      A D   Steer      Drag to look      V   Walk      M   Map      Tab   Free camera      L   Lost & Found",
		"Left stick   Walk     Right stick   Look     L3   Drive     View   Map     LB   Lost & Found     Hold LB   Fly" if _pad else "W A S D   Walk      Shift   Run      Drag to look      V   Drive      M   Map      Tab   Free camera      L   Lost & Found",
		"The guide pauses at five views. Move any time to take over."
	]
	_ink(tip[_travel],65,685,19,PAPER)
	_ink("← →   Park    ↑ ↓   Mode",779,623,18,MINT,false,1)
	_box(Rect2(904,584,313,63),Color("ffd46b") if _hover=="depart" else AMBER,10)
	_cap("A" if _pad else "Enter",955,615,53)
	_ink("Start exploring",1003,625,27,INK,true)

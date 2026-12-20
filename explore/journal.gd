extends Control
## Field map and compass share one projected, north-up coordinate system.
const INK:=Color("102f36")
const FIR:=Color("134f4c")
const NIGHT:=Color("0a242cee")
const CREAM:=Color("fff2d3")
const SEA:=Color("a4dbc1")
const GOLD:=Color("ffbc47")
const RUST:=Color("ad401f")
const BLACK:=preload("res://Lato-Black.ttf")
const SLANT:=preload("res://Lato-HeavyItalic.ttf")
const PAGE:=Vector2(1280,720)
const RESUME:=Rect2(356,471,176,52)
const PHOTO:=Rect2(542,471,176,52)
const EXIT:=Rect2(728,471,193,52)
const MAP:=Rect2(808,26,124,46)
const SNAP:=Rect2(942,26,177,46)
const BACK:=Rect2(1129,26,122,46)
const PREV:=Rect2(922,617,62,57)
const NEXT:=Rect2(1186,617,62,57)
const ACTION:=Rect2(993,617,184,57)
const CLOSE:=Rect2(1090,44,136,43)
const SKY:=Rect2(832,643,174,44)
const PIN_HERE:=Rect2(896,643,138,44)
const LAND:=Rect2(1044,643,211,44)
const MODE:=Rect2(1015,643,113,44)
const AUTO:=Rect2(1137,643,118,44)
const MINI:=Rect2(28,540,148,148)
const ATLAS:=Rect2(44,46,600,600)
const CAMP:=Rect2(687,520,111,42)
const HOME:=Rect2(806,520,106,42)
const PREVIOUS:=Rect2(920,520,163,42)
const CLEAR:=Rect2(1091,520,136,42)
const LESS:=Rect2(539,60,40,40)
const MORE:=Rect2(588,60,40,40)
const RESET:=Rect2(450,60,80,40)
const Rover=preload("rover.gd")
const INFO:=Rect2(48,629,165,48)
var pointer:=Vector2(-1,-1)
var v:Node
var relief:ImageTexture
var pins:=PackedVector2Array()
var z:=1.
var origin:=Vector2.ZERO
var panels:={}
var cards:Array[PackedStringArray]=[]
var bounds:Rect2
var area:Rect2
var pad_target:=false
var panning:=false
var pan_begin:=Vector2.ZERO
var pan_keep:=Vector2.ZERO
var pan_moved:=false
var scale_m:=1.
var level:=1.
var labels:={}
var circuit:=PackedVector2Array()
var dispatch:=preload("dispatch.gd").new()

func build(visit:Node)->void:
	v=visit
	dispatch.setup(self)
	relief=v.trail.ground.field.relief
	bounds=v.trail.ground.bounds
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	_center(bounds.get_center())
	for i in range(0,v.trail.path.size(),24):
		circuit.append(Rover.flat(v.trail.path[i])/v.trail.scale_m)
	circuit.append(circuit[0])
	for stop in v.stops:
		var lines:=PackedStringArray([""])
		for word:String in stop.note.split(" "):
			var line:=(lines[-1]+" "+word).strip_edges()
			if BLACK.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x>778.:lines.append(word)
			else:lines[-1]=line
		cards.append(lines)

func _center(point:Vector2)->void:
	var window:=bounds.size/level
	var lower:=bounds.position+window*.5
	var upper:=bounds.end-window*.5
	area=Rect2(point.clamp(lower,upper)-window*.5,window)
	scale_m=ATLAS.size.x/window.x
	pins.clear()
	# Numbered medallions stay clickable when the five lookouts
	# cluster around the player. The leader goes to the surveyed point.
	var avoid:=PackedVector2Array([_map_point(v.here())])
	for i in (4 if dispatch.opened else v.stops.size()):
		var spot:=_map_point(dispatch.map_point(i) if dispatch.opened else v.spot(i))
		var at:=spot
		if ATLAS.has_point(spot):
			at=_spread(spot,avoid)
			avoid.append(at)
		pins.append(at)
	_layout_labels()

func _spread(point:Vector2,avoid:PackedVector2Array)->Vector2:
	var clip:=ATLAS.grow(-19.)
	var out:=point
	var best:=INF
	for r in range(0,101,5):
		if r>=best+2.:break
		for j in (1 if r==0 else 16):
			var candidate:=(point+Vector2.RIGHT.rotated(j*PI/8.)*r).clamp(clip.position,clip.end)
			if MORE.grow(18.).has_point(candidate) or LESS.grow(18.).has_point(candidate) or RESET.grow(18.).has_point(candidate):continue
			if candidate.x<103. and (candidate.y<104. or candidate.y>586.):continue
			var d:=candidate.distance_to(point)
			if d>=best:continue
			var room:=true
			for p in avoid:
				if p.distance_squared_to(candidate)<38.*38.:
					room=false
					break
			if not room:continue
			out=candidate
			best=d
	return out

func _layout_labels()->void:
	# Leave the five numbered views and zoom buttons operable at every
	# scale. Reflow toward the interior when a path is near the map edge.
	labels.clear()
	var used:=[Rect2(50,52,54,51),Rect2(442,52,193,56),Rect2(48,589,142,51)]
	for p in pins:used.append(Rect2(p-Vector2.ONE*20.,Vector2.ONE*40.))
	var pos:=_map_point(v.here())
	used.append(Rect2(pos-Vector2.ONE*23.,Vector2.ONE*46.))
	var names:Dictionary=v.trail.ground.field.labels
	for title:String in names:
		var dot:=_map_point(names[title])
		if ATLAS.has_point(dot):used.append(Rect2(dot-Vector2.ONE*6.,Vector2.ONE*12.))
	for title:String in names:
		var point:=_map_point(names[title])
		if not ATLAS.grow(-9.).has_point(point):continue
		var w:=ceilf(BLACK.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+20.
		var half:=Vector2(w*.5,14.)
		var side:float=1. if point.x<ATLAS.get_center().x else -1.
		var options:=[Vector2(side*(half.x+14.),0.),Vector2(-side*(half.x+14.),0.),Vector2(0.,-33.),Vector2(0.,33.)]
		for height:float in [38.,60.,83.,108.]:
			for offset:float in [side*(half.x+14.),-side*(half.x+14.),.0]:
				options.append(Vector2(offset,height))
				options.append(Vector2(offset,-height))
		for shift:Vector2 in options:
			var c:=(point+shift).clamp(ATLAS.position+half+Vector2.ONE*9.,ATLAS.end-half-Vector2.ONE*9.)
			var b:=Rect2(c-half,half*2.)
			if b.grow(8.).has_point(point):continue
			if used.any(func(r):return r.intersects(b.grow(4.))):continue
			labels[title]=b
			used.append(b)
			break

func _label(p:Vector2)->String:
	for title:String in labels:
		var point:=_map_point(v.trail.ground.field.labels[title])
		if labels[title].has_point(p) or p.distance_to(point)<9.:return title
	return ""

func _draw_labels()->void:
	var hover:=_label(pointer)
	for title:String in labels:
		var src:Vector2=v.trail.ground.field.labels[title]
		var pt:=_map_point(src)
		var b:Rect2=labels[title]
		var hot:=hover==title or src.is_equal_approx(v.pin)
		var ink:=GOLD if hot else CREAM
		draw_line(pt,b.get_center(),INK,3.5,true)
		draw_line(pt,b.get_center(),ink,1.5,true)
		draw_circle(pt,6.,INK,true,-1.,true)
		draw_circle(pt,3.5,ink,true,-1.,true)
		box(b.grow(1.5),INK,6)
		box(b,ink,5)
		words(title,b.get_center().x,b.get_center().y+5,15,INK,false,1,b.size.x-11.)

func open_map()->void:
	level=1.
	_center(bounds.get_center())
	pad_target=false
	panning=false
	pan_moved=false

func _map_point(p:Vector2)->Vector2:return (p-area.position)*scale_m+ATLAS.position
func project(p:Vector3)->Vector2:return _map_point(Rover.flat(p)/v.trail.scale_m)
func world(p:Vector2)->Vector2:return (p-ATLAS.position)/scale_m+area.position
func convert(p:Vector2)->Vector2:return (p-origin)/maxf(.001,z)
func _row(i:int)->Rect2:return Rect2(687,196+i*55,540,48)

func on_line(p:Vector2)->float:
	if not ATLAS.has_point(p):return -1.
	var near:Vector4=v.trail.ground.nearest(world(p))
	return near.w if near.z*scale_m<6. else -1.

func zoom(at:Vector2,direction:float)->void:
	var focus:=at if ATLAS.has_point(at) else ATLAS.get_center()
	var target:=world(focus)
	if not at.is_finite() and level==1.:target=v.here()
	level=clampf(level*pow(1.55,direction),1.,8.)
	_center(target-(focus-ATLAS.get_center())*bounds.size.x/(level*ATLAS.size.x))

func _choose(p:Vector2,travel:bool)->void:
	if not ATLAS.has_point(p):return
	if dispatch.opened:
		dispatch.select_at(p,travel)
		return
	var title:=_label(p)
	var pos:Vector2=v.trail.ground.field.labels[title] if not title.is_empty() else world(p)
	v.time_left=.0
	if travel:
		v.travel_to(pos)
		return
	var s:=on_line(p) if title.is_empty() else -1.
	if s>=0.:
		v.relocate(s)
		v.mark("On the guided trail")
		return
	if v.pin.is_finite() and v.pin.distance_to(pos)*scale_m<=12.:
		v.pin=Vector2.INF
		return
	if v.trail.ground.field.deep(pos):
		v.mark("Choose a spot on land")
		return
	v.pin=pos

func map_input(e:InputEvent,p:Vector2)->void:
	pad_target=false
	if e is InputEventMouseMotion:
		if not panning:return
		var delta:=p-pan_begin
		if delta.length_squared()>20.:pan_moved=true
		if pan_moved:_center(pan_keep-delta/scale_m)
	elif e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT and not e.pressed:
			if panning and not pan_moved:_choose(p,false)
			panning=false
			return
		if not e.pressed or not ATLAS.has_point(p):return
		match e.button_index:
			MOUSE_BUTTON_WHEEL_UP:zoom(p,1.)
			MOUSE_BUTTON_WHEEL_DOWN:zoom(p,-1.)
			MOUSE_BUTTON_RIGHT:_choose(p,true)
			MOUSE_BUTTON_LEFT:
				panning=true
				pan_begin=p
				pan_keep=area.get_center()
				pan_moved=false

func map_stick(dt:float,stick:Vector2)->void:
	if stick.length_squared()<.008:return
	if not pad_target:
		pad_target=true
		pointer=_map_point(v.here()).clamp(ATLAS.position+Vector2.ONE*12.,ATLAS.end-Vector2.ONE*12.)
	v.pad_ui=true
	var next:=pointer+stick*dt*422.*lerpf(.2,1.,stick.length())
	pointer=next.clamp(ATLAS.position+Vector2.ONE*5.,ATLAS.end-Vector2.ONE*5.)
	if next!=pointer:_center(area.get_center()+(next-pointer)/scale_m)

func select_cursor(travel:=false)->void:
	if dispatch.opened:
		dispatch.select_at(pointer,travel)
		return
	if pad_target:
		var number:=_which(pointer)
		if number>=0 and not travel:v.show_stop(number)
		else:_choose(pointer,travel)
	else:v.show_stop(v.index)

func _which(p:Vector2)->int:
	var near:=-1
	var best:=17.
	for i in pins.size():
		if _row(i).has_point(p):return i
		if not ATLAS.has_point(p) or not ATLAS.has_point(pins[i]):continue
		var d:=pins[i].distance_to(p)
		if d<best:
			best=d
			near=i
	return near

func hit(p:Vector2)->int:
	if v.paused:
		if RESUME.has_point(p):return KEY_ENTER
		if PHOTO.has_point(p) and not v.mode_map:return KEY_O
		if EXIT.has_point(p):return KEY_B
		return KEY_NONE
	var radio_key:=dispatch.hit(p)
	if radio_key:return radio_key
	if v.mode_map:
		if CLOSE.has_point(p):return KEY_M
		if not dispatch.opened:
			if CAMP.has_point(p):return KEY_G
			if HOME.has_point(p):return KEY_T
			if PREVIOUS.has_point(p) and not v.previous.is_empty():return KEY_U
			if CLEAR.has_point(p):return KEY_X
		if MORE.has_point(p):return KEY_EQUAL
		if LESS.has_point(p):return KEY_MINUS
		if RESET.has_point(p):return KEY_R
		if dispatch.opened:return KEY_NONE
		var index:=_which(p)
		if index>=0:return KEY_1+index
		return 0
	if MAP.has_point(p):return KEY_M
	if SNAP.has_point(p):return KEY_O
	if BACK.has_point(p):return KEY_ESCAPE
	if v.roaming:
		if MINI.has_point(p):return KEY_M
		if v.survey:
			if PIN_HERE.has_point(p):return KEY_SPACE
			if LAND.has_point(p):return KEY_ENTER
			return 0
		if SKY.has_point(p):return KEY_TAB
		if MODE.has_point(p):return KEY_V
		if AUTO.has_point(p):return KEY_G
		return 0
	if PREV.has_point(p):return KEY_Q
	if NEXT.has_point(p):return KEY_E
	if ACTION.has_point(p):return KEY_SPACE if v.running else KEY_ENTER
	if v.selected<0 and INFO.has_point(p):return KEY_V
	return 0

func box(b:Rect2,col:Color,r:=12)->void:
	var id:=Vector2i(col.to_rgba32(),r)
	if not panels.has(id):
		var style:=StyleBoxFlat.new()
		style.bg_color=col
		style.set_corner_radius_all(r)
		style.corner_detail=8
		panels[id]=style
	draw_style_box(panels[id],b)

func words(t:String,x:float,y:float,h:int,col:=CREAM,slant:=false,anchor:=0,limit:=0.)->void:
	var font:Font=SLANT if slant else BLACK
	var px:=maxi(6,roundi(h*z))
	var w:=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	while limit>0. and w>limit*z and px>6:
		px-=1
		w=font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_set_transform(origin)
	draw_string(font,Vector2(x*z-w*anchor*.5,y*z).round(),t,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)
	draw_set_transform(origin,0.,Vector2.ONE*z)

func button(b:Rect2,name_:String,key:String,primary:=false)->void:
	var c:=b.get_center()
	var hot:bool=b.has_point(pointer)
	box(b,GOLD if hot else CREAM if primary else NIGHT,12)
	var color:=INK if hot or primary else CREAM
	var w:=maxf(26.,BLACK.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+12.)
	box(Rect2(b.position.x+12,c.y-12,w,24),INK if color==INK else FIR,5)
	words(key,b.position.x+12+w*.5,c.y+5,13,CREAM,false,1)
	words(name_,c.x+7+w*.5,c.y+7,19,color,true,1,b.size.x-w-34)

func _pause_panel()->void:
	var pad:bool=v.pad_ui
	draw_rect(Rect2(-origin/z,size/z),Color("03191f88"))
	box(Rect2(316,155,648,410),NIGHT,24)
	words(v.park.park.to_upper(),358,205,17,GOLD)
	words("Explore paused",356,252,39,CREAM,true)
	var help:=[
		"A    Gas     B    Brake & reverse     L / R    Jump     ZL / ZR / Y    Boost",
		"Left stick    Steer        Right stick    Look        R3    Center",
		"X    Look back        ↑    View        ↓    Guide",
		"View    Map        Hold ↓    Lost & Found        Hold ↑    Fly"
	] if pad else [
		"W    Gas     S    Brake & reverse     A / D    Steer     Space    Jump",
		"Drag or arrows    Look        R    Center        X    Look back        Z    View",
		"V    Walk or drive        Shift    Boost        G    Guide        Tab    Fly",
		"M    Map        L    Lost & Found        N    Light        F    Weather"
	]
	for i in help.size():words(help[i],358,301+i*29,18,CREAM,false,0,550.)
	words("← / →    Light & weather        ↑ / ↓    Zoom" if pad else "Wheel or + / −    Zoom",358,435,17,SEA)
	button(RESUME,"Resume","A" if pad else "Enter",true)
	if not v.mode_map:button(PHOTO,"Postcard","X" if pad else "O")
	button(EXIT,"Leave park","B")

func _draw()->void:
	if not v or size.x<=0.:return
	z=minf(size.x/PAGE.x,size.y/PAGE.y)
	origin=(size-PAGE*z)*.5
	draw_set_transform(origin,0.,Vector2.ONE*z)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hit(pointer) or (v.mode_map and ATLAS.has_point(pointer)) else Input.CURSOR_ARROW)
	if v.paused:
		_pause_panel()
		return
	if v.mode_map:
		_map()
		return
	var pad:bool=v.pad_ui
	box(Rect2(28,26,448,46),NIGHT,23)
	var north:Vector3=-v.camera.basis.z
	var bearing:=posmod(roundi(rad_to_deg(atan2(north.x,-north.z))),360)
	var centre:=Vector2(55,49)
	draw_arc(centre,15.,0.,TAU,40,SEA,1.4,true)
	var n:=Vector2.UP.rotated(-deg_to_rad(bearing))
	draw_colored_polygon(PackedVector2Array([centre+n*12.,centre-n.orthogonal()*4.,centre+n.orthogonal()*4.]),GOLD)
	draw_colored_polygon(PackedVector2Array([centre-n*10.,centre-n.orthogonal()*4.,centre+n.orthogonal()*4.]),CREAM)
	words(v.park.park.to_upper(),84,55,16,GOLD)
	var place:String=v.park.trail
	if v.survey:place="Free camera"
	elif v.roaming and v.nearby.z>14.:
		var label:String=v.trail.ground.field.label_at(v.here(),38.)
		if label.is_empty():label=v.rover.street
		place=label if not label.is_empty() else ("Free drive" if v.has_kart else "On foot")
	words(place,450,56,20,CREAM,true,2,225.)
	button(MAP,"Map","View" if pad else "M")
	button(SNAP,"Postcard",("Start · X" if v.roaming and not v.survey else "X") if pad else "O")
	button(BACK,"Back" if v.survey else "Pause",("B" if v.survey else "Start") if pad else "Esc")
	if v.survey:
		_from_above(pad)
		return
	if v.roaming:
		_free(pad)
		dispatch.radio(pad)
		return
	if v.selected>=0:
		var i:int=v.selected
		var stop:Dictionary=v.stops[i]
		var y:=550.-maxi(0,cards[i].size()-2)*25.
		box(Rect2(29,y,840,694.-y),NIGHT,16)
		words("%02d   /   %02d"%[i+1,v.stops.size()],53,y+41,18,GOLD)
		words(stop.title,155,y+45,32,CREAM,true,0,422.)
		words(stop.source,844,y+41,15,SEA,false,2,243.)
		for j in cards[i].size():words(cards[i][j],54,y+81+26*j,20,CREAM,false,0,786.)
		if v.running:
			box(Rect2(55,677,784,3),FIR,1)
			box(Rect2(55,677,784*maxf(.0,v.hold/v.HOLD),3),GOLD,1)
	else:
		box(Rect2(29,603,840,91),NIGHT,16)
		button(INFO,"On foot" if v.has_kart else "Toy kart","L3" if pad else "V",true)
		var summary:="Guided visit" if v.running else "On your own"
		if v.complete:summary="Loop complete"
		words(summary,240,642,23,CREAM,true)
		var i:int=v.next_stop()
		var d:float=fposmod(v.stops[i].s-v.position_m,v.trail.length)
		var ahead:="Next   /   %s    ·    %d m"%[v.stops[i].title,roundi(d)]
		if v.complete:ahead="Pick a favorite view from the map."
		elif v.nearest()>=0 and not v.running and not pad:ahead="%s   /   %s to look"%[v.stops[v.nearest()].title,"Enter"]
		words(ahead,438,642,17,GOLD,false,0,402.)
		words("A    Take over     /     Right stick    Look     /     ↓    Guide" if pad else "W S  Move     /     Shift  Faster     /     Drag to look     /     Scroll to zoom",240,673,16,SEA,false,0,596.)
	var action:="Pause" if v.running else "Take over" if v.selected>=0 else "Guide me"
	if v.selected<0 and not v.running and v.nearest()>=0 and not pad:action="Look"
	if v.complete:action="Go again"
	var shortcut:="A" if v.selected>=0 and not v.running else "↓"
	button(ACTION,action,shortcut if pad else ("Space" if v.running else "Enter"),true)
	for side in [-1,1]:
		var b:=PREV if side<0 else NEXT
		box(b,FIR if b.has_point(pointer) else NIGHT)
		var c:=b.get_center()
		draw_polyline(PackedVector2Array([c+Vector2(-side*4,-10),c+Vector2(side*6,0),c+Vector2(-side*4,10)]),GOLD,4.,true)
	draw_string_hint("LB   /   RB     Change view" if pad else "Q   /   E     Change view",Vector2(1084,586))
	if v.time_left>0.:draw_string_hint(v.notice,Vector2(640,114),884.)
	elif v.selected>=0:
		draw_string_hint("A    Take over    /    ↓    Guide" if pad else "W A S D   Take over     /     G   Guide     /     Drag to look",Vector2(640,114),487.)

func draw_string_hint(s:String,p:Vector2,w:=265.)->void:
	box(Rect2(p-Vector2(w*.5,17),Vector2(w,34)),NIGHT,17)
	words(s,p.x,p.y+6,16,CREAM,false,1,w-25.)

func _arrow(c:Vector2,a:float,len_:float,color:Color)->void:
	var n:=Vector2.UP.rotated(a)
	var r:=n.orthogonal()
	draw_colored_polygon(PackedVector2Array([c+n*len_,c+(r*.67-n*.66)*len_,c-n*len_*.34,c-(r*.67+n*.66)*len_]),color)

func _dot(p:Vector2,i:int,big:bool,hot:=false)->void:
	var seen:bool=v.visited&(1<<i)!=0
	var r:=14. if big else 5.
	draw_circle(p,r+2.,CREAM,true,-1.,true)
	draw_circle(p,r,GOLD if hot else FIR if seen else INK,true,-1.,true)
	if big:words(str(i+1),p.x,p.y+6,16,INK if hot else CREAM,false,1)
	elif seen:draw_circle(p,2.,GOLD)

func _flag(c:Vector2,unit:float)->void:
	draw_line(c+Vector2(0.,2.),c+Vector2(0.,-23.)*unit,INK,5.*unit,true)
	var a:=c+Vector2(0.,-23.)*unit
	var b:=a+Vector2(18.,6.)*unit
	var d:=a+Vector2(0.,12.)*unit
	draw_polyline(PackedVector2Array([a,b,d]),INK,4.*unit,true)
	draw_colored_polygon(PackedVector2Array([a,b,d]),GOLD)
	draw_circle(c,4.*unit,INK)
	draw_circle(c,2.*unit,CREAM)

func _guide_ink(path:PackedVector2Array)->void:
	if path.size()<2:return
	draw_polyline(path,Color("eff2d4"),4.56,true)
	draw_polyline(path,Color("bb4829"),2.75,true)

func _map_at(panel:Rect2,window:Rect2,big:bool)->void:
	var scale_px:=panel.size.x/window.size.x
	draw_texture_rect_region(relief,panel,Rect2(window.position-bounds.position,window.size))
	var start:=panel.position-window.position*scale_px
	var clip:=panel.grow(-2.)
	if big:
		# Keep the thin loop distinct at full extent in every park.
		var arc:=PackedVector2Array()
		for sample in circuit:
			var p:=start+sample*scale_px
			if clip.has_point(p):arc.append(p)
			else:
				_guide_ink(arc)
				arc.clear()
		_guide_ink(arc)
	v.journey.draw(self,start,scale_px,clip,big)
	if big:_draw_labels()
	if not big or dispatch.opened:dispatch.markers(panel,start,scale_px,big)
	for i in (0 if big and dispatch.opened else v.stops.size()):
		var spot:Vector2=start+v.spot(i)*scale_px
		if (panel if big else panel.grow(-5.)).has_point(spot):
			if big and spot.distance_to(pins[i])>3.:
				draw_line(spot,pins[i],CREAM,4.,true)
				draw_line(spot,pins[i],INK,2.,true)
				draw_circle(spot,3.,INK,true,-1.,true)
			_dot(pins[i] if big else spot,i,big,big and (i==v.index or i==_which(pointer)))
	var here:Vector2=start+v.here()*scale_px
	if v.survey:
		if panel.grow(-7.).has_point(here):
			draw_circle(here,6.,INK)
			draw_circle(here,4.,CREAM)
		here=start+v.survey.point*scale_px
		if v.survey.target.is_finite():
			var to:Vector2=start+v.survey.target*scale_px
			if panel.grow(-5.).has_point(to):
				draw_line(here,to,NIGHT,1.6,true)
				draw_circle(to,4.,GOLD,true,-1.,true)
	if v.pin.is_finite():
		var mark:Vector2=start+v.pin*scale_px
		if panel.grow(-4.).has_point(mark):_flag(mark,1. if big else .68)
		elif not big:
			var dir:Vector2=(v.pin-(v.survey.point if v.survey else v.here())).normalized()
			var spot:Vector2=here
			for k in 56:
				if not panel.grow(-8.).has_point(spot+dir*3.):break
				spot+=dir*3.
			draw_circle(spot,6.,INK)
			draw_circle(spot,4.,GOLD)
	if panel.has_point(here):
		var angle:float=Rover.angle(Rover.flat(-v.camera.basis.z))
		var h:float=v.rover.heading if v.roaming and not v.survey else angle
		var length:=14. if big else 9.
		draw_arc(here,length*1.54,angle-2.13,angle-1.01,12,Color("0c6465cb"),3.,true)
		draw_circle(here,length*1.24,CREAM,true,-1.,true)
		draw_circle(here,length*1.11,INK,true,-1.,true)
		_arrow(here,h,length,GOLD)

func _from_above(pad:bool)->void:
	var eye:Vector2=v.survey.point
	var span:=Vector2.ONE*clampf(130.+v.survey.altitude*4.,165.,650.)
	var corner:Vector2=(eye-span*.5).clamp(bounds.position,bounds.end-span)
	box(MINI.grow(5.),NIGHT,8)
	_map_at(MINI,Rect2(corner,span),false)
	box(Rect2(33,545,23,23),NIGHT,12)
	words("N",44.5,561,13,CREAM,false,1)
	box(Rect2(28,495,150,36),NIGHT,11)
	words("%d m up"%roundi(v.survey.altitude),103,519,16,CREAM,true,1)
	var ready:bool=v.survey.landing.is_finite()
	var has_hit:bool=v.survey.target.is_finite()
	var c:=PAGE*.5
	draw_circle(c,10.,NIGHT,false,4.,true)
	draw_circle(c,10.,CREAM if has_hit else Color("fff2d398"),false,1.65,true)
	draw_circle(c,3.,GOLD if ready else NIGHT,true,-1.,true)
	var hint:="L   Fly      R   Look      LB / RB   Down / up      RT   Faster      B   Back"
	if not pad:hint="W A S D   Fly      Q / E   Down / up     Shift   Faster      Drag to look      Tab   Back"
	box(Rect2(215,644,660,43),NIGHT,12)
	words(hint,544,671,16,CREAM,false,1,626.)
	button(PIN_HERE,"Pin","Y" if pad else "Space")
	button(LAND,"Drive here" if v.has_kart else "Walk here","A" if pad else "Enter",ready)
	var label:="Aim at the ground"
	if has_hit:
		var title:String=v.trail.ground.field.label_at(v.survey.target,38.)
		if title.is_empty():title="Open ground" if ready else "No landing here"
		if not ready:title="No landing here"
		elif v.survey.target.distance_to(v.survey.landing)>.3:title="Near "+title if title!="Open ground" else "Nearby clearing"
		label="%s   ·   %d m away"%[title,roundi(v.survey.target.distance_to(v.here()))]
	box(Rect2(908,593,347,41),NIGHT,12)
	words(label,1081,619,18,GOLD if ready else CREAM,true,1,314.)
	if v.time_left>0.:
		draw_string_hint(v.notice,Vector2(640,107),minf(840.,68.+v.notice.length()*9.6))
	elif v.trail.ground.gap(eye)<23.:
		draw_string_hint("Edge of the mapped area",Vector2(640,107),282.)

func _free(pad:bool)->void:
	var p:Vector2=v.here()
	var span:=Vector2.ONE*(156. if v.has_kart else 97.)
	var corner:= (p-span*.5).clamp(bounds.position,bounds.end-span)
	box(MINI.grow(5.),NIGHT,8)
	_map_at(MINI,Rect2(corner,span),false)
	box(Rect2(33,545,23,23),NIGHT,12)
	words("N",44.5,561,13,CREAM,false,1)
	var trail:="On the loop" if v.nearby.z<1.3 else "%d m to loop"%maxi(1,roundi(v.nearby.z))
	box(Rect2(28,495,151,36),NIGHT,11)
	words(trail,103,519,16,CREAM,true,1)
	button(SKY,"Free cam","Hold ↑" if pad else "Tab")
	button(MODE,"Walk" if v.has_kart else "Drive","L3" if pad else "V")
	button(AUTO,"Guide","↓" if pad else "G")
	var line:="On foot"
	if v.has_kart:
		line="%d mph"%roundi(absf(v.rover.speed)*2.23694)
		if v.rover.speed<-.15:line="R    "+line
	var surface:String=["Terrain","Trail","Wood","Paved","Shallows","Road","Gravel"][v.rover.surface]
	box(Rect2(1058,594,197,41),NIGHT,12)
	words(line,1074,622,20,GOLD,true,0,83.)
	if v.has_kart and v.rover.boosting:
		box(Rect2(1163,601,82,27),GOLD,7)
		words("BOOST",1204,621,16,INK,true,1)
	else:words(surface,1241,621,16,CREAM,false,2,80.)
	if v.has_kart:_jump_meter()
	var near:int=v.nearest()
	var dir:Vector2
	if v.pin.is_finite():
		dir=v.pin-p
		var angle:=angle_difference(Rover.angle(Rover.flat(-v.camera.basis.z)),Rover.angle(dir))
		var target:String=v.trail.ground.field.label_at(v.pin)
		var named:=not target.is_empty()
		var x:=495. if named else 547.
		box(Rect2(x,26,1280.-2.*x,45),NIGHT,22)
		_arrow(Vector2(x+24,48),angle,12.,GOLD)
		words("%s    %d m"%[target if named else "Pin",roundi(dir.length())],654,55,18 if named else 19,CREAM,true,1,1230.-2.*x)
	if v.time_left>0.:
		draw_string_hint(v.notice,Vector2(686,107),minf(717.,68.+v.notice.length()*9.6))
	elif v.edge_warning<23.:
		draw_string_hint("Survey boundary   ·   %d m     /     %s   Return to loop"%[roundi(v.edge_warning),"Map" if pad else "T"],Vector2(640,107),439.)
	elif dispatch.f.banner>.0 and dispatch.f.event==dispatch.f.RETURNED:
		# A visitor reading the card often parks at the counter. Give a
		# useful exit cue without calling this successful arrival a crash.
		if v.rover.blocked_for>.04 and v.has_kart and dispatch.f.elapsed>1.2:
			var back_key:="Brake" if dispatch.touch() else "B" if pad else "S"
			draw_string_hint("Hold %s to back away from the window"%back_key,Vector2(640,107),404.)
	elif v.rover.blocked_for>.06 and v.rover.blocking!="Obstacle":
		draw_string_hint(v.rover.blocking+"    /    Turn to follow the edge",Vector2(640,107),395.)
	elif v.rover.blocked_for>.04 and absf(v.rover.speed)<.4 and v.has_kart:
		if (v.rover.hop_over or v.rover.big_step) and not v.rover.air.active:
			var jump_key:="L / R" if pad else "Space"
			var hint:="Hold %s and release to jump higher" if v.rover.big_step else "Keep driving and tap %s to hop over"
			draw_string_hint(hint%jump_key,Vector2(640,107),442.)
		else:draw_string_hint("Hold steering and drive, or reverse to back out",Vector2(640,107),447.)
	elif near>=0:
		draw_string_hint("%s    /    %s   Look closer"%[v.stops[near].title,("View → A" if v.has_kart else "↑") if pad else "Enter"],Vector2(640,107),436.)
	elif v.clock<9. and v.rover.distance<27.:
		var help_line:="W A S D   Walk anywhere      Shift   Run      Drag to look      C   Mouse look"
		if v.has_kart:help_line="W S   Drive / reverse     A D   Steer     Space   Jump     Hold for height"
		if pad:help_line="A   Gas     B   Brake / reverse     ZL / ZR / Y   Boost     L / R   Jump" if v.has_kart else "L   Walk     Y   Run     R   Look     L3   Drive"
		draw_string_hint(help_line,Vector2(640,107),645.)

# The jump readout only occupies space during a charge or a long flight.
func _jump_meter()->void:
	var r=v.rover
	var power:float=r.charge
	if r.charging and power>.0:
		box(Rect2(1058,551,197,36),NIGHT,11)
		var ready:=power>=.9999
		words("Release" if ready else "Jump",1074,575,16,GOLD if ready else CREAM,true)
		box(Rect2(1144,565,96,9),FIR,4)
		box(Rect2(1144,565,maxf(5.,96.*power),9),CREAM if ready else GOLD,4)
		return
	var airborne:bool=r.air.active and not r.air.rebounding
	var elapsed:float=r.air.age if airborne else r.air.last_airtime
	if elapsed<.73 or not airborne and r.time-r.air.last_landing>.78:return
	box(Rect2(1058,551,197,36),NIGHT,11)
	words("Hang time",1074,575,16,CREAM,true)
	words("%.2f s"%elapsed,1240,575,17,GOLD,true,2)

func _map()->void:
	var pad:bool=v.pad_ui
	draw_rect(Rect2(-origin/z,size/z),Color("041b22bd"))
	box(Rect2(22,24,1236,673),Color("0b3036"),20)
	box(ATLAS.grow(3.),CREAM,5)
	_map_at(ATLAS,area,true)
	box(Rect2(56,58,36,36),NIGHT,18)
	words("N",74,82,19,CREAM,false,1)
	for b in [RESET,LESS,MORE]:
		var hot:bool=b.has_point(pointer)
		box(b,GOLD if hot else NIGHT,10)
		words("Full" if b==RESET else "−" if b==LESS else "+",b.get_center().x,b.get_center().y+7,19 if b==RESET else 25,INK if hot else CREAM,false,1)
	if pad_target:
		draw_arc(pointer,11.,0.,TAU,24,INK,5.,true)
		draw_arc(pointer,11.,0.,TAU,24,CREAM,2.,true)
		draw_circle(pointer,2.,INK)
	var metres:=100 if level<1.9 else 50 if level<3.7 else 25
	var length:=metres*scale_m
	var left:=Vector2(62.,619.)
	box(Rect2(52.,592.,length+19.,43.),NIGHT,7)
	draw_polyline(PackedVector2Array([left,left+Vector2(0.,6.),left+Vector2(length,6.),left+Vector2(length,0.)]),CREAM,2.,true)
	words("%d m"%metres,left.x+length*.5,612,14,CREAM,false,1)
	var legend_y:=674.
	for i in 4:
		var x:=45.+i*151.
		draw_line(Vector2(x,legend_y-6),Vector2(x+26,legend_y-6),[Color("ec7852"),CREAM,Color("86806f"),Color("3cbdb3")][i],4.)
		words(["Guided loop","Other paths","Roads","Your route"][i],x+37,legend_y,16,CREAM)
	if dispatch.opened:
		dispatch.journal(pad)
		return
	dispatch.tab(pad)
	words(v.park.park.to_upper(),687,63,17,GOLD,false,0,180.)
	words(v.park.trail,684,111,40,CREAM,true,0,503.)
	button(CLOSE,"Back","B" if pad else "M")
	var p:Vector2=v.here()
	var ll:Vector2=v.trail.ground.field.coords(p)
	var lift:float=v.trail.ground.height(p)+v.trail.datum
	words("%.5f° N    %.5f° W    /    %d m above sea level"%[ll.x,-ll.y,roundi(lift)],687,143,16,SEA)
	words("LOOKOUTS",687,180,16,CREAM)
	words("LB  /  RB   Choose       A   Visit" if pad else "1 – 5   Visit     /     Enter   Take over at the view",1227,180,15,SEA,false,2)
	for i in v.stops.size():
		var b:=_row(i)
		var hot:bool=b.has_point(pointer) or i==v.index and not pad_target
		var c:=b.get_center()
		box(b,CREAM if hot else Color("1b4949"),9)
		_dot(Vector2(716,c.y),i,true,hot)
		var ink:=INK if hot else CREAM
		words(v.stops[i].title,749,c.y+7,21,ink,true,0,323.)
		if v.visited&(1<<i):words("SEEN",1110,c.y+5,12,FIR if hot else SEA,false,1)
		words("%d m"%roundi(v.spot(i).distance_to(p)),1210,c.y+6,17,ink,false,2)
	var title:String=v.trail.ground.field.label_at(v.pin)
	var info:="Click a name or open ground to drop a pin."
	if v.pin.is_finite():
		info="%s    /    %d m away"%["Your pin" if title.is_empty() else title,roundi(p.distance_to(v.pin))]
	elif pad:info="Move the cursor to a name or open ground."
	elif not _label(pointer).is_empty():info="Click to pin    /    Right-click to travel"
	if v.time_left>0.:info=v.notice
	words(info,688,499,18,GOLD,false,0,534.)
	button(CAMP,"Guide","Y" if pad else "G")
	button(HOME,"Loop","←" if pad else "T")
	if v.previous.is_empty():
		box(PREVIOUS,Color("193d40"),11)
		words("Previous spot",1001,547,17,Color("83a6a3"),true,1)
	else:button(PREVIOUS,"Previous spot","L3" if pad else "U")
	button(CLEAR,"Clear pin","X")
	var instructions:=PackedStringArray([
		"Right-click a name or open ground to travel. Click the loop to join.",
		"Scroll to zoom. Drag to pan. M closes the map. T returns to the loop.",
		"C   Mouse look      R   Recenter      Z   Camera      V   Walk or drive      H   HUD",
		"Shift   Boost       Space   Jump       N   Night       F   Weather       O   Photo"
	])
	if pad:instructions=PackedStringArray([
		"L   Move cursor     A   Place pin or visit     RT   Travel     ↑ ↓   Zoom",
		"A   Gas     B   Brake / reverse     L / R   Jump     ZL / ZR / Y   Boost",
		"L   Steer      R   Look      R3   Center      X   Look back      ↑   View",
		"L3   Walk or drive      Hold ↓   Radio      Hold ↑   Fly      Start   Pause"
	])
	for j in instructions.size():words(instructions[j],687,599.+j*24.,16,CREAM if j<2 else SEA,false,0,543.)

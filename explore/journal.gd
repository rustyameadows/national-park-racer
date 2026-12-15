extends Control
## A single north-up survey line drives both the field map and the elevation strip.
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
const MAP:=Rect2(808,26,124,46)
const SNAP:=Rect2(942,26,177,46)
const BACK:=Rect2(1129,26,122,46)
const PREV:=Rect2(922,617,62,57)
const NEXT:=Rect2(1186,617,62,57)
const ACTION:=Rect2(993,617,184,57)
const CLOSE:=Rect2(1058,63,124,42)
const INFO:=Rect2(48,629,165,48)
var pointer:=Vector2(-1,-1)
var v:Node
var lo:=Vector2.INF
var hi:=-Vector2.INF
var relief:ImageTexture
var route:=PackedVector2Array()
var profile:=PackedVector2Array()
var pins:=PackedVector2Array()
var scale_m:=1.
var z:=1.
var origin:=Vector2.ZERO
var panels:={}
var cards:Array[PackedStringArray]=[]
var map_box:=Rect2(108,166,505,323)

func build(visit:Node)->void:
	v=visit
	var source:=FileAccess.get_file_as_bytes("res://explore/"+v.host.code+"_relief.dat")
	var bg:=Image.create_from_data(1032,722,false,Image.FORMAT_RGB8,source.decompress(1032*722*3,FileAccess.COMPRESSION_DEFLATE))
	bg.convert(Image.FORMAT_RGBA8)
	bg.generate_mipmaps()
	relief=ImageTexture.create_from_image(bg)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	for p:Vector3 in v.trail.path:
		var flat:=Vector2(p.x,p.z)
		lo=lo.min(flat)
		hi=hi.max(flat)
	scale_m=minf(map_box.size.x/(hi.x-lo.x),map_box.size.y/(hi.y-lo.y))
	for j in range(0,v.trail.path.size(),5):route.append(project(v.trail.path[j]))
	route.append(route[0])
	var heights:=PackedFloat32Array()
	for i in 361:heights.append(v.trail.at(v.trail.length*i/360.).y)
	var base:=minimum(heights)
	var top:=maximum(heights)
	for i in 361:profile.append(Vector2(105.+511.*i/360.,598.-44.*(heights[i]-base)/maxf(.1,top-base)))
	for stop in v.stops:
		pins.append(project(v.trail.at(stop.s)))
		var lines:=PackedStringArray([""])
		for word:String in stop.note.split(" "):
			var line:=(lines[-1]+" "+word).strip_edges()
			if BLACK.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,20).x>778.:lines.append(word)
			else:lines[-1]=line
		cards.append(lines)

func minimum(a:PackedFloat32Array)->float:
	var result:=INF
	for x in a:result=minf(result,x)
	return result
func maximum(a:PackedFloat32Array)->float:
	var result:=-INF
	for x in a:result=maxf(result,x)
	return result

func project(p:Vector3)->Vector2:
	return (Vector2(p.x,p.z)-(lo+hi)*.5)*scale_m+map_box.get_center()

func convert(p:Vector2)->Vector2:return (p-origin)/maxf(.001,z)
func _row(i:int)->Rect2:return Rect2(678,157+i*61,502,53)

func on_line(p:Vector2)->float:
	if not map_box.grow(9.).has_point(p):return -1.
	var best:=81.
	var station:=-1.
	for k in range(0,route.size()-1,2):
		var dist:=route[k].distance_squared_to(p)
		if dist<best:
			best=dist
			station=k*5.*v.trail.length/v.trail.path.size()
	return station

func hit(p:Vector2)->int:
	if v.mode_map:
		if CLOSE.has_point(p):return KEY_M
		for i in pins.size():
			if pins[i].distance_to(p)<19. or _row(i).has_point(p):return KEY_1+i
		if Rect2(675,580,161,47).has_point(p):return KEY_BACKSPACE
		return 0
	if MAP.has_point(p):return KEY_M
	if SNAP.has_point(p):return KEY_P
	if BACK.has_point(p):return KEY_ESCAPE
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
	var hot:=b.has_point(pointer)
	box(b,GOLD if hot else CREAM if primary else NIGHT,12)
	var color:=INK if hot or primary else CREAM
	var w:=maxf(26.,BLACK.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x+12.)
	box(Rect2(b.position.x+12,c.y-12,w,24),INK if color==INK else FIR,5)
	words(key,b.position.x+12+w*.5,c.y+5,13,CREAM,false,1)
	words(name_,c.x+7+w*.5,c.y+7,19,color,true,1,b.size.x-w-34)

func _draw()->void:
	if not v or size.x<=0.:return
	z=minf(size.x/PAGE.x,size.y/PAGE.y)
	origin=(size-PAGE*z)*.5
	draw_set_transform(origin,0.,Vector2.ONE*z)
	Input.set_default_cursor_shape(Input.CURSOR_POINTING_HAND if hit(pointer) or (v.mode_map and on_line(pointer)>=0.) else Input.CURSOR_ARROW)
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
	words(v.park.trail,450,56,20,CREAM,true,2,202.)
	button(MAP,"Map","Start" if pad else "M")
	button(SNAP,"Postcard","X" if pad else "P")
	button(BACK,"Desk","B" if pad else "Esc")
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
		elif v.nearest()>=0 and not v.running:ahead="%s   /   %s to look"%[v.stops[v.nearest()].title,"A" if pad else "Enter"]
		words(ahead,438,642,17,GOLD,false,0,402.)
		words("Left stick to move    /    Right stick to look    /    ↑ ↓ zoom" if pad else "W S  Move     /     Shift  Faster     /     Drag to look     /     Scroll to zoom",240,673,16,SEA,false,0,596.)
	var action:="Pause" if v.running else "Continue" if v.selected>=0 else "Guide me"
	if v.selected<0 and not v.running and v.nearest()>=0:action="Look"
	if v.complete:action="Go again"
	button(ACTION,action,("Y" if pad else "Space") if v.running else ("A" if pad else "Enter"),true)
	for side in [-1,1]:
		var b:=PREV if side<0 else NEXT
		box(b,FIR if b.has_point(pointer) else NIGHT)
		var c:=b.get_center()
		draw_polyline(PackedVector2Array([c+Vector2(-side*4,-10),c+Vector2(side*6,0),c+Vector2(-side*4,10)]),GOLD,4.,true)
	draw_string_hint("LB   /   RB     Change view" if pad else "Q   /   E     Change view",Vector2(1084,586))
	if v.time_left>0.:draw_string_hint(v.notice,Vector2(640,114),884.)
	elif v.selected>=0 and v.clock<9.:draw_string_hint("Right stick to look   /   ↑ ↓ zoom" if pad else "Drag to look   /   Scroll to zoom",Vector2(640,114),370.)

func draw_string_hint(s:String,p:Vector2,w:=265.)->void:
	box(Rect2(p-Vector2(w*.5,17),Vector2(w,34)),NIGHT,17)
	words(s,p.x,p.y+6,16,CREAM,false,1,w-25.)

func _map()->void:
	var pad:bool=v.pad_ui
	draw_rect(Rect2(-origin/z,size/z),Color("041b22ba"))
	box(Rect2(58,38,1164,640),CREAM,18)
	words(v.park.park+" National Park",101,99,39,INK,true,0,547.)
	words(v.park.trail+"    /    %.2f km mapped loop"%(v.trail.length/1000.),102,133,21,FIR)
	words("Trail guide",679,101,34,INK,true)
	button(CLOSE,"Back","B" if pad else "M")
	draw_texture_rect(relief,Rect2(101,149,516,361),false)
	draw_polyline(route,CREAM,7.,true)
	draw_polyline(route,FIR,4.,true)
	var interval:int={"JOTR":10,"OLYM":2,"YOSE":1}[v.host.code]
	box(Rect2(114,461,114,35),CREAM,5)
	words("%d m contours"%interval,171,484,15,FIR,false,1)
	var m:=Vector2(134,186)
	words("N",m.x,m.y-13,14,FIR,false,1)
	draw_line(m+Vector2(0,16),m,FIR,2.,true)
	draw_colored_polygon(PackedVector2Array([m-Vector2(0,7),m+Vector2(5,6),m+Vector2(-5,6)]),FIR)
	var near:=on_line(pointer)
	if near>=0. and not hit(pointer):
		var h:=project(v.trail.at(near))
		draw_circle(h,8.,RUST)
		draw_circle(h,4.,CREAM)
		words("%d m"%roundi(near),h.x,h.y-13,16,INK,false,1)
	var scene:int=v.index
	for i in pins.size():
		var c:=pins[i]
		var seen:bool=bool(v.visited & (1<<i))
		var focus:bool=i==scene or hit(pointer)==KEY_1+i
		var tint:=RUST if focus else FIR
		draw_circle(c,16.,CREAM,true,-1.,true)
		draw_circle(c,14.,tint,true,-1.,true)
		words(str(i+1),c.x,c.y+5,15,CREAM,false,1)
		var row:=_row(i)
		box(row,GOLD if focus else Color("f1dfb8"),8)
		var y:=row.position.y+34.
		words("%02d"%(i+1),691,y,16,RUST)
		words(v.stops[i].title,734,y,22,INK,true,0,255.)
		words("Seen" if seen else "",1024,y,15,FIR,false,1)
		words("%d m"%roundi(v.stops[i].s),1160,y,17,FIR,false,2)
	var point:Vector3=v.trail.at(v.position_m)
	var dot:=project(point)
	if v.selected>=0 and point.distance_to(v.stops[v.selected].eye)>20.:
		var side:=project(v.stops[v.selected].eye)
		draw_dashed_line(dot,side,RUST,2.,4.)
		draw_circle(side,6.,RUST)
	if v.selected>=0:draw_arc(dot,19.,0.,TAU,36,RUST,3.,true)
	else:
		draw_circle(dot,10.,CREAM)
		draw_circle(dot,7.,RUST)
	var latlon:Vector2=v.trail.coords(v.position_m)
	words("Loop position    %.4f° N    %.4f° W"%[latlon.x,-latlon.y],104,542,17,INK)
	draw_polyline(profile,FIR,2.,true)
	draw_circle(profile[roundi(v.position_m/v.trail.length*360.)],5.,RUST)
	words("Approx. elevation     %d m"%roundi(point.y/v.trail.scale_m+v.trail.datum),105,625,16,FIR)
	words("Elevation along the loop",614,625,15,FIR,false,2)
	words("Choose a view or click anywhere on the trail.",678,496,20,INK)
	words("Left stick   Move      R3   Reset view      L3   Toy kart" if pad else "W S   Move      Arrows   Look      R   Reset view      V   Toy kart",678,529,16,FIR,false,0,510.)
	words("←  Night       →  Weather       X   Postcard" if pad else "N   Night      F   Weather      H   Hide controls      P   Postcard",678,555,16,FIR,false,0,510.)
	button(Rect2(675,580,161,47),"Desk","Back" if pad else "Bksp")
	words("NPS / USGS   •   Reconstructed scenery",1181,609,15,FIR,false,2,332.)
	words("These are hiking trails. Use official park maps when visiting in person.",1182,650,15,FIR,false,2)

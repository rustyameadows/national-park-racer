extends RefCounted
## Extra routes, cartography and conservative water mask in one UTM frame.
## Derived offline from the same park grids. No GPS or network access.
const PPM:=2
# Selected vertices from the archived federal trails and roadway surveys,
# in metres east and south of each local origin. These are points *on*
# the named alignments, not visitor buildings or invented landmarks.
const PATHS:={
	"JOTR":{
		"Hidden Valley approach":Vector2(285.16,245.75), # NPS 32593
		"Minerva-Hoyt":Vector2(103.25,552.70), # NPS 32635
		"Park Boulevard":Vector2(324.733,-344.554), # 34073913
		"Intersection Rock access":Vector2(681.947,-101.412), # 34073884
		"Hidden Valley Campground":Vector2(806.566,-439.590), # 34073903
		"Barker Dam approach":Vector2(1014.0,-163.4), # 34073906
	},
	"OLYM":{
		"Hoh River Trail":Vector2(296.70,20.38), # USGS 2795735
		"Spruce Nature Trail":Vector2(411.16,513.17), # USGS 2795732
		"Hoh Mini-Loop":Vector2(-146.91,284.67), # USGS 2795669
		"Hoh Road":Vector2(-497.14,295.43), # 37048886
		"Taft Creek":Vector2(-129.82,159.76), # 2795731
		"Hoh Campground":Vector2(-29.891,762.026), # 37048871
	},
	"YOSE":{
		"Lower Yosemite Fall Trail":Vector2(-260.14,-577.44), # NPS 16590
		"Valley Loop Trail":Vector2(-468.26,-258.16), # NPS 16449
		"Bike Path":Vector2(514.89,-150.63), # NPS 20393
		"Valley Loop east":Vector2(377.96,334.66), # NPS 19481
		"Sentinel Bridge":Vector2(143.1,217.85), # 37567780
		"Southside Drive":Vector2(534.404,365.621), # 37567776
		"Northside Drive":Vector2(-429.248,-47.867), # 37567763
	}
}
# The starting camera looks along a short tangent of the mapped road,
# trail or bridge. Clockwise from north. These are also the order of the
# alternate starts at the desk. Once moving, there is no lane assist.
const BEARINGS:={
	"JOTR":{"Park Boulevard":155.,"Intersection Rock access":210.,"Hidden Valley Campground":159.,
		"Barker Dam approach":209.,"Hidden Valley approach":104.,"Minerva-Hoyt":237.},
	"OLYM":{"Hoh Road":78.,"Hoh Campground":217.,"Hoh River Trail":240.,
		"Spruce Nature Trail":77.,"Taft Creek":208.,"Hoh Mini-Loop":135.},
	"YOSE":{"Sentinel Bridge":7.,"Northside Drive":107.,"Southside Drive":292.,
		"Lower Yosemite Fall Trail":9.,"Valley Loop Trail":17.,"Bike Path":342.,"Valley Loop east":95.}
}
const WIDTH:={"JOTR":1632,"OLYM":1920,"YOSE":2048}
const Crossings=preload("crossings.gd")
var crossings:Crossings
var labels:Dictionary
var bounds:Rect2
var extent:int
var mapping:PackedInt32Array
var routes:PackedByteArray
var shoreline:PackedByteArray
var cover:PackedByteArray
var relief:ImageTexture
var way:ImageTexture
var water:ImageTexture
var vegetation:ImageTexture
var river_bed:ImageTexture
var paint_lines:ImageTexture
var streets:={}
const BLOCK:=48.

class Segment:
	var a:Vector2
	var b:Vector2
	var title:String

func _read_streets(rows:Array)->void:
	for row:Array in rows:
		var points:Array=row[3]
		for i in range(2,points.size(),2):
			var s:=Segment.new()
			s.a=Vector2(points[i-2],points[i-1])
			s.b=Vector2(points[i],points[i+1])
			if s.a.distance_squared_to(s.b)<.0001:continue
			if not bounds.grow(5.).intersects(Rect2(s.a,s.b-s.a).abs().grow(.01)):continue
			s.title=row[1]
			if s.title=="Barker Dam":s.title="Barker Dam approach"
			if s.title=="Intersection Rock":s.title="Intersection Rock access"
			# Store each segment in the cells touched by its road bed.
			var lo:=Vector2i(((s.a.min(s.b)-Vector2.ONE*5.)/BLOCK).floor())
			var hi:=Vector2i(((s.a.max(s.b)+Vector2.ONE*5.)/BLOCK).floor())
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):
					var c:=Vector2i(x,y)
					if not streets.has(c):streets[c]=[]
					streets[c].append(s)

func street_at(p:Vector2)->Segment:
	var best:Segment
	var closest:=25.
	for s:Segment in streets.get(Vector2i((p/BLOCK).floor()),[]):
		var d:=Geometry2D.get_closest_point_to_segment(p,s.a,s.b).distance_squared_to(p)
		if d<closest:
			closest=d
			best=s
	return best

func _init(code:String)->void:
	labels=PATHS[code]
	crossings=Crossings.new(code)
	var raw:=FileAccess.get_file_as_bytes("res://explore/"+code+"_field.dat")
	var file:=StreamPeerBuffer.new()
	file.data_array=raw.slice(4).decompress(raw.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
	var start:=Vector2(file.get_32(),file.get_32())
	extent=file.get_32()
	assert(extent==WIDTH[code])
	bounds=Rect2(start,Vector2.ONE*extent)
	mapping=file.get_data(5*5*8)[1].to_int32_array()
	var count:=extent*extent
	routes=file.get_data(count*PPM*PPM*2)[1]
	shoreline=file.get_data(count)[1]
	cover=file.get_data(count)[1]
	var paper:PackedByteArray=file.get_data(count*3)[1]
	var stripes:PackedByteArray=file.get_data(count)[1]
	_read_streets(JSON.parse_string(file.get_data(file.get_available_bytes())[1].get_string_from_utf8()))
	paint_lines=_texture(extent,Image.FORMAT_R8,stripes)
	way=_texture(extent*PPM,Image.FORMAT_RG8,routes)
	water=_texture(extent,Image.FORMAT_R8,shoreline)
	if code!="JOTR":
		vegetation=_texture(extent,Image.FORMAT_R8,cover)
	if code=="OLYM":
		var stones:=Image.create_from_data(768,768,false,Image.FORMAT_RG8,
			FileAccess.get_file_as_bytes("res://explore/OLYM_shingle.dat"))
		stones.generate_mipmaps()
		river_bed=ImageTexture.create_from_image(stones)
	relief=_texture(extent,Image.FORMAT_RGB8,paper)

func _texture(n:int,fmt:Image.Format,bytes:PackedByteArray)->ImageTexture:
	var img:=Image.create_from_data(n,n,false,fmt,bytes)
	if fmt==Image.FORMAT_RGB8:img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func paint(mat:ShaderMaterial)->void:
	mat.set_shader_parameter("field_origin",bounds.position)
	mat.set_shader_parameter("field_extent",float(extent))
	mat.set_shader_parameter("field_way",way)
	mat.set_shader_parameter("field_water",water)
	if vegetation:mat.set_shader_parameter("field_vegetation",vegetation)
	if river_bed:mat.set_shader_parameter("river_bed",river_bed)
	mat.set_shader_parameter("field_lines",paint_lines)

func coords(p:Vector2)->Vector2:
	var v:=((p-bounds.position)*(4./extent)).clamp(Vector2.ZERO,Vector2(4.,4.))
	var i:=mini(3,floori(v.x))
	var j:=mini(3,floori(v.y))
	var k:=2*(i+5*j)
	var value:=Vector2.ZERO
	for axis in 2:
		var a:=lerpf(mapping[k+axis],mapping[k+2+axis],v.x-i)
		var b:=lerpf(mapping[k+10+axis],mapping[k+12+axis],v.x-i)
		value[axis]=lerpf(a,b,v.y-j)*1.e-7
	return value

func _index(p:Vector2)->int:
	var d:=p-bounds.position
	return clampi(floori(d.y),0,extent-1)*extent+clampi(floori(d.x),0,extent-1)

func label_at(p:Vector2,within:=.35)->String:
	if p.is_finite():
		for title:String in labels:
			if p.distance_to(labels[title])<=within:return title
	return ""

func density(p:Vector2)->float:return cover[_index(p)]/15.

func water_level(p:Vector2)->float:
	var d:=p-bounds.position-Vector2(.5,.5)
	var x:=clampi(floori(d.x),0,extent-2)
	var z:=clampi(floori(d.y),0,extent-2)
	var i:=x+z*extent
	var t:=clampf(d.x-x,.0,1.)
	return lerpf(lerpf(shoreline[i],shoreline[i+1],t),
			lerpf(shoreline[i+extent],shoreline[i+extent+1],t),clampf(d.y-z,.0,1.))/255.

func deep(p:Vector2)->bool:
	if shoreline[_index(p)]<96:return false
	return water_level(p)>.75 and crossings.over(p)==null

func slide(from:Vector2,to:Vector2)->Vector2:
	var a:=Vector2(.36,.0)
	var b:=Vector2(.0,.36)
	var normal:=Vector2(water_level(to+a)-water_level(to-a),water_level(to+b)-water_level(to-b)).normalized()
	if normal.is_zero_approx():return from
	var shift:=(to-from).slide(normal)
	var p:=from+shift-normal*minf(.018,shift.length()*.11)
	return from if deep(p) else p

func material(p:Vector2,margin:=0)->int:
	if not bounds.has_point(p):return 0
	if not crossings.spans.is_empty():
		var deck:=crossings.over(p)
		if deck and deck.timber:return 2
		if deck:return 3 if absf(deck.side.dot(p-deck.a))>deck.road else 5
	var q:=Vector2i(((p-bounds.position)*PPM).floor())
	var i:=2*(q.x+q.y*extent*PPM)
	if routes[i]>=115 or (margin>0 and routes[i+1]>0):
		if routes[i+1]>=216:return 5
		if routes[i+1]>=200:return 6
		return int(routes[i+1])>>6
	if shoreline[_index(p)]>24:return 4
	return 0

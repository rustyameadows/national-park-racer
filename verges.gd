extends RefCounted
## Main-line shoulder catalog. Distances are in simulation units, positive
## sides to the driver's right, following the same banked frame as road.
const HiddenValley:=preload("res://route.gd")
const NavajoLoop:=preload("res://bryce/route.gd")
enum { RAIL, LOOSE, BANK, WATER, CLIFF, FORD }
# [inclusive start, exclusive end, side, terrain]. The two edge distances are
# measured along the *graded centerline* in simulation units. The art and
# the vehicle code both use these half-open intervals, never camera space.
# The drops use the outer side of a slope (sample the tour DEM at 9 and
# 16 units laterally). Water exits follow the low shoreline of Bear Lake
# and Reflection Lake. Fords depict invented wash across the course.
const SITES:={
	"JOTR":[
		[214,271,-1,LOOSE], [314,366,1,BANK], [465,559,-1,LOOSE],
		[630,732,1,LOOSE], [1172,1251,-1,BANK], [1320,1367,1,BANK],
		[1666,1772,1,LOOSE], [1898,1983,-1,LOOSE]],
	"BRCA":[
		[226,309,-1,CLIFF], [377,448,1,BANK], [761,850,-1,LOOSE],
		[1168,1234,1,BANK], [1505,1579,-1,CLIFF], [1897,1953,-1,CLIFF],
		[2320,2366,1,LOOSE], [2542,2608,-1,CLIFF], [2950,3014,1,BANK]],
	"YOSE":[
		[254,364,-1,LOOSE], [681,748,1,FORD], [980,1070,1,LOOSE],
		[1284,1375,-1,LOOSE], [1482,1540,-1,FORD], [1684,1772,1,LOOSE]],
	"OLYM":[
		[177,235,1,FORD], [389,479,-1,LOOSE], [595,705,1,FORD],
		[781,880,-1,BANK], [997,1083,-1,FORD], [1379,1461,1,LOOSE]],
	"ROMO":[
		[133,172,-1,WATER], [248,310,1,BANK], [421,516,1,BANK],
		[603,676,-1,FORD], [822,938,1,BANK], [1087,1147,-1,LOOSE],
		[1284,1355,1,BANK], [1417,1450,-1,WATER]],
	"WHSA":[
		[180,248,-1,BANK], [407,556,1,LOOSE], [643,694,1,LOOSE],
		[864,986,-1,BANK], [1121,1254,-1,LOOSE], [1358,1453,1,BANK],
		[1588,1701,1,LOOSE], [1782,1915,-1,BANK]],
	"GRSM":[
		[263,339,-1,CLIFF], [457,548,1,LOOSE], [719,796,1,BANK],
		[1019,1064,1,CLIFF], [1276,1355,-1,LOOSE], [1861,1931,-1,BANK],
		[2083,2151,1,FORD]],
	"YELL":[
		[380,454,-1,CLIFF], [644,740,1,BANK], [898,985,1,LOOSE],
		[1154,1220,-1,BANK], [1419,1468,-1,BANK], [1771,1854,-1,LOOSE]],
	"ACAD":[
		[176,269,1,CLIFF], [415,513,-1,BANK], [679,769,-1,LOOSE],
		[895,949,1,CLIFF], [1098,1160,1,BANK], [1447,1570,-1,LOOSE],
		[1950,2017,-1,BANK], [2434,2512,1,LOOSE], [2872,2965,1,LOOSE],
		[3344,3412,-1,BANK]],
	"REDW":[
		[230,299,-1,LOOSE], [492,568,1,FORD], [939,1014,-1,BANK],
		[1318,1381,-1,CLIFF], [1607,1670,1,BANK], [1802,1883,-1,CLIFF],
		[1991,2073,1,LOOSE]],
	"MORA":[
		[199,291,-1,BANK], [410,493,-1,BANK], [582,672,1,LOOSE],
		[755,825,1,CLIFF], [860,953,-1,BANK], [1017,1063,-1,CLIFF],
		[1150,1261,1,BANK], [1331,1387,-1,LOOSE]],
	"LAVO":[
		[49,117,1,FORD], [235,344,1,WATER], [474,554,-1,LOOSE],
		[689,755,1,WATER], [973,1060,-1,BANK], [1174,1257,-1,LOOSE],
		[1485,1569,1,BANK], [1928,1996,1,FORD], [2374,2445,1,LOOSE],
		[2560,2683,-1,BANK]],
	"SUCR":[
		[164,274,-1,LOOSE], [428,524,1,BANK], [613,716,-1,LOOSE],
		[934,984,1,CLIFF], [1082,1163,-1,BANK], [1411,1484,1,LOOSE],
		[1580,1637,1,BANK]]
}
var code:String
var length:float
var sites:Array

func _init(route:RefCounted)->void:
	length=route.length
	if "code" in route:
		code=route.code
	elif route is HiddenValley:
		code="JOTR"
	elif route is NavajoLoop:
		code="BRCA"
	sites=SITES.get(code,[])

func kind(d:float,side:float)->int:
	var s:=fposmod(d,length)
	for site:Array in sites:
		if s>=site[0] and s<site[1] and side*site[2]>.0:
			return site[3]
	return RAIL

# Reserve clearance ahead of each opening so a chamfered beam or an
# angled sign can't reach across a place that is playable at full width.
func clear(d:float,side:float,padding:float)->bool:
	for site:Array in sites:
		if d>=site[0]-padding and d<site[1]+padding and side*site[2]>.0:
			return true
	return false

# The outer wheel follows this sculpted bank or wash. Use the same rows
# for rendering and the four mechanical tire probes. Keep the rise inside
# the support probe window, even when the kart yaws across a mound.
func profile(d:float,x:float)->Vector2:
	if absf(x)<2.8:return Vector2.ZERO
	for site:Array in sites:
		if d>=site[0] and d<site[1] and x*site[2]>.0:
			var strength:=smoothstep(.0,5.,minf(d-site[0],site[1]-d))
			return Vector2(site[3],strength)
	return Vector2.ZERO

static func rise(d:float,x:float,shape:Vector2)->float:
	var u:=absf(x)
	match int(shape.x):
		BANK:
			var crest:=.276+.045*sin(d*1.15+x)+.046*cos(d*.57)
			return shape.y*crest*smoothstep(3.93,6.29,u)
		WATER:return -.212*shape.y*smoothstep(3.78,6.42,u)
		CLIFF:return -.108*shape.y*smoothstep(4.83,6.42,u)
		FORD:return -.085*shape.y*smoothstep(3.05,4.55,u)
		LOOSE:return .055*shape.y*smoothstep(3.52,5.4,u)*sin(d*1.46+x)
	return .0

# Terrain is a wider, gently graded bed under the ribbon. Recess the fill
# *only* below open drops. This lets the lake plane come to the exact
# edge of the causeway and keeps a falling racer above the visible soil.
# This index is only needed when constructing the scenery.
const CELL:=12.
var _cuts:Dictionary={}
var _areas:Array[Rect2]=[]

func survey(route:RefCounted)->void:
	for site:Array in sites:
		if site[3]!=CLIFF and site[3]!=WATER:continue
		# Remove the last strip of graded soil between the shoulder
		# and the lake. A cliff needs only a narrow notch at its top.
		var offsets:=[8.35,13.1] if site[3]==WATER else [8.35]
		var origin:Vector3=route.point(site[0],site[2]*8.35)
		var border:=Rect2(Vector2(origin.x,origin.z),Vector2.ZERO)
		for d in range(site[0]-2,site[1]+3,2):
			for x:float in offsets:
				var p:Vector3=route.point(d,site[2]*x)
				p.y=route.water-1.05 if site[3]==WATER else p.y-4.88
				var q:=Vector2(p.x,p.z)
				border=border.expand(q)
				var key:=Vector2i((q/CELL).floor())
				for dx in range(-1,2):
					for dz in range(-1,2):
						var tile:=key+Vector2i(dx,dz)
						if not _cuts.has(tile):_cuts[tile]=[]
						_cuts[tile].append(p)
		_areas.append(border.grow(5.5))

func floor_at(p:Vector3)->float:
	var tile:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	var y:=p.y
	if _cuts.has(tile):
		for q:Vector3 in _cuts[tile]:
			var d:=(q.x-p.x)*(q.x-p.x)+(q.z-p.z)*(q.z-p.z)
			if d<30.25:
				y=minf(y,lerpf(q.y,p.y,smoothstep(10.89,30.25,d)))
	return y

func recess(points:PackedVector3Array)->void:
	if _areas.is_empty():return
	# These terrain tiles are axis-aligned grid patches with an optional
	# skirt. First and last vertices sit on opposite corners.
	var a:=Vector2(points[0].x,points[0].z)
	var b:=Vector2(points[-1].x,points[-1].z)
	var tile:=Rect2(a,b-a).abs().grow(.1)
	for area in _areas:
		if not area.intersects(tile):continue
		for i in points.size():
			var p:=points[i]
			p.y=floor_at(p)
			points[i]=p
		return

func trim(samples:PackedFloat32Array,distance_column:int)->PackedFloat32Array:
	if _areas.is_empty():return samples
	# Edge and grove anchors were baked against the previous soil surface.
	# Omit only those that would now hang in the air.
	var out:=PackedFloat32Array()
	var start:=0
	for i in range(0,samples.size(),8):
		if samples[i+distance_column]>19.:continue
		var p:=Vector3(samples[i],samples[i+1],samples[i+2])
		if p.y-floor_at(p)>.05:
			out.append_array(samples.slice(start,i))
			start=i+8
	if start==0:return samples
	out.append_array(samples.slice(start))
	return out

# Guide an errant kart inward before the edge closes. A fall uses the
# full-width threshold first so the taper can never sweep a kart off.
func width(d:float,side:float,nominal:float)->float:
	if nominal<=4.32:return nominal
	var s:=fposmod(d,length)
	for site:Array in sites:
		if s>=site[0] and s<site[1] and side*site[2]>.0:
			return lerpf(4.32,nominal,smoothstep(.0,12.,site[1]-s))
	return 4.32

extends RefCounted
## Destinations in road-trip order. Race distance is the graded centerline.
const STOPS:=[
	{"code":"JOTR","park":"Joshua Tree","trail":"Hidden Valley","title":"Boulder Nightshift","distance":1.3155,"state":"California"},
	{"code":"BRCA","park":"Bryce Canyon","trail":"Navajo Loop","title":"Hoodoo Hop","distance":1.8301,"state":"Utah"},
	{"code":"YOSE","park":"Yosemite","trail":"Cook’s Meadow Loop","title":"Granite Curtain","distance":1.21496,"state":"California"},
	{"code":"OLYM","park":"Olympic","trail":"Hall of Mosses","title":"Mosslight Run","distance":.98474,"state":"Washington"},
	{"code":"ROMO","park":"Rocky Mountain","trail":"Bear Lake Loop","title":"Mirror Lake Rally","distance":.95071,"state":"Colorado"},
	{"code":"WHSA","park":"White Sands","trail":"Dune Life Nature Trail","title":"Gypsum Glide","distance":1.26278,"state":"New Mexico"},
	{"code":"GRSM","park":"Great Smoky Mountains","trail":"Fighting Creek Nature Trail","title":"Firefly Run","distance":1.40383,"state":"Tennessee"},
	{"code":"YELL","park":"Yellowstone","trail":"Mud Volcano Trail","title":"Sulphur Switch","distance":1.22368,"state":"Wyoming"},
	{"code":"ACAD","park":"Acadia","trail":"Great Head Trail","title":"Granite Tideway","distance":2.19174,"state":"Maine"},
	{"code":"REDW","park":"Redwood","trail":"Lady Bird Johnson Grove","title":"Cathedral Run","distance":1.3887,"state":"California"},
	{"code":"MORA","park":"Mount Rainier","trail":"Nisqually Vista","title":"Glacier Ribbon","distance":.86417,"state":"Washington"},
	{"code":"LAVO","park":"Lassen Volcanic","trail":"Lily Pond & Reflection Lake","title":"Cinder & Glass","distance":1.73476,"state":"California"},
	{"code":"SUCR","park":"Sunset Crater Volcano","trail":"Lava Flow Trail","title":"Black Rock Bonus","distance":1.09271,"state":"Arizona"}
]

static func index(code:String)->int:
	for i in STOPS.size():
		if STOPS[i].code==code:return i
	return 0

static func line(code:String)->PackedVector2Array:
	var file:="res://atlas/"+code+"/line.dat"
	if code=="JOTR":file="res://trace.dat"
	if code=="BRCA":file="res://bryce/trace.dat"
	var a:=FileAccess.get_file_as_bytes(file).to_float32_array()
	var out:=PackedVector2Array()
	for i in range(0,a.size(),35):out.append(Vector2(a[i],a[i+2]))
	if not out.is_empty():out.append(out[0])
	return out

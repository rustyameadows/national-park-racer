extends RefCounted
## Shared by the track, the landscape and all twelve cars. One texture per course.
## Coordinates are absolute in the course's local survey frame, including shortcuts.
var valley:ImageTexture
var probes:ImageTexture
var trees:ImageTexture
var mapping:Vector4
var stone:=Vector3(.90,.69,.43)
var receivers:Array[ShaderMaterial]=[]
var racers:Array[ShaderMaterial]=[]

func _init(code:String)->void:
	var packed:=FileAccess.get_file_as_bytes("res://lighting/"+code+".dat")
	if packed.size()<24:
		push_error("Missing bounce map for "+code)
		return
	var w:=packed.decode_u32(0)
	var h:=packed.decode_u32(4)
	var stride:=packed.decode_float(20)
	var data:=packed.slice(24).decompress(packed.decode_u32(8),FileAccess.COMPRESSION_DEFLATE)
	if data.size() not in [4*w*h,6*w*h] or stride<=0.:
		push_error("Invalid bounce map for "+code)
		return
	mapping=Vector4(packed.decode_float(12),packed.decode_float(16),1./(w*stride),1./(h*stride))
	var sampler:=Image.create_from_data(w,h,false,Image.FORMAT_RGBA8,data.slice(0,4*w*h))
	if data.size()==6*w*h:
		var cover:=Image.create_from_data(w,h,false,Image.FORMAT_RG8,data.slice(4*w*h))
		trees=ImageTexture.create_from_image(cover)
	sampler.generate_mipmaps()
	probes=ImageTexture.create_from_image(sampler)
	match code:
		"JOTR":
			stone=Vector3(1.,.59,.31)
			valley=preload("res://atlas/relief.gd").read_map("res://lighting/valley.dat")
		"BRCA":stone=Vector3(1.,.365,.17)
		"OLYM","REDW","GRSM":stone=Vector3(.68,.84,.44)
		"ACAD","MORA","ROMO","LAVO","YOSE":stone=Vector3(.92,.84,.64)
		"WHSA":stone=Vector3(.95,.89,.83)

func track(road:ShaderMaterial)->void:
	add(road)
	if trees:
		road.set_shader_parameter("canopy",trees)
		road.set_shader_parameter("has_trees",true)

func add(mat:ShaderMaterial,vehicle:=false)->void:
	if not probes or receivers.has(mat):return
	mat.set_shader_parameter("basin_map",probes)
	mat.set_shader_parameter("basin_rect",mapping)
	receivers.append(mat)
	if vehicle:racers.append(mat)

func relight(night:bool,wet:float,snow:float)->void:
	var bounce:=stone.lerp(Vector3(.74,.84,1.),snow)
	bounce=bounce.lerp(Vector3(.40,.55,.64),wet*.72)*(1.-wet*.25)
	if night:bounce=Vector3(.082,.129,.29)
	var params:=Vector4(bounce.x,bounce.y,bounce.z,0. if night else 1.-maxf(wet,snow)*.77)
	for mat in receivers:mat.set_shader_parameter("basin_color",params)
	for mat in racers:mat.set_shader_parameter("racer_wet",wet)

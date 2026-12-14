extends Node3D
var surface:=ShaderMaterial.new()
const Regions=preload("regions.gd")
func build(route:RefCounted,grain:ImageTexture)->void:
	var id:String=route.code
	var config:Array=Regions.PAINT[id]
	surface.shader=preload("land.gdshader")
	surface.set_shader_parameter("soil",config[0])
	surface.set_shader_parameter("grass",config[1])
	surface.set_shader_parameter("cliff",config[2])
	surface.set_shader_parameter("grain",grain)
	surface.set_shader_parameter("relief",preload("res://cork.png"))
	surface.set_shader_parameter("altitude",route.meta.datum)
	surface.set_shader_parameter("snowline",config[4])
	surface.set_shader_parameter("park",Regions.PAINT.keys().find(id))
	var indices:=PackedInt32Array()
	for row in 34:
		for col in 34:
			var j:=row*35+col
			indices.append_array(PackedInt32Array([j,j+1,j+35,j+1,j+36,j+35]))
	var bytes:=FileAccess.get_file_as_bytes(route.folder+"terrain.dat")
	var file:=StreamPeerBuffer.new()
	file.data_array=bytes.slice(4).decompress(bytes.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_INDEX]=indices
	while file.get_available_bytes()>0:
		var step:=file.get_32()
		data[Mesh.ARRAY_VERTEX]=file.get_data(14700)[1].to_vector3_array()
		data[Mesh.ARRAY_NORMAL]=file.get_data(14700)[1].to_vector3_array()
		data[Mesh.ARRAY_COLOR]=file.get_data(19600)[1].to_color_array()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var block:=MeshInstance3D.new()
		block.mesh=mesh
		block.material_override=surface
		if step>2:block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(block)

func climate(snow:float,wet:float,night:bool,fog:float)->void:
	surface.set_shader_parameter("snow",snow)
	surface.set_shader_parameter("wet",wet)
	surface.set_shader_parameter("mist",Color("242c58") if night else Color("9ab6e0"))
	surface.set_shader_parameter("haze_scale",fog)

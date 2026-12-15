extends Node3D
var surface:=ShaderMaterial.new()
var skyline:ShaderMaterial
const Basin=preload("relief.gd")
const Regions=preload("regions.gd")
func build(route:RefCounted,grain:ImageTexture,trail:RefCounted=null)->void:
	var shelf:=preload("res://verges.gd").new(route)
	if not trail:
		shelf.survey(route)
		route.edge_data=shelf.trim(route.edge_data,3)
		route.tree_data=shelf.trim(route.tree_data,4)
	var id:String=route.code
	var config:Array=Regions.PAINT[id]
	surface.shader=preload("land.gdshader")
	if id=="GRSM" or (trail and id=="OLYM"):
		# Fighting Creek and the Hoh walk look through a low canopy. Fog
		# the slopes along with the trees so distant trunks stay in shadow.
		var forest := Shader.new()
		forest.code="#define OLYM_FOG\n"+surface.shader.code
		surface.shader=forest
	surface.set_shader_parameter("soil",config[0])
	surface.set_shader_parameter("grass",config[1])
	surface.set_shader_parameter("cliff",config[2])
	surface.set_shader_parameter("grain",grain)
	surface.set_shader_parameter("relief",preload("res://cork.png"))
	surface.set_shader_parameter("altitude",route.meta.datum)
	surface.set_shader_parameter("snowline",config[4])
	surface.set_shader_parameter("park",Regions.PAINT.keys().find(id))
	if id in ["YOSE","MORA","ROMO","LAVO"]:
		var tail:=StreamPeerBuffer.new()
		surface.set_shader_parameter("watershed",Basin.read_map(route.folder+"relief.dat",tail))
		surface.set_shader_parameter("cuts",Basin.read_map("res://atlas/facets.dat"))
		_high_forest(tail)
	if trail:
		trail.paint(surface)
		if skyline:skyline.set_shader_parameter("roam",true)
	var block_id:=0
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
		if not trail:shelf.recess(data[Mesh.ARRAY_VERTEX])
		data[Mesh.ARRAY_NORMAL]=file.get_data(14700)[1].to_vector3_array()
		data[Mesh.ARRAY_COLOR]=file.get_data(19600)[1].to_color_array()
		if trail:
			data[Mesh.ARRAY_INDEX]=indices
			trail.restore(data,block_id)
			var span:=roundi(sqrt(data[Mesh.ARRAY_VERTEX].size()))
			trail.ground.tile(data[Mesh.ARRAY_VERTEX],span)
			if span>35:step=2
		block_id+=1
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		var block:=MeshInstance3D.new()
		block.mesh=mesh
		block.material_override=surface
		if step>2:block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(block)

# Distant trees cost two triangles per crown. Splitting into sectors
# lets the camera cull the slopes on the opposite side of the valley.
func _high_forest(file:StreamPeerBuffer)->void:
	skyline=ShaderMaterial.new()
	skyline.shader=preload("ridge.gdshader")
	var shape:=ArrayMesh.new()
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([
		Vector3(-.218,-.130,0),Vector3(.218,-.130,0),Vector3(0,.683,0),
		Vector3(-.156,.332,0),Vector3(.156,.332,0),Vector3(0,1,0)])
	shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	shape.custom_aabb=AABB(Vector3(-.30,-.15,-.30),Vector3(.60,1.16,.60))
	while file.get_available_bytes()>0:
		var count:=file.get_32()
		if count==0:continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.use_custom_data=true
		mm.mesh=shape
		mm.instance_count=count
		var packed:PackedByteArray=file.get_data(count*64)[1]
		mm.buffer=packed.to_float32_array()
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=mm
		batch.material_override=skyline
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)

func climate(snow:float,wet:float,night:bool,fog:float)->void:
	surface.set_shader_parameter("night",float(night))
	surface.set_shader_parameter("snow",snow)
	surface.set_shader_parameter("wet",wet)
	surface.set_shader_parameter("mist",Color("242c58") if night else Color("9ab6e0"))
	surface.set_shader_parameter("haze_scale",fog)
	if skyline:
		for param:String in ["mist","haze_scale","wet","snow","night"]:
			skyline.set_shader_parameter(param,surface.get_shader_parameter(param))

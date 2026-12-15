extends Node3D
## Each block is a piece of the same 1 m USGS 3DEP bare-earth surface.
## A short lip conceals joints between differently sampled mesh levels.
var index_cache:Dictionary={}
var mat:=ShaderMaterial.new()
func build(route:RefCounted,grain:ImageTexture,trail:RefCounted=null)->void:
	mat.shader=preload("terrain.gdshader")
	if trail:
		var local:=Shader.new()
		local.code="#define BASIN_VISIT\n"+mat.shader.code
		mat.shader=local
		trail.desert=mat
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("units_per_meter",route.scale_m)
	if trail:trail.paint(mat)
	var block_id:=0
	var file:=FileAccess.open("res://mesh.dat",FileAccess.READ)
	while file.get_position()<file.get_length():
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		var rows:=file.get_32()
		var cols:=file.get_32()
		var size:=rows*cols
		data[Mesh.ARRAY_VERTEX]=file.get_buffer(size*12).to_vector3_array()
		data[Mesh.ARRAY_NORMAL]=file.get_buffer(size*12).to_vector3_array()
		data[Mesh.ARRAY_COLOR]=file.get_buffer(size*16).to_color_array()
		if trail:
			trail.restore(data,block_id)
			if rows==cols:
				cols=roundi(sqrt(data[Mesh.ARRAY_VERTEX].size()))
				rows=cols
				trail.ground.tile(data[Mesh.ARRAY_VERTEX],cols)
		block_id+=1
		if data[Mesh.ARRAY_INDEX]==null:data[Mesh.ARRAY_INDEX]=indices(rows,cols)
		var block:=MeshInstance3D.new()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		block.mesh=mesh
		block.material_override=mat
		if rows>2 and rows<96:block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(block)
	file.close()

func indices(rows:int,cols:int)->PackedInt32Array:
	var key:=Vector2i(rows,cols)
	if not index_cache.has(key):
		var ids:=PackedInt32Array()
		for r in rows-1:
			for c in cols-1:
				var j:=r*cols+c
				ids.append_array(PackedInt32Array([j,j+1,j+cols,j+1,j+cols+1,j+cols]))
		index_cache[key]=ids
	return index_cache[key]

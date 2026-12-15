extends Node3D
## Each block is a piece of the same 1 m USGS 3DEP bare-earth surface.
## A short lip conceals joints between differently sampled mesh levels.
const Basin=preload("res://atlas/relief.gd")
var index_cache:Dictionary={}
var mat:=ShaderMaterial.new()
func build(route:RefCounted,grain:ImageTexture)->void:
	var shelf:=preload("res://verges.gd").new(route)
	shelf.survey(route)
	mat.shader=preload("terrain.gdshader")
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("watershed",Basin.read_map("res://bryce/relief.dat"))
	mat.set_shader_parameter("cuts",Basin.read_map("res://atlas/facets.dat"))
	mat.set_shader_parameter("units_per_meter",route.scale_m)
	var file:=FileAccess.open("res://bryce/mesh.dat",FileAccess.READ)
	while file.get_position()<file.get_length():
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		var rows:=file.get_32()
		var cols:=file.get_32()
		var size:=rows*cols
		data[Mesh.ARRAY_VERTEX]=file.get_buffer(size*12).to_vector3_array()
		shelf.recess(data[Mesh.ARRAY_VERTEX])
		data[Mesh.ARRAY_NORMAL]=file.get_buffer(size*12).to_vector3_array()
		data[Mesh.ARRAY_COLOR]=file.get_buffer(size*16).to_color_array()
		var key:=Vector2i(rows,cols)
		if not index_cache.has(key):
			var ids:=PackedInt32Array()
			for r in rows-1:
				for c in cols-1:
					var j:=r*cols+c
					ids.append_array(PackedInt32Array([j,j+1,j+cols,j+1,j+cols+1,j+cols]))
			index_cache[key]=ids
		data[Mesh.ARRAY_INDEX]=index_cache[key]
		var block:=MeshInstance3D.new()
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
		block.mesh=mesh
		block.material_override=mat
		if rows>2 and rows<96:block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(block)
	file.close()

func set_night(active:bool)->void:
	mat.set_shader_parameter("bounce_strength",.12 if active else 1.)

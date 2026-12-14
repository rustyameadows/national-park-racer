extends Node3D
## Weathered monzogranite. The underlying relief is 3DEP. These separate
## split-face blocks follow measured breaks in slope and bare rock in NAIP.
var rng:=RandomNumberGenerator.new()

func build(_route:RefCounted,grain:ImageTexture)->void:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("granite.gdshader")
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("fleck",preload("cork.png"))
	rng.seed=1867
	var templates:Array[Mesh]=[]
	for i in 21:templates.append(_template(8 if i<10 else 4 if i<16 else 2))
	var data:=FileAccess.get_file_as_bytes("res://granite.dat").to_float32_array()
	var boxes:Dictionary={}
	for i in range(0,data.size(),16):
		var r:=Vector3(data[i],data[i+4],data[i+8]).length()
		var t:=data[i+15]
		var id:=rng.randi_range(0,9) if t<32. and r>1. or r>5. and t<99. else (rng.randi_range(10,15) if r>1.25 or t<18. else rng.randi_range(16,20))
		var key:=Vector3i(floori(data[i+3]/266.),floori(data[i+11]/266.),id)
		if not boxes.has(key):boxes[key]=[]
		boxes[key].append(i)
	for key:Vector3i in boxes:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=templates[key.z]
		batch.instance_count=boxes[key].size()
		var values:=PackedFloat32Array()
		for i:int in boxes[key]:
			values.append_array(data.slice(i,i+15))
			values.append(1.)
		batch.buffer=values
		var mi:=MultiMeshInstance3D.new()
		mi.multimesh=batch
		mi.material_override=mat
		if key.z>=16:mi.visibility_range_end=275.
		if key.z>=10 and key.z<16:mi.visibility_range_end=797.
		add_child(mi)

func _template(n:int)->Mesh:
	var vertices:=PackedVector3Array()
	var norms:=PackedVector3Array()
	var ids:=PackedInt32Array()
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var expn:=rng.randf_range(2.5,5.25)
	var phase:=Vector3(rng.randf()*9.,rng.randf()*9.,rng.randf()*9.)
	for side in 6:
		var k:=side%3
		var signv:=1. if side<3 else -1.
		var nn:=n+1
		for y in nn:
			for x in nn:
				var u:=Vector3.ZERO
				u[k]=signv
				u[(k+1)%3]=(2.*x/n-1.)*signv
				u[(k+2)%3]=2.*y/n-1.
				var l:=pow(pow(absf(u.x),expn)+pow(absf(u.y),expn)+pow(absf(u.z),expn),-1./expn)
				var p:=u*l
				var wobble:=.069*sin(p.dot(Vector3(1.7,3.52,-1.28))+phase.x)+.056*cos(p.dot(Vector3(-3.03,1.27,2.03))+phase.y)
				wobble+=.021*sin(p.dot(Vector3(-6.31,6.1,3.8))+phase.z)
				var taper:=sin(phase.z)*.133*p.y
				var pt:=p*(1.+wobble+taper)+Vector3(.113*p.y*sin(phase.x),.12*p.z*cos(phase.y),.13*p.x*sin(phase.y))
				st.add_vertex(pt)
				var j:=vertices.size()
				vertices.append(pt)
				if x and y:
					for index:int in [j-nn-1,j-1,j-nn,j-nn,j-1,j]:st.add_index(index)
	st.generate_normals()
	return st.commit()

extends Node3D
## Weathered monzogranite. The underlying relief is 3DEP. These separate
## split-face blocks follow measured breaks in slope and bare rock in NAIP.
var rng:=RandomNumberGenerator.new()

var mat:=ShaderMaterial.new()
func build(_route:RefCounted,grain:ImageTexture,trail:RefCounted=null)->void:
	mat.shader=preload("granite.gdshader")
	mat.set_shader_parameter("grain",grain)
	mat.set_shader_parameter("fleck",preload("cork.png"))
	rng.seed=1867
	var templates:Array[Mesh]=[]
	for i in 21:templates.append(_template(i))
	var data:=FileAccess.get_file_as_bytes("res://granite.dat").to_float32_array()
	if trail:data.append_array(FileAccess.get_file_as_bytes("res://explore/JOTR_faces.dat").to_float32_array())
	var boxes:Dictionary={}
	for i in range(0,data.size(),16):
		var r:=Vector3(data[i],data[i+4],data[i+8]).length()
		var t:=data[i+15]
		var id:=rng.randi_range(0,9) if t<32. and r>1. or r>5. and t<99. else (rng.randi_range(10,15) if r>1.25 or t<18. else rng.randi_range(16,20))
		# Smaller cells stop far-side talus entering all four shadow cascades.
		var span:=132. if id>=16 else 168. if id>=10 else 148.
		var key:=Vector3i(floori(data[i+3]/span),floori(data[i+11]/span),id)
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
		var count:int=trail.ground.fit_granite(values,_route) if trail else batch.instance_count
		batch.buffer=values
		if trail:batch.visible_instance_count=count
		var mi:=MultiMeshInstance3D.new()
		mi.multimesh=batch
		mi.material_override=mat
		if key.z>=16:mi.visibility_range_end=275.
		if key.z>=10 and key.z<16:mi.visibility_range_end=797.
		add_child(mi)

# Each template has one set of joint planes. A split stone shares the outer
# planes between its two halves, so opposing edges of a cleft fit together.
func _template(id:int)->Mesh:
	var st:=SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rounded:=id in [0,1,10,16]
	var bevel:=rng.randf_range(.48,.73) if rounded else rng.randf_range(.17,.41)
	var phase:=Vector3(rng.randf()*9.,rng.randf()*9.,rng.randf()*9.)
	var planes:=PackedVector4Array()
	for i in 7:
		var az:=TAU*(float(i)/7.+.051*sin(phase.z+i*2.))
		var ny:=-.32 if i%3==0 else .31+.95*cos(phase.y+float(i)*1.73)
		var normal:=Vector3(cos(az),ny,sin(az)).normalized()
		var extent:=1.07+.18*sin(phase.x+i*2.93)
		if i==0 and not rounded:
			normal=Vector3(.6*sin(phase.y),1.,.54*cos(phase.z)).normalized()
			extent=.84
		planes.append(Vector4(normal.x,normal.y,normal.z,extent))
	# Some blocks part vertically, others shed a thinner sloping cap.
	var axis:=0 if id in [4,7,14] else 1 if id in [5,8,15] else 2 if id==9 else -1
	var steps:=7 if id<10 else 4 if id<16 else 2
	if axis<0:
		_piece(st,steps,planes,bevel,phase,axis,0.,0.)
	else:
		var cut:=.29+.11*sin(phase.y) if axis==1 else .34*sin(phase.x)
		var base:=0
		for side:float in [-1.,1.]:
			base+=_piece(st,5 if id<10 else 3,planes,bevel,phase,axis,cut,side,base)
	st.generate_normals()
	return st.commit()

# Project a welded cube grid onto an intersection of gently bevelled planes.
# The grid for each half starts at its own centre to resolve the split face.
func _piece(st:SurfaceTool,n:int,planes:PackedVector4Array,bevel:float,
		phase:Vector3,axis:int,cut:float,side:float,base:=0)->int:
	var center:=Vector3.ZERO
	var scale:=Vector3.ONE
	if axis>=0:
		center[axis]=.5*(side+cut)
		scale[axis]=.5*(1.-side*cut)
	var shared:Dictionary={}
	for face in 6:
		var k:=face%3
		var positive:=face<3
		var row:=n+1
		var ids:=PackedInt32Array()
		for y in row:
			for x in row:
				var key:=Vector3i.ZERO
				key[k]=n if positive else 0
				key[(k+1)%3]=x if positive else n-x
				key[(k+2)%3]=y
				if not shared.has(key):
					var u:=2.*Vector3(key)/n-Vector3.ONE
					var ray:=u*scale
					var radius:=1.53-.77*bevel
					var margin:=radius*radius-center.length_squared()
					var b:=center.dot(ray)
					var bound:=maxf(1.,(b+sqrt(b*b+margin*ray.length_squared()))/margin)
					for plane in planes:
						var normal:=Vector3(plane.x,plane.y,plane.z)
						var limit:=ray.dot(normal)/(plane.w-center.dot(normal))
						var shoulder:=maxf(0.,bevel-absf(bound-limit))
						bound=maxf(bound,limit)+.25*shoulder*shoulder/bevel
					var p:=center+ray/bound
					var pocket:=0.
					if axis>=0:
						var depth:=absf(p[axis]-cut)
						pocket=1.-smoothstep(.0,.136,depth)
						var h:=p[(axis+1)%3]
						var w:=p[(axis+2)%3]
						# Firm contact at the foot. A taper opens the joint
						# towards one outer lip, weathered back on both sides.
						var lip:=smoothstep(.42,.96,maxf(absf(h),absf(w)))
						var gap:=-.026+lip*(.046+.009*h+.008*sin(5.*w+phase.x))
						p[axis]+=side*gap*(1.-smoothstep(.0,.32,depth))
						p[axis]+=(.21*h*sin(phase.y)+.14*w*cos(phase.x))*(1.-absf(p[axis]))
					var ripple:=.051*sin(p.dot(Vector3(1.7,3.52,-1.28))+phase.x)
					ripple+=.041*cos(p.dot(Vector3(-3.03,1.27,2.03))+phase.y)
					ripple+=.016*sin(p.dot(Vector3(-6.31,6.1,3.8))+phase.z)
					var lean:=Vector3(.127*p.y*sin(phase.x),.089*p.z*cos(phase.y),.097*p.x*sin(phase.y))
					shared[key]=base+shared.size()
					st.set_uv(Vector2(pocket,0.))
					st.add_vertex(p*(1.+ripple+.078*sin(phase.z)*p.y)+lean)
				var j:=ids.size()
				ids.append(shared[key])
				if x and y:
					for index:int in [j-row-1,j-1,j-row,j-row,j-1,j]:
						st.add_index(ids[index])
	return shared.size()

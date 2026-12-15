extends Node3D
## DEM shorelines, broken granite and the Yosemite Creek freefalls. World
## vectors use the same 1.65:1 scale as the centerline and terrain tiles.
var stone:=ShaderMaterial.new()
var water:ShaderMaterial
var veil:ShaderMaterial
var rng:=RandomNumberGenerator.new()
const Palette=preload("regions.gd")

func build(r:RefCounted,grain:ImageTexture)->void:
	if r.code in ["ACAD","ROMO","LAVO"]:
		water=ShaderMaterial.new()
		water.shader=preload("inlet.gdshader")
		water.set_shader_parameter("grain",grain)
		water.set_shader_parameter("coast",float(r.code=="ACAD"))
		var mesh:=PlaneMesh.new()
		var plane:=MeshInstance3D.new()
		var center:=Vector2.ZERO
		match r.code:
			"ACAD":mesh.size=Vector2(58000.,58000.)
			"ROMO":
				# Include the eastern outlet below the course causeway.
				mesh.size=Vector2(346.,244.)*1.65
				center=Vector2(41.,0.)
			"LAVO":
				mesh.size=Vector2(450.,184.)*1.65
				center=Vector2(-106.,83.)
		plane.position=Vector3(center.x*1.65,r.water,center.y*1.65)
		plane.mesh=mesh
		plane.material_override=water
		plane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plane)
	if r.code=="YOSE":
		veil=ShaderMaterial.new()
		veil.shader=preload("falls.gdshader")
		veil.set_shader_parameter("grain",grain)
		# Local transects of the 3DEP elevation change down the granite face.
		_fall(r,Vector3(-455,1958,-1302),Vector3(-489,1530,-1183),49.)
		_fall(r,Vector3(-493,1379,-773),Vector3(-477,1258,-667),24.)
	if r.code in ["WHSA","SUCR","YELL"]:return
	stone.shader=preload("outcrop.gdshader")
	stone.set_shader_parameter("grain",grain)
	stone.set_shader_parameter("cork",preload("res://cork.png"))
	stone.set_shader_parameter("cliff",Palette.PAINT[r.code][2])
	rng.seed=68411
	var variants:=[]
	for i in 5:variants.append(_shape(7+i%3))
	var batches:={}
	var a:PackedFloat32Array=r.edge_data
	var crags:bool=r.code in ["ACAD","ROMO","LAVO","MORA"]
	for i in range(0,a.size(),8):
		var p:=Vector3(a[i],a[i+1],a[i+2])
		var d:=a[i+3]
		var sun:=a[i+5]
		var outcrop:=smoothstep(.22,.71,sun)
		var patch:=.54+.24*sin(p.x*.31+p.z*.064)+.23*sin(p.x*.15-p.z*.38)
		var chance:float=(.084+.45*outcrop if crags else .016 if r.code=="YOSE" else .067)*(.28+1.68*patch)
		if a[i+6]>chance:continue
		var kind:=rng.randi_range(0,4)
		var key:=Vector3i(floori(p.x/117.),floori(p.z/117.),kind)
		var size:=.22+pow(a[i+7],2.7)*(1.36+3.73*outcrop if crags else .96)
		size=minf((d-6.08)*.78,size)
		if size<.13:continue
		var dimension:=Vector3(size,rng.randf_range(.48,1.07)*size,size*rng.randf_range(.52,1.09))
		var axes:=Basis(Vector3.UP,rng.randf_range(-PI,PI))*Basis(Vector3.RIGHT,rng.randf_range(-.26,.26))
		if not batches.has(key):batches[key]=[]
		batches[key].append(Transform3D(axes.scaled_local(dimension),p-Vector3.UP*dimension.y*.14))
	for key:Vector3i in batches:
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=variants[key.z]
		mm.instance_count=batches[key].size()
		for i in mm.instance_count:mm.set_instance_transform(i,batches[key][i])
		var batch:=MultiMeshInstance3D.new()
		batch.multimesh=mm
		batch.material_override=stone
		add_child(batch)

func _shape(n:int)->Mesh:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev:=[]
	for k in 4:
		var ring:=[]
		for i in n:
			var a:=TAU*(i+.05+.13*k+rng.randf_range(-.08,.08))/n
			var rad:float=[.72,1.,.81,.44][k]*rng.randf_range(.83,1.06)
			var y:float=[-.76,.12,.65,.93][k]+rng.randf_range(-.13,.08)
			ring.append(Vector3(cos(a)*rad+.12*y,y,sin(a)*rad))
		for i in n:
			var j:=(i+1)%n
			if k>0:
				_face(s,prev[i],prev[j],ring[j])
				_face(s,prev[i],ring[j],ring[i])
			if k==3:_face(s,ring[i],ring[j],Vector3(.08,1.,0.))
		prev=ring
	return s.commit()

func _face(s:SurfaceTool,a:Vector3,b:Vector3,c:Vector3)->void:
	var normal:=(c-a).cross(b-a).normalized()
	for p:Vector3 in [a,b,c]:
		s.set_normal(normal.lerp(p.normalized(),.32).normalized())
		s.add_vertex(p)

func _fall(r:RefCounted,top:Vector3,base:Vector3,w:float)->void:
	var s:=SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in 41:
		var f:=row/40.
		var center:=top.lerp(base,sqrt(f))
		center.y=lerpf(top.y,base.y,f)-r.meta.datum
		center.x+=2.*sin(f*12.)
		for col in 13:
			var side:=col/6.-1.
			var delta:=Vector3(side*w*(.56+.87*f),0.,-12.*side*side)
			s.set_uv(Vector2(.5+.5*side,f))
			s.add_vertex((center+delta)*r.scale_m)
			if col and row:
				var m:=row*13+col
				for i in [m-14,m-1,m,m-14,m,m-13]:s.add_index(i)
	var node:=MeshInstance3D.new()
	node.mesh=s.commit()
	node.material_override=veil
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

func animate(t:float)->void:
	if water:water.set_shader_parameter("clock",t)
	if veil:veil.set_shader_parameter("clock",t)

func climate(snow:float,wet:float,night:bool,_mode:String)->void:
	if stone.shader:
		stone.set_shader_parameter("snow",snow)
		stone.set_shader_parameter("wet",wet)
	if water:
		water.set_shader_parameter("night",float(night))
		water.set_shader_parameter("wet",wet)
	if veil:veil.set_shader_parameter("night",float(night))

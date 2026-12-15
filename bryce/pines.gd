extends Node3D
## Ponderosa stands and scrub in the Bryce Amphitheater.
## NAIP reflectance guides the placement of the trees. Their heights
## and branching are inferred. Each template has unit diameter and height.

const UP:=Vector3.UP
const STRIDE:=9
const VARIANTS:=[4,3,2,3,2]
var _rng:=RandomNumberGenerator.new()
var _v:=PackedVector3Array()
var _n:=PackedVector3Array()
var _c:=PackedColorArray()
var _ix:=PackedInt32Array()
var _mat:=ShaderMaterial.new()


func build(route:RefCounted,grain:ImageTexture)->void:
	var shelf:=preload("res://verges.gd").new(route)
	shelf.survey(route)
	_rng.seed=113504
	_mat.shader=preload("spire.gdshader")
	_mat.set_shader_parameter("fibre",grain)
	var file:=FileAccess.get_file_as_bytes(get_script().resource_path.get_base_dir().path_join("forest.dat"))
	var data:=file.to_float32_array()
	if data.is_empty() or data.size()%STRIDE!=0:
		push_error("Missing or invalid forest.dat")
		return
	var trees:Array[Mesh]=[]
	var first:=PackedInt32Array()
	for tier in VARIANTS.size():
		first.append(trees.size())
		for j in VARIANTS[tier]:
			if tier<3:_pine(tier,j)
			else:_scrub(tier==3,j)
			trees.append(_mesh())
	# Tile the trees so canyons outside the camera frustum incur no draw
	# cost. Distance from the route selects a permanent level of detail.
	var groups:Dictionary={}
	for k in range(0,data.size(),STRIDE):
		var location:Vector3=route.geo(396600.+data[k],4165100.-data[k+1],data[k+2])
		if location.y-shelf.floor_at(location)>.1:continue
		var tier:=int(data[k+8])
		var id:=first[tier]+_rng.randi()%int(VARIANTS[tier])
		var cell:=165. if tier!=2 else 305.
		var tile:=Vector3i(floori(data[k]/cell),floori(data[k+1]/cell),id)
		if not groups.has(tile):groups[tile]=[]
		groups[tile].append(k)
	for tile:Vector3i in groups:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=trees[tile.z]
		var instances:Array=groups[tile]
		batch.instance_count=instances.size()
		for i in instances.size():
			var k:int=instances[i]
			var point:Vector3=route.geo(396600.+data[k],4165100.-data[k+1],data[k+2])
			var dimensions:=Vector3(data[k+4],data[k+3],data[k+4])*float(route.scale_m)
			var orientation:=Basis(UP,data[k+5]).scaled(dimensions)
			var color:=Color(.72,.95,1.).lerp(Color(1.,.945,.615),data[k+6])
			var value:=data[k+7]
			batch.set_instance_color(i,Color(color.r*value,color.g*value,color.b*value,1.))
			batch.set_instance_transform(i,Transform3D(orientation,point))
		var item:=MultiMeshInstance3D.new()
		item.multimesh=batch
		item.material_override=_mat
		var tier:=int(data[instances[0]+8])
		if tier>=2 and tier!=3:
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tier>=3:item.visibility_range_end=310.*route.scale_m
		add_child(item)


func _mesh()->ArrayMesh:
	var arr:=[]
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=_v
	arr[Mesh.ARRAY_NORMAL]=_n
	arr[Mesh.ARRAY_COLOR]=_c
	arr[Mesh.ARRAY_INDEX]=_ix
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	_v.clear()
	_n.clear()
	_c.clear()
	_ix.clear()
	return mesh


func _r(a:float,b:float)->float:
	return _rng.randf_range(a,b)


func _vertex(pos:Vector3,n:Vector3,paint:Color,value:float)->void:
	_v.append(pos)
	_n.append(n.normalized())
	_c.append(Color(paint.r*value,paint.g*value,paint.b*value,.47))


func _join(count:int)->void:
	var first:=_v.size()-count*2
	for i in count:
		var a:=first+i
		var b:=first+(i+1)%count
		_ix.append_array(PackedInt32Array([a,b,a+count, b,b+count,a+count]))


func _axis(lean:Vector3,t:float)->Vector3:
	return UP*t+lean*t*t


func _pine(tier:int,style:int)->void:
	var lean:=Vector3(_r(-.14,.14),0,_r(-.078,.078))
	var bark:=Color("94553b").lerp(Color("623b29"),_r(.0,.72))
	var dark:=Color("254839").lerp(Color("334f35"),_r(.0,1.))
	var light:=Color("76a255").lerp(Color("b0ad56"),_r(.0,.48))
	var crown:float=[.335,.43,.22,.5][style]
	var count:int=[11,7,5][tier]
	var rings:=[-.22,.01,.087,.29,.58,.92] if tier==0 else [-.18,.46,.9]
	var waist:=_r(.037,.058)
	for t:float in rings:
		for k in count:
			var a:=TAU*k/count
			var side:=Vector3(cos(a),0.,sin(a))
			var w:=waist*(1.-maxf(.0,t)*.88+.47*maxf(.0,1.-absf(t)*11.))
			var flake:=.88+.11*cos(k*2.88+t)+_r(-.067,.075)
			_vertex(_axis(lean,t)+side*w*flake,side,bark,flake+.086)
		if t>0.:_join(count)
	# A slender irregular central crown shows between radiating, upturned
	# branch fans. Distant silhouettes use only the scalloped outer rim.
	var layers:int=[11,10,8][tier]
	var sides:int=[10,9,8][tier]
	var mass:float=[.236,.334,.485][tier]
	for j in layers:
		var f:=float(j)/(layers-1)
		var t:=lerpf(crown,1.,f)
		var width:=mass*pow(maxf(.0001,1.-f),.57)*(.45 if j==0 else .78 if j%2==0 else 1.)
		var origin:=_axis(lean,t)
		var tone:=dark.lerp(light,.18+.41*f)
		for k in sides:
			var a:=TAU*(k+.36*(j%2))/sides
			var radial:=Vector3(cos(a),0,sin(a))
			var p:=origin+radial*width*_r(.68,1.16)
			p.y+=_r(-.105,.082)*width
			_vertex(p,radial+UP*(1.18 if j%2==1 else -.46),tone,_r(.78,1.16))
		if j>0:_join(sides)
	if tier==2:return
	var boughs:=34 if tier==0 else 15
	for j in boughs:
		var f:=float(j)/boughs
		var t:=lerpf(crown-.036,.968,f)
		var a:=j*2.39996+_r(-.27,.24)
		var ray:=Vector3(cos(a),0,sin(a))
		var origin:=_axis(lean,t)
		var w:=_r(.351,.587)*pow(1.-f,.51)
		var rise:=_r(-.045,.062)+.018*f
		var tone:=dark.lerp(light,_r(.08,.49)+.34*f)
		var tip:=origin+ray*w+UP*rise
		var foot:=origin.lerp(tip,.18) if tier==0 else origin
		if tier==0:
			_limb(origin,tip.lerp(origin,.25),.014*(1.-.53*f),bark)
			if j%2==0:
				var spur:=ray.rotated(UP,_r(.36,.77))
				_fan(foot,foot+spur*w*.69+UP*.026,tone,5)
		_fan(foot,tip,tone,6 if tier==0 else 5)
	if tier==0:
		for j in 9:
			var t:=_r(.085,crown)
			var p:=_axis(lean,t)
			var dir:=Vector3(cos(j*2.4),_r(-.25,.32),sin(j*2.4))
			_limb(p,p+dir*_r(.066,.208),.012,bark)


func _limb(a:Vector3,b:Vector3,w:float,paint:Color)->void:
	var side:=UP.cross(b-a).normalized()
	for f:float in [0.,1.]:
		for k in 4:
			var angle:=TAU*k/4.
			var radial:=UP*cos(angle)+side*sin(angle)
			_vertex(a.lerp(b,f)+radial*w*(1.-.68*f),radial,paint,.94+.14*cos(angle))
		if f>0.:_join(4)


func _fan(a:Vector3,b:Vector3,paint:Color,count:int)->void:
	var side:=UP.cross(b-a).normalized()
	var width:=a.distance_to(b)
	for k in 4:
		var f:float=[0.,.31,.76,1.][k]
		var w:float=[.033,.274,.226,.014][k]*width
		var middle:=a.lerp(b,f)+UP*width*(.135*f*f-.123*f)
		for i in count:
			var angle:=TAU*i/count+.44*(k%2)
			var radial:=side*sin(angle)+UP*cos(angle)*.51
			var value:=.93+.21*cos(angle)+.22*f+_r(-.076,.085)
			_vertex(middle+radial*w*_r(.72,1.38),radial,paint,value)
		if k>0:_join(count)


func _scrub(close:bool,style:int)->void:
	var count:=8 if close else 3
	var sides:=6 if close else 5
	var sage:Color=[Color("a4a45a"),Color("81936d"),Color("b7a049")][style]
	for j in count:
		var ray:=Vector3(cos(j*2.4),0,sin(j*2.4))
		var spread:=.0 if j==0 else _r(.18,.35)
		var top:=_r(.88,1.1)-spread*.94
		var w:=_r(.16,.29) if close else .32
		var paint:=Color("454c24").lerp(sage,_r(.53,1.))
		for row in 4:
			var t:float=[-.29,.27,.78,1.][row]
			var pos:=ray*spread*(.6+.4*t)+UP*t*top
			var radius:float=[.34,1.,.89,.014][row]*w
			for k in sides:
				var a:=TAU*k/sides+row*.22
				var side:=Vector3(cos(a),0,sin(a))
				var p:=pos+side*radius*_r(.72,1.27)+UP*_r(-.145,.115)*radius
				_vertex(p,side+UP*t,paint,(.61+t*.49)*_r(.89,1.16))
			if row>0:_join(sides)

func set_night(active:bool)->void:
	_mat.set_shader_parameter("bounce_strength",.12 if active else 1.)

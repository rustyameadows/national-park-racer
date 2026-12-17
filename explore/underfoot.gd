extends Node3D
## A small, deterministic moving window of ground cover. The imagery only
## supplies relative plant cover. Individual stems and species are art.
const Ground=preload("ground.gd")
const Herbs=preload("res://atlas/meadow_herbs.gd")
const Desert=preload("res://flora.gd")
const S=Herbs.Species
const WIDTH:=14.
const RADIUS:=3
var g:Ground
var batches:={}
var models:Array[Mesh]=[]
var material:ShaderMaterial
var river_rocks:ShaderMaterial
var center:=Vector2i(99999,99999)
var rng:=RandomNumberGenerator.new()
var pending:Array[Vector2i]=[]
var dry:=false
var wet:=false

func build(terrain:Ground,leaves:ShaderMaterial)->void:
	g=terrain
	dry=g.code=="JOTR"
	wet=g.code=="OLYM"
	if dry:
		# Reuse Hidden Valley's hand-carved sprays, blossoms and gravel.
		var maker:=Desert.new()
		maker._rng.seed=5823
		maker._make_shader()
		material=maker._material
		material.set_shader_parameter("surround",true)
		for i in 3:maker._pebbles(Vector3(sin(i*1.73),.0,cos(i*1.73))*.31)
		models.append(maker._batch())
		maker._grass(Vector3.ZERO,.31)
		maker._grass(Vector3(.21,.0,-.13),.24)
		maker._grass(Vector3(-.15,.0,-.21),.17)
		models.append(maker._batch())
		maker._brush(Vector3.ZERO,.55,true)
		models.append(maker._batch())
		maker._flowers(Vector3.ZERO,.42,false)
		models.append(maker._batch())
		maker._flowers(Vector3.ZERO,.34,true)
		models.append(maker._batch())
		maker.free()
	else:
		var types:=[S.FERN,S.SORREL,S.SALAL,S.SEEDLING,S.LEAVES,S.TRILLIUM] if wet else [S.GRASS,S.HAY,S.ASTER,S.LUPINE,S.LEAVES,S.SEEDLING]
		for id:int in types:models.append(Herbs.new().create(g.code,id,49))
		material=leaves.duplicate()
		material.set_shader_parameter("surround",true)
		if wet:
			# Water-rounded cobbles break the flat line of the gravel bed.
			# Reuse the small-stone modelling tools, with the river palette.
			var stones:=Desert.new()
			stones._rng.seed=163168
			var tint:=[Color("8a8277"),Color("655e57"),Color("a99a85"),Color("6c7072")]
			for i in 6:
				var q:=Vector3(cos(i*2.49),0.,sin(i*2.49))*.112*i
				var width:=.17 if i==0 else .093-i*.007
				stones._rock(q,Vector3(width,.56*width,width*1.36),tint[i%4])
			models.append(stones._batch())
			stones.free()
			river_rocks=material.duplicate()
			river_rocks.set_shader_parameter("river_stone",true)

func refresh(p:Vector2,body:Vector4,eye:Vector3,snow:float,rain:float)->void:
	material.set_shader_parameter("visitor",body)
	material.set_shader_parameter("lens_eye",eye)
	if not dry:
		material.set_shader_parameter("viewer",eye)
		material.set_shader_parameter("focus",Vector3(body.x,body.y,body.z))
		material.set_shader_parameter("roaming",true)
		material.set_shader_parameter("snow",snow)
		material.set_shader_parameter("wet",rain)
		if river_rocks:
			river_rocks.set_shader_parameter("wet",rain)
			river_rocks.set_shader_parameter("snow",snow)
	var cell:=Vector2i((p/WIDTH).floor())
	if cell!=center:
		center=cell
		for old:Vector2i in batches.keys():
			var d:Vector2i=(center-old).abs()
			if maxi(d.x,d.y)>RADIUS:
				batches[old].queue_free()
				batches.erase(old)
		pending.clear()
		for x in range(cell.x-RADIUS,cell.x+RADIUS+1):
			for y in range(cell.y-RADIUS,cell.y+RADIUS+1):
				var next:=Vector2i(x,y)
				if batches.has(next):continue
				var delta:=(next-center).length_squared()
				if delta>14:continue
				if delta<5:_grow(next)
				else:pending.append(next)
		pending.sort_custom(func(a,b):return (a-center).length_squared()>(b-center).length_squared())
	# A fast kart takes more than a second to cross a whole cell.
	# Spend a single cell at a time and prioritize the visible center.
	if not pending.is_empty():_grow(pending.pop_back())

func _kind(rich:float,patch:float)->int:
	var pick:=rng.randf()
	if dry:
		if pick<.37:return 0
		if rng.randf()>minf(.98,rich*2.07+patch*.32+.054):return -1
		if pick<.73:return 1
		if pick<.94 or rich<.19:return 2
		return 3 if patch<.65 else 4
	if wet:
		if pick<.33:return 0
		if pick<.65:return 1
		if pick<.736:return 2
		if pick<.773 and patch>.57:return 3
		if pick<.96:return 4
		return 5
	if pick<.75:return 0 if rich>.32 and patch<.65 else 1
	if pick<.834 and patch>.59:return 2
	if pick<.89 and patch>.68 and rich>.38:return 3
	if pick>.984 and rich>.66 and patch>.67:return 5
	return 1 if rich<.53 else 4

func _size(kind:int)->float:
	var factor:=rng.randf_range(.55,1.14)
	if dry:return factor*([.91,.92,.86,.84,.98][kind] as float)
	if wet:return factor*([1.10,.78,1.13,1.18,.94,.82][kind] as float)
	return factor*([.74,.69,.77,.78,.92,.98][kind] as float)

func _grow(key:Vector2i)->void:
	var node:=Node3D.new()
	add_child(node)
	batches[key]=node
	var start:=Vector2(key)*WIDTH
	if not g.bounds.grow(9.).intersects(Rect2(start,Vector2.ONE*WIDTH)):return
	rng.seed=hash(key)+78745
	var poses:=[]
	var paint:=[]
	for i in models.size():
		poses.append([])
		paint.append([])
	var count:=132 if dry else 135 if wet else 215
	for sample in count:
		var p:=start+Vector2(rng.randf(),rng.randf())*WIDTH
		if g.gap(p)<-7. or g.field.material(p)>0:continue
		var rich:=g.field.density(p)
		var patch:=clampf(.53+.22*sin(p.x*.6+p.y*.27)+.19*sin(p.y*.83-p.x*.141)+.14*cos(p.x*2.32+p.y*.49),.0,1.)
		if not dry and rng.randf()>rich*.72+patch*.6+.038:continue
		var kind:=_kind(rich,patch)
		if kind<0:continue
		var near:=g.nearest(p,false)
		if near.z<(1.50 if g.code=="YOSE" else .92 if wet else .58):continue
		if not dry and near.z<4.6 and rng.randf()<.75:continue
		var y:=g.bare(p)
		var slope:=Vector3(g.bare(p-Vector2(.35,.0))-g.bare(p+Vector2(.35,.0)),.70,g.bare(p-Vector2(.0,.35))-g.bare(p+Vector2(.0,.35))).normalized()
		if slope.y<.79 and (not dry or kind!=0):continue
		if not g.contact(p,.04,y+.18).is_equal_approx(p):continue
		var size:=_size(kind)*(.7+patch*.56)
		var width:float=size*(1. if dry else 1.18 if wet else 1.38)
		var bury:=.038 if kind!=0 or not dry else .009
		var pivot:=Vector3(p.x,y,p.y)*g.scale_m-Vector3.UP*bury
		var up:=Vector3.UP.lerp(slope,.9 if dry or kind==4 else .55).normalized()
		var pose:=Basis(Quaternion(Vector3.UP,up))*Basis(Vector3.UP,rng.randf()*TAU).scaled(Vector3(width,size,width))
		poses[kind].append(Transform3D(pose,pivot))
		var tint:=Color(.78,.91,1.01).lerp(Color(1.16,1.,.74),rng.randf())
		tint*=rng.randf_range(.8,1.07)
		tint.a=rng.randf()
		paint[kind].append(tint)
	if river_rocks and g.field.density(start+Vector2.ONE*(WIDTH*.5))<.45:
		# Sample bare areas on the survey, avoiding water, roads and the loop.
		for k in 92:
			var at:=start+Vector2(rng.randf(),rng.randf())*WIDTH
			if g.field.material(at)>0 or g.field.density(at)>.265:continue
			if g.nearest(at,false).z<3.1:continue
			var scale_r:=rng.randf_range(.43,1.27)
			var lean:=g.normal(at)
			if lean.y<.92:continue
			var up_axis:=Basis(Quaternion(Vector3.UP,lean))
			var turn:=Basis(Vector3.UP,rng.randf()*TAU)
			var origin:=Vector3(at.x,g.bare(at)-.012,at.y)*g.scale_m
			poses[6].append(Transform3D((up_axis*turn).scaled(Vector3.ONE*scale_r),origin))
			paint[6].append(Color(.8,.88,.94).lerp(Color(1.18,1.07,.99),rng.randf()))
	for i in models.size():
		if poses[i].is_empty():continue
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=models[i]
		mm.use_custom_data=not dry
		mm.instance_count=poses[i].size()
		for j in mm.instance_count:
			mm.set_instance_transform(j,poses[i][j])
			if not dry:mm.set_instance_custom_data(j,paint[i][j])
		var entry:=MultiMeshInstance3D.new()
		entry.multimesh=mm
		entry.material_override=river_rocks if wet and i==6 else material
		entry.visibility_range_end=75.
		if (not dry and i==4) or (not wet and i==0):
			entry.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(entry)

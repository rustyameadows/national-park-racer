extends Node3D
## Four canopy bands. A lap has fixed detail along the track. A park
## visit moves the close bands with the visitor, retaining the same roots.
const TreeCarver=preload("grove_tree.gd")
const S=TreeCarver.Species
const STRIDE:=8
const RANGE:=[22.,48.,143.]
const TILE:=[184.,269.,454.,962.]
const WOOD_TILE:=[117.,175.,288.,480.]
const BUDGET:=[212,518,2048]
var material:=ShaderMaterial.new()
var shade:=ShaderMaterial.new()
var batch_count:=0
var tree_count:=0
var upper_view:=false
var triangle_count:=0

# Dense ground-level forest conceals the far crowns. A sightline above
# the canopy needs the stands all the way across the river. Only the
# visual batches change, never collision, species or the shadow proxies.
func above_trees(raised:bool)->void:
	if upper_view==raised:return
	upper_view=raised
	for p:MultiMeshInstance3D in get_children():
		p.visibility_range_end=1840. if raised else float(p.get_meta("ground_limit",433.))

func cover(snow:float,wet:float)->void:
	material.set_shader_parameter("snow",clampf(snow,0.,1.))
	material.set_shader_parameter("wet",clampf(wet,0.,1.))

func _species(code:String,tier:int)->Array:
	match code:
		"GRSM":
			if tier>=2:return [S.MAPLE,S.MAPLE,S.MAPLE,S.SPRUCE]
			return [S.MAPLE,S.MAPLE,S.MAPLE,S.MAPLE,S.OAK,S.SPRUCE]
		"YOSE":
			if tier>=2:return [S.PONDEROSA,S.PONDEROSA,S.SPRUCE,S.OAK]
			return [S.PONDEROSA,S.PONDEROSA,S.PONDEROSA,S.OAK,S.OAK,S.SPRUCE]
		"OLYM":
			if tier>=2:return [S.MOSS,S.SPRUCE,S.SPRUCE]
			return [S.MOSS,S.MOSS,S.MOSS,S.SPRUCE,S.SPRUCE,S.SPRUCE]
		"REDW":
			if tier>=2:return [S.REDWOOD,S.REDWOOD,S.SPRUCE]
			return [S.REDWOOD,S.REDWOOD,S.REDWOOD,S.REDWOOD,S.SPRUCE,S.MOSS]
		"ACAD":
			if tier>=2:return [S.SHORE,S.SHORE,S.SPRUCE]
			return [S.SHORE,S.SHORE,S.SHORE,S.SPRUCE,S.SPRUCE,S.OAK]
		"YELL":
			return [S.LODGEPOLE,S.LODGEPOLE,S.LODGEPOLE,S.SNAG]
		"LAVO":
			return [S.PONDEROSA,S.PONDEROSA,S.SPRUCE,S.LODGEPOLE]
		"SUCR":
			return [S.PINYON,S.PINYON,S.SNAG,S.PINYON]
		_:
			if tier>=2:return [S.SPRUCE,S.SPRUCE,S.LODGEPOLE]
			return [S.SPRUCE,S.SPRUCE,S.SPRUCE,S.SPRUCE,S.LODGEPOLE]

# Each grid cell sees a sparse sample of the ribbon plus an overlap with
# all eight neighbours. A nearest-trunk query works in tree-local space.
const SPAN:=46.
func _key(p:Vector3)->Vector2i:
	return Vector2i(floori(p.x/SPAN),floori(p.z/SPAN))

func _ribbon(route:RefCounted)->Dictionary:
	var cells:Dictionary={}
	var samples:PackedVector3Array=route.points
	for k in range(0,samples.size(),6):
		var p:=samples[k]
		var tile:=_key(p)
		for dx in range(-1,2):
			for dz in range(-1,2):
				var key:=tile+Vector2i(dx,dz)
				if not cells.has(key):cells[key]=[]
				cells[key].append(p)
	return cells

func _height(cells:Dictionary,p:Vector3,dist:float)->float:
	var nearby:Array=cells.get(_key(p),[])
	var limit:=(dist+4.)*(dist+4.)
	var high:=-12.
	for q:Vector3 in nearby:
		var x:=q.x-p.x
		var z:=q.z-p.z
		if x*x+z*z<limit:high=maxf(high,q.y-p.y)
	return high+5.65

func build(route:RefCounted,grain:ImageTexture,trail:RefCounted=null)->void:
	var code:String=route.code
	var data:PackedFloat32Array=route.tree_data
	if data.is_empty() or code=="WHSA":return
	assert(data.size()%STRIDE==0)
	material.shader=preload("grove.gdshader")
	if trail and code=="OLYM":
		# Shadows share actual branches and instance transforms. A compact
		# cutout pass avoids sampling the bark shader in all four cascades.
		shade.shader=preload("res://explore/canopy.gdshader")
	material.set_shader_parameter("grain",grain)
	material.set_shader_parameter("tips",preload("grove_foliage.gd").new().texture())
	if shade.shader:shade.set_shader_parameter("tips",material.get_shader_parameter("tips"))
	material.set_shader_parameter("rainforest",code=="OLYM" or code=="REDW")
	var rng:=RandomNumberGenerator.new()
	rng.seed=142011
	var cells:=_ribbon(route)
	var models:Dictionary={}
	var groups:Dictionary={}
	var palette:Array=[]
	for tier in 4:palette.append(_species(code,tier))
	# The densest forests retain more distant crowns while limiting close
	# carving to the most prominent trunks on both sides of the road.
	var density:=[0,0,0,0]
	# Distant crowns wholly hidden by intervening woodland need no draw.
	# This cutoff is road-relative, so no visible forest line moves on a lap.
	var closed:=code in ["REDW","GRSM","OLYM"]
	var horizon:=794. if code=="GRSM" else 607.
	var damp:=code=="OLYM" or code=="REDW"
	var visiting_forest:bool=trail!=null and not get_tree().get_meta("lite",false)
	var cap:=[132,339,1370] if damp else [178,440,1610] if closed else BUDGET
	for k in range(0,data.size(),STRIDE):
		var dist:=data[k+4]
		var visit:bool=trail!=null and trail.ground.bounds.grow(145.).has_point(Vector2(data[k],data[k+2])/trail.scale_m)
		if closed and dist>horizon and not visit:continue
		if code=="GRSM" and absf(data[k]+415.)<11. and absf(data[k+2]-208.)<9.:
			# Clear the footprint of the existing cabin and its porch.
			continue
		var band:=0
		while band<3 and (dist>RANGE[band] or density[band]>=cap[band]):band+=1
		density[band]+=1
		var variants:Array=palette[band]
		var id:=clampi(int(data[k+5]*variants.size()),0,variants.size()-1)
		var species:int=variants[id]
		# Old-growth giants occupy the upper canopy above narrower firs and
		# understory maples. Keep low crowns away from the geometric racing line.
		if code=="REDW" and data[k+3]>81.:id%=2
		if code=="OLYM" and band<2 and data[k+3]>45. and species==S.MOSS:id+=3
		if code=="YOSE" and data[k+3]>34. and species==S.OAK:id=0
		if dist<10.3 and (code=="REDW" or code=="OLYM"):
			id=0 if code=="REDW" else variants.size()-1
		var index:=id+band*10
		var cell:float=WOOD_TILE[band] if damp else TILE[band]
		var tag:=index
		if visit and band>0:
			cell=trail.ground.Stand.CELL*trail.scale_m
			tag+=100
		var key:=Vector3i(floori(data[k]/cell),floori(data[k+2]/cell),tag)
		if not models.has(index):
			# A visitor can approach these crowns from the other side of the
			# river. Keep the forked stems and leaf sprays on the outer ring.
			# Only geometry changes. Group IDs and planting order stay fixed.
			var detail:=2 if visiting_forest and band==3 else band
			models[index]=TreeCarver.new().carve(code,variants[id],detail,id)
		if not groups.has(key):groups[key]=[]
		groups[key].append(k)
	for key:Vector3i in groups:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		var model:=key.z%100
		batch.mesh=models[model]
		var members:Array=groups[key]
		batch.instance_count=members.size()
		for i in members.size():
			var k:int=members[i]
			var p:=Vector3(data[k],data[k+1],data[k+2])
			var height:=data[k+3]*.05
			var width:=height*rng.randf_range(.846,1.16)
			if code=="REDW":
				if palette[model/10][model%10]!=S.REDWOOD:
					width*=.67
					height*=.52
				width*=smoothstep(.0,10.9,data[k+4])
			if trail:
				p=trail.ground.plant(p)
				var species:int=palette[model/10][model%10]
				var girth:=.92 if species==S.MOSS else .69 if species==S.OAK else .428
				trail.ground.trunk(p,width*girth,data[k+3])
			var basis3:=Basis(Vector3.UP,rng.randf_range(.0,TAU)).scaled(Vector3(width,height,width))
			var hue:=rng.randf()
			var tone:=clampf(rng.randf()*.82+data[k+6]*.42,.0,1.)
			var room:=.0
			var shelf:=.0
			if data[k+4]<38.:
				room=maxf(.1,data[k+4]-6.61)/width
				shelf=_height(cells,p,data[k+4])/height
			batch.set_instance_custom_data(i,Color(hue,tone,room,shelf))
			batch.set_instance_transform(i,Transform3D(basis3,p))
		var trees:=MultiMeshInstance3D.new()
		trees.multimesh=batch
		trees.material_override=material
		if model>=30:trees.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Dense wet forest hides the distant crowns behind the third or
		# fourth ridge of trees. Preserve open meadow views in Yosemite.
		if trail and damp:
			# In a clearing a visitor can see across the floodplain.
			trees.visibility_range_end=941. if visiting_forest else (433. if key.z>=100 else 635.)
			trees.visibility_range_end_margin=33.
			trees.set_meta("ground_limit",trees.visibility_range_end)
			if key.z>=100 or model<30:
				var cast:=MultiMeshInstance3D.new()
				cast.material_override=shade
				cast.multimesh=batch
				cast.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				cast.visibility_range_end=186.
				cast.visibility_range_end_margin=12.
				trees.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				trees.add_child(cast)
		if key.z>=100:
			var tree_type:int=palette[model/10][model%10]
			var choice:=model%10
			if model>=20:
				choice=palette[0].find(tree_type)
			assert(choice>=0)
			for lod in 2:
				var pick:=lod*10+choice
				if not models.has(pick):
					models[pick]=TreeCarver.new().carve(code,tree_type,lod,choice)
			trail.ground.stand.register(Vector2i(key.x,key.y),trees,[models[choice],models[10+choice]],damp)
		add_child(trees)
		tree_count+=members.size()
		batch_count+=1
		triangle_count+=members.size()*batch.mesh.surface_get_array_index_len(0)/3

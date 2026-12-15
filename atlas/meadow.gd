extends Node3D
## Ground layer. Aerial brightness and NDVI, neighbouring seed patches,
## and shoulder distance select compact groups of locally characteristic
## leaves and flowers. The tallest plants stay behind the verge.
const Herbs=preload("meadow_herbs.gd")
const S=Herbs.Species
const STRIDE:=8
const CELL:=94.
const SIZES:=[1.22,.91,1.06,1.32,1.25,1.36,1.23,1.22,1.22,1.62,.98,1.24,1.26]
var code:String
var mat:=ShaderMaterial.new()
var count:=0
var triangles:=0

func cover(snow:float,wet:float)->void:
	mat.set_shader_parameter("snow",clampf(snow,0.,1.))
	mat.set_shader_parameter("wet",clampf(wet,0.,1.))

func _select(d:float,ndvi:float,lum:float,patch:float,a:float,b:float)->int:
	var low:=d<8.47
	var near:=d<12.
	var outer:=d>17.
	var ripe:=patch>.52
	var fir:=S.SEEDLING
	if code=="OLYM" or code=="REDW":
		if outer:
			if a<.19:return fir
			if a<.56:return S.SALAL
			return S.FERN if b<.56 else -1
		if near and a<.109 and patch<.78:return S.MUSHROOM
		if near and a<.174:return S.TRILLIUM
		if a<(.438 if low else .294):return S.SORREL
		if a<(.831 if near else .65):return S.FERN if patch>.21 else S.SALAL
		if low:return S.GRASS
		if a>.88 and not near:return fir
		return S.SALAL
	if code=="GRSM":
		if outer:return S.SALAL if b<.6 else (fir if a<.41 else -1)
		if low and a<.54:return S.LEAVES
		if a<.16:return S.FERN
		if near and a>.96:return S.MUSHROOM
		if a<.38 and ripe:return S.PAINTBRUSH
		if a<.61:return S.GRASS if patch<.65 else S.HAY
		return S.SALAL if not low else S.LEAVES
	if code=="ACAD":
		if outer:return S.SALAL if b<.41 else (fir if ndvi>.018 and a<.32 else -1)
		if a<.13 and not low and ndvi>.01:return S.FERN
		if a<.23 and patch>.35:return S.ASTER
		if a<.29 and patch>.54:return S.DAISY
		if a<.55 or low:return S.HAY if lum>.46 or patch<.31 else S.GRASS
		return S.SALAL if b<.74 else (fir if not near else S.GRASS)
	if code=="YELL":
		if ndvi<.03 and lum>.61 and b>.42:return -1
		if outer:return fir if ndvi>.1 and a<.36 else (S.HAY if b<.23 else -1)
		if a<.073 and ripe:return S.LUPINE
		if a<.164 and patch>.27:return S.ASTER
		if a<.39 and ndvi>.105:return S.GRASS
		return S.HAY
	# Layer the larger species in the darker patches behind the lake and
	# meadow flowers. Lighter swaths are left open for long views.
	if outer:
		if lum<.25 and ndvi>.23 and b<.25:return fir
		if b>(.82 if code=="YOSE" else .43):return -1
		if a<.38 and ndvi>.247:return S.SALAL
		return S.HAY if patch>.49 else S.GRASS
	var shade:=lum<.281 and ndvi>.24
	if not near and shade and a<.36:return fir
	if not low and shade and a<.12:return S.SALAL
	if code=="YOSE" and near and lum>.245:
		if patch>.59 and a<.43:return S.DAISY
		if patch>.69 and a<.67:return S.LUPINE
		if patch<.32 and a<.18:return S.LUPINE
	if patch<.175 or a>.49:
		if code=="YOSE" or code=="LAVO":
			return S.HAY if lum>.296 or patch>.63 else S.GRASS
		return S.HAY if patch<.248 else S.GRASS
	if code=="MORA":
		if patch>.674:return S.LUPINE if a>.117 else S.PAINTBRUSH
		return S.ASTER if patch>.38 else S.GRASS
	if code=="ROMO":
		if patch>.63:return S.ASTER if a>.11 else S.DAISY
		return S.GRASS if patch<.37 else S.LUPINE
	if code=="LAVO":
		if patch>.67:return S.LUPINE
		return S.PAINTBRUSH if patch>.46 else S.GRASS
	if patch>.698:return S.LUPINE
	return S.DAISY if patch>.416 else S.HAY

func build(route:RefCounted,grain:ImageTexture,trail:RefCounted=null)->void:
	code=route.code
	if code=="SUCR" or code=="WHSA":return
	var data:PackedFloat32Array=route.edge_data
	assert(data.size()%STRIDE==0)
	var wetland:=code in ["ROMO","LAVO","ACAD"]
	var rainforest:=code=="OLYM" or code=="REDW"
	mat.shader=preload("meadow.gdshader")
	mat.set_shader_parameter("grain",grain)
	var span:=68. if rainforest else CELL
	var models:Dictionary={}
	var tiles:Dictionary={}
	for k in range(0,data.size(),STRIDE):
		var x:=data[k]
		var y:=data[k+1]
		var z:=data[k+2]
		if wetland and y<route.water+.28:continue
		if code=="GRSM" and absf(x+415.)<9. and absf(z-208.)<6.:continue
		var distance:=data[k+3]
		var a:=data[k+6]
		var b:=data[k+7]
		var waves:=.5+.239*sin(x*.129+z*.157)+.182*cos(z*.283-x*.034)+.092*sin(x*.89+z*.72)
		var species:=_select(distance,data[k+4],data[k+5],waves,a,b)
		if species<0:continue
		var key:=Vector3i(floori(x/span),floori(z/span),species)
		if not models.has(species):
			models[species]=Herbs.new().create(code,species,code.unicode_at(1))
		if not tiles.has(key):tiles[key]=[]
		tiles[key].append(k)
	var rng:=RandomNumberGenerator.new()
	rng.seed=831540
	for key:Vector3i in tiles:
		var species:=key.z
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		batch.mesh=models[species]
		var members:Array=tiles[key]
		batch.instance_count=members.size()
		for i in members.size():
			var k:int=members[i]
			var distance:=data[k+3]
			var p:=Vector3(data[k],data[k+1],data[k+2])
			if trail:p=trail.ground.plant(p)
			var size:float=SIZES[species]*rng.randf_range(.72,1.33)
			if distance>=12.:size*=1.+minf(.68,(distance-12.)*.057)
			if distance<8.6:
				size*=lerpf(.52,1.,smoothstep(6.8,8.6,distance))
			if rainforest:
				if species==S.FERN:size*=1.28
				if species==S.MUSHROOM:size*=1.21
				if species==S.TRILLIUM:size*=1.15
			if species==S.SEEDLING and distance>15.:size*=rng.randf_range(.72,1.62)
			if trail:size*=.82
			var spread:=1.22
			if code=="YOSE" and species in [S.HAY,S.GRASS]:
				spread+=smoothstep(9.,25.,distance)*1.07
			var width:=minf(size*spread,(distance-5.79)*.69)
			var basis3:=Basis(Vector3.UP,rng.randf_range(.0,TAU)).scaled(Vector3(width,size,width))
			var phase:=rng.randf()
			var tint:=Color(.78,.94,1.09).lerp(Color(1.16,1.04,.73),phase)
			var brightness:=rng.randf_range(.79,1.05)
			tint*=brightness
			tint.a=rng.randf()
			batch.set_instance_transform(i,Transform3D(basis3,p))
			batch.set_instance_custom_data(i,tint)
		var plant:=MultiMeshInstance3D.new()
		plant.multimesh=batch
		plant.material_override=mat
		plant.visibility_range_end=159. if rainforest else 181.
		if species in [S.SORREL,S.LEAVES,S.GRASS,S.HAY,S.MUSHROOM]:
			plant.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(plant)
		count+=members.size()
		triangles+=batch.mesh.surface_get_array_index_len(0)*members.size()/3

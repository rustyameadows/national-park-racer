extends Node3D
## Geothermal terraces at Mud Volcano, native plants on the Dune Life
## Nature Trail and the rust-stained crust of the Bonito Lava Flow.
const Carver:=preload("volcanic_forms.gd")
const YELL:=0
const WHSA:=1
const SUCR:=2
const STEP:=8
var _region:=0
var _rocks:=ShaderMaterial.new()
var _leaves:=ShaderMaterial.new()
var _surface:=ShaderMaterial.new()
var _plumes:=ShaderMaterial.new()
var _pools:=ShaderMaterial.new()
var _bubbles:=ShaderMaterial.new()
var _rng:=RandomNumberGenerator.new()
var _groups:Dictionary={}
var _clouds:Array=[]
var _sources:Array=[]
var _vents:Array=[]
var _route:RefCounted
var _grain:ImageTexture

func build(route:RefCounted,grain:ImageTexture)->void:
	_route=route
	_grain=grain
	_rng.seed=33215
	_region={"YELL":YELL,"WHSA":WHSA,"SUCR":SUCR}[route.code]
	_rocks.shader=preload("volcanic_carvings.gdshader")
	_leaves.shader=_rocks.shader
	for mat in [_rocks,_leaves]:
		mat.set_shader_parameter("grain",grain)
		mat.set_shader_parameter("pumice",preload("res://cork.png"))
		mat.set_shader_parameter("shrubs",mat==_leaves)
		mat.set_shader_parameter("fumaroles",_region==YELL)
	_surface.shader=preload("volcanic_earth.gdshader")
	_surface.set_shader_parameter("grain",grain)
	_surface.set_shader_parameter("crags",preload("res://cork.png"))
	_surface.set_shader_parameter("region",_region)
	var land:Node3D=get_parent().get("land")
	if land and land.get("surface"):_overlay(land)
	_plumes.shader=preload("volcanic_steam.gdshader")
	_plumes.set_shader_parameter("grain",grain)
	_plumes.set_shader_parameter("sand",_region==WHSA)
	if _region==YELL:
		_thermal()
		_tiles.clear()
		_height_cache.clear()
	_scatter(route.edge_data)
	_build_instances()
	_billows()
	animate(0.)

func _overlay(land:Node3D)->void:
	_surface.render_priority=-122
	_plumes.render_priority=-62
	land.surface.next_pass=_surface

func climate(snow:float,wet:float,night:bool,mode:String)->void:
	for mat in [_rocks,_leaves,_surface]:
		mat.set_shader_parameter("snow",snow)
		mat.set_shader_parameter("wet",wet)
	_plumes.set_shader_parameter("night",night)
	_plumes.set_shader_parameter("density",1.27 if mode=="Steam" or mode=="Gypsum drift" else .91)
	if _region==YELL:_pools.set_shader_parameter("night",night)

func animate(t:float)->void:
	_leaves.set_shader_parameter("seconds",t)
	if _region!=SUCR:_plumes.set_shader_parameter("seconds",t)
	if _region==YELL:
		_pools.set_shader_parameter("seconds",t)
		_bubbles.set_shader_parameter("seconds",t)

func _r(lo:=0.,hi:=1.)->float:return _rng.randf_range(lo,hi)

func _add(kind:int,p:Vector3,width:float,height:float,yaw:float,far:=false,tilt:=.0)->void:
	var variant:=_rng.randi_range(0,1) if kind<=Carver.SULPHUR or kind==Carver.BLOOM else 0
	var cell:=135. if not far else 192.
	var key:=Vector4i(floori(p.x/cell),floori(p.z/cell),kind,variant+(2 if far else 0))
	if not _groups.has(key):_groups[key]=[]
	var spin:=Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,tilt)
	var pose:=Transform3D(spin*Basis.from_scale(Vector3(width,height,width)),p)
	var tone:=Color(.81,.92,1.18).lerp(Color(1.17,1.031,.73),_r())*_r(.78,1.23)
	tone.a=_r()
	_groups[key].append([pose,tone])

func _scatter(data:PackedFloat32Array)->void:
	for j in range(0,data.size(),STEP):
		var p:=Vector3(data[j],data[j+1],data[j+2])
		var d:=data[j+3]
		var ndvi:=data[j+4]
		var lum:=data[j+5]
		var a:=data[j+6]
		var b:=data[j+7]
		var far:=d>15.
		var patch:=.54+.22*sin(.133*p.x+.07*p.z)+.15*cos(.23*p.z-.004*p.x)+.12*cos(.067*p.x-.099*p.z)
		# Offset potential for the whole crown, not just the planting point.
		var room:=maxf(.065,(d-6.46)*.59)
		var size:=.0
		var id:=-1
		match _region:
			WHSA:
				if far and b<.136:
					_clouds.append([p+Vector3.UP*.11,Color(_r(5.6,15.2),_r(.76,2.16),_r(.22,.73),_r())])
				var basin:=clampf((.932-lum)*2.6+patch*.69+ndvi*.64,.055,1.)
				if a>basin*(.661 if far else .884):continue
				if d>8.25 and b<.321:
					id=Carver.BLOOM if b<.122 else Carver.YUCCA
					size=_r(1.1,1.74)
				elif b<.43:id=Carver.MINT
				elif b<.56:id=Carver.SUNFLOWER
				else:id=Carver.HAY
				if size==.0:size=_r(.55,1.29)
			SUCR:
				# The Bonito flow surrounds the north and west arcs. Its
				# darker, low-NDVI outcrops carry the greatest relief.
				var big:=p.z<80. or p.x< -120.
				var lava:=clampf(.45+patch*.42+(.15-ndvi)*1.2+(.37-lum)*1.3,.18,1.)
				if (a>lava and b<.65) or (d<10.3 and a>.68 and b<.54):
					if b<.20:id=Carver.PENSTEMON
					elif b<.33:id=Carver.SUNFLOWER
					else:id=Carver.HAY
					size=_r(.78,1.47)
				elif a<lava and d>7.82:
					if b>.31 and b<.56 and d>9.3:id=Carver.FOLDS
					elif b>.818 and d>10.1:id=Carver.SPATTER
					else:id=Carver.CLINKER
					size=(.71+pow(b,1.18)*(2.68 if big else 1.54))*(.42+patch*1.22)
					if far:size*=_r(1.08,1.55)
					if id==Carver.FOLDS:size*=1.32
				elif b<.83:
					id=Carver.SCREE
					size=_r(.53,1.07)
				else:continue
			YELL:
				if a>(.85-lum*.26+patch*.1-ndvi*.7)*(.68 if far else .83):continue
				if _inside_pool(p):continue
				if d>10.5 and b<.043 and ndvi<.11:
					id=Carver.SNAG
					size=_r(.9,1.87)
				else:
					id=Carver.BRECCIA if b>.54 or ndvi>.09 else Carver.SULPHUR
					size=(.19+pow(b,3.2)*2.11)*(.38+.96*patch)
					if far:size*=_r(1.27,2.28)
		if id<0:continue
		size=minf(size,room)
		if size<.11:continue
		var h:=size*_r(.68,1.21)
		if id==Carver.SNAG:h*=1.22
		if _region==SUCR and id in [Carver.CLINKER,Carver.SPATTER]:h*=.71
		_add(id,p,size,h,TAU*_r(),far,_r(-.09,.09))
	if _region==WHSA:
		for i in 29:
			var d:float=_route.length*(.013+float(i)/29.)
			var x:=7.14 if i%3 else -7.14
			_add(Carver.CLUB,_route.point(d,x,-.28),1.,1.,_route.frame(d).get_euler().y)

func _inside_pool(p:Vector3)->bool:
	for q:Vector4 in _sources:
		if absf(p.x-q.x)<q.z and absf(p.z-q.y)<q.w:return true
	return false

func _build_instances()->void:
	var models:Dictionary={}
	for key:Vector4i in _groups:
		var id:=key.z
		var far:=key.w>=2
		var code:=key.z*4+key.w
		if not models.has(code):models[code]=Carver.new().make(id,key.w%2,far)
		var mm:=MultiMesh.new()
		mm.transform_format=MultiMesh.TRANSFORM_3D
		mm.mesh=models[code]
		mm.use_custom_data=true
		var batches:Array=_groups[key]
		mm.instance_count=batches.size()
		for j in batches.size():
			mm.set_instance_transform(j,batches[j][0])
			mm.set_instance_custom_data(j,batches[j][1])
		var node:=MultiMeshInstance3D.new()
		node.multimesh=mm
		node.material_override=_rocks if id<=Carver.SULPHUR else _leaves
		node.visibility_range_end=435. if id<=Carver.SULPHUR else 271.
		if far or id in [Carver.HAY,Carver.MINT,Carver.SCREE,Carver.PENSTEMON,Carver.SUNFLOWER]:
			node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_groups.clear()

func _billows()->void:
	if _clouds.is_empty():return
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=QuadMesh.new()
	mm.use_custom_data=true
	mm.instance_count=_clouds.size()
	for j in _clouds.size():
		mm.set_instance_transform(j,Transform3D(Basis.IDENTITY,_clouds[j][0]))
		mm.set_instance_custom_data(j,_clouds[j][1])
	var node:=MultiMeshInstance3D.new()
	node.multimesh=mm
	node.material_override=_plumes
	node.extra_cull_margin=75.
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# Feature centers estimated from current NAIP and USGS 3DEP in WGS 84 /
# UTM 12N. Radii are art directed within the graded ribbon, not surveyed
# shorelines. Each large mudpot also has several satellite vents.
func _thermal()->void:
	_pools.shader=preload("volcanic_basin.gdshader")
	_pools.set_shader_parameter("grain",_grain)
	_bubbles.shader=preload("volcanic_bubble.gdshader")
	# Mud Caldron and the broad pale apron above Mud Geyser.
	_basin(544949.,4941346.,2363.65,21.4,18.,.16,4,1.07)
	_basin(544973.,4941336.,2363.61,5.,5.,.04,1,.57)
	_basin(545059.,4941259.,2360.02,35.,44.,.31,3,1.81)
	# The Cooking Hillside and the three upper basins.
	_basin(544866.,4941042.,2393.94,12.,11.,.09,3,.91)
	_basin(544839.,4941034.,2394.86,10.,8.,.28,2,.79)
	_basin(544804.,4941041.,2395.67,12.8,11.,.07,2,1.04)
	_basin(544790.,4940944.,2398.91,16.,25.,.05,3,1.84)
	_basin(544695.,4940926.,2397.61,46.,61.,.99,1,.81)
	_basin(544731.,4940963.,2397.67,16.,13.,.76,1,.67)
	# Grizzly Fumarole and the mudpot beside the lower switchbacks.
	_fumarole(_route.geo(544762.,4941249.,2392.66))
	_basin(544875.,4941375.,2367.36,8.7,13.,.32,3,1.05)
	_basin(544874.,4941414.,2366.25,8.1,14.,.43,2,.91)
	# Dragon’s Mouth is beneath a dark, undercut rock shelf at the
	# north end of the circuit. The steam originates behind its lip.
	_basin(544836.,4941472.,2367.82,5.7,4.61,.26,1,.57)
	_cave(_route.geo(544835.,4941474.,2369.14))
	_steam(_route.geo(544960.,4941353.,2363.61),1.57)
	_steam(_route.geo(544946.,4941360.,2363.61),.71)
	var pinches:=[81.,216.,276.,389.,483.,617.,735.,851.,941.,1312.,1353.,1397.,1434.,1612.,1680.,1740.,1871.]
	for i in pinches.size():
		var s:float=pinches[i]
		var side:float=[1.,-1.,1.,-1.,1.,1.,1.,-1.,1.,-1.,-1.,1.,-1.,1.,-1.,1.,-1.][i]
		var start:Vector3=_route.point(s,side*_r(9.9,11.7),-.61)
		if _inside_pool(start):continue
		for j in 2:_steam(start,_r(.24,.45))
		_add(Carver.SULPHUR,start,1.04,.75,_r(0.,TAU))
	for location:Vector3 in [Vector3(544956.,2363.65,4941359.),Vector3(544962.,2363.65,4941348.),Vector3(544867.,2393.94,4941038.),Vector3(544878.,2366.25,4941411.)]:
		var center:Vector3=_route.geo(location.x,location.z,location.y)
		for k in 4:
			var q:=center+Vector3(_r(-1.66,1.66),.04,_r(-1.66,1.66))
			var pace:=_r()
			var phase:=_r()
			var r:=_r(.57,.94)
			_vents.append([q,Color(phase,r,.0,pace)])
			for j in 5:_vents.append([q,Color(phase,r,_r(.47,1.36),pace)])
	# Only animate the small caps of the bubbles, not the entire pond.
	var mesh:=SphereMesh.new()
	mesh.radius=1.
	mesh.height=2.
	mesh.radial_segments=12
	mesh.rings=6
	var batch:=MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.mesh=mesh
	batch.use_custom_data=true
	batch.instance_count=_vents.size()
	for i in _vents.size():
		batch.set_instance_transform(i,Transform3D(Basis.IDENTITY,_vents[i][0]))
		batch.set_instance_custom_data(i,_vents[i][1])
	var node:=MultiMeshInstance3D.new()
	node.multimesh=batch
	node.material_override=_bubbles
	node.extra_cull_margin=4.
	add_child(node)

func _steam(start:Vector3,pressure:float)->void:
	for j in 4:
		var height:=_r(14.,28.)*pressure
		var span:=height*_r(.47,.91)
		var offset:=Vector3(_r(-.9,.9),-.62,_r(-.9,.9))*pressure
		_clouds.append([start+offset,Color(span,height,_r(.257,.666),_r())])

func _basin(e:float,north:float,h:float,rx:float,rz:float,cool:float,springs:int,force:float)->void:
	var center:Vector3=_route.geo(e,north,h)
	var scale_m:float=_route.scale_m
	var span:=Vector3(rx*scale_m,0.,rz*scale_m)
	_terrain_tiles(center,span)
	_sources.append(Vector4(center.x,center.z,span.x,span.z))
	var verts:=PackedVector3Array()
	var indices:=PackedInt32Array()
	var colors:=PackedColorArray()
	var uv:=PackedVector2Array()
	const RAYS:=61
	var phase:=_r(0.,TAU)
	var phase2:=_r(0.,TAU)
	for ring in [0.,.19,.44,.7,.82,.86,.91,.945,.98,1.,1.04,1.13,1.21]:
		for i in RAYS:
			var a:=TAU*i/RAYS
			var dir:=Vector3(cos(a),0.,sin(a))
			var shape:float=1.+.08*sin(3.*a+phase)+.054*sin(7.*a+phase2)+.029*sin(16.*a)
			var q:=span*dir*shape*float(ring)
			if ring>=.82:
				var bank:=_ground_height(center+q)-center.y
				var lip:=minf(.34,bank+_r(.09,.38))
				q.y=smoothstep(.82,.98,ring)*lip
				q.y=lerpf(q.y,bank-.54,smoothstep(1.,1.21,ring))
			uv.append(Vector2(dir.x,dir.z)*float(ring))
			verts.append(q)
			colors.append(Color(cool,.0,.0,1.))
			var k:=verts.size()-1
			if k>=RAYS:
				var l:=k+1 if i<RAYS-1 else k-RAYS+1
				indices.append_array(PackedInt32Array([k-RAYS,l-RAYS,k,k,l-RAYS,l]))
			if ring==1.04 and _r()<.46:
				var s:=_r(.36,1.61)
				var rock:=center+q
				rock.y=_ground_height(rock)
				if _off_track(rock,7.+1.4*s):
					_add(Carver.BRECCIA if i%5 else Carver.SULPHUR,rock,s,s*_r(.39,.92),a,true)
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=verts
	arrays[Mesh.ARRAY_INDEX]=indices
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uv
	var face:=ArrayMesh.new()
	face.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var pond:=MeshInstance3D.new()
	pond.mesh=face
	pond.material_override=_pools
	pond.position=center
	pond.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pond)
	for j in springs:
		var angle:=j*2.39+phase
		var p:=center+span*Vector3(cos(angle),0.,sin(angle))*_r(.28,.63)
		_steam(p,force)
		for k in 6:
			var q:=p+Vector3(_r(-2.,2.),.02,_r(-2.,2.))
			var time:=_r()
			var speed:=_r()
			var r:=_r(.41,.86)*clampf(force,.77,1.32)
			_vents.append([q,Color(time,r,0.,speed)])
			for m in 3:
				_vents.append([q,Color(time,r,_r(.55,1.13),speed)])

func _fumarole(pos:Vector3)->void:
	_terrain_tiles(pos,Vector3(8.,0.,8.))
	for i in 13:
		var a:=TAU*i/13.
		var p:=pos+Vector3(cos(a),0.,sin(a))*_r(1.16,4.68)
		p.y=_ground_height(p)
		var s:=_r(.7,2.23)
		if _off_track(p,7.+1.4*s):_add(Carver.BRECCIA if i%3 else Carver.SULPHUR,p,s,s*_r(.59,1.04),a)
	pos.y=_ground_height(pos)
	_steam(pos,.94)
	_steam(pos+Vector3(1.,-.4,.0),.74)

func _cave(base:Vector3)->void:
	for i in 9:
		var a:=i*PI/8.
		var pos:=base+Vector3(5.6*cos(a),4.47*sin(a),.67*sin(a))
		_add(Carver.BRECCIA,pos,_r(2.28,3.32),_r(1.91,3.14),a)
	for side in [-1.,1.]:
		for i in 4:
			_add(Carver.SULPHUR if i==2 else Carver.BRECCIA,base+Vector3(side*(6.1+i),-.47,1.+i*.94),_r(2.18,3.8),_r(1.6,3.7),_r(0.,TAU))
	var dark:=StandardMaterial3D.new()
	dark.albedo_color=Color("160f17")
	dark.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	var aperture:=MeshInstance3D.new()
	aperture.mesh=SphereMesh.new()
	aperture.scale=Vector3(10.1,3.74,4.6)
	aperture.position=base+Vector3(.0,.19,1.42)
	aperture.material_override=dark
	add_child(aperture)
	_steam(base+Vector3(.17,.15,3.61),.71)
	_steam(base+Vector3(-.51,.35,3.22),.91)

# Reuse the actual rendered 3DEP meshes for the water margins. The apron
# descends into the cut bank, including at sloped fumaroles. Each terrain
# block contains a 33 by 33 elevation lattice with a one-cell skirt.
var _tiles:Array[Mesh]=[]
var _height_cache:Dictionary={}
func _terrain_tiles(origin:Vector3,radii:Vector3)->void:
	_tiles.clear()
	var land:Node3D=get_parent().get("land")
	if not land:return
	for piece:MeshInstance3D in land.get_children():
		var box:=piece.get_aabb()
		var diff:=(box.get_center()-origin).abs()
		if diff.x<box.size.x*.5+radii.x*1.5 and diff.z<box.size.z*.5+radii.z*1.5:
			_tiles.append(piece.mesh)

func _ground_height(q:Vector3)->float:
	for tile:Mesh in _tiles:
		var box:=tile.get_aabb()
		var v:=q-box.position
		if v.x<0. or v.z<0. or v.x>=box.size.x or v.z>=box.size.z:continue
		if not _height_cache.has(tile):_height_cache[tile]=tile.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var points:PackedVector3Array=_height_cache[tile]
		var x:=v.x*32./box.size.x
		var z:=v.z*32./box.size.z
		var k:=36+int(x)+35*int(z)
		return lerpf(lerpf(points[k].y,points[k+1].y,x-int(x)),lerpf(points[k+35].y,points[k+36].y,x-int(x)),z-int(z))
	return q.y

func _off_track(p:Vector3,room:float)->bool:
	var rail:PackedVector3Array=_route.points
	for i in range(0,rail.size(),7):
		var q:=rail[i]-p
		if q.x*q.x+q.z*q.z<room*room:return false
	return true

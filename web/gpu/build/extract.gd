extends SceneTree
var g
var code:String
var f:FileAccess
var dir:String
var meshes:={}
var materials:={}
var shaders:={}
var records:=[]
var grove:={}
var actors:Array=[]
var bound:=[]
func _initialize():
	call_deferred("begin")
	create_timer(35.).timeout.connect(func():quit(2))
var field:Array=[]
var keys:=[]
var found:=[]
var extra:={}
func begin():
	var args=OS.get_cmdline_user_args()
	var name=args[0]
	code=name.substr(0,4)
	dir=args[1]+"/"+name
	DirAccess.make_dir_recursive_absolute(dir)
	seed(2026)
	f=FileAccess.open(dir+"/raw.bin",FileAccess.WRITE)
	var sun=Vector3(.84,1.46,-.69).normalized()
	if name=="cast":
		for i in 12:
			var driver=load("res://maple.gd").new()
			root.add_child(driver)
			driver.build(true,i,true)
			field.append(driver)
			walk(driver,"kart",i)
	else:
		var exploring=name.ends_with("-walk")
		set_meta("code",code)
		set_meta("driver",0)
		set_meta("weather",0)
		set_meta("explore",exploring)
		set_meta("autodrive",true)
		g=load("res://corner.tscn").instantiate()
		root.add_child(g)
		g.capturing=true
		if not exploring:
			g.touring=false
			g.race.automatic=true
			g.waiting=false
			g._move()
		sun=g.daylight.global_basis.z
		var sky=g.camera.environment
		extra.light=[g.daylight.light_energy,g.daylight.light_color.r,g.daylight.light_color.g,g.daylight.light_color.b]
		extra.sight=[g.camera.position.x,g.camera.position.y,g.camera.position.z]
		extra.scale=g.route.scale_m
		extra.dry=not exploring
		var omit=[g.dust,g.ruts,g.forecast,g.wind]
		if exploring:
			var v=g.visit
			extra.bounds=[v.trail.ground.bounds.position.x,v.trail.ground.bounds.position.y,v.trail.ground.bounds.size.x,v.trail.ground.bounds.size.y]
			extra.origin=v.trail.datum
			# Export the original and both moving levels, even if this tree is
			# kilometres from the spawning camera. The root transform is shared.
			for cell in v.trail.ground.stand.sectors.values():
				for clump in cell:
					grove[clump.holder]=clump
			extra.herbs=[]
			for model in v.cover_plants.models:
				extra.herbs.append(meshcode(model))
			omit.append_array([v.miniature,v.cover_plants,v.finds])
			walk(v.finds.desk,"ranger_station",-1)
			var display=MeshInstance3D.new()
			display.material_override=v.finds.kit.surface
			root.add_child(display)
			for model in v.finds.meshes:
				display.mesh=model
				found.append(records.size())
				walk(display,"lost",-1)
			for beacon in [v.finds.lights[0],v.finds.return_light,v.finds.effect]:
				if beacon and beacon.mesh:
					found.append(records.size())
					walk(beacon,"beacon",-1)
		else:
			omit.append_array([g.powers,g.pickups,g.rescue_fx])
		for node in g.world.get_children():
			if node in omit or node in g.field:continue
			if node is Node3D:walk(node,"",-1)
	grove.clear()
	var final={"shaders":shaders.values(),"materials":materials.values(),"meshes":meshes.values(),"records":records,"actors":actors,"keys":keys,"sun":[sun.x,sun.y,sun.z],"found":found,"extra":extra}
	f.close()
	var file=FileAccess.open(dir+"/raw.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(final))
	file.close()
	print(name," surfaces ",records.size()," assets ",meshes.size()," actors ",actors.size()," keys ",keys.size()," finds ",found.size())
	quit()
func write(values):
	if values==null or values.size()==0:return [-1,0]
	var ofs=f.get_position()
	f.store_buffer(values.to_byte_array())
	return [ofs,values.size()]
func matcode(m):
	if materials.has(m):return materials[m].id
	var r={"id":materials.size(),"shader":-1,"props":{}}
	if m is ShaderMaterial and m.shader:
		var sh=m.shader
		if not shaders.has(sh):
			shaders[sh]={"id":shaders.size(),"code":sh.code,"path":sh.resource_path}
		r.shader=shaders[sh].id
		for un in sh.get_shader_uniform_list():
			var v=m.get_shader_parameter(un.name)
			if v!=null and typeof(v)<26 and not v is Resource:
				r.props[un.name]=v
	elif m is StandardMaterial3D:
		r.props.albedo=m.albedo_color
		r.props.roughness=m.roughness
	materials[m]=r
	return r.id
func meshcode(m):
	if meshes.has(m):return meshes[m].id
	var r={"id":meshes.size(),"groups":[]}
	for i in m.get_surface_count():
		var a=m.surface_get_arrays(i)
		if a.size()==0 or a[0]==null:
			r.groups.append(null)
			continue
		r.groups.append([write(a[Mesh.ARRAY_VERTEX]),write(a[Mesh.ARRAY_NORMAL]),write(a[Mesh.ARRAY_COLOR]),write(a[Mesh.ARRAY_TEX_UV]),write(a[Mesh.ARRAY_INDEX]),write(a[Mesh.ARRAY_TEX_UV2])])
	meshes[m]=r
	return r.id
func basis(t):
	var x=t.basis.x
	var y=t.basis.y
	var z=t.basis.z
	var p=t.origin
	return [x.x,y.x,z.x,p.x,x.y,y.y,z.y,p.y,x.z,y.z,z.z,p.z]
func walk(n,tag:String,car:int):
	if n.get_script() and car<0 and tag not in ["lost","beacon","ranger_station"]:tag=n.get_script().resource_path.get_file().get_basename()
	if car>=0:tag="kart"
	if n is MultiMeshInstance3D or n is MeshInstance3D:
		var mm:MultiMesh=n.multimesh if n is MultiMeshInstance3D else null
		var m:Mesh=mm.mesh if mm else n.mesh if n is MeshInstance3D else null
		if not m:return
		var rec={"tag":tag,"path":str(n.get_path()),"mesh":meshcode(m),"mats":[],"m":basis(n.global_transform),"label":str(n.name),"v":n.is_visible_in_tree(),"min":n.visibility_range_begin,"max":n.visibility_range_end,"car":car,"actor":-1}
		if grove.has(n):
			var clump=grove[n]
			rec.crown=[meshcode(clump.variants[0]),meshcode(clump.variants[1]),meshcode(clump.original)]
		for i in m.get_surface_count():
			var mat=n.material_override
			if not mat:mat=m.surface_get_material(i) if mm else n.get_active_material(i)
			rec.mats.append(matcode(mat))
		if mm:
			if mm.has_meta("xforms"):
				var flat=PackedFloat32Array()
				for i in mm.instance_count:
					flat.append_array(PackedFloat32Array(basis(mm.get_meta("xforms").get(i,Transform3D.IDENTITY))))
					if mm.use_custom_data or mm.use_colors:
						var c=mm.get_meta("inks",{}).get(i,Color.WHITE)
						flat.append_array(PackedFloat32Array([c.r,c.g,c.b,c.a]))
				rec.mm=write(flat)
			else:rec.mm=write(mm.buffer)
			rec.stride=12+(4 if mm.use_colors else 0)+(4 if mm.use_custom_data else 0)
			rec.col=mm.use_colors
			rec.count=mm.visible_instance_count if mm.visible_instance_count!=-1 else mm.instance_count
		if car>=0:
			rec.actor=actors.size()
			actors.append([car,str(field[car].get_path_to(n)),str(n.get_parent().name)])
			bound.append(n)
			if m is ArrayMesh and m.get_blend_shape_count()>0:
				var shapes=[]
				for i in m.get_surface_count():
					var frames=[]
					for shape in m.get_meta("morph_%d"%i):
						frames.append([write(shape[Mesh.ARRAY_VERTEX]),write(shape[Mesh.ARRAY_NORMAL])])
					shapes.append(frames)
				keys.append([rec.actor,m.get_blend_shape_count(),shapes])
		records.append(rec)
	for child in n.get_children():walk(child,tag,car)

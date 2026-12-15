extends Node3D
## Hidden Valley. Stops use the mapped hiking trail for the viewpoint and
## the 3DEP grid for bearings. Survey details in geography/explore/jotr.md.
const Rocks=preload("res://landmarks.gd")
const Pines=preload("res://pines.gd")
const Terrain=preload("res://terrain.gd")
var stops:Array=[]

func build(host:Node3D)->void:
	for node in host.world.get_children():
		if node is Terrain:node.mat.set_shader_parameter("jotr_explore",true)
		if node is Pines:_scrub(node,host.route)
		if node is Rocks:_fit(node,host.route)

	_view(host,310.,"Hidden Valley",
		"Follow the sandy trail down into the basin. The far bend is about 65 feet lower than this spot.",
		-25.,81.,1280.,32.,"NPS · USGS 3DEP")
	_view(host,654.,"The Great Burrito",
		"Spot the notch on the left. Climbers call the broad wall to its right the Great Burrito. Many routes follow cracks in the rock.",
		98.,215.,1304.,29.,"SummitPost · USGS 3DEP")
	_view(host,885.,"Joshua trees",
		"Find the spiky tufts at the tips of the branches. When flowers open there, tiny yucca moths carry pollen between them.",
		-54.5,155.5,1276.5,39.,"NPS · Joshua Trees")
	_view(host,1370.,"The Thin Wall",
		"See the narrow edge of this granite wall? Watch it turn into a long face as the trail curves around its base.",
		-123.5,-42.5,1290.,28.,"Climbing records · 3DEP")
	_view(host,1935.,"The Sentinel",
		"Look up between the Joshua trees. The crest of the Sentinel rises about 170 feet above this bend in the trail.",
		6.5,-159.5,1314.,37.,"Mountain Project · 3DEP")


func _view(host:Node3D,d:float,title:String,note:String,x:float,n:float,h:float,fov:float,source:String)->void:
	var p:Vector3=host.trail.at(host.trail.meters(d)) if "trail" in host and host.trail else host.route.point(d)
	var eye:Vector3=p+Vector3.UP*1.62*host.route.scale_m
	var aim:Vector3=host.route.geo(576500.+x,3764100.+n,h)
	stops.append({"d":d,"title":title,"note":note,"eye":eye,"target":aim,"fov":fov,"source":source})


# Race talus includes a pile invented for the sand shortcut. Exclude those
# blocks, limit other pieces by local USGS relief and clear near-vertical
# cliffs. Preserve the DEM itself and reuse the existing shared meshes.
func _fit(node:Rocks,route:RefCounted)->void:
	var m:float=route.scale_m
	for part:MultiMeshInstance3D in node.get_children():
		var batch:=part.multimesh
		var b:=batch.buffer
		var cursor:=0
		for i in range(0,b.size(),16):
			var x:=b[i+3]/m
			var z:=b[i+11]/m
			var w:=Vector3(b[i],b[i+4],b[i+8]).length()/m
			var h:=Vector3(b[i+1],b[i+5],b[i+9]).length()/m
			var r:=maxf(maxf(w,h),Vector3(b[i+2],b[i+6],b[i+10]).length()/m)
			if r>.37:
				if x>-78. and x< -62. and z> -146. and z< -129. and r>1.9:continue
				var e:=576500.+x
				var n:=3764100.-z
				var y:float=route.height(e,n)
				var f:=minf(3.,r)
				var rim:float=(route.height(e+f,n)+route.height(e-f,n)+route.height(e,n+f)+route.height(e,n-f))*.25
				var cap:=clampf(.57+(y-rim)*.64,.42,1.58)
				var slope:=absf(route.height(e+1.,n)-route.height(e-1.,n))+absf(route.height(e,n+1.)-route.height(e,n-1.))
				var shrink:=minf(1.,cap/r)*(1.-smoothstep(2.4,5.6,slope))
				if shrink<.08:continue
				if shrink<1.:
					for row in 3:
						for col in 3:b[i+4*row+col]*=shrink
					b[i+7]=(y-1270.-h*shrink*.53)*m
			if cursor<i:
				for j in 16:b[cursor+j]=b[i+j]
			cursor+=16
		if not b.is_empty():
			batch.buffer=b
			batch.visible_instance_count=cursor/16


# Restore canopy patches on either side of the real footpath, inside the
# former racing line. The 1 m NAIP pixels show plant cover, not species.
func _scrub(stand:Pines,route:RefCounted)->void:
	var data:=FileAccess.get_file_as_bytes("res://explore/jotr_canopy.dat").to_float32_array()
	var groups:Dictionary={}
	var roots:Dictionary={}
	var forms:Array[Mesh]=[]
	stand._rng.seed=48747
	for j in 6:
		stand._shrub(Pines.SAGE if j<3 else Pines.CREOSOTE,j%3)
		forms.append(stand._mesh())
	for i in range(0,data.size(),6):
		if data[i+2]==.0:
			roots[Vector2i(roundi(data[i]*2.),roundi(-data[i+1]*2.))]=data[i+4]
			continue
		var variant:=posmod(roundi(data[i+5]*1000.),6)
		var cell:=Vector3i(floori(data[i]/130.),floori(data[i+1]/130.),variant)
		if not groups.has(cell):groups[cell]=[]
		groups[cell].append(i)
	for cell:Vector3i in groups:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=forms[cell.z]
		batch.instance_count=groups[cell].size()
		for j in batch.instance_count:
			var i:int=groups[cell][j]
			var e:=576500.+data[i]
			var n:=3764100.+data[i+1]
			var p:Vector3=route.geo(e,n,data[i+4]-.034)
			var size:Vector3=Vector3(data[i+2],data[i+3],data[i+2])*route.scale_m
			var axes:=Basis(Vector3.UP,data[i+5]*83.).scaled(size)
			batch.set_instance_transform(j,Transform3D(axes,p))
			var shade:=clampf(.97-data[i+5]*.65,.75,.97)
			batch.set_instance_color(j,Color(shade,shade,shade,1.))
		var item:=MultiMeshInstance3D.new()
		item.multimesh=batch
		item.material_override=stand._mat
		item.visibility_range_end=322.
		add_child(item)

	# Re-seat existing roots on the newly restored slope at the same XY.
	for part:MultiMeshInstance3D in stand.get_children():
		var batch:=part.multimesh
		var b:=batch.buffer
		var changed:=false
		for i in range(0,b.size(),16):
			var key:=Vector2i(roundi(2.*b[i+3]/route.scale_m),roundi(2.*b[i+11]/route.scale_m))
			if roots.has(key):
				b[i+7]=(roots[key]-1270.)*route.scale_m
				changed=true
		if changed:batch.buffer=b

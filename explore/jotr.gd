extends Node3D
## Hidden Valley. Stops use the mapped hiking trail for the viewpoint and
## the 3DEP grid for bearings. Survey details in geography/explore/jotr.md.
const Rocks=preload("res://landmarks.gd")
const Pines=preload("res://pines.gd")
const Terrain=preload("res://terrain.gd")
var stops:Array=[]
var scrub:ShaderMaterial
var stones:ShaderMaterial

func build(host:Node3D)->void:
	for node in host.world.get_children():
		if node is Rocks:stones=node.mat
		if node is Terrain:node.mat.set_shader_parameter("jotr_explore",true)
		if node is Pines:
			scrub=node._mat
			_scrub(node,host.route)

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

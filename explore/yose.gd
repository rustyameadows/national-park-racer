extends Node3D
## Cook’s Meadow. The guide offers five optional views. All four
## distant bearings terminate on 3DEP terrain, in metres east and south
## of the course origin. Sources and grid limits in geography/explore/yose.md.
var stops:Array=[]
const NPS:="NPS · Cook’s Meadow"

func build(host:Node3D)->void:
	_high_resolution(host.canyon.land,host.trail.ground if "trail" in host and host.trail else null)
	_channel(host.canyon.shore,host.route)
	_grass(host.canyon.meadow.mat)
	_view(host,275.,"Half Dome",
		"Where did the other half go? More than half is still here. The sheer face formed along a deep crack in the rock.",
		Vector3(5048.,1485.,240.),.53,20.,"NPS · Geology Hut")
	_view(host,560.,"Yosemite Falls",
		"Can you spot both drops? Between the 1,430-foot upper fall and the lower fall, Yosemite Creek tumbles down rocky cascades.",
		Vector3(-443.,749.,-1297.),.505,40.,"NPS · Yosemite Falls")
	_view(host,791.,"Glacier Point",
		"Look up at the rim of the south wall. From Glacier Point, people can look back down into the valley from over 3,200 feet above it.",
		Vector3(1482.,992.,1656.),.78,33.,"NPS · Glacier Point")
	var path:=_path(host,1123.)
	var ahead:=_path(host,1164.)
	_note(1123.,"Cook’s Meadow boardwalk",
		"Why cross a meadow on planks? Feet pack down the soft soil and crush plants. The boardwalk keeps the meadow growing underfoot.",
		path+Vector3.UP*2.22,ahead-Vector3.UP*4.57,49.,NPS)
	_view(host,1772.,"Sentinel Rock",
		"Find the tall rock with a rounded top and a steep, flat face. Sentinel Rock stands across the valley from Yosemite Falls.",
		Vector3(-338.,934.,1818.),.48,38.,NPS)


func _path(host:Node3D,d:float)->Vector3:
	if "trail" in host and host.trail:return host.trail.at(host.trail.meters(d))
	return host.route.point(d)


func _view(host:Node3D,d:float,title:String,note:String,v:Vector3,framing:float,fov:float,source:String)->void:
	var eye:Vector3=_path(host,d)+Vector3.UP*1.64*host.route.scale_m
	var aim:Vector3=v*host.route.scale_m
	aim.y=lerpf(eye.y,aim.y,framing)
	_note(d,title,note,eye,aim,fov,source)


func _note(d:float,title:String,note:String,eye:Vector3,target:Vector3,fov:float,source:String)->void:
	stops.append({"d":d,"title":title,"note":note,"eye":eye,"target":target,"fov":fov,"source":source})


# Swap only complete matching tiles. Re-use the live terrain material so
# changing the sky, season or time of day also changes these distant walls.
func _high_resolution(land:Node3D,ground:RefCounted)->void:
	var by_origin:={}
	for block in land.get_children():
		if block is MeshInstance3D:
			var b:AABB=block.get_aabb()
			by_origin[Vector3i(roundi(b.position.x/1.65),roundi(b.position.z/1.65),roundi(b.size.x/1.65))]=block
	var path:="res://explore/yose.dat"
	var raw:=FileAccess.get_file_as_bytes(path)
	var file:=StreamPeerBuffer.new()
	file.data_array=raw.slice(4).decompress(raw.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
	var indices:={}
	var patches:={}
	while file.get_available_bytes()>0:
		var key:=Vector3i(file.get_32(),file.get_32(),file.get_32())
		var width:=file.get_u16()
		var p:PackedVector3Array=file.get_data(12*width*width)[1].to_vector3_array()
		var n:PackedVector3Array=file.get_data(12*width*width)[1].to_vector3_array()
		var shade:PackedColorArray=file.get_data(16*width*width)[1].to_color_array()
		if not by_origin.has(key):
			push_warning("Unmatched Yosemite terrain tile %s" % key)
			continue
		# Free-roam tiles already sample the valley on a finer 2 m grid.
		if ground and ground.bounds.grow(14.1).intersects(Rect2(key.x,key.y,key.z,key.z)):continue
		if not indices.has(width):
			var idx:=PackedInt32Array()
			for row in width-1:
				for col in width-1:
					var k:=row*width+col
					idx.append_array(PackedInt32Array([k,k+1,k+width,k+1,k+width+1,k+width]))
			indices[width]=idx
		var arrays:=[]
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=p
		arrays[Mesh.ARRAY_NORMAL]=n
		arrays[Mesh.ARRAY_COLOR]=shade
		arrays[Mesh.ARRAY_INDEX]=indices[width]
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		by_origin[key].mesh=mesh
		if ground:ground.tile(p,width,false)
		patches[key]={"p":p,"n":n,"width":width}
	_refit(land,patches)


# Ground the distant woodland on the new triangles, culling any crowns
# that the coarser grid had placed on a sheer face.
func _refit(land:Node3D,patches:Dictionary)->void:
	for tree in land.get_children():
		if not tree is MultiMeshInstance3D:continue
		var forest:MultiMesh=tree.multimesh
		var buffer:=forest.buffer
		for i in range(0,buffer.size(),16):
			var x:=buffer[i+3]/1.65
			var z:=buffer[i+11]/1.65
			for size:int in [256,512,1024]:
				var key:=Vector3i(floori(x/size)*size,floori(z/size)*size,size)
				if not patches.has(key):continue
				var part:Dictionary=patches[key]
				var width:int=part.width
				var u:float=(x-key.x)*(width-3)/size
				var v:float=(z-key.y)*(width-3)/size
				var k:=(1+floori(v))*width+1+floori(u)
				u-=floorf(u)
				v-=floorf(v)
				var offset:=1
				if u+v>1.:
					offset=-1
					k+=width+1
					u=1.-u
					v=1.-v
				var p:PackedVector3Array=part.p
				var h:=p[k].y
				buffer[i+7]=h+(p[k+offset].y-h)*u+(p[k+offset*width].y-h)*v
				if part.n[k].y<.63:
					buffer[i]=0.
					buffer[i+5]=0.
					buffer[i+10]=0.
				break
		forest.buffer=buffer


# A narrow path leaves the former race shoulders bare. Use measured
# vegetation cover on each side. No extra trees or signs block the view.
const Herbs:=preload("res://atlas/meadow_herbs.gd")
func _grass(material:ShaderMaterial)->void:
	var data:=FileAccess.get_file_as_bytes("res://explore/yose_grass.dat").to_float32_array()
	var models:=[Herbs.new().create("YOSE",Herbs.Species.GRASS,84),Herbs.new().create("YOSE",Herbs.Species.HAY,38)]
	var tiles:={}
	for k in range(0,data.size(),6):
		var cell:=Vector3i(floori(data[k]/52.),floori(data[k+2]/52.),int(data[k+4]<.176))
		if not tiles.has(cell):tiles[cell]=[]
		tiles[cell].append(k)
	var rng:=RandomNumberGenerator.new()
	rng.seed=1842
	for cell:Vector3i in tiles:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_custom_data=true
		batch.mesh=models[cell.z]
		batch.instance_count=tiles[cell].size()
		for i in batch.instance_count:
			var k:int=tiles[cell][i]
			var p:=Vector3(data[k],data[k+1],data[k+2])
			var dist:=data[k+3]
			var light:=smoothstep(.10,.39,data[k+5])
			var green:=smoothstep(.16,.36,data[k+4])
			var height:float=lerpf(.38,1.08,smoothstep(1.29,2.42,dist))*rng.randf_range(.66,1.21)*lerpf(.72,1.,light)
			var width:=minf((dist-1.15)*1.45,rng.randf_range(.86,1.44))
			var basis3:=Basis(Vector3.UP,rng.randf_range(.0,TAU)).scaled_local(Vector3(width,height,width))
			var tone:=Color(1.03,.94,.81).lerp(Color(.71,.94,.93),green)
			tone*=rng.randf_range(.82,1.)*lerpf(.8,1.04,light)
			tone.a=rng.randf()
			batch.set_instance_transform(i,Transform3D(basis3,p))
			batch.set_instance_custom_data(i,tone)
		var blades:=MultiMeshInstance3D.new()
		blades.multimesh=batch
		blades.material_override=material
		blades.visibility_range_end=145.
		blades.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(blades)


# Local minima along 2 m 3DEP transects mark the two creek lips.
# Refit the existing seasonal water ribbons to the more detailed faces.
func _channel(shore:Node3D,route:RefCounted)->void:
	for sheet in shore.get_children():
		if sheet is MeshInstance3D and sheet.material_override==shore.veil:sheet.free()
	shore._fall(route,Vector3(-443,1957,-1297),Vector3(-479,1553,-1233),43.)
	shore._fall(route,Vector3(-479,1354,-693),Vector3(-493,1256,-673),23.)

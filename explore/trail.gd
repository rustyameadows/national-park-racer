extends RefCounted
## The federal hiking line, independent of the banked race spline. Distances
## here are projected metres WALKED from the first archived GeoJSON vertex.
var length:float
var datum:float
var width:float
var scale_m:float
var code:String
var path:=PackedVector3Array()
var gps:=PackedInt32Array()
var boards:Array[Vector2]=[]
var route:RefCounted
var offset:float
var tiles:={}
var _dense_indices:={}
var image:ImageTexture
const Ground=preload("ground.gd")
var ground:Ground
var desert:ShaderMaterial

func _init(id:String,r:RefCounted)->void:
	route=r
	code=id
	offset=0. if id=="JOTR" else r.meta.grid_offset
	scale_m=r.scale_m
	var b:=FileAccess.get_file_as_bytes("res://explore/"+id+"_path.dat")
	var file:=StreamPeerBuffer.new()
	file.data_array=b.slice(4).decompress(b.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
	var count:=file.get_32()
	length=file.get_float()
	width=file.get_float()
	datum=file.get_float()
	for j in file.get_32():boards.append(Vector2(file.get_float(),file.get_float()))
	path=file.get_data(count*12)[1].to_vector3_array()
	gps=file.get_data(count*8)[1].to_int32_array()
	var mask:=Image.create_from_data(2048,2048,false,Image.FORMAT_R8,file.get_data(2048*2048)[1])
	ground=Ground.new(self)
	# The visitor line runs through some clusters scattered for a wider,
	# offset race. Do not let an inferred plant occupy the surveyed path.
	if id!="JOTR":
		r.edge_data=_clear(r.edge_data,mask,1.8 if id=="YOSE" else 2.48)
		r.tree_data=_clear(r.tree_data,mask,2.12)
	mask.generate_mipmaps()
	image=ImageTexture.create_from_image(mask)
	while file.get_available_bytes()>0:
		var index:=file.get_32()
		var n:=file.get_32()
		if n<0:
			# Refine the large, distant race tiles to the survey grid.
			# Negative counts encode a complete square with a skirt.
			var k:=n*n
			tiles[index]=[-n,file.get_data(k*12)[1].to_vector3_array(),
				file.get_data(k*12)[1].to_vector3_array(),file.get_data(k*16)[1].to_color_array()]
			continue
		tiles[index]=[file.get_data(n*4)[1].to_int32_array(),file.get_data(n*20)[1].to_float32_array()]


func _clear(data:PackedFloat32Array,mask:Image,margin:float)->PackedFloat32Array:
	var out:=PackedFloat32Array()
	var fork:=Vector2(path[0].x,path[0].z)
	for i in range(0,data.size(),8):
		var root:=Vector2(data[i],data[i+2])
		if ground.field.material(root/scale_m,1)>0:continue
		# Big Hoh trunks can reach more than a metre beyond their root.
		# Keep their full footprint clear of mapped side paths, too.
		if code=="OLYM" and margin==2.12:
			var radius:=clampf(data[i+3]*.053/scale_m,.82,2.62)
			var on_path:=false
			for j in 10:
				if ground.field.material(root/scale_m+Vector2.RIGHT.rotated(j*TAU/10.)*radius)>0:
					on_path=true
					break
			if on_path:continue
		# Steep junction above Taft Creek. Use only the dedicated, DEM-anchored
		# understory here to keep the downslope stems out of the visitor's eyes.
		if code=="OLYM" and root.distance_squared_to(fork)<100.:continue
		var uv:=(root/(width*scale_m)+Vector2(.5,.5))*2048.
		if uv.x>=0. and uv.y>=0. and uv.x<2048. and uv.y<2048.:
			if mask.get_pixelv(Vector2i(uv)).r*2.55<margin:continue
		out.append_array(data.slice(i,i+8))
	return out

func meters(d:float)->float:
	var u:float=fposmod(d,route.length)/route.step
	var i:=mini(int(u),route.count-1)
	return fposmod(offset+lerpf(route.gps[i],route.gps[i+1],u-i),length)

func idx(s:float)->float:
	return fposmod(s,length)*path.size()/length

func at(s:float)->Vector3:
	var u:=idx(s)
	var i:=int(u)%path.size()
	return path[i].lerp(path[(i+1)%path.size()],u-floorf(u))

func face(s:float,span:=1.4)->Vector3:
	# The sides of a trail junction can meet in an acute V. Facing along
	# the average tangent would point the camera straight into the bank.
	var center:=at(s)
	var fore:=at(s+span)-center
	var back:=center-at(s-span)
	var a:=fore+back
	if fore.normalized().dot(back.normalized())<-.35:a=fore
	a.y=0.
	if a.length_squared()<.001:a=Vector3.FORWARD
	return a.normalized()

# The same physical wheel contacts feed the desktop and browser ground.
var floor_material:ShaderMaterial
var _pins:=PackedVector2Array([Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO])
func wheel_light(rover:RefCounted,visible:bool)->void:
	if not floor_material:return
	if not visible or rover.contacts.size()<4:
		floor_material.set_shader_parameter("shade_center",Vector4.ZERO)
		return
	var turn:=Vector2(cos(rover.heading),sin(rover.heading))*(scale_m/.62)
	for i in 4:
		var hub:Vector3=rover.contacts[i]
		_pins[i]=Vector2(hub.x,hub.z)
	var height:=maxf(.0,rover.floor_y-ground.height(rover.pos))
	floor_material.set_shader_parameter("shade_center",Vector4(rover.pos.x,rover.pos.y,turn.x,turn.y))
	floor_material.set_shader_parameter("shade_hubs",_pins)
	floor_material.set_shader_parameter("tire_height",height)

func coords(s:float)->Vector2:
	var i:=roundi(idx(s))%path.size()
	return Vector2(gps[i*2+1]*1.e-7,gps[i*2]*1.e-7)

func restore(data:Array,index:int)->void:
	if not tiles.has(index):return
	if tiles[index].size()==4:
		var size:int=tiles[index][0]
		if not _dense_indices.has(size):
			var ids:=PackedInt32Array()
			for z in size-1:
				for x in size-1:
					var k:=z*size+x
					ids.append_array(PackedInt32Array([k,k+1,k+size,k+1,k+size+1,k+size]))
			_dense_indices[size]=ids
		data[Mesh.ARRAY_INDEX]=_dense_indices[size]
		data[Mesh.ARRAY_VERTEX]=tiles[index][1]
		data[Mesh.ARRAY_NORMAL]=tiles[index][2]
		data[Mesh.ARRAY_COLOR]=tiles[index][3]
		tiles.erase(index)
		return
	var which:PackedInt32Array=tiles[index][0]
	var p:PackedFloat32Array=tiles[index][1]
	var v:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var col:PackedColorArray=data[Mesh.ARRAY_COLOR]
	for j in which.size():
		var i:=which[j]
		v[i].y=p[j*5]
		n[i]=n[i].lerp(Vector3(p[j*5+1],p[j*5+2],p[j*5+3]),p[j*5+4]).normalized()
		if code=="JOTR":col[i].a=1.
		else:col[i].b=1.
	tiles.erase(index)

func paint(mat:ShaderMaterial)->void:
	floor_material=mat
	ground.field.paint(mat)
	mat.set_shader_parameter("trail_distance",image)
	mat.set_shader_parameter("trail_width",width)
	mat.set_shader_parameter("footway",1 if code=="JOTR" else 2 if code=="OLYM" else 3)

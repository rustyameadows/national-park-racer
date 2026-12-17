extends RefCounted
## A park supplies a small set of native index prefixes shared by all of its
## terrain patches. Decompress one spatial batch at a time. The GPU switches
## to the more economical grid on the far side of a valley and culls batches
## behind the camera. Ground contacts use the near grid, including off-trail.

static func unpack_part(file:StreamPeerBuffer)->PackedByteArray:
	return SurfaceBlock.unpack_part(file)

class SurfaceBlock:
	static func unpack_part(file:StreamPeerBuffer)->PackedByteArray:
		var raw:=file.get_32()
		var size:=file.get_32()
		if raw<0:
			# A negative record ID references a reversible geometry block.
			# Only this batch crosses the JS bridge. No text/base64 copies.
			var bridge:=JavaScriptBridge.get_interface("window")
			var buf:Variant=bridge.parkBlock(-raw)
			var result:=PackedByteArray()
			if buf is PackedByteArray:result=buf
			elif buf is JavaScriptObject and JavaScriptBridge.is_js_buffer(buf):
				result=JavaScriptBridge.js_buffer_to_packed_byte_array(buf)
			if result.size()!=size:push_error("Bad survey batch "+str(-raw))
			return result
		var z:PackedByteArray=file.get_data(size)[1]
		return z.decompress(raw,FileAccess.COMPRESSION_DEFLATE)

class ZoneQueue extends Node:
	# Zone payloads contain only surface shading for this specific survey.
	# Position, pick, drive and map data stay usable even when offline.
	var pending:={}
	var received:={}
	var index_tables:={}
	var spans:={}
	var window:JavaScriptObject
	var bounds:Rect2
	var refresh:=.0

	func _ready()->void:
		if OS.has_feature("web"):
			window=JavaScriptBridge.get_interface("window")
		if not window or window.parkZone==null:set_process(false)

	func _process(dt:float)->void:
		var cam:Camera3D=get_tree().get_meta("web_camera",get_viewport().get_camera_3d())
		if not cam:return
		var eye:=Vector2(cam.global_position.x,cam.global_position.z)
		refresh-=dt
		if refresh<=0.:
			refresh=.18
			var step:=bounds.size/4.
			for id:int in pending:
				if received.has(id):continue
				var pos:=bounds.position+Vector2(id%4,id>>2)*step
				if not Rect2(pos,step).grow(175.).has_point(eye):continue
				var chunk:Variant=window.parkZone(id)
				if chunk is PackedByteArray:
					receive(id,chunk)
				elif chunk is JavaScriptObject and JavaScriptBridge.is_js_buffer(chunk):
					receive(id,JavaScriptBridge.js_buffer_to_packed_byte_array(chunk))
		if received.is_empty():return
		# Keep uploads bounded while the driver is moving, even after a
		# large map jump retrieves several cached zones in a single frame.
		var started:=Time.get_ticks_usec()
		apply(received.keys()[0])
		if not received.is_empty() and Time.get_ticks_usec()-started<650:
			apply(received.keys()[0])

	func receive(id:int,bytes:PackedByteArray)->void:
		if bytes.size()<16:return
		var stream:=StreamPeerBuffer.new()
		stream.data_array=bytes
		if stream.get_32()!=0x504b5a31 or stream.get_32()!=id:return
		received[id]=stream

	func apply(id:int)->void:
		var record:Array=pending[id].pop_front()
		var block:MeshInstance3D=record[0]
		var side:int=record[1]
		var count:int=record[2]
		var pitch:float=record[3]
		var xyz:PackedVector3Array=record[4]
		var stream:StreamPeerBuffer=received[id]
		var attributes:=SurfaceBlock.unpack_part(stream)
		if attributes.size()==xyz.size()*28:
			block.mesh=make_mesh(xyz,attributes,side,count,pitch,index_tables,spans)
		if pending[id].is_empty():
			received.erase(id)
			pending.erase(id)
			if pending.is_empty():queue_free()

	static func make_mesh(xyz:PackedVector3Array,attributes:PackedByteArray,side:int,count:int,pitch:float,topology:Dictionary,sizes:Dictionary)->ArrayMesh:
		var data:=[]
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX]=xyz
		var cut:=xyz.size()*12
		data[Mesh.ARRAY_NORMAL]=attributes.slice(0,cut).to_vector3_array()
		data[Mesh.ARRAY_COLOR]=attributes.slice(cut).to_color_array()
		var full:=Vector2i(side,1)
		var half:=Vector2i(side,2)
		data[Mesh.ARRAY_INDEX]=topology[full].slice(0,count*sizes[full])
		var lods:={}
		lods[pitch*.26]=topology[half].slice(0,count*sizes[half])
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
		mesh.set_meta("grid_side",side)
		return mesh

static func build(parent:Node3D,surface:ShaderMaterial,path:String,trail:RefCounted=null,shelf:RefCounted=null)->void:
	var file:=StreamPeerBuffer.new()
	if trail:
		file=trail.pending
		trail.pending=null
	else:
		file.data_array=FileAccess.get_file_as_bytes(path)
	var topology:={}
	var spans:={}
	var types:=file.get_32()
	var queue:ZoneQueue
	if types<0:
		queue=ZoneQueue.new()
		queue.bounds=Rect2(trail.ground.bounds.position*trail.scale_m,trail.ground.bounds.size*trail.scale_m)
		queue.index_tables=topology
		queue.spans=spans
	for _i in absi(types):
		var key:=Vector2i(file.get_32(),file.get_32())
		spans[key]=file.get_32()
		topology[key]=SurfaceBlock.unpack_part(file).to_int32_array()
	while file.get_available_bytes()>0:
		var side:=file.get_32()
		var count:=file.get_32()
		var pitch:=file.get_float()
		var zone:=file.get_32() if queue else -1
		var xyz:=SurfaceBlock.unpack_part(file).to_vector3_array()
		var size:=side*side
		if trail or shelf:
			for i in count:
				var v:=xyz.slice(i*size,(i+1)*size)
				if trail:
					trail.ground.tile(v,side)
				elif pitch<4.0:
					shelf.recess(v)
					# Reinsert only near-road patches affected by the race verge.
					if not v==xyz.slice(i*size,(i+1)*size):
						for j in size:xyz[i*size+j]=v[j]
		var block:=MeshInstance3D.new()
		block.mesh=ZoneQueue.make_mesh(xyz,SurfaceBlock.unpack_part(file),side,count,pitch,topology,spans)
		if zone>=0:
			if not queue.pending.has(zone):queue.pending[zone]=[]
			queue.pending[zone].append([block,side,count,pitch,xyz])
		block.material_override=surface
		if pitch>3.85:block.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(block)
	if queue:parent.add_child(queue)

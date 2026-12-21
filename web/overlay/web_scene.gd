extends RefCounted
## Real-time render packet. Godot owns every camera, collision, kart and item.
## No replay clock. The driver's parts in Explore carry the body-relative
## translation until the renderer resolves a camera-local origin.
var port:JavaScriptObject
var host:Node
var studio:Control
var visit:Node
var parts:={}
var bones:Array[Node3D]=[]
var parents:=PackedInt32Array()
var joints:=PackedInt32Array()
var relative:Array[Transform3D]=[]
var keys:={}
var ordered:Array=[]
var last_pin:=Vector2.INF
var frame:=0
var last_id:=-1
var clock:=.0

func _init(session:Node)->void:
	port=JavaScriptBridge.get_interface("parkScene")
	host=session.host
	studio=session.studio
	if not studio:visit=host.visit
	if visit:
		visit.trail.ground.region=port.roam
		visit.trail.ground.field.region=port.roam
		if not host.Trip.district(host.code):visit.cover_plants.forward_to(visit.trail.ground,port)
		# Visit can record the spawn before the WebGPU bridge attaches.
		var ink=visit.journey
		if ink.count==1 and ink.last.is_finite() and not port.roam.journey.count:
			port.roam.recordVisit(ink.last.x,ink.last.y,ink.serial)
	# Draw the native HUD above the 3D surface. Input stays on this canvas.
	var viewport:=host.get_viewport()
	viewport.disable_3d=true
	viewport.transparent_bg=true
	RenderingServer.set_default_clear_color(Color.TRANSPARENT)
	for key in 12:ordered.append(null)
	if not studio and not visit:
		for car in host.field:attach(car)
		if host.split:
			for part in host.split.frames:
				part.disable_3d=true
				part.render_target_update_mode=SubViewport.UPDATE_DISABLED

func attach(car:Node3D)->void:
	var id:int=car._rival
	if is_instance_valid(ordered[id]) and ordered[id]==car:return
	if (studio or visit) and last_id>=0:ordered[last_id]=null
	ordered[id]=car
	last_id=id
	var mesh_nodes:=car.find_children("*","MeshInstance3D",true,false)
	parts[id]=mesh_nodes
	if visit:
		# Computing m.global_transform first loses the smallest displacements
		# on a driver 50 km from the trail. Evaluate the hierarchy once per
		# unique bone and keep its translation in the kart's neighbourhood.
		bones=[car]
		parents=PackedInt32Array([-1])
		joints.clear()
		var indices:={car:0}
		for m in mesh_nodes:joints.append(bone(m,indices))
		relative.resize(bones.size())
	var tracks:=[]
	for node:MeshInstance3D in mesh_nodes:
		for b in node.mesh.get_blend_shape_count():tracks.append([node,b])
	keys[id]=tracks
	port.attach(id,mesh_nodes.size(),tracks.size())

func bone(node:Node3D,indices:Dictionary)->int:
	if indices.has(node):return indices[node]
	var parent:=bone(node.get_parent_node_3d(),indices)
	indices[node]=bones.size()
	bones.append(node)
	parents.append(parent)
	return bones.size()-1

func emit_visit(a:PackedFloat32Array)->void:
	relative[0]=Transform3D(bones[0].global_basis,Vector3.ZERO)
	for i in range(1,bones.size()):
		relative[i]=relative[parents[i]]*bones[i].transform
	for j in joints:
		if bones[j].is_visible_in_tree():pose(relative[j],a)
		else:a.resize(a.size()+12)

static func pose(t:Transform3D,a:PackedFloat32Array)->void:
	var x:=t.basis.x
	var y:=t.basis.y
	var z:=t.basis.z
	var p:=t.origin
	a.append_array(PackedFloat32Array([x.x,y.x,z.x,p.x,x.y,y.y,z.y,p.y,x.z,y.z,z.z,p.z]))

static func lens(camera:Camera3D,a:PackedFloat32Array)->void:
	var t:=camera.global_transform
	t.origin+=t.basis.x*camera.h_offset+t.basis.y*camera.v_offset
	pose(t,a)

func pins(pile:Node,a:PackedFloat32Array)->void:
	var count:=0
	if pile.streamed:
		for badge in pile.badges:
			if count>=40:break
			pose(badge,a)
			count+=1
	for gate in pile.gates:
		if gate.coin.visible and count<40:
			pose(gate.coin.global_transform,a)
			count+=1
	a.resize(a.size()+(40-count)*12)

func things(a:PackedFloat32Array)->void:
	var f=visit.finds
	var all:Array=f.props.duplicate()
	all.append_array(f.lights)
	all.append_array([f.return_light,f.flying,f.effect])
	all.append_array(f.desk.shelf)
	for prop in all:
		if not prop or not prop.visible or not prop.mesh:continue
		var idx:int=f.meshes.find(prop.mesh)
		if idx<0:
			idx=f.meshes.size()
			if prop==f.return_light:idx+=1
			elif prop==f.effect:idx+=2
		a.append(idx)
		pose(prop.global_transform,a)
		var lamp=prop.material_override
		var signal_lamp=idx>=f.meshes.size()
		a.append_array(PackedFloat32Array([float(lamp.get_shader_parameter("beat")) if signal_lamp else 0.,float(signal_lamp and lamp.get_shader_parameter("bonus")==true),float(idx==f.meshes.size()+2),1.42 if prop==f.return_light else .78]))

func actions(items:RefCounted)->String:
	var data:=[]
	var flag:=0
	for group in [items.catches,items.pops,items.rolls,items.trails]:
		for e in group:
			var at:Vector3=e.pos
			var v:Vector3=e.get("dir",e.get("side",Vector3.ZERO))
			data.append([flag,e.get("kind",-1),e.born,e.get("owner",-1),e.get("id",0),at.x,at.y,at.z,v.x,v.y,v.z])
		flag+=1
	return JSON.stringify(data) if data else ""

func submit(dt:float)->void:
	# Session also handles the DOM pause dialog, which runs while the tree
	# is paused. Keep the last resolved view, with no GPU work in the background.
	if host.get_tree().paused and frame>0:return
	frame+=1
	clock+=dt
	var a:=PackedFloat32Array()
	var r
	var id:=0
	var actor:Node3D
	var camera:Camera3D
	var speed:=.0
	var turn:=.0
	var slide:=.0
	var packet:=""
	var seat2:=-1
	if studio:
		actor=studio.car
		id=studio.driver
		camera=studio.camera
		a.append_array(PackedFloat32Array([frame,camera.fov if camera.projection==Camera3D.PROJECTION_PERSPECTIVE else -camera.size,clock,0,0,0,0,0,.84,1.46,-.69,2.12,0,0,studio.view,studio.angle]))
	elif visit:
		actor=visit.miniature
		id=host.driver
		camera=host.camera
		var rover=visit.rover
		if visit.pin!=last_pin:
			last_pin=visit.pin
			if last_pin.is_finite():port.roam.placePin(last_pin.x,last_pin.y)
			else:port.roam.placePin()
		var where:Vector2=visit.survey.point if visit.survey else visit.here()
		var movement:Vector2=visit.survey.velocity if visit.survey else rover.velocity
		port.roam.locate(where.x,where.y,visit.survey.yaw if visit.survey else rover.heading,movement.x,movement.y,visit.has_kart,visit.roaming,visit.field_driver.lap if visit.field_driver else -1.,visit.field_driver.lookout if visit.field_driver else false)
		var sun:Vector3=host.daylight.global_basis.z
		speed=absf(rover.speed)*host.route.scale_m
		var anchor:Vector2=visit.survey.point if visit.survey else rover.pos
		if not host.Trip.district(host.code):visit.cover_plants.follow(anchor)
		turn=rover.steer
		slide=clampf(rover.velocity.length()*absf(turn)*.038,0.,.78)
		a.append_array(PackedFloat32Array([frame,camera.fov,visit.clock,rover.distance,speed,float(rover.boosting),slide,rover.hop_height,sun.x,sun.y,sun.z,host.daylight.light_energy,host.race.damp,rover.surface,turn,-1]))
	else:
		id=host.driver
		camera=host.camera
		r=host.race
		var sun:Vector3=host.daylight.global_basis.z
		a.append_array(PackedFloat32Array([frame,camera.fov,r.time,r.meters[0],r.speed[0],host.surge,r.skid[0],host.gear[0].air,sun.x,sun.y,sun.z,host.daylight.light_energy,r.damp,r.water[0],r.drift,host.route.length]))
		if host.split:seat2=host.split.other.slot
	lens(camera,a)
	if r:
		for i in 12:
			var body=host.field[i]
			a.append_array(PackedFloat32Array([float(body.visible),r.speed[i],r.wheel[i],r.skid[i]]))
			pose(body.global_transform,a)
	else:
		if actor:
			attach(actor)
			a.append_array(PackedFloat32Array([float(actor.visible),speed,turn,slide]))
			pose(actor.global_transform,a)
		a.resize(220)
	# Sorted by driver id, independent of the selected driver's grid slot.
	for i in 12:
		if not is_instance_valid(ordered[i]):continue
		if visit:emit_visit(a)
		else:
			for m in parts[i]:
				if m.is_visible_in_tree():pose(m.global_transform,a)
				else:a.resize(a.size()+12)
		for pair in keys[i]:a.append(pair[0].get_blend_shape_value(pair[1]))
	if r:
		var kit=r.items
		for i in 12:
			a.append_array(PackedFloat32Array([kit.boost_until[i],kit.canopy[i],kit.aurora[i],kit.firefly[i],kit.drift_level[i],kit.kick_level[i],kit.kick_until[i],kit.kicked[i],kit.gust_until[i],kit.spent[i],kit.kind[i],kit.held[i]]))
		# Twelve sets of contacts belong to the race itself. Both cameras
		# see the same suspended wheels and the same wet shoulders.
		for i in 12:
			a.append(host.gear[i].air)
			a.append(r.water[i])
			# The physics shoulder factor stays independent of tread dirt.
			# Base the visual trace on the surface under this driver's wheels.
			a.append(r.route.wake(r.meters[i],r.loose[i]) if r.stage else r.loose[i])
			a.append(r.brake[i])
		pins(host.pickups,a)
		packet=actions(kit)
		if seat2>=0:
			var other=host.split.other
			a.append_array(PackedFloat32Array([other.camera.fov,r.meters[seat2],r.speed[seat2],other.surge,r.skid[seat2],host.gear[seat2].air,r.water[seat2],camera.cull_mask,other.camera.cull_mask]))
			lens(other.camera,a)
			pins(host.split.second_pins,a)
	elif visit:
		a.append(visit.rover.brake)
		if not host.Trip.district(host.code):things(a)
	port.draw(Marshalls.raw_to_base64(a.to_byte_array()),id,seat2,packet,false if studio else host.night,0 if studio else host.weather)

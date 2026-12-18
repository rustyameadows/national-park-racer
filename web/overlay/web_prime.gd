extends Node3D
## Godot GL specializes materials for point lights, spot lights and
## instancing on first draw. Make those shaders resident on the actual
## WebGL context before a moving tire, a pickup or a boost needs them.
## The race and the audio clock are stopped throughout this pass.
func sample(source:Node)->void:
	if source is MultiMeshInstance3D and source.multimesh and source.multimesh.mesh:
		# Only one isolated instance. Never change the real particle buffers.
		var original:MultiMesh=source.multimesh
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=original.use_colors
		batch.use_custom_data=original.use_custom_data
		batch.mesh=original.mesh
		batch.instance_count=1
		batch.set_instance_transform(0,Transform3D.IDENTITY)
		batch.custom_aabb=AABB(-Vector3.ONE,Vector3.ONE*2.)
		var node:=MultiMeshInstance3D.new()
		node.multimesh=batch
		node.material_override=source.material_override
		node.cast_shadow=source.cast_shadow
		add_child(node)
	for child in source.get_children():sample(child)

func sample_recovery(effects:Node)->void:
	# The rescue materials are hidden until a spill. Exercise the real
	# halo mesh and one instanced droplet without firing a live emitter.
	token(effects.halos[0].mesh,null)
	var droplets:=MultiMesh.new()
	droplets.transform_format=MultiMesh.TRANSFORM_3D
	droplets.mesh=effects.sprays[0].draw_pass_1
	droplets.instance_count=1
	droplets.set_instance_transform(0,Transform3D.IDENTITY)
	var proxy:=MultiMeshInstance3D.new()
	proxy.multimesh=droplets
	proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(proxy)

func token(mesh:Mesh,mat:Material,casts:=false)->void:
	# Both headlight range and the ordinary, distant road.
	for dist:float in [0.,-65.]:
		var spare:=MeshInstance3D.new()
		spare.mesh=mesh
		spare.material_override=mat
		if not casts:spare.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spare.position.z=dist
		add_child(spare)

func fill(host:Node)->void:
	var mode:=host.process_mode
	host.process_mode=Node.PROCESS_MODE_DISABLED
	JavaScriptBridge.eval("window.parkPreparing()",true)
	var lens:Camera3D=host.camera
	# Waiting for the scene tree lets _ready finish assembling the course.
	await host.get_tree().process_frame
	host.world.add_child(self)
	global_transform=lens.global_transform.translated_local(Vector3(0.,0.,-6.))
	sample(host.dust)
	sample(host.ruts)
	var lamp:OmniLight3D
	if not host.trail:
		sample(host.powers)
		sample(host.pickups)
		# The Joshua Tree shortcut is outside the opening camera frustum.
		# Include the emissive instanced wind with every lighting combination.
		if host.wind:sample(host.wind)
		sample_recovery(host.rescue_fx)
		var kit:Node=host.pickups
		token(kit.pin,kit.faces[preload("res://trail_badges.gd").MYSTERY])
		token(kit.glow,kit.halo)
		token(kit.mark,kit.socket)
		token(QuadMesh.new(),host.route_props._cloth,true)
		if host.code in ["REDW","OLYM","GRSM"]:
			token(QuadMesh.new(),host.canyon.special._mat,true)
		lamp=OmniLight3D.new()
		lamp.omni_range=110.
		lamp.light_energy=.05
		add_child(lamp)
	await RenderingServer.frame_post_draw
	if lamp:
		lamp.visible=false
		await RenderingServer.frame_post_draw
		# The first pickup can be beyond both headlight cones. Compile
		# the unlit variants before restoring the actual lamps.
		var head_on:bool=host.head.visible
		var amber_on:bool=host.amber.visible
		host.head.visible=false
		host.amber.visible=false
		await RenderingServer.frame_post_draw
		# A lantern can illuminate the kart outside both headlight cones.
		lamp.visible=true
		await RenderingServer.frame_post_draw
		host.head.visible=head_on
		host.amber.visible=amber_on
	visible=false
	if host.trail:
		# Draw the reverse and side views behind the loading artwork. A first
		# turn in a wooded park otherwise stalls on compiling hidden foliage.
		# Rotate only the view, with processing and terrain streaming paused.
		var saved:=lens.global_transform
		var boom:float=host.visit.rig.arm*host.visit.trail.scale_m if host.visit.roaming else 0.
		var center:=saved.origin-saved.basis.z*boom
		for angle:float in [PI*.5,PI,-PI*.5]:
			var facing:=saved.basis.rotated(Vector3.UP,angle)
			lens.global_transform=Transform3D(facing,center+facing.z*boom)
			await RenderingServer.frame_post_draw
		lens.global_transform=saved
	# Restore two clean frames before revealing the canvas.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	host.process_mode=mode
	queue_free()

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

func token(mesh:Mesh,mat:Material)->void:
	# Both headlight range and the ordinary, distant road.
	for dist:float in [0.,-65.]:
		var spare:=MeshInstance3D.new()
		spare.mesh=mesh
		spare.material_override=mat
		spare.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
		var kit:Node=host.pickups
		token(kit.pin,kit.faces[0])
		token(kit.glow,kit.halos[0])
		token(kit.mark,kit.pads[0])
		lamp=OmniLight3D.new()
		lamp.omni_range=110.
		lamp.light_energy=.05
		add_child(lamp)
	await RenderingServer.frame_post_draw
	if lamp:
		lamp.visible=false
		await RenderingServer.frame_post_draw
	visible=false
	# Restore two clean frames before revealing the canvas.
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	host.process_mode=mode
	queue_free()

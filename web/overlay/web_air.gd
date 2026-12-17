extends RefCounted
## Compatibility has no built-in SSAO. Blend contact shading over opaque
## geometry, before motion, dust, rain, glass and the HUD are composited.
static func place(camera:Camera3D,studio:=false)->void:
	if camera.get_tree().get_meta("lite",false):return
	var material:=ShaderMaterial.new()
	material.shader=preload("res://web_air.gdshader")
	material.render_priority=-126
	material.set_shader_parameter("reach",.38 if studio else .85)
	material.set_shader_parameter("strength",1.13 if studio else .94)
	var quad:=QuadMesh.new()
	quad.size=Vector2(2.,2.)
	var effect:=MeshInstance3D.new()
	effect.mesh=quad
	effect.material_override=material
	effect.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	effect.ignore_occlusion_culling=true
	effect.extra_cull_margin=120.
	effect.name="ContactLighting"
	camera.add_child(effect)

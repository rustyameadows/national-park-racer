extends Node3D
## Boardwalk spans from the Wood entries in NPS Public Trails. Dimensions,
## cross planks and joint marks are an illustration, not an engineering plan.
func build(trail:RefCounted)->void:
	var plank:=BoxMesh.new()
	var finish:=ShaderMaterial.new()
	finish.shader=preload("boardwalk.gdshader")
	finish.set_shader_parameter("fiber",preload("res://cork.png"))
	plank.material=finish
	plank.size=Vector3.ONE
	for span:Vector2 in trail.boards:
		var count:=ceili((span.y-span.x)/.20)
		var ds:float=(span.y-span.x)/count
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.mesh=plank
		m.instance_count=count
		for i in count:
			var s:=span.x+ds*(i+.5)
			var dir:Vector3=trail.face(s,.9)
			var grade:Vector3=(trail.at(s+.45)-trail.at(s-.45)).normalized()
			dir.y=grade.y
			var u:=minf(s-span.x,span.y-s)
			var lift:=.19*smoothstep(0.,2.4,u)
			var p:Vector3=trail.at(s)+Vector3.UP*(.015+lift)*trail.scale_m
			var b:=Basis.looking_at(dir.normalized()).scaled_local(Vector3(2.22,.115,ds-.004)*trail.scale_m)
			m.set_instance_transform(i,Transform3D(b,p))
		var deck:=MultiMeshInstance3D.new()
		deck.name="Cook’s Meadow boardwalk"
		deck.multimesh=m
		add_child(deck)

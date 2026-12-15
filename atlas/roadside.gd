extends "res://roadside.gd"
## Use the same contact surface, shadows, marker lights and animated fabric
## as the other park. The rock facing and rail runs follow this survey.

func build(route:RefCounted, grain:ImageTexture, _carved:bool) -> void:
	_route=route
	_length=route.length
	_rng.seed=92473
	_materials(grain)
	_chamfer_template()
	_flags.begin(Mesh.PRIMITIVE_TRIANGLES)
	for span:Array in route.meta.rail[0]:_left_exposure.append(Vector2(span[0],span[1]))
	for span:Array in route.meta.rail[1]:_right_exposure.append(Vector2(span[0],span[1]))
	_cork.set_shader_parameter("earth_tint",preload("regions.gd").PAINT[route.code][3])
	for fraction:float in route.supplies():
		_streamers.append(_length*fraction)
	_ground()
	_dress_finish(route.code+" • start and finish")

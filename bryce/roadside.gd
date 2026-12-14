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
	# Shelves where the outboard 3DEP samples fall away from the trail.
	for span:Vector2 in [Vector2(205,379),Vector2(417,428),Vector2(467,478),
			Vector2(708,722),Vector2(749,770),Vector2(852,874),Vector2(950,1006),
			Vector2(1124,1151),Vector2(1474,1546),Vector2(1811,1830),
			Vector2(1941,1955),Vector2(1991,2005),Vector2(2064,2082)]:
		_left_exposure.append(_stations(span))
	for span:Vector2 in [Vector2(102,193),Vector2(394,405),Vector2(444,453),
			Vector2(1778,1791),Vector2(1878,1927),Vector2(1972,1980),
			Vector2(2024,2042),Vector2(2102,2139)]:
		_right_exposure.append(_stations(span))
	_folds.append(_stations(Vector2(369,529)))
	_folds.append(_stations(Vector2(1733,2132)))
	for fraction:float in route.supplies():
		_streamers.append(_length*fraction)
	_ground()
	_reflectors()
	_directions()
	for station in _streamers:
		_bunting(station)
	_flush("Bunting supports",_wood)
	_gate()
	_flush("Navajo Loop • start and finish",_wood)
	var flags:=MeshInstance3D.new()
	flags.name="Travelling pennants"
	flags.mesh=_flags.commit()
	flags.material_override=_cloth
	add_child(flags)

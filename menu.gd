extends Node
const Trip:=preload("trip.gd")

func _ready()->void:
	var tree:=get_tree()
	tree.auto_accept_quit=true
	if not OS.get_cmdline_user_args().is_empty() and not tree.get_meta("selecting",false):
		tree.change_scene_to_file.call_deferred("res://corner.tscn")
		return
	var desk:=preload("select.gd").new()
	add_child(desk)
	desk.chosen.connect(_depart,CONNECT_ONE_SHOT)
	desk.build(Trip.index(tree.get_meta("code","JOTR")),tree.get_meta("driver",0),tree.get_meta("night",false),tree.get_meta("weather",0),tree.get_meta("items",true))
	print("PARKBOUND menu ready")

func _depart(park:int,driver:int,night:bool,weather:int,items:bool,auto_drive:bool)->void:
	var tree:=get_tree()
	tree.set_meta("code",Trip.STOPS[park].code)
	tree.set_meta("driver",driver)
	tree.set_meta("night",night)
	tree.set_meta("weather",weather)
	tree.set_meta("items",items)
	tree.set_meta("autodrive",auto_drive)
	tree.set_meta("selecting",false)
	tree.change_scene_to_file.call_deferred("res://corner.tscn")

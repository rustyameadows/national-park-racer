extends Node
## Browser entry point. A fresh engine instance loads only the selected park.
func _ready()->void:
	var tree:=get_tree()
	if tree.has_meta("web_session"):
		JavaScriptBridge.eval("window.parkExit()",true)
		return
	var options:Dictionary=JSON.parse_string(str(JavaScriptBridge.eval("window.parkSettings",true)))
	tree.set_meta("web_session",true)
	for key in options.keys():
		var val:Variant=options[key]
		if typeof(val)==TYPE_FLOAT:val=int(val)
		tree.set_meta(key,val)
	for i in int(options.packs):
		var p:="/station"+str(i)+".zip"
		if not ProjectSettings.load_resource_pack(p,true):
			push_error("Cannot mount pack "+p)
			JavaScriptBridge.eval("window.parkFail('Could not load the park files. Please retry.')",true)
			return
	if not options.get("webgpu",false) and not options.get("studio",false):
		if not preload("res://screen_art.gd").mount():
			JavaScriptBridge.eval("window.parkFail('Could not load the park textures. Please retry.')",true)
			return
	print("Trailhead ready ",options.code," ",options.packs)
	if options.get("studio",false):
		var study:=preload("model_studio.gd").new()
		add_child(study)
		var session:=preload("session.gd").new()
		session.studio=study
		study.closed.connect(func(n:int):
			# The studio frees the model before browser navigation commits.
			# Stop submitting poses during this last fraction of a frame.
			session.set_process(false)
			JavaScriptBridge.eval("window.parkDriver("+str(n)+")",true))
		study.open(int(options.driver))
		add_child(session)
		return
	var scene:=load("res://corner.tscn") as PackedScene
	if not scene:
		JavaScriptBridge.eval("window.parkFail('Unable to open this course.')",true)
		return
	tree.change_scene_to_packed.call_deferred(scene)

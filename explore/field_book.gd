extends RefCounted
## One journal per park, used at the travel desk and on the ground. The
## three low bits are returns, followed by carried items, patches and mute.
const ALL:=7

static func path(code:String)->String:
	# Concurrent headless runs must not use the player's real file.
	var prefix:="test-%d-"%OS.get_process_id() if DisplayServer.get_name()=="headless" else ""
	return "user://"+prefix+"lost-"+code+".cfg"

static func read(code:String)->int:
	var state:=0
	if OS.has_feature("web"):
		var win:=JavaScriptBridge.get_interface("window")
		state=int(win.parkFinds(code))
	else:
		var file:=ConfigFile.new()
		if file.load(path(code))==OK:
			var value:Variant=file.get_value("explore","finds",0)
			if value is int:state=value
	return state if state>=0 and state<=1023 else 0

static func collection(state:int)->int:
	return ((state>>6)|state)&ALL

static func write(code:String,done:int,bag:int,patches:int,quiet:bool)->bool:
	var state:=done|(bag<<3)|(patches<<6)|(512 if quiet else 0)
	if OS.has_feature("web"):
		var win:=JavaScriptBridge.get_interface("window")
		return bool(win.parkKeepFinds(code,state))
	var file:=ConfigFile.new()
	file.set_value("explore","finds",state)
	return file.save(path(code))==OK

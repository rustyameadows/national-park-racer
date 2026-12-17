extends SceneTree
## Full visits with different sampling rates, desk transitions and real inputs.
const Trail=preload("res://explore/trail.gd")
const Visit=preload("res://explore/visit.gd")
var failed:=0
var checks:=0
func _init():call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failed+=1
		print("FAIL ",label)

func key(node:Node,k:Key)->void:
	var input:=InputEventKey.new()
	input.keycode=k
	input.pressed=true
	node._input(input)

func run():
	set_meta("selecting",true)
	change_scene_to_file("res://menu.tscn")
	await scene_changed
	for code in ["JOTR","OLYM","YOSE"]:
		var desk=current_scene.get_child(0)
		key(desk,KEY_E)
		check(desk._exploring and desk._trails.size()==3 and not desk._trails.has(null),"visit chooser")
		while desk.COVER[desk._focus]!=code:key(desk,KEY_RIGHT)
		check(desk._travel==desk.DRIVE,"default free drive")
		key(desk,KEY_UP)
		check(desk._travel==desk.GUIDED,"choose guided mode")
		key(desk,KEY_ENTER)
		await scene_changed
		var host=current_scene
		var v:Visit=host.visit
		v.set_process(false)
		var line:Trail=host.trail
		check(host.code==code and not host.is_processing() and host.field.is_empty(),"no race")
		check(v.stops.size()==5 and v.running and v.selected==0,"guide starts at the first viewpoint")
		check(line.tiles.is_empty() and absf(line.length-line.route.gps[-1])<.01,"full surveyed centreline")
		check(line.coords(0.).is_equal_approx(line.coords(line.length)),"closed loop")
		check(line.path.size()==line.gps.size()/2 and line.length>1000.,"geographic sampling")
		for j in range(0,line.path.size(),21):
			var pos:=line.path[j]
			var s:float=j*line.length/line.path.size()
			check(pos.is_finite() and pos.distance_to(line.at(s))<.002,"line at sample")
			check(line.face(s).is_normalized(),"camera direction")
		for rate:int in [30,60,144]:
			v.show_stop(0,true)
			v.total_m=0.
			v.start_at=v.position_m
			var seen:=[0]
			var dt:=1./rate
			for tick in rate*520:
				var last:=v.selected
				v.advance(dt)
				if v.selected>=0 and last!=v.selected:seen.append(v.selected)
				if v.complete:break
			check(v.complete and v.pace==0. and v.total_m==line.length,"complete "+code+" at "+str(rate))
			check(seen==[0,1,2,3,4],"one of every view "+code+" "+str(seen))
			check(v.visited==31 and v.position_m==v.start_at,"all discoveries and wrap")
		for j in 5:
			key(v,KEY_1+j)
			check(v.selected==j and not v.running,"direct view")
			check(v.camera.position.distance_to(v.stops[j].eye)<.001,"framing")
			check((-v.camera.basis.z).dot(v.camera.position.direction_to(v.stops[j].target))>.999,"orientation")
		key(v,KEY_E)
		check(v.selected==0,"wrap to first")
		key(v,KEY_Q)
		check(v.selected==4,"wrap to last")
		key(v,KEY_M)
		check(v.mode_map and v.ui.hit(v.ui.pins[2])==KEY_3,"interactive map")
		var s_map:=v.ui.on_line(v.ui.project(line.at(120.)))
		check(absf(s_map-120.)<2.,"walking line selection")
		v.relocate(s_map)
		check(not v.mode_map and not v.running and v.position_m==s_map and v.selected<0,"free placement")
		key(v,KEY_5)
		key(v,KEY_M)
		key(v,KEY_LEFT)
		key(v,KEY_ENTER)
		check(not v.mode_map and v.selected==3,"map navigation")
		v.look(.2,.5,.1)
		v.view(.01)
		key(v,KEY_R)
		check(v.zoom==1. and is_zero_approx(v.yaw),"reset view")
		check((v.board(v.position_m)>0.)==(code=="YOSE"),"deck surface")
		key(v,KEY_SPACE)
		check(v.running and v.selected==-1,"take guide")
		for i in 15:v.advance(.05)
		key(v,KEY_SPACE)
		var s:=v.position_m
		v.advance(.05)
		check(v.position_m==s,"stop")
		for i in 30:v.advance(.05,-1.)
		check(v.position_m<s and v.pace<0.,"go back")
		key(v,KEY_V)
		check(v.miniature.visible,"optional toy")
		key(v,KEY_V)
		check(not v.miniature.visible,"return to foot")
		var pad:=InputEventJoypadButton.new()
		pad.pressed=true
		pad.button_index=JOY_BUTTON_BACK
		v._input(pad)
		check(v.mode_map and v.pad_ui,"gamepad journal")
		pad.button_index=JOY_BUTTON_B
		v._input(pad)
		check(not v.mode_map,"gamepad return")
		key(v,KEY_N)
		key(v,KEY_F)
		key(v,KEY_BACKSPACE)
		await scene_changed
		check(not get_meta("explore") and not get_meta("night",false) and get_meta("weather",0)==0,"race settings retained")
		print("Tested ",code," 3 complete loops · ",line.length," m")
	var desk=current_scene.get_child(0)
	key(desk,KEY_E)
	key(desk,KEY_DOWN)
	key(desk,KEY_ENTER)
	await scene_changed
	var manual:Visit=current_scene.visit
	check(manual.roaming and not manual.has_kart and not manual.running and manual.selected==-1,"self-paced arrival")
	key(manual,KEY_BACKSPACE)
	await scene_changed
	key(current_scene.get_child(0),KEY_ENTER)
	await scene_changed
	check(current_scene.visit==null and current_scene.field.size()==12,"race restored")
	current_scene._select_park()
	await scene_changed
	print("Explore • ",checks," checks • ",failed," failures")
	quit(int(failed>0))

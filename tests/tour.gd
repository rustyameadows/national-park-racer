extends SceneTree
## Verify real transitions between the travel desk and the live game.
func _init()->void:
	call_deferred("_run")

var failures:=0
func check(ok:bool,reason:String)->void:
	if not ok:
		print("FAIL ",reason)
		failures+=1

func key(k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	current_scene._unhandled_key_input(e)

func button(b:JoyButton)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=b
	e.pressed=true
	current_scene._unhandled_input(e)

func orbit_grid(stage:Node)->void:
	# Cross the chase angle on the starting grid. The normal wide shot
	# should never cut in halfway through a manual camera revolution.
	var before:Vector3=stage.gear[0].ground
	var anchor:=before+Vector3.UP*1.18
	var nearest:=INF
	var farthest:=.0
	var angle:=.0
	var previous:Vector3
	var most:=.0
	for tick in 168:
		stage.orbit.input(TAU/120.,0.,0.)
		stage._step()
		stage._move()
		if tick<36:continue
		var camera:Camera3D=stage.camera
		var distance:=camera.position.distance_to(anchor)
		nearest=minf(nearest,distance)
		farthest=maxf(farthest,distance)
		var ray:=-camera.basis.z
		most=maxf(most,ray.angle_to(camera.position.direction_to(anchor)))
		var flat:=ray.slide(Vector3.UP).normalized()
		if tick>36:angle+=previous.signed_angle_to(flat,Vector3.DOWN)
		previous=flat
	print("Grid orbit ",rad_to_deg(angle)," degrees, arm ",nearest," to ",farthest,", aim error ",rad_to_deg(most))
	check(angle>TAU and angle<TAU*1.18,"complete revolution in Race")
	check(farthest-nearest<.9 and most<.035,"steady distance and driver framing through chase")
	check(stage.gear[0].ground==before,"orbit leaves grid position untouched")

func _run()->void:
	change_scene_to_file("res://menu.tscn")
	await scene_changed
	var desk:=current_scene.get_child(0)
	check(desk._places.size()==13 and not desk._places.has(null),"postcards")
	for i in 3:desk._activate("next")
	desk._activate("forward")
	desk._activate("weather")
	desk._activate("rivals")
	check(desk._level==2,"Rally cycles to Expert")
	desk._activate("time")
	desk._activate("studio")
	var studio:=current_scene.get_child(1)
	check(not desk.visible and studio.driver==1,"studio opens with chosen driver")
	for i in 12:
		studio.choose(i)
		for j in studio.VIEWS.size():
			studio.frame(j)
			check(studio.camera.global_transform.is_finite(),"valid studio camera")
			check(studio.car._driver.visible==(j!=3),"show empty cockpit")
	studio.choose(1)
	for i in studio.POSE_NAMES.size():
		studio.next_angle()
		check(studio.view==0 and studio.angle==(i+1)%studio.POSE_NAMES.size(),"select angle")
		check(studio.camera.global_transform.is_finite(),"finite turntable view")
	for key in [KEY_E,KEY_Q,KEY_SPACE,KEY_R]:
		var e:=InputEventKey.new()
		e.keycode=key
		e.pressed=true
		studio._input(e)
		match key:
			KEY_E:check(studio.moment==0,"open the first emote")
			KEY_Q:
				check(studio.moment==23,"wrap to slipstream")
				studio.choose(2)
				check(studio.moment==23 and studio.car.acting.active==23,"replay when changing driver")
				studio._process(.06)
				check(studio.moment_time>0.,"advance emote")
			KEY_SPACE:check(studio.moment==23 and studio.moment_time==.0,"replay current emote")
			KEY_R:check(studio.moment==-1 and studio.car.acting.active==-1,"reset the pose")
	studio.choose(1)
	studio._change_zoom(1.4)
	check(is_equal_approx(studio.zoom,1.4),"close inspection")
	studio._act(2)
	await process_frame
	check(desk.visible and current_scene.get_child_count()==1,"return from studio")
	desk._activate("watch")
	await scene_changed
	var race:=current_scene
	check(race.code=="OLYM" and race.driver==1 and race.night and race.weather==1,"first selection")
	check(race.race.difficulty==2 and race.race.pilots.driver==1,"difficulty and seat assignments")
	check(not race.waiting and race.race.automatic and race.touring,"watch mode")
	key(KEY_P)
	key(KEY_B)
	await scene_changed
	desk=current_scene.get_child(0)
	check(desk._park==3 and desk._driver==1 and desk._night and desk._weather==1,"selection persists")
	desk._activate("items")
	desk._activate("prev")
	desk._activate("grid")
	desk._activate("race")
	await scene_changed
	race=current_scene
	check(race.code=="YOSE" and not race.race.automatic and not race.race.items.enabled,"manual drive")
	check(not race.waiting,"manual race starts")
	check(race.rear_grid and race.race.rank==12 and not race.auto_gas,"last row and manual throttle at launch")
	race.race.boost_request=race.race.time+.12
	race.race.item_request=race.race.time+.12
	var before=race.race
	var t:float=before.time
	button(JOY_BUTTON_BACK)
	race._process(.08)
	check(race.map_open and before.time==t,"View opens map and holds the race clock")
	button(JOY_BUTTON_RIGHT_STICK)
	check(race.map_open and race.race==before,"R3 cannot restart from map")
	button(JOY_BUTTON_B)
	check(not race.map_open,"return from race map")
	button(JOY_BUTTON_START)
	check(race.paused,"Start pauses Race")
	check(race.race.boost_request<0. and race.race.item_request<0.,"map and pause release pending actions")
	button(JOY_BUTTON_DPAD_RIGHT)
	check(race.auto_gas and not race.race.automatic,"Auto gas keeps manual steering")
	button(JOY_BUTTON_DPAD_RIGHT)
	button(JOY_BUTTON_RIGHT_STICK)
	check(race.race==before and race.paused,"R3 cannot restart from pause")
	button(JOY_BUTTON_START)
	check(not race.paused,"Start resumes Race")
	orbit_grid(race)
	race.orbit.input(1.2,.1,.0)
	button(JOY_BUTTON_RIGHT_STICK)
	check(race.race==before and not race.orbit.manual,"R3 recenters without restarting")
	button(JOY_BUTTON_DPAD_UP)
	check(race.cam_low,"toggle chase height")
	button(JOY_BUTTON_DPAD_DOWN)
	check(race.race.automatic,"enable auto drive")
	button(JOY_BUTTON_DPAD_DOWN)
	check(not race.race.automatic,"manual driving")
	key(KEY_F2)
	check(race.race.difficulty==2 and race.race.pilots.driver==1,"restart retains difficulty and pilot style")
	check(race.race.rank==12 and race.race.grid[0]==11,"restart retains grid choice")
	key(KEY_P)
	key(KEY_I)
	check(race.paused and race.race.items.enabled,"toggle without restart")
	key(KEY_B)
	await scene_changed
	check(current_scene.get_child(0)._items,"switch preserves items")
	desk=current_scene.get_child(0)
	desk._activate("items")
	check(not desk._items and desk._boosts,"full race cycles to boosts only")
	desk._activate("items")
	check(not desk._items and not desk._boosts and not get_meta("boosts"),"second press offers driving only")
	desk._activate("items")
	check(desk._items and desk._boosts and get_meta("boosts"),"third press returns to full race")
	print("Menu checks • failures ",failures)
	quit(int(failures>0))

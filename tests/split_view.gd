extends SceneTree
## Integration test through the actual course scene. The render surfaces
## share a world, but their chase transforms and effects are independent.
const Race:=preload("res://race.gd")
var issues:=PackedStringArray()
var checks:=0
func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:issues.append(note)

func button(host:Node,device:int,b:int)->void:
	var e:=InputEventJoypadButton.new()
	e.device=device
	e.button_index=b
	e.pressed=true
	host._unhandled_input(e)

func _init()->void:call_deferred("_run")
func _run()->void:
	set_meta("code","JOTR")
	set_meta("autodrive",false)
	set_meta("pad_left",2)
	set_meta("pad_right",0)
	set_meta("driver",10)
	set_meta("split_driver",4)
	set_meta("rumble",false)
	change_scene_to_file("res://corner.tscn")
	await scene_changed
	var host:=current_scene
	host.set_process(false)
	var r:Race=host.race
	var screen:=host.get_viewport().get_visible_rect().size
	var pair:RefCounted=host.split
	var other:RefCounted=pair.other
	check(r.partner and r.partner.slot==6 and not r.automatic and not r.partner.automatic,"manual start")
	check(host.controls.binding==2 and other.controls.binding==0,"explicit devices")
	for i in r.DRIVERS:
		check(host.field[i]._hero==(r.player(i)!=null),"close-up model follows both seats")
	check(pair.frames[0].find_world_3d()==pair.frames[1].find_world_3d() and pair.frames[0].find_world_3d()==host.get_world_3d(),"shared course")
	check(pair.frames[0].size.x+pair.frames[1].size.x==int(screen.x),"viewport extents")
	check(host.camera!=other.camera and host.camera.environment==other.camera.environment,"two lenses, one sky")
	check(host.pickups.gates[0].coin.layers!=pair.second_pins.gates[0].coin.layers,"pickup faces")
	check(host.hud._gap(139.8901,139.878)=="0.02 s" and host.hud._gap(139.8901,139.899)=="PHOTO FINISH","displayed gap agrees with clocks")
	check(host.powers.view_slot==0 and pair.second_powers.view_slot==6,"full-strength effects follow each camera")
	check(not pair.motor.players.has("score") and host.music.players.has("score"),"one shared soundtrack")
	for n in 10:
		host.music.drive(.1*n,.0,.0,.0)
		pair.motor.drive(.1*n,19.,.3,.8)
	check(pair.motor.players.engine.pitch_scale>host.music.players.engine.pitch_scale+.16,"independent engine pitch")
	button(host,0,JOY_BUTTON_DPAD_UP)
	check(not host.cam_low and other.cam_low,"right view height")
	button(host,3,JOY_BUTTON_DPAD_UP)
	check(not host.cam_low and other.cam_low,"unassigned controller ignored")
	host.orbit.input(1.3,.1,.0)
	other.orbit.input(-1.3,.0,.0)
	button(host,0,JOY_BUTTON_RIGHT_STICK)
	check(host.orbit.manual and not other.orbit.manual,"individual recenter")
	button(host,0,JOY_BUTTON_DPAD_DOWN)
	check(not r.automatic and r.partner.automatic,"individual auto drive")
	button(host,0,JOY_BUTTON_DPAD_DOWN)
	for tick in 216:host._step()
	button(host,0,JOY_BUTTON_Y)
	# Synthetic events have no physical device in the headless process.
	# Inspect the queued edge before sampling the disconnected pad.
	check(other.controls.take(other.controls.FAST) and not host.controls.take(host.controls.FAST),"right boost only")
	button(host,2,JOY_BUTTON_BACK)
	check(host.map_open,"shared map")
	button(host,0,JOY_BUTTON_BACK)
	check(not host.map_open,"map returns")
	button(host,2,JOY_BUTTON_START)
	check(host.paused and host.music.players.engine.stream_paused and pair.motor.players.engine.stream_paused,"shared pause")
	button(host,0,JOY_BUTTON_START)
	check(not host.paused and not pair.motor.players.engine.stream_paused,"resume")
	# Move over a culling radius away. Both halves must still have the
	# player, nearby traffic, effects and camera looking down the road.
	r.meters[6]=r.total*.51
	r.meters[7]=r.meters[6]+6.
	host._reset_carriers()
	host._move()
	check(host.field[0].visible and host.field[6].visible and host.field[7].visible,"traffic near both viewers")
	check(host.camera.position.distance_to(other.camera.position)>40.,"real camera separation")
	check(host.ruts._nearby(r,host.field,host.field[6].position,625.),"tire marks near second driver")
	for i in [0,6]:
		r.meters[i]=3.*r.total-r.NOSE-(.1 if i==0 else 5.)
		r.speed[i]=24.
		r.flags[i]=3
		r.player(i).completed=2
		r.next_mark[i]=24
	host._reset_carriers()
	host._step()
	host._move()
	check(not r.finished() and r.finish_rank>0 and not r.partner.finish_rank,"first driver waits")
	check(not other.camera.cull_mask&pair.CARS[0],"no obstruction at the line")
	check(not host.camera.cull_mask&pair.FX[0] and other.camera.cull_mask&pair.FX[1],"finish portrait hides effects without losing the other driver’s pickups")
	button(host,2,JOY_BUTTON_A)
	check(r==host.race,"early restart blocked")
	for n in 22:host._step()
	host._move()
	check(r.finished(),"joint finish")
	host._process(.1)
	host.encore=1.
	button(host,0,JOY_BUTTON_A)
	check(host.race!=r and host.race.partner.slot==6 and host.race.time==.0,"same drivers in rematch")
	check(host.controls.binding==2 and other.controls.binding==0 and not host.orbit.manual,"rematch preserves inputs and resets chase")
	# Both auto drivers must line up for the chosen fork. Repeat for
	# alternate laps where the AI normally plans from its own temperament.
	var replay:Race=host.race
	for alternate in [false,true]:
		replay.alternate=alternate
		for i in [0,6]:
			replay.player(i).automatic=true
			replay.meters[i]=replay.branches[1]-22.
			replay.speed[i]=30.
			replay.pilots._split(replay,i,1,(10+i)%12,INF,false,.0,.0)
			check(replay.pilots.fork[i]==int(alternate),"both auto drivers take the selected line")
	# Holding gas across a restart should launch either side. The keyboard
	# lets the headless test supply a real Input state without a USB pad.
	other.controls.bind_device(other.controls.KEYBOARD)
	var w:=InputEventKey.new()
	w.keycode=KEY_W
	w.pressed=true
	Input.parse_input_event(w)
	Input.flush_buffered_events()
	host._begin(false)
	host._step()
	check(host.race.partner.pedal==1. and host.race.lead.pedal==.0,"held gas starts a right-seat rematch")
	w.pressed=false
	Input.parse_input_event(w.duplicate())
	Input.flush_buffered_events()
	host.music.stop()
	pair.motor.stop()
	# Allow the dummy audio device to release the last mix buffer.
	await create_timer(.15).timeout
	print("Split views  ",checks," checks  ",issues.size()," failures ",issues)
	quit(int(not issues.is_empty()))

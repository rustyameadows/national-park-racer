extends SceneTree
## Run --headless --script res://tests/lost_found.gd. Real park geometry,
## input handlers, saved flags, the journal and both vehicle modes.
const Visit=preload("res://explore/visit.gd")
const Rover=preload("res://explore/rover.gd")
const Finds=preload("res://explore/lost_found.gd")
const Rig=preload("res://explore/lookout.gd")
const Overlook=preload("res://explore/overlook.gd")
var v:Visit
var f:Finds
var failed:=0
var checks:=0
var code:String

func _init():call_deferred("run")

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if failed<40:print("FAIL ",code," · ",label)
		failed+=1

func key(k:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=k
	e.pressed=true
	v._input(e)

func button(k:JoyButton)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=k
	e.pressed=true
	v._input(e)

func click(p:Vector2)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=v.ui.origin+p*v.ui.z
	for pressed:bool in [true,false]:
		e.pressed=pressed
		v._input(e)

func tick(frames:int,move:=.0,hz:=60,fast:=false)->void:
	var h:=1./hz
	for j in frames:
		v.advance(h,move,fast)
		v.clock+=h
		v.view(h)

func load_park()->void:
	set_meta("code",code)
	set_meta("explore",true)
	set_meta("drive_explore",true)
	change_scene_to_file("res://corner.tscn")
	await scene_changed
	v=current_scene.visit
	v.set_process(false)
	f=v.finds
	tick(38)

func leave()->void:
	v.sound.stop()
	f.speaker.stop()
	await create_timer(.23).timeout

func drive_until(mask:int,delivery:=false,hz:=60,fast:=false)->void:
	var finish:=false
	for j in hz*7:
		tick(1,1.,hz,fast)
		if (f.done if delivery else f.bag)==mask:
			finish=true
			break
	check(finish,"reach %s %d at %s, carrying %d, returned %d"%["shelf" if delivery else "find",mask,v.here(),f.bag,f.done])
	v.rover.halt()
	tick(3)
	check(v.roaming and not v.mode_map and not v.running,"still free after contact")

func foundations()->void:
	var g:=v.trail.ground
	var point:=v.here()
	check(f.done==0 and f.patches==0 and f.bag==0 and f.target==0 and f.banner>.0,"incoming call with a clean profile")
	check(f.position_list.size()==4 and f.props.size()==3 and f.lights.size()==4,"full set")
	for i in 4:
		var p:=f.position_list[i]
		var start:=f.approaches[i]
		check(g.safe(p,.42) and not g.field.deep(p),"usable destination "+str(i))
		check(g.safe(start,.42) and not g.field.deep(start),"approach on dry land "+str(i))
		check(start.distance_to(p)>5.,"the last stretch must be played")
		check(absf(f.lights[i].position.y-g.height(p))<.06,"marker sits on surface")
		check(f.lights[i].global_position.distance_to(Rover.vector(p,g.height(p))*g.scale_m)<.12,"projection scale")
		if i<3:
			check(f.props[i].mesh==f.desk.shelf[i].mesh and not f.desk.shelf[i].visible,"matching shelf slot")
			check(f.props[i].mesh.get_aabb().size.length()>.5,"real pickup geometry")
		for j in i:check(f.position_list[j].distance_to(p)>4.,"separate finds and returns")
	check(point.distance_to(f.position_list[0])<10. and point.distance_to(f.position_list[0])>5.,"first find is in sight")
	if code=="JOTR":
		var a:=f.approaches[1]
		var b:=f.position_list[1]
		check(g.nearest(b).z<.25 and g.nearest(a).z<.25,"canteen stays on the mapped trail")
		check(absf(g.height(a)-g.height(b))<.52,"visible canteen on level approach")
	var center:=Rover.flat(f.desk.position)
	check(not g.safe(center,.226),"station footprint solid")
	var start:=f.position_list[Finds.DESK]
	var r:=Rover.new(g)
	r.place(start,Rover.angle(center-start),true)
	for j in 134:r.advance(1./60.,Vector2.DOWN,false,false,r.heading)
	check(r.pos.distance_to(center)>1.77,"walls block the kart")
	for j in 501:
		var p:=Rover.flat(v.trail.at(v.trail.length*j/501.))/g.scale_m
		if p.distance_to(center)<8.:check(g.safe(p,.38),"outpost clears the loop")
	check(f.target==0 and not v.pin.is_finite(),"radio has its own bearing")

func window_camera()->void:
	var g:=v.trail.ground
	var t:=f.desk.transform
	var inv:=t.affine_inverse()
	var wall:=AABB(Vector3(-2.19,-.3,-1.55),Vector3(4.38,2.89,3.10))
	var canopy:=AABB(Vector3(-2.23,2.3,-1.8),Vector3(4.46,.29,4.36))
	# Rotate at the return ring, by the shelf, and around the back.
	for local:Vector3 in [Vector3(.0,.0,3.35),Vector3(.0,.0,2.13),Vector3(-2.74,.0,.0),Vector3(.0,.0,-2.33)]:
		var center:=Rover.flat(t*local)
		check(g.safe(center,.42),"orbit test spot is accessible")
		var r:=Rover.new(g)
		r.place(center,.0,true)
		for elevation:float in [-.2,-.84,.15]:
			var rig:=Rig.new()
			rig.reset(.0,true)
			for i in 180:
				rig.yaw=i*TAU/180.
				rig.pitch=elevation
				rig.frame(r,1./60.)
				var eye:=inv*rig.eye
				check(not wall.has_point(eye) and not canopy.has_point(eye),"orbit stays outside walls and eaves")
	var sky:=Overlook.new(g,t*Vector3(.0,7.,.0),-t.basis.z,true)
	for i in 20:sky.step(1./30.,Vector2.ZERO,-1.,true)
	check((inv*sky.eye).y>4.3,"free camera stops above the flag")
	if code=="OLYM":
		# Stop after the fast approach at the bend that produced low speed
		# sideways creep. A parked kart should also stay parked.
		var r:=Rover.new(g)
		v.relocate(v.trail.length*.19-13.)
		r.place(v.here(),v.rover.heading,true)
		for i in 600:r.advance(1./60.,Vector2.DOWN,true,false,r.heading)
		for i in 75:r.advance(1./60.,Vector2.ZERO,true,true,r.heading)
		check(r.velocity.is_zero_approx(),"handbrake settles a slope slide")
		v.relocate(Finds.entrance(v.trail))

func visit_modes()->void:
	var start:=v.here()
	var personal:=f.position_list[2]+Vector2(3.,3.)
	v.pin=personal
	button(JOY_BUTTON_START)
	check(v.mode_map and not v.ui.dispatch.opened,"ordinary map retained")
	button(JOY_BUTTON_DPAD_RIGHT)
	check(v.mode_map and v.ui.dispatch.opened and v.ui.pins.size()==4,"pad opens returns")
	for i in 4:
		for j in i:check(v.ui.pins[i].distance_to(v.ui.pins[j])>37.,"separate pins")
		check(v.ui.dispatch._index(v.ui.pins[i])==i,"map point selection")
	button(JOY_BUTTON_RIGHT_SHOULDER)
	check(v.ui.dispatch.selected==1,"shoulder chooses a report")
	button(JOY_BUTTON_Y)
	check(f.quiet and not f.guiding(),"turn off automatic radio reports")
	button(JOY_BUTTON_A)
	tick(478)
	check(f.guiding() and f.quiet and not f.speaker.playing and f.banner==0.,"requested visual directions persist without radio audio")
	key(KEY_L)
	button(JOY_BUTTON_Y)
	button(JOY_BUTTON_A)
	check(not v.mode_map and f.target==1 and v.pin==personal and v.here()==start,"tracking keeps position and own pin")
	key(KEY_L)
	click(v.ui.dispatch._row(0).get_center())
	click(v.ui.dispatch.ROUTE.get_center())
	check(f.target==0 and not v.mode_map and v.pin==personal,"track by pointer")
	v.pin=Vector2.INF
	key(KEY_H)
	tick(1)
	check(not f.props[0].visible and not f.lights[0].visible and f.desk.is_visible_in_tree(),"clean landscape with HUD hidden")
	key(KEY_H)
	tick(1)
	check(f.props[0].visible and f.lights[0].visible,"finds return with HUD")
	v.toggle_survey()
	tick(12,1.)
	check(f.done==0 and f.bag==0 and v.here()==start and not f.lights[0].visible,"free camera cannot claim finds")
	v.toggle_survey()
	v.show_stop(2)
	tick(25)
	check(not f.visible and f.bag==0,"station activity hidden in lookouts")
	v.resume()
	tick(35)
	check(f.bag==0 and not f.visible,"guide leaves the finds for the player")
	v.relocate(Finds.entrance(v.trail))
	v.travel_to(f.position_list[0])
	tick(12)
	check(f.bag==0,"teleport alone cannot collect")
	v.travel_to(f.position_list[Finds.DESK])
	tick(12)
	check(f.bag==0 and f.done==0,"jump over a find cannot collect")
	v.relocate(Finds.entrance(v.trail))
	check(v.here().distance_to(start)<.1,"back at entrance")

func first_trip()->void:
	drive_until(1,false,30)
	check(f.done==0 and f.target==Finds.DESK and f.event==Finds.FOUND and f.lights[3].visible,"station requested on pickup")
	check(f.saved and not f.available(0),"save carried item")
	tick(35)
	check(not f.props[0].visible and not f.desk.shelf[0].visible,"between trail and rack")
	drive_until(1,true,72)
	check(f.bag==0 and f.patches==1 and f.target==1 and f.event==Finds.RETURNED,"return earns one patch")
	check(f.desk.shelf[0].visible and not f.lights[3].visible,"on display")
	tick(380)
	check(f.event==Finds.REPORT and f.target==1,"gentle next dispatch")
	v.travel_to(f.position_list[0])
	tick(12,1.)
	check(f.done==1 and not f.bag,"cannot collect twice")

func other_finds()->void:
	# Choose the distant item before the nearer one. Use the same buttons
	# and travel logic as touch, then change to walking and keep both.
	key(KEY_L)
	click(v.ui.dispatch._row(2).get_center())
	click(v.ui.dispatch.NEAR.get_center())
	check(f.target==2 and v.here().distance_to(f.position_list[2])>6.,"start near off-loop report")
	drive_until(4,false,30,true)
	key(KEY_V)
	check(not v.has_kart and f.bag==4,"walk with the same bag")
	button(JOY_BUTTON_START)
	button(JOY_BUTTON_DPAD_RIGHT)
	check(v.ui.dispatch.selected==Finds.DESK,"default to the window when carrying")
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_X)
	check(not v.mode_map and f.target==1,"pad nearby assist")
	drive_until(6,false,60)
	check(f.done==1 and f.bag==6 and f.patches==1,"two finds out of order")
	v.travel_to(f.position_list[3])
	tick(8)
	check(f.done==1 and f.bag==6,"map travel cannot return items")
	key(KEY_L)
	key(KEY_K)
	check(f.quiet and f.saved and f.guiding(),"quiet return with a full bag")
	key(KEY_M)

func finish_trip()->void:
	check(f.bag==6 and f.done==1 and f.patches==1 and f.target==3,"return after reopening")
	check(f.quiet and not f.speaker.playing and f.desk.shelf[0].visible,"restored quiet and rack")
	key(KEY_L)
	key(KEY_K)
	key(KEY_I)
	check(not v.mode_map and v.here().distance_to(f.position_list[3])>5.,"approach, no instant reward")
	drive_until(7,true,60)
	check(f.delivery==6 and f.bag==0 and f.patches==7 and f.event==Finds.RETURNED,"bundle completes book")
	for i in 3:check(f.desk.shelf[i].visible and not f.props[i].visible,"shelf full")
	tick(400)
	check(f.banner==.0 and f.done==7,"no new calls after completion")
	key(KEY_L)
	key(KEY_ENTER)
	check(f.patches==7 and f.done==0 and f.bag==0,"replay keeps all souvenirs")
	check(Finds.Book.collection(Finds.Book.read(code))==7,"desk keeps earned patches during replay")
	for i in 3:check(not f.desk.shelf[i].visible and f.available(i),"replay clears the shelf")
	key(KEY_I)
	key(KEY_V)
	drive_until(1,false,60)
	key(KEY_L)
	key(KEY_I)
	drive_until(1,true,30)
	check(not v.has_kart and f.done==1 and f.patches==7,"complete a return on foot")

func run()->void:
	if DisplayServer.get_name()!="headless":
		push_error("Run this test with --headless to use a separate journal.")
		quit(2)
		return
	for tag:String in ["JOTR","OLYM","YOSE"]:
		code=tag
		await load_park()
		foundations()
		window_camera()
		visit_modes()
		first_trip()
		other_finds()
		await leave()
		await load_park()
		finish_trip()
		print(code," · ",checks," checks · ",failed," failures")
		await leave()
		DirAccess.remove_absolute(Finds.Book.path(code))
	print("Lost & Found · ",checks," checks · ",failed," failures")
	quit(int(failed>0))

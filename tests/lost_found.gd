extends SceneTree
## Run --headless --script res://tests/lost_found.gd. Real park geometry,
## input handlers, local journals, the journal and both vehicle modes.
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

func drive_until(n:int,delivery:=false,hz:=60,fast:=false)->void:
	var reached:=false
	for j in hz*7:
		tick(1,1.,hz,fast)
		if (f.book.returned if delivery else f.book.bag)==n:
			reached=true
			break
	check(reached,"reach %s %d at %s, carrying %d, returned %d"%["shelf" if delivery else "find",n,v.here(),f.book.bag,f.book.returned])
	v.rover.halt()
	tick(3)
	check(v.roaming and not v.mode_map and not v.running,"still free after contact")

func foundations()->void:
	var g:=v.trail.ground
	var point:=v.here()
	var book:=f.book
	check(not book.returned and not book.bag and f.route()==Finds.NONE and f.banner>.0,"start with an invitation and no assigned destination")
	check(f.sites.size()>100 and f.props.size()==Finds.POOL and f.lights.size()==Finds.POOL,"small fixed pool for a large park")
	check(f.meshes.size()==12 and f.desk.shelf.size()==3,"types and shelf space are independent")
	for mesh in f.meshes:check(mesh.get_aabb().size.length()>.5 and mesh.get_surface_count()==1,"real single-mesh belonging")
	for j in f.desk.shelf:check(not j.visible,"unused shelf hidden")
	for i in mini(Finds.POOL,f.nearby.size()):
		var p:=f.point(f.nearby[i])
		check(absf(f.lights[i].position.y-g.height(p))<.06,"marker sits on surface")
		check(f.lights[i].global_position.distance_to(Rover.vector(p,g.height(p))*g.scale_m)<.12,"projection scale")
	check(f.nearby[0]==0 and f.props[0].visible and f.lights[0].visible,"visible starter")
	check(point.distance_to(f.point(0))<10. and point.distance_to(f.point(0))>5.,"first find is in sight")
	if code=="JOTR":
		var a:=f.approach(1)
		var b:=f.point(1)
		check(g.nearest(b).z<.25 and g.nearest(a).z<.25,"canteen stays on the mapped trail")
		check(absf(g.height(a)-g.height(b))<.52,"visible canteen on level approach")
	var center:=Rover.flat(f.desk.position)
	check(not g.safe(center,.226),"station footprint solid")
	var start:=f.window
	check(g.safe(start,.42) and g.safe(f.window_start,.42),"station approach on dry land")
	check(f.window_start.distance_to(start)>5.,"must drive to the window")
	check(absf(f.return_light.position.y-g.height(start))<.06,"return marker sits on surface")
	var r:=Rover.new(g)
	r.place(start,Rover.angle(center-start),true)
	for j in 134:r.advance(1./60.,Vector2.DOWN,false,false,r.heading)
	check(r.pos.distance_to(center)>1.77,"walls block the kart")
	for j in 501:
		var p:=Rover.flat(v.trail.at(v.trail.length*j/501.))/g.scale_m
		if p.distance_to(center)<8.:check(g.safe(p,.38),"outpost clears the loop")
	check(not v.pin.is_finite(),"radio has its own bearing")

func terrain_audit()->void:
	var g:=v.trail.ground
	var sources:={}
	var types:={}
	var visited:=PackedVector2Array()
	for i in f.sites.size():
		var label:="%s #%d"%[f.sites[i][1],i]
		types[f.kinds[i]]=true
		sources[f.sites[i][1]]=true
		for offset:int in [2,6]:
			var p:=f._coord(i,offset)
			var a:=f._coord(i,offset+2)
			check(g.safe(p,.42) and not g.field.deep(p),"dry find "+label)
			check(g.safe(a,.42) and not g.field.deep(a),"dry approach "+label)
			check(a.distance_to(p)>5. and a.distance_to(p)<12.,"approach length "+label)
			check(Geometry2D.get_closest_point_to_segment(p,f.window_start,f.window).distance_to(p)>Finds.PICK_RADIUS+.3,"clear of return approach "+label)
			var separated:=true
			for other in visited:
				if p.distance_to(other)<8.:separated=false
			check(separated,"separated interaction zones "+label)
			visited.append(p)
			# Re-drive the exported centimetre coordinates, not the floats
			# the offline authoring tool validated before quantization.
			for kart:bool in [true,false]:
				var r:=Rover.new(g)
				var h:=Rover.angle(p-a)
				r.place(a,h,kart)
				var success:=false
				for j in 154:
					r.advance(1./30.,Vector2.DOWN,false,false,h)
					if r.pos.distance_to(p)<Finds.PICK_RADIUS-.15:
						success=true
						break
				check(success,("kart" if kart else "on foot")+" can actually reach "+label+" at "+str(p))
	check(types.size()==12 and sources.size()==6,"item and terrain variety")
	check(g.missing==0,"no gaps in surface data")
	print(code," · ",visited.size()," dry placements · drove and walked every approach")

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
	var personal:=f.point(2)+Vector2(3.,3.)
	v.pin=personal
	button(JOY_BUTTON_BACK)
	check(v.mode_map and not v.ui.dispatch.opened,"ordinary map retained")
	button(JOY_BUTTON_DPAD_RIGHT)
	check(v.mode_map and v.ui.dispatch.opened and v.ui.pins.size()==4,"pad opens returns")
	for i in 4:
		for j in i:check(v.ui.pins[i].distance_to(v.ui.pins[j])>37.,"separate pins")
		check(v.ui.dispatch._index(v.ui.pins[i])==i,"map point selection")
	button(JOY_BUTTON_RIGHT_SHOULDER)
	check(v.ui.dispatch.selected==1,"shoulder chooses a report")
	button(JOY_BUTTON_Y)
	check(f.book.quiet and f.route()==Finds.NONE,"turn off automatic radio reports")
	var hint:=v.ui.dispatch.rows[1]
	button(JOY_BUTTON_A)
	tick(478)
	check(f.target==hint and f.book.quiet and not f.speaker.playing and f.banner==0.,"requested visual directions persist without radio audio")
	key(KEY_L)
	button(JOY_BUTTON_Y)
	button(JOY_BUTTON_A)
	check(not v.mode_map and f.target==Finds.NONE and v.pin==personal and v.here()==start,"stop tracking keeps position and own pin")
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
	check(f.book.returned==0 and f.book.bag==0 and v.here()==start and not f.lights[0].visible,"free camera cannot claim finds")
	v.toggle_survey()
	v.show_stop(2)
	tick(25)
	check(not f.visible and f.book.bag==0,"station activity hidden in lookouts")
	v.resume()
	tick(35)
	check(f.book.bag==0 and not f.visible,"guide leaves the finds for the player")
	v.relocate(Finds.entrance(v.trail))
	v.travel_to(f.point(0))
	tick(12)
	check(f.book.bag==0,"teleport alone cannot collect")
	v.travel_to(f.window)
	tick(12)
	check(f.book.bag==0 and f.book.returned==0,"jump over a find cannot collect")
	v.relocate(Finds.entrance(v.trail))
	check(v.here().distance_to(start)<.1,"back at entrance")

func first_trip()->void:
	drive_until(1,false,30)
	var b:=f.book
	check(b.returned==0 and f.route()==Finds.DESK and f.event==Finds.FOUND and f.return_light.visible,"station bearing on pickup")
	check(b.saved and not f.available(0) and b.requested(),"saved request")
	tick(35)
	check(not f.nearby.has(0) and not f.flying.visible and not f.desk.shelf[0].visible,"between trail and rack")
	drive_until(1,true,72)
	check(not b.bag and b.awards[0]==1 and f.event==Finds.RETURNED and b.stamps()==2,"return and bonus")
	check(f.desk.shelf[0].visible and f.desk.shelf[0].mesh==f.meshes[b.FIRST[code][0]] and not f.return_light.visible,"on display")
	tick(380)
	check(f.banner==.0 and f.route()==Finds.NONE,"no forced next task")
	v.travel_to(f.point(0))
	tick(12,1.)
	check(b.returned==1 and not b.bag,"cannot collect twice")

func other_finds()->void:
	key(KEY_L)
	var side:=v.ui.dispatch.rows[2]
	click(v.ui.dispatch._row(2).get_center())
	click(v.ui.dispatch.NEAR.get_center())
	check(f.target==side and v.here().distance_to(f.point(side))>6.,"start near an optional find")
	drive_until(1,false,30,true)
	key(KEY_V)
	check(not v.has_kart and f.book.bag==1,"walk with the same bag")
	button(JOY_BUTTON_BACK)
	button(JOY_BUTTON_DPAD_RIGHT)
	check(v.ui.dispatch.selected==3,"default to the window when carrying")
	button(JOY_BUTTON_LEFT_SHOULDER)
	button(JOY_BUTTON_LEFT_SHOULDER)
	var hint:=v.ui.dispatch.rows[1]
	button(JOY_BUTTON_X)
	check(not v.mode_map and f.target==hint,"pad nearby assist")
	drive_until(2,false,60)
	check(f.book.returned==1 and f.book.bag==2 and f.book.stamps()==2,"two finds out of order")
	v.travel_to(f.window)
	tick(8)
	check(f.book.returned==1 and f.book.bag==2,"map travel cannot return items")
	for j in 5:
		key(KEY_L)
		key(KEY_6)
		key(KEY_I)
		drive_until(j+3,false,30)
	check(f.book.bag==7 and f.book.requested(),"seven before returning")
	key(KEY_L)
	key(KEY_ENTER)
	check(f.route()==Finds.NONE and f.book.bag==7,"hide directions without losing the bag")
	key(KEY_L)
	key(KEY_9)
	key(KEY_ENTER)
	check(f.route()==Finds.DESK and f.book.bag==7,"bring directions back")
	key(KEY_L)
	key(KEY_K)
	check(f.book.quiet and f.book.saved and f.route()==Finds.DESK,"quiet return with a full bag")
	key(KEY_M)

func finish_trip()->void:
	var b:=f.book
	check(b.bag==7 and b.returned==1 and b.requested() and f.route()==Finds.DESK,"restore after reopening")
	check(b.quiet and not f.speaker.playing and f.desk.shelf[0].visible,"restored quiet and rack")
	var last:=b.recent.duplicate()
	key(KEY_L)
	key(KEY_K)
	key(KEY_I)
	check(not v.mode_map and v.here().distance_to(f.window)>5.,"approach, no instant reward")
	drive_until(8,true,60)
	check(f.delivery.count==7 and f.delivery.stamps==8 and b.stamps()==10 and b.best==7 and b.bag==0 and f.event==Finds.RETURNED,"bundle and milestones")
	for i in 3:
		check(f.desk.shelf[i].visible and f.desk.shelf[i].mesh==f.meshes[last[i]],"shelf shows recent item")
	check(f.delivery.designs==PackedInt32Array([1,2]),"celebrate both crossed milestones")
	check(Finds.Book.collection(Finds.Book.read(code))==7,"desk keeps earned patches")
	tick(360)
	check(not f.banner and b.returned==8 and not b.requested(),"free to continue forever")
	key(KEY_L)
	key(KEY_I)
	key(KEY_V)
	drive_until(1,false,60)
	key(KEY_L)
	key(KEY_I)
	drive_until(9,true,30)
	check(not v.has_kart and b.returned==9 and b.stamps()==12,"complete a return on foot")

func unplanned()->void:
	var b:=f.book
	# Walk past a find without a map hint or a radio call. The camera is
	# free to turn, so explicitly look along the tested direction of travel.
	check(f.target==Finds.NONE and not b.bag,"no assignment")
	var i:=4
	while not f.available(i) or f.kinds[i]==b.request():i+=1
	var original:=f.point(i)
	var kind:=f.kinds[i]
	var prior:=b.bonuses
	var p:=f.approach(i)
	v.travel_to(p)
	v.rover.heading=Rover.angle(original-p)
	v.rig.reset(v.rover.heading,v.has_kart)
	tick(8)
	check(not b.bag and f.nearby.has(i),"visible on an unmarked side trip")
	drive_until(1)
	check(b.pockets[kind]==1 and not b.requested(),"spontaneous pickup in the bag")
	tick(360)
	check(not f.available(i),"parking cannot farm this find")
	key(KEY_L)
	key(KEY_I)
	drive_until(10,true)
	check(not f.delivery.bonus and b.bonuses==prior,"non-requested belongings cash in normally")
	for j in 8:
		key(KEY_L)
		key(KEY_6)
		key(KEY_I)
		drive_until(j+1)
	check(f.available(i) and f.kinds[i]!=kind and f.point(i).distance_to(original)>8.,"a different belonging in a different spot once far away")
	key(KEY_L)
	key(KEY_I)
	drive_until(18,true)
	check(b.awards[0]>=2 and b.stamps()>20,"repeatable rewards past the first set")
	check(b.recent.is_empty() and b.shelf.size()==3 and f.props.size()==Finds.POOL,"bounded display state")

func journal_audit()->void:
	var Book:=Finds.Book
	var file:=ConfigFile.new()
	for flags:int in [0,65,2|8|32|512,448,455,967,1023]:
		file.set_value("explore","finds",flags)
		file.save(Book.path(code))
		var b:=Finds.Book.new()
		b.open(code,160)
		var carried:=0
		for i in 3:
			var done:=bool(flags&(1<<i))
			var has:=not done and bool(flags&(8<<i))
			carried+=int(has)
			check(b.pockets[b.FIRST[code][i]]==int(has),"migrate each held kind")
			check((b.turns[i]<0)==(done or has),"do not duplicate consumed spots")
			check(b.awards[i]==int(done or bool(flags&(64<<i))),"keep all earned patches")
		check(b.bag==carried and b.quiet==bool(flags&512),"partial or finished legacy save")
		b.keep()
		var copy:=Finds.Book.new()
		copy.open(code,160)
		check(copy.quiet==b.quiet and copy.bag==b.bag and copy.shelf==b.shelf and copy.turns==b.turns and copy.awards==b.awards,"stable migration")
	var long_run:=Finds.Book.new()
	long_run.open(code,160)
	var old:=long_run.returned
	for i in 240:
		for k in 12:long_run.stow(k)
		var receipt:=long_run.deliver()
		check(receipt.bonus and receipt.count==12 and receipt.stamps==13,"one bonus per batch")
		check(long_run.deliver().is_empty(),"cannot deliver twice")
	for i in 1250:long_run.stow(i%12)
	long_run.keep()
	var late:=Finds.Book.new()
	late.open(code,160)
	check(late.bag==1250 and late.returned==old+2880 and late.recent.size()==3 and late.shelf.size()==3,"bounded save even after thousands of finds")
	check(FileAccess.get_file_as_string(Book.path(code)).length()<2500,"small journal")
	file.set_value("explore","journal","{}")
	file.save(Book.path(code))
	late=Finds.Book.new()
	late.open(code,160)
	check(late.returned==3 and late.quiet,"malformed journal falls back to flags")
	DirAccess.remove_absolute(Book.path(code))

func free_drive()->void:
	# Two continuous circuits without a map selection or jumps. Follow
	# the mapped line rather than aiming for the finds themselves.
	var length:=v.trail.length
	var last:=v.position_m
	var progress:=.0
	var fresh:={}
	var finds:=0
	var halfway:=0
	var card_time:=.0
	var dt:=1./24.
	for j in 14500:
		var aim:=v.position_m+clampf(1.15+v.rover.speed*.217,1.9,4.)
		var p:=Rover.flat(v.trail.at(aim))/v.trail.scale_m
		if code=="JOTR" and aim>104. and aim<134.:
			# The surveyed footpath crosses a rock step. Take a kart
			# around its right shoulder without altering the terrain.
			var along:=Rover.flat(v.trail.face(aim,1.)).normalized()
			p+=Vector2(-along.y,along.x)*2.85*smoothstep(104.,115.,aim)*(1.-smoothstep(121.,132.,aim))
		var error:=angle_difference(v.rover.heading,Rover.angle(p-v.here()))
		v.advance(dt,clampf(1.1-absf(error)*1.27,.25,1.),false,clampf(error*2.6,-1.,1.))
		v.clock+=dt
		progress+=wrapf(v.position_m-last,-length*.5,length*.5)
		last=v.position_m
		if f.banner>.0 and not f.quick_note():card_time+=dt
		if finds<f.book.bag+f.book.returned:
			finds=f.book.bag+f.book.returned
			fresh[f.last_pick]=true
		if progress>=length and not halfway:halfway=finds
		if progress>=length*2.:break
	check(progress>=length*2.,"no dead ends on continuous drive")
	check(halfway>=12 and finds-halfway>=12,"plenty of finds without an active request, on both passes")
	check(fresh.size()>=10 and f.target==Finds.NONE,"variety without forcing directions")
	check(card_time/v.clock<.1,"radio leaves room for the view")
	check(f.travel>=length*1.8 and f.resting.size()<20,"replenishes while driving")
	print(code," · ",finds," finds of ",fresh.size()," kinds during two circuits without a map")

func run()->void:
	if DisplayServer.get_name()!="headless":
		push_error("Run this test with --headless to use a separate journal.")
		quit(2)
		return
	for tag:String in ["JOTR","OLYM","YOSE"]:
		code=tag
		await load_park()
		foundations()
		terrain_audit()
		window_camera()
		visit_modes()
		first_trip()
		other_finds()
		await leave()
		await load_park()
		finish_trip()
		unplanned()
		await leave()
		journal_audit()
		await load_park()
		free_drive()
		await leave()
		DirAccess.remove_absolute(Finds.Book.path(code))
		print(code," · ",checks," checks · ",failed," failures")
	print("Lost & Found · ",checks," checks · ",failed," failures")
	quit(int(failed>0))

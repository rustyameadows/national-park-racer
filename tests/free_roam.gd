extends SceneTree
## Run in Godot 4.5 with --headless --script res://tests/free_roam.gd.
## The real menu, park terrain, prop footprints, avatar, orbit and map are
## used. Steering input is supplied at the visitor controller boundary.
const Visit=preload("res://explore/visit.gd")
const Rover=preload("res://explore/rover.gd")
const Ground=preload("res://explore/ground.gd")
const H:=1./60.
var failed:=0
var checks:=0
var code:String
var v:Visit
var g:Ground

func _init()->void:call_deferred("run")

func check(condition:bool,reason:String)->void:
	checks+=1
	if not condition:
		if failed<20:print("FAIL ",code," ",reason)
		failed+=1

func key(node:Node,k:Key)->void:
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=k
	node._input(e)

func button(b:JoyButton)->void:
	var e:=InputEventJoypadButton.new()
	e.button_index=b
	e.pressed=true
	v._input(e)

func click(p:Vector2,id:=MOUSE_BUTTON_LEFT,pressed:=true)->void:
	var e:=InputEventMouseButton.new()
	e.position=v.ui.origin+p*v.ui.z
	e.button_index=id
	e.pressed=pressed
	v._input(e)

func drag(p:Vector2,d:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=v.ui.origin+p*v.ui.z
	e.relative=d
	v._input(e)

func step(ticks:int,drive:=.0,turn:=.0,stop:=false)->void:
	for i in ticks:
		v.advance(H,drive,true,turn,stop)
		v.clock+=H
		v.view(H)

func terrain()->void:
	check(g.bounds.size.x>=960. and g.bounds.size.y>=960.,"local extent")
	check(g.num_solids>450,"props indexed")
	for i in 49:
		for j in 49:
			var point:=g.bounds.position+(Vector2(i,j)+Vector2.ONE*.5)*g.bounds.size/49.
			var h:=g.bare(point)
			check(is_finite(h) and absf(h)<2500.,"valid terrain inside map")
	for i in 41:
		var s:=g.length*i/41.
		var p:=Rover.flat(v.trail.at(s))/g.scale_m
		var ll:=g.field.coords(p)
		check(ll.distance_to(v.trail.coords(s))<.000025,"world to geographic projection")
		check(g.nearest(p).z<.03,"loop position")
	for b in v.trail.boards:
		var s:float=(b.x+b.y)*.5
		var p:=Rover.flat(v.trail.at(s))/g.scale_m
		check(absf(g.height(p)-g.bare(p)-g.deck(s))<.01,"walkway is solid")
		var r:=Rover.new(g)
		r.place(p,0.,true)
		check(r.surface==2,"wood under the tires")
	check(g.missing==0,"surface coverage")

func access()->void:
	var expected:int={"JOTR":1632,"OLYM":1920,"YOSE":2048}[code]
	check(g.bounds.size==Vector2.ONE*expected,"expanded map")
	# Sample each unique roadway segment on the same tile data used by
	# the body. Reject inferred trees, deep water and steep steps on it.
	var tested:={}
	var n:=0
	for cell:Array in g.field.streets.values():
		for span in cell:
			if tested.has(span):continue
			tested[span]=true
			var count:=ceili(span.a.distance_to(span.b))
			for i in count:
				var p:Vector2=span.a.lerp(span.b,(i+.5)/count)
				if g.gap(p)<1.1:continue
				var surface:=g.field.material(p)
				# A fork at the end of Sentinel overlaps its paved apron.
				check((surface>=5 or (surface==3 and g.field.crossings.over(p)!=null)) and g.safe(p,.38),"roadway clear at "+str(p))
				n+=1
	check(n>3000,"mapped road samples")
	print("ACCESS ",code," · ",n," road samples · ",g.field.labels.size()," named destinations")
	var expected_spans:int={"JOTR":0,"OLYM":1,"YOSE":6}[code]
	check(g.field.crossings.spans.size()==expected_spans,"survey crossings")
	for span in g.field.crossings.spans:
		var mid:=span.a.lerp(span.b,.5)
		check(g.height(mid)>g.bare(mid)+.45 and g.safe(mid),"solid span "+span.title)
		for sign_:float in [-1.,1.]:
			var margin:=.3 if span.title=="Taft Creek" else 2.66
			var start:=span.a if sign_>0. else span.b
			var end:=span.b if sign_>0. else span.a
			var r:=Rover.new(g)
			r.place(start-span.axis*margin*sign_,Rover.angle(span.axis*sign_),true)
			var jump:=.0
			for i in 740:
				var y:=g.height(r.pos)
				r.advance(H,Vector2.DOWN,false,false,r.heading)
				jump=maxf(jump,absf(g.height(r.pos)-y))
				if (r.pos-end).dot(span.axis)*sign_>margin:break
			check((r.pos-end).dot(span.axis)*sign_>=margin,"drive through "+span.title)
			check(jump<.115,"continuous deck "+span.title)
		var probe:=span.xyz(-span.half+.156,0.,span.length*.5)
		var close:=Vector2(probe.x,probe.z)
		check(g.contact(close,.39,probe.y+.15).distance_to(close)>.31,"solid railing "+span.title)

func drive()->void:
	var start:=v.here()
	var h:=v.rover.heading
	var turn:float={"JOTR":2./3.,"OLYM":0.,"YOSE":-7./12.}[code]
	# A one-second input, then straight ahead with no path projection.
	var high:=.0
	var jump:=.0
	var spin:=.0
	var previous:=v.rig.direction
	var distance:=v.rover.distance
	for i in 600:
		var prior:=v.here()
		step(1,1.,turn if i<60 else .0)
		high=maxf(high,v.nearby.z)
		jump=maxf(jump,v.here().distance_to(prior))
		spin=maxf(spin,rad_to_deg(previous.angle_to(v.rig.direction)))
		previous=v.rig.direction
		if i%10:continue
		check(v.roaming and not v.running and v.selected<0,"movement stays independent")
		check(g.gap(v.here())>.4 and not g.field.deep(v.here()),"position valid")
		check(v.rig.eye.is_finite() and v.rig.eye.y>g.height(Rover.flat(v.rig.eye))+.17,"camera above surface")
		check(absf(v.miniature.basis.orthonormalized().determinant()-1.)<.002,"stance")
		for wheel in v.rover.contacts:
			check(absf(g.height(Rover.flat(wheel))-wheel.y)<.001,"tire contacts follow terrain")
	check(v.here().distance_to(start)>82. and high>(32. if code=="OLYM" else 94.),"clear of guided loop")
	check(v.rover.distance-distance>90. and v.path_to_here.size()>24,"free travel recorded")
	check(jump<.36 and spin<7.,"bounded translation and camera")
	print("DRIVE ",code," · ",snappedf(v.rover.distance-distance,.1)," m driven · ",snappedf(high,.1)," m from loop · largest view step ",snappedf(spin,.1),"°")
	var finish:=v.here()
	for rate in [30,72,144]:
		var r:=Rover.new(g)
		r.place(start,h,true)
		for i in rate*10:r.advance(1./rate,Vector2(turn if i<rate else .0,1.),true,false,h)
		check(r.pos.distance_to(finish)<.04,"same result at "+str(rate)+" fps")
	step(75,.0,.0,true)
	check(v.rover.velocity.length()<.05,"braking")
	var stopped:=v.here()
	step(80)
	check(stopped.distance_to(v.here())<.01 and v.nearby.z>20.,"no snap while parked")
	step(56,-1.)
	check(v.rover.speed<-.48 and stopped.distance_to(v.here())>1.,"reverse")
	step(45,.0,.0,true)

func cameras()->void:
	var p:=v.here()
	var h:=v.rover.heading
	var a:=Vector2(510.,317.)
	click(a)
	drag(a+Vector2(530.,47.),Vector2(530.,47.))
	click(a,MOUSE_BUTTON_LEFT,false)
	click(a,MOUSE_BUTTON_WHEEL_DOWN)
	step(123)
	check(absf(angle_difference(h,v.rig.yaw))>1.4 and v.rig.zoom<.92,"orbit and dolly")
	check(v.here().distance_to(p)<.01 and v.rover.heading==h,"orbit independent of driving")
	var last:=v.rig.yaw
	key(v,KEY_R)
	step(1)
	check(absf(angle_difference(last,v.rig.yaw))<.089,"soft recenter")
	step(65)
	check(absf(angle_difference(v.rig.yaw,h))<.002 and absf(v.rig.zoom-1.)<.001,"recenter completed")
	key(v,KEY_Z)
	v.look(-.67,1.02,.23)
	step(27)
	check(v.rig.driver_view and not v.miniature.visible and v.rig.direction.y>.68,"unobstructed view up")
	check(v.rig.lens<61. and v.rig.eye.y>g.height(p)+.7,"seated zoom and height")
	key(v,KEY_Z)
	key(v,KEY_R)
	step(68)
	check(v.miniature.visible and v.rig.arm>1.,"chase restored")
	button(JOY_BUTTON_LEFT_STICK)
	check(not v.has_kart and v.here().distance_to(p)<.01,"walk in place")
	v.look(1.1)
	step(33)
	var right:=Rover.forward(v.rig.yaw+PI*.5)
	step(15,.0,1.)
	check((v.here()-p).dot(right)>.17,"walk relative to lens")
	step(19)
	var end:=v.here()
	button(JOY_BUTTON_LEFT_STICK)
	check(v.has_kart and end.distance_to(v.here())<.01,"back into kart")
	key(v,KEY_H)
	key(v,KEY_M)
	check(v.mode_map and v.ui.visible,"map over hidden HUD")
	key(v,KEY_ESCAPE)
	check(not v.mode_map and not v.ui.visible and not v.returning,"return to previous HUD")
	key(v,KEY_H)

func navigation()->void:
	var here:=v.here()
	var axis:=v.rover.heading
	var history:=v.path_to_here.duplicate()
	button(JOY_BUTTON_START)
	var ui=v.ui
	check(v.mode_map and v.pad_ui,"open map by gamepad")
	for i in ui.pins.size():
		var at:Vector2=ui.pins[i]
		check(ui._which(at)==i and at.distance_to(ui._map_point(v.here()))>=37.9,"lookout visible")
		for j in i:check(at.distance_to(ui.pins[j])>=37.9,"separate nearby stops")
	ui.map_stick(.1,Vector2(.42,.21))
	check(ui.pad_target and ui.ATLAS.has_point(ui.pointer),"stick cursor")
	button(JOY_BUTTON_DPAD_UP)
	check(ui.level>1.,"pad zoom")
	key(v,KEY_R)
	var c:Vector2=ui.ATLAS.get_center()
	var focus:Vector2=ui.world(c)
	click(c,MOUSE_BUTTON_WHEEL_UP)
	check(ui.level>1. and ui.world(c).distance_to(focus)<.01,"zoom anchored")
	var pan:=Vector2(53.,60.)
	click(c)
	drag(c+pan,pan)
	click(c+pan,MOUSE_BUTTON_LEFT,false)
	check(ui.world(c+pan).distance_to(focus)<.02 and not v.pin.is_finite(),"pan without dropping pin")
	key(v,KEY_R)
	var free:=Vector2.INF
	for i in 39:
		var t:=Vector2(118.+i%6*84.,135.+i/6*68.)
		if not ui.hit(t) and ui._label(t).is_empty() and ui.on_line(t)<0. and g.safe(ui.world(t)):
			free=t
			break
	check(free.is_finite(),"find safe open ground off trail")
	if free.is_finite():
		click(free)
		click(free,MOUSE_BUTTON_LEFT,false)
		check(v.mode_map and v.pin.distance_to(ui.world(free))<.05,"map pin")
		button(JOY_BUTTON_X)
		check(not v.pin.is_finite(),"clear pin")
		click(free,MOUSE_BUTTON_RIGHT)
		check(not v.mode_map and v.here().distance_to(ui.world(free))<.05,"direct open-ground travel")
		key(v,KEY_U)
		check(v.here().distance_to(here)<.01 and absf(angle_difference(axis,v.rover.heading))<.002,"prior position and orientation")
		check(history==v.path_to_here,"prior route restored")
		key(v,KEY_M)
	for title:String in g.field.labels:
		var target:Vector2=g.field.labels[title]
		check(g.safe(target) and g.field.material(target)>0,"dry mapped target "+title)
		check(ui.labels.has(title),"visible label "+title)
		if not ui.labels.has(title):continue
		var point:Vector2=ui.labels[title].get_center()
		click(point)
		click(point,MOUSE_BUTTON_LEFT,false)
		check(v.pin.distance_to(target)<.01,"label pins the right location")
		click(point,MOUSE_BUTTON_RIGHT)
		check(not v.mode_map and v.here().distance_to(target)<.02 and v.roaming,"travel to "+title)
		check(not v.pin.is_finite(),"arrival clears pin")
		button(JOY_BUTTON_START)
		button(JOY_BUTTON_LEFT_STICK)
		check(not v.mode_map and v.here().distance_to(here)<.01,"return from side path")
		key(v,KEY_M)
	button(JOY_BUTTON_B)
	check(not v.mode_map and not v.travel_to(g.bounds.end+Vector2.ONE) and v.here().distance_to(here)<.01,"no out of bounds jump")
	key(v,KEY_T)
	check(v.roaming and g.safe(v.here()) and v.nearby.z<.1,"explicit recovery")
	key(v,KEY_U)
	check(v.here().distance_to(here)<.01,"undo recovery")
	key(v,KEY_G)
	check(not v.roaming and v.running and v.selected==-1,"opt in to guided visit")
	step(6,1.)
	check(v.roaming and not v.running,"take over guide")
	for i in 5:
		key(v,KEY_1+i)
		var at:=v.spot(i)
		key(v,KEY_ENTER)
		check(v.roaming and v.selected<0 and v.here().distance_to(at)<.02,"take over at actual lookout "+str(i))
	if code=="JOTR":
		v.relocate(118.3)
		check(g.safe(v.here()) and v.nearby.z<.1 and v.here().distance_to(Rover.flat(v.trail.at(118.3))/g.scale_m)<3.,"safe recovery near ledge")

func limits()->void:
	var r:=Rover.new(g)
	var ok:=false
	for i in 90:
		var p:=Vector2(g.bounds.end.x-1.45,g.bounds.position.y+g.bounds.size.y*(i+.5)/90.)
		if not g.safe(p) or not g.safe(p+Vector2(.94,.0)):continue
		r.place(p,PI*.5,true)
		for j in 55:r.advance(H,Vector2.UP*-1.,true,false,r.heading)
		if r.blocking!="Map edge":continue
		check(g.gap(r.pos)>=.41 and absf(r.speed)<.1,"park boundary")
		for j in 35:r.advance(H,Vector2.UP,false,false,r.heading)
		ok=g.gap(r.pos)>.83
		if ok:break
	check(ok,"can back away from edge")
	if code!="JOTR":
		var lake:=Vector2.INF
		for i in range(0,g.field.shoreline.size(),5):
			if g.field.shoreline[i]<250:continue
			lake=Vector2(i%g.field.extent,i/g.field.extent)+g.bounds.position+Vector2(.5,.5)
			break
		var was:=v.here()
		check(lake.is_finite() and g.field.deep(lake) and not v.travel_to(lake) and v.here()==was,"deep water rejects map jumps")
	var anchor:Vector2=g.field.labels.values()[0]
	# Insert one known upright in open ground after all real prop tests.
	# Probe the same collision data with a kart and an orbit ray.
	var forward:=Vector2.UP
	for i in 18:
		var f:=Vector2.RIGHT.rotated(i*TAU/18.)
		if g.safe(anchor+f*1.) and g.safe(anchor+f*2.):
			forward=f
			break
	var center:=anchor+forward*1.84
	var h:=g.height(anchor)
	g.block(center,.45,h+8.)
	r.place(anchor,Rover.angle(forward),true)
	for i in 48:r.advance(H,Vector2.DOWN,true,false,r.heading)
	check(r.pos.distance_to(center)>.76 and r.pos.distance_to(anchor)>.2,"solid prop contact")
	check(g.clear_arm(Rover.vector(anchor,h+1.),Rover.vector(forward,0.),3.)<2.,"camera obstruction")
	for i in 38:r.advance(H,Vector2.UP,false,false,r.heading)
	check(r.pos.distance_to(center)>1.5,"reverse away from prop")

func run():
	set_meta("selecting",true)
	change_scene_to_file("res://menu.tscn")
	await scene_changed
	for id:String in ["JOTR","OLYM","YOSE"]:
		code=id
		var desk=current_scene.get_child(0)
		key(desk,KEY_E)
		for j in desk.COVER.size():
			if desk.COVER[desk._focus]==id:break
			key(desk,KEY_RIGHT)
		key(desk,KEY_ENTER)
		await scene_changed
		v=current_scene.visit
		v.set_process(false)
		g=v.trail.ground
		check(v.host.code==id and v.roaming and not v.running and v.has_kart and v.miniature.visible,"desk to free drive")
		terrain()
		access()
		drive()
		cameras()
		navigation()
		limits()
		check(g.missing==0,"no missing tiles during drive or orbit")
		key(v,KEY_ESCAPE)
		await scene_changed
		check(not get_meta("explore"),"back at desk")
	print("Free roam • ",checks," checks • ",failed," failures")
	quit(int(failed>0))

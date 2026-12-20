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
	e.pressed=false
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

func pad_drive()->void:
	var start:=v.here()
	var h:=v.rover.heading
	var seat:=v.rig.driver_view
	button(JOY_BUTTON_START)
	check(v.paused and not v.mode_map,"Start pauses Explore")
	button(JOY_BUTTON_START)
	check(not v.paused,"Start resumes Explore")
	button(JOY_BUTTON_DPAD_UP)
	check(v.rig.driver_view!=seat and v.here()==start,"change view in place")
	button(JOY_BUTTON_DPAD_UP)
	button(JOY_BUTTON_RIGHT_STICK)
	check(v.rig.driver_view==seat and v.here()==start,"R3 never changes the driver seat")
	button(JOY_BUTTON_BACK)
	button(JOY_BUTTON_RIGHT_STICK)
	check(v.mode_map and v.here()==start,"R3 recenters map without travel")
	button(JOY_BUTTON_B)
	var r:=v.rover
	r.velocity=Rover.forward(h)*6.
	r.speed=6.
	var apex:=.0
	var jumps:=0
	for i in 56:
		var before:int=v.host.dust.powder.cursor
		var previous:=r.hop_height
		step(1,1.,.48,true)
		if previous<=.0 and r.hop_height>.0:jumps+=1
		if r.hop_height>.01:
			check(v.host.dust.powder.cursor==before,"airborne tires throw no dirt")
			check(not v.host.ruts.last[0].is_finite() and not v.host.ruts.last[1].is_finite(),"no airborne stripes")
		apex=maxf(apex,r.hop_height)
	check(jumps==1 and apex>.60 and apex<1.55 and r.hop_height==.0,"one hop per shoulder press")
	var flight:=r.air.last_landing-r.air.last_push
	check(flight>.60 and flight<.88,"powered flight time on the actual slope")
	check(r.speed>2. and r.skid>.05,"hold a powered drift")
	step(60,.0,.0,true)
	check(r.velocity.is_zero_approx(),"release gas with drift held to stop")
	v._free(start,h)
	r.velocity=Rover.forward(h)*6.
	r.speed=6.
	step(1,.0,.0,true)
	check(r.hop_height>.0,"tap shoulder while coasting")
	v._free(start,h)
	check(r.hop_height==.0 and r.velocity.is_zero_approx(),"jump never survives a relocation")
	v.view(.0)

func explore_boost()->void:
	# Same physical inputs as Race, on the real starting surface in each
	# park. Check speed and distance, including a tap lasting one frame.
	var c:=preload("res://kart_controls.gd").new()
	var r:=Rover.new(g)
	var gas:=1<<JOY_BUTTON_A
	var brake:=1<<JOY_BUTTON_B
	var fast:=1<<JOY_BUTTON_Y
	var speeds:=[0.,0.,0.,0.]
	for action in 4:
		r.place(v.here(),v.rover.heading,true)
		c.mix(H,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0)
		c.take(c.FAST)
		for frame in 32:
			var axes:Vector2=([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN,Vector2.ZERO][action] if frame==2 else Vector2.ZERO)
			c.mix(H,Vector2.ZERO,Vector2.ZERO,axes,gas|(fast if frame==2 and action==3 else 0))
			var live:=r.update_boost(H,c.drive,c.take(c.FAST),c.boost)
			check(live==(action>0 and frame>=2) and c.drive==1.,"tap with gas, independent of pedal")
			r.advance(H,Vector2(c.steer,c.drive),live,false,r.heading)
		speeds[action]=r.speed
		if action==0:continue
		check(r.speed>speeds[0]+2.,"boost accelerates the kart")
		check(r.update_boost(.4,1.,false,false),"burst survives a tap")
		check(not r.update_boost(.6,1.,false,false),"released boost runs out")
		for i in 30:check(r.update_boost(.1,1.,i==0,true),"hold sustains boost without charges")
		check(not r.update_boost(H,1.,false,false),"long hold ends cleanly")
		check(r.update_boost(H,1.,true,true),"no cooldown")
		c.mix(H,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,gas|brake)
		check(c.brake_only and not r.update_boost(H,c.drive,c.take(c.FAST),c.boost),"braking always wins")
		check(not r.update_boost(H,1.,false,false),"no charge stored while braking")
		r.halt()
		check(not r.update_boost(H,.0,true,true) and not r.update_boost(H,1.,false,false),"no throttle sent to the motor means no delayed launch")
		r.speed=-.5
		check(r.update_boost(H,1.,true,true),"rolling back on a slope does not cancel a forward boost")
		check(not r.update_boost(H,-1.,true,true),"boost never accelerates reverse")
	check(speeds[1]==speeds[2] and speeds[2]==speeds[3],"ZL, ZR and Y have identical acceleration")
	print("BOOST ",code," · A, A + ZL, A + ZR, A + Y (m/s at 0.53 s) ",speeds)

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
			var wp:=Rover.flat(wheel)
			var surface:=g.height(wp)
			if not v.rover.air.active and v.rover.floor_y>surface+.018:
				surface=g.tire_floor(wp,surface,v.rover.floor_y+.151)
			check(absf(surface-wheel.y)<.001,"tire contacts follow terrain or supporting rock")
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

func driver_orbit()->void:
	var start:=v.here()
	var h:=v.rover.heading
	var c:=v.controls
	# Go past both wrap boundaries with the same filtered samples as play.
	for sign_:float in [1.,-1.]:
		var total:=.0
		var old:=v.rig.yaw
		for i in 180:
			c.mix(H,Vector2.ZERO,Vector2(sign_,0.),Vector2.ZERO,0)
			v.look(c.look.x*H,c.look.y*H*.82)
			step(1)
			var turn:=angle_difference(old,v.rig.yaw)
			total+=turn
			old=v.rig.yaw
			check(turn*sign_>.0 and absf(turn)<.06,"continuous camera through both wrap points")
			var pivot:=Rover.vector(v.rover.pos,v.rig.floor_eye+.525)*g.scale_m
			var forward:=-v.camera.basis.z
			check(v.miniature.visible and forward.dot(v.camera.position.direction_to(pivot))>.995,"orbit aimed at the driver")
			check(v.here()==start and v.rover.heading==h,"full camera turn without movement or steering")
		check(sign_*total>TAU,"full revolution")
		c.mix(H,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0)
		button(JOY_BUTTON_RIGHT_STICK)
		step(76)
		check(absf(angle_difference(v.rig.yaw,h))<.002,"stick click returns to chase")
	v.look(PI*.5,-.12)
	step(30)
	var tilt:=v.rig.pitch
	step(135,1.,.32)
	check(absf(angle_difference(v.rover.heading,h))>.15 and v.here().distance_to(start)>.5,"drove around a bend")
	check(absf(angle_difference(v.rover.heading+PI*.5,v.rig.yaw))<.002,"hold side view through a bend")
	check(absf(tilt-v.rig.pitch)<.002,"terrain does not consume saved tilt")
	v._free(start,h)
	v.resume()
	v.look(PI*.5)
	step(25)
	check(v.selected<0 and not v.roaming,"guided ride")
	var pivot:=v.miniature.position+Vector3.UP*1.25
	check((-v.camera.basis.z).dot(v.camera.position.direction_to(pivot))>.995,"guide orbits the moving driver")
	var heading:=Rover.angle(Rover.flat(v.trail.face(v.position_m,.88)))
	v.take_over()
	check(absf(angle_difference(heading,v.rover.heading))<.001,"take the wheel along the road while looking sideways")
	check(absf(angle_difference(heading+PI*.5,v.rig.yaw))<.002,"keep guided angle on takeover")
	v._free(start,h)
	v.view(.0)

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
	button(JOY_BUTTON_BACK)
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
		check(g.field.BEARINGS[code].has(title),"start heading "+title)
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
		var heading:=deg_to_rad(g.field.BEARINGS[code][title])
		check(absf(angle_difference(v.rover.heading,heading))<.001,"start along mapped segment "+title)
		var probe:=Rover.new(g)
		probe.place(target,heading,true)
		var bumps:=0
		for j in 180:
			probe.advance(H,Vector2.DOWN,false,false,heading)
			if probe.blocked_for>.0:bumps+=1
		check(bumps==0 and probe.pos.distance_to(target)>13.,"unobstructed departure "+title)
		button(JOY_BUTTON_BACK)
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

func flight()->void:
	var ui:=v.ui
	var p:=v.here()
	var facing:=v.rover.heading
	var saved:=v.previous.duplicate(true)
	var gauge:=v.rover.odometer
	var origin:=v.camera.position
	var fog:=v.camera.environment.fog_density
	var haze:=v.camera.environment.volumetric_fog_density
	click(ui.SKY.get_center())
	click(ui.SKY.get_center(),MOUSE_BUTTON_LEFT,false)
	check(v.survey!=null and v.rover.speed==.0,"click to park and fly")
	if not v.survey:return
	step(123)
	var sky:=v.survey
	check(sky.altitude>14. and v.camera.position.y>origin.y+14.,"rises above park")
	var aim:=Vector2(568,329)
	click(aim)
	drag(aim+Vector2(232,147),Vector2(232,147))
	click(aim,MOUSE_BUTTON_LEFT,false)
	click(aim,MOUSE_BUTTON_WHEEL_UP)
	step(32)
	check(absf(angle_difference(facing,sky.yaw))>.57 and sky.pitch<-.96 and sky.zoom>1.1,"fly look pitch and zoom")
	var start:=sky.point
	var y:=sky.level
	for j in 120:
		v.advance(H,1.,true,.26,false,1.)
		v.view(H)
	check(sky.point.distance_to(start)>80. and sky.level>y+30.,"fly over ground and gain altitude")
	if code=="OLYM":
		check(v.camera.environment.fog_density<fog and v.host.canyon.grove.upper_view,"extend above the ground mist")
	check(v.here()==p and v.rover.heading==facing and v.rover.odometer==gauge,"driver remains parked")
	key(v,KEY_R)
	step(50)
	check(absf(angle_difference(sky.yaw,facing))<.001 and absf(sky.zoom-1.)<.001,"reset aerial camera")
	for j in 525:
		v.advance(.066,1.,true,.2,false,1. if j<55 else -1.)
		if j%9==0:v.view(.066)
		check(g.gap(sky.point)>1. and sky.altitude>=1.419 and sky.altitude<126.01,"camera altitude and world limits")
	check(g.gap(sky.point)<1.3,"can fly up to map limits")
	button(JOY_BUTTON_B)
	check(not v.survey and not v.returning and v.here()==p and v.previous==saved,"cancel flight preserves driver and bookmark")
	check(v.camera.environment.fog_density==fog and v.camera.environment.volumetric_fog_density==haze,"restore ground atmosphere")
	key(v,KEY_TAB)
	step(122)
	# Point straight down on a verified path. The camera moves, the
	# parked driver does not, until an explicit action.
	sky=v.survey
	var target:=Vector2.INF
	for q:Vector2 in g.field.labels.values():
		if g.landing(q,.42,true)==q and q.distance_to(p)>20.:
			target=q
			break
	check(target.is_finite(),"an open landing on a real side route")
	if not target.is_finite():return
	sky.point=target
	sky.level=g.height(target)+34.
	sky.lift=.0
	sky.climb=.0
	sky.elevation=-1.56
	step(42)
	check(sky.target.distance_to(target)<.44 and sky.landing.is_finite(),"terrain ray hits intended side route")
	var before:=sky.landing
	button(JOY_BUTTON_Y)
	check(v.pin.distance_to(target)<.45 and v.here()==p,"pin from above without moving")
	button(JOY_BUTTON_A)
	check(not v.survey and v.here().distance_to(before)<.01 and g.safe(v.here()),"deliberate landing on open ground")
	# A landing can cross from the forest to an open part of the Hoh.
	# Compare the destination with the ground settings at that location.
	var landed_fog:=fog
	var landed_mist:=haze
	if code=="OLYM" and v.host.weather==0 and not v.host.night:
		var openness:=smoothstep(180.,590.,g.nearest(v.here()).z)
		landed_fog=lerpf(.00088,.00022,openness)
		if v.camera.environment.volumetric_fog_enabled:
			landed_mist=lerpf(.0052,.0018,openness)
	check(absf(v.camera.environment.fog_density-landed_fog)<1e-8 and absf(v.camera.environment.volumetric_fog_density-landed_mist)<1e-8,"landing restores destination atmosphere")
	if code=="OLYM":check(not v.host.canyon.grove.upper_view,"landing restores ground tree distance")
	key(v,KEY_U)
	check(v.here().distance_to(p)<.01 and v.rover.heading==facing,"undo aerial landing")
	check(v.camera.environment.fog_density==fog and v.camera.environment.volumetric_fog_density==haze,"undo restores original atmosphere")
	key(v,KEY_V)
	key(v,KEY_TAB)
	check(v.survey!=null and not v.has_kart,"fly on foot")
	key(v,KEY_M)
	check(v.mode_map and not v.survey,"map from free camera")
	key(v,KEY_M)
	key(v,KEY_V)
	check(v.roaming and v.has_kart and v.here().distance_to(p)<.01,"walk fly and return to kart")
	if code!="JOTR":
		for i in range(0,g.field.shoreline.size(),61):
			if g.field.shoreline[i]<250:continue
			var lake:=Vector2(i%g.field.extent,i/g.field.extent)+g.bounds.position+Vector2(.5,.5)
			if g.gap(lake)<4. or not g.field.deep(lake):continue
			key(v,KEY_TAB)
			sky=v.survey
			sky.point=lake
			sky.level=g.height(lake)+3.
			sky.lift=.0
			sky.elevation=-1.56
			step(26)
			if not sky.target.is_finite() or not g.field.deep(sky.target):
				key(v,KEY_TAB)
				continue
			key(v,KEY_ENTER)
			check(v.survey!=null and not sky.landing.is_finite() and v.here().distance_to(p)<.01,"water refuses landing without ejecting camera")
			key(v,KEY_TAB)
			break

func retreat()->void:
	# Regressions from full-speed runs into abrupt changes in the USGS
	# slope and the uphill face of an embedded rock. The first component
	# is easting, the second southing, the third the approach bearing.
	var rims:={
		"JOTR":[Vector3(977.5365,-281.4786,.38731453),Vector3(169.9409,-81.93597,.65566122),
			Vector3(628.3545,-364.2644,-2.21995306)],
		"OLYM":[Vector3(-462.0789,-174.6864,-.97088844),Vector3(332.295,-791.774,-.39849058),
			Vector3(-96.22272,-453.1454,2.9084695)],
		"YOSE":[Vector3(-712.1937,-303.5657,-.68542538)]
	}
	var r:=Rover.new(g)
	for rim:Vector3 in rims[code]:
		var p:=Vector2(rim.x,rim.y)
		r.place(p,rim.z,true)
		var clear:=true
		var last:=g.contact(p,.368,g.height(p)+.144).distance_to(p)
		for j in 54:
			r.advance(1./30.,Vector2.UP,true,false,rim.z)
			# g.safe also requires flat ground for a parked spawn. A
			# moving kart must be clear of solids and above the water.
			if g.field.deep(r.pos) or g.gap(r.pos)<.41:clear=false
			# Raised tires may pass above a stone. The extra curb
			# allowance is exclusive to chips, never a tree or wall.
			var overlap:=g.contact(r.pos,.368,r.floor_y+.144,.101).distance_to(r.pos)
			if overlap>.01 and overlap>=last:clear=false
			last=overlap
		check(r.pos.distance_to(p)>3. and clear and last<.01,"reverse clear of a lip at "+str(p))
	# In a tight corner straight reverse can legitimately hit a second
	# obstacle. Check that turning under power still offers an exit.
	var tight:={
		"JOTR":[Vector3(-311.692,-229.0422,-1.00115759),Vector3(198.0636,573.1933,-2.28109489)],
		"OLYM":[Vector3(-628.3865,-753.5048,1.19333026),Vector3(-828.8229,576.6842,3.06226468)],
		"YOSE":[Vector3(-671.9225,-984.2435,2.19304566)]
	}
	for rim:Vector3 in tight[code]:
		var p:=Vector2(rim.x,rim.y)
		var best:=.0
		for turn in [-1.,1.]:
			for drive_ in [-1.,1.]:
				r.place(p,rim.z,true)
				for j in 120:
					r.advance(1./30.,Vector2(turn if j<45 else .0,drive_),true,false,r.heading)
					best=maxf(best,r.pos.distance_to(p))
		check(best>2.,"steer clear of a corner at "+str(p))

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
		pad_drive()
		explore_boost()
		driver_orbit()
		drive()
		cameras()
		navigation()
		flight()
		retreat()
		limits()
		check(g.missing==0,"no missing tiles during drive or orbit")
		key(v,KEY_BACKSPACE)
		await scene_changed
		check(not get_meta("explore"),"back at desk")
		# The park menu can also begin on a named branch or on the map.
		desk=current_scene.get_child(0)
		key(desk,KEY_E)
		var choices:Dictionary=desk.VisitorField.BEARINGS[code]
		check(desk.COVER[desk._focus]==code and desk._entry_title()=="","start at original entrance")
		for place:String in choices:
			key(desk,KEY_BRACKETRIGHT)
			check(desk._entry_title()==place,"entry available "+place)
		key(desk,KEY_BRACKETRIGHT)
		check(desk._entry_title()=="","wrap location choices")
		key(desk,KEY_BRACKETRIGHT)
		var dest:String=desk._entry_title()
		if code=="YOSE":key(desk,KEY_DOWN)
		key(desk,KEY_M if code=="OLYM" else KEY_ENTER)
		await scene_changed
		v=current_scene.visit
		v.set_process(false)
		g=v.trail.ground
		check(v.roaming and v.has_kart==(code!="YOSE"),"start mode")
		check(v.mode_map==(code=="OLYM"),"optional start on map")
		if v.mode_map:key(v,KEY_M)
		check(v.here().distance_to(g.field.labels[dest])<.01 and v.previous.is_empty(),"direct start "+dest)
		check(not has_meta("start_here") and not has_meta("choose_on_map"),"consume entry choice")
		key(v,KEY_BACKSPACE)
		await scene_changed
	print("Free roam • ",checks," checks • ",failed," failures")
	quit(int(failed>0))

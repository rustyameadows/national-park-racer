extends RefCounted
## Field radio, badge book and map annotations. The ordinary pin, lookouts,
## driver controls and camera state stay with the parent field journal.
const Finds=preload("lost_found.gd")
const Drivers=preload("res://trail_racers.gd")
const Rover=preload("rover.gd")
const Art=preload("field_patches.gd")
const INK:=Color("102f36")
const NIGHT:=Color("0b292ef7")
const GOLD:=Color("ffbd48")
const PAPER:=Color("fff3d6")
const SAGE:=Color("a7dfc7")
const TEAL:=Color("1b4949")
const RED:=Color("f6703e")
const TAB:=Rect2(875,44,201,43)
const ROUTE:=Rect2(687,549,237,51)
const NEAR:=Rect2(935,549,292,51)
const SOUND:=Rect2(1036,620,191,46)
const RADIO:=Rect2(28,86,276,55)
var u:Control
var f:Finds
var v:Node
var art:=Art.new()
var opened:=false
var selected:=0
var card:=RADIO

func setup(journal:Control)->void:
	u=journal
	v=u.v
	f=v.finds
	art.u=u

func touch()->bool:
	return v.get_tree().get_meta("touch",false)

func _row(i:int)->Rect2:
	return Rect2(687,154.+i*74.,540,66)

func _name(i:int)->String:
	return "Ranger station" if i==Finds.DESK else f.jobs[i][1]

func _destination(i:int)->String:
	return "Ranger station" if i==Finds.DESK else f.jobs[i][2]

func _index(p:Vector2)->int:
	for i in 4:
		if _row(i).has_point(p):return i
		if i<u.pins.size() and u.ATLAS.has_point(u.pins[i]) and u.pins[i].distance_squared_to(p)<18.*18.:return i
	return -1

func hit(p:Vector2)->int:
	if not v.mode_map:
		if v.roaming and not v.survey and card.has_point(p):return KEY_L
		return KEY_NONE
	if TAB.has_point(p):return KEY_L
	if not opened:return KEY_NONE
	if SOUND.has_point(p):return KEY_K
	if ROUTE.has_point(p):return KEY_ENTER
	if NEAR.has_point(p):return KEY_I
	var i:=_index(p)
	if i>=0:return KEY_6+i
	return KEY_NONE

func toggle()->void:
	if not v.mode_map:
		v.toggle_map()
		opened=false
	opened=not opened
	selected=f.target
	u.open_map()
	v.time_left=.0

func _track(near:bool)->void:
	if f.done==Finds.ALL and not near:
		f.again()
		selected=f.target
		v.time_left=.0
		u.open_map()
		return
	var i:=selected if f.available(selected) else Finds.DESK
	if near:
		var start:Vector2=f.approaches[i]
		if not v.travel_to(start):return
		# Travel to a clear approach, facing the destination. Finish the
		# last few metres on foot or wheels. A jump itself never scores.
		var heading:=Rover.angle(f.position_list[i]-v.here())
		v.rover.heading=heading
		v.rig.reset(heading,v.has_kart)
		v.time_left=.0
		v.view(.0)
	else:
		v._set_map(false)
		if not v.roaming:v.take_over()
	f.choose(i)

func act(key:Key)->bool:
	if key==KEY_L:
		if v.roaming or v.mode_map:toggle()
		return true
	if not v.mode_map or not opened:return false
	match key:
		KEY_Q,KEY_A,KEY_W,KEY_LEFT,KEY_UP:
			selected=posmod(selected-1,4)
			u.pad_target=false
		KEY_E,KEY_D,KEY_S,KEY_RIGHT,KEY_DOWN:
			selected=posmod(selected+1,4)
			u.pad_target=false
		KEY_6,KEY_7,KEY_8,KEY_9:
			selected=key-KEY_6
			u.pad_target=false
		KEY_I,KEY_X:_track(true)
		KEY_ENTER,KEY_SPACE:
			if u.pad_target and _index(u.pointer)!=-1:
				selected=_index(u.pointer)
				u.pad_target=false
			else:_track(false)
		KEY_K,KEY_G:f.toggle_radio()
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5:pass
		_:return false
	return true

func select_at(p:Vector2,travel:bool)->void:
	var i:=_index(p)
	if i<0:return
	selected=i
	if travel:_track(true)

func _marker(p:Vector2,i:int,big:bool,hot:bool)->void:
	var desk:=i==Finds.DESK
	var ring:=16. if big else 8. if desk else 6.5
	var color:=GOLD if hot or not desk else SAGE
	if hot:u.draw_circle(p,ring+3.,PAPER,true,-1.,true)
	u.draw_circle(p,ring+1.5,INK,true,-1.,true)
	u.draw_circle(p,ring,color,true,-1.,true)
	var kind:String="station" if desk else f.jobs[i][0] if big else "star"
	if not desk and not f.available(i):kind="check" if f.done&(1<<i) else "pack"
	art.icon(kind,p,ring*.923,INK,color)

func markers(panel:Rect2,start:Vector2,pixels:float,big:bool)->void:
	if not big and (not f.guiding() or v.survey):return
	var near:Vector2=v.here()
	for j in 4:
		# Pick the tracked marker last so its ring gets the top layer.
		var i:=posmod(j+1+(selected if big else f.target),4)
		if i!=Finds.DESK and not f.available(i) and not big:continue
		var p:=start+f.position_list[i]*pixels
		var hot:=selected==i if big else f.target==i
		if big:
			if not panel.has_point(p):continue
			var place:Vector2=u.pins[i]
			u.draw_line(p,place,INK,3.,true)
			u.draw_line(p,place,PAPER,1.3,true)
			u.draw_circle(p,2.,INK)
			_marker(place,i,true,hot)
		elif panel.grow(-8.).has_point(p):
			_marker(p,i,false,hot)
		elif hot and not v.pin.is_finite() and f.done!=Finds.ALL:
			var dir:Vector2=(f.position_list[i]-near).normalized()
			var c:=start+near*pixels
			for k in 62:
				if not panel.grow(-10.).has_point(c+dir*3.):break
				c+=dir*3.
			_marker(c,i,false,true)

func tab(pad:bool)->void:
	u.button(TAB,"Lookouts" if opened else "Lost & Found","→" if pad else "L",not opened)

func journal(pad:bool)->void:
	u.words(v.park.park.to_upper(),687,63,17,GOLD,false,0,180.)
	tab(pad)
	u.button(u.CLOSE,"Back","B" if pad else "M")
	u.words("Lost & Found",685,109,38,PAPER,true,0,320.)
	u.words("%d / 3 returned"%f.count(f.done),1227,103,19,GOLD,false,2,196.)
	var caption:="Select a report     /     Q  E    Change selection"
	if touch():caption="Tap an item or the ranger station."
	elif pad:caption="LB / RB    Choose a report      ·      D-pad right    Lookouts"
	u.words(caption,687,136,16,SAGE,false,0,540.)
	for i in 4:
		var b:=_row(i)
		var active:=selected==i
		var window:=i==Finds.DESK
		var finished:=bool(f.done&(1<<i))
		var held:=bool(f.bag&(1<<i))
		var c:=b.get_center()
		var hot:=_index(u.pointer)==i
		if hot and not active:u.box(b.grow(2.),GOLD,13)
		u.box(b,PAPER if active else TEAL,11)
		var ink:=INK if active else PAPER
		var detail:=Color("306259") if active else SAGE
		var side:=Vector2(724,c.y)
		if not window and f.patches&(1<<i):
			art.patch(side,26.,f.code,i)
		else:
			u.draw_circle(side,23.,INK,true,-1.,true)
			art.icon("station" if window else f.jobs[i][0],side,19.,GOLD,INK)
		u.words(_name(i),762,c.y-1,21,ink,true,0,240.)
		var place:String="Game outpost  ·  "+f.POSTS[f.code][2]+" design" if window else _destination(i)
		u.words(place,762,c.y+20,15,detail,false,0,312.)
		var tag:="Return here" if window and f.bag else "Window" if window else "Returned" if finished else "In your bag" if held else "Missing"
		var tone:=SAGE if finished or (window and not f.bag) else GOLD if held or window else Color("ffc28b")
		u.box(Rect2(1095,c.y-23,118,25),tone,13)
		u.words(tag,1154,c.y-5,15,INK,false,1,109.)
		var dist:float=f.position_list[i].distance_to(v.here())
		u.words(f.jobs[i][5] if finished else "%d m"%roundi(dist),1205,c.y+20,15,detail,false,2,137.)
	var information:="Bring your finds to the glowing ring at the window."
	var detail:="There’s a patch for every item you return."
	var can_pick:=f.available(selected)
	if selected!=Finds.DESK:
		if can_pick:
			information=f.jobs[selected][3]
			detail="Drive or walk through the gold ring to pick it up."
		elif f.bag&(1<<selected):
			information="The "+_name(selected).to_lower()+" is in your bag."
			detail="Bring it to the gold ring by the ranger station."
		else:
			information=f.jobs[selected][4]
			detail=f.jobs[selected][5]+" patch earned. See the item on the shelf."
	elif not f.bag:information="Look for a red pennant above the return window."
	if f.done==Finds.ALL:
		if selected==Finds.DESK:information="All three belongings made it back!"
		detail="Try another round any time. Your patches stay with you."
	u.words(information,688,484,20,PAPER,true,0,536.)
	u.words(detail,688,514,17,SAGE,false,0,538.)
	if v.time_left>.0:u.draw_string_hint(v.notice,Vector2(955,512),535.)
	var track:="Show the way" if can_pick else "Track station"
	if f.done==Finds.ALL:track="Play again"
	u.button(ROUTE,track,"A" if pad else "Enter",true)
	u.button(NEAR,"Start nearby" if can_pick else "Start near station","X" if pad else "I")
	u.button(SOUND,"Radio off" if f.quiet else "Radio on","Y" if pad else "K")
	u.words("Start nearby leaves a short walk or drive.",688,640,16,PAPER,false,0,333.)
	var save_line:="Session only  ·  Saving unavailable" if not f.saved else "Saved on this device" if f.ever_saved else "Progress saves on this device"
	u.words(save_line,688,663,15,SAGE if f.saved else GOLD,false,0,333.)

func _wrap(message:String,x:float,y:float,w:float,size:int,color:Color)->void:
	var l:=""
	var n:=0
	for word:String in message.split(" "):
		var line:=word if l.is_empty() else l+" "+word
		if u.BLACK.get_string_size(line,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x>w:
			u.words(l,x,y+n*(size+4),size,color,false,0,w)
			n+=1
			l=word
		else:l=line
	u.words(l,x,y+n*(size+4),size,color,false,0,w)

func _tag()->void:
	var i:=f.focus
	if i<0:return
	var d:float=f.position_list[i].distance_to(v.here())
	var desk:=i==Finds.DESK
	var world:Vector3=f.lights[i].global_position+Vector3.UP*v.trail.scale_m*(3.47 if desk else 1.307)
	if v.camera.is_position_behind(world):return
	# Project to the 3D viewport, then into the HUD's 1280 x 720 space.
	# In WebGL the shared lens can be smaller than the drawing buffer.
	var frame:Vector2=v.camera.get_viewport().get_visible_rect().size
	var tip:Vector2=u.convert(v.camera.unproject_position(world)*u.size/frame)
	if tip.y<147. or tip.y>551. or tip.x<94. or tip.x>1186.:return
	if tip.x<394. and tip.y<320.:return
	if d<3.26:return
	# In a shallow chase view a full text label can hide the return sign.
	# Let the beacon and a small bouncing gold pointer do that work.
	if not desk and d<15.:
		var q:=tip+Vector2(.0,-3.+3.3*sin(f.clock*3.63))
		var line:=PackedVector2Array([q+Vector2(-10.,-7.),q+Vector2(.0,1.),q+Vector2(10.,-7.)])
		u.draw_polyline(line,INK,8.,true)
		u.draw_polyline(line,GOLD,4.5,true)
		return
	var instruction:="Return here" if desk else _name(i)
	if desk and d>16.:instruction="Ranger station"
	var w:=minf(170.,u.BLACK.get_string_size(instruction,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+31.)
	var y:=tip.y-18.+2.7*sin(f.clock*3.5)
	if y<146.:return
	var p:=Vector2(tip.x,y)
	u.box(Rect2(p-Vector2(w*.5,16.),Vector2(w,32)),NIGHT,16)
	u.words(instruction,p.x,p.y+5.5,16,GOLD,false,1,w-14.)
	u.draw_colored_polygon(PackedVector2Array([p+Vector2(-7.,18.),p+Vector2(7.,18.),p+Vector2(.0,25.)]),GOLD)

func radio(pad:bool)->void:
	var win:=f.event==Finds.RETURNED and f.banner>.0
	var packed:=f.event==Finds.FOUND and f.banner>.0
	var expanded:=win or packed or f.banner>.0
	var full:=f.done==Finds.ALL
	var target:=f.target
	var d:Vector2=f.position_list[target]-v.here()
	var arrow:=angle_difference(Rover.angle(Rover.flat(-v.camera.basis.z)),Rover.angle(d))
	var heading:="Ranger radio"
	var title:=_name(target)
	var teach:=false
	var message:=""
	if win:
		heading="All three returned!" if full else "Thanks, %s!"%Drivers.NAMES[v.host.driver]
		if f.count(f.delivery)==1:
			for i in 3:
				if f.delivery&(1<<i):
					title=f.jobs[i][5]+" patch"
					message=f.jobs[i][4]
		else:
			title="%d patches earned"%f.count(f.delivery)
			message="They’re back on the shelf. Thanks for helping!"
	elif not f.guiding() and not expanded and not full:
		heading="Radio off"
	elif packed or (f.bag and target==Finds.DESK):
		title=("%s found!"%_name(f.last_pick) if f.last_pick>=0 else "In your bag") if f.count(f.bag)==1 else "%d things found!"%f.count(f.bag)
		message="Bring your finds to the ring by the ranger window."
	elif full:
		heading="All three returned!"
	elif target==Finds.DESK:
		message="Watch for the red pennant at the ranger station."
	else:
		title+=" missing"
		message=f.jobs[target][3]
		teach=d.length()<16.
	card=Rect2(RADIO.position,Vector2(276.,210. if win else 158. if expanded else 53.))
	if teach:card.size.y+=23.
	var hot:=card.has_point(u.pointer)
	if hot:u.box(card.grow(2.),GOLD,17)
	u.box(card,NIGHT,15)
	var c:=card.position+Vector2(29.,26.)
	var tint:=GOLD if not f.quiet else SAGE
	u.draw_circle(c,18.5,tint,true,-1.,true)
	var carrying:=f.bag!=0 and not expanded
	art.icon("check" if win else "pack" if carrying else "radio",c,15.,INK,tint)
	if carrying:
		var bubble:=c+Vector2(13.,11.)
		u.draw_circle(bubble,10.,INK,true,-1.,true)
		u.draw_circle(bubble,8.5,PAPER,true,-1.,true)
		u.words(str(f.count(f.bag)),bubble.x,bubble.y+4.,12,INK,false,1)
	if expanded or not f.guiding() or full:
		u.words(heading,84,118,19,PAPER,true,0,162.)
		if not full and not win:
			for j in 3:
				var tick:=Vector2(213.+j*14.,111.)
				u.draw_circle(tick,4.8,GOLD if f.done&(1<<j) else SAGE if f.bag&(1<<j) else Color("43706b"),true,-1.,true)
	else:
		u._arrow(Vector2(94,112),arrow,10.,GOLD)
		u.words("%s   %d m"%[_name(target),roundi(d.length())],111,118,17,PAPER,true,0,142.)
	if touch():
		u._arrow(Vector2(280,112),PI*.5,8.,SAGE)
	else:
		u.box(Rect2(265,100,26,24),TEAL,6)
		u.words("LB" if pad else "L",278,117,14,PAPER,false,1)
	if expanded:
		if win:
			var step:=74.
			var x:=166.-step*.5*(f.count(f.delivery)-1)
			var t:=clampf(f.elapsed/.47,.0,1.)
			var size:=31.*(.42+.58*ease(t,.33)+.15*sin(t*PI))
			for i in 3:
				if (f.delivery&(1<<i))==0:continue
				art.patch(Vector2(x,170.),size,f.code,i)
				x+=step
			u.words(title,166,225,21,GOLD,true,1,250.)
			_wrap(message,45,249,244.,16,PAPER)
			u.words("%d / 3 returned"%f.count(f.done),165,285,14,SAGE,false,1)
		else:
			u.words(title,45,151,22,GOLD,true,0,243.)
			_wrap(message,45,174,244.,16,PAPER)
			if teach:
				u.words("Drive through the glow." if v.has_kart else "Walk through the glow.",45,220,16,GOLD,false,0,244.)
			var y:=card.end.y-24.
			u._arrow(Vector2(56,y),arrow,10.,GOLD)
			u.words("%s    %d m"%[_name(target),roundi(d.length())],75,y+6,16,SAGE,false,0,207.)
	if f.guiding():_tag()

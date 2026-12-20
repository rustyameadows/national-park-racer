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

var rows:=PackedInt32Array()

func _row(i:int)->Rect2:
	return Rect2(687,214.+i*64.,540,57)

func _name(i:int)->String:
	if i==Finds.DESK:return "Ranger station"
	return Finds.Book.TITLES[f.kinds[i]] if i>=0 else "Lost & Found"

func _place(i:int)->String:
	if i==Finds.DESK:return "Game outpost  ·  "+Finds.POSTS[f.code][2]+" design"
	var title:String=f.sites[i][0]
	match f.sites[i][1]:
		"loop":return "Loop  ·  "+title
		"clearing":return "Off the trail"
		"path":return "Beside a trail"
		_:return title if not title.is_empty() else "Along a park road"

func map_point(row:int)->Vector2:
	var i:=rows[row]
	return f.point(i) if i!=Finds.NONE else Vector2(-100000.,-100000.)

func _index(p:Vector2)->int:
	for i in 4:
		if rows[i]==Finds.NONE:continue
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
	if opened:
		rows=f.suggestions(v.here())
		selected=rows.find(f.route()) if f.route()!=Finds.NONE else 0
		if selected<0 or rows[selected]==Finds.NONE:selected=3
	u.open_map()
	v.time_left=.0

func _track(near:bool)->void:
	var i:=rows[selected]
	if i==Finds.NONE:return
	if near:
		if not v.travel_to(f.approach(i)):return
		# Travel to a clear approach, facing the destination. Finish the
		# last few metres on foot or wheels. A jump itself never scores.
		var heading:=Rover.angle(f.point(i)-v.here())
		v.rover.heading=heading
		v.rig.reset(heading,v.has_kart)
		v.time_left=.0
		v.view(.0)
	else:
		v._set_map(false)
		if not v.roaming:v.take_over()
		if f.route()==i:i=Finds.NONE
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
	var bonus:=not desk and f.kinds[i]==f.book.request() and not f.book.requested()
	var ring:=16. if big else 8. if desk else 6.5
	var color:=SAGE if bonus or desk else GOLD
	if hot:u.draw_circle(p,ring+3.,PAPER,true,-1.,true)
	u.draw_circle(p,ring+1.5,INK,true,-1.,true)
	u.draw_circle(p,ring,color,true,-1.,true)
	var kind:String="station" if desk else Finds.Book.KINDS[f.kinds[i]] if big else "star"
	art.icon(kind,p,ring*.923,INK,color)

func markers(panel:Rect2,start:Vector2,pixels:float,big:bool)->void:
	if big:
		for j in 4:
			var r:=posmod(j+1+selected,4)
			if rows[r]==Finds.NONE:continue
			var p:=start+map_point(r)*pixels
			if not panel.has_point(p):continue
			var place:Vector2=u.pins[r]
			u.draw_line(p,place,INK,3.,true)
			u.draw_line(p,place,PAPER,1.3,true)
			u.draw_circle(p,2.,INK)
			_marker(place,rows[r],true,r==selected)
		return
	if v.survey:return
	var goal:=f.route()
	var inset:=panel.grow(-9.)
	# Only glints in the caller's immediate neighbourhood are revealed.
	if not f.book.quiet:
		for i in f.nearby:
			if i==goal:continue
			var pt:=start+f.point(i)*pixels
			if inset.has_point(pt):_marker(pt,i,false,false)
	if goal==Finds.NONE:return
	var end:=start+f.point(goal)*pixels
	if inset.has_point(end):_marker(end,goal,false,true)
	elif not v.pin.is_finite():
		var here:Vector2=v.here()
		var dir:=here.direction_to(f.point(goal))
		var c:=start+here*pixels
		for k in 62:
			if not inset.has_point(c+dir*3.):break
			c+=dir*3.
		_marker(c,goal,false,true)

func tab(pad:bool)->void:
	u.button(TAB,"Lookouts" if opened else "Lost & Found","→" if pad else "L",not opened)

func _inventory()->void:
	var book:=f.book
	u.box(Rect2(687,123,540,55),INK,12)
	if not book.bag:
		art.icon("pack",Vector2(715,150),20.,GOLD,INK)
		u.words("Pick up any glowing item. Return as many as you like.",746,156,17,PAPER,false,0,462.)
		return
	u.words("%d in bag"%book.bag,704,157,21,PAPER,true,0,98.)
	var x:=825.
	for i in book.pockets.size():
		if book.pockets[i]==0:continue
		var tint:=SAGE if book.request()==i else GOLD
		art.icon(book.KINDS[i],Vector2(x,144),17.,tint,INK)
		u.words(str(book.pockets[i]),x,171,13,PAPER,false,1,29.)
		x+=33.

func _progress()->void:
	var b:=f.book
	var x:=690.
	for j in 3:
		if not b.awards[j]:continue
		art.patch(Vector2(x+23,502),23.,f.code,j)
		if b.awards[j]>1:
			u.box(Rect2(x+25,508,28,17),INK,8)
			u.words("×%d"%b.awards[j],x+39,521,12,PAPER,false,1,26.)
		x+=56.
	var stamps:="1 stamp" if b.stamps()==1 else "%d stamps"%b.stamps()
	var more:="1 stamp" if b.next_patch()==1 else "%d stamps"%b.next_patch()
	var label:="First patch on your first return" if not b.returned else stamps+"   ·   Next patch in "+more
	u.words(label,x,500,19,PAPER,true,0,1224.-x)
	var note:="One stamp per item. A ranger request adds one extra."
	if b.requested():note="Bonus in your bag!  ·  "+b.TITLES[b.request()]+"   +1 stamp"
	u.words(note,x,523,16,SAGE,false,0,1224.-x)

func journal(pad:bool)->void:
	u.words(v.park.park.to_upper(),687,63,17,GOLD,false,0,180.)
	tab(pad)
	u.button(u.CLOSE,"Back","B" if pad else "M")
	u.words("Lost & Found",685,109,38,PAPER,true,0,305.)
	var b:=f.book
	var summary:="%d returned"%b.returned
	if b.best>1:summary+="    ·    Best haul  %d"%b.best
	u.words(summary,1226,103,18,GOLD,false,2,235.)
	_inventory()
	var caption:="Q / E    Choose a hint     ·     More finds as you roam"
	if touch():caption="Tap a hint. There’s more to find as you roam."
	elif pad:caption="LB / RB    Choose a hint     ·     More finds as you roam"
	u.words(caption,688,202,16,SAGE,false,0,530.)
	for j in 4:
		var i:=rows[j]
		if i==Finds.NONE:continue
		var rect:=_row(j)
		var active:=selected==j
		var station:=i==Finds.DESK
		var bonus:=not station and f.kinds[i]==b.request() and not b.requested()
		var c:=rect.get_center()
		if _index(u.pointer)==j and not active:u.box(rect.grow(2.),GOLD,13)
		u.box(rect,PAPER if active else TEAL,11)
		var ink:=INK if active else PAPER
		var detail:=Color("306259") if active else SAGE
		var side:=Vector2(722,c.y)
		u.draw_circle(side,22.,INK,true,-1.,true)
		art.icon("station" if station else b.KINDS[f.kinds[i]],side,18.,SAGE if bonus else GOLD,INK)
		u.words(_name(i),759,c.y,21,ink,true,0,242.)
		u.words(_place(i),759,c.y+19,15,detail,false,0,300.)
		var tag:="Ranger request" if bonus else "Hint"
		if station:tag="Return %d"%b.bag if b.bag else "Window"
		if f.target==i:tag="Tracking"
		u.box(Rect2(1064,c.y-21,149,23),SAGE if bonus or (station and not b.bag) else GOLD if station or f.target==i else Color("ffcf94"),12)
		u.words(tag,1138,c.y-4,15,INK,false,1,140.)
		var dist:float=f.point(i).distance_to(v.here())
		u.words("%d m"%roundi(dist),1205,c.y+20,15,detail,false,2,133.)
	_progress()
	if v.time_left>.0:u.draw_string_hint(v.notice,Vector2(955,512),535.)
	var station:=selected==3
	var route:="Track station" if station else "Show the way"
	if f.route()==rows[selected]:route="Hide directions"
	u.button(ROUTE,route,"A" if pad else "Enter",true)
	u.button(NEAR,"Start near station" if station else "Start nearby","X" if pad else "I")
	u.button(SOUND,"Radio off" if b.quiet else "Radio on","Y" if pad else "K")
	u.words("Start nearby leaves a short walk or drive.",688,640,16,PAPER,false,0,333.)
	var save_line:="Session only  ·  Saving unavailable" if not b.saved else "Saved on this device" if b.ever_saved else "Progress saves on this device"
	u.words(save_line,688,663,15,SAGE if b.saved else GOLD,false,0,333.)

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

var _checked:=Finds.NONE
var _check_again:=.0
var _unblocked:=true

func _visible_label(i:int)->bool:
	# The model uses the depth buffer. A HUD label needs its own check,
	# including the station wall when looking out through the window.
	if _checked!=i or f.clock>=_check_again:
		_checked=i
		_check_again=f.clock+.11
		var eye:Vector3=v.camera.global_position/v.trail.scale_m
		var dest:Vector3=f.focus_origin/v.trail.scale_m+Vector3.UP*.76
		var d:=eye.distance_to(dest)
		_unblocked=v.trail.ground.clear_arm(eye,eye.direction_to(dest),d)>=d-.08
	return _unblocked

func _tag()->void:
	var i:=f.focus
	if i==Finds.NONE or (f.event==Finds.RETURNED and f.banner>.0):return
	var d:float=f.point(i).distance_to(v.here())
	var desk:=i==Finds.DESK
	var world:Vector3=f.focus_origin+Vector3.UP*v.trail.scale_m*(3.47 if desk else 1.307)
	if v.camera.is_position_behind(world):return
	# Project to the 3D viewport, then into the HUD's 1280 x 720 space.
	# In WebGL the shared lens can be smaller than the drawing buffer.
	var frame:Vector2=v.camera.get_viewport().get_visible_rect().size
	var tip:Vector2=u.convert(v.camera.unproject_position(world)*u.size/frame)
	if tip.y<147. or tip.y>551. or tip.x<94. or tip.x>1186.:return
	if tip.x<394. and tip.y<320.:return
	if d<3.26 or not _visible_label(i):return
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

func _bearing(i:int,x:float,y:float,w:float)->void:
	var d:Vector2=f.point(i)-v.here()
	var arrow:=angle_difference(Rover.angle(Rover.flat(-v.camera.basis.z)),Rover.angle(d))
	u._arrow(Vector2(x,y),arrow,10.,GOLD)
	var label:="Station" if i==Finds.DESK else _name(i)
	u.words("%s   %d m"%[label,roundi(d.length())],x+18.,y+6,16,SAGE,false,0,w-20.)

func _thanks()->void:
	var receipt:=f.delivery
	var b:=f.book
	var patch:int=receipt.patch
	var t:=clampf(f.elapsed/.47,.0,1.)
	var size:=30.*(.42+.58*ease(t,.33)+.15*sin(t*PI))
	var p:=Vector2(166.,169.)
	var title:=""
	var message:=""
	if patch>=0:
		var count:int=receipt.designs.size()
		for j in count:
			var pos:=p+Vector2((j-(count-1)*.5)*69.,.0)
			art.patch(pos,size,f.code,receipt.designs[j])
		title=b.PATCH_NAMES[f.code][patch]+" patch"
		if receipt.earned>1:title="%d patches earned"%receipt.earned
		elif b.awards[patch]>1:title+="   ×%d"%b.awards[patch]
	else:
		u.draw_circle(p,size,GOLD,true,-1.,true)
		art.icon(b.KINDS[receipt.kind],p,size*.85,INK,GOLD)
		title="Back on the shelf!"
	if receipt.count==1:message=b.STORIES[receipt.kind][b.returned%2]
	else:message="%d finds returned in one trip!"%receipt.count
	u.words(title,166,225,21,GOLD,true,1,250.)
	_wrap(message,45,249,244.,16,PAPER)
	var label:="+%d stamp%s"%[receipt.stamps,"" if receipt.stamps==1 else "s"]
	if receipt.bonus:label+="   ·   Request filled"
	else:label+="   ·   %d returned"%b.returned
	u.words(label,166,288,15,SAGE,false,1,247.)

func radio(pad:bool)->void:
	var b:=f.book
	var expanded:=f.banner>.0
	var win:=f.event==Finds.RETURNED and expanded
	var packed:=f.event==Finds.FOUND and expanded
	var target:=f.route()
	var guiding:=target!=Finds.NONE
	var quick:=expanded and f.quick_note()
	card=Rect2(RADIO.position,Vector2(276.,218. if win else 72. if quick else 153. if expanded else 53.))
	if card.has_point(u.pointer):u.box(card.grow(2.),GOLD,17)
	u.box(card,NIGHT,15)
	var c:=card.position+Vector2(29.,26.)
	var tint:=SAGE if b.quiet or (expanded and (f.tip>=0 or (packed and f.picked_request))) else GOLD
	u.draw_circle(c,18.5,tint,true,-1.,true)
	var kind:String="check" if win else b.KINDS[f.last_pick] if packed else "pack" if b.bag else "radio"
	art.icon(kind,c,15.,INK,tint)
	if touch():
		u._arrow(Vector2(280,112),PI*.5,8.,SAGE)
	else:
		u.box(Rect2(236 if pad else 265,100,55 if pad else 26,24),TEAL,6)
		u.words("Hold ↓" if pad else "L",263 if pad else 278,117,14,PAPER,false,1)
	if win:
		u.words("Thanks, %s!"%Drivers.NAMES[v.host.driver],84,118,19,PAPER,true,0,148. if pad else 171.)
		_thanks()
	elif quick:
		u.words(b.TITLES[f.last_pick]+"   +1",84,118,19,PAPER,true,0,148. if pad else 171.)
		var more:="   ·   Ranger request" if f.picked_request else "   ·   Keep exploring" if b.bag==1 else ""
		u.words("%d in bag"%b.bag+more,84,142,16,tint,false,0,206.)
	elif expanded:
		var head:="Lost & Found"
		var title:="See a glow?"
		var note:="Drive or walk through it. Take a whole bag to the ranger."
		var foot:String="Bonus stamp  ·  "+b.TITLES[b.request()]
		if packed:
			head="%d in your bag"%b.bag
			title=b.TITLES[f.last_pick]+" found!"
			note="Keep exploring or drop everything off at the window."
			if f.picked_request:note="Extra stamp! Keep exploring or return your bag."
		elif f.tip>=0:
			head="Ranger radio"
			title=b.TITLES[b.request()]+" nearby"
			note="A visitor lost one around here. Bring it in for a bonus stamp."
			foot="Look for the mint glow."
			guiding=false
		elif guiding:
			title=_name(target)
			if target==Finds.DESK:
				note="Bring your finds to the glowing ring at the ranger window." if b.bag else "Look for the red pennant over the window."
			else:
				note=_place(target)
				head="Ranger request" if f.kinds[target]==b.request() and not b.requested() else "On the lookout"
		elif b.returned:
			title="More to find"
			note="Look for new glows along trails and out in the open."
		u.words(head,84,118,19,PAPER,true,0,148. if pad else 171.)
		u.words(title,45,151,22,GOLD,true,0,243.)
		_wrap(note,45,174,244.,16,PAPER)
		if guiding:_bearing(target,56.,216.,226.)
		else:u.words(foot,45,222,16,SAGE,false,0,244.)
	elif b.bag and not guiding:
		u.words("%d in bag"%b.bag,84,118,19,PAPER,true,0,158.)
	elif guiding:
		if b.bag:
			u.words(str(b.bag),93,118,18,PAPER,false,1,27.)
			_bearing(target,121.,112.,140.)
		else:_bearing(target,96.,112.,161.)
	else:
		u.words("Radio off" if b.quiet else "Lost & Found",84,118,18,PAPER,true,0,120.)
		if b.returned:
			art.icon("check",Vector2(218,112),9.,SAGE,NIGHT)
			u.words(str(b.returned),243,117,15,SAGE,false,1,29.)
	if not b.quiet or guiding:_tag()

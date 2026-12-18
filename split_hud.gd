extends "res://hud.gd"
## One legible route at the seam, two independent sets of instruments.
const Race:=preload("race.gd")
const Cast:=preload("trail_racers.gd")
const TINT:=[Color("ffbf48"),Color("82edd6")]
const PLATE:=Color("0a292cee")
const FAINT:=Color("486060")
const PLACE:=["","1st","2nd","3rd","4th","5th","6th","7th","8th","9th","10th","11th","12th"]

func hit_map(at:Vector2)->bool:
	var screen:=get_viewport_rect().size
	var ratio:=minf(screen.x/1280.,screen.y/720.)
	if ratio<=.0 or world.race.finished():return false
	var local:=(at-screen*.5)/ratio+Vector2(640.,360.)
	return Rect2(552.,584.,176.,136.).has_point(local)

func _route(r:Race,big:bool)->void:
	var scale_map:=2.94 if big else .79
	var center:=Vector2(640.,353. if big else 647.)
	var shift:=center-map_mid*scale_map
	var points:=PackedVector2Array()
	for v in line:points.append(v*scale_map+shift)
	draw_polyline(points,PLATE,9. if big else 7.,true)
	draw_polyline(points,PAPER,4. if big else 2.6,true)
	if world.code=="JOTR":
		for b in [1,2]:
			var cut:=PackedVector2Array()
			var path:PackedFloat32Array=r.route.paths[b]
			for j in range(0,path.size(),48):cut.append(_dot(path[j],b)*scale_map+shift)
			draw_polyline(cut,Color("ef8551"),2.1,true)
	var start:=points[0]
	draw_line(start-Vector2(6.,0.),start+Vector2(6.,0.),PAPER,5.)
	for i in r.DRIVERS:
		if r.player(i) or is_finite(r.finish_at[i]):continue
		var pos:=_dot(r.meters[i],r.branch[i])*scale_map+shift
		draw_circle(pos,4.5 if big else 3.4,PLATE,true,-1.,true)
		draw_circle(pos,2.6 if big else 1.75,PAPER,true,-1.,true)
	var p1:=_dot(r.meters[0],r.branch[0])*scale_map+shift
	var j:=r.partner.slot
	var p2:=_dot(r.meters[j],r.branch[j])*scale_map+shift
	var rad:=13. if big else 7.2
	var offset:=maxf(.0,rad-p1.distance_to(p2)*.5)
	for n in 2:
		var p:=p2+Vector2.RIGHT*offset if n else p1-Vector2.RIGHT*offset
		draw_circle(p,rad+2.,PLATE,true,-1.,true)
		draw_circle(p,rad,TINT[n],true,-1.,true)
		if big:_label(str(n+1),p.x,p.y+6.,17,PLATE,true,1)
		else:draw_circle(p,2.4,PLATE,true,-1.,true)

func _instruments(r:Race,seat:Race.Seat,x:float,tint:Color)->void:
	var i:=seat.slot
	var kit:=r.items
	var box:=r.gears[i]
	var v:=roundi(absf(r.speed[i])*3.6/r.route.scale_m)
	var on:=kit.boosts_enabled
	var y:=603. if on else 645.
	var speed:=str(v)
	_label(speed,x,y,45,PAPER,true,0,6)
	_label("km/h",x+FAST.get_string_size(speed,HORIZONTAL_ALIGNMENT_LEFT,-1,45).x+6.,y-1.,16,PAPER,true,0,4)
	_tag(x+2.,y+9.,181.,23.,PLATE,2.)
	_label("REV" if r.speed[i]<-.05 else "GEAR %d"%(box.gear+1),x+10.,y+26.,14,PAPER,true)
	var revs:=box.revs(r.speed[i],box.TOP*r.tune(i).x)
	for k in 5:
		var px:=x+75.+20.*k
		_tag(px,y+17.,16.,7.,FAINT,1.)
		if k<=box.gear and r.speed[i]>=0.:
			_tag(px,y+17.,16.*(1. if k<box.gear else .15+.85*revs),7.,tint,1.)
	if not on:return
	_tag(x+2.,y+35.,181.,53.,PLATE,3.)
	var active:=kit.boost_until[i]>r.time
	var drift:=kit.drift_work[i]>.0
	var level:=kit.drift_level[i]
	var text:="BOOST"
	var color:=tint
	if active:text="BOOSTING"
	elif drift:
		color=DRIFT_COLORS[mini(level,2)]
		text="DRIFT"
	elif kit.kick_until[i]>r.time:text="KICK  +%d"%kit.kick_level[i]
	elif kit.drafting[i]:text="DRAFT"
	elif kit.chasing[i]:text="CATCH UP"
	_label(text,x+11.,y+55.,15,color,true)
	if drift:
		for k in 3:
			var start:=.0 if not k else float(kit.DRIFT_COST[k-1])
			var fill:=clampf(inverse_lerp(start,kit.DRIFT_COST[k],kit.drift_work[i]),.0,1.)
			_tag(x+93.+k*28.,y+45.,23.,9.,FAINT,1.)
			if fill>.01:_tag(x+93.+k*28.,y+45.,23.*fill,9.,DRIFT_COLORS[k],1.)
	else:_label("%d / 3"%floori(kit.bank[i]),x+170.,y+55.,16,PAPER,true,2)
	for k in 3:
		var px:=x+10.+k*55.
		_tag(px,y+63.,50.,13.,FAINT,1.5)
		var fill:=clampf(kit.bank[i]-k,.0,1.)
		if fill>.01:_tag(px,y+63.,50.*fill,13.,HONEY if fill>=1. else tint.darkened(.24),1.5)
	if kit.boost_until[i]-r.time>.005:_tag(x+8.,y+81.,161.*minf(1.,(kit.boost_until[i]-r.time)/kit.BOOST_TIME),4.,HONEY)

func _gap(a:float,b:float)->String:
	# Use the hundredths on the timing cards. Standings still compare
	# the full crossing times when both clocks show the same number.
	var hundredths:=absi(int(a*100.)-int(b*100.))
	return "PHOTO FINISH" if not hundredths else "%.2f s"%(hundredths*.01)

func _driver(r:Race,side:int)->void:
	var seat:=r.lead if not side else r.partner
	var x:=side*640.
	var i:=seat.slot
	var tint:Color=TINT[side]
	var who:String=Cast.NAMES[(world.driver+i)%12]
	var left_x:=x+(25. if not side else 40.)
	var right_x:=x+(600. if not side else 615.)
	var mid:=x+320.
	_tag(left_x+2.,23.,177.,35.,PLATE,3.)
	_tag(left_x+2.,23.,49.,35.,tint,3.)
	_label("P%d"%(side+1),left_x+26.,47.,20,PLATE,true,1)
	_label(who,left_x+62.,48.,22,PAPER,true)
	if seat.finish_rank:
		_tag(mid-170.,511.,340.,136.,PLATE,8.)
		_tag(mid-172.,511.,344.,5.,tint,1.)
		var opponent:=r.lead if side else r.partner
		var result:="FINISHED   /   P%d STILL RACING"%(2-side)
		if r.finished():
			var margin:=_gap(seat.clock,opponent.clock)
			result="AHEAD OF P%d   /   "%(2-side) if seat.rank<opponent.rank else "BEHIND P%d   /   "%(2-side)
			result+=margin
		_label(result,mid,544.,18,tint,false,1)
		_label(PLACE[seat.rank],mid-77.,596.,43,PAPER,true,1)
		_label(_time(seat.clock),mid+52.,592.,31,PAPER,true,1)
		if not seat.laps.is_empty():_label("BEST LAP    "+_time(seat.laps.min()),mid,630.,17,PAPER,false,1)
		return
	_label(PLACE[seat.rank],left_x,112.,46,PAPER,true,0,6)
	_label("LAP  %d / %d"%[mini(3,seat.completed+1),r.LAPS],right_x,49.,22,PAPER,true,2,5)
	_label(_time(seat.clock),right_x,78.,20,PAPER,true,2,4)
	var kit:=r.items
	if kit.enabled:
		var id:=kit.held[i]
		var center:=Vector2(right_x-30.,126.)
		draw_circle(center,31.,PLATE,true,-1.,true)
		if id>=0:
			_badge(id,center,65.)
			var name_:String=Badges.NAMES[id]
			if id==kit.SUN and kit.bank[i]>=3.:name_="Saved refill"
			_label(name_,right_x,179.,17,PAPER,true,2,4)
		else:
			draw_arc(center,26.,0.,TAU,36,Color("688382"),1.6,true)
			_label("?",center.x,center.y+11.,34,Color("bcd0bf"),true,1)
	var view=world.split.other if side else world.chase
	if seat.automatic or view.auto_gas:_label("AUTO DRIVE" if seat.automatic else "AUTO GAS",left_x,139.,16,tint,true,0,4)
	var message:=""
	if r.out_time[i]>.0:message="BACK TO THE ROAD"
	elif r.out_time[i]<.0:message="REJOINING"
	elif kit.stagger[i]>r.time:message="SPIN"
	elif kit.aurora[i]>r.time:message="AURORA RUN"
	elif kit.canopy[i]>r.time:message="SHIELDED"
	elif kit.gust_until[i]>r.time:message="GUST"
	elif kit.firefly[i]>r.time:message="FIREFLY TRAIL"
	elif kit.wake_until[i]>r.time:message="WAKE"
	elif seat.completed and r.time-seat.stamp<1.5:message="FINAL LAP" if seat.completed==2 else "LAP 2"
	if message:_label(message,mid,125.,23,tint,true,1,5)
	_instruments(r,seat,25. if not side else 1070.,tint)

func _draw()->void:
	if not world or not world.race.partner:return
	var screen:=get_viewport_rect().size
	var ratio:=minf(screen.x/1280.,screen.y/720.)
	if ratio<=.0:return
	draw_set_transform((screen-Vector2(1280.,720.)*ratio)*.5,.0,Vector2.ONE*ratio)
	var r:Race=world.race
	draw_rect(Rect2(638.,-240.,4.,1200.),PLATE)
	if world.map_open or world.paused:
		draw_rect(Rect2(-400.,-240.,2080.,1200.),Color("072826dc"))
		_label(world.Trip.STOPS[world.Trip.index(world.code)].park,640.,80.,37,PAPER,true,1)
		_label("COURSE MAP    /    PAUSED",640.,111.,16,MINT,false,1)
		_route(r,true)
		_label("Resume with the map or pause button",640.,649.,19,PAPER,false,1)
		return
	for side in 2:_driver(r,side)
	if r.finished():
		_tag(405.,665.,470.,40.,PLATE,3.)
		_label("A   /   Enter    Race again          B   /   Esc    Parks",640.,691.,18,PAPER,false,1)
	else:
		_route(r,false)
		var count:=ceili(r.countdown-r.time)
		if r.time<r.countdown+.68:
			for x in [320.,960.]:
				_label(str(count) if count>0 else "GO!",x,262.,76,HONEY if count else MINT,true,1,9)

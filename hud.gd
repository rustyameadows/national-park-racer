extends Control
## All HUD paths and racer pips come from the live course, in world coordinates.
const Badges:=preload("trail_badges.gd")
const INK:=Color("1c1c3c")
const DARK:=Color("171a33e6")
const PAPER:=Color("fff1d4")
const HONEY:=Color("ffbd45")
const PUNCH:=Color("f35d31")
const MINT:=Color("84e1c4")
const BOLD:=preload("Lato-Black.ttf")
const FAST:=preload("Lato-HeavyItalic.ttf")
var world:Node
var line:=PackedVector2Array()
var map_scale:=1.
var map_max:=Vector2.ZERO
var map_mid:=Vector2.ZERO
var mapped:RefCounted
var left:=0.
var right:=1280.
var width:=1280.
var focus:=640.

func build(carrier:Node)->void:
	world=carrier
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_chart()
	for id in Badges.ART.size(): Badges.texture(id)

func _chart()->void:
	mapped=world.route
	var lo:=Vector2.INF
	var hi:=-Vector2.INF
	line.clear()
	for j in 301:
		var p:Vector3=mapped.point(j*mapped.length/300.)
		var xy:=Vector2(p.x,p.z)
		line.append(xy)
		lo=lo.min(xy)
		hi=hi.max(xy)
	map_scale=minf(162./maxf(1.,hi.x-lo.x),142./maxf(1.,hi.y-lo.y))
	map_max=hi
	map_mid=(lo-hi)*map_scale*.5
	for j in line.size():line[j]=(line[j]-map_max)*map_scale

func _dot(d:float,branch:=0)->Vector2:
	var p:Vector3=mapped.point(d) if not branch else mapped.axis(d,branch)
	return (Vector2(p.x,p.z)-map_max)*map_scale

func _label(txt:String,x:float,y:float,h:int,ink:=PAPER,italic:=false,align:=0,stroke:=0)->void:
	var f:Font=FAST if italic else BOLD
	var offset:=f.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,h).x*float(align)*.5
	var at:=Vector2(x-offset,y)
	if stroke>0:draw_string_outline(f,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,h,stroke,DARK)
	draw_string(f,at,txt,HORIZONTAL_ALIGNMENT_LEFT,-1,h,ink)

func _tag(x:float,y:float,w:float,h:float,c:Color,r:=0.)->void:
	draw_colored_polygon(PackedVector2Array([Vector2(x+r,y),Vector2(x+w+r,y),Vector2(x+w-r,y+h),Vector2(x-r,y+h)]),c)

func _time(sec:float)->String:
	return "%d:%02d.%02d"%[floori(sec/60.),int(sec)%60,int(sec*100.)%100]

func hit_map(at:Vector2)->bool:
	if not visible:return false
	var screen:=get_viewport_rect().size
	var ratio:=minf(screen.x/1070.,screen.y/720.)
	if ratio<=.0:return false
	var p:=(at-Vector2(0.,(screen.y-720.*ratio)*.5))/ratio
	return Rect2(screen.x/ratio-218.,519.,196.,176.).has_point(p)

func _map(r:RefCounted,large:=false)->void:
	if mapped!=world.route:_chart()
	var pts:=PackedVector2Array()
	var scale_map:=2.74 if large else 1.
	var shift:=Vector2(focus-162.,350.)-map_mid*scale_map if large else Vector2(right-7.,677.)
	for v in line:pts.append(v*scale_map+shift)
	draw_polyline(pts,Color("19232ad1"),7.8,true)
	draw_polyline(pts,PAPER,3.45,true)
	for b in ([1,2] if world.code=="JOTR" else []):
		var path:PackedFloat32Array=world.route.paths[b]
		var cut:=PackedVector2Array()
		for j in range(0,path.size(),48):cut.append(_dot(path[j],b)*scale_map+shift)
		draw_polyline(cut,HONEY if b==1 else MINT,1.74,true)
	draw_line(pts[0]-Vector2(6.,0.),pts[0]+Vector2(6.,0.),HONEY,5.,true)
	for i in range(r.DRIVERS-1,-1,-1):
		var p:=_dot(r.meters[i],r.branch[i])*scale_map+shift
		if large and i==0:draw_circle(p,13.,PAPER,true,-1.,true)
		draw_circle(p,4.2 if i else 8.,INK,true,-1.,true)
		draw_circle(p,2.2 if i else 6.,PAPER if i else PUNCH,true,-1.,true)
		if i==0:draw_circle(p,2.65,PAPER,true,-1.,true)

func _course_map(r:RefCounted)->void:
	var stop:Dictionary=world.Trip.STOPS[world.Trip.index(world.code)]
	var x:=focus+115.
	draw_rect(Rect2(0.,0.,width,720.),Color("051f267d"))
	_tag(focus-440.,94.,880.,532.,Color("102f33f9"),22.)
	draw_line(Vector2(x-18.,132.),Vector2(x-18.,585.),Color("a2d8c641"),1.5)
	_map(r,true)
	_label("COURSE MAP      /      PAUSED",x+12.,171.,16,MINT)
	var label_size:=34
	while label_size>18 and FAST.get_string_size(stop.park,HORIZONTAL_ALIGNMENT_LEFT,-1,label_size).x>288.:label_size-=1
	_label(stop.park,x+12.,219.,label_size,PAPER,true)
	var title_size:=18
	while title_size>13 and BOLD.get_string_size(stop.title,HORIZONTAL_ALIGNMENT_LEFT,-1,title_size).x>288.:title_size-=1
	_label(stop.title,x+12.,249.,title_size,HONEY)
	_label("LAP",x+12.,313.,15,MINT)
	_label("PLACE",x+147.,313.,15,MINT)
	_label("%d / 3"%mini(r.completed+1,3),x+12.,352.,30,PAPER,true)
	_label("%d / 12"%r.rank,x+147.,352.,30,PAPER,true)
	_label(_time(r.clock),x+12.,401.,23,HONEY,true)
	for i in 3:
		var y:=455.+i*28.
		draw_circle(Vector2(x+20.,y-6.),6.,[PUNCH,PAPER,HONEY][i])
		_label(["You","Other drivers","Start / finish"][i],x+38.,y,16,PAPER)
	var close:="Tap" if get_tree().get_meta("touch",false) else "M / Esc"
	_keycap("View / B" if world.controls.using_pad else close,"Resume",x+12.,576.,87.,HONEY)

func _board(r:RefCounted)->void:
	var x:=left+3.
	_tag(x,28.,132.,54.,DARK,4.)
	_tag(x+5.,28.,5.,54.,PUNCH,4.)
	_label(str(r.rank),x+42.,69.,46,HONEY,true,1)
	_label("/ 12",x+70.,65.,22,PAPER,true)
	_tag(x+136.,28.,94.,54.,DARK,4.)
	_label("LAP",x+155.,50.,13,HONEY)
	_label("%d / 3"%mini(r.completed+1,3),x+151.,73.,21,PAPER,true)
	_label(_time(r.clock),right,55.,30,PAPER,true,2,6)
	if r.automatic and not world.capturing:_label("AUTO DRIVE    /    ↓" if world.controls.using_pad else "AUTO DRIVE    /    G",right,79.,13,HONEY,false,2,4)
	elif world.auto_gas and not r.automatic:_label("AUTO GAS",right,79.,14,HONEY,false,2,4)
	if world.silent:_label("MUTED",right,99.,13,PAPER,false,2,4)
	_map(r)
	var kit:RefCounted=r.get("items")
	_momentum(r,kit)
	if kit and kit.enabled:_item(r,kit)
	if world.code=="JOTR" and not r.absent(0):_forecast(r)
	_road_feedback(r)
	var age:float=r.time-r.changed
	if age<2.92 and r.time>r.countdown and r.section>0:
		var alpha:=smoothstep(0.,.14,age)*(1.-smoothstep(2.4,2.88,age))
		var title:String=world.route.TITLES[r.section]
		var w:=FAST.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+42.
		var xx:=left-32.-w*(1.-alpha)
		_tag(xx,91.,w+11.,37.,DARK,3.)
		_label(title,xx+32.,117.,22,PAPER,true)
	if r.time-r.stamp<1.8 and r.completed>0:
		_label("LAP  %d     %s"%[r.completed,_time(r.laps.back())],focus,106.,29,HONEY,true,1,6)
	elif r.time<r.countdown+.66:
		var start:float=r.countdown-r.time
		_label(str(ceili(start)) if start>0. else "GO!",focus,281.,88,HONEY if start<=0. else PAPER,true,1,10)

# Short cues tied to an actual event or to a specific open shoulder.
func _road_feedback(r:RefCounted)->void:
	if r.time<r.countdown+.7:return
	var text:=""
	var tint:=PAPER
	var timer:float=r.out_time[0]
	const V:=preload("verges.gd")
	if timer>.0:
		text="DEEP WATER" if r.edge[0]==V.WATER else "OVER THE EDGE"
		tint=HONEY
	elif timer<.0:
		text="REJOINING"
		tint=MINT
	elif r.items.stagger[0]>r.time:
		text="SPIN OUT"
		tint=HONEY
	elif r.time-r.items.last_result<1.25 and r.items.result_target>0:
		var target:String=preload("trail_racers.gd").NAMES[(r.pilots.driver+r.items.result_target)%12]
		if r.items.result_item==r.items.GUST:
			text="GUST    × %d"%r.items.result_count if r.items.result_count>1 else "GUST   •   "+target.to_upper()
		else:text=("STONE HIT   •   " if r.items.result_item==r.items.STONE else "TRAP HIT   •   ")+target.to_upper()
		tint=MINT
	elif r.items.blown[0]>r.time:
		text="GUST"
		tint=HONEY
	elif r.water[0]>.09:
		text="SHALLOW WATER"
		tint=MINT
	elif r.bank_depth[0]>.09 or r.time-r.last_bank<.63:
		text="SNOWBANK" if r.frost>.5 else "LOOSE BANK"
	elif r.time-r.dynamics.pass_time<.88:
		text="CLEAN PASS   +0.2" if r.items.boosts_enabled else "CLEAN PASS"
		tint=MINT
	elif r.time-r.dynamics.pack_time<.58:
		text="PACK CONTACT"
	elif r.loose[0]>.34 and not r.branch[0]:
		text="LOOSE SHOULDER"
	if timer==.0 and not r.branch[0] and absf(r.lane[0])>1.87:
		var risk:int=r.verges.kind(r.meters[0]+clampf(r.speed[0]*.42,.0,18.),r.lane[0])
		if r.edge[0] in [V.CLIFF,V.WATER]:risk=r.edge[0]
		if risk in [V.CLIFF,V.WATER]:
			text="CLIFF" if risk==V.CLIFF else "DEEP WATER"
			text+=(" ON LEFT" if r.lane[0]<.0 else " ON RIGHT")
			tint=HONEY
	if text.is_empty():return
	var size:=FAST.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x+38.
	_tag(focus-size*.5,143.,size,33.,DARK,4.)
	_label(text,focus,166.,18,tint,true,1)
	if timer!=.0:
		var fraction:float=timer/r.TOW_TIME if timer>.0 else -timer/r.REJOIN
		_tag(focus-size*.5,175.,size*fraction,3.,tint,0.)

func _forecast(r:RefCounted)->void:
	var q:=fposmod(r.meters[0],r.total)
	if q>r.branches[0]-85. and q<r.branches[0]:
		_label("←   SAND CUT",focus,101.,19,HONEY,true,1,5)
	if q>r.branches[1]-93. and q<r.branches[1]:
		var remaining:float=r.branches[1]-q
		var eta:=remaining/maxf(12.,r.speed[0])
		var open:=fposmod(r.time+eta,4.)<3.1
		var prompt:="←   LINE UP LEFT" if open else "WIND LULL"
		if open and r.lane[0]<-.65:
			if not r.items.boosts_enabled:prompt="JUMP READY" if r.speed[0]>=r.jump_pace() else "BUILD SPEED"
			elif r.boost>=eta and r.speed[0]>17.:prompt="JUMP READY"
			elif remaining<minf(21.,r.speed[0]*.74):prompt="BOOST NOW"
			else:prompt="SAVE A BOOST"
		if r.items.boosts_enabled and r.reserve<1. and r.boost<=0.:prompt="NO BOOST    /    STAY RIGHT"
		_label(prompt,focus,102.,19,MINT if open else HONEY,true,1,5)
	if r.branch[0]==1 and world.route.sample(q,1,4)>624.:
		_label("LOOSE SAND",focus,103.,19,HONEY,true,1,5)


func _badge(id:int,center:Vector2,diameter:float)->void:
	var size:=Vector2.ONE*diameter
	draw_texture_rect(Badges.texture(id),Rect2(center-.5*size,size),false)


func _item(r:RefCounted,kit:RefCounted)->void:
	var t:float=r.time
	var held:bool=kit.held[0]>=0
	var id:int=kit.held[0] if held else kit.kind[0]
	if id<0:return
	var age:float=t-(kit.caught[0] if held else kit.used[0])
	var life:=1.06
	var remaining:=life-age
	var stopped:=false
	if not held:
		if id==0:
			remaining=kit.canopy[0]-t
			life=kit.CANOPY_TIME
			if kit.blocked[0]>=kit.used[0]:
				stopped=true
				age=t-kit.blocked[0]
				life=.68
				remaining=life-age
		if id==1:
			remaining=kit.firefly[0]-t
			life=kit.FIREFLY_TIME
		if id==5:
			remaining=kit.aurora[0]-t
			life=maxf(.01,kit.aurora[0]-kit.run_start[0])
		if remaining<=0.:return
	var accent:=Badges.ink(id)
	var kick:=sin(PI*clampf(age/.36,0.,1.))
	var x:=left+2.-260.*(1.-smoothstep(.0,.135,remaining) if not held else .0)
	var touch:=bool(get_tree().get_meta("touch",false))
	var y:=143. if touch else 494.
	_tag(x+24.,y-28.,190.,56.,DARK,4.)
	_tag(x+23.,y-28.,194.,3.,accent,0.)
	var how:String=["Shield","Boost trail","Push ahead","Throw ahead","Drop behind","Catch up","Refill boost"][id]
	var used:String=["Shielded","Trail active","Gust sent","Skipping","Trap set","Aurora active","Momentum"][id]
	if stopped:used="Blocked"
	var saved:bool=held and id==kit.SUN and r.reserve>=3.
	if saved:how="Saved for later"
	if held and id==kit.STONE and not r.automatic:
		var rival:int=kit._target(r,0)
		if rival>=0:
			var target:String=preload("trail_racers.gd").NAMES[(r.pilots.driver+rival)%12]
			how="Aim · "+target
			if maxf(kit.canopy[rival],maxf(kit.aurora[rival],kit.protected_until[rival]))>t:how="Protected"
	_label(Badges.NAMES[id].to_upper(),x+72.,y-3.,17,PAPER,true)
	if held and not saved and not touch and not r.automatic and not r.absent(0):
		_tag(x+72.,y+4.,21.,18.,accent,1.)
		_label("L" if world.controls.using_pad else "E",x+82.,y+18.,14,INK,true,1)
		_label(how,x+100.,y+18.,15,PAPER)
	else:
		_label(how if held else used,x+72.,y+17.,15,accent)
	if not held:
		_tag(x+72.,y+24.,132.*clampf(remaining/life,0.,1.),3.,accent)
	var center:=Vector2(x+31.,y-kick*3.)
	draw_circle(center,34.+9.*kick,DARK,true,-1.,true)
	if kick>.001:
		draw_arc(center,34.+(age/.36)*16.,0.,TAU,48,Color(accent,kick),2.,true)
	_badge(id,center,65.+13.*kick)


# Every cell has an index. Mint is pending drift credit. A full gold cell
# can be spent immediately, and each press drains exactly one cell.
func _chevron(x:float,y:float,fill:float,h:float,color:Color)->void:
	if fill<.001:return
	var w:=56.*fill
	var tail:=7.
	var path:=PackedVector2Array([
		Vector2(x,y),Vector2(x+w,y),Vector2(x+w+tail,y+h*.5),
		Vector2(x+w,y+h),Vector2(x,y+h),Vector2(x+tail,y+h*.5)])
	draw_colored_polygon(path,color)


# The five segments show actual forward gears. Fill the current segment
# toward its next shift point, independent of the charge bank below it.
func _gears(r:RefCounted,y:float)->void:
	var box:RefCounted=r.gears[0]
	var reverse:bool=r.speed[0]<-.05
	var gear:int=box.gear
	var flash:float=box.shift/box.SHIFT if box.upshift else .0
	_tag(left+4.,y,208.,24.,DARK,2.)
	_label("REV" if reverse else "GEAR %d"%(gear+1),left+15.,y+17.,14,PAPER,true)
	var pull:float=box.revs(r.speed[0],box.TOP*r.tune(0).x)
	for i in 5:
		var x:=left+78.+25.*i
		_tag(x,y+8.,21.,8.,Color("525369"),1.3)
		if i>gear or reverse:continue
		var filled:=1. if i<gear else .15+.85*pull
		var color:=MINT if i<gear else HONEY.lerp(PAPER,flash)
		_tag(x,y+8.,21.*filled,8.,color,1.3)

# Rear tire colors match these three pips. They fill even when no
# more banked charges will fit. On release the lit pips count down.
const DRIFT_COLORS:=[Color("64e5ff"),HONEY,Color("ff8358")]
func _drift_meter(kit:RefCounted,t:float,y:float)->void:
	var release:bool=kit.kick_until[0]>t
	var level:int=kit.kick_level[0] if release else kit.drift_level[0]
	var ink:Color=DRIFT_COLORS[maxi(0,level-1)]
	var label:="KICK" if release else "DRIFT"
	if level>0:label+=" %d"%level
	_label(label,left+212.,y-3.,16,ink,true,2,5)
	var remaining:float=(kit.kick_until[0]-t)/kit.KICK_TIME[level-1] if release else .0
	_tag(left+146.,y,66.,7.,DARK,2.)
	for i in 3:
		var x:=left+148.+21.*i
		var begin:float=kit.DRIFT_COST[i-1] if i else .0
		var fill:=clampf(inverse_lerp(begin,kit.DRIFT_COST[i],kit.drift_work[0]),.0,1.)
		if release:fill=clampf(remaining*level-i,.0,1.)
		_tag(x,y+1.5,19.,4.,Color("525369"),1.)
		if fill>.015:_tag(x,y+1.5,19.*fill,4.,ink,1.)

func _momentum(r:RefCounted,kit:RefCounted)->void:
	var n:int=roundi(absf(r.speed[0])*3.6/r.route.scale_m)
	var spent:float=r.time-kit.spent[0] if kit else 100.
	var banked:float=r.time-kit.banked[0] if kit else 100.
	var flash:=sin(PI*clampf(banked/.39,0.,1.))
	var active:bool=r.boost>0.
	var ready:=floori(r.reserve)
	var speed:=("R " if r.speed[0]<-.05 else "")+str(n)
	var end:=FAST.get_string_size(speed,HORIZONTAL_ALIGNMENT_LEFT,-1,46).x
	var charged:bool=kit==null or kit.boosts_enabled
	var base:=584. if charged else 654.
	_label(speed,left,base,46,PAPER,true,0,7)
	_label("km/h",left+end+6.,base-2.,17,PAPER,true,0,4)
	_gears(r,base+9.)
	var callout:=""
	if kit and kit.aurora[0]>r.time:callout="AURORA"
	elif kit and kit.stagger[0]>r.time:callout="SPIN"
	elif charged and kit and (kit.drift_work[0]>.0 or kit.kick_until[0]>r.time):
		_drift_meter(kit,r.time,base)
	elif active:callout="BOOST"
	elif banked<.69:callout="BANKED"
	elif kit and kit.enabled and kit.wake_until[0]>r.time:callout="WAKE"
	elif r.draft or r.gears[0].draft>.10:callout="DRAFT"
	elif not charged and r.drift>.35:callout="DRIFT"
	elif kit and kit.chasing[0]:callout="CATCH UP"
	elif r.pending>.03 and ready<3:callout="DRIFT"
	if callout:
		_label(callout,left+212.,base-3.,16,MINT if callout in ["DRAFT","DRIFT","CATCH UP"] else HONEY,true,2,5)
		if callout=="DRAFT":
			var pull:float=r.gears[0].draft
			_tag(left+161.,base+1.,51.,4.,DARK,1.)
			if pull>.01:_tag(left+161.,base+1.,51.*pull,4.,HONEY if pull>=.9 else MINT,1.)
	if not charged:return
	_tag(left+3.,621.,209.,66.,DARK,4.)
	_label("MOMENTUM",left+17.,643.,15,PAPER)
	if ready>0 and not r.automatic and not r.absent(0) and not get_tree().get_meta("touch",false):
		_tag(left+144.,628.,54.,19.,HONEY,1.)
		_label("ZL / ZR" if world.controls.using_pad else "SHIFT",left+171.,642.,13,INK,true,1)
	else:
		_label("%d / 3"%ready,left+196.,643.,16,HONEY if ready>0 else PAPER,true,2)
	for i in 3:
		var x:=left+12.+i*63.
		var y:=653.
		var stored:=clampf(r.reserve-i,0.,1.)
		var credit:=clampf(r.reserve+r.pending-i,0.,1.)
		var kick:=flash if i==ready-1 else .0
		_chevron(x,y,1.,24.,Color("46465c"))
		_chevron(x,y,credit,24.,MINT)
		_chevron(x,y-3.*kick,stored,24.+6.*kick,HONEY.lerp(PAPER,kick) if stored>=1. else Color("ed8552"))
		if i==ready and spent<.28:
			_chevron(x+29.*spent/.28,y,1.,24.,Color(PAPER,.94*(1.-spent/.28)))
		var full:=stored>=1.
		_label(str(i+1),x+32.,y+18.,16,INK if full else PAPER,true,1,0 if full else 2)
	if active:
		_tag(left+9.,682.,188.*minf(r.boost/kit.BOOST_TIME,1.),3.,HONEY,1.)


func _keycap(key:String,action:String,x:float,y:float,w:float,c:Color=PAPER)->void:
	_tag(x,y-18.,w,24.,c,1.8)
	_label(key,x+w*.5,y,14,INK,true,1)
	_label(action,x+w+10.,y+1.,17,c)


func _menu(r:RefCounted)->void:
	var stop:Dictionary=world.Trip.STOPS[world.Trip.index(world.code)]
	var nameplate:String=stop.title.to_upper()
	var destination:String=stop.park.to_upper()+"   /   "+world.Weather.mode(world.code,world.weather).to_upper()
	var kit:RefCounted=r.get("items")
	var enabled:bool=kit==null or kit.enabled
	var charged:bool=kit==null or kit.boosts_enabled
	var toggle:="Items on" if enabled else "Items off"
	var level:String=r.pilots.LEVELS[r.difficulty].to_upper()
	var pad:bool=world.controls.using_pad
	if r.completed==3:
		focus=243.+width*.033
		_tag(focus-242.,137.,484.,446.,DARK,16.)
		_label(nameplate+"     /     FINISH",focus,185.,18,HONEY,false,1)
		_label("%d / 12"%r.finish_rank,focus,271.,81,PAPER,true,1)
		_label(_time(r.clock),focus,320.,32,HONEY,true,1)
		for j in 3:
			_label("LAP  %d"%[j+1],focus-97.,370.+j*28.,17,PAPER)
			_label(_time(r.laps[j]),focus+97.,370.+j*28.,19,MINT if r.laps.min()==r.laps[j] else PAPER,true,2)
		var note:=level+" RIVALS"
		if r.photo_gap<.10:note+="     /     PHOTO FINISH"
		_label(note,focus,463.,15,MINT,false,1)
		_keycap("A" if pad else "ENTER","Race again",focus-182.,501.,66.,HONEY)
		_keycap("Y" if pad else "G","Auto drive",focus+27.,501.,66.)
		_keycap("B","Switch park",focus-182.,544.,66.)
		if charged:_keycap("X" if pad else "I",toggle,focus+27.,544.,66.)
		else:_label("Driving only",focus+29.,544.,17,MINT)
		return
	if world.paused:draw_rect(Rect2(0.,0.,width,720.),Color("08212568"))
	var x:=focus-470.
	var y:=465. if enabled else 557.
	var base:=686.
	_tag(x,y,940.,base-y,Color("16192ff5"),10.)
	_tag(x+4.,y,7.,base-y,HONEY,10.)
	var distance:float=world.route.length/world.route.scale_m/1000.
	_label("PAUSED" if world.paused else nameplate,x+38.,y+41.,32,PAPER,true)
	_label(destination+"    /    %.2f KM    /    "%distance+level,x+38.,y+67.,14,HONEY)
	_keycap("A" if pad else ("P" if world.paused else "ENTER"),"Resume" if world.paused else "Drive",x+559.,y+35.,62.,HONEY)
	_keycap("Y" if pad else ("F2" if world.paused else "G"),"Restart" if world.paused else "Auto drive",x+556.,y+68.,62.)
	_keycap("B","Switch park",x+750.,y+35.,47.)
	if charged:_keycap("X" if pad else "I",toggle,x+758.,y+68.,29.,MINT if enabled else PAPER)
	else:_label("Driving only",x+758.,y+68.,17,MINT)
	if enabled:
		draw_line(Vector2(x+33.,y+87.),Vector2(x+909.,y+87.),Color("fff0cd45"),1.)
		for i in Badges.ART.size():
			var middle:=focus+(i-3)*127.
			_badge(i,Vector2(middle,y+123.),56.)
			_label(Badges.NAMES[i],middle,y+170.,16,PAPER,false,1)
	draw_line(Vector2(x+26.,base-40.),Vector2(x+902.,base-40.),Color("fff0cd45"),1.)
	if world.controls.using_pad:
		var hint:="A / B   Gas / brake     R   Drift"
		if enabled:hint+="     L   Item"
		if charged:hint+="     ZL / ZR   Boost"
		_label(hint+"     →   Auto gas     L3   Rumble "+("on" if world.haptics else "off"),focus,base-14.,16,PAPER,false,1)
		return
	var keys:="WASD   Drive        SPACE   Hop / drift"
	if charged:keys+="        SHIFT   Boost"
	if enabled:keys+="        E   Item"
	keys+="        X   Rear    R   Center    T   Auto gas    P   Pause"
	_label(keys,focus,base-14.,16,PAPER,false,1)


func _draw()->void:
	if not world:return
	var screen:=get_viewport_rect().size
	var ratio:=minf(screen.x/1070.,screen.y/720.)
	width=screen.x/ratio
	focus=width*.5
	left=32.
	right=width-32.
	draw_set_transform(Vector2(0.,(screen.y-720.*ratio)*.5),0.,Vector2.ONE*ratio)
	if world.map_open:_course_map(world.race)
	elif world.waiting or world.paused or world.race.completed==3:_menu(world.race)
	else:_board(world.race)

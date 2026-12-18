extends SceneTree
## Eliminates rendering, audio and real-time waits, but uses the complete
## 60 Hz race. A test driver makes ordinary inputs at 12 Hz. No auto drive,
## re-positioning after the start, perfect future knowledge or AI overrides.
## godot --headless --script res://tests/race_runs.gd -- JOTR 0 1 line 12 0
## Arguments: course, character, difficulty, style, starting place, delay (s), optional grip preset, field rules and draw seed.
const Race:=preload("res://race.gd")
const Trip:=preload("res://trip.gd")
const Kit:=preload("res://items.gd")
var _gas:=.0
var _steer:=.0
var _drift:=false
var _fire:=false
var _spend:=false
var _launch:=.0
var _late_until:=-1.

func _init()->void:
	var args:=OS.get_cmdline_user_args()
	var park:String=args[0] if args.size()>0 else "JOTR"
	var driver:=int(args[1]) if args.size()>1 else 0
	var level:=int(args[2]) if args.size()>2 else 1
	var style:String=args[3] if args.size()>3 else "line"
	var grid:=int(args[4]) if args.size()>4 else 12
	var wait:=float(args[5]) if args.size()>5 else .0
	var surface:String=args[6] if args.size()>6 else "dry"
	var rules:String=args[7] if args.size()>7 else "standard"
	var draw_seed:=int(args[8]) if args.size()>8 else 2026
	if rules not in ["standard","driving","boosts"]:
		printerr("Use standard, boosts or driving")
		quit(2)
		return
	if not (park==Trip.STOPS[Trip.index(park)].code and driver in range(12) and level in range(3) and grid in [5,12] and style in ["cruise","line","hold","reserve","attack","plain","drift","items","casual","coast","save_lap","late","lift","slide"] and wait>=.0 and surface in ["dry","wet","snow","grit"]):
		printerr("Bad race arguments ",args)
		quit(2)
		return
	var route:RefCounted
	if park=="JOTR":route=preload("res://route.gd").new()
	elif park=="BRCA":route=preload("res://bryce/route.gd").new()
	else:route=preload("res://atlas/route.gd").new(park)
	var r:=Race.new(route)
	r.automatic=false
	r.items.seed_draws(draw_seed)
	r.difficulty=level
	r.damp=1. if surface=="wet" else .0
	r.frost=.91 if surface=="snow" else .0
	r.grit=1. if surface=="grit" else .0
	r.pilots.driver=driver
	if style=="plain" and rules=="standard":rules="boosts"
	r.items.enabled=rules=="standard"
	r.set_boosts(rules!="driving")
	var duels:=preload("res://tests/duels.gd").new()
	var supply:=preload("res://tests/supply_log.gd").new()
	if grid==12:
		if r.has_method("back_row"):r.call("back_row")
		else:
			# Baseline builds had only a 5th-place start. Exchange with
			# seat 12 and set half a kart behind 11th to break the tie.
			for values in [r.meters,r.lane,r.intention]:
				var old:float=values[0]
				values[0]=values[11]
				values[11]=old
			r.meters[0]-=1.25
			r.rank=12
	var start:=1
	for j in range(1,Race.DRIVERS):
		if r.meters[j]>r.meters[0]:start+=1
	if start!=grid:
		printerr("Grid error ",start)
		quit(1)
		return
	_launch=r.countdown+wait
	var peak:=.0
	var first:=-1.
	var burst:=.0
	var refill_ticks:=0
	var refill_waits:=PackedFloat64Array()
	var missed:=0
	var lap_places:=[]
	var samples:=[]
	var used:=[]
	var spins:=0
	var aimed:=0
	var fired_in_pack:=0
	var recoveries:=[]
	var active_recovery:Dictionary={}
	var stone_hits:=0
	var trap_hits:=0
	var chase_time:=.0
	var chase_events:=r.items.get("chasing")!=null
	var gap:=.0
	var drive_bursts:=[]
	var last_burst:=-1.
	var previous:=.0
	for tick in 42000:
		if tick%5==0:_decide(r,style)
		r.advance(_gas,_steer,_drift,_spend,_fire)
		_fire=false
		_spend=false
		if r.time<r.countdown:continue
		supply.observe(r)
		if r.items.kicked[0]==r.time:duels.stages[r.items.kick_level[0]-1]+=1
		if tick%3==0:duels.observe(r)
		if tick%300==0:samples.append([snappedf(r.clock,.01),r.rank,snappedf(r.meters[0],.01)])
		peak=maxf(peak,r.speed[0])
		if r.completed>lap_places.size():lap_places.append(r.rank)
		if r.rank==1 and first<.0:first=r.clock
		if "tag" in r.events:spins+=1
		if chase_events:
			if r.items.chasing[0]:chase_time+=Race.H
			if r.items.last_result==r.time:
				if r.items.result_item==Kit.STONE:stone_hits+=1
				elif r.items.result_item==Kit.WEED:trap_hits+=1
		if r.items.used[0]==r.time:
			used.append(r.items.kind[0])
			if r.items.kind[0]==Kit.STONE:
				if r.rank>1:fired_in_pack+=1
				# Multiple drivers can release a shot on this same tick.
				for shot:Dictionary in r.items.rolls:
					if shot.owner==0 and shot.born==r.time and shot.get("target",-1)>=0:
						aimed+=1
						break
		if r.boost>0.:burst+=r.H
		# Time spent able to ask for a boost with less than one stored.
		# Stop at the first ready frame. Delaying a tap is a driving choice.
		if r.items.boosts_enabled and r.items.boosts[0]>0:
			if r.reserve>=1.:
				if refill_ticks:
					refill_waits.append(snappedf(refill_ticks*r.H,.01))
					refill_ticks=0
			elif r.boost<=.0 and not r.absent(0) and r.items.aurora[0]<=r.time and r.items.stagger[0]<=r.time:
				refill_ticks+=1
		if r.items.aurora[0]>r.time:
			if last_burst<.0:
				last_burst=r.time
				previous=r.rank
				var field:=Array(r.meters)
				field.sort()
				active_recovery={"start":r.rank,"to_sixth":roundi(field[6]-r.meters[0]),"when":snappedf(r.clock,.01)}
		elif last_burst>=.0:
			var duration:=snappedf(r.time-last_burst,.01)
			drive_bursts.append([previous,r.rank,duration])
			active_recovery.merge({"end":r.rank,"duration":duration})
			recoveries.append(active_recovery)
			last_burst=-1.
		gap=maxf(gap,Array(r.meters).max()-r.meters[0])
		if r.loose[0]>.5:missed+=1
		if r.completed==Race.LAPS:break
	var ahead:float=Array(r.meters.slice(1)).max()-r.meters[0]
	var rivals:=Array(r.meters.slice(1))
	rivals.sort()
	var row:={
		"park":park,"level":level,"driver":driver,"style":style,"start":start,"delay":wait,
		"finish":r.finish_rank,"laps":lap_places,"first":snappedf(first,.1),"time":snappedf(r.clock,.01),
		"worst_gap":roundi(gap),"lead":roundi(-ahead),"mid_lead":roundi(r.meters[0]-rivals[5]),
		"top":snappedf(peak,.1),"boosts":r.items.boosts[0],"boost_time":snappedf(burst,.1),
		"power":used,"spins":spins,"recovery":drive_bursts,"runs":recoveries,
		"off":snappedf(missed*r.H,.1),"rescues":r.rescues[0],"jumps":r.jump_count,"sand":r.sand_count,
		"effects":Array(r.items.effects),"tags":r.items.total_tags,"gusts":r.items.total_gusts,
		"blocks":r.items.total_blocks,"wakes":r.items.total_wakes,"hits":r.dynamics.impacts,"samples":samples,
		"pack_shots":fired_in_pack,
	}
	row.merge(duels.report())
	row.merge(supply.report())
	row["seed"]=draw_seed
	row["rules"]=rules
	row["surface"]=surface
	row["chase_s"]=snappedf(chase_time,.01)
	row["refill_s"]=Array(refill_waits)
	row["unfinished_refill_s"]=snappedf(refill_ticks*r.H,.01)
	row["aimed"]=aimed
	row["stone_hits"]=stone_hits
	row["trap_hits"]=trap_hits
	row["leader"]=r.finish_at.find(Array(r.finish_at).min())
	row["behind_s"]=snappedf(maxf(.0,r.finish_at[0]-Array(r.finish_at).min()),.01)
	row["group_boosts"]=Array(r.items.boosts)
	row["group_pickups"]=Array(r.items.pickups)
	if r.items.get("tags_by")!=null:
		row["landed"]=r.items.tags_by[0]
		row["shoved"]=r.items.shoves_by[0]
		row["group_landed"]=Array(r.items.tags_by)
	print("RUN ",JSON.stringify(row))
	quit(int(r.completed!=Race.LAPS or r.finish_rank<1 or r.finish_rank>12 or not is_finite(peak)))

func _decide(r:Race,style:String)->void:
	if r.time+Race.H<_launch:return
	_gas=1.
	# A very simple comparison driver steers near the centre at full gas.
	var d:=r.meters[0]
	var x:=r.lane[0]
	var v:=r.speed[0]
	var path:=r.branch[0]
	_steer=clampf(-x*.24,-1.,1.)
	if style=="cruise":return
	var bend:float=r.route.bend(d+maxf(3.,v*.27),path)
	var far:float=r.route.bend(d+maxf(9.,v*.65),path)
	# No drifting or shortcut optimisation. React to turns and a
	# little repeatable variation in the line. Spend what comes along.
	if style in ["casual","coast","save_lap","lift","slide"]:
		# Paired with coast. Only the pedal changes, once per 7 seconds.
		if style=="lift" and fposmod(r.clock,7.)>6.5:_gas=.0
		_steer=clampf(_steer+.3*bend+.14*sin(r.clock*1.67),-1.,1.)
		# Same steering decisions as coast. Only the drift button changes.
		if style=="slide":_drift=path!=2 and absf(bend)>(.29 if _drift else .39) and v>8.
		_fire=r.power>=0 and r.time-r.items.caught[0]>.75
		_spend=r.reserve>=1. and r.boost<=.01 and absf(bend)<.48 and (style=="casual" or style=="save_lap" and r.completed>0)
		return
	if style=="late":
		if r.completed>=1 and _late_until<.0:_late_until=r.time+2.5
		if r.time<_late_until:
			_gas=-1. if v>2. else .0
			_steer=.0
			_drift=false
			return
	var attack:=style=="attack"
	var target:=clampf(bend*(2.48 if attack else 1.46),-2.6,2.6)
	var jump:float=r.branches[1]-fposmod(d,r.total)
	var sand:float=r.branches[0]-fposmod(d,r.total)
	var enter:=attack and ((sand>0. and sand<48.) or (jump>0. and jump<48.))
	if enter:target=-2.1
	elif path:target=bend*.46
	_steer=clampf((target-x)*.31+bend*.34-r.lateral[0]*.047,-1.,1.)
	_drift=style!="items" and path!=2 and absf(bend)>(.29 if _drift else .39) and v>8.
	# Hold follows the same line and uses the same pickups, saving every charge.
	_spend=style not in ["items","hold"] and r.reserve>=1. and r.boost<=.01 and (absf(bend)<.34 or absf(far)<.25 or r.reserve>2.)
	if style=="reserve":
		# Keep a spare, spend for an exit when there is room in front.
		_spend=_spend and (r.reserve>=2. or r.completed==2 and r.meters[0]>r.total*2.9)
	if attack and jump>0. and jump<155.:_spend=r.reserve>=1. and r.boost<=.01 and jump<15.
	if style=="drift" or r.power<0 or r.time-r.items.caught[0]<.38:return
	_fire=true
	# The more deliberate driver saves a shot for the next clear target.
	if attack and r.power in [Kit.STONE,Kit.GUST,Kit.WEED] and r.time-r.items.caught[0]<2.55:
		_fire=false
		for j in range(1,12):
			var distance:float=(r.meters[j]-d)*(-1. if r.power==Kit.WEED else 1.)
			if distance>2. and distance<(34. if r.power==Kit.STONE else 15.) and absf(r.lane[j]-x)<3.:
				_fire=true
				return

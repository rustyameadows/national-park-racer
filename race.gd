extends RefCounted
## Fixed-step arcade controller. Distances are unwrapped, so the finish plane
## and checkpoint sequence are independent of how often the circuit loops.
const DRIVERS:=12
# A local seat owns its controls and timing. All physics and inventory
# remain on the same 12-entry arrays as the rest of the field.
class Seat:
	var slot:=0
	var pedal:=.0
	var steer:=.0
	var hop:=false
	var burst:=false
	var action:=false
	var reverse:=false
	var automatic:bool=true
	var drift:float=0.
	var slide_side:float=.0
	var hop_was_down:bool=false
	var boost_request:float=-1.
	var item_request:float=-1.
	var cues:Array[String]=[]
	var last_wash:=-10.
	var last_bank:=-10.
	var last_thud:=-1.
	var laps:Array[float]=[]
	var completed:int=0
	var lap_start:float=0.
	var rank:int=5
	var finish_rank:int=0
	var stamp:float=-10.
	var clock:float=0.

	func input(gas:float,turn:float,slide:=false,boost:=false,use:=false,back:=false)->void:
		pedal=gas
		steer=turn
		hop=slide
		burst=boost
		action=use
		reverse=back

	func release()->void:
		input(.0,.0)
		boost_request=-1.
		item_request=-1.
		hop_was_down=false

var lead:=Seat.new()
var partner:Seat

func player(i:int)->Seat:
	if i==0:return lead
	return partner if partner and partner.slot==i else null

func finished()->bool:
	return lead.completed>=LAPS and (not partner or partner.completed>=LAPS)

const LAPS:=3
const H:=1./60.
const NOSE:=1.21
var items:=preload("items.gd").new()
const GRAVITY:=25.8
const HOP_IMPULSE:=3.34
const HOP_COOLDOWN:=.67
const HOP_SPEED:=4.
const Verges:=preload("verges.gd")
const TOW_TIME:=1.25
const REJOIN:=1.3
var verges:Verges
var pilots:=preload("pilots.gd").new()
var difficulty:=1
# Positive during the fall, negative during a rolling, contact-free rejoin.
var out_time:=PackedFloat64Array()
var edge:=PackedInt32Array()
var water:=PackedFloat64Array()
var bank_depth:=PackedFloat64Array()
var wash:=PackedFloat64Array()
var finish_at:=PackedFloat64Array()
var rescues:=PackedInt32Array()
var grit:=.0
var slide_side:float:
	get:return lead.slide_side
	set(value):lead.slide_side=value
# Short buffers only cover a held item, an already-earned charge or
# the final fraction of the countdown. Never fire a future pickup.
var boost_request:float:
	get:return lead.boost_request
	set(value):lead.boost_request=value
var item_request:float:
	get:return lead.item_request
	set(value):lead.item_request=value
var last_bank:float:
	get:return lead.last_bank
var photo_gap:=INF
const GRID:=[4,2,3,0,1,5,6,7,8,9,10,11]
var grid:=PackedInt32Array(GRID)
# Same roster order as trail_racers.gd. Each kart travels with its driver.
# Straight speed, engine response, steering bite and drift charge. A fast
# top gear trades away pull out of turns. Tuning applies to every seat.
const TUNE:=[
	Vector4(1.,1.,1.,1.),          # Maple
	Vector4(.982,1.16,1.07,.992),   # June
	Vector4(1.027,.89,.94,1.018),   # Gus
	Vector4(.984,1.075,1.09,1.03), # Pip
	Vector4(1.007,.952,1.014,1.045),  # Vega
	Vector4(1.033,.885,.958,.94),  # Dash
	Vector4(.994,1.045,1.10,1.01), # Fern
	Vector4(.987,1.015,1.,1.14),   # Riff
	Vector4(.978,1.13,.975,1.105), # Mica
	Vector4(.999,1.09,.976,1.065), # Kip
	Vector4(1.005,.995,1.055,.975),# Scout
	Vector4(1.021,.955,.98,.935)   # Rio
]
const Transmission:=preload("drivetrain.gd")
var gears:Array[Transmission]=[]
var engine:=PackedFloat64Array()
var runout:=PackedFloat64Array()
var route:RefCounted
var automatic:bool:
	get:return lead.automatic
	set(value):lead.automatic=value
var time:=0.
var countdown:=2.85
var meters:=PackedFloat64Array()
var lane:=PackedFloat64Array()
var lateral:=PackedFloat64Array()
var speed:=PackedFloat64Array()
var slip:=PackedFloat64Array()
var jump:=PackedFloat64Array()
var flags:=PackedInt32Array()
var next_mark:=PackedInt32Array()
var laps:Array[float]:
	get:return lead.laps
	set(value):lead.laps=value
var completed:int:
	get:return lead.completed
	set(value):lead.completed=value
var lap_start:float:
	get:return lead.lap_start
	set(value):lead.lap_start=value
var rank:int:
	get:return lead.rank
	set(value):lead.rank=value
var finish_rank:int:
	get:return lead.finish_rank
	set(value):lead.finish_rank=value
var clock:float:
	get:return lead.clock
	set(value):lead.clock=value
var jump_time:=-2.
var land_time:=-2.
var last_landing:=Transform3D.IDENTITY
var drift:float:
	get:return lead.drift
	set(value):lead.drift=value
# The human HUD and control bindings read the same inventory as AI pilots.
var reserve:float:
	get:return items.bank[0]
	set(value):items.bank[0]=value
var pending:float:
	get:return items.pending[0]
var boost:float:
	get:return maxf(0.,items.boost_until[0]-time)
var power:int:
	get:return items.held[0]
	set(value):items.held[0]=value
var canopy:float:
	get:return items.canopy[0]-items.CANOPY_TIME
	set(value):items.canopy[0]=value+items.CANOPY_TIME
var firefly:float:
	get:return items.firefly[0]-items.FIREFLY_TIME
var stamp:float:
	get:return lead.stamp
	set(value):lead.stamp=value
var draft:=false
var contact:=0.
var section:=0
var changed:=0.
var events:Array[String]=lead.cues
var bell:=4
var hop_was_down:bool:
	get:return lead.hop_was_down
	set(value):lead.hop_was_down=value
var line_time:=0.
var trick:=false
var total:float
var branch:=PackedInt32Array()
var alternate:=false
var gust_open:=true
var window:float=0.
var jump_count:=0
var sand_count:=0
var branches:=PackedFloat64Array()

var dynamics:=preload("collisions.gd").new()
var loose:=PackedFloat64Array()
var hit:=PackedFloat64Array()
var skid:=PackedFloat64Array()
var landing:=PackedFloat64Array()
var brake:=PackedFloat64Array()
var turn_in:=PackedFloat64Array()
var wheel:=PackedFloat64Array()
var corner_g:=PackedFloat64Array()
var long_g:=PackedFloat64Array()
var yaw_vel:=PackedFloat64Array()
var yaw_offset:=PackedFloat64Array()
var heading:=PackedFloat64Array()
var air_height:=PackedFloat64Array()
var hop_height:=PackedFloat64Array()
var upspeed:=PackedFloat64Array()
var intention:=PackedFloat64Array()
var impact_side:=PackedFloat64Array()
var factor:=PackedFloat64Array()
var bound:=PackedFloat64Array()
var damp:=.0
var frost:=.0
var shock:=.0
var near_left:=.0
var near_right:=.0
var closing:=.0
var flyout:=.0
var touchdown:=.0

func _init(r:RefCounted) -> void:
	route=r
	verges=Verges.new(r)
	for data in [out_time,edge,water,bank_depth,wash,finish_at,rescues]:
		data.resize(DRIVERS)
	finish_at.fill(INF)
	total=route.length
	items.setup(route,route.supplies() if route.has_method("supplies") else [.25,.5,.75])
	flyout=route.chain(926.)
	touchdown=route.chain(969.)
	for data in [loose,hit,skid,landing,brake,turn_in,wheel,corner_g,long_g,yaw_vel,yaw_offset,heading,air_height,hop_height,upspeed,intention,impact_side,factor,bound]:
		data.resize(DRIVERS)
	engine.resize(DRIVERS)
	runout.resize(DRIVERS)
	bound.fill(4.28)
	factor.fill(1.)
	branches.append(route.paths[1][0])
	branches.append(route.paths[2][0])
	for i in DRIVERS:
		branch.append(0)
		gears.append(Transmission.new())
		var slot:int=GRID[i]
		meters.append(-4.2-3.4*floori(slot/2.))
		lane.append(1.9 if slot%2 else -1.9)
		lateral.append(0.)
		speed.append(0.)
		slip.append(0.)
		jump.append(-3.)
		flags.append(0)
		next_mark.append(0)
		intention[i]=lane[i]

# Preserve the wind shortcut when nobody has boosts. Read the approach
# speed from this course so a tight bend before the fork stays viable.
func jump_pace()->float:
	return clampf(route.limit(branches[1])*1.04,23.,37.5)

# Driving only keeps drafting and drift physics. There are no stockpiled
# charges, timed surges, or item pickups for any of the twelve drivers.
func set_boosts(allowed:bool)->void:
	items.boosts_enabled=allowed
	if allowed:return
	items.enabled=false
	items.clear_board(time)
	items.bank.fill(.0)
	items.pending.fill(.0)
	items.drift_work.fill(.0)
	items.drift_level.fill(0)
	items.kick_level.fill(0)
	items.kick_until.fill(-100.)
	items.kicked.fill(-100.)
	items.chasing.fill(0)
	items.boost_until.fill(-100.)
	items.spent.fill(-100.)
	items.banked.fill(-100.)
	items.paused_burst.fill(.0)
	runout.fill(.0)
	boost_request=-1.
	item_request=-1.

func back_row()->void:
	if time>.0 or grid[0]==11:return
	var last:=grid.find(11)
	grid[last]=grid[0]
	grid[0]=11
	for values in [meters,lane,intention]:
		var old:float=values[0]
		values[0]=values[last]
		values[last]=old
	meters[0]-=1.25
	rank=DRIVERS

# Select an existing kart and swap its starting spot with the one beside
# the first player. Grid shuffling must happen before the clock starts.
func add_player(character:int)->bool:
	if time>.0 or partner or character<0 or character>=DRIVERS:return false
	var slot:=posmod(character-pilots.driver,DRIVERS)
	if slot==0:return false
	var adjacent:=grid[0]^1
	var other:=grid.find(adjacent)
	for values in [grid,meters,lane,intention]:
		var old:Variant=values[slot]
		values[slot]=values[other]
		values[other]=old
	meters[slot]=meters[0]
	partner=Seat.new()
	partner.slot=slot
	partner.automatic=false
	partner.rank=adjacent+1
	return true

func tune(i:int)->Vector4:
	return TUNE[(pilots.driver+i)%DRIVERS]

func cue(i:int,id:String)->void:
	var seat:=player(i)
	if seat:seat.cues.append(id)

func _cross(i:int,prev:float,now:float)->void:
	var line:float=total*next_mark[i]/8.
	if prev<line and now>=line:
		next_mark[i]+=1
		if (next_mark[i]-1)%8==0:
			flags[i]+=1
			var crossing:=time-H+H*(line-prev)/maxf(.0001,now-prev)
			if flags[i]==LAPS+1:finish_at[i]=crossing
			var seat:=player(i)
			if seat:
				if flags[i]>1:
					seat.laps.append(crossing-seat.lap_start)
					seat.completed+=1
					seat.stamp=time
					if seat.completed>=LAPS:
						cue(i,"finish")
						seat.clock=crossing-countdown
					else:cue(i,"lap")
				seat.lap_start=crossing

func absent(i:int)->bool:
	# Split races keep running after either finish. Retired karts cannot
	# block the line, trade hits, refill, or tow a passing driver.
	return out_time[i]!=.0 or (partner!=null and is_finite(finish_at[i]))

func clean_slide(i:int)->bool:
	return not absent(i) and loose[i]<.45 and hit[i]<.1 and water[i]<.22 and items.stagger[i]<=time

func _width(kind:int)->float:
	match kind:
		Verges.LOOSE:return 5.25
		Verges.BANK:return 5.10
		Verges.FORD:return 5.2
		Verges.WATER,Verges.CLIFF:return 5.7
	return 4.32

func _fall(i:int)->void:
	out_time[i]=TOW_TIME
	rescues[i]+=1
	lane[i]=signf(lane[i])*bound[i]
	items.on_fall(i,time)
	gears[i].clear()
	for v in [engine,runout,lateral,speed,slip,turn_in,yaw_vel,yaw_offset,heading,skid,wheel,air_height,hop_height,upspeed,brake,landing,long_g,corner_g,hit,bank_depth,loose,water,wash]:
		v[i]=.0
	var seat:=player(i)
	if seat:
		seat.drift=.0
		seat.slide_side=.0
		seat.release()
		cue(i,"splash" if edge[i]==Verges.WATER else "drop")
	if not i:shock=.45

func _safe_gap(i:int,x:float)->float:
	var best:=INF
	for j in DRIVERS:
		if i==j or out_time[j]>.0 or branch[j]!=0 or (partner and is_finite(finish_at[j])):continue
		var dz:=fposmod(meters[j]-meters[i]+total*.5,total)-total*.5
		var dx:=lane[j]-x
		best=minf(best,dx*dx+dz*dz*.61)
	return best

func _rescue(i:int)->bool:
	if out_time[i]>.0:
		out_time[i]-=H
		if out_time[i]>1e-6:return true
		# Never award distance, backtrack across a checkpoint or retrigger
		# a pickup. Return at the same station, in the clearest lane.
		var space:=-1.
		for x:float in [.0,-2.38,2.38]:
			var score:=minf(25.,_safe_gap(i,x))
			if score>space:
				space=score
				lane[i]=x
		intention[i]=lane[i]
		out_time[i]=-REJOIN
		speed[i]=minf(12.,route.limit(meters[i])*.6)
		edge[i]=Verges.RAIL
		cue(i,"return")
		return true
	out_time[i]=minf(.0,out_time[i]+H)
	# No solid materialization inside a passing pack.
	if out_time[i]>-.001:
		out_time[i]=-.14 if _safe_gap(i,lane[i])<4.65 else .0
	return false

func _edge(i:int)->void:
	if out_time[i]>.0:return
	if not branch[i] and absf(lane[i])>=4.:
		edge[i]=verges.kind(meters[i],lane[i])
		bound[i]=_width(edge[i])
		if edge[i] in [Verges.WATER,Verges.CLIFF] and absf(lane[i])>=bound[i] and out_time[i]==.0:
			_fall(i)
			return
	bound[i]=verges.width(meters[i],lane[i],bound[i])
	var limit:=bound[i]
	if absf(lane[i])<=limit:return
	var side:=signf(lane[i])
	lane[i]=side*limit
	var scrape:=maxf(0.,lateral[i]*side)
	if scrape>2.6:
		gears[i].knock(scrape)
		hit[i]=minf(.82,scrape*.095)
		impact_side[i]=side
		yaw_vel[i]-=side*scrape*.12
		speed[i]=maxf(0.,speed[i]-scrape*.22)
		var seat:=player(i)
		if seat and time-seat.last_thud>.19:
			if not i:shock=hit[i]
			seat.last_thud=time
			cue(i,"bump")
	if scrape>0.:lateral[i]=-side*scrape*.28

func _land(i:int,strength:float)->void:
	landing[i]=strength
	if i==0:
		land_time=time
		last_landing=Transform3D(route.facing(meters[i],branch[i]),route.track(meters[i],branch[i],lane[i],.05))
	cue(i,"land")

func _drive(i:int,throttle:float,steer:float,assisted:bool,reverse:=false)->void:
	if absent(i) and _rescue(i):return
	var seat:=player(i)
	if not seat:throttle=pilots.throttle[i]
	if seat and not assisted and throttle<-.1 and items.aurora[i]>time:
		items._end_run(self,i,.0)
		runout[i]=.0
	var d:=meters[i]
	var q:=fposmod(d,total)
	if branch[i] and not route.on_path(d,branch[i]):branch[i]=0
	var path:=branch[i]
	var flying:=path==2 and q>=flyout and q<touchdown
	var c:float=route.bend(d+1.4,path)
	var setup:=tune(i)
	var old_speed:=speed[i]
	var old_lat:=lateral[i]
	var drifting:=seat.drift if seat else pilots.drift[i]
	hit[i]=maxf(0.,hit[i]-H*3.8)
	landing[i]=maxf(0.,landing[i]-H*4.5)
	var lane_width:=absf(lane[i])
	edge[i]=verges.kind(d,lane[i]) if not path and lane_width>2.7 else Verges.RAIL
	bound[i]=_width(edge[i])
	var off:=smoothstep(3.31,4.95,lane_width)
	var depth:=.0
	var bank:=.0
	if edge[i]==Verges.WATER or edge[i]==Verges.FORD:
		var shallows:=edge[i]==Verges.FORD
		depth=smoothstep(3.2 if shallows else 4.,5.35,lane_width)
		off*=.55
	elif edge[i]==Verges.BANK:
		bank=smoothstep(4.05,5.12,lane_width)
	if air_height[i]>.02:
		bank=.0
		depth=.0
	var was_wet:=water[i]>.11
	var banked:=bank_depth[i]>.12
	water[i]=move_toward(water[i],depth,.15)
	bank_depth[i]=move_toward(bank_depth[i],bank,.17)
	wash[i]=maxf(water[i],wash[i]-H*1.3)
	if seat and speed[i]>2. and not was_wet and water[i]>.11 and time-seat.last_wash>1.1:
		seat.last_wash=time
		cue(i,"ford")
	if seat and speed[i]>2. and not banked and bank_depth[i]>.12 and time-seat.last_bank>1.1:
		seat.last_bank=time
		cue(i,"powder" if frost>.5 else "gravel")
	var line_speed:float=route.limit(d+1.)
	if path:
		var g:float=route.sample(d,path,4)
		bound[i]=lerpf(4.32,2.5 if path==1 else 2.29,smoothstep(.0,24.,q-branches[path-1]))
		off=smoothstep(1.96,2.7,absf(lane[i]))
		if path==1:
			line_speed=29.4
			off=maxf(off,.19+.81*smoothstep(630.,644.,g)*(1.-smoothstep(681.,690.,g)))
		elif g<977.:line_speed=42.
	loose[i]=lerpf(loose[i],off,.28)
	# The drive wheels, steering and brakes draw on the same limited grip.
	# Shallow water pulls at the wheels even in dry weather. Wet rubber
	# takes a moment to bite again after leaving the wash.
	var conditions:=1.-.16*damp-.31*frost-.12*wash[i]-.06*grit
	var grip:=maxf(.27,(1.-.43*loose[i]-.19*drifting-.25*water[i])*conditions)
	var boosting:=items.boost_until[i]>time
	var lighting:=items.firefly[i]>time
	var sweeping:=items.gust_until[i]>time
	var running:=items.aurora[i]>time
	var spinning:=items.stagger[i]>time
	var blown:=items.blown[i]>time
	if not seat:items.earn(self,i,drifting>.22 and speed[i]>7.,c,throttle)
	var kicking:=items.kick_until[i]>time
	var pedal:=clampf(throttle,.0,1.)
	var squeeze:=clampf(-throttle,.0,1.)
	var stop:=squeeze
	# A digital button winds up the motor. The surge is independent of
	# throttle, so briefly lifting never wastes the charge. Braking wins.
	var burst:=0.
	if items.wake_until[i]>time:burst=4.45
	if lighting:burst=6.65
	if sweeping:burst=maxf(burst,8.4)
	if kicking:burst=maxf(burst,items.KICK_SPEED[items.kick_level[i]-1])
	if boosting:burst=10.35+minf(burst*.19,1.65)
	if running:burst=26.
	if spinning:burst=.0
	var gravity:float=route.facing(d,path).z.y*13.4
	var load_corner:=absf(c)
	var box:=gears[i]
	box.engage(old_speed,H,flying or hop_height[i]>.001)
	var tow:=box.slipstream(H,items.drafting[i]!=0,not spinning and not blown and not absent(i) and squeeze<.1 and loose[i]<.26 and old_speed>8.)
	var cross_slip:=box.line(H,c,lane[i],old_lat,drifting,loose[i])
	var planted:=not spinning and not blown and loose[i]<.18 and hit[i]<.22 and cross_slip<.78
	var tire_load:=box.load_tires(H,pedal,old_speed,planted)
	var straight:=smoothstep(22.,40.5,line_speed)
	var apex:=smoothstep(.16,.82,load_corner)
	var bite:=.31*(setup.z-1.)+.23*(setup.y-1.)
	var bias:=lerpf((setup.x-1.)*straight,bite,apex)
	var top:=Transmission.TOP*setup.x
	var cruise:=minf(top,line_speed*lerpf(1.02,Transmission.TOP/40.5,straight)*(1.+bias))
	var speed_limit:=cruise*(1.-(.05*damp+.115*frost)*load_corner)
	var push:=smoothstep(.99,1.47,old_speed/maxf(9.,speed_limit))*load_corner
	# Carry existing speed through a bend. A good line buys room for
	# momentum above the road plan, never a free impulse up to that pace.
	var flowing:=tire_load*(.42+.58*box.quality)
	var allowance:=(.75+4.85*box.quality+1.28*drifting*box.quality+3.45*flowing)*(1.-straight)
	var carry:=minf(allowance,maxf(.0,old_speed-speed_limit)*(.90+.069*flowing))
	# The ordinary road plan leaves room for a clean exit. Keep engine
	# torque available while unwinding the wheel after a long corner.
	var drive_out:=2.75*flowing*(1.-straight)*smoothstep(.12,.75,load_corner)
	carry=maxf(carry,drive_out)
	# A draft rewards getting on the gas to pass. Reduce its benefit
	# while a second source of acceleration is already active.
	var attack:=tow*smoothstep(.81,.995,pedal)
	var shelter:=attack*(3.95-.94*apex)*(1.-.80*smoothstep(.0,10.35,burst))
	var pace:=minf(top-speed_limit,carry+drifting*(.32+1.86*load_corner))+shelter
	if spinning:pace=.0
	# One charge still kicks hard. Take most of the racing speed from
	# the motor, and let existing overspeed roll out after the burst.
	var cap:=minf(burst,line_speed*(.72 if running else .236)+1.20)
	if burst>.0:runout[i]=minf(cap,maxf(.0,old_speed-speed_limit-pace))
	else:runout[i]=maxf(.0,runout[i]-H*(8.8+8.3*load_corner))
	var target:=speed_limit+pace+maxf(cap,runout[i])
	target*=1.-loose[i]*(.08 if running else .14 if boosting else .32)
	target+=gravity*.36
	engine[i]=move_toward(engine[i],pedal,H*(5.9*setup.y if pedal>engine[i] else 11.))
	var pull:=box.pull(old_speed,setup)+drive_out*.83
	# Lift at speed to shed a gear before the bend. Less engine drag at
	# walking pace still allows precise movement on a light trigger.
	var roll:=-3.92-.265*maxf(.0,old_speed)
	var drag:=roll*(1.-smoothstep(.1,.89,pedal))*smoothstep(.0,16.,old_speed)
	# Tuck in long enough to feel the pull before moving out to pass.
	pull+=attack*2.13*smoothstep(15.,32.,old_speed)
	var force:=lerpf(drag,pull,engine[i]) if pedal>.0 else roll
	if burst>.0:
		# A charge is extra pull, even during launch. Only a guided
		# recovery gets a full-speed slingshot out of first gear.
		var surge:=pull+7.9+10.7*smoothstep(22.,40.,old_speed)
		if running:surge=50.
		elif boosting:surge*=sqrt(setup.y)
		elif kicking:surge*=.44+.122*items.kick_level[i]
		else:surge*=.90
		force=maxf(force,surge)
	if spinning:force=minf(force,-1.8)
	elif blown:force=minf(force,2.8)
	if pedal>0. and pedal<1. and burst<=0.:
		var cruise_pace:=target*(1.-(.42+.13*straight)*(1.-pedal))
		force=minf(force,maxf(roll,(cruise_pace-old_speed)*3.))
	var impact:=box.contact_drag(H)
	if not running and impact>.0:
		force=lerpf(force,minf(force,-.73*old_speed),impact)
	if squeeze>.0:force=lerpf(roll,-40.,squeeze)
	var limit_gain:=5.35 if burst>.0 else lerpf(2.45,3.15,apex)
	var governor:=maxf(-35.,(target-old_speed)*limit_gain)
	if governor<force:
		force=governor
		stop=maxf(stop,clampf(-force/34.,.0,1.))
	if flying:
		force=.0
		stop=.0
	elif hop_height[i]>.001:force=gravity
	else:
		var tires:=clampf(1.055-.145*load_corner-.32*loose[i]-.11*push,.48,1.)
		force*=tires*lerpf(conditions,1.,.20 if force<.0 else .43)
		var scuff:=cross_slip*2.95+(1.-box.quality)*load_corner*4.80
		force+=gravity-(.81*water[i]+.86*bank_depth[i])*old_speed
		if not running:force-=scuff*smoothstep(13.,36.,old_speed)
	brake[i]=lerpf(brake[i],stop*smoothstep(0.,6.,speed[i]),.24)
	# Back up at recovery speed, retaining signed velocity for tire rotation
	# and collisions. Never back onto the airborne cut or shift in midair.
	var backing:=seat and not assisted and reverse and squeeze>.0 and path!=2 and not absent(i) and hop_height[i]<=.001
	if old_speed<.0 or (backing and old_speed<=.12):
		speed[i]=move_toward(old_speed,-4.9*squeeze if backing else .0,H*(8.8*grip if backing else 14.))
	elif seat and not assisted and old_speed<.02 and pedal==.0 and burst==.0 and not flying and hop_height[i]<=.001:
		speed[i]=.0
	else:speed[i]=clampf(old_speed+force*H,0.,Transmission.MAX_SPEED)
	var desired:=.0
	var rolloff:=smoothstep(.0,7.5,speed[i])
	if speed[i]<.0:rolloff=smoothstep(.0,4.9,-speed[i])
	if not seat or assisted:
		intention[i]=move_toward(intention[i],pilots.line[i],H*7.2)
		desired=clampf((intention[i]-lane[i])*3.6,-6.38,6.38)
		desired-=c*(.32+drifting*.8+loose[i]+push*1.6)
	else:
		# A little more lock at low speeds, finer control on the straight.
		# A held drift sets the rear loose. Brake to tuck the nose in,
		# relax or countersteer to widen the arc and unwind the slide.
		var lock:=lerpf(8.9,7.,smoothstep(14.,41.,speed[i]))
		var input:=steer*(.74+.26*absf(steer))
		desired=input*lock*(1.-.23*drifting)
		desired+=drifting*seat.slide_side*(1.79+2.8*squeeze)
		desired-=c*(2.78-1.25*drifting+push*2.5+1.03*(1.-conditions))
	if running:
		var aim:=clampf(c*1.22+(.0 if not seat or assisted else steer*1.25),-2.45,2.45)
		# Pick an open passing lane. The ordinary contact solver still
		# applies, including to traffic on the other side of a lap seam.
		var ahead:=20.
		var blocker:=-1
		for j in DRIVERS:
			if i==j or branch[j]!=path or absent(j):continue
			var gap:=fposmod(meters[j]-d,total)
			if gap<ahead and absf(lane[j]-aim)<2.19:
				ahead=gap
				blocker=j
		if blocker>=0:
			var side:=1. if lane[blocker]<0. else -1.
			if absf(lane[blocker])<.65:side=1. if lane[i]>=.0 else -1.
			aim=clampf(lane[blocker]+side*2.66,-2.95,2.95)
		if path:aim=clampf(aim,-1.23,1.23)
		var guide:=clampf((aim-lane[i])*5.4-lateral[i]*.36,-8.6,8.6)
		desired=lerpf(desired,guide,smoothstep(.0,.32,items.aurora[i]-time))
	if speed[i]<.0:desired=steer*minf(2.35,-speed[i]*.65)
	desired*=setup.z
	if spinning:desired*=.14
	if blown:desired*=.35
	var settle:=(14.+4.*squeeze-3.3*drifting)*setup.z
	turn_in[i]=lerpf(turn_in[i],desired*rolloff,H*settle)
	# Hold a small lateral safety margin when there is already a kart
	# alongside. Steering still wins over that margin if a player commits.
	if (assisted or not seat) and not running and speed[i]>5. and not flying and not absent(i):
		var clearance:float=5.9
		for j in DRIVERS:
			if j==i or path!=branch[j] or absent(j):continue
			var gap:=fposmod(meters[j]-d+total*.5,total)-total*.5
			if gap< -7.6 or gap>7.6:continue
			var x:=lane[j]-lane[i]
			if absf(x)>3.9:continue
			# Ease off a merge before the faster kart arrives. This only
			# limits a pilot's steering into a neighbouring lane.
			var approaching:=clampf(signf(gap)*(speed[i]-speed[j]),.0,16.)
			var advance:=1.-smoothstep(2.47,4.08,absf(gap)-.22*approaching)
			var difference:=signf(x)
			if absf(x)>.74 and turn_in[i]*difference>.0:
				var room:=maxf(.0,(absf(x)-1.93)*3.87)
				turn_in[i]=lerpf(turn_in[i],difference*minf(room,absf(turn_in[i])),advance*.96)
			if gap>1.92 and absf(x)<1.86 and speed[i]>speed[j]+.52:
				clearance=minf(clearance,gap-1.88)
		if clearance<3.6:speed[i]=maxf(0.,speed[i]-H*16.*(1.-smoothstep(.0,3.6,clearance)))
	var transfer:=clampf((turn_in[i]-old_lat)*9.7,-25.,25.)*grip
	if running:transfer=clampf((desired-old_lat)*17.,-49.,49.)
	if blown:transfer*=.21
	if spinning:transfer*=.38
	if flying:transfer=clampf(-old_lat*3.5+steer*5.,-6.,6.)
	elif bank_depth[i]>.0:
		transfer-=signf(lane[i])*bank_depth[i]*(36.+12.*frost)
	elif water[i]>.0:
		transfer-=water[i]*old_lat*1.75
	elif hop_height[i]>.0:transfer*=.1
	lateral[i]=clampf(lateral[i]+H*transfer,-10.,10.)
	# A protected run or a forced gust should not throw the kart off
	# an exposed edge. Normal driving can still cross it.
	if (running or blown) and absf(lane[i])>3.68 and lateral[i]*lane[i]>.0:
		lateral[i]*=.52
	lane[i]+=lateral[i]*H
	_edge(i)
	if out_time[i]>.0:return
	var yaw_rate:=clampf(atan2(lateral[i],maxf(speed[i],9.)),-.49,.49)
	if speed[i]<.0:yaw_rate=-yaw_rate
	var breakaway:=c*(.055+.35*drifting+.065*loose[i]+.13*push)
	if seat and not assisted:
		breakaway+=drifting*seat.slide_side*(.13+.065*stop)
	heading[i]=lerpf(heading[i],(yaw_rate+breakaway)*rolloff,H*(10.-drifting*3.1))
	yaw_vel[i]+=H*(-93.*yaw_offset[i]-11.4*yaw_vel[i])
	yaw_offset[i]=clampf(yaw_offset[i]+H*yaw_vel[i],-.224,.224)
	slip[i]=clampf(heading[i]+yaw_offset[i],-.59,.59)
	var angle:=c*.59+turn_in[i]*.065-(slip[i]-yaw_rate)*2.7
	wheel[i]=lerpf(wheel[i],clampf(angle,-1.,1.)*rolloff,.246)
	var tyre_slide:=absf(lateral[i]*cos(slip[i])-speed[i]*sin(slip[i]))
	var scrub:=.84*smoothstep(.93,7.,tyre_slide)+.26*brake[i]+.41*drifting+.24*hit[i]
	if boosting: scrub+=.19
	if d<30. and force>11.:scrub+=.55*(1.-smoothstep(3.,28.,d))
	skid[i]=lerpf(skid[i],minf(1.,scrub)*rolloff,.23)
	var travel:=sqrt(maxf(0.,speed[i]*speed[i]-lateral[i]*lateral[i]*.78))
	factor[i]=route.ratio(d,path,lane[i])
	meters[i]+=signf(speed[i])*H*travel/factor[i]
	for b in 2:
		if q<=branches[b] and q+meters[i]-d>branches[b]:
			var take:=not running and lane[i]<-.65 and (bool(pilots.fork[i]) if not seat else (alternate if assisted else true))
			if b==1:
				take=take and gust_open and ((boosting and speed[i]>17.) if items.boosts_enabled else speed[i]>=jump_pace())
			if take:
				branch[i]=b+1
				if i==0:
					if not b:sand_count+=1
					else:jump_count+=1
	if path==2:
		if q<flyout and q+meters[i]-d>=flyout:
			cue(i,"hop")
		if q<touchdown and q+meters[i]-d>=touchdown:
			_land(i,1.)
			items.charge(self,i,.65)
	if upspeed[i]!=0. or hop_height[i]>.0:
		hop_height[i]+=H*(upspeed[i]-GRAVITY*H*.5)
		upspeed[i]-=H*GRAVITY
		if hop_height[i]<=0.:
			_land(i,clampf(-upspeed[i]/6.,.2,1.))
			hop_height[i]=0.
			upspeed[i]=.0
	air_height[i]=hop_height[i]
	if path==2 and q+meters[i]-d>=flyout and q+meters[i]-d<touchdown:
		var u:float=clampf((meters[i]-d+q-flyout)/(touchdown-flyout),0.,1.)
		air_height[i]=2.05*(1.-u)+25.4*u*(1.-u)
	long_g[i]=lerpf(long_g[i],clampf((speed[i]-old_speed)*60./25.,-1.,1.),.14)
	var load:=c*speed[i]*speed[i]/540.+(lateral[i]-old_lat)*1.49
	corner_g[i]=lerpf(corner_g[i],clampf(load,-1.,1.),.17)

func _intent(seat:Seat)->void:
	if seat.completed>=LAPS:return
	var i:=seat.slot
	var s:=meters[i]
	var phase:=fposmod(s,total)
	var use_boost:=seat.burst
	var use_power:=seat.action
	var hop:=seat.hop
	seat.burst=false
	seat.action=false
	var corner:float=route.bend(s+3.,branch[i])
	var upcoming:float=route.bend(s+15.,branch[i])
	var assisted:=seat.automatic
	if assisted:
		seat.pedal=1.
		hop=absf(corner)>.36 and upcoming*corner>.07
		use_boost=items.bank[i]>=1. and items.boost_until[i]<=time and absf(upcoming)<.51 and absf(corner)<.39 and time-(items.firefly[i]-items.FIREFLY_TIME)>2.75
		if alternate and phase>branches[0]-144. and phase<branches[1]:
			use_boost=phase>branches[1]-17. and items.boost_until[i]<=time and items.bank[i]>=1.
		use_power=false
	if out_time[i]>.0:
		seat.hop_was_down=hop
		hop=false
	if absent(i) or assisted:
		seat.boost_request=-1.
		seat.item_request=-1.
	else:
		# The last few frames of a spin or a hop should not swallow
		# a press. Never buffer a held button past a pause or a tow.
		var locked:=maxf(items.stagger[i],items.aurora[i])
		if use_boost and items.bank[i]>=1. and locked>time:seat.boost_request=time+.21
		var can_refill:=items.held[i]!=items.SUN or items.bank[i]<3. or use_boost
		if use_power and can_refill and items.held[i]>=0 and (locked>time or (items.held[i] in [items.WEED,items.STONE] and air_height[i]>.03)):
			seat.item_request=time+.25
		use_boost=use_boost or seat.boost_request>=time
		use_power=use_power or (seat.item_request>=time and items.held[i]>=0)
	if use_boost:
		items.spend(self,i)
		if items.spent[i]==time:seat.boost_request=-1.
	if use_power:
		items.activate(self,i)
		if items.used[i]==time:seat.item_request=-1.
	if items.aurora[i]>time or items.stagger[i]>time:
		seat.hop_was_down=hop
		hop=false
	# Auto drive can slip the rear axle without jumping. Only a deliberate
	# player tap or the physical ramp should lift the tires off the ground.
	if not assisted and hop and not absent(i) and not seat.hop_was_down and branch[i]!=2 and time-jump[i]>HOP_COOLDOWN and speed[i]>HOP_SPEED:
		jump[i]=time
		upspeed[i]=HOP_IMPULSE
		cue(i,"hop")
	seat.hop_was_down=hop
	# Latch the turn on entry. Unwinding the stick or countersteering
	# controls the arc without cashing out halfway through the corner.
	if assisted or not hop or speed[i]<=7. or absent(i):seat.slide_side=.0
	elif seat.slide_side==.0 and absf(seat.steer)>.11:seat.slide_side=signf(seat.steer)
	var active:=hop and speed[i]>7. and not absent(i) and (seat.slide_side!=.0 or assisted)
	seat.drift=move_toward(seat.drift,1. if active else 0.,H*(4.95 if active else 3.83))
	items.earn(self,i,active,corner,seat.pedal)

func _standings(seat:Seat)->void:
	if seat.finish_rank>0:return
	var index:=seat.slot
	seat.rank=1
	for j in DRIVERS:
		if index==j:continue
		if seat.completed>=LAPS:
			if finish_at[j]<finish_at[index] or (partner and finish_at[j]==finish_at[index] and grid[j]<grid[index]):
				seat.rank+=1
			if index==0:photo_gap=minf(photo_gap,absf(finish_at[j]-finish_at[index]))
		elif meters[j]>meters[index] or (partner and meters[j]==meters[index] and grid[j]<grid[index]):
			seat.rank+=1
	if seat.completed>=LAPS:seat.finish_rank=seat.rank

func advance(throttle:=0.,steer:=0.,hop:=false,use_boost:=false,use_power:=false,reverse:=false)->void:
	events.clear()
	if partner:partner.cues.clear()
	if finished():return
	time+=H
	# Every driver has one opening boost. A late starter can save it for
	# the first pass instead of having to find an item first.
	if time==H and items.boosts_enabled:items.bank.fill(1.)
	var digit:=ceili(countdown-time)
	if digit<bell and digit>=0:
		bell=digit
		events.append("tick" if digit else "go")
	if time<countdown:
		if use_boost and not automatic and time>=countdown-.2:boost_request=countdown+.04
		if partner:
			if partner.burst and not partner.automatic and time>=countdown-.2:partner.boost_request=countdown+.04
			partner.burst=false
			partner.action=false
		return
	if completed<LAPS:clock=time-countdown
	if partner and partner.completed<LAPS:partner.clock=time-countdown
	items.tick(self)
	contact=maxf(0.,contact-H)
	shock=maxf(0.,shock-H*4.68)
	window=fposmod(time,4.)
	gust_open=window<3.1
	lead.input(throttle,steer,hop,use_boost,use_power,reverse)
	_intent(lead)
	if partner:_intent(partner)
	var prevs:=meters.duplicate()
	for i in DRIVERS:
		if partner and is_finite(finish_at[i]):continue
		var seat:=player(i)
		if seat:_drive(i,seat.pedal,seat.steer,seat.automatic,seat.reverse)
		else:_drive(i,.0,.0,true)
	dynamics.resolve(self)
	for i in DRIVERS:
		if partner and is_finite(finish_at[i]):continue
		_edge(i)
		if out_time[i]<=.0:_cross(i,prevs[i]+NOSE,meters[i]+NOSE)
	# Resolve every nose before either result. A racer can overtake just
	# beyond the finish line within the same simulation tick.
	_standings(lead)
	if partner:_standings(partner)
	items.collect(self,prevs)
	var now:int=route.section(maxf(0.,meters[0]))
	if now!=section:
		section=now
		changed=time

extends RefCounted
## Fixed-step arcade controller. Distances are unwrapped, so the finish plane
## and checkpoint sequence are independent of how often the circuit loops.
const DRIVERS:=12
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
var slide_side:=.0
var last_wash:=-10.
var last_bank:=-10.
var photo_gap:=INF
const GRID:=[4,2,3,0,1,5,6,7,8,9,10,11]
var route:RefCounted
var automatic:=true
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
var laps:Array[float]=[]
var completed:=0
var lap_start:=0.
var rank:=5
var finish_rank:=0
var clock:=0.
var jump_time:=-2.
var land_time:=-2.
var last_landing:=Transform3D.IDENTITY
var drift:=0.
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
	get:return items.canopy[0]-2.6
	set(value):items.canopy[0]=value+2.6
var firefly:float:
	get:return items.firefly[0]-2.25
var stamp:=-10.
var draft:=false
var contact:=0.
var section:=0
var changed:=0.
var events:Array[String]=[]
var bell:=4
var hop_was_down:=false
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
var last_thud:=-1.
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
	bound.fill(4.28)
	factor.fill(1.)
	branches.append(route.paths[1][0])
	branches.append(route.paths[2][0])
	for i in DRIVERS:
		branch.append(0)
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

func _call(id:String)->void:
	events.append(id)

func _cross(i:int,prev:float,now:float)->void:
	var line:float=total*next_mark[i]/8.
	if prev<line and now>=line:
		next_mark[i]+=1
		if (next_mark[i]-1)%8==0:
			flags[i]+=1
			var crossing:=time-H+H*(line-prev)/maxf(.0001,now-prev)
			if flags[i]==LAPS+1:finish_at[i]=crossing
			if i==0:
				if flags[0]>1:
					laps.append(crossing-lap_start)
					completed+=1
					stamp=time
					if completed>=LAPS:
						_call("finish")
						clock=crossing-countdown
					else:_call("lap")
				lap_start=crossing

func absent(i:int)->bool:
	return out_time[i]!=.0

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
	for v in [lateral,speed,slip,turn_in,yaw_vel,yaw_offset,heading,skid,wheel,air_height,hop_height,upspeed,brake,landing,long_g,corner_g,hit,bank_depth,loose,water,wash]:
		v[i]=.0
	if not i:
		drift=.0
		slide_side=.0
		shock=.45
		_call("splash" if edge[i]==Verges.WATER else "drop")

func _safe_gap(i:int,x:float)->float:
	var best:=INF
	for j in DRIVERS:
		if i==j or out_time[j]>.0 or branch[j]!=0:continue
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
		if not i:_call("return")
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
		hit[i]=minf(.82,scrape*.095)
		impact_side[i]=side
		yaw_vel[i]-=side*scrape*.12
		speed[i]=maxf(0.,speed[i]-scrape*.22)
		if not i and time-last_thud>.19:
			shock=hit[i]
			last_thud=time
			_call("bump")
	if scrape>0.:lateral[i]=-side*scrape*.28

func _land(i:int,strength:float)->void:
	landing[i]=strength
	if i==0:
		land_time=time
		last_landing=Transform3D(route.facing(meters[i],branch[i]),route.track(meters[i],branch[i],lane[i],.05))
		_call("land")

func _drive(i:int,throttle:float,steer:float,assisted:bool,reverse:=false)->void:
	if absent(i) and _rescue(i):return
	if i:throttle=pilots.throttle[i]
	var d:=meters[i]
	var q:=fposmod(d,total)
	if branch[i] and not route.on_path(d,branch[i]):branch[i]=0
	var path:=branch[i]
	var flying:=path==2 and q>=flyout and q<touchdown
	var c:float=route.bend(d+1.4,path)
	var old_speed:=speed[i]
	var old_lat:=lateral[i]
	var drifting:=drift if not i else pilots.drift[i]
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
	if not i and speed[i]>2. and not was_wet and water[i]>.11 and time-last_wash>1.1:
		last_wash=time
		_call("ford")
	if not i and speed[i]>2. and not banked and bank_depth[i]>.12 and time-last_bank>1.1:
		last_bank=time
		_call("powder" if frost>.5 else "gravel")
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
	var active_wake:=items.firefly[i]>time or items.wake_until[i]>time
	if i:items.earn(self,i,drifting>.22 and speed[i]>7.,c)
	var pedal:=clampf(throttle,.0,1.)
	var squeeze:=clampf(-throttle,.0,1.)
	var stop:=squeeze
	var boost_pace:=(10.4 if boosting else .0)+(4. if active_wake else .0)+(9. if items.aurora[i]>time else .0)
	var gravity:float=route.facing(d,path).z.y*13.4
	var load_corner:=absf(c)
	var speed_limit:=line_speed*(.983-(.05*damp+.115*frost)*load_corner)
	var push:=smoothstep(.97,1.30,old_speed/maxf(9.,speed_limit))*load_corner
	var pace:=1.65*drifting+(.94 if items.drafting[i] else .0)+boost_pace
	var target:=minf(speed_limit+pace,line_speed*(1.135 if line_speed<26. else 1.34))
	target*=1.-loose[i]*(.12 if boosting else .30)
	target+=gravity*.36
	var accel:=26. if boost_pace>.0 else 16.9
	if items.stagger[i]>time:accel=2.
	var roll:=-5.2-.13*old_speed
	# At low speed a little pedal should pull away, even from rest.
	var drag:=roll*lerpf(1.,smoothstep(.0,18.,old_speed),smoothstep(.0,.08,pedal))
	var force:=lerpf(drag,accel,pedal)
	if squeeze>.0:force=lerpf(roll,-37.8,squeeze)
	# A compliant speed envelope lets a late braker overshoot the apex.
	# It also leaves enough intervention to keep a novice on a hairpin.
	var governor:=maxf(-32.,(target-old_speed)*3.15)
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
		force+=gravity-(.67*water[i]+.82*bank_depth[i])*old_speed
	brake[i]=lerpf(brake[i],stop*smoothstep(0.,6.,speed[i]),.24)
	# Back up at recovery speed, retaining signed velocity for tire rotation
	# and collisions. Never back onto the airborne cut or shift in midair.
	var backing:=not i and not assisted and reverse and squeeze>.0 and path!=2 and not absent(i) and hop_height[i]<=.001
	if old_speed<.0 or (backing and old_speed<=.12):
		speed[i]=move_toward(old_speed,-4.9*squeeze if backing else .0,H*(8.8*grip if backing else 14.))
	elif not i and not assisted and old_speed<.02 and pedal==.0 and not flying and hop_height[i]<=.001:
		speed[i]=.0
	else:speed[i]=clampf(old_speed+force*H,0.,56.)
	var desired:=.0
	var rolloff:=smoothstep(.0,7.5,speed[i])
	if speed[i]<.0:rolloff=smoothstep(.0,4.9,-speed[i])
	if i or assisted:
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
		desired+=drifting*slide_side*(1.79+2.8*squeeze)
		desired-=c*(2.78-1.25*drifting+push*2.5+1.03*(1.-conditions))
	if speed[i]<.0:desired=steer*minf(2.35,-speed[i]*.65)
	var settle:=14.+4.*squeeze-3.3*drifting
	turn_in[i]=lerpf(turn_in[i],desired*rolloff,H*settle)
	# Hold a small lateral safety margin when there is already a kart
	# alongside. Steering still wins over that margin if a player commits.
	if (assisted or i) and speed[i]>5. and not flying and not absent(i):
		var clearance:float=5.9
		for j in DRIVERS:
			if j==i or path!=branch[j] or absent(j):continue
			var gap:=fposmod(meters[j]-d+total*.5,total)-total*.5
			if gap< -2.53 or gap>6.68:continue
			var x:=lane[j]-lane[i]
			if absf(x)>3.9:continue
			var advance:=clampf((3.45-absf(gap))/1.65,.0,1.)
			var difference:=signf(x)
			if absf(x)>1.25 and turn_in[i]*difference>.0:
				var room:=maxf(.0,(absf(x)-2.13)*3.05)
				turn_in[i]=lerpf(turn_in[i],difference*minf(room,absf(turn_in[i])),advance*.64)
			if gap>1.92 and absf(x)<1.86 and speed[i]>speed[j]+.52:
				clearance=minf(clearance,gap-1.88)
		if clearance<3.6:speed[i]=maxf(0.,speed[i]-H*16.*(1.-smoothstep(.0,3.6,clearance)))
	var transfer:=clampf((turn_in[i]-old_lat)*9.7,-25.,25.)*grip
	if flying:transfer=clampf(-old_lat*3.5+steer*5.,-6.,6.)
	elif bank_depth[i]>.0:
		transfer-=signf(lane[i])*bank_depth[i]*(36.+12.*frost)
	elif water[i]>.0:
		transfer-=water[i]*old_lat*1.75
	elif hop_height[i]>.0:transfer*=.1
	lateral[i]=clampf(lateral[i]+H*transfer,-10.,10.)
	lane[i]+=lateral[i]*H
	_edge(i)
	if out_time[i]>.0:return
	var yaw_rate:=clampf(atan2(lateral[i],maxf(speed[i],9.)),-.49,.49)
	if speed[i]<.0:yaw_rate=-yaw_rate
	var breakaway:=c*(.055+.35*drifting+.065*loose[i]+.13*push)
	if not i and not assisted:
		breakaway+=drifting*slide_side*(.13+.065*stop)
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
			var take:=lane[i]<-.65 and (bool(pilots.fork[i]) if i else (alternate if assisted else true))
			if b==1:
				if not i:take=take and boost>0. and gust_open and speed[i]>17.
				else:take=take and boosting and gust_open and speed[i]>17.
			if take:
				branch[i]=b+1
				if i==0:
					if not b:sand_count+=1
					else:jump_count+=1
	if path==2:
		if q<flyout and q+meters[i]-d>=flyout:
			if not i:_call("hop")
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

func advance(throttle:=0.,steer:=0.,hop:=false,use_boost:=false,use_power:=false,reverse:=false)->void:
	events.clear()
	time+=H
	if completed>=LAPS:return
	var digit:=ceili(countdown-time)
	if digit<bell and digit>=0:
		bell=digit
		_call("tick" if digit else "go")
	if time<countdown:return
	clock=time-countdown
	items.tick(self)
	contact=maxf(0.,contact-H)
	shock=maxf(0.,shock-H*4.68)
	var s:=meters[0]
	var phase:=fposmod(s,total)
	window=fposmod(time,4.)
	gust_open=window<3.1
	var corner:float=route.bend(s+3.,branch[0])
	var upcoming:float=route.bend(s+15.,branch[0])
	var assisted:=automatic
	if assisted:
		throttle=1.
		hop=absf(corner)>.36 and upcoming*corner>.07
		use_boost=reserve>=1. and boost<=0. and absf(upcoming)<.51 and absf(corner)<.39 and time-firefly>2.75
		if alternate and phase>branches[0]-144. and phase<branches[1]:
			use_boost=phase>branches[1]-17. and boost<=0. and reserve>=1.
		use_power=false
	if out_time[0]>.0:
		hop_was_down=hop
		hop=false
	if use_boost:items.spend(self,0)
	if use_power:items.activate(self,0)
	# Auto drive can slip the rear axle without jumping. Only a deliberate
	# player tap or the physical ramp should lift the tires off the ground.
	if not assisted and hop and not absent(0) and not hop_was_down and branch[0]!=2 and time-jump[0]>HOP_COOLDOWN and speed[0]>HOP_SPEED:
		jump[0]=time
		upspeed[0]=HOP_IMPULSE
		_call("hop")
	hop_was_down=hop
	# Latch the turn on entry. Unwinding the stick or countersteering
	# controls the arc without cashing out halfway through the corner.
	if assisted or not hop or speed[0]<=7. or absent(0):slide_side=.0
	elif slide_side==.0 and absf(steer)>.11:slide_side=signf(steer)
	var active:=hop and speed[0]>7. and not absent(0) and (slide_side!=.0 or assisted)
	drift=move_toward(drift,1. if active else 0.,H*(4.95 if active else 3.83))
	items.earn(self,0,active,corner)
	var prevs:=meters.duplicate()
	for i in DRIVERS:_drive(i,throttle,steer,assisted,reverse)
	dynamics.resolve(self)
	rank=1
	for i in DRIVERS:
		_edge(i)
		if i and meters[i]>meters[0]:rank+=1
		if out_time[i]<=.0:_cross(i,prevs[i]+NOSE,meters[i]+NOSE)
	# Resolve all noses before assigning places. Within one tick a faster
	# trailing kart can end up farther ahead but still cross the stripe later.
	if completed>=LAPS:
		finish_rank=1
		for i in range(1,DRIVERS):
			if finish_at[i]<finish_at[0]:finish_rank+=1
			photo_gap=minf(photo_gap,absf(finish_at[i]-finish_at[0]))
		rank=finish_rank
	items.collect(self,prevs)
	var now:int=route.section(maxf(0.,meters[0]))
	if now!=section:
		section=now
		changed=time

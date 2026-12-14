extends RefCounted
## Fixed-step arcade controller. Distances are unwrapped, so the finish plane
## and checkpoint sequence are independent of how often the circuit loops.
const DRIVERS:=12
const LAPS:=3
const H:=1./60.
const NOSE:=1.21
var items:=preload("items.gd").new()
const GRAVITY:=25.8
const BASE_PACE:=[0.,1.01,1.24,1.76,1.43,.33,.81,.37,-.25,-.42,-.57,-.91]
const LAUNCH:=[0.,-.41,-.17,.11,.25,.2,.24,-.21,.41,.3,-.29,-.13]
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
var pass_lane:=PackedFloat64Array()
var intention:=PackedFloat64Array()
var keep_until:=PackedFloat64Array()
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
	total=route.length
	items.setup(route,route.supplies() if route.has_method("supplies") else [.25,.5,.75])
	flyout=route.chain(926.)
	touchdown=route.chain(969.)
	for data in [loose,hit,skid,landing,brake,turn_in,wheel,corner_g,long_g,yaw_vel,yaw_offset,heading,air_height,hop_height,upspeed,pass_lane,intention,keep_until,impact_side,factor,bound]:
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
			if i==0:
				var crossing:=time-H+H*(line-prev)/maxf(.0001,now-prev)
				if flags[0]>1:
					laps.append(crossing-lap_start)
					completed+=1
					stamp=time
					if completed>=LAPS:
						_call("finish")
						clock=crossing-countdown
						finish_rank=rank
					else:_call("lap")
				lap_start=crossing

# A driver looks through the corner before deciding whether to pull outside
# or cut in. Commit for a moment to an overtake instead of weaving each tick.
func _line(i:int,curve:float,preview:float)->float:
	var d:=meters[i]
	var seat:=1. if GRID[i]%2 else -1.
	var pick:=fposmod(d,total)
	if branch[i]:
		return clampf(seat*1.02+curve*.63,-1.78,1.78)
	for mark in branches:
		if pick>mark-49. and pick<=mark:
			var inside:=alternate if not i else i%3==1
			return -2.04 if inside else 1.85
	var aim:=seat*(.93 if i==0 else 1.36)+.81*sin(d*.019+2.07*i)+.26*cos(d*.047+i)
	if not i:aim=.7*sin(d*.022-.79)+.52*cos(d*.05)
	aim+=curve*2.23-preview*1.04
	if d<9.:return seat*1.91
	var closest:=13.
	var ahead:=-1
	for j in DRIVERS:
		if i==j or branch[i]!=branch[j]:continue
		var gap:=fposmod(meters[j]-d+total*.5,total)-total*.5
		if gap<.38 or gap>closest:continue
		if absf(lane[j]-lane[i])>2.27 and absf(aim-lane[j])>1.65:continue
		if gap>4.1 and speed[i]<speed[j]-.36:continue
		closest=gap
		ahead=j
	if ahead!=-1 and time>=keep_until[i] and speed[i]>7.:
		var x:=lane[ahead]
		var best:=-INF
		var passing:=aim
		for side in [-1.,1.]:
			var candidate:=clampf(x+side*2.53,-3.76,3.76)
			var score:=minf(absf(candidate-x),2.3)*1.31-absf(candidate-lane[i])*.36-absf(candidate-aim)*.23
			for j in DRIVERS:
				if j==i or j==ahead or branch[j]!=0:continue
				var gap:=meters[j]-d
				if gap< -5. or gap>closest+4.:continue
				score-=maxf(0.,2.4-absf(candidate-lane[j]))*.87
			if score>best:
				best=score
				passing=candidate
		keep_until[i]=time+.79+.037*(i%5)
		pass_lane[i]=passing
	if time<keep_until[i]:aim=lerpf(aim,pass_lane[i],smoothstep(0.,.19,keep_until[i]-time))
	if items.enabled and items.held[i]<0:
		var ri:=items.row[i]%items.stations.size()
		var distance:float=items.stations[ri]*total-pick
		if distance>0. and distance<35.:
			var cost:=INF
			var target:=aim
			for col in range(ri*4,ri*4+4):
				var g:=items.gates[col]
				if g.ready>time+distance/maxf(6.,speed[i]):continue
				var score:=absf(g.x-lane[i])*.45+absf(g.x-aim)*.32
				for j in DRIVERS:
					if i==j:continue
					var gap:=meters[j]-d
					if gap>0. and gap<16. and absf(lane[j]-g.x)<1.25:score+=2.1
				if score<cost:
					target=g.x
					cost=score
			aim=lerpf(aim,target,.85*(1.-smoothstep(21.,35.,distance)))
	return clampf(aim,-3.7,3.7)

func _edge(i:int)->void:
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

func _drive(i:int,throttle:float,steer:float,assisted:bool)->void:
	var d:=meters[i]
	var q:=fposmod(d,total)
	if branch[i] and not route.on_path(d,branch[i]):branch[i]=0
	var path:=branch[i]
	var flying:=path==2 and q>=flyout and q<touchdown
	var c:float=route.bend(d+1.4,path)
	var near:float=route.bend(d+clampf(speed[i]*.32,4.,12.),path)
	var preview:float=route.bend(d+clampf(speed[i]*.88,11.,29.),path)
	var old_speed:=speed[i]
	var old_lat:=lateral[i]
	var drifting:=drift if not i else smoothstep(.39,.88,absf(c))*(.28+.07*(i%4))
	hit[i]=maxf(0.,hit[i]-H*3.8)
	landing[i]=maxf(0.,landing[i]-H*4.5)
	bound[i]=4.32
	var off:=smoothstep(3.18,4.5,absf(lane[i]))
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
	var grip:=(1.-.41*loose[i]-.27*drifting)*(1.-.15*damp-.23*frost)
	var boosting:=items.boost_until[i]>time
	var active_wake:=items.firefly[i]>time or items.wake_until[i]>time
	if i:items.earn(self,i,drifting>.22 and speed[i]>7.,c)
	# Longitudinal grip is shared with cornering. Coasting keeps momentum
	# and the grade affects both throttle response and the braking distance.
	var pace:float=BASE_PACE[i]
	var accel:=16.9
	if i:
		accel=16.5+LAUNCH[i]*3.3
		pace+=1.3*sin(d*.015+i*3.02)+.71*cos(time*1.24+i*1.88)
	pace+=1.61*drifting+(.94 if items.drafting[i] else .0)
	if active_wake:pace+=4.
	if boosting:pace+=10.4
	if items.aurora[i]>time:pace+=9.
	if boosting or active_wake or items.aurora[i]>time:accel=26.
	if items.stagger[i]>time:accel=2.
	var target:=minf(line_speed*.95+pace,line_speed*(1.097 if line_speed<26. else 1.34))
	var gravity:float=route.facing(d,path).z.y*13.4
	target*=1.-loose[i]*(.095 if boosting else .294)
	target+=gravity*.36
	if not i and throttle<=0.:target=0.
	var stop:=.0
	var force:=clampf((target-speed[i])*3.9,-34.,accel)
	if not i and throttle<=0.:
		force=-38. if throttle<0. else -5.2-.13*speed[i]
	if force< -3.:stop=clampf(-force/28.,0.,1.) if throttle!=0. or i else .0
	if flying:
		force=0.
		stop=0.
	elif hop_height[i]>.001:force=gravity
	else:
		var tire_budget:=clampf(1.06-.13*absf(c)-.29*loose[i],.5,1.)
		force=force*tire_budget+gravity
	brake[i]=lerpf(brake[i],stop*smoothstep(0.,6.,speed[i]),.24)
	speed[i]=clampf(old_speed+force*H,0.,56.)
	# A kart takes time to set its tires. A drift frees the rear axle,
	# widens the exit, and gives the player a chance to countersteer.
	var desired:=.0
	var rolloff:=smoothstep(.0,7.5,speed[i])
	if i or assisted:
		var goal:=_line(i,near,preview)
		intention[i]=move_toward(intention[i],goal,H*7.2)
		desired=clampf((intention[i]-lane[i])*3.6,-6.38,6.38)
	else:
		desired=steer*(8.1+1.8*drifting)
	desired-=c*(.32+drifting*.8+loose[i]*1.05) if i or assisted else c*(2.95-1.81*drifting)
	turn_in[i]=lerpf(turn_in[i],desired*rolloff,H*12.)
	# Hold a small lateral safety margin when there is already a kart
	# alongside. Steering still wins over that margin if a player commits.
	if (assisted or i) and speed[i]>5. and not flying:
		var clearance:float=5.9
		for j in DRIVERS:
			if j==i or path!=branch[j]:continue
			var gap:=meters[j]-d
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
	if flying:transfer=clampf(-old_lat*3.5,-6.,6.)
	elif hop_height[i]>.0:transfer*=.1
	lateral[i]=clampf(lateral[i]+H*transfer,-10.,10.)
	lane[i]+=lateral[i]*H
	_edge(i)
	var yaw_rate:=clampf(atan2(lateral[i],maxf(speed[i],9.)),-.49,.49)
	var breakaway:=c*(.052+.357*drifting+.048*loose[i])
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
	meters[i]+=H*travel/factor[i]
	for b in 2:
		if q<=branches[b] and q+meters[i]-d>branches[b]:
			var take:=lane[i]<-.65 if not i and not assisted else (alternate if i==0 else i%3==1)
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

func advance(throttle:=0.,steer:=0.,hop:=false,use_boost:=false,use_power:=false)->void:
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
	if use_boost:items.spend(self,0)
	if use_power:items.activate(self,0)
	# Auto drive can slip the rear axle without jumping. Only a deliberate
	# player tap or the physical ramp should lift the tires off the ground.
	if not assisted and hop and not hop_was_down and branch[0]!=2 and time-jump[0]>.67 and speed[0]>4.:
		jump[0]=time
		upspeed[0]=3.34
		_call("hop")
	hop_was_down=hop
	var active:=hop and speed[0]>7. and (absf(steer)>.07 or assisted)
	drift=move_toward(drift,1. if active else 0.,H*(4.95 if active else 3.83))
	items.earn(self,0,active,corner)
	var prevs:=meters.duplicate()
	for i in DRIVERS:_drive(i,throttle,steer,assisted)
	dynamics.resolve(self)
	rank=1
	for i in DRIVERS:
		_edge(i)
		if i and meters[i]>meters[0]:rank+=1
		_cross(i,prevs[i]+NOSE,meters[i]+NOSE)
	items.collect(self,prevs)
	var now:int=route.section(maxf(0.,meters[0]))
	if now!=section:
		section=now
		changed=time

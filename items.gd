extends RefCounted
## Supply and Momentum share the 60 Hz race clock. No camera, visibility,
## animation or human-driver condition is needed to earn or deploy a badge.
const Verges:=preload("verges.gd")
const COUNT:=12
const STEP:=1./60.
const RETURN:=.15
const REACH:=1.60
const BOOST_TIME:=1.38
# Seconds of powered road driving per cell, starting with an empty bank.
# Restore the next usable boost first, then give the driver room to save.
const ROAD_SECONDS:=[5.5,8.,12.]
# Effective seconds on a loaded tire, then the duration and speed of
# each release. This meter works even when all three bank cells are full.
const DRIFT_COST:=[.29,.69,1.16]
const KICK_TIME:=[.36,.68,1.06]
const KICK_SPEED:=[4.3,6.7,9.25]
const CANOPY_TIME:=4.1
const FIREFLY_TIME:=2.35
const GUST_TIME:=.67
const MAX_RUN:=14.5
const COLUMNS:=[-3.48,-1.16,1.16,3.48]
enum {CANOPY, FIREFLY, GUST, STONE, WEED, AURORA, SUN}
const SOUNDS:=["canopy","firefly","gust","stone","weed","aurora","sun"]
var enabled:=true
var boosts_enabled:=true
var held:=PackedInt32Array()
var kind:=PackedInt32Array()
var row:=PackedInt32Array()
var bank:=PackedFloat64Array()
var pending:=PackedFloat64Array()
var drift_work:=PackedFloat64Array()
var drift_level:=PackedInt32Array()
var kick_level:=PackedInt32Array()
var kicked:=PackedFloat64Array()
var kick_until:=PackedFloat64Array()
var _last_bend:=PackedFloat64Array()
var drafting:=PackedByteArray()
var chasing:=PackedByteArray()
var midfield:=.0
var banked:=PackedFloat64Array()
var spent:=PackedFloat64Array()
var boost_until:=PackedFloat64Array()
var canopy:=PackedFloat64Array()
var firefly:=PackedFloat64Array()
var aurora:=PackedFloat64Array()
var wake_until:=PackedFloat64Array()
var protected_until:=PackedFloat64Array()
var blocked:=PackedFloat64Array()
var tagged:=PackedFloat64Array()
var caught:=PackedFloat64Array()
var used:=PackedFloat64Array()
var gust_until:=PackedFloat64Array()
var last_trail:=PackedFloat64Array()
var stagger:=PackedFloat64Array()
var blown:=PackedFloat64Array()
var spin_side:=PackedFloat64Array()
var paused_burst:=PackedFloat64Array()
var run_start:=PackedFloat64Array()
var next_run:=PackedFloat64Array()
var tags_by:=PackedInt32Array()
var shoves_by:=PackedInt32Array()
var last_result:=-100.
var result_target:=-1
var result_item:=-1
var result_count:=0
var breeze:=PackedInt32Array()
var gates:Array[Dictionary]=[]
var catches:Array[Dictionary]=[]
var trails:Array[Dictionary]=[]
var rolls:Array[Dictionary]=[]
var pops:Array[Dictionary]=[]
var serial:=0
var stations:Array
var pickups:=PackedInt32Array()
var uses:=PackedInt32Array()
var effects:=PackedInt32Array()
var boosts:=PackedInt32Array()
var total_blocks:=0
var total_wakes:=0
var total_tags:=0
var total_gusts:=0
var total_bounces:=0

# One private random stream per seat. A missed row or another driver's
# pickup never advances your sequence. Normal races get a fresh seed.
var _random:Array[RandomNumberGenerator]=[]
var _last:=PackedInt32Array()
var _repeat:=PackedInt32Array()
var _dry:=PackedInt32Array()

func seed_draws(value:int)->void:
	var source:=RandomNumberGenerator.new()
	source.seed=value
	_random.clear()
	for i in COUNT:
		var stream:=RandomNumberGenerator.new()
		stream.seed=source.randi()
		_random.append(stream)
	for v in [_last,_repeat,_dry]:v.resize(COUNT)
	_last.fill(-1)
	_repeat.fill(0)
	_dry.fill(0)

# Relative weights in enum order. Aurora has its own gap test, so a
# tightly grouped twelfth place plays differently from an isolated one.
const FIRST:=[54.,3.,10.,0.,28.,0.,5.]
const FRONT:=[34.,10.,16.,16.,15.,0.,9.]
const MIDDLE:=[23.,19.,22.,17.,7.,0.,12.]
const CHASE:=[14.,28.,26.,14.,3.,0.,15.]
const TAIL:=[8.,43.,29.,8.,0.,0.,12.]

func _draw(r:RefCounted,i:int)->int:
	# Re-read unwrapped progress at contact, after driving and collisions.
	# This includes karts with a full slot, on another fork or a lap ahead.
	var field:PackedFloat64Array=r.meters.duplicate()
	field.sort()
	var progress:float=r.meters[i]
	var place:=1
	for other:float in field:
		if other>progress+.01:place+=1
	var gap:=maxf(.0,field[COUNT/2]-progress)
	var eligible:bool=place>6 and r.time>=next_run[i]
	var deep:bool=eligible and gap>=65.
	var odds:=.0
	if eligible:
		odds=(.075 if place>=10 else .015)*smoothstep(.0,18.,gap)
		odds+=smoothstep(13.,87.,gap)*(.44 if place<=8 else .61)
		if deep and _dry[i]>=2:odds=1.
	var result:=AURORA
	var roll:=_random[i].randf()
	if odds<=.0 or (odds<1. and roll>=odds):
		var pool:Array=FIRST if place==1 else FRONT if place<=3 else MIDDLE if place<=6 else CHASE if place<=9 else TAIL
		var weights:=PackedFloat32Array(pool)
		# A driver who spends often can still draw a spare at full
		# charge. When saving a full meter for a long stretch, favor
		# an immediately usable prize so a refill rarely blocks the slot.
		if bank[i]>=2.:
			var recent:=1.-smoothstep(5.,15.,r.time-spent[i])
			var spare:=lerpf(.025,.38,recent)
			weights[SUN]*=lerpf(.54,spare,smoothstep(2.,3.,bank[i]))
		if _last[i]>=0:weights[_last[i]]*=.32 if _repeat[i]==1 else .0
		result=_random[i].rand_weighted(weights)
	_dry[i]=_dry[i]+1 if deep and result!=AURORA else 0
	_repeat[i]=_repeat[i]+1 if _last[i]==result else 1
	_last[i]=result
	return result

func setup(route:RefCounted, fractions:Array):
	stations=fractions
	var source:=RandomNumberGenerator.new()
	source.randomize()
	seed_draws(source.randi())
	for v in [bank,paused_burst,pending,drift_work,drift_level,kick_level,held,kind,row,drafting,chasing,breeze,pickups,uses,boosts,spin_side,tags_by,shoves_by]:v.resize(COUNT)
	held.fill(-1)
	kind.fill(-1)
	effects.resize(SOUNDS.size())
	for v in [run_start,next_run,blown,banked,_last_bend,kicked,kick_until,spent,boost_until,canopy,firefly,aurora,wake_until,protected_until,blocked,tagged,caught,used,gust_until,last_trail,stagger]:
		v.resize(COUNT)
		v.fill(-100.)
	for index in stations.size():
		for col in 4:
			gates.append({"d":stations[index]*route.length,"path":0,"x":COLUMNS[col],"ready":-100.,"owner":-1,"turns":0})

# A tow keeps the badge and earned Momentum. Stop live effects immediately
# so a boosted exit cannot run through hazards during respawn. Already
# released stones, traps and trails still belong to the rest of the race.
func on_fall(i:int,t:float)->void:
	_clear_drift(i)
	kick_until[i]=t
	kicked[i]=-100.
	kick_level[i]=0
	paused_burst[i]=.0
	drafting[i]=0
	chasing[i]=0
	kind[i]=-1
	breeze[i]=0
	for timers in [blown,boost_until,canopy,firefly,aurora,wake_until,gust_until,protected_until,stagger]:
		timers[i]=t
	for stamp in [tagged,blocked,spent,used,banked]:stamp[i]=-100.

func charge(r:RefCounted,i:int,n:float,refill:=false)->void:
	if not boosts_enabled or r.absent(i):return
	if boost_until[i]>r.time and not refill:return
	var prev:=floori(bank[i])
	bank[i]=minf(3.,bank[i]+n)
	# A fractional tick can leave an exact fill just below the next cell.
	if absf(bank[i]-roundf(bank[i]))<1.e-9:bank[i]=roundf(bank[i])
	if floori(bank[i])>prev:
		banked[i]=r.time
		if r.player(i):
			for j in range(prev+1,floori(bank[i])+1):
				r.cue(i,"charge%d"%j)

func spend(r:RefCounted,i:int)->void:
	if not boosts_enabled or bank[i]<1. or r.absent(i) or aurora[i]>r.time or stagger[i]>r.time:return
	bank[i]-=1.
	spent[i]=r.time
	boost_until[i]=maxf(r.time,boost_until[i])+BOOST_TIME
	boosts[i]+=1
	r.cue(i,"boost")

func _clear_drift(i:int)->void:
	pending[i]=.0
	drift_level[i]=0
	drift_work[i]=.0
	_last_bend[i]=-100.

func _slide(r:RefCounted,i:int,sliding:bool,corner:float,pedal:float)->void:
	# Drift stages are independent of stored boosts. Charge only on
	# the road, in the turn direction latched at entry. Countersteering
	# is legal. Don't farm a straight or carry a charge to the next bend.
	if not r.clean_slide(i) or r.speed[i]<7. or r.branch[i]==2:
		_clear_drift(i)
		return
	if r.time-_last_bend[i]>.34 and drift_work[i]>.0:
		drift_level[i]=0
		drift_work[i]=.0
	if not sliding:
		var stage:=drift_level[i]
		if stage and pedal>=.0 and r.air_height[i]<.02:
			kicked[i]=r.time
			kick_level[i]=stage
			kick_until[i]=r.time+KICK_TIME[stage-1]
			r.cue(i,"drift_exit")
		if pending[i]>.0:charge(r,i,pending[i])
		_clear_drift(i)
		return
	var local:RefCounted=r.player(i)
	var aligned:bool=not local or local.automatic or local.slide_side*corner>.0
	var turn:=absf(corner)
	if not aligned or turn<.19 or r.air_height[i]>=.02:return
	_last_bend[i]=r.time
	var rate:float=r.tune(i).w*smoothstep(7.,17.,r.speed[i])
	drift_work[i]=minf(DRIFT_COST[2],drift_work[i]+STEP*rate*lerpf(.67,1.20,smoothstep(.19,.85,turn)))
	var stage:=drift_level[i]
	if stage<3 and drift_work[i]+.00001>=DRIFT_COST[stage]:
		drift_level[i]+=1
		r.cue(i,"drift%d"%(stage+1))
	if turn>.32 and boost_until[i]<=r.time:
		var weight:=lerpf(.48,1.,smoothstep(.32,.94,turn))
		var credit:float=(1.09+.20*smoothstep(.87,1.,turn))*rate*turn*weight
		pending[i]=minf(3.-bank[i],pending[i]+STEP*credit)

func earn(r:RefCounted,i:int,sliding:bool,corner:float,pedal:=1.)->void:
	chasing[i]=0
	if not boosts_enabled or r.absent(i) or stagger[i]>r.time or aurora[i]>r.time or blown[i]>r.time:
		_clear_drift(i)
		kick_until[i]=minf(r.time,kick_until[i])
		return
	if pedal<.0 or r.hit[i]>.38:kick_until[i]=minf(r.time,kick_until[i])
	var cashing:=pending[i]>.0
	if sliding or cashing or drift_work[i]>.0:_slide(r,i,sliding,corner,pedal)
	if boost_until[i]>r.time or bank[i]>=3.:return
	# Full gas earns Momentum even in clear air. An automatic speed limit
	# on a bend can light the brakes while the driver keeps the pedal down.
	# Keep the extra drift credit separate until the driver releases it.
	if pedal>=.999 and r.air_height[i]<.02 and r.loose[i]<.14 and r.clean_slide(i):
		var rolling:=smoothstep(5.,16.,r.speed[i])
		if rolling>.0:charge(r,i,STEP*rolling/ROAD_SECONDS[floori(bank[i])])
	if drafting[i] and not sliding and r.speed[i]>5. and r.air_height[i]<.02 and r.hit[i]<.08 and r.brake[i]<.5:charge(r,i,STEP*.263)
	# Add pursuit credit outside a draft. It only affects the meter.
	elif not sliding and not cashing and bank[i]<3. and midfield-r.meters[i]>46. and r.brake[i]<.1:
		if r.speed[i]>minf(24.,r.route.limit(r.meters[i])*.72) and r.air_height[i]<.02 and r.loose[i]<.08 and r.clean_slide(i):
			var pursuit:=smoothstep(46.,126.,midfield-r.meters[i])
			chasing[i]=1
			charge(r,i,STEP*(.095+.096*pursuit))

func _point(r:RefCounted,i:int)->Vector3:
	return r.route.track(r.meters[i],r.branch[i],r.lane[i])+Vector3.UP*r.hop_height[i]

func _forward(r:RefCounted,i:int)->Basis:
	return r.route.facing(r.meters[i],r.branch[i])*Basis(Vector3.UP,-r.slip[i])

func _pop(r:RefCounted,q:Vector3,k:int)->void:
	pops.append({"born":r.time,"kind":k,"pos":q})

func _ward(r:RefCounted,i:int)->bool:
	# A free grace interval or Aurora never consumes a shield.
	if protected_until[i]>r.time or aurora[i]>r.time:return true
	if canopy[i]>r.time:
		canopy[i]=r.time
		blocked[i]=r.time
		total_blocks+=1
		r.cue(i,"block")
		_pop(r,_point(r,i)+Vector3.UP*.78,CANOPY)
		return true
	return false

func _result(r:RefCounted,owner:int,victim:int,k:int)->void:
	if owner<0:return
	if k==GUST:shoves_by[owner]+=1
	else:tags_by[owner]+=1
	if owner!=0:return
	var same_wave:=k==GUST and result_item==GUST and last_result>=used[0]
	result_count=(result_count+1 if same_wave else 1)
	result_item=k
	result_target=victim
	last_result=r.time

# The chassis, contact box and wheels turn together. The velocity and
# follow camera remain in road coordinates during the spin.
func spin(i:int,t:float)->float:
	if t>=stagger[i] or spin_side[i]==.0:return .0
	var u:=clampf((t-tagged[i])/maxf(STEP,stagger[i]-tagged[i]),.0,1.)
	return spin_side[i]*TAU*lerpf(u,smoothstep(.0,1.,u),.59)

func _tag(r:RefCounted,i:int,side:float,k:int,owner:=-1)->void:
	if _ward(r,i):return
	tagged[i]=r.time
	protected_until[i]=r.time+2.
	stagger[i]=r.time+(.72 if k==STONE else .56)
	spin_side[i]=side
	r.speed[i]*=.48 if k==STONE else .58
	r.runout[i]=.0
	r.skid[i]=1.
	_result(r,owner,i,k)
	r.lateral[i]=clampf(r.lateral[i]+side*3.6,-8.,8.)
	r.yaw_vel[i]=side*.99
	r.hit[i]=.54
	r.impact_side[i]=-side
	total_tags+=1
	if not i:r.shock=.53
	r.cue(i,"tag")

# Soft aim only at release. Steer the stone through bends on this route,
# never at a racer on a different fork or behind the shooter. After the
# last few metres, a hop or a late change of line still beats it.
func _target(r:RefCounted,i:int)->int:
	var pick:=-1
	var best:=INF
	for j in COUNT:
		if j==i or r.absent(j) or r.branch[j]!=r.branch[i]:continue
		var gap:=fposmod(r.meters[j]-r.meters[i],r.total)
		if gap<.7 or gap>57.:continue
		var across:float=absf(r.lane[j]-r.lane[i])
		if across>minf(6.8,1.65+.29*gap):continue
		var price:=gap+across*1.22
		if price<best:
			pick=j
			best=price
	return pick

func _release(r:RefCounted,i:int,k:int)->void:
	var fast:=k==STONE
	var d:float=r.meters[i]+(1.62 if fast else -1.88)
	var x:float=r.lane[i]
	var path:int=r.branch[i]
	var target:=_target(r,i) if fast else -1
	var velocity:float=clampf(24.*sin(r.slip[i])+.39*r.lateral[i],-12.,12.) if fast else 1.25*cos(2.58*serial)
	if target>=0:
		var gap:=fposmod(r.meters[target]-d,r.total)
		velocity=clampf((r.lane[target]-x)*37./maxf(5.,gap),-11.,11.)
	serial+=1
	rolls.append({"id":serial,"owner":i,"kind":k,"born":r.time,"d":d,"x":x,"path":path,
	"dx":velocity,"target":target,
	"pace":maxf(62.,r.speed[i]+31.) if fast else 3.2,"travel":.0,"bounce":0,
	"dir":-_forward(r,i).z,"pos":r.route.track(d,path,x)})

func _run(r:RefCounted,i:int)->void:
	# The longer the distance to the middle group, the more road the run
	# should cover. Rank alone cannot tell a tight grid from a strung-out one.
	var field:=Array(r.meters)
	field.sort()
	var ahead:=0
	for d:float in field:
		if d>r.meters[i]+.01:ahead+=1
	var gap:float=maxf(.0,field[6]-r.meters[i])
	var seconds:=clampf(1.45+.16*(ahead-4)+gap/19.,1.1,MAX_RUN)
	run_start[i]=r.time
	aurora[i]=r.time+seconds
	next_run[i]=r.time+seconds+13.
	stagger[i]=r.time
	blown[i]=r.time
	# Pause an already burning charge. The time left must not count as a
	# second boost on the HUD or open a shortcut while under auto-steer.
	paused_burst[i]=maxf(.0,boost_until[i]-r.time)
	boost_until[i]=r.time

func _resume_burst(i:int,t:float)->void:
	if paused_burst[i]>.0:
		boost_until[i]=t+paused_burst[i]
		paused_burst[i]=.0

func _end_run(r:RefCounted,i:int,time_left:float)->void:
	if aurora[i]<=r.time+time_left:return
	aurora[i]=r.time+time_left
	next_run[i]=aurora[i]+13.
	if time_left<=.0:_resume_burst(i,r.time)

func _trim_run(r:RefCounted,i:int)->void:
	# Wind down on reaching the midfield instead of pushing on to first.
	if aurora[i]-r.time<.33 or r.time-run_start[i]<.83:return
	var ahead:=0
	for d:float in r.meters:
		if d>r.meters[i]:ahead+=1
	if ahead<=5:_end_run(r,i,.32)

func activate(r:RefCounted,i:int)->void:
	if not enabled or held[i]<0 or r.absent(i) or aurora[i]>r.time or stagger[i]>r.time:return
	var k:=held[i]
	# Sunburst is a spare in the item slot, separate from the three
	# charges. Keep it until the driver chooses to refill an open space.
	if k==SUN and bank[i]>=3.:return
	if (k==WEED or k==STONE) and r.air_height[i]>.03:return
	held[i]=-1
	used[i]=r.time
	kind[i]=k
	effects[k]+=1
	uses[i]+=1
	r.cue(i,SOUNDS[k])
	match k:
		CANOPY:canopy[i]=r.time+CANOPY_TIME
		FIREFLY:firefly[i]=r.time+FIREFLY_TIME
		GUST:
			gust_until[i]=r.time+GUST_TIME
			breeze[i]=0
		STONE,WEED:_release(r,i,k)
		AURORA:_run(r,i)
		SUN:charge(r,i,2.,true)

func _gust(r:RefCounted,i:int)->void:
	var frame:=_forward(r,i).inverse()
	var here:=_point(r,i)
	var radius:=17.8*minf(1.,(r.time-used[i]+.014)/.31)
	for j in COUNT:
		if i==j or breeze[i]&(1<<j) or r.absent(j) or r.branch[j]!=r.branch[i]:continue
		var gap:=fposmod(r.meters[j]-r.meters[i],r.total)
		if gap>radius+3.5:continue
		var rel:Vector3=frame*(_point(r,j)-here)
		if rel.z>-.25 or -rel.z>radius or absf(rel.x)>1.5-.28*rel.z or absf(rel.y)>2.:continue
		breeze[i]|=1<<j
		if _ward(r,j):continue
		var side:=1. if rel.x>=0 else -1.
		r.lateral[j]=clampf(r.lateral[j]+side*5.9,-8.,8.)
		r.speed[j]*=.83
		blown[j]=r.time+.37
		r.yaw_vel[j]=side*2.1
		_result(r,i,j,GUST)
		# Overlapping gusts should not chain a rival off a ledge.
		protected_until[j]=r.time+1.14
		r.hit[j]=.42
		r.impact_side[j]=-side
		total_gusts+=1
		r.cue(j,"gust")
	for z in range(rolls.size()-1,-1,-1):
		var obj:=rolls[z]
		var rel:Vector3=frame*(obj.pos-here)
		if obj.kind==WEED and obj.path==r.branch[i] and rel.z<0. and -rel.z<=radius and absf(rel.x)<1.5-.28*rel.z and absf(rel.y)<2.:
			_pop(r,obj.pos,WEED)
			rolls.remove_at(z)

func _step_roll(r:RefCounted,obj:Dictionary)->bool:
	var fast:bool=obj.kind==STONE
	var life:float=r.time-obj.born
	if life>(2.15 if fast else 4.3):return false
	var target:int=obj.get("target",-1)
	if target>=0:
		var gap:=fposmod(r.meters[target]-obj.d,r.total)
		if gap<5. or gap>65. or r.absent(target) or r.branch[target]!=obj.path:
			obj.target=-1
		else:
			var eta:=clampf(gap/maxf(12.,obj.pace-r.speed[target]),.12,1.15)
			var lane:=clampf(r.lane[target]+r.lateral[target]*minf(eta,.20),-4.1,4.1)
			var want:=clampf((lane-obj.x)/eta,-10.,10.)
			obj.dx=move_toward(obj.dx,want,STEP*34.)
	var step:float=obj.pace*STEP
	obj.d+=step/r.route.ratio(obj.d,obj.path,obj.x)
	obj.travel+=step
	if obj.path and not r.route.on_path(obj.d,obj.path):obj.path=0
	var q:=fposmod(obj.d,r.total)
	if obj.path==2 and q>r.flyout and q<r.touchdown:return false
	var edge:=4.85 if not obj.path else 3.02
	obj.x+=obj.dx*STEP
	if absf(obj.x)>edge:
		if obj.bounce>=1 or not fast:return false
		# There is no rail to reflect a skip across an exposed opening.
		if not obj.path and r.verges.kind(obj.d,obj.x) in [Verges.CLIFF,Verges.WATER,Verges.FORD,Verges.LOOSE]:return false
		obj.target=-1
		obj.dx*=-1.
		obj.x=signf(obj.x)*edge
		obj.bounce+=1
		total_bounces+=1
		_pop(r,obj.pos,obj.kind)
	var p:Vector3=r.route.track(obj.d,obj.path,obj.x)
	var last:Vector3=obj.pos
	obj.dir=(p-last).normalized()
	obj.pos=p
	for j in COUNT:
		if j==obj.owner or r.air_height[j]>.155 or r.absent(j) or r.branch[j]!=obj.path:continue
		if absf(fposmod(r.meters[j]-obj.d+r.total*.5,r.total)-r.total*.5)>4.:continue
		var victim:=_point(r,j)
		var near:=Geometry3D.get_closest_point_to_segment(victim,last,p)
		var rel:Vector3=_forward(r,j).inverse()*(near-victim)
		if absf(rel.y)>.85 or absf(rel.z)>1.58 or absf(rel.x)>(1.41 if fast else 1.55):continue
		_tag(r,j,-1. if rel.x>=0. else 1.,obj.kind,obj.owner)
		return false
	return true

func _wake(r:RefCounted,i:int)->void:
	var t:float=r.time
	if r.air_height[i]>.04:return
	if firefly[i]>t and t-last_trail[i]>.054:
		var f:=_forward(r,i)
		trails.append({"pos":_point(r,i)+f.z*.74,"side":f.x,"owner":i,"born":t})
		last_trail[i]=t
	if wake_until[i]>t+.62 or trails.is_empty():return
	var p:=_point(r,i)
	for v in trails:
		if v.owner==i or v.pos.distance_squared_to(p)>2.55:continue
		if wake_until[i]<=t:
			r.cue(i,"wake")
			total_wakes+=1
		wake_until[i]=t+.75
		return

func auto_use(r:RefCounted,i:int)->void:
	if held[i]==-1:return
	var delay:float=r.time-caught[i]
	if delay<(.52 if r.player(i) else .39+.135*(i%7)):return
	match held[i]:
		STONE,GUST:
			if delay<2.05:
				var target:=false
				for j in COUNT:
					if j==i or r.absent(j) or r.branch[i]!=r.branch[j]:continue
					var ahead:=fposmod(r.meters[j]-r.meters[i],r.total)
					if ahead>0. and ahead<16. and absf(r.lane[j]-r.lane[i])<2.4:target=true
				if not target:return
		FIREFLY,AURORA:
			if absf(r.route.bend(r.meters[i],r.branch[i]))>.71 and delay<1.55:return
		WEED:
			if delay<1.22:return
		SUN:
			if bank[i]>2.4 and delay<2.3:return
	activate(r,i)

func tick(r:RefCounted)->void:
	var field:PackedFloat64Array=r.meters.duplicate()
	field.sort()
	midfield=field[COUNT/2]
	for i in COUNT:
		if paused_burst[i]>.0 and aurora[i]<=r.time:_resume_burst(i,r.time)
	r.pilots.think(r)
	if not enabled:return
	if r.automatic and not r.absent(0):auto_use(r,0)
	if r.partner and r.partner.automatic and not r.absent(r.partner.slot):auto_use(r,r.partner.slot)
	while not catches.is_empty() and r.time-catches[0].born>.65:catches.pop_front()
	while not trails.is_empty() and r.time-trails[0].born>1.15:trails.pop_front()
	while not pops.is_empty() and r.time-pops[0].born>.55:pops.pop_front()
	for i in COUNT:
		if r.absent(i):continue
		if aurora[i]>r.time:_trim_run(r,i)
		if gust_until[i]>r.time:_gust(r,i)
		_wake(r,i)
	for z in range(rolls.size()-1,-1,-1):
		var obj:=rolls[z]
		if not _step_roll(r,obj):
			_pop(r,obj.pos,obj.kind)
			rolls.remove_at(z)

# First across a lane wins it. When two pins are within reach, take
# the nearest available one. Draw only after a successful crossing.
func collect(r:RefCounted,prev:PackedFloat64Array)->void:
	if not enabled or stations.is_empty():return
	var order:Array[Vector2]=[]
	for i in COUNT:
		var seq:=row[i]
		var d:float=(floori(float(seq)/stations.size())+stations[seq%stations.size()])*r.total
		if r.meters[i]<d:continue
		if prev[i]<d and held[i]<0 and r.air_height[i]<.85 and not r.absent(i) and aurora[i]<=r.time:
			order.append(Vector2(inverse_lerp(prev[i],r.meters[i],d),i))
		row[i]+=1
	order.sort()
	for entry in order:
		var i:=int(entry.y)
		var start:=4*((row[i]-1)%stations.size())
		var best:=-1
		var nearest:=REACH
		for idx in range(start,start+4):
			var slot:=gates[idx]
			if slot.ready>r.time+.000001 or slot.path!=r.branch[i]:continue
			var distance:=absf(r.lane[i]-slot.x)
			if distance<nearest:
				best=idx
				nearest=distance
		if best<0:continue
		var badge:=gates[best]
		held[i]=_draw(r,i)
		caught[i]=r.time
		pickups[i]+=1
		var point:Vector3=r.route.track(badge.d,badge.path,badge.x)
		catches.append({"born":r.time,"kind":held[i],"owner":i,"pos":point})
		badge.ready=r.time+RETURN
		badge.owner=i
		badge.turns+=1
		r.cue(i,"pickup")

# Toggling the supply board on pause preserves the race and skill charges.
func clear_board(t:float)->void:
	last_result=-100.
	for i in COUNT:
		_resume_burst(i,t)
	_dry.fill(0)
	held.fill(-1)
	kind.fill(-1)
	for times in [blown,canopy,firefly,aurora,wake_until,protected_until,blocked,tagged,caught,used,gust_until,last_trail,stagger]:times.fill(-100.)
	for objects in [catches,trails,rolls,pops]:objects.clear()
	for gate in gates:
		gate.ready=t
		gate.owner=-1

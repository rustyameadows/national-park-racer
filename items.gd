extends RefCounted
## Supply and Momentum share the 60 Hz race clock. No camera, visibility,
## animation or human-driver condition is needed to earn or deploy a badge.
const Verges:=preload("verges.gd")
const COUNT:=12
const STEP:=1./60.
const RETURN:=.78
const BOOST_TIME:=1.38
const CANOPY_TIME:=4.1
const FIREFLY_TIME:=2.35
const GUST_TIME:=.67
const MAX_RUN:=14.5
const COLUMNS:=[-3.48,-1.16,1.16,3.48]
enum {CANOPY, FIREFLY, GUST, STONE, WEED, AURORA, SUN}
const SOUNDS:=["canopy","firefly","gust","stone","weed","aurora","sun"]
const ROWS:=[[3,0,1,2],[4,1,3,6],[0,6,2,4],[2,4,0,1],[1,2,3,6],[3,6,1,0],[4,2,0,3]]
var enabled:=true
var boosts_enabled:=true
var held:=PackedInt32Array()
var kind:=PackedInt32Array()
var row:=PackedInt32Array()
var bank:=PackedFloat64Array()
var pending:=PackedFloat64Array()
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
var crossings:Dictionary={}

func setup(route:RefCounted, fractions:Array):
	stations=fractions
	for v in [bank,paused_burst,pending,held,kind,row,drafting,chasing,breeze,pickups,uses,boosts,spin_side,tags_by,shoves_by]:v.resize(COUNT)
	held.fill(-1)
	kind.fill(-1)
	effects.resize(SOUNDS.size())
	for v in [run_start,next_run,blown,banked,spent,boost_until,canopy,firefly,aurora,wake_until,protected_until,blocked,tagged,caught,used,gust_until,last_trail,stagger]:
		v.resize(COUNT)
		v.fill(-100.)
	for index in stations.size():
		for col in 4:
			gates.append({"d":stations[index]*route.length,"path":0,"x":COLUMNS[col],"kind":ROWS[index%ROWS.size()][col],"ready":-100.,"owner":-1,"turns":0})

# A tow keeps the badge and earned Momentum. Stop live effects immediately
# so a boosted exit cannot run through hazards during respawn. Already
# released stones, traps and trails still belong to the rest of the race.
func on_fall(i:int,t:float)->void:
	pending[i]=0.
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
	if floori(bank[i])>prev:
		banked[i]=r.time
		if not i:
			for j in range(prev+1,floori(bank[i])+1):
				r.events.append("charge%d"%j)

func spend(r:RefCounted,i:int)->void:
	if not boosts_enabled or bank[i]<1. or r.absent(i) or aurora[i]>r.time or stagger[i]>r.time:return
	bank[i]-=1.
	spent[i]=r.time
	boost_until[i]=maxf(r.time,boost_until[i])+BOOST_TIME
	boosts[i]+=1
	if not i:r.events.append("boost")

func earn(r:RefCounted,i:int,sliding:bool,corner:float)->void:
	chasing[i]=0
	if not boosts_enabled or r.absent(i) or boost_until[i]>r.time or stagger[i]>r.time or aurora[i]>r.time:
		pending[i]=0.
		return
	# Commitment matters more than holding the button on a gentle bend.
	# Check the latched entry side, not current stick input: countersteering
	# is a valid way to hold the slide through an apex.
	var cashing:=pending[i]>.0
	var aligned:bool=i!=0 or r.automatic or r.slide_side*corner>=.0
	if sliding and aligned and absf(corner)>.32 and r.air_height[i]<.02 and r.clean_slide(i):
		var weight:=lerpf(.48,1.,smoothstep(.32,.94,absf(corner)))
		# A sustained hairpin still earns one full charge in under a
		# second. Gentle turns build it more slowly over several exits.
		var rate:float=(1.09+.20*smoothstep(.87,1.,absf(corner)))*r.tune(i).w*absf(corner)*weight*minf(1.,r.speed[i]/17.)
		pending[i]=minf(3.-bank[i],pending[i]+STEP*rate)
	elif not sliding and pending[i]>0.:
		charge(r,i,pending[i])
		pending[i]=0.
	if drafting[i] and not sliding and r.speed[i]>5. and r.air_height[i]<.02 and r.hit[i]<.08 and r.brake[i]<.5:charge(r,i,STEP*.263)
	# Clean running still pays when the draft has gone out of reach.
	# Only restore charge, never modify pace, place or other racers.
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
		if not i:r.events.append("block")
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
	if not i:
		r.shock=.53
		r.events.append("tag")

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
	if not i:r.events.append(SOUNDS[k])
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
		if not j:r.events.append("gust")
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
			if not i:r.events.append("wake")
			total_wakes+=1
		wake_until[i]=t+.75
		return

func auto_use(r:RefCounted,i:int)->void:
	if held[i]==-1:return
	var delay:float=r.time-caught[i]
	if delay<(.52 if not i else .39+.135*(i%7)):return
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

# Reserve the nearest badge on the actual line crossed by each racer.
# Resolve near-simultaneous crossings by time within this tick, never by rank.
func collect(r:RefCounted,prev:PackedFloat64Array)->void:
	if not enabled:return
	# A gate is shared by the whole circuit. If the leader comes round
	# again, restore its normal badge even if someone is still a lap down.
	var head:=0
	var tail:=row[0]
	for n in row:
		head=maxi(head,n)
		tail=mini(tail,n)
	for seq:int in crossings.keys():
		if seq<tail or head-seq>=stations.size():_restore(seq)
	var touched:Dictionary={}
	var order:Array[Vector2]=[]
	for i in COUNT:
		var seq:=row[i]
		var d:float=(floori(float(seq)/stations.size())+stations[seq%stations.size()])*r.total
		if r.meters[i]<d:
			# A driver more than one row behind was not on this approach
			# when the others crossed. Offer at a distance, never on contact.
			if midfield-r.meters[i]>46. and prev[i]<d-72. and r.meters[i]>=d-72. and head-seq<stations.size():
				_restock(r,seq,d)
			continue
		touched[seq]=d
		if prev[i]<d and held[i]<0 and r.air_height[i]<.85 and not r.absent(i) and aurora[i]<=r.time:
			order.append(Vector2(inverse_lerp(prev[i],r.meters[i],d),i))
		row[i]+=1
	if touched.is_empty():return
	order.sort()
	for entry in order:
		var i:=int(entry.y)
		var seq:=row[i]-1
		var start:=4*(seq%stations.size())
		var best:=-1
		var nearest:=1.39
		for idx in range(start,start+4):
			var slot:=gates[idx]
			if slot.ready>r.time or slot.path!=r.branch[i]:continue
			var distance:=absf(r.lane[i]-slot.x)
			if distance<nearest:
				best=idx
				nearest=distance
		if best<0:continue
		var badge:=gates[best]
		held[i]=badge.kind
		caught[i]=r.time
		pickups[i]+=1
		var point:Vector3=r.route.track(badge.d,badge.path,badge.x)
		catches.append({"born":r.time,"kind":badge.kind,"owner":i,"pos":point})
		badge.ready=r.time+RETURN
		badge.owner=i
		badge.turns+=1
		# Rotate the four illustrations without duplicating a neighbor.
		for z in 6:
			var choice:int=ROWS[(floori(best/4.)+badge.turns)%ROWS.size()][(best+badge.turns)%4]
			choice=(choice+z)%6
			if choice==AURORA:choice=SUN
			var free:=true
			for peer in range(start,start+4):
				var other:=gates[peer]
				if other.kind==choice or (other.kind==AURORA and other.get("original",-1)==choice):free=false
			if free:
				badge.kind=choice
				break
		if not i:r.events.append("pickup")
	# Include drivers with a full inventory. They still count as having
	# passed, even if they did not take a badge from this station.
	for seq:int in touched:
		if crossings.has(seq) or head-seq>=stations.size():continue
		_restock(r,seq,touched[seq])

func _restore(seq:int)->void:
	var gate:=gates[crossings[seq]]
	if gate.kind==AURORA:gate.kind=gate.original
	crossings.erase(seq)

func _restock(r:RefCounted,seq:int,d:float)->void:
	var next:=-1
	var cleared:=0
	var lead:=d
	for j in COUNT:
		if r.meters[j]>=d:
			cleared+=1
			lead=maxf(lead,r.meters[j])
		elif row[j]==seq and (next<0 or r.meters[j]>r.meters[next]):
			next=j
	# A straggler one row further back has not passed here. Counting the
	# waiting drivers instead of actual crossings hands recovery to leaders.
	if cleared<4 or next<0 or next_run[next]>r.time or held[next]>=0 or r.absent(next):return
	var deep:bool=midfield-r.meters[next]>112.
	if seq%3==2 and not deep:return
	if crossings.has(seq) and (not deep or gates[crossings[seq]].kind==AURORA):return
	var until:float=d-r.meters[next]
	if until<15. or lead-r.meters[next]<(110. if cleared<6 else 65.):return
	var index:=4*(seq%stations.size())+(1 if r.lane[next]<=0. else 2)
	var gate:=gates[index]
	if gate.kind==AURORA or gate.ready>r.time+until/maxf(15.,r.speed[next]):return
	gate.original=gate.kind
	gate.kind=AURORA
	crossings[seq]=index

# Toggling the supply board on pause preserves the race and skill charges.
func clear_board(t:float)->void:
	last_result=-100.
	for i in COUNT:
		_resume_burst(i,t)
	for seq:int in crossings.keys():_restore(seq)
	held.fill(-1)
	kind.fill(-1)
	for times in [blown,canopy,firefly,aurora,wake_until,protected_until,blocked,tagged,caught,used,gust_until,last_trail,stagger]:times.fill(-100.)
	for objects in [catches,trails,rolls,pops]:objects.clear()
	for gate in gates:
		gate.ready=t
		gate.owner=-1

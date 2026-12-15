extends RefCounted
## Supply and Momentum share the 60 Hz race clock. No camera, visibility,
## animation or human-driver condition is needed to earn or deploy a badge.
const Verges:=preload("verges.gd")
const COUNT:=12
const STEP:=1./60.
const RETURN:=.78
const COLUMNS:=[-3.48,-1.16,1.16,3.48]
enum {CANOPY, FIREFLY, GUST, STONE, WEED, AURORA, SUN}
const SOUNDS:=["canopy","firefly","gust","stone","weed","aurora","sun"]
const ROWS:=[[3,0,1,2],[4,1,3,6],[0,6,2,4],[2,4,0,1],[1,2,3,6],[3,6,1,0],[4,2,0,3]]
var enabled:=true
var held:=PackedInt32Array()
var kind:=PackedInt32Array()
var row:=PackedInt32Array()
var bank:=PackedFloat64Array()
var pending:=PackedFloat64Array()
var drafting:=PackedByteArray()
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
	for v in [bank,pending,held,kind,row,drafting,breeze,pickups,uses,boosts]:v.resize(COUNT)
	held.fill(-1)
	kind.fill(-1)
	effects.resize(SOUNDS.size())
	for v in [banked,spent,boost_until,canopy,firefly,aurora,wake_until,protected_until,blocked,tagged,caught,used,gust_until,last_trail,stagger]:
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
	drafting[i]=0
	kind[i]=-1
	breeze[i]=0
	for timers in [boost_until,canopy,firefly,aurora,wake_until,gust_until,protected_until,stagger]:
		timers[i]=t
	for stamp in [tagged,blocked,spent,used,banked]:stamp[i]=-100.

func charge(r:RefCounted,i:int,n:float,refill:=false)->void:
	if r.absent(i):return
	if boost_until[i]>r.time and not refill:return
	var prev:=floori(bank[i])
	bank[i]=minf(3.,bank[i]+n)
	if floori(bank[i])>prev:
		banked[i]=r.time
		if not i:
			for j in range(prev+1,floori(bank[i])+1):
				r.events.append("charge%d"%j)

func spend(r:RefCounted,i:int)->void:
	if bank[i]<1. or r.absent(i):return
	bank[i]-=1.
	spent[i]=r.time
	boost_until[i]=maxf(r.time,boost_until[i])+1.
	boosts[i]+=1
	if not i:r.events.append("boost")

func earn(r:RefCounted,i:int,sliding:bool,corner:float)->void:
	if r.absent(i) or boost_until[i]>r.time:
		pending[i]=0.
		return
	# Commitment matters more than holding the button on a gentle bend.
	# Check the latched entry side, not current stick input: countersteering
	# is a valid way to hold the slide through an apex.
	var aligned:bool=i!=0 or r.automatic or r.slide_side*corner>=.0
	if sliding and aligned and absf(corner)>.32 and r.air_height[i]<.02 and r.clean_slide(i):
		var weight:=lerpf(.48,1.,smoothstep(.32,.94,absf(corner)))
		var rate:float=1.28*absf(corner)*weight*minf(1.,r.speed[i]/17.)
		pending[i]=minf(3.-bank[i],pending[i]+STEP*rate)
	elif not sliding and pending[i]>0.:
		charge(r,i,pending[i])
		pending[i]=0.
	if drafting[i] and r.speed[i]>5. and r.air_height[i]<.02 and r.hit[i]<.08 and r.brake[i]<.5:charge(r,i,STEP*.35)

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

func _tag(r:RefCounted,i:int,side:float,k:int)->void:
	if _ward(r,i):return
	tagged[i]=r.time
	protected_until[i]=r.time+2.
	stagger[i]=r.time+(.31 if k==STONE else .24)
	r.speed[i]*=.75 if k==STONE else .81
	r.lateral[i]=clampf(r.lateral[i]+side*3.6,-8.,8.)
	r.yaw_vel[i]=side*.99
	r.hit[i]=.54
	r.impact_side[i]=-side
	total_tags+=1
	if not i:
		r.shock=.53
		r.events.append("tag")

func _release(r:RefCounted,i:int,k:int)->void:
	var fast:=k==STONE
	var d:float=r.meters[i]+(1.62 if fast else -1.88)
	var x:float=r.lane[i]
	var path:int=r.branch[i]
	serial+=1
	rolls.append({"id":serial,"owner":i,"kind":k,"born":r.time,"d":d,"x":x,"path":path,
	"dx":clampf(24.*sin(r.slip[i])+.39*r.lateral[i],-12.,12.) if fast else 1.63*cos(2.58*serial),
	"pace":maxf(48.,r.speed[i]+19.) if fast else 4.6,"travel":.0,"bounce":0,
	"dir":-_forward(r,i).z,"pos":r.route.track(d,path,x)})

func activate(r:RefCounted,i:int)->void:
	if not enabled or held[i]<0 or r.absent(i):return
	var k:=held[i]
	if (k==WEED or k==STONE) and r.air_height[i]>.03:return
	held[i]=-1
	used[i]=r.time
	kind[i]=k
	effects[k]+=1
	uses[i]+=1
	if not i:r.events.append(SOUNDS[k])
	match k:
		CANOPY:canopy[i]=r.time+2.6
		FIREFLY:firefly[i]=r.time+2.25
		GUST:
			gust_until[i]=r.time+.42
			breeze[i]=0
		STONE,WEED:_release(r,i,k)
		AURORA:aurora[i]=r.time+1.65
		SUN:charge(r,i,2.,true)

func _gust(r:RefCounted,i:int)->void:
	var frame:=_forward(r,i).inverse()
	var here:=_point(r,i)
	var radius:=13.5*minf(1.,(r.time-used[i]+.036)/.26)
	for j in COUNT:
		if i==j or breeze[i]&(1<<j) or r.absent(j):continue
		var rel:Vector3=frame*(_point(r,j)-here)
		if rel.z>-.25 or -rel.z>radius or absf(rel.x)>1.5-.28*rel.z or absf(rel.y)>2.:continue
		breeze[i]|=1<<j
		if _ward(r,j):continue
		var side:=1. if rel.x>=0 else -1.
		r.lateral[j]=clampf(r.lateral[j]+side*5.78,-8.,8.)
		r.yaw_vel[j]=side*.86
		# Overlapping gusts should not chain a rival off a ledge.
		protected_until[j]=r.time+.72
		r.hit[j]=.42
		r.impact_side[j]=-side
		total_gusts+=1
		if not j:r.events.append("gust")
	for z in range(rolls.size()-1,-1,-1):
		var obj:=rolls[z]
		var rel:Vector3=frame*(obj.pos-here)
		if obj.kind==WEED and rel.z<0. and -rel.z<=radius and absf(rel.x)<1.5-.28*rel.z and absf(rel.y)<2.:
			_pop(r,obj.pos,WEED)
			rolls.remove_at(z)

func _step_roll(r:RefCounted,obj:Dictionary)->bool:
	var fast:bool=obj.kind==STONE
	var life:float=r.time-obj.born
	if life>(1.9 if fast else 4.3):return false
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
		obj.dx*=-1.
		obj.x=signf(obj.x)*edge
		obj.bounce+=1
		total_bounces+=1
		_pop(r,obj.pos,obj.kind)
	var p:Vector3=r.route.track(obj.d,obj.path,obj.x)
	obj.dir=(p-obj.pos).normalized()
	obj.pos=p
	if life<.092:return true
	for j in COUNT:
		if j==obj.owner or r.hop_height[j]>.155 or r.absent(j):continue
		if absf(fposmod(r.meters[j]-obj.d+r.total*.5,r.total)-r.total*.5)>4.:continue
		var rel:Vector3=_forward(r,j).inverse()*(p-_point(r,j))
		if absf(rel.y)>.85 or absf(rel.z)>1.58 or absf(rel.x)>(1.41 if fast else 1.55):continue
		_tag(r,j,-1. if rel.x>=0. else 1.,obj.kind)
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
	r.pilots.think(r)
	if not enabled:return
	if r.automatic and not r.absent(0):auto_use(r,0)
	while not catches.is_empty() and r.time-catches[0].born>.65:catches.pop_front()
	while not trails.is_empty() and r.time-trails[0].born>1.15:trails.pop_front()
	while not pops.is_empty() and r.time-pops[0].born>.55:pops.pop_front()
	for i in COUNT:
		if r.absent(i):continue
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
	# Restore ordinary stock as soon as the trailing group has passed.
	if not crossings.is_empty():
		var tail:int=Array(row).min()
		var lap_head:int=Array(row).max()-stations.size()
		for seq:int in crossings.keys():
			if seq>=tail and seq>lap_head:continue
			var index:=4*(seq%stations.size())+1+seq%2
			var gate:=gates[index]
			if gate.kind==AURORA and gate.recovery_for==seq:
				gate.kind=ROWS[(floori(index/4.)+gate.turns)%ROWS.size()][(index+gate.turns)%4]
			crossings.erase(seq)
	var order:Array[Vector2]=[]
	for i in COUNT:
		var d:float=(floori(float(row[i])/stations.size())+stations[row[i]%stations.size()])*r.total
		if r.meters[i]<d:continue
		if prev[i]<d and held[i]<0 and r.air_height[i]<.85 and not r.absent(i):
			order.append(Vector2(inverse_lerp(prev[i],r.meters[i],d),i))
		else:row[i]+=1
	if order.is_empty():return
	order.sort()
	for entry in order:
		var i:=int(entry.y)
		var seq:=row[i]
		if not crossings.has(seq):crossings[seq]=r.time
		var start:=4*(seq%stations.size())
		row[i]+=1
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
				if gates[peer].kind==choice:free=false
			if free:
				badge.kind=choice
				break
		# A single inside lane can return as Aurora for a separated group.
		# Never put it in the opening four places of the next lap.
		var following:=-INF
		var remaining:=0
		for j in COUNT:
			if row[j]==seq:
				following=maxf(following,r.meters[j])
				remaining+=1
		var behind:float=Array(r.meters).max()-following
		if remaining>0 and remaining<=8 and behind>65. and seq%3!=2 and best%4==1+seq%2:
			badge.kind=AURORA
			badge.recovery_for=seq
		if not i:r.events.append("pickup")

# Toggling the supply board on pause preserves the race and skill charges.
func clear_board(t:float)->void:
	held.fill(-1)
	kind.fill(-1)
	for times in [canopy,firefly,aurora,wake_until,protected_until,blocked,tagged,caught,used,gust_until,last_trail,stagger]:times.fill(-100.)
	for objects in [catches,trails,rolls,pops]:objects.clear()
	for gate in gates:
		gate.ready=t
		gate.owner=-1

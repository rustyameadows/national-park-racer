extends SceneTree
## Run with godot --headless --script res://tests/effects.gd.
## Mechanics run on measured routes and the production simulation clock.
## In contact scenarios only the item solver advances, so the timed shots
## test moving projectiles against exact, stationary track coordinates.
const Stage := preload("res://corner.gd")
const Race := preload("res://race.gd")
const Kit := preload("res://items.gd")
const Badges := preload("res://trail_badges.gd")
const Trip := preload("res://trip.gd")
const ACTIVE := ["Shielded","Trail active","Gust sent","Skipping","Trap set","Aurora active","Momentum"]
const CUES := ["canopy","firefly","gust","stone","weed","aurora","sun"]

# Observe the production HUD's actual drawing decisions without reading
# pixels, assuming a screen size or requiring a rendering device.
class Probe:
	extends "res://hud.gd"
	var text := PackedStringArray()
	var badges := PackedInt32Array()
	var cells := PackedFloat32Array()
	func _draw() -> void:
		text.clear()
		badges.clear()
		cells.clear()
		super._draw()
	func _badge(id:int, _center:Vector2, _diameter:float) -> void:
		badges.append(id)
	func _label(s:String, _x:float, _y:float, _h:int, _ink:=PAPER, _italic:=false, _align:=0, _stroke:=0) -> void:
		text.append(s)
	func _chevron(_x:float, _y:float, fill:float, _h:float, color:Color) -> void:
		if color==HONEY or color==Color("ed8552"):
			cells.append(fill)

var checks := 0
var failures := PackedStringArray()
var route: RefCounted
var park: String

func _init() -> void:
	call_deferred("_run")

func _check(condition:bool, message:String) -> void:
	checks+=1
	if not condition:
		failures.append(park+"  "+message)

func _race() -> Race:
	var r:=Race.new(route)
	r.automatic=false
	r.time=20.
	# Leave the start straight free for isolated interactions.
	for i in Race.DRIVERS:
		r.meters[i]=0. if i==0 else -80.-24.*i
		r.lane[i]=0.
		r.intention[i]=0.
		r.speed[i]=22.
	return r

func _use(r:Race,driver:int,id:int) -> void:
	r.items.held[driver]=id
	r.items.activate(r,driver)

func _ticks(r:Race,n:int) -> void:
	for j in n:
		r.time+=Race.H
		r.items.tick(r)

func _activation() -> void:
	for id in CUES.size():
		var r:=_race()
		r.power=id
		r.advance(1.,0.,false,false,true)
		_check(r.power==-1 and r.items.kind[0]==id and r.items.used[0]==r.time,
				CUES[id]+" consumes the held badge at the current tick")
		_check(r.items.effects[id]==1 and r.items.uses[0]==1 and r.events.count(CUES[id])==1,
				CUES[id]+" records one use and one local cue")
		r.advance(1.,0.,false,false,true)
		_check(r.items.effects[id]==1 and r.items.uses[0]==1 and not r.events.has(CUES[id]),
				CUES[id]+" cannot be spent twice")
		r=_race()
		r.items.enabled=false
		r.power=id
		r.advance(1.,0.,false,false,true)
		_check(r.items.uses[0]==0 and r.items.effects[id]==0 and r.power==id,
				CUES[id]+" activation blocked with supplies off")
		r=_race()
		r.items.held[1]=id
		r.items.caught[1]=r.time
		r.items.tick(r)
		_check(r.items.held[1]==id, CUES[id]+" AI waits after pickup")
		r.time+=3.
		r.items.tick(r)
		_check(r.items.uses[1]==1 and r.items.held[1]==-1 and not r.events.has(CUES[id]),
				CUES[id]+" AI can deploy without playing the local use cue")
	var waiting:=_race()
	waiting.time=0.
	waiting.power=Kit.SUN
	waiting.reserve=1.
	waiting.advance(1.,0.,false,true,true)
	_check(waiting.power==Kit.SUN and waiting.reserve==1. and waiting.boost==0.,
			"countdown locks both actions")

func _dart(r:Race) -> void:
	# Opponent at station zero launches a stone at our stationary kart.
	r.meters[1]=0.
	r.meters[0]=8.5
	_use(r,1,Kit.STONE)
	_ticks(r,10)

func _defence() -> void:
	var r:=_race()
	_use(r,0,Kit.CANOPY)
	var expiry:=r.items.canopy[0]
	_check(is_equal_approx(expiry-r.time,4.1),"Canopy covers a full approach to the pack")
	_dart(r)
	_check(r.items.total_blocks==1 and r.items.blocked[0]==r.items.canopy[0] and r.items.canopy[0]<=r.time,
			"first incoming stone breaks Canopy")
	_check(r.events.count("block")==1 and r.items.total_tags==0 and r.speed[0]==22. and r.hit[0]==0.,
			"Canopy prevents damage and the hit cue")
	_dart(r)
	_check(r.items.total_blocks==1 and r.items.total_tags==1 and r.speed[0]<22. and r.events.has("tag"),
			"a second stone gets through the broken shield")
	var speed:=r.speed[0]
	var end:=r.items.protected_until[0]
	_check(r.items.stagger[0]>r.time and is_equal_approx(end-r.items.tagged[0],2.),
			"hit causes brief stagger and two seconds of grace")
	_dart(r)
	_check(r.items.total_tags==1 and r.speed[0]==speed and r.items.protected_until[0]==end,
			"repeated contact during grace cannot stack or extend stagger")
	r.time=end
	_dart(r)
	_check(r.items.total_tags==2 and r.speed[0]<speed,"damage resumes after grace")
	r=_race()
	_use(r,0,Kit.CANOPY)
	r.time=r.items.canopy[0]
	_dart(r)
	_check(r.items.total_tags==1 and r.items.total_blocks==0,"expired Canopy cannot block")
	r=_race()
	_use(r,0,Kit.AURORA)
	_check(is_equal_approx(r.items.aurora[0]-r.time,1.1),"a banked Aurora in the lead only gives a short surge")
	_dart(r)
	_dart(r)
	_check(r.items.total_tags==0 and r.items.total_blocks==0 and r.speed[0]==22.,
			"Aurora protects against repeated hits without spending Canopy")
	r.time=r.items.aurora[0]
	_dart(r)
	_check(r.items.total_tags==1,"Aurora immunity expires")

func _rolls() -> void:
	for id in [Kit.WEED,Kit.STONE]:
		var r:=_race()
		var kit:=r.items
		var fast:bool=id==Kit.STONE
		r.air_height[0]=.25
		_use(r,0,id)
		_check(r.power==id and kit.rolls.is_empty() and kit.uses[0]==0,
				CUES[id]+" stays in the slot while airborne")
		r.air_height[0]=0.
		kit.activate(r,0)
		if kit.rolls.is_empty():
			_check(false,CUES[id]+" missing after landing")
			continue
		var roll:=kit.rolls[0]
		_check(roll.kind==id and roll.owner==0 and (roll.d>0. if fast else roll.d<0.),
				CUES[id]+" releases on the correct end of the kart")
		r.meters[1]=8.5 if fast else -2.5
		_ticks(r,5)
		if fast:_check(kit.total_tags==0 and kit.rolls.size()==1,"no premature stone contact")
		else:_check(kit.total_tags==1 and kit.rolls.is_empty(),"a bumper-to-bumper follower hits the trap immediately")
		_ticks(r,5)
		_check(kit.total_tags==1 and kit.tagged[1]>20. and kit.rolls.is_empty() and kit.pops.size()==1,
				CUES[id]+" hits the intended target exactly once")
		_check(r.speed[1]<22. and absf(r.lateral[1])>0. and r.speed[0]==22. and kit.tagged[0]<0.,
				CUES[id]+" slows and deflects only the other driver")
		_ticks(r,40)
		_check(kit.pops.is_empty() and kit.total_tags==1,CUES[id]+" impact expires")
		r=_race()
		r.meters[1]=8.5 if fast else -2.5
		r.hop_height[1]=.61
		r.air_height[1]=.61
		_use(r,0,id)
		_ticks(r,10)
		_check(r.items.total_tags==0 and r.items.rolls.size()==1,CUES[id]+" clears a hopping rival")
		_ticks(r,265)
		_check(r.items.rolls.is_empty() and r.items.total_tags==0,CUES[id]+" expires without self-hit")
	var bounce:=_race()
	bounce.lane[0]=4.77
	bounce.slip[0]=.59
	_use(bounce,0,Kit.STONE)
	_ticks(bounce,1)
	var objects:=bounce.items.rolls
	_check(objects.size()==1 and objects[0].bounce==1 and objects[0].dx<0.,
			"Stone Skipper reflects at the first rail")
	_ticks(bounce,60)
	_check(objects.is_empty() and bounce.items.total_bounces==1,
			"Stone Skipper dissipates at the next rail")
	var seam:=_race()
	seam.meters[0]=seam.total-4.
	seam.meters[1]=4.5
	_use(seam,0,Kit.STONE)
	_ticks(seam,10)
	_check(seam.items.total_tags==1,"stone hits across the lap seam")
	if park=="JOTR":
		var gap:=_race()
		gap.meters[0]=gap.flyout-1.9
		gap.branch[0]=2
		_use(gap,0,Kit.STONE)
		_ticks(gap,2)
		_check(gap.items.rolls.is_empty(),"ground projectile cannot cross the jump gap")

func _gust() -> void:
	var r:=_race()
	var kit:=r.items
	for i in range(1,9):r.meters[i]=6.
	r.lane[1]=1.
	r.lane[2]=-1.
	r.meters[3]=-4.
	r.meters[4]=19.
	r.lane[5]=4.2
	r.hop_height[6]=3.
	_use(r,7,Kit.CANOPY)
	_use(r,8,Kit.WEED)
	_use(r,8,Kit.AURORA)
	_use(r,0,Kit.GUST)
	_ticks(r,2)
	_check(kit.total_gusts==0 and kit.rolls.size()==1,"gust travels before reaching the pack")
	_ticks(r,14)
	_check(kit.total_gusts==2 and r.lateral[1]>0. and r.lateral[2]<0. and r.lateral[0]==0.,
			"gust pushes both sides of its cone outwards")
	_check(r.lateral[3]==0. and r.lateral[4]==0. and r.lateral[5]==0. and r.lateral[6]==0.,
			"gust excludes rear, distant, wide, and overhead targets")
	_check(kit.total_blocks==1 and r.lateral[7]==0. and r.lateral[8]==0.,
			"Canopy absorbs Gust and Aurora resists it")
	_check(kit.rolls.is_empty() and kit.total_tags==0,"gust clears the tumbleweed")
	var delta:=r.lateral[1]
	_ticks(r,28)
	_check(kit.total_gusts==2 and r.lateral[1]==delta and kit.gust_until[0]<r.time,
			"gust cannot push the same target twice")

func _fireflies() -> void:
	var r:=_race()
	var kit:=r.items
	r.meters[1]=0.
	r.meters[0]=-.76
	_use(r,1,Kit.FIREFLY)
	_check(is_equal_approx(kit.firefly[1]-r.time,2.35),"Firefly Trail lasts 2.35 seconds")
	r.air_height[1]=1.
	_ticks(r,2)
	_check(kit.trails.is_empty(),"no trail in the air")
	r.air_height[1]=0.
	r.air_height[0]=1.
	_ticks(r,2)
	_check(kit.trails.size()==1 and kit.total_wakes==0,"airborne follower misses the trail")
	r.air_height[0]=0.
	_ticks(r,1)
	_check(kit.total_wakes==1 and is_equal_approx(kit.wake_until[0]-r.time,.75) and kit.wake_until[1]<0.,
			"another kart gets the wake, never its owner")
	_ticks(r,24)
	_check(kit.total_wakes==1 and r.events.count("wake")==1 and kit.wake_until[0]>r.time+.5,
			"continuous wake extends without replaying the cue")
	r.meters[0]=35.
	_ticks(r,47)
	_check(kit.wake_until[0]<=r.time and kit.firefly[1]>r.time,"leaving the trail ends the wake")
	_ticks(r,140)
	_check(kit.trails.is_empty() and kit.total_wakes==1,"residual trail dissipates")

func _acceleration() -> void:
	# Identical speed, grade, line and throttle, with a different active timer.
	var baseline:=_race()
	baseline.speed[0]=5.
	baseline._drive(0,1.,0.,false)
	for effect in ["firefly","wake_until","aurora","boost_until"]:
		var r:=_race()
		r.speed[0]=5.
		r.items.get(effect)[0]=r.time+1.
		r._drive(0,1.,0.,false)
		_check(r.speed[0]>baseline.speed[0],effect+" increases real acceleration")

func _momentum() -> void:
	var r:=_race()
	var kit:=r.items
	kit.charge(r,0,.25)
	kit.spend(r,0)
	_check(r.reserve==.25 and r.boost==0. and r.events.is_empty(),"cannot spend a partial cell")
	for i in range(1,4):
		kit.charge(r,0,1.)
		_check(r.reserve==minf(3.,i+.25) and kit.banked[0]==r.time and r.events.back()=="charge%d"%i,
				"tier %d banks once and keeps fractional progress"%i)
	kit.charge(r,0,2.)
	_check(r.reserve==3. and r.events==["charge1","charge2","charge3"],"full meter never overflows or repeats the charge cue")
	var start:=r.time
	for i in range(1,4):
		kit.spend(r,0)
		_check(r.reserve==3.-i and kit.boosts[0]==i and kit.spent[0]==r.time and is_equal_approx(kit.boost_until[0],start+i*1.38),
				"spend %d drains one cell and adds 1.38 seconds to the chain"%i)
		r.time+=.25
	kit.spend(r,0)
	kit.charge(r,0,1.)
	kit.earn(r,0,true,1.)
	_check(r.reserve==0. and r.pending==0. and is_equal_approx(r.boost,3.39) and r.events.count("boost")==3,
			"empty spend and skill earnings during boost do not refill or extend")
	_use(r,0,Kit.SUN)
	_check(r.reserve==2. and is_equal_approx(r.boost,3.39) and r.events.slice(-2)==["charge1","charge2"],
			"Sunburst grants two full levels even during boost")
	r.time=start+4.141
	_check(r.boost==0.,"chained boost expires")
	kit.charge(r,0,.25)
	_use(r,0,Kit.SUN)
	_check(r.reserve==3. and r.events.back()=="charge3","Sunburst respects the cap")
	r=_race()
	kit=r.items
	kit.enabled=false
	# Coast to isolate the exact drift and draft credit from normal throttle refill.
	r.air_height[0]=.3
	kit.earn(r,0,true,1.,.0)
	r.air_height[0]=0.
	kit.earn(r,0,true,.1,.0)
	_check(r.pending==0.,"airborne drift and straight line do not charge")
	r.slide_side=-1.
	for i in 50:kit.earn(r,0,true,-1.,.0)
	var credit:=r.pending
	_check(credit>1. and credit<2. and r.reserve==0. and r.events==["drift1","drift2"],"notify drift stages while credit is pending")
	kit.earn(r,0,false,0.,.0)
	_check(r.reserve==credit and r.pending==0. and r.events.slice(-2)==["drift_exit","charge1"] and kit.kick_until[0]>r.time,"release kicks and banks drift with supplies off")
	r.meters[1]=5.
	r.dynamics.resolve(r)
	kit.earn(r,0,false,0.,.0)
	_check(r.draft and r.reserve>credit,"following a nearby kart adds drafting credit")
	var before:=r.reserve
	r.air_height[0]=.4
	kit.earn(r,0,false,0.,.0)
	r.air_height[0]=0.
	r.meters[1]=40.
	r.dynamics.resolve(r)
	kit.earn(r,0,false,0.,.0)
	_check(not r.draft and r.reserve==before,"airborne or distant drafting earns nothing")
	r.advance(1.,0.,false,true,false)
	_check(is_equal_approx(r.reserve,before-1.) and is_equal_approx(r.boost,1.38) and r.events.has("boost"),
			"earned boost remains playable with supplies off")

func _cross(r:Race,driver:int,column:int) -> void:
	var gate:=r.items.gates[column]
	r.lane[driver]=gate.x
	r.meters[driver]=gate.d-.1
	var prev:=r.meters.duplicate()
	r.meters[driver]=gate.d+.1
	r.items.collect(r,prev)

func _recovery() -> void:
	var r:=_race()
	var kit:=r.items
	kit.seed_draws(1138)
	for i in 4:_cross(r,i,[0,2,3,1][i])
	_check(not kit.held.has(Kit.AURORA),"leaders cannot draw recovery from the opening row")
	for i in 6:r.meters[i]=kit.gates[1].d+140.+i
	var behind:=11
	for attempt in 3:
		r.time+=1.
		var col:=4*attempt+1
		for i in 6:r.meters[i]=kit.gates[col].d+140.+i
		_cross(r,behind,col)
		_check(kit.held[behind]>=0,"an eligible lane awards a draw")
		if kit.held[behind]==Kit.AURORA:break
		kit.activate(r,behind)
	_check(kit.held[behind]==Kit.AURORA,"three far-behind draws cannot all miss an Aurora")
	kit.activate(r,behind)
	_check(kit.aurora[behind]>r.time and kit.aurora[0]<0.,"recovery effect belongs to the collector")
	r.time=kit.aurora[behind]+.01
	for trial in 32:_check(kit._draw(r,behind)!=Kit.AURORA,"no second run during recovery cooldown")

func _lapping() -> void:
	# A player can stay on the grid long enough to be lapped. A leader
	# should still draw defensive items near a lapped kart.
	var r:=_race()
	var kit:=r.items
	for i in 4:_cross(r,i,[0,2,3,1][i])
	for i in range(4,Race.DRIVERS-1):
		r.time+=1.
		_cross(r,i,0)
	for index in range(1,kit.stations.size()):
		r.time+=8.
		_cross(r,0,index*4)
	r.time+=8.
	kit.activate(r,0)
	var gate:=kit.gates[1]
	r.meters[0]=r.total+gate.d-.1
	var prev:=r.meters.duplicate()
	r.meters[0]+=.2
	r.lane[0]=gate.x
	kit.collect(r,prev)
	_check(r.power>=0 and r.power!=Kit.AURORA,"a lapping leader cannot draw a recovery item")

func _key(stage:Stage,key:Key) -> void:
	var press:=InputEventKey.new()
	press.pressed=true
	press.keycode=key
	stage._unhandled_key_input(press)

func _redraw(hud:Probe) -> void:
	hud.queue_redraw()
	await process_frame
	await process_frame

func _inventory(stage:Stage,hud:Probe) -> void:
	var r:=stage.race
	r.time=20.
	for id in CUES.size():
		r.power=id
		r.items.caught[0]=r.time
		await _redraw(hud)
		var badge:=PackedInt32Array([id])
		_check(hud.badges==badge and hud.text.has("E") and hud.text.has(Badges.NAMES[id].to_upper()),
				CUES[id]+" has a matching name, badge and manual activation prompt")
		r.items.activate(r,0)
		await _redraw(hud)
		_check(hud.badges==badge and not hud.text.has("E") and hud.text.has(ACTIVE[id]),
				CUES[id]+" active state replaces its prompt")
		r.time+=maxf(4.2,r.items.aurora[0]-r.time+.01)
		r.items.tick(r)
		await _redraw(hud)
		_check(hud.badges.is_empty() and not hud.text.has(ACTIVE[id]),CUES[id]+" clears after expiry")
	_use(r,0,Kit.CANOPY)
	r.lane[0]=0.
	r.lane[1]=0.
	_dart(r)
	await _redraw(hud)
	_check(hud.text.has("Blocked") and not hud.text.has("Shielded"),"broken shield changes the HUD immediately")
	r.time+=.7
	await _redraw(hud)
	_check(hud.badges.is_empty(),"block message clears before original shield timeout")

func _meter(stage:Stage,hud:Probe) -> void:
	_key(stage,KEY_F2)
	var r:=stage.race
	r.time=20.
	r.speed[0]=22.
	r.items.pending[0]=.5
	await _redraw(hud)
	_check(hud.text.has("DRIFT") and not hud.text.has("SHIFT") and hud.cells==PackedFloat32Array([0,0,0]),
			"pending drift is not drawn as spendable")
	r.items.earn(r,0,false,0.,.0)
	r.draft=true
	await _redraw(hud)
	_check(hud.text.has("DRAFT") and hud.cells==PackedFloat32Array([.5,0,0]),"draft shows fractional balance")
	r.draft=false
	r.items.wake_until[0]=r.time+.75
	await _redraw(hud)
	_check(hud.text.has("WAKE"),"Firefly wake is distinguished from normal drafting")
	var expected:=PackedFloat32Array([0,0,0])
	for i in 3:
		r.items.charge(r,0,.5 if i==0 else 1.)
		expected[i]=1.
		await _redraw(hud)
		_check(hud.cells==expected and hud.text.has("BANKED") and hud.text.has("SHIFT"),
				"HUD lights %d spendable cells"%(i+1))
	stage.controls.using_pad=true
	await _redraw(hud)
	_check(hud.cells==expected and hud.text.has("ZL / ZR") and not hud.text.has("SHIFT"),
			"both rear triggers spend the same charges")
	stage.controls.using_pad=false
	r.slide_side=1.
	for j in 74:r.items.earn(r,0,true,1.)
	await _redraw(hud)
	_check(hud.text.has("DRIFT 3") and hud.cells==expected,"stage three is visible with all three cells full")
	r.items.earn(r,0,false,.0)
	await _redraw(hud)
	_check(hud.text.has("KICK 3") and hud.cells==expected,"release displays the stage independently of the bank")
	r.time+=1.1
	r.power=Kit.SUN
	await _redraw(hud)
	_check(hud.text.has("Saved for later") and not hud.text.has("E"),"full reserve stores an extra Sunburst until there is room")
	_key(stage,KEY_G)
	await _redraw(hud)
	_check(r.automatic and hud.text.has("3 / 3") and not hud.text.has("SHIFT") and not hud.text.has("E"),
			"auto-drive hides both action prompts and shows charge count")
	_key(stage,KEY_G)
	r.items.spend(r,0)
	await _redraw(hud)
	_check(hud.text.has("BOOST") and hud.cells==PackedFloat32Array([1,1,0]),"boost HUD drains one cell")

func _pause(stage:Stage,hud:Probe) -> void:
	var r:=stage.race
	var kit:=r.items
	_key(stage,KEY_I)
	_check(kit.enabled,"cannot toggle supplies while moving")
	_use(r,0,Kit.CANOPY)
	_use(r,1,Kit.FIREFLY)
	# Leave a clear space for the rear-facing trap on this frozen grid.
	r.meters[2]=70.
	_use(r,2,Kit.WEED)
	_use(r,3,Kit.AURORA)
	_ticks(r,1)
	_cross(r,0,0)
	stage._motion_tick()
	_check(r.power>=0 and not kit.trails.is_empty() and not kit.rolls.is_empty() and not kit.catches.is_empty(),
			"test pauses with inventory, trail, trap and pickup animation in flight")
	var time:=r.time
	var duration:=r.boost
	var distance:=r.meters.duplicate()
	_key(stage,KEY_P)
	stage._process(.12)
	await _redraw(hud)
	_check(stage.paused and hud.text.has("PAUSED") and hud.text.has("Resume") and hud.text.has("Restart"),
			"pause offers resume and restart")
	_check(r.time==time and r.meters==distance and r.boost==duration and r.power>=0,"pause freezes race and timers")
	_key(stage,KEY_I)
	await _redraw(hud)
	_check(not kit.enabled and hud.badges.is_empty() and hud.text.has("Items off") and not stage.pickups.visible,
			"disabled pool and world tokens disappear while paused")
	# Boost jets use the same renderer and must survive an item toggle.
	var fx:Node3D=stage.powers
	_check(fx.flames.used>0 and fx.shield.used==0 and fx.bugs.used==0 and fx.tumble.used==0 and fx.stream.used==0,
			"item effects clear while boost jets persist")
	_check(kit.held.count(-1)==Race.DRIVERS and kit.kind.count(-1)==Race.DRIVERS and
			kit.canopy[0]<time and kit.aurora[3]<time and kit.firefly[1]<time and kit.wake_until[0]<time,
			"toggle clears held and active items across the field")
	_check(kit.catches.is_empty() and kit.trails.is_empty() and kit.rolls.is_empty() and
			kit.gates[0].ready==time and kit.gates[0].owner==-1,"toggle clears all world effects and resets gates")
	_key(stage,KEY_P)
	await _redraw(hud)
	_check(not stage.paused and r.reserve==2. and r.boost==duration and hud.text.has("BOOST") and hud.text.has("SHIFT"),
			"resume preserves active boost, reserve and skill controls")
	_key(stage,KEY_P)
	_key(stage,KEY_F2)
	await _redraw(hud)
	var fresh:=stage.race
	_check(fresh!=r and not stage.paused and not stage.waiting and not fresh.automatic and not fresh.items.enabled,
			"restart preserves manual driving and disabled items")
	_check(fresh.time==0. and fresh.power==-1 and fresh.reserve==0. and fresh.pending==0. and fresh.boost==0. and
			fresh.items.uses.count(0)==Race.DRIVERS and fresh.items.boosts.count(0)==Race.DRIVERS and hud.badges.is_empty(),
			"restart clears inventory, momentum, statistics and effects")
	_key(stage,KEY_P)
	_key(stage,KEY_I)
	_key(stage,KEY_P)
	_key(stage,KEY_G)
	_use(fresh,0,Kit.STONE)
	_key(stage,KEY_F2)
	_check(stage.race.automatic and stage.race.items.enabled and stage.race.items.rolls.is_empty() and stage.pickups.visible,
			"auto restart keeps supplies enabled without reviving old projectiles")

func _actions(pressed:bool) -> void:
	for code in [KEY_SHIFT,KEY_E]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.pressed=pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()

func _controls(stage:Stage,hud:Probe) -> void:
	_key(stage,KEY_G)
	var r:=stage.race
	r.time=20.
	r.reserve=3.
	r.power=Kit.CANOPY
	_actions(true)
	stage._step()
	_check(r.reserve==2. and r.power==-1 and r.items.canopy[0]>r.time,"simultaneous Shift and E activate both actions")
	r.power=Kit.FIREFLY
	stage._step()
	_check(r.reserve==2. and r.power==Kit.FIREFLY,"holding actions cannot spend additional items or charges")
	_actions(false)
	stage._step()
	_actions(true)
	stage._step()
	_actions(false)
	_check(r.reserve==1. and r.power==-1 and r.items.firefly[0]>r.time and r.boost>1.,
			"new presses can chain boosts and activate a new pickup")
	r.completed=Race.LAPS
	r.laps.assign([65.,63.,62.])
	r.finish_rank=2
	_key(stage,KEY_P)
	_key(stage,KEY_I)
	await _redraw(hud)
	_check(not stage.paused and hud.text.has("Race again") and hud.text.has("Items off"),"finish screen accepts supply changes and ignores pause")
	_key(stage,KEY_ENTER)
	_check(not stage.race.items.enabled and stage.race.completed==0 and not stage.race.automatic,
			"manual replay from finish keeps supply preference")

func _mounted() -> void:
	park="JOTR HUD"
	set_meta("code","JOTR")
	set_meta("items",true)
	var stage:=Stage.new()
	var hud:=Probe.new()
	stage.hud.free()
	stage.hud=hud
	root.add_child(stage)
	stage.set_process(false)
	# Specify the input for keyboard legends even with a controller connected.
	stage.controls.bind_device(stage.controls.KEYBOARD)
	await _redraw(hud)
	_check(stage.waiting and hud.text.has("Drive") and hud.text.has("Items on") and hud.badges.size()==7,"grid advertises all seven items")
	_key(stage,KEY_I)
	await _redraw(hud)
	_check(not stage.race.items.enabled and hud.text.has("Items off") and hud.badges.is_empty(),"grid toggle hides the pool")
	_key(stage,KEY_I)
	_key(stage,KEY_ENTER)
	await _inventory(stage,hud)
	await _meter(stage,hud)
	await _pause(stage,hud)
	await _controls(stage,hud)
	stage.music.stop()
	# Allow the dummy audio backend to release voices queued by the key presses.
	await create_timer(.16).timeout
	stage.free()

func _run() -> void:
	for stop:Dictionary in Trip.STOPS:
		park=stop.code
		match park:
			"JOTR":route=preload("res://route.gd").new()
			"BRCA":route=preload("res://bryce/route.gd").new()
			_:route=preload("res://atlas/route.gd").new(park)
		var before:=checks
		_activation()
		_defence()
		_rolls()
		_gust()
		_fireflies()
		_acceleration()
		_momentum()
		_recovery()
		_lapping()
		print("%s  %d checks"%[park,checks-before])
	await _mounted()
	for message in failures:printerr("FAIL  ",message)
	print("Effects checks passed  %d / %d"%[checks-failures.size(),checks])
	quit(0 if failures.is_empty() else 1)

extends SceneTree
## Run headless with --script res://tests/pilots.gd. Exercises decisions
## separately from vehicle motion, then checks them together in a live pack.
## Append -- balance JOTR for matched three-lap comparisons.
const Race:=preload("res://race.gd")
const Kit:=preload("res://items.gd")
const Route:=preload("res://route.gd")
var route:RefCounted=Route.new()
var failures:=PackedStringArray()
var checks:=0

func _init()->void:
	var args:=OS.get_cmdline_user_args()
	if "balance" in args:
		var arg:=args.find("balance")+1
		_balance(args[arg] if arg<args.size() else "JOTR")
		quit(int(not failures.is_empty()))
		return
	_traffic()
	_navigation()
	_items()
	_difficulty()
	_pack()
	for message in failures:printerr("FAIL  ",message)
	print("Pilot checks passed  %d / %d"%[checks-failures.size(),checks])
	quit(int(not failures.is_empty()))

func _check(ok:bool,message:String)->void:
	checks+=1
	if not ok:failures.append(message)

func _scene(d:=54.,x:=.0)->Race:
	var r:=Race.new(route)
	r.automatic=false
	r.time=12.
	for i in Race.DRIVERS:
		r.meters[i]=d-42.-i*33.
		r.speed[i]=24.
		r.lane[i]=0.
		r.intention[i]=0.
	r.meters[1]=d
	r.lane[1]=x
	r.intention[1]=x
	return r

func _traffic()->void:
	for side in [-1.,1.]:
		var r:=_scene()
		# Idling kart in front, third kart overlapping only on one flank.
		r.meters[0]=r.meters[1]+6.
		r.speed[0]=.0
		r.meters[2]=r.meters[1]
		r.lane[2]=side*2.2
		r.pilots.think(r)
		_check(r.pilots.throttle[1]<0.,"brake for a stopped leader")
		_check(r.pilots.line[1]*side< -2.,"pass on the open side")
		r.time+=.18
		r.meters[0]+=25.
		r.meters[2]-=25.
		r.pilots.think(r)
		_check(r.pilots.line[1]*side< -2.,"hold the committed side past a transient gap")
	var seam:=_scene(route.length-3.)
	seam.meters[0]=3.
	seam.speed[0]=.0
	seam.pilots.think(seam)
	_check(seam.pilots.throttle[1]<0.,"brake for a slower kart across the lap seam")
	var other_path:=_scene(route.paths[1][0]+43.)
	other_path.branch[0]=1
	other_path.meters[0]=other_path.meters[1]+6.
	other_path.speed[0]=.0
	other_path.pilots.think(other_path)
	_check(other_path.pilots.throttle[1]>.0,"no phantom traffic on the other road")

	var ghost:=_scene()
	ghost.meters[0]=ghost.meters[1]+6.
	ghost.speed[0]=.0
	ghost.out_time[0]=-.4
	ghost.pilots.think(ghost)
	_check(ghost.pilots.throttle[1]>.0,"ignore rejoining traffic until it is solid")
	var towed:=_scene()
	towed.items.held[1]=Kit.SUN
	towed.items.bank[1]=1.
	towed.out_time[1]=.5
	towed.pilots.think(towed)
	_check(towed.items.bank[1]==1. and towed.items.held[1]==Kit.SUN,"no AI spending during a tow")

func _navigation()->void:
	for mode in ["hot","closed","empty","reserve"]:
		var jump:float=route.paths[2][0]
		var r:=_scene(jump-(63. if mode=="reserve" else 9.),-1.95)
		r.pilots.driver=6  # Riff is willing to try the split on the first lap.
		if mode=="closed":r.time=15.14
		r.items.bank[1]=.0 if mode=="empty" else 1.
		r.pilots.think(r)
		_check(bool(r.pilots.fork[1])==(mode=="hot"),mode+" predicts eligible jump")
		_check(r.items.boosts[1]==int(mode=="hot"),mode+" spends exactly one saved charge at the ramp")
		if mode=="hot":_check(r.pilots.line[1]<-.65,"jump rider aims left")
	var cautious:=_scene(route.paths[2][0]-9.,-1.95)
	cautious.items.bank[1]=1.
	cautious.pilots.think(cautious)
	_check(not cautious.pilots.fork[1],"Rally pack learns the shortcut after the first lap")
	var sand:float=route.paths[1][0]
	var r:=_scene(sand-25.)
	r.pilots.driver=6 # Riff, a shortcut explorer, is in seat one.
	r.pilots.think(r)
	_check(r.pilots.fork[1] and r.pilots.line[1]<-.65,"Riff seeks the sand line")
	r=_scene(sand-25.)
	r.pilots.driver=1 # Gus prefers the steady line.
	r.pilots.think(r)
	_check(not r.pilots.fork[1] and r.pilots.line[1]>.65,"Gus stays on the main road")
	r=_scene(320.,3.5)
	r.pilots.think(r)
	_check(r.pilots.line[1]<=2.55,"makes room at the edge of a gravel bank")

func _items()->void:
	var r:=_scene()
	r.items.held[1]=Kit.STONE
	r.items.caught[1]=r.time-1.2
	r.pilots.think(r)
	_check(r.items.held[1]==Kit.STONE,"hold the stone until there is a target")
	r.meters[0]=r.meters[1]+9.
	r.time+=.24
	r.pilots.think(r)
	_check(r.items.uses[1]==1 and r.items.rolls.size()==1,"use the stone with a clear line")
	r=_scene()
	r.items.held[1]=Kit.CANOPY
	r.items.caught[1]=r.time-.4
	r.items.rolls.append({"owner":3,"path":0,"kind":Kit.WEED,"x":0.,"d":r.meters[1]+10.,"pace":4.6,"dx":0.})
	r.pilots.think(r)
	_check(r.items.canopy[1]>r.time and absf(r.pilots.line[1])>1.6,"protect and avoid an oncoming tumbleweed")
	r=_scene()
	r.items.bank[1]=1.
	r.items.bank[0]=1.
	r.items.held[1]=Kit.SUN
	r.items.caught[1]=0.
	r.items.enabled=false
	r.pilots.think(r)
	_check(r.items.boosts[1]==1 and not r.items.uses[1],"a clean race retains earned Momentum")
	_check(r.items.bank[0]==1. and r.items.boosts[0]==0 and r.items.uses[0]==0,"manual driver keeps control")

	for mode in ["inside","outside"]:
		r=_scene(route.supplies()[0]*route.length-12.,1.16)
		var open:=1 if mode=="inside" else 3
		for k in 4:
			if k!=open:r.items.gates[k].ready=r.time+5.
		r.pilots.think(r)
		_check(absf(r.pilots.line[1]-r.items.gates[open].x)<.72,"target the available "+mode+" supply")

func _difficulty()->void:
	var last:=-1.
	for level in 3:
		var r:=_scene(267.)
		r.difficulty=level
		var before:=r.speed.duplicate()
		var along:=r.meters.duplicate()
		r.pilots.think(r)
		_check(r.speed==before and r.meters==along,"planners never write speed or position")
		_check(r.pilots.throttle[1]>last and r.pilots.throttle[1]<=1.,"higher difficulty takes more corner-entry risk")
		last=r.pilots.throttle[1]
		var wet:=_scene(267.)
		wet.difficulty=level
		wet.frost=1.
		wet.pilots.think(wet)
		_check(wet.pilots.throttle[1]<last,"lift earlier in snow")

func _pack()->void:
	var a:=Race.new(route)
	var b:=Race.new(route)
	for r in [a,b]:
		r.items.seed_draws(301)
		for tick in 1100:r.advance()
	_check(a.meters==b.meters and a.lane==b.lane and a.items.uses==b.items.uses,"repeatable starts")
	_check(Array(a.meters).min()>255.,"all twelve clear the first turns")
	_check(Array(a.items.uses.slice(1)).max()>0,"live CPU field deploys supplies")
	_check(Array(a.items.boosts.slice(1)).max()>0,"live pack banks and spends Momentum")

# Repeatable control inputs, fixed weather and no help from Watch mode.
# Compare the same driver at each level. Finishing places are measurements,
# never assertions or performance targets in the production controller.
func _balance(code:String)->void:
	if code=="BRCA":route=preload("res://bryce/route.gd").new()
	elif code!="JOTR":
		if not FileAccess.file_exists("res://atlas/"+code+"/line.dat"):
			printerr("Unknown course ",code)
			failures.append(code)
			return
		route=preload("res://atlas/route.gd").new(code)
	var styles:=["steady","assertive"]
	if code=="JOTR":styles.append("shortcuts")
	print("park,level,controller,place,time,boosts,impacts,rescues,sand,jumps")
	for level in 3:
		for mode:String in styles:
			var r:=Race.new(route)
			r.automatic=false
			r.difficulty=level
			if code in ["ROMO","MORA"]:r.frost=1.
			if code in ["OLYM","ACAD"]:r.damp=1.
			if code in ["WHSA","SUCR"]:r.grit=1.
			for tick in 35000:
				_manual(r,mode)
				if r.completed>=Race.LAPS:break
			if r.completed<Race.LAPS:
				printerr("FAIL  No finish ",mode," level ",level)
				failures.append(mode)
			print("%s,%s,%s,%d,%.3f,%d,%d,%d,%d,%d"%[code,r.pilots.LEVELS[level],mode,r.finish_rank,r.clock,r.items.boosts[0],r.dynamics.impacts,r.rescues[0],r.sand_count,r.jump_count])

func _manual(r:Race,mode:String)->void:
	if mode=="steady":
		r.advance(1.,clampf(-r.lane[0]*.24,-1.,1.))
		return
	var bend:float=route.curve(r.meters[0]+r.speed[0]*.26)
	var steer:=clampf(bend*.64-r.lane[0]*.25,-1.,1.)
	var jumps:=mode=="shortcuts"
	var jump:float=r.branches[1]-fposmod(r.meters[0],r.total)
	if jumps:
		# Use the same steering controls. Set up on the left for each
		# split, then center the kart on the physically narrower road.
		var sand:float=r.branches[0]-fposmod(r.meters[0],r.total)
		var setup:=(sand>.0 and sand<52.) or (jump>.0 and jump<52.)
		if setup or r.branch[0]!=0:
			var aim:=-2.1 if setup else .0
			bend=route.bend(r.meters[0]+r.speed[0]*.26,r.branch[0])
			steer=clampf(bend*.38+(aim-r.lane[0])*.33-r.lateral[0]*.046,-1.,1.)
	var ready:=r.reserve>=1. and r.boost<=0.
	var spend:=ready and absf(bend)<.28
	if jumps and jump>.0 and jump<160.:spend=ready and jump<14.
	var hop:=absf(bend)>.36 and (not jumps or r.branch[0]!=2)
	r.advance(1.,steer,hop,spend,r.power>=0 and r.items.caught[0]<r.time-.3)

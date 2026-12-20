extends SceneTree
## Run with godot --headless --script res://tests/supplies.gd.
## Most scenarios use the production race controller directly. For photo
## finishes we supply two exact crossing intervals to the production arbiter
## so the contact solver cannot push the karts apart before the test.

const Stage := preload("res://corner.gd")
const Race := preload("res://race.gd")
const Badges := preload("res://trail_badges.gd")
const WAIT := preload("res://items.gd").RETURN

# Record actual HUD draw requests without needing a GPU or comparing pixels.
class Display:
	extends "res://hud.gd"
	var icons := PackedInt32Array()
	var captions := PackedStringArray()

	func _draw() -> void:
		icons.clear()
		captions.clear()
		super._draw()

	func _badge(id: int, center: Vector2, diameter: float) -> void:
		icons.append(id)
		super._badge(id, center, diameter)

	func _label(txt: String, x: float, y: float, h: int, ink:=PAPER, italic:=false, align:=0, stroke:=0) -> void:
		captions.append(txt)
		super._label(txt, x, y, h, ink, italic, align, stroke)


var failures := PackedStringArray()
var checks := 0
var park := ""
var route: RefCounted

func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, description: String) -> void:
	checks += 1
	if not ok:
		failures.append(park+"  "+description)


func _race() -> Race:
	var r := Race.new(route)
	r.time = 20.0
	r.automatic = false
	return r


func _line_up(r: Race, driver: int, col: int) -> void:
	var g := r.items.gates[col]
	r.meters[driver] = g.d-0.14
	r.lane[driver] = g.x
	r.intention[driver] = g.x
	r.speed[driver] = 26.0


func _adjacent() -> void:
	var r := _race()
	var kit := r.items
	for i in 4:
		_line_up(r, i, i)
		_check(not kit.gates[i].has("kind"), "a lane never preselects the next item")
	r.advance(1.0)
	_check(kit.catches.size() == 4, "four adjacent karts can collect in one simulation tick")
	_check(r.events.count("pickup") == 1, "only the local driver plays the pickup cue")
	for i in 4:
		var gate := kit.gates[i]
		_check(kit.held[i] in range(Badges.ART.size()) and gate.owner == i and kit.pickups[i] == 1,
				"lane %d awards a mystery item to the right driver" % i)
		_check(kit.caught[i] == r.time and is_equal_approx(gate.ready-r.time, WAIT),
				"lane %d uses the simulation clock for its cooldown" % i)
	var consistent := true
	for event in kit.catches:
		var gate := kit.gates[event.owner]
		var point: Vector3 = route.track(gate.d, gate.path, gate.x)
		consistent = consistent and event.pos.is_equal_approx(point) and event.kind == kit.held[event.owner]
	_check(consistent, "catch visuals reveal the right item at each lane")


func _contest(first: float, second: float) -> int:
	var r := _race()
	var kit := r.items
	var gate := kit.gates[1]
	var prev := r.meters.duplicate()
	for i in 2:
		# The fraction is the instant of crossing within a single 60 Hz tick.
		var fraction := first if i == 0 else second
		prev[i] = gate.d-fraction*0.5
		r.meters[i] = prev[i]+0.5
		r.lane[i] = gate.x
	kit.collect(r, prev)
	var winner: int = gate.owner
	_check(winner in [0,1] and kit.catches.size() == 1 and gate.turns == 1,
			"contested lane issues exactly one catch")
	if winner in [0,1]:
		_check(kit.held[winner] >= 0 and kit.held[1-winner] == -1 and kit.row[0] == 1 and kit.row[1] == 1,
				"loser gets no duplicate and both advance to the next row")
	return winner


func _cross(r: Race, driver: int, col: int, lap := 0) -> void:
	var g := r.items.gates[col]
	var d: float = g.d+lap*r.total
	r.lane[driver] = g.x
	r.meters[driver] = d-0.1
	var before := r.meters.duplicate()
	r.meters[driver] = d+0.15
	r.items.collect(r,before)


func _full_bank() -> void:
	var r := _race()
	var kit := r.items
	r.reserve = 3.
	_line_up(r,0,1)
	# Find a draw that yields a spare without forcing a gate's contents.
	for test_seed in 4096:
		kit.seed_draws(test_seed)
		if kit._draw(r,0) == kit.SUN:
			kit.seed_draws(test_seed)
			break
	_cross(r, 0, 1)
	_check(r.power == kit.SUN and kit.pickups[0] == 1 and kit.gates[1].owner == 0, "full bank can carry a spare Sunburst")
	kit.activate(r, 0)
	_check(r.power == kit.SUN and kit.uses[0] == 0 and r.reserve == 3., "pressing item while full keeps the spare")
	_cross(r, 0, 5)
	_check(r.power == kit.SUN and kit.pickups[0] == 1, "passing other offers keeps the saved refill")
	kit.spend(r, 0)
	_check(r.reserve == 2. and r.power == kit.SUN, "spending a boost never auto-uses a refill")
	kit.spend(r, 0)
	kit.activate(r, 0)
	_check(r.reserve == 3. and r.power == -1 and kit.uses[0] == 1, "refill restores two charges on demand")


func _cooldown() -> void:
	var r := _race()
	var kit := r.items
	var gate := kit.gates[1]
	var start := r.time
	_cross(r,0,1)
	_check(WAIT <= .20, "a following kart waits at most a fifth of a second")
	r.time = start+WAIT-.001
	_cross(r,1,1)
	_check(kit.held[1] == -1 and gate.owner == 0 and gate.turns == 1, "same lane still unavailable just before refill")
	r.meters[2] = gate.d-0.01
	r.lane[2] = gate.x
	r.time = start+WAIT
	kit.collect(r,r.meters.duplicate())
	_check(kit.held[2] == -1 and kit.row[2] == 0, "standing behind a returning token does not collect it")
	var previous := r.meters.duplicate()
	r.meters[2] = gate.d
	kit.collect(r,previous)
	_check(kit.held[2] in range(Badges.ART.size()) and gate.owner == 2 and gate.turns == 2,
			"crossing exactly on the refill awards another draw")
	_check(kit.held[1] == -1 and kit.pickups[1] == 0, "an earlier miss cannot claim the respawn from beyond the line")
	r.time = start+2.0
	_cross(r,1,1)
	_check(kit.pickups[1] == 0 and gate.turns == 2, "backtracking cannot farm an old row")


func _occupied_slot() -> void:
	var r := _race()
	_cross(r,0,1)
	var held := r.power
	var caught := r.items.caught[0]
	var next := 4
	r.time += 2.0
	r.events.clear()
	_cross(r,0,next)
	_check(r.power == held and r.items.caught[0] == caught and r.items.pickups[0] == 1,
			"a full item slot preserves the previous item and pickup time")
	_check(r.items.row[0] == 2 and r.items.gates[next].turns == 0 and not r.events.has("pickup"),
			"driving past with a full slot leaves the token available")
	_cross(r,1,0)
	r.items.activate(r,1)
	_cross(r,1,next)
	_check(r.items.gates[next].owner == 1 and r.items.pickups[1] == 2, "another kart can collect the untouched lane")


func _misses() -> void:
	for reason in ["wide","airborne","other path"]:
		var r := _race()
		var gate := r.items.gates[3]
		_line_up(r,0,3)
		match reason:
			"wide": r.lane[0] = gate.x+1.8
			"airborne": r.air_height[0] = 2.4
			"other path": r.branch[0] = 1
		var prev := r.meters.duplicate()
		r.meters[0] = gate.d+0.12
		r.items.collect(r,prev)
		_check(r.power == -1 and r.items.catches.is_empty() and gate.turns == 0 and r.items.row[0] == 1,
				"%s crossing misses without consuming a badge" % reason)
		r.air_height[0] = 0.0
		r.branch[0] = 0
		_cross(r,0,4)
		_check(r.power >= 0 and r.items.pickups[0] == 1, "eligible again after a %s miss" % reason)


func _lap_wrap() -> void:
	var r := _race()
	var kit := r.items
	var rows := kit.stations.size()
	_check(rows == route.supplies().size() and kit.gates.size() == 4*rows, "the circuit supplies four badges per row")
	var correct := true
	for lap in 2:
		for index in rows:
			var col := index*4+2
			r.reserve = 0.
			_cross(r,0,col,lap)
			correct = correct and r.power in range(Badges.ART.size()) and kit.row[0] == lap*rows+index+1
			kit.activate(r,0)
			r.time += 3.0
			kit.tick(r)
		if lap == 0:
			var before := r.meters.duplicate()
			r.meters[0] = r.total+.3
			kit.collect(r,before)
			_check(kit.pickups[0] == rows and r.power == -1, "the finish seam does not act as another supply gate")
	_check(correct and kit.pickups[0] == rows*2, "every row can be collected once on each unwrapped lap")
	_check(kit.gates[2].turns == 2 and kit.gates[-2].turns == 2, "first and last rows reset eligibility on the next lap")


func _redraw(hud: Display) -> void:
	hud.queue_redraw()
	await process_frame
	await process_frame


func _mounted(stage: Stage, hud: Display) -> void:
	var r := stage.race
	var kit := r.items
	# A paired desktop controller may be active when the scene starts.
	# Pin the keyboard path for these assertions, then check the pad too.
	stage.controls.bind_device(stage.controls.KEYBOARD)
	stage.waiting = true
	await _redraw(hud)
	var pool := hud.icons.duplicate()
	pool.sort()
	_check(Array(pool) == range(Badges.ART.size()), "grid displays every badge once")
	stage.waiting = false
	r.time = 20.0
	r.automatic = false
	_line_up(r,0,1)
	var col := 1
	kit.seed_draws(311)
	var gate := stage.pickups.gates[col]
	stage._motion_tick()
	stage._move()
	_check(gate.coin.is_visible_in_tree() and gate.coin.material_override == stage.pickups.faces[Badges.MYSTERY],
			"mounted pin conceals its contents")
	for j in 4:
		var neighbor := stage.pickups.gates[j]
		_check(neighbor.coin.material_override == gate.coin.material_override and
				neighbor.pad.material_override == gate.pad.material_override and
				neighbor.halo.material_override == gate.halo.material_override,
				"the whole row has the same face, halo and socket")
	stage._step()
	stage._move()
	await _redraw(hud)
	var shown := r.power
	_check(shown in range(Badges.ART.size()) and hud.icons == PackedInt32Array([shown]) and hud.captions.has("E"),
			"the real item is revealed in the action slot on contact")
	stage.controls.using_pad = true
	await _redraw(hud)
	_check(hud.captions.has("L") and not hud.captions.has("E"), "the same item uses the left shoulder on a controller")
	stage.controls.using_pad = false
	_check(not gate.coin.visible and stage.pickups.catches.size() > 0 and stage.pickups.catches[0].visible,
			"collection hides the offer and starts the catch animation")
	var collected := r.time
	stage.pickups.pose(collected+.125,stage.field,stage.camera)
	_check(stage.pickups.catches[0].material_override == stage.pickups.faces[shown],
			"the pin flips over to the same prize as the slot")
	r.advance(1.0,0.0,false,false,true)
	stage._motion_tick()
	stage._move()
	await _redraw(hud)
	_check(r.power == -1 and kit.kind[0] == shown and hud.icons == PackedInt32Array([shown]) and not hud.captions.has("E"),
			"using the item changes the slot to active feedback without a second use prompt")
	# Inspect the returned token from a following kart. The view fades
	# tokens under the camera as we drive past them.
	r.meters[0] = kit.gates[col].d-9.
	r.time = collected+WAIT-.001
	stage.pickups.pose(r.time,stage.field,stage.camera)
	_check(not gate.coin.visible, "spent token stays hidden during cooldown")
	r.time = collected+WAIT
	stage.pickups.pose(r.time,stage.field,stage.camera)
	_check(gate.coin.visible and gate.coin.material_override == stage.pickups.faces[Badges.MYSTERY] and gate.coin.scale.x > .5,
			"the replacement is legible and anonymous the moment it can be taken")
	r.time += 4.0
	await _redraw(hud)
	_check(hud.icons.is_empty(), "the used badge leaves the HUD after expiry")
	r.reserve = 3.
	r.power = kit.SUN
	kit.caught[0] = r.time
	await _redraw(hud)
	_check(hud.captions.has("Saved for later") and not hud.captions.has("E"), "full meter shows stored Sunburst")
	kit.spend(r, 0)
	await _redraw(hud)
	_check(hud.captions.has("Refill boost") and hud.captions.has("E"), "item prompt returns as soon as a charge is spent")
	stage.race = _race()
	r = stage.race
	r.items.enabled = false
	_line_up(r,0,1)
	stage._step()
	stage._move()
	await _redraw(hud)
	_check(r.power == -1 and r.items.catches.is_empty() and not r.events.has("pickup"), "disabled items do not collect")
	_check(not stage.pickups.visible and hud.icons.is_empty(), "disabled supply gates and item slot stay hidden")
	stage.waiting = true
	await _redraw(hud)
	_check(hud.icons.is_empty(), "disabled pre-race pool is hidden")
	stage.waiting = false
	r.set_boosts(false)
	r.gears[0].gear = 3
	await _redraw(hud)
	_check(hud.captions.has("GEAR 4") and not hud.captions.has("MOMENTUM"), "driving only shows real gear without charge HUD")
	_check(not hud.captions.has("SHIFT") and hud.icons.is_empty(), "no unavailable power prompts")
	stage._begin(false)
	_check(not stage.race.items.enabled and not stage.race.items.boosts_enabled, "restart preserves driving only")


func _run() -> void:
	for bryce in [false,true]:
		park = "Bryce Canyon" if bryce else "Joshua Tree"
		set_meta("bryce",bryce)
		set_meta("items",true)
		var stage := Stage.new()
		var hud := Display.new()
		stage.hud.free()
		stage.hud = hud
		root.add_child(stage)
		stage.capturing = true
		route = stage.route
		var before := checks
		_adjacent()
		_check(_contest(.85,.15) == 1 and _contest(.15,.85) == 0, "earlier crossing wins independent of driver index")
		var winner := _contest(.5,.5)
		_check(winner == _contest(.5,.5), "an exact tie is deterministic")
		_cooldown()
		_full_bank()
		_occupied_slot()
		_misses()
		_lap_wrap()
		await _mounted(stage,hud)
		print("%s  %d rows  %d checks" % [park, route.supplies().size(), checks-before])
		stage.music.stop()
		await create_timer(.22).timeout
		stage.free()
	for message in failures:
		printerr("FAIL  ", message)
	print("Supply checks passed  %d / %d" % [checks-failures.size(),checks])
	quit(0 if failures.is_empty() else 1)

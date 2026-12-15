extends SceneTree
## Run from the project root with godot --headless --script res://tests/collisions.gd.
## The fixture replaces only the road geometry. Every response comes from the
## production race controller and contact solver, including the real fork tests.

const Race := preload("res://race.gd")
const Course := preload("res://route.gd")
const Collision := preload("res://collisions.gd")
const WIDTH := Collision.HW * 2.0
const LENGTH := Collision.HL * 2.0

class Straight:
	extends RefCounted
	var length := 2000.0
	var paths := [[], [540.0], [900.0]]

	func chain(station: float) -> float:
		return station

	func axis(d: float, _path: int) -> Vector3:
		return Vector3(0, 0, -d)

	func facing(_d: float, _path: int) -> Basis:
		return Basis.IDENTITY


var failures := PackedStringArray()
var checks := 0

func _init() -> void:
	var route := Course.new()
	_rear()
	_glance()
	_clear_pass()
	_queue()
	_vertical()
	_forks(route)
	_lap_boundary(route)
	_canopy()
	_yawed()
	_pinned()
	_resting()
	_full_step(route)
	for message in failures:
		printerr("FAIL  ", message)
	print("Collision checks passed  %d / %d" % [checks - failures.size(), checks])
	quit(0 if failures.is_empty() else 1)


# Do not use assert here. These checks should also run in release builds.
func _expect(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)


func _fixture(route: RefCounted = null) -> Race:
	var r := Race.new(route if route != null else Straight.new())
	r.time = 12.25
	r.automatic = false
	# Keep unused cars away from one another and all test sites.
	for i in Race.DRIVERS:
		_place(r, i, 150.0 + 18.0*i, 0.0, 0.0)
	return r


func _place(r: Race, i: int, d: float, x: float, speed: float, lateral := 0.0) -> void:
	r.meters[i] = d
	r.lane[i] = x
	r.intention[i] = x
	r.speed[i] = speed
	r.lateral[i] = lateral


func _coast(r: Race, count: int) -> void:
	# Isolate the collision response from throttle and AI steering.
	r.time += Race.H
	for i in count:
		r.meters[i] += Race.H*r.speed[i]
		r.lane[i] += Race.H*r.lateral[i]
	r.dynamics.resolve(r)


func _rear() -> void:
	var r := _fixture()
	_place(r, 0, 0.0, 0.0, 32.0)
	_place(r, 1, LENGTH-0.22, 0.0, 13.0)
	r.dynamics.resolve(r)
	_expect(r.speed[0] < 31.0 and r.speed[1] > 14.0, "rear impact transfers speed to the leading kart")
	_expect(r.speed[0] <= r.speed[1]+0.01, "the trailing kart no longer closes after contact")
	_expect(r.meters[1]-r.meters[0] >= LENGTH-0.03, "nose and tail separate")
	_expect(absf(r.lateral[0])+absf(r.lateral[1]) < 0.05, "square hit introduces no sideways shove")
	_expect(r.hit[0] > 0 and r.hit[1] > 0 and r.shock > 0, "both drivers and player camera register the hit")
	for i in 8:
		_coast(r, 2)
	_expect(r.events.count("bump") == 1 and r.dynamics.impacts == 1, "one impact cannot retrigger each solver pass")


func _glance() -> void:
	for side in [-1.0, 1.0]:
		var r := _fixture()
		_place(r, 0, 0.0, 0.0, 21.0, 5.0*side)
		_place(r, 1, 1.04, (WIDTH-0.15)*side, 19.0)
		r.dynamics.resolve(r)
		_expect((r.lane[1]-r.lane[0])*side >= WIDTH-0.03, "glancing contact clears the sidewall on side %s" % side)
		_expect(r.lateral[1]*side > 0.1 and (r.lateral[0]-r.lateral[1])*side <= 0.01, "glancing impulse travels across the axle")
		_expect(r.speed[0] > 16.0 and r.speed[1] > 16.0, "a side rub preserves forward motion")
		_expect(absf(r.yaw_vel[0]) > 0.01 and r.impact_side[0]*side > 0, "off-centre strike turns the kart and reports the correct side")


func _clear_pass() -> void:
	var r := _fixture()
	_place(r, 0, -4.0, 0.0, 31.0)
	_place(r, 1, 0.0, WIDTH+0.13, 11.0)
	for i in 24:
		_coast(r, 2)
	_expect(r.meters[0] > r.meters[1]+3.0, "near miss actually passes front to back")
	_expect(r.dynamics.impacts == 0 and r.shock == 0 and not r.events.has("bump"), "clear side gap has no impact feedback")
	_expect(r.events.count("clean_pass") == 1 and is_equal_approx(r.reserve, .2), "a clean close pass earns its own cue and fractional Momentum")
	_expect(is_equal_approx(r.speed[0], 31.0) and is_equal_approx(r.lane[1], WIDTH+0.13), "near miss never exchanges speed or moves the other kart")


func _queue() -> void:
	var r := _fixture()
	const N := 6
	for i in N:
		_place(r, i, i*(LENGTH-0.16), 0.0, 32.0-5.0*i)
	var smallest_gap := INF
	for tick in 18:
		_coast(r, N)
		for i in range(1, N):
			smallest_gap = minf(smallest_gap, r.meters[i]-r.meters[i-1])
	_expect(smallest_gap > LENGTH-0.48, "pileup preserves order without a deep overlap (minimum gap %.3f)" % smallest_gap)
	_expect(r.speed[0] < 30.0 and r.speed[N-1] > 9.0, "compression reaches the front of the queue")
	var stable := true
	for i in N:
		stable = stable and r.speed[i] >= 0 and r.speed[i] < 34.0 and is_finite(r.meters[i])
		if i > 0:
			stable = stable and r.meters[i]-r.meters[i-1] > LENGTH-0.04
	_expect(stable, "a six-kart pileup settles without clipping or runaway speed")


func _vertical() -> void:
	# The actual ramp's elevation is already in route.axis. A manual hop
	# contributes its additional world height through hop_height.
	for jumper in [0, 1]:
		var r := _fixture()
		_place(r, 0, -3.0, 0.0, 32.0)
		_place(r, 1, 0.0, 0.0, 12.0)
		r.hop_height[jumper] = 2.6
		r.air_height[jumper] = 2.6
		for i in 20:
			_coast(r, 2)
		_expect(r.meters[0] > r.meters[1]+3.0 and r.dynamics.impacts == 0, "vertically clear crossing passes without an invisible wall")
		_expect(r.shock == 0 and r.events.is_empty(), "vertically separated karts give no bump feedback")


func _forks(route: Course) -> void:
	for path in [1, 2]:
		var r := _fixture(route)
		var d := route.chain(620.0 if path == 1 else 946.0)
		_place(r, 0, d, 0.0, 34.0)
		_place(r, 1, d, 0.0, 11.0)
		r.branch[1] = path
		_expect(route.axis(d, 0).distance_to(route.axis(d, path)) > 5.0, "fork fixture samples distinct world positions")
		r.dynamics.resolve(r)
		_expect(r.dynamics.impacts == 0 and r.meters[0] == d and r.meters[1] == d and r.lane[0] == 0 and r.lane[1] == 0, "same station on separated routes is safe, branch %d" % path)
		# Conversely, a different path ID cannot ghost through the shared trunk.
		var start: float = route.paths[path][0]
		_place(r, 0, start-0.9, 0.0, 34.0)
		_place(r, 1, start+0.9, 0.0, 11.0)
		r.dynamics.resolve(r)
		_expect(r.hit[0] > 0 and r.speed[1] > 12.0 and r.meters[1]-r.meters[0] > 2.1, "shared trunk still collides across branch IDs, branch %d" % path)


func _lap_boundary(route: Course) -> void:
	var r := _fixture(route)
	_place(r, 0, route.length-0.95, 0.0, 33.0)
	_place(r, 1, 0.95, 0.0, 12.0)
	r.dynamics.resolve(r)
	_expect(r.hit[0] > 0 and r.speed[1] > 13.0, "lapped traffic still collides across station zero")
	_expect(absf(r.meters[0]-route.length) < 2.0 and absf(r.meters[1]) < 2.0, "contact correction preserves each driver's unwrapped lap")


func _canopy() -> void:
	var gains := PackedFloat64Array()
	var shocks := PackedFloat64Array()
	for age in [10.0, 0.1, 5.0]:
		var r := _fixture()
		r.canopy = r.time-age
		_place(r, 0, LENGTH-0.21, 0.0, 15.0)
		_place(r, 1, 0.0, 0.0, 29.0)
		r.dynamics.resolve(r)
		gains.append(r.speed[0]-15.0)
		shocks.append(r.shock)
		_expect(r.meters[0]-r.meters[1] > LENGTH-0.03 and r.speed[1] < 28.0, "Canopy never lets the attacker drive through the player")
	_expect(gains[1] >= 0 and gains[1] < 0.8*gains[0] and shocks[1] < shocks[0], "active Canopy reduces the shove and camera shock")
	_expect(is_equal_approx(gains[0], gains[2]) and is_equal_approx(shocks[0], shocks[2]), "Canopy protection expires")


func _yawed() -> void:
	var r := _fixture()
	var angle := 0.51
	_place(r, 0, 0.0, 0.0, 25.0, 4.0)
	_place(r, 1, 0.0, WIDTH+0.12, 25.0)
	r.slip[0] = angle
	r.slip[1] = angle
	r.dynamics.resolve(r)
	# Side-to-side distance exceeds a straight kart's width, but the two
	# parallel rotated bodies overlap when projected on their own axles.
	var dx := r.lane[1]-r.lane[0]
	var dd := r.meters[1]-r.meters[0]
	var clearance := dx*cos(angle)-dd*sin(angle)
	_expect(r.dynamics.impacts > 0 and clearance > WIDTH-0.03, "rotated side panels cannot pass through one another")


func _pinned() -> void:
	for side in [-1.0, 1.0]:
		var r := _fixture()
		var edge := r.bound[1]
		_place(r, 0, 0.0, side*(edge-WIDTH+0.24), 21.0, 8.0*side)
		_place(r, 1, 0.0, side*edge, 21.0)
		r.dynamics.resolve(r)
		_expect(absf(r.lane[1]) <= edge+0.001 and absf(r.lane[0]) <= edge+0.001, "contact cannot push a kart beyond the road")
		_expect((r.lane[1]-r.lane[0])*side > WIDTH-0.04, "clamping the outer car does not trap the inside car in it")


func _resting() -> void:
	var r := _fixture()
	_place(r, 0, 0.0, 0.0, 0.0)
	_place(r, 1, 0.0, 0.0, 0.0)
	for i in 8:
		_coast(r, 2)
	_expect(absf(r.lane[1]-r.lane[0]) > WIDTH-0.04 or absf(r.meters[1]-r.meters[0]) > LENGTH-0.04, "coincident stationary bodies separate")
	_expect(r.speed[0] == 0 and r.speed[1] == 0 and r.lateral[0] == 0 and r.lateral[1] == 0 and r.events.is_empty(), "position correction alone creates no speed or sound")


func _full_step(route: Course) -> void:
	# Press the actual controls. A normal hop is much lower than a kart,
	# and neither it nor a shield should allow a high-speed pass through one.
	for mode in ["normal", "hop", "canopy"]:
		var r := _fixture(route)
		_place(r, 0, 50.0, 0.0, 52.0)
		_place(r, 1, 57.0, 0.0, 6.0)
		if mode == "canopy":
			r.power = 0
		var rose := false
		var bumps := 0
		var closest := INF
		for tick in 14:
			r.advance(1.0, 0.0, mode == "hop" and tick == 0, false, mode == "canopy" and tick == 0)
			rose = rose or r.hop_height[0] > 0.05
			bumps += r.events.count("bump")
			closest = minf(closest, r.meters[1]-r.meters[0])
		if mode == "hop":
			_expect(rose, "integration fixture left the ground")
		if mode == "canopy":
			_expect(r.canopy > 12.0 and r.power == -1, "integration fixture deployed Canopy")
		_expect(bumps == 1 and r.speed[1] > 14.0, "%s run reaches a real collision at racing speed" % mode)
		_expect(closest > 1.92, "%s run never tunnels through the lead kart (gap %.3f)" % [mode, closest])

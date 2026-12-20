extends SceneTree
## Sample the release's actual scene graph, wrist solver and facial morphs.
## Tracks 50/51 are absolute motion. All other tracks are additive affines in
## the kart's local space, relative to a matching straight-ahead performance.
const Racer = preload("res://maple.gd")
const Acting = preload("res://racer_acting.gd")
const RATE := 30
const LOOP := 7.5
var driver: Node3D
var nodes: Array[MeshInstance3D] = []
var data := PackedFloat32Array()
var weights := 0

func _initialize() -> void:
	call_deferred("capture")

func collect(node: Node) -> void:
	if node is MeshInstance3D and node.mesh:
		nodes.append(node)
		weights += node.mesh.get_blend_shape_count()
	for child in node.get_children():
		collect(child)

func drive(time: float, speed: float, turn := 0., compression := 0., air := 0., brake := 0.) -> void:
	# Repeated samples of the same physical inputs must have the same settled
	# response. The runtime smooths changes on the simulation clock.
	driver._last_time = -50.
	driver.ride(time, 0., turn, compression, .051*turn, 0., air, 0., brake, speed,
			.22, PackedFloat32Array(), PackedFloat32Array())

func reference() -> Array:
	var pose: Array[Transform3D] = []
	var morph := PackedFloat32Array()
	for node in nodes:
		pose.append(node.global_transform)
		for i in node.mesh.get_blend_shape_count():
			morph.append(node.get_blend_shape_value(i))
	return [pose,morph]

func record(base := []) -> void:
	var snap := reference()
	for j in nodes.size():
		var t: Transform3D = snap[0][j]
		if not base.is_empty():
			var ref: Transform3D = base[0][j]
			t = Transform3D.IDENTITY if t.is_equal_approx(ref) else t * ref.affine_inverse()
		var b := t.basis
		var p := t.origin
		data.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x, b.x.y,b.y.y,b.z.y,p.y, b.x.z,b.y.z,b.z.z,p.z]))
	for j in weights:
		data.append(snap[1][j] if base.is_empty() else snap[1][j]-base[1][j])

func track(key: int, n: int, duration := 1., priority := 0, cooldown := 0.) -> void:
	data.append_array(PackedFloat32Array([key,n,duration,priority,cooldown]))

func export_driver(id: int, file: FileAccess) -> void:
	seed(2026)
	nodes.clear()
	data.clear()
	weights = 0
	driver = Racer.new()
	root.add_child(driver)
	driver.build(true, id, true)
	collect(driver)
	# Includes breathing, blinks, gaze, ears, crests, eyebrows, props and tails.
	for motion in 2:
		var frames := int(LOOP*RATE)
		track(50+motion, frames+1, LOOP)
		for i in frames+1:
			drive(3.2+float(i)/RATE, 32.*motion)
			record()
	# Keep the eyes clear at the reference instant for additive expressions.
	var time := 3.47
	var period := 3.03+fposmod(id*.754,1.31)
	if absf(fposmod(time+id*1.37,period)-2.016) < .15:
		time += .38
	drive(time,0.)
	var idle := reference()
	drive(time,32.)
	var road := reference()
	for j in 5:
		track(52+j,5)
		for i in 5:
			var amount := i*.25
			var turn := -amount if j==0 else amount if j==1 else 0.
			drive(time,32.,turn,.085*amount if j==3 else 0.,amount if j==2 else 0.,amount if j==4 else 0.)
			record(road)
	for action in Acting.TITLES.size():
		var sides := [-1.,1.] if action in [Acting.GRID,Acting.CHECK,Acting.PASS,Acting.LOSE,Acting.DRIFT,Acting.BUMP] else [0.]
		for side in sides:
			driver.acting.cue(action,time,side,true)
			var duration: float = driver.acting.length
			var intervals := maxi(18,ceili(duration*RATE))
			track(action+(24 if side<0 else 0),intervals+1,duration,Acting.PRIORITY[action],Acting.COOLDOWN[action])
			var parked := action==Acting.GRID
			for i in intervals+1:
				var elapsed := duration*float(i)/intervals
				driver.acting.start = time-elapsed
				drive(time,0. if parked else 32.)
				driver._camp.emote(time+elapsed,driver.acting.accent,driver.acting.side)
				record(idle if parked else road)
	var bytes := data.to_byte_array()
	var compressed := bytes.compress(FileAccess.COMPRESSION_DEFLATE)
	file.store_32(id)
	file.store_32(nodes.size())
	file.store_32(weights)
	file.store_32(bytes.size())
	file.store_32(compressed.size())
	file.store_buffer(compressed)
	print(Racer.NAMES[id]," • ",nodes.size()," parts • ",weights," morphs • ",compressed.size()," bytes")
	driver.free()

func capture() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1:
		printerr("Supply the path to cast-acting.bin after --")
		quit(2)
		return
	var file := FileAccess.open(args[0], FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_buffer("PBAC".to_ascii_buffer())
	file.store_32(1)
	file.store_32(Racer.NAMES.size())
	for id in Racer.NAMES.size():
		export_driver(id,file)
	file.close()
	quit()

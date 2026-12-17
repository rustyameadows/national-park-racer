extends SceneTree
## Desktop counterparts to web/audit.cjs and web/roam.cjs. Run with a
## real Forward+ display at 1280 by 720. See web/README.md for commands.
## The script drives the game in memory without changing the player's save.

const PARKS := ["JOTR", "OLYM", "YOSE", "BRCA", "REDW", "ACAD", "MORA", "YELL", "ROMO", "SUCR", "WHSA", "GRSM", "LAVO"]
const VISITS := ["JOTR", "OLYM", "YOSE"]
const DT := 1.0 / 60.0
var stage
var output: String
var saved := 0
var failures := 0

func _init() -> void:
	call_deferred("capture")

func fail(message: String) -> void:
	push_error(message)
	failures += 1

func snap(id: String, frames := 5) -> void:
	for i in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	if img.get_size() != Vector2i(1280, 720):
		fail("Expected 1280 by 720 at " + id)
	elif img.save_png(output.path_join(id + ".png")) != OK:
		fail("Failed to save " + id)
	else:
		saved += 1
		print("SHOT ", id)

func setup(code: String, is_visit: bool, driver := 0) -> void:
	set_meta("night", false)
	set_meta("weather", 0)
	set_meta("driver", driver)
	set_meta("explore", is_visit)
	set_meta("code", code)
	stage = preload("res://corner.gd").new()
	root.add_child(stage)
	stage.set_process_input(false)
	stage.set_process_unhandled_input(false)
	if stage.driver != driver:
		fail("Driver selection changed in " + code)
	if is_visit:
		var visitor = stage.visit
		visitor.pad_ui = false
		visitor.set_process_input(false)
		visitor.set_process(false)
	else:
		# Match the pause sent by the browser as soon as parkReady fires.
		stage.set_process(false)

func close_stage() -> void:
	if stage.trail:
		stage.visit.sound.stop()
	stage.queue_free()
	await process_frame
	await process_frame

func hold(steps: int) -> void:
	var visitor = stage.visit
	for i in steps:
		visitor.advance(DT)
		visitor.clock += DT
		visitor.time_left = maxf(0.0, visitor.time_left - DT)
		visitor.view(DT)
	visitor.ui.queue_redraw()

func conditions(index: int) -> void:
	stage.night = index == 0
	stage.weather = maxi(0, index)
	stage._time_of_day()
	if stage.trail:
		stage.visit.view(DT)
	else:
		stage._move()

func studio() -> void:
	var model = preload("res://model_studio.gd").new()
	root.add_child(model)
	model.open(0)
	model._pad = false
	model.set_process_input(false)
	model.set_process(false)
	model.clean = true
	model._position()
	for driver in 12:
		if driver:
			model.choose(driver)
		for detail in 8:
			model.frame(detail)
			await snap("driver-%02d-%d" % [driver, detail], 3)
		for angle in range(1, 8):
			model.angle = angle
			model.frame(0)
			await snap("angle-%02d-%d" % [driver, angle], 2)
		model.angle = 0
	model.free()

func overview() -> void:
	for code in VISITS:
		setup(code, true)
		var v = stage.visit
		hold(40)
		await snap(code + "-drive", 12)
		for k in [1, 2, 3, 0]:
			conditions(k)
			await snap(code + "-drive" + str(k))
		conditions(-1)
		v.toggle_vehicle()
		await snap(code + "-walk")
		v.toggle_vehicle()
		v.toggle_survey()
		for i in 180:
			v.advance(DT)
			v.view(DT)
		v.ui.queue_redraw()
		await snap(code + "-air")
		v.toggle_survey()
		v.toggle_map()
		v.ui.queue_redraw()
		await snap(code + "-map")
		v.toggle_map()
		for j in v.stops.size():
			v.show_stop(j, true)
			v.ui.queue_redraw()
			await snap(code + "-guide" + str(j))
		await close_stage()
	for code in PARKS:
		setup(code, false)
		await snap(code + "-race", 10)
		for k in [1, 2, 3, 0]:
			conditions(k)
			await snap(code + "-race" + str(k))
		await close_stage()
	await studio()

func lineup() -> void:
	var grid := PARKS.duplicate()
	grid.erase("SUCR")
	for driver in 12:
		var prefix := "cast-%02d-" % driver
		for code in VISITS:
			setup(code, true, driver)
			hold(40)
			await snap(prefix + code, 12)
			if code == "JOTR":
				stage.visit._act(KEY_Z)
				hold(32)
				await snap(prefix + "seat")
			await close_stage()
		setup(grid[driver], false, driver)
		await snap(prefix + "grid", 10)
		await close_stage()

func landings() -> void:
	# Replay map clicks, including any alternatives selected after a
	# blocked landing. Compare the independent in-game distance reading.
	var report := output.get_base_dir().path_join("roam/report.json")
	if not FileAccess.file_exists(report):
		fail("Run web/roam.cjs before capturing landings")
		return
	var records = JSON.parse_string(FileAccess.get_file_as_string(report))
	if not records is Dictionary or not records.has("parks") or not records.errors.is_empty():
		fail("Incomplete browser field report")
		return
	for code in VISITS:
		if not records.parks.has(code) or records.parks[code].landed.size() != 16:
			fail("Missing map locations for " + code)
			continue
		setup(code, true)
		var v = stage.visit
		hold(95)
		for i in 4:
			await process_frame
		for row in records.parks[code].landed:
			var id: String = code + "-field-%02d" % int(row[0])
			v._act(KEY_M)
			for i in 3:
				await process_frame
			v.ui._choose(Vector2(row[1], row[2]), true)
			if v.mode_map:
				fail("Landing rejected at " + id)
				v._act(KEY_M)
				continue
			hold(39)
			var gap := absf(v.here().length() - float(row[3]))
			if gap > 0.001:
				fail("Landing distance mismatch at %s by %f m" % [id, gap])
			await snap(id, 4)
			if int(row[0]) % 4 == 0:
				v._act(KEY_R)
				hold(35)
				for i in 4:
					await process_frame
		v._act(KEY_M)
		for i in 3:
			await process_frame
		v._act(KEY_T)
		hold(58)
		await snap(code + "-return", 4)
		await close_stage()

func capture() -> void:
	var base := OS.get_environment("PARKBOUND_QA")
	if base.is_empty():
		base = ProjectSettings.globalize_path("res://web/qa")
	output = base.path_join("desktop")
	if DirAccess.make_dir_recursive_absolute(output) != OK or DisplayServer.get_name() == "headless":
		fail("Use an available output directory and a real Forward+ rendering device")
		quit(1)
		return
	set_meta("autodrive", false)
	set_meta("guided", false)
	set_meta("drive_explore", true)
	set_meta("lite", false)
	var groups := OS.get_cmdline_user_args()
	if groups.is_empty():
		groups = PackedStringArray(["overview", "cast", "field"])
	var expected := 0
	for group in groups:
		match group:
			"overview":
				await overview()
				expected += 284
			"cast":
				await lineup()
				expected += 60
			"field":
				await landings()
				expected += 51
			_: fail("Unknown capture group " + group)
	if saved != expected:
		fail("%d frames saved out of %d" % [saved, expected])
	print("Desktop review · ", saved, " frames · ", failures, " failures")
	quit(int(failures > 0))

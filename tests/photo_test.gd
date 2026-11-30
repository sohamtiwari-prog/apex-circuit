extends SceneTree
## Photo mode (scripts/photo_mode.gd): from the pause menu the HUD steps
## aside and a free camera looks at your car; dragging moves it round,
## pinching moves it in, it never goes under the road; a picture is saved;
## Done (or Back) gives the race camera and the pause menu back. From a
## replay too. With a display (not headless) it also saves a real shot.
##   godot --headless --fixed-fps 120 --script res://tests/photo_test.gd [out_dir]

var failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		failures.append(msg)


func _drag(pos: Vector2, rel: Vector2, index := 0) -> void:
	var d := InputEventScreenDrag.new()
	d.index = index
	d.position = pos
	d.relative = rel
	Input.parse_input_event(d)


func _touch(pos: Vector2, down: bool, index := 0) -> void:
	var t := InputEventScreenTouch.new()
	t.index = index
	t.position = pos
	t.pressed = down
	Input.parse_input_event(t)


func _run() -> void:
	await process_frame
	var save: Node = root.get_node("Save")
	save.data = save.default_profile()
	var st: Dictionary = save.data["settings"]
	st["mode"] = "race"; st["laps"] = 2; st["opponents"] = 5; st["track"] = "silvermoor"; st["car"] = "gp26"; st["qualifying"] = false
	var race: Node = (load("res://scenes/race.tscn") as PackedScene).instantiate()
	root.add_child(race)
	await physics_frame
	race.autopilot = AIDriver.new()
	var warm := 12.0 if DisplayServer.get_name() == "headless" else 1.0
	while race.race_time < warm:
		await physics_frame
	race.hud.set_paused(true)
	var game_cam: Camera3D = race.cam
	race.open_photo()
	await process_frame
	var pm: PhotoMode = race.photo
	_check(pm != null and pm.cam.current and not race.hud.visible and paused, "photo mode: the game stays paused, the HUD steps aside, its own camera")
	var car_at: Vector3 = race.car.global_position
	var p0: Vector3 = pm.cam.global_position
	_touch(Vector2(800, 360), true)
	for k in 10:
		_drag(Vector2(800 + k * 20, 360), Vector2(20, 0))
		await process_frame
	_touch(Vector2(1000, 360), false)
	var p1: Vector3 = pm.cam.global_position
	_check(p1.distance_to(p0) > 2.0 and absf(p1.distance_to(car_at) - p0.distance_to(car_at)) < 1.0 and race.car.global_position.is_equal_approx(car_at),
		"dragging moves the camera round the car (%.1f m), the car doesn't move" % p1.distance_to(p0))
	var d0: float = pm.cam.global_position.distance_to(car_at)
	_touch(Vector2(600, 360), true, 0)
	_touch(Vector2(1000, 360), true, 1)
	_drag(Vector2(700, 360), Vector2(100, 0), 0)
	_drag(Vector2(900, 360), Vector2(-100, 0), 1)
	await process_frame
	_touch(Vector2(700, 360), false, 0)
	_touch(Vector2(900, 360), false, 1)
	var d1: float = pm.cam.global_position.distance_to(car_at)
	_check(d1 > d0 * 1.5, "pinching in pulls the camera back (%.1f to %.1f m)" % [d0, d1])
	for k in 30:
		_drag(Vector2(800, 360), Vector2(0, -40))
		await process_frame
	_check(pm.cam.global_position.y > race.car.global_position.y - 0.3, "never under the road")
	pm._set_look(3)
	_check(pm._grade.visible, "a look (black and white) over the picture")
	var img := Image.create(64, 32, false, Image.FORMAT_RGB8)
	img.fill(Color(0.9, 0.5, 0.1))
	var where := PhotoMode.save_png(img)
	var files := DirAccess.get_files_at(OS.get_user_data_dir() + "/photos")
	_check(where != "" and files.size() > 0, "a photo is saved (%s)" % where)
	var args := OS.get_cmdline_user_args()
	if not args.is_empty() and DisplayServer.get_name() != "headless":
		await pm.take()
		_check(pm.last_path != "", "a real shot saved")
		var shot := Image.load_from_file(OS.get_user_data_dir() + "/photos/" + DirAccess.get_files_at(OS.get_user_data_dir() + "/photos")[-1])
		if shot != null:
			shot.save_png(args[0] + "/photo_saved.png")
		pm._set_look(0)
		pm._pitch = 0.3
		pm._yaw += 0.8
		pm._dist = 7.0
		pm._place()
		for k in 4:
			await process_frame
		root.get_viewport().get_texture().get_image().save_png(args[0] + "/photo_ui.png")
	race.go_back()
	await process_frame
	_check(race.photo == null and game_cam.current and race.hud.visible and race.hud.pause_panel.visible, "Back: the race camera and the pause menu again")
	# From a replay.
	race.hud.set_paused(false)
	race.watch_replay(true)
	await process_frame
	if race.replay.playing:
		var b: Button = null
		for n in race.replay.ui.find_children("*", "Button", true, false):
			if (n as Button).text == "Photo":
				b = n
		b.pressed.emit()
		await process_frame
		var pms := race.find_children("*", "PhotoMode", true, false)
		_check(pms.size() == 1 and race.replay.paused and not race.replay.ui.visible, "a replay: Photo pauses it and opens photo mode")
		(pms[0] as PhotoMode).close()
		await process_frame
		_check(race.replay.ui.visible and race.replay.cam.current, "Done: back to the replay")
	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)

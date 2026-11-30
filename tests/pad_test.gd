extends SceneTree
## Game controllers (scripts/pad.gd): the pad moves a ring round the menus
## and A presses what it's on; in a race the stick and triggers drive, the
## on-screen controls step aside, Start pauses, B resumes, Y changes camera,
## RB calls a stop; touching the screen brings the touch controls back.
##   godot --headless --fixed-fps 120 --script res://tests/pad_test.gd

var failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		failures.append(msg)


func _button(b: JoyButton, down := true) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 0
	e.button_index = b
	e.pressed = down
	Input.parse_input_event(e)


func _press(b: JoyButton) -> void:
	_button(b, true)
	for i in 3:
		await process_frame
	_button(b, false)
	for i in 3:
		await process_frame


func _axis(a: JoyAxis, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = a
	e.axis_value = v
	Input.parse_input_event(e)


func _run() -> void:
	await process_frame
	var pad: Node = root.get_node("Pad")
	pad.device = 0
	var save: Node = root.get_node("Save")
	save.data = save.default_profile()
	save.data["driver"] = {"created": true, "name": "Pad", "number": 7, "helmet": "ffd200", "helmet2": "000000", "id": "p1"}
	change_scene_to_file("res://scenes/hub.tscn")
	for i in 10:
		await process_frame
	_check(not pad.active, "the menus start without the ring")
	await _press(JOY_BUTTON_DPAD_DOWN)
	for i in 3:
		await process_frame
	var f: Control = root.get_viewport().gui_get_focus_owner()
	_check(pad.active and f is BaseButton, "the pad's d-pad: a button on the home screen has the ring (%s)" % (f.name if f != null else "none"))
	var before: Control = f
	var moved := false
	for b in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_UP]:
		await _press(b)
		f = root.get_viewport().gui_get_focus_owner()
		moved = moved or (f != null and f != before)
	_check(moved, "and it moves between buttons (%s)" % (f.name if f != null else "none"))
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(5, 5)
	touch.pressed = true
	Input.parse_input_event(touch)
	await process_frame
	_check(not pad.active, "touching the screen hides it")

	# A race, driven with the pad.
	var st: Dictionary = save.data["settings"]
	st["mode"] = "race"; st["laps"] = 3; st["opponents"] = 5; st["track"] = "silvermoor"; st["car"] = "gp26"
	st["qualifying"] = false; st["steer_assist"] = "off"; st["brake_assist"] = "off"; st["control_mode"] = "tilt"
	change_scene_to_file("res://scenes/race.tscn")
	for i in 6:
		await process_frame
	var race: Node = current_scene
	while int(race.state) != 1:
		await physics_frame
	_axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis(JOY_AXIS_LEFT_X, 0.6)
	for i in 30:
		await physics_frame
	var car: RaceCar = race.car
	_check(pad.active and car.throttle > 0.9 and car.steer_input > 0.4 and car.brake_input == 0.0, "right trigger and the stick drive the car (throttle %.2f, steer %.2f)" % [car.throttle, car.steer_input])
	_check(not race.hud.touch.visible and root.get_viewport().gui_get_focus_owner() == null, "the on-screen controls step aside; no button takes the pad's presses")
	_axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.8)
	_axis(JOY_AXIS_LEFT_X, 0.0)
	for i in 10:
		await physics_frame
	_check(car.brake_input > 0.7 and car.throttle == 0.0 and absf(car.steer_input) < 0.05, "left trigger brakes, the stick centred steers straight")
	_axis(JOY_AXIS_TRIGGER_LEFT, 0.0)
	var cam_before: String = race.cam.mode_name()
	await _press(JOY_BUTTON_Y)
	_check(race.cam.mode_name() != cam_before, "Y: another camera (%s)" % race.cam.mode_name())
	await _press(JOY_BUTTON_RIGHT_SHOULDER)
	_check(race.player.pit_req, "RB: box this lap")
	await _press(JOY_BUTTON_START)
	_check(race.hud.pause_panel.visible and paused, "Start pauses")
	for i in 4:
		await process_frame
	f = root.get_viewport().gui_get_focus_owner()
	_check(f is BaseButton and f.is_visible_in_tree(), "the pause menu has the ring (%s)" % (f.name if f != null else "none"))
	await _press(JOY_BUTTON_B)
	_check(not race.hud.pause_panel.visible and not paused, "B: back to the race")
	Input.parse_input_event(touch)
	for i in 3:
		await physics_frame
	_check(not pad.active and race.hud.touch.visible, "touch the screen: the touch controls come back")
	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)

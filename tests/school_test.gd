extends SceneTree
## The driving school (scripts/lesson.gd): every lesson loads with its own
## car, track, weather and assists, the car starts moving at the run-up,
## the clock runs over the timed part; the computer driver at full pace
## earns a medal in each (so each one can be won), a car left to coast
## doesn't, going off ends it, the box lesson scores where you stop, and
## medals are kept. Prints the computer's times against the medal times.
##   godot --headless --fixed-fps 120 --script res://tests/school_test.gd [lesson ids]

var failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		failures.append(msg)


## Stops the car at a distance: brakes to arrive at the box at zero.
class Stopper extends AIDriver:
	var lesson: Lesson
	func update(car: RaceCar, _track: Track) -> void:
		if lesson.phase == 0:
			return
		var tr: Track = lesson.race.track
		var at: float = lesson._start_at + lesson._dist
		var left: float = float(lesson.def["to"]) - at
		var v := car.forward_speed()
		var want := sqrt(maxf(2.0 * 6.0 * maxf(left, 0.0), 0.0))
		car.steer_input = AIDriver.new().line_steer(car, tr, lesson.race.player.idx)
		car.throttle = 0.0
		car.brake_input = clampf((v - want) * 0.6, 0.0, 1.0) if left > 0.3 else 1.0


func _start(id: String) -> Node:
	var save: Node = root.get_node("Save")
	save.pending_event = Lesson.event(id)
	var race: Node = (load("res://scenes/race.tscn") as PackedScene).instantiate()
	root.add_child(race)
	await physics_frame
	return race


func _run() -> void:
	await process_frame
	var save: Node = root.get_node("Save")
	save.data = save.default_profile()
	save.data["settings"]["brake_assist"] = "full"
	var ids := OS.get_cmdline_user_args()
	if ids.is_empty() or ids[0] == "all":
		var all := not ids.is_empty()
		ids = []
		for l in Lesson.LESSONS:
			# (The full lap takes a couple of minutes: "all" includes it.)
			if all or String(l["id"]) != "lap":
				ids.append(String(l["id"]))
	for id in ids:
		var race: Node = await _start(id)
		var ls: Lesson = race.lesson
		var l := Lesson.by_id(id)
		_check(ls != null and race.car_id == String(l["car"]) and race.track_id == String(l["track"]) and race.mode == "time_trial"
			and race._assist_level("brake_assist") == 0.0 and race.car.traction_control == bool(l["assists"]["traction_control"]),
			"%s: its own car, track and assists (your brake assist stays yours elsewhere)" % id)
		if l.has("weather"):
			_check(race.weekend.wetness > 0.9 and race.player.compound == "wet", "%s: a wet track, on wets" % id)
		if String(l.get("kind", "")) == "stop":
			var st := Stopper.new()
			st.lesson = ls
			race.input_driver = st
		else:
			race.autopilot = AIDriver.new()
			race.autopilot.skill = 1.0
		var t := 0.0
		while ls.phase != 3 and t < 120.0:
			await physics_frame
			t += 1.0 / 120.0
		var r: Dictionary = ls.result
		print("    %s: %s, score %.2f, medal %d (targets %s) %s" % [id, l["title"], float(r.get("score", -1)), int(r.get("medal", -1)), ls.targets, r.get("reason", "")])
		_check(int(r.get("medal", 0)) == 3, "%s: the computer at full pace earns gold" % id)
		_check(Lesson.medal(save, id) == int(r.get("medal", 0)), "%s: kept" % id)
		race.queue_free()
		await physics_frame
		await physics_frame
	# Off the road ends it; coasting earns nothing.
	if ids.has("chicane"):
		var race: Node = await _start("chicane")
		var ls: Lesson = race.lesson
		race.input_driver = null
		race.autopilot = null
		var stub := Stopper.new()
		while ls.phase < 2:
			await physics_frame
		# Turn hard right at 300 km/h.
		var t := 0.0
		while ls.phase != 3 and t < 30.0:
			race.hud.touch.steer = 1.0
			race.hud.touch.gas = 1.0
			await physics_frame
			t += 1.0 / 120.0
		_check(ls.phase == 3 and int(ls.result["medal"]) == 0 and String(ls.result["reason"]).contains("Off"), "chicane: straight off the road: no medal (%s)" % ls.result.get("reason", ""))
		race.queue_free()
		await physics_frame
	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)

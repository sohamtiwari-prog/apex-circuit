extends SceneTree
## Rally (scripts/rally.gd): every stage is a valid track that builds with a
## loose road (no kerbs, no white lines, no pit lane), the car has the
## surface's share of its grip, and the computer driver gets round the stage
## from a standing start on the road, in a time that earns stars; the run
## ends with the results. The four-wheel-drive car puts power through both
## axles.
##   godot --headless --fixed-fps 120 --script res://tests/rally_test.gd [stage ...]

var failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		failures.append(msg)


func _run() -> void:
	await process_frame
	var save: Node = root.get_node("Save")
	save.data = save.default_profile()
	var keys := Array(OS.get_cmdline_user_args())
	if keys.is_empty():
		for s in Rally.STAGES:
			keys.append(String(s["id"]))
	# Four-wheel drive: the fronts pull too.
	var spec := CarSpecs.get_spec("rally")
	_check(float(spec.get("drive_front", 0.0)) > 0.3 and String(spec["body"]) == "road", "the rally car drives all four wheels")
	for key in keys:
		var id := Rally.id_of(String(key))
		var t := Rally.track_of(id)
		_check(MyTracks.problems(MyTracks.control(t), 0).is_empty(), "%s: a valid layout" % key)
		save.pending_event = Rally.event(String(key))
		var race: Node = (load("res://scenes/race.tscn") as PackedScene).instantiate()
		root.add_child(race)
		await physics_frame
		var tr: Track = race.track
		var surf := String(Rally.stage(String(key))["surface"])
		_check(tr.surface == surf and not tr.has_pit_lane and race.mode == "time_trial" and race.total_laps == 1 and race.entrants.size() == 1,
			"%s: %s road, no pit lane, one run on your own (%.2f km)" % [key, surf, tr.total_length / 1000.0])
		race.autopilot = AIDriver.new()
		race.autopilot.skill = 1.0
		var max_lat := 0.0
		var g := 0.0
		var t0 := 0.0
		while race.race_time < 420.0 and not race.player.finished:
			await physics_frame
			if int(race.state) == 1:
				max_lat = maxf(max_lat, absf(tr.lateral(race.car.global_position, race.player.idx)))
				g = race.car.grip_scale
		var time: float = race.player.best_lap
		var targets: Array = race.tt_targets
		print("    %s: %s, targets %s, %.1f m off centre at most, grip %.2f" % [key, UIStyle.fmt_time(time) if time > 0 else "-", targets, max_lat, g])
		_check(absf(g - float(Rally.ROAD_GRIP[surf])) < 0.05, "%s: %d%% of the grip" % [key, int(g * 100)])
		_check(race.player.finished and time > 0.0 and max_lat < tr.road_half + Track.KERB_W + 3.0, "%s: the computer gets round, on the road" % key)
		_check(time > 0.0 and targets.size() == 3 and time <= float(targets[2]), "%s: in a time worth a star or more" % key)
		var w0 := Time.get_ticks_msec()
		while not race._results_shown and Time.get_ticks_msec() - w0 < 8000:
			await process_frame
		_check(race._results_shown and save.career_stars("rally_" + String(key)) >= 1, "%s: results, stars kept" % key)
		race.queue_free()
		await physics_frame
		await physics_frame
	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)

extends SceneTree
## Achievements (scripts/achievements.gd): none on a new profile; totals
## unlock theirs; a race counts overtakes, a win from the back in the wet
## with a stop, a pole, the fastest lap; driving school medals; each one
## is unlocked once; the Records screen lists them.
##   godot --headless --fixed-fps 120 --script res://tests/achievements_test.gd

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
	_check(Achievements.check(save).is_empty(), "a new profile: nothing yet")
	save.data["stats"]["races"] = 1
	save.data["stats"]["wins"] = 1
	save.data["stats"]["distance_m"] = 520000.0
	var got := Achievements.check(save)
	_check(got.has("Lights out") and got.has("First win") and got.has("Long haul") and not got.has("Ten wins"), "totals: %s" % [got])
	_check(Achievements.check(save).is_empty(), "each one only once")
	for l in Lesson.LESSONS:
		save.data["school"][l["id"]] = 1
	got = Achievements.check(save)
	_check(got.size() == 1 and got[0] == "Graduate", "a medal in every lesson: Graduate (%s)" % [got])
	# A race's feats.
	var st: Dictionary = save.data["settings"]
	st["mode"] = "race"; st["laps"] = 1; st["opponents"] = 11; st["track"] = "silvermoor"; st["car"] = "gp26"; st["weather"] = "wet"
	st["qualifying"] = false
	var race: Node = (load("res://scenes/race.tscn") as PackedScene).instantiate()
	root.add_child(race)
	await physics_frame
	race.autopilot = AIDriver.new()
	while race.race_time < 20.0:
		await physics_frame
	var p = race.player
	print("    overtakes so far: %d (grid %d, now P%d)" % [race._overtakes, p.grid, p.position])
	p.position = 1
	p.grid = race.entrants.size()
	p.stops = 1
	race._overtakes += 11
	race._count_feats(true)
	var stt: Dictionary = save.data["stats"]
	got.assign(save.data["achievements"].keys())
	_check(int(stt["overtakes"]) >= 11 and int(stt["back_wins"]) == 1 and int(stt["wet_wins"]) == 1 and int(stt["pit_wins"]) == 1
		and int(stt["fastest_laps"]) == 1 and int(stt["clean_wins"]) == 1,
		"a win from the back in the wet with a stop and the fastest lap: counted")
	_check(save.data["achievements"].has("from_back") and save.data["achievements"].has("wet_win") and save.data["achievements"].has("strategist") == false and save.data["achievements"].has("pit_win"), "and unlocked")
	race.queue_free()
	await physics_frame
	change_scene_to_file("res://scenes/profile.tscn")
	for i in 6:
		await process_frame
	var labels := 0
	for n in current_scene.find_children("*", "Label", true, false):
		if Achievements.LIST.any(func(a): return String(a[1]) == (n as Label).text):
			labels += 1
	_check(labels == Achievements.LIST.size(), "Records lists every achievement (%d)" % labels)
	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)

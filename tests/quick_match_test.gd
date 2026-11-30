extends SceneTree
## Quick match (scripts/matchmaker.gd, lobby.gd): run twice against a local
## MQTT broker, one as "first" (finds nothing, so it hosts and advertises)
## and one as "second" (finds that race and joins); the host's race starts
## 20 s after the second driver arrives, on both phones. A stale advert (a
## host that vanished) is ignored.
##   godot --headless --script res://tests/quick_match_test.gd -- first|second ws://127.0.0.1:8091/mqtt

var failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		failures.append(msg)


func _until(cond: Callable, seconds: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < seconds * 1000.0:
		if cond.call():
			return true
		await process_frame
	return cond.call()


func _run() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	var role: String = args[0] if args.size() > 0 else "first"
	var url: String = args[1] if args.size() > 1 else "ws://127.0.0.1:8091/mqtt"
	var net: Node = root.get_node("Net")
	net.public_brokers = [url]
	var save: Node = root.get_node("Save")
	save.data = save.default_profile()
	save.data["settings"]["player_name"] = "QM " + role
	save.data["settings"]["car"] = "gp26"
	if role == "first":
		# A stale advert from a host long gone: never joined.
		var stale := MqttLink.new()
		stale.open(url, "apex-stale")
		var ok := await _until(func():
			stale.poll(1.0 / 60.0)
			return stale.is_ready(), 5.0)
		stale.publish("apexcircuit/v1/mm/p%d/ZZZZ" % net.PROTOCOL, JSON.stringify({"room": "ZZZZ", "n": 1, "max": 12, "t": int(Time.get_unix_time_from_system()) - 600}).to_utf8_buffer(), true)
		for i in 10:
			stale.poll(0.1)
			await process_frame
	change_scene_to_file("res://scenes/lobby.tscn")
	for i in 5:
		await process_frame
	var lobby: Node = current_scene
	if role == "second":
		# Give the first one time to host and advertise.
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 6000:
			await process_frame
	lobby._quick_match()
	if role == "first":
		var hosting := await _until(func(): return net.is_host() and lobby._lobby_view.visible, 20.0)
		_check(hosting and String(net.room_code) != "ZZZZ", "first: no live race to join (the stale one ignored), so it hosts one (%s)" % net.room_code)
		_check(lobby._title.text.begins_with("Quick match") and String(lobby._settings()["track"]) != "" and int(lobby._settings()["grid"]) == 12, "a quick match: %s, 12 cars" % lobby._settings()["track"])
		var two := await _until(func(): return lobby._players().size() == 2, 40.0)
		_check(two, "a second driver finds it and joins")
		var counting := await _until(func(): return lobby._qm_t > 0.0 and lobby._subtitle.text.begins_with("Starting in"), 3.0)
		_check(counting, "the countdown starts (%s)" % lobby._subtitle.text)
	else:
		var joined := await _until(func(): return net.is_online() and not net.is_host() and net.my_id > 1 and lobby._lobby_view.visible, 25.0)
		_check(joined, "second: finds the waiting race and joins it (%s)" % net.room_code)
	var raced := await _until(func(): return current_scene != null and current_scene.scene_file_path.ends_with("race.tscn"), 40.0)
	_check(raced, "%s: the race starts" % role)
	if raced:
		var race: Node = current_scene
		await _until(func(): return race.entrants.size() > 0, 10.0)
		var humans := 0
		for e in race.entrants:
			if e.is_player or int(e.net_id) >= 1:
				humans += 1
		_check(race.entrants.size() == 12 and humans == 2, "%s: 12 cars, the two of us and 10 bots" % role)
	for i in 30:
		await process_frame
	net.leave()
	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)

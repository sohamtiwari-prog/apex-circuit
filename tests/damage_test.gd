extends SceneTree
## Damage (scripts/car_damage.gd): a brush with the wall or a tap does
## nothing; nose first into a barrier bends the front wing, harder tears it
## off (it flies away, the car loses front downforce, the radio calls you in);
## a car with no wing still gets round (the bots too); the stop fits a new
## nose and costs the extra seconds; the setting turns it all off.
##   godot --headless --fixed-fps 120 --script res://tests/damage_test.gd

var failures: Array[String] = []


func _initialize() -> void:
	_run()


func _check(ok: bool, msg: String) -> void:
	print(("  PASS  " if ok else "  FAIL  ") + msg)
	if not ok:
		failures.append(msg)


func _race(damage: bool, laps := 3, opponents := 5) -> Node:
	var save: Node = root.get_node("Save")
	save.data = save.default_profile()
	var st: Dictionary = save.data["settings"]
	st["mode"] = "race"; st["laps"] = laps; st["opponents"] = opponents; st["track"] = "silvermoor"; st["car"] = "gp26"
	st["qualifying"] = false; st["damage"] = damage; st["pit_mode"] = "auto"; st["control_mode"] = "buttons"
	var race: Node = (load("res://scenes/race.tscn") as PackedScene).instantiate()
	root.add_child(race)
	await physics_frame
	return race


func _wait_racing(race: Node) -> void:
	while int(race.state) != 1:
		await physics_frame


## Your car at sample idx, `lat` m right of centre, turned `heading` rad, at speed.
func _put(race: Node, idx: int, lat: float, heading: float, speed: float) -> void:
	var track = race.track
	var car: RaceCar = race.car
	var b: Basis = Basis.looking_at(-track.tangents[idx], Vector3.UP).rotated(Vector3.UP, heading)
	car.global_transform = Transform3D(b, track.points[idx] + track.rights[idx] * lat + Vector3.UP * car.spawn_height())
	car.linear_velocity = car.global_basis.z * speed
	car.angular_velocity = Vector3.ZERO
	car.reset_controls()
	race.player.idx = idx
	race.player.prev_idx = idx


func _into_wall(race: Node, idx: int, angle: float, speed: float) -> void:
	var track = race.track
	var side := 1.0
	_put(race, idx, side * (float(track.wall_at(idx, side)) - 3.5), -side * angle, speed)
	for f in 90:
		race.hud.touch.steer = 0.0
		race.hud.touch.gas = 0.0
		race.hud.touch.brake = 0.0
		await physics_frame


func _run() -> void:
	await process_frame
	var race: Node = await _race(true)
	await _wait_racing(race)
	var car: RaceCar = race.car
	_check(race.damage_on and car.damage_enabled and car.body.front_wing != null, "a race with damage on: your car can be damaged, the wing is its own part")
	# Opponents out of the way for the barrier runs.
	for e in race.entrants:
		if not e.is_player:
			e.car.global_position += Vector3(0, 0, 4000)
			e.car.freeze = true
	var idx: int = race.track.size() / 3
	await _into_wall(race, idx, deg_to_rad(4.0), 60.0)
	_check(car.wall_hits > 0 and car.wing_damage == 0 and car.pull == 0.0, "a 4-degree brush with the wall at 216 km/h: nothing (%d hits)" % car.wall_hits)
	var base: float = car._downforce
	await _into_wall(race, idx, deg_to_rad(40.0), 26.0)
	_check(car.wing_damage >= 1, "nose into the wall at 95 km/h: the front wing is damaged (%d)" % car.wing_damage)
	await _into_wall(race, idx, deg_to_rad(75.0), 50.0)
	_check(car.wing_damage == 2 and not car.body.front_wing.visible, "nose into the wall at 180 km/h: the wing comes off")
	var debris := 0
	for n in root.find_children("*", "RigidBody3D", true, false):
		if not (n is RaceCar):
			debris += 1
	_check(debris >= 1, "and it tumbles away down the road (%d pieces)" % debris)
	_check(car._downforce < base * 0.8 and car._down_z < -0.4, "front downforce lost: %.2f of %.2f, the centre of pressure back to z %.2f" % [car._downforce, base, car._down_z])
	_check(race.hud._damage_lbl.text.contains("gone") and race.player.pit_req, "the HUD shows it and you're called in (%s)" % race.hud._damage_lbl.text)
	# Two cars: a tap does nothing; running into the back of one does.
	var other: RaceCar = race.entrants[1].car if race.entrants[0].is_player else race.entrants[0].car
	other.freeze = false
	other.damage_enabled = true
	car.repair()
	_check(car.wing_damage == 0 and car.body.front_wing.visible and is_equal_approx(car._downforce, base), "repaired: the wing is back, and its downforce")
	other.global_transform = car.global_transform.translated(car.global_basis.z * 4.5)
	CarDamage.contact(car, other, 2.5)
	_check(car.wing_damage == 0 and other.wing_damage == 0, "a 9 km/h tap: nothing")
	CarDamage.contact(car, other, 12.0)
	_check(car.wing_damage == 2 and other.wing_damage == 0, "43 km/h into the back of a car: your wing's gone, theirs is fine")
	other.global_position += Vector3(0, 0, 4000)
	other.freeze = true
	car.repair()

	# A lap with no front wing (the AI driving): slower, still on the road.
	race.free()
	await physics_frame
	for wing in [0, 2]:
		race = await _race(true, 2, 1)
		await _wait_racing(race)
		car = race.car
		for e in race.entrants:
			if not e.is_player:
				e.car.global_position += Vector3(0, 0, 4000)
				e.car.freeze = true
		car.wing_damage = wing
		car.apply_damage()
		race.autopilot = AIDriver.new()
		race.player.pit_req = false
		var lap_t := 0.0
		var max_lat := 0.0
		var t0 := -1.0
		var off := 0
		while race.race_time < 260.0:
			await physics_frame
			race.player.pit_req = false
			var lat: float = absf(race.track.lateral(car.global_position, race.player.idx))
			if race.player.lap >= 1:
				if t0 < 0.0:
					t0 = race.race_time
				max_lat = maxf(max_lat, lat)
				if lat > race.track.road_half + Track.KERB_W + 1.0:
					off += 1
			if race.player.lap >= 2:
				lap_t = race.race_time - t0
				break
		print("    wing %d: lap %.2f s, %.1f m off centre at most, %d ticks off the road" % [wing, lap_t, max_lat, off])
		race.set_meta("lap", lap_t)
		if wing == 0:
			root.set_meta("lap0", lap_t)
		else:
			var l0: float = root.get_meta("lap0")
			_check(lap_t > l0 + 1.0 and lap_t < l0 + 15.0 and off < 120, "no front wing: a lap %.1f s slower (%.2f against %.2f), still on the road" % [lap_t - l0, lap_t, l0])
		race.free()
		await physics_frame

	# The stop: a new nose, a few seconds more in the box.
	race = await _race(true, 5, 1)
	await _wait_racing(race)
	car = race.car
	race.autopilot = AIDriver.new()
	for f in 240:
		await physics_frame
	car.wing_damage = 1
	car.apply_damage()
	car.damaged.emit("wing", 1)
	race.player.pit_req = true
	race.player.next_compound = "hard"
	var need := 0.0
	var fixed := false
	while race.race_time < 300.0:
		await physics_frame
		if race.player.pit_phase == 2:
			need = maxf(need, race.player.pit_need)
		if race.player.pit_phase == 3:
			fixed = car.wing_damage == 0 and race.hud._damage_lbl.text == ""
			break
	_check(fixed and need > 6.5, "the stop fits a new nose: %.1f s in the box, wing as new" % need)
	race.free()
	await physics_frame

	# A bot that loses its wing boxes for a new one.
	race = await _race(true, 5, 3)
	await _wait_racing(race)
	for f in 240:
		await physics_frame
	var bot = race.entrants[0] if not race.entrants[0].is_player else race.entrants[1]
	bot.car.wing_damage = 2
	bot.car.apply_damage()
	bot.car.damaged.emit("wing", 2)
	_check(bot.pit_req, "a bot with no wing boxes for a new one")
	var mended := false
	while race.race_time < 300.0:
		await physics_frame
		if bot.stops > 0:
			mended = bot.car.wing_damage == 0
			break
	_check(mended, "and comes out with it fitted")
	race.free()
	await physics_frame

	# Off: nothing breaks.
	race = await _race(false)
	await _wait_racing(race)
	car = race.car
	for e in race.entrants:
		if not e.is_player:
			e.car.global_position += Vector3(0, 0, 4000)
			e.car.freeze = true
	await _into_wall(race, race.track.size() / 3, deg_to_rad(75.0), 50.0)
	_check(not race.damage_on and car.wing_damage == 0, "damage off: the same hit breaks nothing")
	race.free()
	await physics_frame

	print("")
	if failures.is_empty():
		print("ALL PASS")
		quit(0)
	else:
		print("%d FAILED" % failures.size())
		quit(1)

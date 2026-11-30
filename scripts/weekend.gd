class_name Weekend
extends Node
## Race weekend systems for a single-player race (scripts/race.gd):
##
##  Tyres     every car has a compound and wear (scripts/tyres.gd); grip
##            follows them, for the AI too.
##  Pit stops tap the tyre panel, pick the tyres, and box. The car drives
##            itself in from just before the pit entry: off the track down
##            the entry road, 80 km/h in the lane behind the pit wall, into
##            its team's box, where the crew jack it up and change all four
##            wheels (about 2.2-3 s, now and then a slow one), then out
##            along the lane and back onto the track from the exit road.
##            Cars queue behind a team-mate already in the box. Tracks
##            without room for a lane pit on the straight itself. The AI
##            pits when its tyres are gone or the weather turns.
##  Weather   dry, wet, or changing (rain arrives part-way through): the
##            track gets darker and glossy, rain falls, cars throw spray,
##            and slicks lose grip until you fit wets.
##  Qualifying one flying lap (from a rolling out-lap) against the AI's
##            times; the order sets the grid. You can skip it.

const PIT_LEN := 440.0
const STOP_AT := 200.0
const PIT_SPEED := 22.2
const STOP_TIME := 2.4
const ENTRY_BEFORE_LINE := 260.0
const AUTO_FROM := 220.0          # the car drives itself in from this far before the entry
const PIT_DECEL := 9.0            # m/s2, slowing for the limiter line
const QUEUE_GAP := 9.0            # waiting behind the car in the box
const STUCK_T := 3.0              # sitting still this long in the pit lane: the crew push you on
const QUEUE_MAX := 14.0           # longest wait behind a team-mate in the box

var race: Node
var track: Track
var weather := "dry"
var wetness := 0.0
var _rain_from := -1.0                 # changing: leader's race fraction when the rain comes
var qualifying := false
var quali_done := false
var in_quali := false
var grid_order: Array = []             # entrants, pole first (after qualifying)
var quali_results: Array = []          # [{entrant, time}] fastest first
var player_compound := "medium"
var _q_phase := 0
var _q_t := 0.0
var _q_start := 0.0
var _q_valid := true
var _q_best := INF
var _rain: CPUParticles3D
var _spray := {}                       # car -> CPUParticles3D
var _rng := RandomNumberGenerator.new()
var _sun: DirectionalLight3D
var _sun_energy := 1.0
var _env: Environment
var _env_base := {}
var _sky: ShaderMaterial
var _sky_base := {}
var _est_cache := {}
var _tick := 0


func setup(r: Node) -> void:
	race = r
	track = r.track
	var ev: Dictionary = r.event
	var save: Node = r.save
	_rng.seed = hash(track.track_id) + int(Time.get_unix_time_from_system()) % 1000
	weather = String(ev.get("weather", save.get_setting("weather") if ev.is_empty() else "dry"))
	if r.mode != "race":
		weather = String(ev.get("weather", "dry"))
	if ev.is_empty():
		qualifying = r.mode == "race" and bool(save.get_setting("qualifying"))
	else:
		qualifying = bool(ev.get("qualifying", false))
	var mp: Dictionary = r.net_settings() if r.net != null else {}
	if not mp.is_empty():
		# With friends: the host's weather for everyone, rain at the same point.
		weather = String(mp.get("weather", "dry"))
		qualifying = false
	wetness = 1.0 if weather == "wet" else 0.0
	if weather == "changing":
		_rain_from = float(mp.get("rain_from", _rng.randf_range(0.2, 0.5)))
	player_compound = String(ev.get("tyres", save.get_setting("tyres")))
	if not Tyres.COMPOUNDS.has(player_compound):
		player_compound = "medium"
	if weather == "wet":
		player_compound = "wet"
	for e in r.entrants:
		e.wear = 0.0
		e.stops = 0
		e.pit_phase = 0
		e.pit_req = false
	_starting_tyres()
	for n in r.find_children("*", "DirectionalLight3D", true, false):
		_sun = n
		_sun_energy = _sun.light_energy
	for n in r.find_children("*", "WorldEnvironment", true, false):
		_env = (n as WorldEnvironment).environment
		_env_base = {"fog": _env.fog_density, "amb": _env.ambient_light_energy, "exp": _env.tonemap_exposure}
		if _env.sky != null and _env.sky.sky_material is ShaderMaterial:
			_sky = _env.sky.sky_material
			_sky_base = {"top": _sky.get_shader_parameter("top_color"), "hor": _sky.get_shader_parameter("horizon_color"),
				"cover": _sky.get_shader_parameter("cloud_cover"), "cloud": _sky.get_shader_parameter("cloud_color"),
				"shade": _sky.get_shader_parameter("cloud_shade")}
			for key in _sky_base:
				if _sky_base[key] == null:
					_sky_base[key] = {"top": Color(0.16, 0.36, 0.72), "hor": Color(0.66, 0.78, 0.9), "cover": 0.45, "cloud": Color.WHITE, "shade": Color(0.62, 0.68, 0.78)}[key]
	if weather != "dry":
		_build_rain()
	_apply_weather()


## Everyone's starting tyres: yours as chosen; the bots a spread of
## strategies, most on the tyre that lasts the race.
func _starting_tyres() -> void:
	var laps := float(maxi(int(race.total_laps), 1))
	var k := 0
	for e in race.entrants:
		if e.is_player:
			e.compound = player_compound
		else:
			var best := Tyres.best_for(wetness, laps, track.total_length)
			e.compound = best
			if best != "wet":
				var opts := ["soft", "medium", "hard"]
				var shift: int = [0, 0, 0, 1, -1][k % 5]
				e.compound = opts[clampi(opts.find(best) + shift, 0, 2)]
			k += 1


## Reset tyres for a restart (same weather).
func reset() -> void:
	for e in race.entrants:
		e.wear = 0.0
		e.stops = 0
		e.pit_phase = 0
		e.pit_req = false
		e.pit_cool = false
		e.pit_still = 0.0
		e.pit_box = -1.0
		if e.is_player:
			e.compound = player_compound
			e.pit_driver = null
			e.set_meta("limiter", false)
		if e.ai != null:
			e.ai.path_lat = Callable()
	for pc in crew.values():
		(pc as PitCrew).release()
	crew.clear()
	if weather == "changing":
		wetness = 0.0
	# The bots start on fresh tyres for this race's weather, not on whatever
	# they finished the last one on (wets after a shower: the whole field
	# pitting at the end of lap 1).
	_starting_tyres()
	# Nothing of a stop in progress left on screen.
	_box_marker(race.player, false)
	race.hud.set_pit_guide("", UIStyle.YELLOW)
	race.hud.hide_pit_stop()
	_apply_weather()


# ------------------------------------------------------------ per tick

## Before the AI drives: point pitting cars down the pit lane.
func pre_drive() -> void:
	var n := track.size()
	for e in race.entrants:
		if e.pit_phase == 0 or e.remote:
			continue
		var drv: AIDriver = e.ai if e.ai != null else e.pit_driver
		if drv == null:
			continue
		if track.has_pit_lane:
			if not drv.path_lat.is_valid():
				drv.path_lat = _pit_lat.bind(e)
			drv.speed_cap = _pit_cap(e)
			continue
		var lane := track.pit_side * (track.road_half - 1.2)
		drv.lane_offset = lane - track.line_offset[(e.idx + 6) % n]
		drv.speed_cap = 0.0 if e.pit_phase == 2 else PIT_SPEED


## Signed lateral a pitting car aims for at sample i: over to the pit side
## of the track, along the entry road and the lane, into the box and out.
func _pit_lat(i: int, e) -> float:
	var side := track.pit_side
	var ps := track.pit_ps(i)
	if ps < 0.0:
		var k := Track._smoother((ps + 170.0) / 170.0)
		return lerpf(track.line_offset[i], side * (track.road_half - 1.6), k)
	var lat := track.pit_lane_lat(ps)
	if e.pit_box > 0.0:
		var d: float = ps - e.pit_box
		var box := track.pit_box_lat()
		if e.pit_phase <= 2:
			if d > -26.0:
				lat = lerpf(lat, box, Track._smoother((d + 26.0) / 22.0))
		elif d < 26.0:
			lat = lerpf(box, lat, Track._smoother(d / 24.0))
	return side * lat


## Where a car in phase 1 stops: its box, or behind a car already in it.
func _stop_ps(e) -> float:
	if e.pit_box < 0.0:
		return e.pit_box
	var at := box_pos(e.pit_box)
	for o in race.entrants:
		# (Only a car that's really there: another phone's car may say it's
		# stopped while its copy here is somewhere else.)
		if o != e and o.pit_box == e.pit_box and o.pit_phase == 2 and o.car.global_position.distance_squared_to(at) < 18.0 * 18.0:
			return e.pit_box - QUEUE_GAP
	return e.pit_box


var _box_pos := {}

## Where a box is in the world.
func box_pos(ps: float) -> Vector3:
	if not _box_pos.has(ps):
		_box_pos[ps] = lane_pose(ps, track.pit_box_lat(), 0.0).origin
	return _box_pos[ps]


## A pose in the pit lane: lane distance ps, unsigned lateral lat.
func lane_pose(ps: float, lat: float, height := -1.0) -> Transform3D:
	var s := fposmod(track.pit_s0 + ps, track.total_length)
	var i := clampi(track.cum.bsearch(s), 0, track.size() - 1)
	return track.pose_at(i, race.car.spawn_height() if height < 0.0 else height, track.pit_side * lat)


## Speed limit for a pitting car: slow for the limiter line, 80 km/h in the
## lane, stop at the box, hold still while the crew work.
func _pit_cap(e) -> float:
	var ps := track.pit_ps(e.idx)
	var e0 := track.PIT_ENTRY_LEN
	var e1 := track.PIT_ENTRY_LEN + track.PIT_STRAIGHT_LEN
	match e.pit_phase:
		2:
			return 0.0
		3:
			return PIT_SPEED if ps < e1 else 999.0
	var cap := 999.0
	if ps < e0:
		cap = sqrt(PIT_SPEED * PIT_SPEED + 2.0 * PIT_DECEL * maxf(e0 - ps - 6.0, 0.0))
	else:
		cap = PIT_SPEED
	if e.pit_box > 0.0:
		var d := _stop_ps(e) - ps
		cap = minf(cap, sqrt(2.0 * 3.2 * maxf(d - 0.4, 0.0)) + (0.3 if d > 0.4 else 0.0))
	return cap


## The automatic stop is driving your car.
func player_in_pit() -> bool:
	return race.player != null and race.player.pit_phase > 0 and not manual(race.player)


func drive_player() -> void:
	if race.player.pit_driver == null:
		race.player.pit_driver = AIDriver.new()
		race.player.pit_driver.idx = race.player.idx
	race.player.pit_driver.update(race.car, track)


func physics(delta: float) -> void:
	_tick += 1
	var racing: bool = int(race.state) == 1 or int(race.state) == 2
	# Changing weather: the rain arrives part-way through the race.
	if _rain_from >= 0.0 and racing:
		var lead := 0.0
		for e in race.entrants:
			lead = maxf(lead, e.progress)
		var frac: float = lead / maxf(track.total_length * race.total_laps, 1.0)
		if frac > _rain_from and wetness < 1.0:
			if wetness == 0.0 and _rain == null:
				_build_rain()
			if wetness == 0.0:
				race.engineer.say("Rain is starting. Track will be wet in about a lap.", 6.0)
			wetness = minf(wetness + delta / 45.0, 1.0)
	for e in race.entrants:
		if e.remote:
			# Another phone's car in its box: our copy of its crew at work.
			if crew.has(e):
				var pc: PitCrew = crew[e]
				pc.progress = minf(pc.progress + delta / 2.6, 0.97)
			continue
		var c: RaceCar = e.car
		var v := absf(c.forward_speed())
		if racing and race.mode == "race":
			# (Not in a time trial: lap after lap on the same tyres, no stops.)
			e.wear = minf(e.wear + Tyres.wear(e.compound, v * delta, c.tyre_slip, wetness) * float(c.spec.get("wear_mul", 1.0)), 1.0)
		c.grip_scale = Tyres.grip(e.compound, e.wear, wetness) * track.road_grip
		if e.ai != null:
			e.ai.grip_scale = c.grip_scale
		elif e.is_player and race.autopilot != null:
			race.autopilot.grip_scale = c.grip_scale
		if racing:
			_strategy(e)
			_pit(e, delta, v)
	if _tick % 30 == 0:
		_apply_weather()
		for e in race.entrants:
			if e.car.body != null and e.car.get_meta("tyre", "") != e.compound:
				e.car.set_meta("tyre", e.compound)
				e.car.body.set_compound_color(Tyres.COLOR.get(e.compound, Color.WHITE))
	if _tick % 6 == 0 and wetness > 0.2:
		_update_spray()
	if in_quali:
		_quali_tick(delta)


## AI: box when the tyres are gone (with racing left) or for the weather.
func _strategy(e) -> void:
	if e.is_player or e.finished or e.pit_req or e.pit_phase > 0 or e.eliminated or e.dnf:
		return
	var laps_left: float = float(race.total_laps) - e.progress / track.total_length
	if laps_left < 0.6:
		return
	var want := Tyres.best_for(wetness, laps_left, track.total_length)
	var weather_call: bool = (want == "wet") != (e.compound == "wet")
	# A VSC halves what a stop costs: box if the tyres are past halfway.
	var cheap: bool = race.control != null and race.control.cheap_stop() and e.wear > 0.45 and laps_left > 1.5
	if e.wear > 0.8 or weather_call or cheap:
		e.pit_req = true
		e.next_compound = want


## Tyre to fit at your next stop: what suits the conditions and the laps left.
func player_next() -> String:
	var e = race.player
	var laps_left: float = float(race.total_laps) - e.progress / track.total_length
	return Tyres.best_for(wetness, maxf(laps_left - 0.5, 0.5), track.total_length)


## The tyre panel was tapped: show the pit board.
func pit_menu() -> void:
	var e = race.player
	if e == null or e.pit_phase > 0 or e.finished:
		return
	var loss := pit_loss()
	var cheap: bool = race.control != null and race.control.cheap_stop()
	if cheap:
		loss *= 0.55                         # everyone else is slow too
	var info := "rejoin ~P%d  (stop costs ~%d s%s)" % [rejoin_position(loss), int(round(loss)), ", cheap now (VSC / Safety Car)" if cheap else ""]
	if e.pen_pending > 0.0:
		info += "  +%d s penalty served" % int(round(e.pen_pending))
	if CarDamage.repair_time(e.car) > 0.0:
		info += "  +%d s repairs" % int(round(CarDamage.repair_time(e.car)))
	race.hud.open_pit_picker(player_next(), e.pit_req, e.next_compound, info)


## Seconds a stop costs against staying out: the lane at 80 km/h, the stop
## itself, slowing down and getting going again, less the same distance at
## racing speed. (Penalties to serve on top.)
func pit_loss() -> float:
	var stop := 2.6
	if track.has_pit_lane:
		var lane := track.PIT_STRAIGHT_LEN / PIT_SPEED + (track.PIT_ENTRY_LEN + track.PIT_EXIT_LEN) / 38.0
		return lane + stop + 2.5 - track.pit_total() / 68.0 + race.player.pen_pending + CarDamage.repair_time(race.player.car)
	return PIT_LEN / PIT_SPEED + STOP_TIME - PIT_LEN / 68.0 + race.player.pen_pending + CarDamage.repair_time(race.player.car)


## Where you'd come out if you boxed now: every car less than the stop's
## cost behind you gets past.
func rejoin_position(loss: float) -> int:
	var me = race.player
	var pos := int(me.position)
	for o in race.entrants:
		if o == me or o.dnf or o.finished or o.eliminated or o.pit_phase > 0 or int(o.position) < int(me.position):
			continue
		if race.timing_gap(me, o) >= 0.0 and race.timing_gap(me, o) < loss:
			pos += 1
	return pos


## Box this lap for a compound ("" = stay out).
func set_box(compound: String) -> void:
	var e = race.player
	if e == null or e.pit_phase > 0 or e.finished:
		return
	if compound == "":
		e.pit_req = false
		race.hud.show_banner("Staying out", UIStyle.PAPER, 2.0)
		race.engineer.say("Understood, stay out.", 3.0)
		return
	e.pit_req = true
	e.next_compound = compound
	race.hud.show_banner("Box this lap: %s tyres" % Tyres.NAMES[compound], UIStyle.YELLOW, 2.0)
	race.engineer.say("Copy. Box, box this lap for %s." % Tyres.NAMES[compound].to_lower(), 3.5)


func toggle_box() -> void:
	var e = race.player
	if e == null or e.pit_phase > 0 or e.finished:
		return
	e.pit_req = not e.pit_req
	e.next_compound = player_next()
	race.hud.show_banner(("Box this lap: %s tyres" % Tyres.NAMES[e.next_compound]) if e.pit_req else "Staying out", UIStyle.YELLOW if e.pit_req else UIStyle.PAPER, 2.0)


## You drive the pit lane yourself (the setting "Pit stops: you drive").
## (Tests driving the car on autopilot use the automatic stop.)
func manual(e) -> bool:
	return e.is_player and race.autopilot == null and String(race.save.get_setting("pit_mode")) != "auto"


## Your box (metres down the pit lane).
func box_for(e) -> float:
	if e.pit_box > 0.0:
		return e.pit_box
	return float(track.pit_boxes.get(posmod(e.team_idx, 10), track.PIT_ENTRY_LEN + 60.0))


## Driving your own stop: on the way to the pits (stop called, coming up to
## the entry), in the lane, or on the way out. The racing line, the steering
## and brake assists follow the way in instead of the racing line.
func routing(e) -> bool:
	if not track.has_pit_lane or not manual(e) or race.mode != "race" or e.finished or e.dnf:
		return false
	if e.pit_phase > 0:
		return true
	var ps := track.pit_ps(e.idx)
	return e.pit_req and ps > -400.0 and ps < track.PIT_ENTRY_LEN


## Where the way in is at sample i (metres right of the centre line), or NAN
## if that sample is off it (the racing line, before the entry / after the exit).
func route_lat(e, i: int) -> float:
	var ps := track.pit_ps(i)
	if ps < -160.0 or ps > track.pit_total():
		return NAN
	var w := clampf((ps + 160.0) / 120.0, 0.0, 1.0) if e.pit_phase == 0 else 1.0
	var lane := track.pit_lane_lat(maxf(ps, 0.0))
	# Into your box (and back out of it), not just down the fast lane.
	if e.pit_phase <= 1 and e.pit_req:
		var to_box := absf(ps - box_for(e))
		lane = lerpf(lane, track.pit_box_lat(), clampf(1.0 - (to_box - 6.0) / 22.0, 0.0, 1.0))
	return lerpf(track.line_offset[i], track.pit_side * lane, w)


## How fast you can be going at this point on the way in: the limit at the
## speed line, and stopped at your box.
func route_speed(e, ps: float) -> float:
	var cap := 999.0
	var line_at := track.PIT_ENTRY_LEN
	if ps < line_at and e.pit_phase <= 1:
		cap = sqrt(PIT_SPEED * PIT_SPEED * 0.85 + 2.0 * 6.0 * maxf(line_at - 4.0 - ps, 0.0))
	elif ps < track.PIT_ENTRY_LEN + track.PIT_STRAIGHT_LEN:
		cap = PIT_SPEED
	if e.pit_phase <= 1 and e.pit_req:
		var d := box_for(e) - ps
		# (Unless you've stayed out in the fast lane, driving past.)
		var off_box := absf(absf(track.lateral(e.car.global_position, e.idx)) - track.pit_box_lat())
		if d > -3.0 and not (d < 25.0 and off_box > 4.5):
			cap = minf(cap, sqrt(2.0 * 4.0 * maxf(d - 0.4, 0.0)))
	return cap


## A pit stop through the real pit lane (see the header).
func _pit_lane(e, delta: float, v: float) -> void:
	if manual(e):
		_pit_lane_manual(e, delta, v)
		return
	var ps := track.pit_ps(e.idx)
	var total := track.pit_total()
	match e.pit_phase:
		0:
			if ps >= 0.0:
				e.pit_cool = false             # past the entry: next time round is fine
			if not e.pit_req or e.finished or e.pit_cool or e.dnf:
				return
			if ps >= -AUTO_FROM and ps < 0.0:
				e.pit_phase = 1
				e.pit_box = float(track.pit_boxes.get(posmod(e.team_idx, 10), track.PIT_ENTRY_LEN + 60.0))
				e.pit_t0 = race.race_time
				e.pit_still = 0.0
				e.car.set_ghost(true)
				e.ghost = 0.0
				if e.is_player:
					e.pit_driver = AIDriver.new()
					e.pit_driver.idx = e.idx
					race.hud.show_banner("Boxing: the car's yours again after the pit exit", UIStyle.YELLOW, 3.0)
		1:
			if e.is_player and ps >= track.PIT_ENTRY_LEN and not e.get_meta("limiter", false):
				e.set_meta("limiter", true)
				race.hud.show_banner("Pit limiter: 80 km/h", UIStyle.YELLOW, 2.5)
			var d: float = e.pit_box - ps
			var queued: bool = _stop_ps(e) < e.pit_box
			if not queued and d < 0.8 and v < 1.5:
				_start_service(e)
			elif d < -3.0 and not queued:
				_start_service(e)            # (ran past it: serve it here)
			else:
				_watch(e, delta, v, QUEUE_MAX if queued and d < QUEUE_GAP + 6.0 else STUCK_T)
		2:
			e.pit_svc += delta
			if v < 1.0:
				e.pit_timer += delta
			if e.is_player:
				race.hud.update_pit_stop(e.pit_timer)
			if crew.has(e):
				var work := maxf(e.pit_need - e.pit_pen, 0.1)
				(crew[e] as PitCrew).progress = clampf((e.pit_timer - e.pit_pen) / work, 0.0, 1.0)
			# (Rolling in the box, so the clock never runs? The crew finish anyway.)
			if e.pit_timer >= e.pit_need or e.pit_svc > e.pit_need + 6.0:
				_end_service(e)
		3:
			if e.is_player and ps >= track.PIT_ENTRY_LEN + track.PIT_STRAIGHT_LEN and e.get_meta("limiter", false):
				e.set_meta("limiter", false)
				race.hud.show_banner("Limiter off", UIStyle.GREEN, 1.5)
			if ps >= total or ps < -5.0:
				_leave_pits(e)
			else:
				_watch(e, delta, v, STUCK_T)


## Your own pit stop. Take the entry road (the racing line guide shows it
## when you've called the stop); at the speed line the limiter comes on
## (over 80 km/h there: a 5 s penalty); stop in your box where the crew are
## waiting; they hold the car, change the tyres (and you serve any penalty)
## and let you go; the limiter goes off at the end of the lane.
func _pit_lane_manual(e, delta: float, v: float) -> void:
	var ps := track.pit_ps_of(e.car.global_position, e.idx)
	var total := track.pit_total()
	var lane_end: float = track.PIT_ENTRY_LEN + track.PIT_STRAIGHT_LEN
	var c: RaceCar = e.car
	var lat := track.lateral(c.global_position, e.idx)
	var in_area := track.in_pit_area(c.global_position, 0.5) and absf(lat) > track.road_half + Track.KERB_W * 0.5
	match e.pit_phase:
		0:
			# (Fully off the track onto the entry road, not just over the kerb.)
			if race.mode != "race" or e.finished or e.dnf or ps < 8.0 or ps > track.PIT_ENTRY_LEN or not in_area or absf(lat) < track.road_half + Track.KERB_W + 1.0:
				return
			# Turned into the pit entry.
			e.pit_phase = 1
			e.pit_box = float(track.pit_boxes.get(posmod(e.team_idx, 10), track.PIT_ENTRY_LEN + 60.0))
			e.pit_t0 = race.race_time
			e.pit_still = 0.0
			c.set_ghost(true)
			e.ghost = 0.0
			if not Tyres.COMPOUNDS.has(e.next_compound) or not e.pit_req:
				e.next_compound = player_next() if not e.pit_req else e.next_compound
			_box_marker(e, true)
			race.hud.show_banner("Pit lane: limiter at the line, stop at your crew", UIStyle.YELLOW, 3.0)
		1:
			if ps >= track.PIT_ENTRY_LEN and not e.get_meta("limiter", false):
				e.set_meta("limiter", true)
				if v > PIT_SPEED + 1.5 and race.control != null and race.control.penalties:
					race.control.give(e, 5.0, "speeding in the pit lane (%d km/h)" % int(v * 3.6))
				else:
					race.hud.show_banner("Limiter on: 80 km/h", UIStyle.YELLOW, 2.0)
			var d: float = e.pit_box - ps
			var off_box := absf(absf(lat) - track.pit_box_lat())
			if d > 4.0:
				race.hud.set_pit_guide("YOUR BOX  %d m" % int(d), UIStyle.YELLOW)
			elif d > -10.0:
				race.hud.set_pit_guide("STOP!" if v > 1.0 else "STOPPED", UIStyle.GREEN if absf(d) < 4.0 else UIStyle.RED)
			# (A little short or a few metres past it: the crew come to you.)
			if d < 7.0 and d >= -10.0 and v < 1.5 and off_box < 4.0:
				# (Stopped a little short or long: the crew roll it into place.)
				_box_marker(e, false)
				_start_service(e)
				_hold(e, true)
			elif d < -10.0:
				race.hud.set_pit_guide("", UIStyle.PAPER)
				race.hud.show_banner("Missed your box: no stop this time", UIStyle.RED, 3.0)
				_box_marker(e, false)
				e.pit_phase = 3
				if crew.has(e):
					(crew[e] as PitCrew).release()
					crew.erase(e)
			elif ps < -2.0 or ps > total or (not in_area and absf(lat) < track.road_half):
				# Back out onto the track (didn't take the entry after all).
				race.hud.set_pit_guide("", UIStyle.PAPER)
				_box_marker(e, false)
				e.pit_phase = 0
				e.pit_box = -1.0
				e.set_meta("limiter", false)
				e.ghost = maxf(e.ghost, 1.5)
		2:
			e.pit_svc += delta
			e.pit_timer += delta
			c.linear_velocity = Vector3.ZERO
			race.hud.update_pit_stop(e.pit_timer)
			race.hud.set_pit_guide("", UIStyle.PAPER)
			if crew.has(e):
				var work := maxf(e.pit_need - e.pit_pen, 0.1)
				(crew[e] as PitCrew).progress = clampf((e.pit_timer - e.pit_pen) / work, 0.0, 1.0)
			if e.pit_timer >= e.pit_need:
				_end_service(e)
				_hold(e, false)
		3:
			if ps >= lane_end and e.get_meta("limiter", false):
				e.set_meta("limiter", false)
				race.hud.show_banner("Limiter off: go!", UIStyle.GREEN, 1.5)
			if ps >= total or ps < -5.0 or (not in_area and absf(lat) < track.road_half and ps > lane_end):
				_leave_pits(e)


var _marker: MeshInstance3D

## Your box, lit up on the ground as you come down the lane.
func _box_marker(e, on: bool) -> void:
	if on and _marker == null:
		_marker = MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(3.0, 6.0)
		_marker.mesh = pm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(1.0, 0.85, 0.1, 0.45)
		_marker.material_override = mat
		_marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		race.add_child(_marker)
	if _marker == null:
		return
	_marker.visible = on
	if on and e.pit_box > 0.0:
		var xf := lane_pose(e.pit_box, track.pit_box_lat(), 0.06)
		_marker.global_transform = xf


## The crew hold the car in the box (and let it go).
func _hold(e, on: bool) -> void:
	var c: RaceCar = e.car
	if on:
		c.linear_velocity = Vector3.ZERO
		c.angular_velocity = Vector3.ZERO
		c.controls_enabled = false
		c.freeze = true
	else:
		c.freeze = false
		c.controls_enabled = true


## Sitting still in the pit lane (blocked, beached on the entry road, facing
## the wrong way): after a few seconds the crew push the car on.
func _watch(e, delta: float, v: float, limit: float) -> void:
	if v < 1.0:
		e.pit_still += delta
		if e.pit_still > limit:
			_unstick(e)
	else:
		e.pit_still = maxf(e.pit_still - delta * 2.0, 0.0)


func _unstick(e) -> void:
	e.pit_still = 0.0
	if not track.has_pit_lane:
		return
	if e.pit_phase == 3:
		# On the way out: out of the exit road, back in the race.
		var ps := track.pit_total() + 8.0
		race._place(e, lane_pose(ps, track.pit_lane_lat(ps), e.car.spawn_height()))
		_leave_pits(e)
	else:
		# On the way in: into the box (the crew wheel it there).
		race._place(e, lane_pose(e.pit_box, track.pit_box_lat(), e.car.spawn_height()))
		if e.pit_driver != null:
			e.pit_driver.idx = e.idx
		if e.pit_phase == 1:
			_start_service(e)
		if manual(e):
			_box_marker(e, false)
			_hold(e, true)
			return
	e.car.controls_enabled = true
	if e.is_player:
		race.cam.snap()


## Back in the race from the pit lane (or a stop called off).
func _leave_pits(e) -> void:
	e.pit_phase = 0
	e.pit_box = -1.0
	e.pit_still = 0.0
	e.ghost = maxf(e.ghost, 1.5)               # back to solid once clear (race.gd)
	if crew.has(e):
		(crew[e] as PitCrew).release()
		crew.erase(e)
	var drv: AIDriver = e.ai if e.ai != null else e.pit_driver
	if drv != null:
		drv.path_lat = Callable()
		drv.lane_offset = 0.0
		drv.speed_cap = 999.0
	if e.is_player:
		e.pit_driver = null
		e.set_meta("limiter", false)
		if race.autopilot != null:
			race.autopilot.idx = e.idx      # (tests: it last knew where the car was a lap ago)
	if e.pit_req:
		return                             # (called off: still boxing, next lap)
	if e.is_player:
		var lost: float = race.race_time - e.pit_t0
		race.engineer.say("Good stop, %.1f seconds stationary. Back out in P%d." % [e.pit_need, int(e.position)], 5.0)
		race.hud.show_banner("Rejoined: P%d" % int(e.position), UIStyle.PAPER, 2.0)
		e.set_meta("last_pit_loss", lost)


## Reset (or off beyond the barriers) part-way through a stop. With a pit
## lane: on the way in the crew wheel the car into its box and the stop goes
## on; on the way out it's put at the pit exit. Returns true if it placed
## the car. Without one: the stop is called off (tyres done if the crew were
## nearly finished) and it boxes again next time round.
func on_reset(e) -> bool:
	if e.pit_phase == 0:
		return false
	if manual(e) and e.pit_phase == 1 and not e.pit_req:
		# Wandered into the pit lane without calling a stop: back on track.
		_box_marker(e, false)
		race.hud.set_pit_guide("", UIStyle.PAPER)
		e.pit_phase = 0
		e.pit_box = -1.0
		e.set_meta("limiter", false)
		return false
	if track.has_pit_lane and e.pit_box > 0.0:
		var ps := track.pit_ps(e.idx)
		# (Still out on the track before the entry: called off, as below.)
		if e.pit_phase >= 2 or ps >= 0.0:
			var phase: int = e.pit_phase
			_unstick(e)
			if phase == 2:
				e.pit_svc = 0.0
			return true
	var done: bool = e.pit_phase == 3 or (e.pit_phase == 2 and e.pit_timer > e.pit_pen + (e.pit_need - e.pit_pen) * 0.6)
	if e.pit_phase == 2 and done:
		_end_service(e)
	e.pit_req = not done
	e.pit_cool = not done
	_leave_pits(e)
	if e.is_player:
		race.hud.show_banner("Pit stop called off: boxing next lap" if not done else "Back on track", UIStyle.YELLOW, 3.0)
	return false


var crew := {}                         # entrant -> PitCrew at work


## Multiplayer: another phone's car changed pit phase (from its state).
func remote_pit(e, was: int, now: int) -> void:
	if now == 2 and not crew.has(e):
		var pc := PitCrew.new()
		race.add_child(pc)
		pc.setup(e.car, track, e.team_idx, Tyres.COLOR.get(e.next_compound, Color.WHITE))
		crew[e] = pc
	elif was == 2 and now != 2 and crew.has(e):
		(crew[e] as PitCrew).release()
		crew.erase(e)


func _start_service(e) -> void:
	e.pit_phase = 2
	e.pit_timer = 0.0
	e.pit_svc = 0.0
	e.pit_still = 0.0
	# Most stops take 2.2-3 s; one in sixteen goes wrong (a stuck wheel nut).
	var slow := _rng.randf() < 0.0625
	e.pit_need = _rng.randf_range(2.2, 2.6 if e.is_player else 3.0) + (_rng.randf_range(2.0, 4.5) if slow else 0.0)
	# Damage: a new nose, the steering straightened (scripts/car_damage.gd).
	e.pit_need += CarDamage.repair_time(e.car)
	# A time penalty is served first: the crew can't touch the car until it's done.
	e.pit_pen = e.pen_pending
	if e.pit_pen > 0.0:
		e.pen_pending = 0.0
		e.pit_need += e.pit_pen
		if race.control != null:
			race.control.served(e, e.pit_pen)
	if not crew.has(e):
		var pc := PitCrew.new()
		race.add_child(pc)
		pc.setup(e.car, track, e.team_idx, Tyres.COLOR.get(e.next_compound, Color.WHITE))
		crew[e] = pc
	if e.is_player:
		race.hud.show_pit_stop(e.pit_need, slow, e.pit_pen)
		if slow:
			race.engineer.say("Problem on the %s wheel, stay with us..." % ["front left", "front right", "rear left", "rear right"][_rng.randi() % 4], 4.0)


func _end_service(e) -> void:
	e.car.repair()
	e.compound = e.next_compound if Tyres.COMPOUNDS.has(e.next_compound) else "medium"
	e.wear = 0.0
	e.stops += 1
	e.pit_req = false
	e.pitted_lap = true
	e.stints.append(e.compound)
	e.pit_phase = 3
	if crew.has(e):
		(crew[e] as PitCrew).release()
		crew.erase(e)
	if e.is_player and e.car.freeze and not e.car.remote:
		_hold(e, false)                # (held in the box and pit mode switched meanwhile)
	if e.is_player:
		race.hud.finish_pit_stop(e.pit_timer)
		race.hud.show_banner("%s tyres on: go, go, go!" % Tyres.NAMES[e.compound], UIStyle.GREEN, 2.5)


func _pit(e, delta: float, v: float) -> void:
	if track.has_pit_lane:
		_pit_lane(e, delta, v)
		return
	var L := track.total_length
	var s: float = track.cum[e.idx]
	match e.pit_phase:
		0:
			if not e.pit_req or e.finished:
				return
			var d := fposmod(s - (L - ENTRY_BEFORE_LINE), L)
			if d < 30.0:
				e.pit_phase = 1
				e.pit_dist = d
				e.car.set_ghost(true)
				e.ghost = 0.0
				if e.is_player:
					e.pit_driver = AIDriver.new()
					e.pit_driver.idx = e.idx
					race.hud.show_banner("Pit lane: 80 km/h", UIStyle.YELLOW, 3.0)
		1, 2, 3:
			e.pit_dist += v * delta
			if e.pit_phase == 1 and e.pit_dist >= STOP_AT:
				e.pit_phase = 2
				e.pit_timer = 0.0
				e.pit_pen = e.pen_pending
				e.pen_pending = 0.0
				if e.pit_pen > 0.0 and race.control != null:
					race.control.served(e, e.pit_pen)
			elif e.pit_phase == 2:
				if v < 1.0:
					e.pit_timer += delta
				var need: float = STOP_TIME + (0.0 if e.is_player else float(e.idx % 7) * 0.12) + e.pit_pen + CarDamage.repair_time(e.car)
				if e.pit_timer >= need:
					e.car.repair()
					e.compound = e.next_compound if Tyres.COMPOUNDS.has(e.next_compound) else "medium"
					e.wear = 0.0
					e.stops += 1
					e.pitted_lap = true
					e.stints.append(e.compound)
					e.pit_phase = 3
					if e.is_player:
						race.hud.show_banner("%s tyres on: go, go, go!" % Tyres.NAMES[e.compound], UIStyle.GREEN, 2.5)
			elif e.pit_phase == 3 and e.pit_dist >= PIT_LEN:
				e.pit_phase = 0
				e.pit_req = false
				e.ghost = 1.5                  # back to solid once clear (race.gd)
				var drv: AIDriver = e.ai if e.ai != null else e.pit_driver
				drv.lane_offset = 0.0
				drv.speed_cap = 999.0
				if e.is_player:
					e.pit_driver = null


# ------------------------------------------------------------ weather

func _apply_weather() -> void:
	if track.road_mat != null:
		track.road_mat.set_shader_parameter("wetness", wetness)
	var w := wetness if weather != "dry" else 0.0
	if _sun != null:
		_sun.light_energy = _sun_energy * lerpf(1.0, 0.3, w)
		_sun.shadow_opacity = lerpf(1.0, 0.35, w)
	if _sky != null and not _sky_base.is_empty():
		# Overcast: grey sky, full cloud, no sun disc.
		var grey := Color(0.5, 0.53, 0.57)
		_sky.set_shader_parameter("top_color", (_sky_base["top"] as Color).lerp(grey * 0.85, w))
		_sky.set_shader_parameter("horizon_color", (_sky_base["hor"] as Color).lerp(grey * 1.15, w))
		_sky.set_shader_parameter("cloud_cover", lerpf(float(_sky_base["cover"]), 1.0, w))
		_sky.set_shader_parameter("cloud_color", (_sky_base["cloud"] as Color).lerp(Color(0.62, 0.64, 0.67), w))
		_sky.set_shader_parameter("cloud_shade", (_sky_base["shade"] as Color).lerp(Color(0.36, 0.38, 0.42), w))
	if _env != null and not _env_base.is_empty():
		_env.fog_density = float(_env_base["fog"]) * lerpf(1.0, 4.5, w)
		_env.ambient_light_energy = float(_env_base["amb"]) * lerpf(1.0, 0.8, w)
		_env.tonemap_exposure = float(_env_base["exp"]) * lerpf(1.0, 0.9, w)
	if _rain != null:
		_rain.emitting = w > 0.05


func _build_rain() -> void:
	_rain = rain_particles(1400)
	_rain.emitting = false
	add_child(_rain)


## Rain streaks (also used, a few of them, to get the shader ready before a race).
static func rain_particles(amount: int) -> CPUParticles3D:
	var rp := CPUParticles3D.new()
	rp.amount = amount
	rp.lifetime = 0.9
	rp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rp.emission_box_extents = Vector3(22, 1, 22)
	rp.direction = Vector3(0.08, -1, 0.04)
	rp.spread = 2.0
	rp.gravity = Vector3(0, -12, 0)
	rp.initial_velocity_min = 22.0
	rp.initial_velocity_max = 28.0
	rp.local_coords = false
	var q := QuadMesh.new()
	q.size = Vector2(0.018, 0.55)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.8, 0.85, 0.95, 0.32)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	rp.mesh = q
	return rp


func _process(_delta: float) -> void:
	# Rain falls around whichever camera is live.
	if _rain != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_rain.global_position = cam.global_position + Vector3.UP * 14.0 - cam.global_basis.z * 8.0


## Spray off the rear tyres of nearby cars at speed.
func _update_spray() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	for e in race.entrants:
		var c: RaceCar = e.car
		var near := c.visible and c.global_position.distance_squared_to(cam.global_position) < 140.0 * 140.0
		var on: bool = near and absf(c.forward_speed()) > 12.0
		if on and not _spray.has(c):
			_spray[c] = _make_spray(c)
		if _spray.has(c):
			var p: CPUParticles3D = _spray[c]
			p.emitting = on and wetness > 0.3


func _make_spray(c: RaceCar) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 90
	p.lifetime = 0.7
	p.local_coords = false
	p.position = Vector3(0, 0.15, float(c.spec["wheel_rear_z"]) - 0.4)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(float(c.spec["track_rear"]) + 0.2, 0.1, 0.2)
	p.direction = Vector3(0, 0.35, -1)
	p.spread = 18.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 0.8
	p.scale_amount_max = 2.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = curve
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.2)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_color = Color(0.85, 0.88, 0.92, 0.1)
	m.albedo_texture = TyreFX._puff_texture()
	m.vertex_color_use_as_albedo = true
	q.material = m
	p.mesh = q
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 1))
	grad.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = grad
	c.add_child(p)
	return p


# ------------------------------------------------------------ qualifying

## Everyone else off the track; you on a rolling out-lap 700 m before the line.
func begin_qualifying() -> void:
	in_quali = true
	race.state = 3
	for e in race.entrants:
		if e.is_player:
			continue
		e.car.visible = false
		e.car.set_ghost(true)
		e.car.freeze = true
	var n := track.size()
	var i := n - int(700.0 / Track.SPACING)
	race._place(race.player, track.pose_at(i, race.car.spawn_height(), track.line_offset[i]))
	race.car.controls_enabled = true
	race.player.idx = i
	_q_phase = 0
	_q_t = 0.0
	_q_valid = true
	_q_best = INF
	race.cam.snap()
	race.hud.show_lights(0, true)
	race.hud.show_banner("Qualifying: one flying lap from the line. Out-lap first.", UIStyle.PAPER, 4.0)
	race.hud.show_action("Skip qualifying", func(): finish_qualifying(-1.0))


func _quali_tick(delta: float) -> void:
	_q_t += delta
	var e = race.player
	var n := track.size()
	if e.prev_idx > n * 0.9 and e.idx < n * 0.1:
		if _q_phase == 1 and _q_valid:
			finish_qualifying(_q_t - _q_start)
			return
		if _q_phase == 1:
			race.hud.show_banner("Lap deleted (track limits): go again", UIStyle.RED, 2.5)
		else:
			race.hud.show_banner("Flying lap!", UIStyle.GREEN, 1.5)
		_q_phase = 1
		_q_start = _q_t
		_q_valid = true
	if _q_phase == 1 and _q_valid and absf(track.lateral(race.car.global_position, e.idx)) > race.invalid_limit:
		_q_valid = false
		race.hud.show_warning("Track limits: lap deleted", 2.0)
	race.hud.update_timing(1, _q_t - _q_start if _q_phase == 1 else 0.0, -1.0, -1.0, _q_valid)


## AI qualifying pace, from each driver's skill (calibrated against real AI
## laps: tests/lap_calibrate.gd).
func ai_quali_time(e) -> float:
	var model := String(e.car.spec["id"])
	if not _est_cache.has(model):
		_est_cache[model] = track.lap_estimate(CarSpecs.get_spec(model))
	var skill: float = e.ai.skill if e.ai != null else 0.95
	return float(_est_cache[model]) * 0.975 * (1.0 + 0.6 * (1.0 - skill)) * (1.0 + _rng.randf_range(-0.004, 0.004))


## Done (time < 0: skipped, so you get a typical lap for your car).
func finish_qualifying(player_time: float) -> void:
	if not in_quali:
		return
	in_quali = false
	race.hud.hide_action()
	var me: float = player_time
	if me <= 0.0:
		me = track.lap_estimate(race.car.spec) * 0.975 * (1.0 + 0.6 * 0.06)
	quali_results.clear()
	for e in race.entrants:
		quali_results.append({"e": e, "time": me if e.is_player else ai_quali_time(e), "skipped": e.is_player and player_time <= 0.0})
	quali_results.sort_custom(func(a, b): return float(a["time"]) < float(b["time"]))
	grid_order.clear()
	for r in quali_results:
		grid_order.append(r["e"])
	quali_done = true
	race.car.controls_enabled = false
	race.car.linear_velocity = Vector3.ZERO
	var rows: Array = []
	var pole := float(quali_results[0]["time"])
	for k in quali_results.size():
		var r: Dictionary = quali_results[k]
		var e = r["e"]
		rows.append({"pos": k + 1, "name": e.name, "team": e.team, "player": e.is_player,
			"color": e.car.spec["color"], "time": UIStyle.fmt_time(float(r["time"])) + (" *" if r["skipped"] else ""),
			"gap": "" if k == 0 else "+%.3f" % (float(r["time"]) - pole)})
	race.hud.show_quali(rows, player_compound, weather, func(compound: String):
		player_compound = compound
		_end_qualifying())


func _end_qualifying() -> void:
	for e in race.entrants:
		e.car.visible = true
		e.car.set_ghost(false)
		if not e.remote:
			e.car.freeze = false
	race._restart()

extends Node3D
## A session at one track: either a time trial (just you) or a race against
## a full grid of AI cars with a standing start, live positions and results.
## Car, track, mode, laps and difficulty come from the player's settings.

enum State { GRID, RACING, FINISHED, QUALI }

const GRAVITY := 9.81
const DRIVER_NAMES := [
	"L. Novak", "M. Okafor", "R. Castellano", "D. Lindqvist", "S. Haddad", "K. Watanabe",
	"A. Moreau", "J. Fitzgerald", "T. Varga", "P. Almeida", "E. Kowalski", "H. Brandt",
	"C. Reyes", "N. Ivanova", "F. Rossi", "G. Mbeki", "O. Halvorsen", "V. Sato",
	"I. Dubois", "B. Mendes", "Y. Park", "Z. Abara",
]


## One car in the session, player or AI.
class Entrant:
	var car: RaceCar
	var ai: AIDriver            # null for the player
	var name := ""
	var team := ""
	var idx := 0
	var prev_idx := 0
	var lap := 0                # completed laps
	var next_checkpoint := 1
	var lap_start := 0.0
	var best_lap := -1.0
	var last_lap := -1.0
	var finished := false
	var finish_time := 0.0
	var progress := 0.0         # metres covered since the start
	var position := 0
	var stuck := 0.0
	var ghost := 0.0            # seconds left as a non-colliding ghost after a reset
	var is_player := false
	var sector := 0             # sector being driven (0..2)
	var slot := -1              # grid slot (multiplayer: the car's id on every phone)
	var net_id := 0             # multiplayer: the peer driving it (0 = bot)
	var remote := false         # driven by another phone
	var drs_armed := false      # passed a detection line within 1 s of the car ahead
	var sector_start := 0.0
	var mini := 0               # minisector being driven (0..MINIS-1)
	var outside := 0.0          # seconds spent beyond the barriers
	var eliminated := false     # eliminator events: out of the race
	var squad := -1             # team race with friends: 0 Orange, 1 Blue
	var rival := false          # career: the series' rival
	var driver := -1            # championship: index in the season's driver list
	# Race weekend (scripts/weekend.gd): tyres and pit stops.
	var compound := "medium"
	var wear := 0.0
	var stops := 0
	var pit_req := false
	var next_compound := "medium"
	var pit_phase := 0          # 0 racing, 1 down the pit lane, 2 stopped, 3 leaving
	var pit_dist := 0.0
	var pit_timer := 0.0
	var pit_need := 0.0         # this stop's service time
	var pit_box := -1.0         # pit lane distance of the team's box (-1: none)
	var pit_t0 := 0.0           # race time entering the pit lane
	var pit_driver: AIDriver    # drives you through the pit lane
	var team_idx := 0           # team (or car number) index: which pit box
	var mini_start := 0.0
	var pit_still := 0.0        # seconds sitting still in the pit lane (unstuck after a while)
	var pit_cool := false       # a stop was abandoned (reset): box next time round
	var pit_svc := 0.0          # seconds in the box this stop
	var pit_pen := 0.0          # penalty being served at this stop
	# Race control (scripts/race_control.gd).
	var pen_pending := 0.0      # seconds of time penalty not yet served
	var pen_total := 0.0        # all time penalties given this race
	var tl_strikes := 0         # track limits: times all four wheels went off
	var dnf := false            # retired (mechanical failure)
	var dnf_reason := ""
	# Stats (results screen).
	var grid := 0               # grid position (1 = pole)
	var top_speed := 0.0        # km/h
	var laps_led := 0
	var lap_log: Array = []     # per lap: [time, compound, pitted]
	var stints: Array = []      # compounds used, in order
	var marks := PackedFloat32Array()   # race time at each timing line crossed (gaps)
	var pitted_lap := false     # stopped during the lap being driven


var track: Track
var car: RaceCar
var cam: RaceCamera
var hud: Hud
var audio: CarAudio
var player: Entrant
var entrants: Array[Entrant] = []

var mode := "race"                # "race" or "time_trial"
var total_laps := 3
var car_id := "gp26"
var track_id := "silvermoor"
var lap_key := ""

var state := State.GRID
var race_time := 0.0
var lights_time := 0.0
var lights_out_at := 0.0
var lap_valid := true
# Ghost of the best lap (time trial): 20 samples/s of position + rotation.
const GHOST_HZ := 20.0
var _ghost_rec := PackedFloat32Array()
var _last_lap_rec := PackedFloat32Array()   # the lap just finished (tools/make_ideal_laps)
var lap_valid_last := true
var _ideal := PackedFloat32Array()          # the ideal lap (data/ideal), 7 floats a sample
var _ideal_hz := 20.0
var _ideal_dist := PackedFloat32Array()     # metres into the lap at each sample
var ideal_time := -1.0                      # its lap time
var ideal_car: RaceCar
var _ghost_play := PackedFloat32Array()
var _my_best_ghost := PackedFloat32Array()
var challenge: Dictionary = {}          # a friend's lap to race (save.challenge)
var ghost_car: RaceCar
var session_sectors := [INF, INF, INF]   # fastest of anyone this session
var _my_session_sectors := [INF, INF, INF]
## Minisectors: each sector is split into 8 equal parts (24 a lap), coloured
## purple / green / yellow like the sectors as you cross each one.
const MINIS_PER_SECTOR := 8
const MINIS := MINIS_PER_SECTOR * 3
var session_minis: Array = []
var _my_session_minis: Array = []
var offtrack_limit := 8.0
var invalid_limit := 10.0
var _save_timer := 0.0
var _tick := 0
var _results_shown := false
var _ranked := false                 # this race's rank points have been awarded
var _difficulty := "medium"
var _assist_profile := PackedFloat32Array()
var _assist_centre := PackedFloat32Array()
var _assist_driver: AIDriver = null
var _wedged := 0.0
var _tilt := 0.0
var tyre_fx: TyreFX
var _graphics_high := true
var line_guide: LineGuide
var input_driver: AIDriver           # tests: drives "by hand" (not the autopilot)
var thumbs: Callable                 # tests: raw [steer, gas, brake] in place of the touch controls (assists still apply)
var _still := 0.0                 # player: seconds stuck with the throttle on
var recoveries := 0               # automatic car recoveries (stats/tests)
const STEER_ASSIST_BLEND := 0.35
var autopilot: AIDriver = null     # when set, the AI drives the player's car (tests/demo)
var _lap_sectors: Array = []       # this lap's sector times so far (ms): the online leaderboard
var _rank_wanted := false          # a new best went up: say where it puts you in the world
var save: Node                     # the Save autoload, looked up at runtime
var net: NetRace = null            # multiplayer session, if any
var Net: Node                      # the Net autoload, looked up at runtime
var Pad: Node                      # game controllers (scripts/pad.gd), likewise
var _tod := ""
var replay: Replay
## Career / championship event being raced ({} for a quick race); see
## scripts/career.gd. ev_type: race, duel, overtake, eliminator, time_trial,
## checkpoint (quick race and daily: beat the clock from gate to gate).
var event: Dictionary = {}
var ev_type := ""
## Time trials start with a run-up: the car sits a few hundred metres
## before the line and the clock starts as you cross it at speed, so every
## timed lap is a flying lap (and lap 1 counts as much as lap 5).
var flying_start := false
var out_lap := false               # the run-up to the line, before the clock starts
var tt_targets: Array = []
var _elim_lap := 0
## With friends: the host's party mode (race, eliminator, teams, series3/5).
var party := "race"
var _elim_per_lap := 1
const SQUADS := [["Orange", Color(1.0, 0.45, 0.05)], ["Blue", Color(0.2, 0.5, 1.0)]]
const POINTS := [25, 18, 15, 12, 10, 8, 6, 4, 2, 1]
# Checkpoint run: a clock that runs down, topped up at every gate (six a
# lap) by about what that stretch takes; each gate gives a little less. The
# run ends when the clock does: how far did you get?
const CP_PER_LAP := 6
var cp_left := 0.0                     # seconds on the clock
var cp_gates := 0                      # gates passed
var cp_seg: PackedFloat32Array = []    # seconds allowed for each stretch, gate to gate
var _cp_gates_node: Node3D
var _cp_distance := -1.0
var last_reward := {}                  # what the results screen showed (tests)
var weekend: Weekend                   # tyres, pits, weather, qualifying
var control: RaceControl               # flags, penalties, VSC, retirements (races)
var _net_cfg := {}                     # multiplayer: the host's race settings


func net_settings() -> Dictionary:
	return _net_cfg
var engineer: RaceEngineer             # radio, flags, vibration


func _ready() -> void:
	UIStyle.use("board")
	save = get_node("/root/Save")
	Net = get_node("/root/Net")
	Pad = get_node("/root/Pad")
	car_id = String(save.get_setting("car"))
	track_id = String(save.get_setting("track"))
	mode = String(save.get_setting("mode"))
	total_laps = int(save.get_setting("laps"))
	_tod = String(save.get_setting("time_of_day"))
	_difficulty = String(save.get_setting("difficulty"))
	var net_info: Dictionary = {}
	if Net.is_online() and not Net.start_info.is_empty():
		net_info = Net.start_info
		var st: Dictionary = net_info["settings"]
		track_id = String(st["track"])
		total_laps = int(st["laps"])
		_tod = String(st.get("tod", "day"))
		_difficulty = String(st.get("difficulty", "medium"))
		mode = "race"
		party = String(st.get("party", "race"))
		if party == "eliminator":
			ev_type = "eliminator"
			_elim_per_lap = int(st.get("elim_per_lap", 1))
		for g in net_info["grid"]:
			if g["kind"] == "player" and int(g["id"]) == Net.my_id:
				car_id = String(g["car"])
	if net_info.is_empty() and not save.challenge.is_empty():
		# A friend's ghost: their track and car, a time trial.
		challenge = save.challenge
		track_id = String(challenge["track"])
		car_id = String(challenge["car"])
		mode = "time_trial"
	if net_info.is_empty() and not save.pending_event.is_empty():
		event = save.pending_event
		ev_type = String(event["type"])
		track_id = String(event["track"])
		car_id = String(event["car"])
		total_laps = int(event["laps"])
		mode = "time_trial" if ev_type in ["time_trial", "checkpoint", "lesson", "rally"] else "race"
		forced = event.get("assists", {})
		if event.has("tod"):
			_tod = String(event["tod"])
		var sk := float(event.get("skill", 0.92))
		_difficulty = "easy" if sk < 0.89 else ("medium" if sk < 0.93 else "hard")
	lap_key = save.lap_key(track_id, car_id)
	flying_start = mode == "time_trial" and net_info.is_empty() and ev_type in ["", "time_trial"]
	DisplayServer.screen_set_keep_on(true)
	_tod = Look.resolve_time(_tod, track_id)

	track = Track.new()
	track.team_car = car_id
	track.night = _tod == "night"
	add_child(track)
	track.build(track_id)
	_build_environment()
	offtrack_limit = track.road_half + Track.KERB_W + 0.6     # all four wheels off
	invalid_limit = track.road_half + Track.KERB_W + 2.5

	if not net_info.is_empty():
		_spawn_net_grid(net_info)
	else:
		var team := int(save.get_setting("team"))
		car = RaceCar.new()
		car.setup(save.car_spec(car_id, team if CarSpecs.has_teams(car_id) else 0))
		add_child(car)
		player = Entrant.new()
		player.car = car
		player.is_player = true
		player.name = "You"
		player.team = String(car.spec.get("team_name", car.spec["name"]))
		player.team_idx = team if CarSpecs.has_teams(car_id) else 0
		entrants.append(player)
		if mode == "race":
			_spawn_opponents(team)
		if ev_type == "time_trial":
			tt_targets = Career.lap_targets(track, CarSpecs.get_spec(car_id))
		elif ev_type == "rally":
			tt_targets = Rally.targets(track, CarSpecs.get_spec(car_id), track.road_grip)
	_apply_assists()

	audio = CarAudio.new()
	car.add_child(audio)
	audio.attach(car, true)

	cam = RaceCamera.new()
	add_child(cam)
	cam.set_target(car)
	cam.set_mode(int(save.get_setting("camera")))
	cam.current = true

	tyre_fx = TyreFX.new()
	add_child(tyre_fx)
	tyre_fx.camera = cam
	if track.surface == "gravel":
		tyre_fx.dust = Color(0.62, 0.52, 0.38, 0.5) if track.style != "desert" else Color(0.8, 0.6, 0.42, 0.5)
	elif track.surface == "snow":
		tyre_fx.dust = Color(0.95, 0.97, 1.0, 0.6)
	var all_cars: Array = []
	for e in entrants:
		all_cars.append(e.car)
	tyre_fx.setup(all_cars)
	line_guide = LineGuide.new()
	add_child(line_guide)
	if mode == "time_trial" and ev_type != "checkpoint" and ev_type != "lesson":
		_load_ghost()
	_apply_assists()

	hud = Hud.new()
	add_child(hud)
	hud.restart_requested.connect(_restart)
	hud.reset_requested.connect(func(): if state != State.GRID: _reset_to_track(player, true))
	hud.camera_requested.connect(_cycle_camera)
	hud.settings_changed.connect(_apply_assists)
	hud.menu_requested.connect(_quit_to_menu)
	hud.set_camera_name(cam.mode_name())
	hud.set_race_mode(mode == "race", total_laps)
	hud.set_track(track.points)
	if mode == "time_trial":
		hud.set_ideal(save.ideal_lap(lap_key, MINIS))
	if not net_info.is_empty():
		_net_cfg = net_info["settings"]
		hud.net_mode = true
		net = NetRace.new()
		add_child(net)
		net.setup(self)
		hud.enable_chat(Net.CHAT)
		hud.chat_requested.connect(func(i: int): Net.chat(i))
		Net.chat_received.connect(_on_chat)

	if net == null or String(net_info["settings"].get("pits", "on")) == "on":
		weekend = Weekend.new()
		add_child(weekend)
		weekend.setup(self)
		hud.box_requested.connect(func(): weekend.pit_menu())
		hud.box_choice.connect(func(c: String): weekend.set_box(c))
	engineer = RaceEngineer.new()
	add_child(engineer)
	engineer.setup(self)
	_setup_damage()
	if ev_type == "lesson":
		lesson = Lesson.new()
		add_child(lesson)
		lesson.setup(self)
	# Touch the screen again after using a pad: the on-screen controls return.
	Pad.used_changed.connect(func(on: bool):
		if not on and pad_driving() and not hud.touch.visible:
			hud.touch.visible = true)
	if mode == "race":
		control = RaceControl.new()
		add_child(control)
		control.setup(self)
	replay = Replay.new()
	add_child(replay)
	replay.setup(self)
	replay.finished.connect(_on_replay_closed)
	hud.replay_requested.connect(func(): watch_replay(true))
	hud.photo_requested.connect(open_photo)
	hud.share_requested.connect(share_from_pause)
	hud.share_available = mode == "time_trial" and ev_type == "" and net == null
	hud.spectate_step.connect(spectate_step)
	hud.spectate_close.connect(func(): spectate(false))
	hud.replay_available = net == null

	_restart()
	if weekend != null and weekend.qualifying:
		weekend.begin_qualifying()
	_warm_up_effects()


## On a phone, the first time an effect is drawn its shaders are compiled,
## and that frame stalls (a visible stutter): the speed blur the first time
## you pass ~140 km/h, tyre smoke at the first lock-up, spray and rain when
## it starts to rain. All of them are drawn once here, in front of the
## camera while the race is still loading, for a few frames, then removed.
func _warm_up_effects() -> void:
	if cam == null or car == null:
		return
	var holder := Node3D.new()
	cam.add_child(holder)
	holder.position = Vector3(0.0, 0.0, -7.0)
	holder.scale = Vector3.ONE * 0.02      # (drawn, so compiled; too small to see)
	var fx: Array = [tyre_fx._make_smoke(car)]
	if weekend != null:
		fx.append(weekend._make_spray(car))
		fx.append(Weekend.rain_particles(4))
	for p in fx:
		var cp: CPUParticles3D = p
		if cp.get_parent() != null:
			cp.get_parent().remove_child(cp)
		holder.add_child(cp)
		cp.local_coords = true
		cp.position = Vector3.ZERO
		cp.amount = mini(cp.amount, 4)
		cp.preprocess = 0.3
		cp.emitting = true
	cam.warm_blur = 4
	for i in 4:
		await get_tree().process_frame
		if not is_instance_valid(holder):
			return
	holder.queue_free()


func _spawn_opponents(player_team: int) -> void:
	var count := int(save.get_setting("opponents"))
	var difficulty := String(save.get_setting("difficulty"))
	var base_skill: float = {"easy": 0.86, "medium": 0.93, "hard": 0.985}.get(difficulty, 0.93)
	var models: Array = [car_id]
	if not event.is_empty():
		count = int(event["opponents"])
		base_skill = float(event["skill"])
		models = event.get("cars", [car_id])
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(track_id) + count
	# Two cars per team (the player's teammate first).
	var slots: Array = []
	if CarSpecs.has_teams(car_id):
		slots.append(player_team)
		for t in range(CarSpecs.teams_for(car_id).size()):
			if t != player_team:
				slots.append(t)
				slots.append(t)
		slots.append(player_team)
	else:
		for i in range(count):
			slots.append(i + 1)
	for i in range(count):
		var e := Entrant.new()
		var t: int = slots[i % slots.size()]
		var c := RaceCar.new()
		var model: String = models[(i + 1) % models.size()] if models.size() > 1 else String(models[0])
		if model != car_id and CarSpecs.has_teams(car_id):
			t = i + 1
		var drv: Dictionary = {}
		if event.has("drivers") and i + 1 < (event["drivers"] as Array).size():
			drv = event["drivers"][i + 1]
			model = String(drv["car"])
			t = int(drv["team"])
		c.setup(CarSpecs.get_spec(model, t))
		add_child(c)
		if c.body != null:
			c.body.set_number(_race_number(i, t))
		var a := CarAudio.new()
		c.add_child(a)
		a.attach(c, false)
		e.car = c
		e.ai = AIDriver.new()
		# Spread the field: each driver a little different, front-runners quicker.
		e.ai.skill = clampf(base_skill + rng.randf_range(-0.025, 0.02) - i * 0.0015, 0.75, 1.0)
		if ev_type == "duel":
			e.ai.skill = base_skill               # one rival: no spread
		e.name = DRIVER_NAMES[i % DRIVER_NAMES.size()]
		if i == 0 and not rival_info().is_empty():
			# The series' rival: quicker than the rest, named, tagged.
			var rv := rival_info()
			e.name = String(rv["name"])
			e.ai.skill = clampf(base_skill + float(rv["skill"]), 0.75, 1.0)
			e.rival = true
			_tag(c, "RIVAL  " + e.name, UIStyle.RED)
		if not drv.is_empty():
			e.ai.skill = float(drv["skill"])
			e.name = String(drv["name"])
			e.driver = i + 1
		e.team = String(c.spec.get("team_name", c.spec["name"]))
		e.team_idx = t
		entrants.append(e)


## The gantry's lights (a road circuit's, or a powerboat course's floating one).
func _start_lights(n: int) -> void:
	if track.trackside != null:
		track.trackside.set_lights(n)
	elif track.course != null:
		track.course.set_lights(n)


## A car's race number: team-mates get neighbouring numbers.
static func _race_number(i: int, team: int) -> int:
	return [4, 7, 11, 16, 22, 27, 31, 44, 55, 63, 77, 81, 3, 10, 14, 18, 23, 38, 50, 88][(team * 2 + i % 2) % 20]


func _build_environment() -> void:
	Look.build(self, track.style, _tod, track.track_id)


## Multiplayer grid from the host's start message: your car, your friends'
## cars (driven by their phones) and bots (driven by the host's phone).
func _spawn_net_grid(info: Dictionary) -> void:
	for g in info["grid"]:
		var e := Entrant.new()
		e.slot = int(g["slot"])
		e.name = String(g["name"])
		var c := RaceCar.new()
		c.setup(CarSpecs.apply_paint(CarSpecs.get_spec(String(g["car"]), int(g["team"])), g.get("paint", {})))
		add_child(c)
		e.car = c
		e.team = String(c.spec.get("team_name", c.spec["name"]))
		e.team_idx = int(g["team"])
		e.squad = int(g.get("squad", -1))
		if g["kind"] == "player":
			e.net_id = int(g["id"])
		if g["kind"] == "player" and e.net_id == Net.my_id:
			e.is_player = true
			player = e
			car = c
		else:
			if g["kind"] == "bot" and Net.is_host():
				e.ai = AIDriver.new()
				e.ai.skill = float(g["skill"])
			else:
				e.remote = true
				NetRace.make_remote(c)
			var a := CarAudio.new()
			c.add_child(a)
			a.attach(c, false)
			if e.net_id > 0:
				# Friends get a name tag above their car.
				var tag := Label3D.new()
				tag.text = e.name
				tag.font = UIStyle.font("bold", true)
				tag.font_size = 64
				tag.pixel_size = 0.012
				tag.outline_size = 14
				tag.modulate = UIStyle.PAPER if e.squad < 0 else SQUADS[e.squad][1]
				tag.outline_modulate = Color(0, 0, 0, 0.7)
				tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				tag.no_depth_test = true
				tag.position = Vector3(0, 1.9, 0)
				tag.visibility_range_end = 160.0
				c.add_child(tag)
		entrants.append(e)


## Assists a driving school lesson sets for itself (scripts/lesson.gd),
## over your own settings: setting key -> value.
var forced := {}
var lesson: Lesson


func _opt(key: String) -> Variant:
	return forced[key] if forced.has(key) else save.get_setting(key)


func _assist_level(key: String) -> float:
	if not forced.has(key):
		return save.assist_level(key)
	return {"off": 0.0, "moderate": 0.5, "full": 1.0}.get(String(forced[key]), 0.0)


func _apply_assists() -> void:
	if car != null:
		car.traction_control = bool(_opt("traction_control"))
		car.abs_enabled = bool(_opt("abs"))
	if line_guide != null:
		line_guide.visible = bool(_opt("racing_line"))
	var high := String(save.get_setting("graphics")) != "saver"
	if cam != null:
		cam.speed_fx = high and bool(save.get_setting("speed_blur")) and not OS.has_feature("web")
	if high != _graphics_high:
		_graphics_high = high
		Look.apply_quality(self, high)


# ------------------------------------------------------------ session

## The run-up for a time trial: in the middle of the road, far enough
## before the line (8.5 % of a lap, 220-600 m) to be at racing speed when
## you cross it.
func _flying_pose() -> Transform3D:
	var n := track.size()
	var back := clampf(track.total_length * 0.085, 220.0, 600.0)
	var idx := (n - int(back / Track.SPACING)) % n
	return track.pose_at(idx, entrants[0].car.spawn_height(), track.line_offset[idx])


## Grid slot k: two columns, staggered, 8 m between rows, behind the line.
func _grid_pose(k: int) -> Transform3D:
	var n := track.size()
	var g := track.grid_slot(k)
	var idx := (n - int(g.x / Track.SPACING)) % n
	return track.pose_at(idx, entrants[0].car.spawn_height(), g.y)


func _place(e: Entrant, xform: Transform3D) -> void:
	e.car.global_transform = xform
	e.car.linear_velocity = Vector3.ZERO
	e.car.angular_velocity = Vector3.ZERO
	e.car.reset_controls()
	e.idx = track.nearest_index(xform.origin, -1)
	e.prev_idx = e.idx
	var drv: AIDriver = e.ai if e.ai != null else (autopilot if e.is_player else null)
	if drv != null:
		drv.idx = e.idx
		drv.lane_offset = 0.0
		drv.speed_cap = 999.0
	if e.is_player and input_driver != null:
		input_driver.idx = e.idx


var _cooldown_pilot := false        # the autopilot is only driving your cool-down lap
var _session := 0                   # counts restarts (a timer from the last race checks it)

func _restart() -> void:
	if spectating:
		spectate(false)
	_session += 1
	if _cooldown_pilot:
		# "Race again": the car is yours again, not the AI's.
		autopilot = null
		_cooldown_pilot = false
	_results_shown = false
	_ranked = false
	_rewarded = false
	hud.hide_results()
	replay.clear()
	# Player starts mid-grid in a race; on the line in a time trial.
	var player_slot := mini(9, entrants.size() - 1) if mode == "race" else 0
	match ev_type:
		"race", "eliminator":
			player_slot = int((entrants.size() - 1) * 0.6)
		"overtake":
			player_slot = entrants.size() - 1
		"duel":
			player_slot = 1
	var k := 0
	for e in entrants:
		var slot := player_slot if e.is_player else (k if k < player_slot else k + 1)
		if not e.is_player:
			k += 1
		if net != null:
			slot = e.slot
		elif weekend != null and not weekend.grid_order.is_empty():
			slot = weekend.grid_order.find(e)
		_place(e, _flying_pose() if flying_start and e.is_player else _grid_pose(slot))
		e.car.controls_enabled = false
		e.car.repair()
		e.lap = 0
		e.next_checkpoint = 1
		e.lap_start = 0.0
		e.best_lap = -1.0
		e.last_lap = -1.0
		e.finished = false
		e.progress = 0.0
		e.stuck = 0.0
		e.ghost = 0.0
		e.car.set_ghost(false)
		e.sector = 0
		e.sector_start = 0.0
		e.mini = 0
		e.mini_start = 0.0
		e.drs_armed = false
		e.car.drs_open = false
		e.eliminated = false
		e.car.visible = true
		if not e.remote:
			e.car.freeze = false
			if e.dnf:
				e.car.set_ghost(false)
		e.dnf = false
		e.dnf_reason = ""
		if e.ai != null:
			e.ai.path_lat = Callable()
		e.pen_pending = 0.0
		e.pen_total = 0.0
		e.tl_strikes = 0
		e.grid = slot + 1
		e.top_speed = 0.0
		e.laps_led = 0
		e.lap_log = []
		e.marks = PackedFloat32Array()
		e.pitted_lap = false
	if weekend != null:
		weekend.reset()
	for e in entrants:
		e.stints = [e.compound]
	if control != null:
		control.reset()
	session_sectors = [INF, INF, INF]
	_my_session_sectors = [INF, INF, INF]
	session_minis.resize(MINIS)
	session_minis.fill(INF)
	_my_session_minis.resize(MINIS)
	_my_session_minis.fill(INF)
	_ghost_rec = PackedFloat32Array()
	_lap_sectors = []
	out_lap = flying_start
	if ghost_car != null:
		ghost_car.visible = false
	hud.reset_sectors()
	cam.snap()
	state = State.GRID
	race_time = 0.0
	lights_time = 0.0
	lights_out_at = 5.0 + randf_range(0.2, 1.4)
	if net != null and not Net.is_host():
		lights_out_at = 1e9              # the host decides when the lights go out
	lap_valid = true
	_elim_lap = 0
	if ev_type == "checkpoint":
		_checkpoint_setup()
	var title := "%d-lap race" % total_laps if mode == "race" else "Time trial"
	if ev_type == "checkpoint":
		title = "Checkpoint run"
	elif ev_type == "lesson":
		title = "Driving school"
	elif ev_type == "rally":
		title = "Rally stage, %s" % Rally.SURFACE_NAMES.get(track.surface, "gravel").to_lower()
	elif not event.is_empty():
		title = "%s: %s" % [Career.TYPE_NAMES.get(ev_type, "Race"), title]
	if not tt_targets.is_empty():
		get_tree().create_timer(3.2).timeout.connect(func():
			hud.show_banner("Gold %s   Silver %s   Bronze %s" % [UIStyle.fmt_time(tt_targets[0]), UIStyle.fmt_time(tt_targets[1]), UIStyle.fmt_time(tt_targets[2])], UIStyle.YELLOW, 4.0))
	hud.show_banner("%s, %s" % [track.track_name, title], UIStyle.PAPER, 3.0)
	if not challenge.is_empty():
		get_tree().create_timer(3.2).timeout.connect(func():
			hud.show_banner("Ghost challenge: beat %s's %s" % [String(challenge.get("name", "your friend")), UIStyle.fmt_time(float(challenge.get("lap_ms", 0)) / 1000.0)], UIStyle.PURPLE, 4.5))
	hud.show_center("")
	for e in entrants:
		e.idx = track.nearest_index(e.car.global_position, -1)
		e.progress = track.cum[e.idx] - (track.total_length if e.idx > track.size() / 2 else 0.0)
	_update_positions()
	if engineer != null:
		engineer.reset()
	if lesson != null:
		lesson.reset()
	_overtakes = 0
	_pos_prev = 0
	_hurt = false
	# Restarted during qualifying: qualifying again (not a race that still
	# thinks it's qualifying, ending itself on the next lap).
	if weekend != null and weekend.in_quali:
		weekend.begin_qualifying()


var reset_log: Array[String] = []     # why cars were put back on track (tests)

func _reset_to_track(e: Entrant, manual: bool) -> void:
	if not manual:
		recoveries += 1
	var rl := track.lateral(e.car.global_position, e.idx)
	reset_log.append("%s%s at %.0f m (lap %d), %.1f m %s, %.0f km/h, pit %d, upright %.2f, %s" % [e.name, " (you)" if e.is_player else "",
		track.cum[e.idx], e.lap + 1, absf(rl), "right" if rl > 0.0 else "left", e.car.speed_kmh(), e.pit_phase, e.car.global_basis.y.y, "manual" if manual else "auto"])
	if weekend != null and weekend.on_reset(e):
		return                          # (part-way through a pit stop: into the box, or out of the exit)
	var idx := track.nearest_index(e.car.global_position, -1)
	_place(e, track.pose_at(idx, e.car.spawn_height(), track.line_offset[idx]))
	e.car.controls_enabled = state == State.RACING or state == State.QUALI
	if state != State.GRID:
		e.ghost = 3.0
		e.car.set_ghost(true)
	if e.is_player:
		cam.snap()
		if manual and state == State.RACING and mode == "time_trial":
			lap_valid = false
			hud.show_warning("Car reset: lap invalidated")


## Replays: from the results (the whole race) or the pause menu (the last
## 30 seconds, then back to the pause menu).
var _replay_from_pause := false

func watch_replay(from_pause: bool) -> void:
	if replay.playing or not replay.can_play():
		return
	if net != null:
		for e in entrants:
			if not e.finished:
				return
	_replay_from_pause = from_pause
	var from := replay.race_start_frame()
	# (Never a replay frozen under a paused game.)
	if from_pause or get_tree().paused:
		hud.set_paused(false)
	if from_pause:
		from = maxi(replay.count - int(Replay.HZ * 30.0), 0)
	replay.start(from)


## Results: watch the rest of the race (cars still running), and the
## highlights reel (when the replay can play).
func _add_watch_buttons() -> void:
	if mode != "race":
		return
	var running := false
	for e in entrants:
		running = running or (not e.finished and not e.dnf and e.car.visible)
	if running:
		var w: Button = hud.add_results_button("Watch")
		if w != null:
			w.pressed.connect(func(): spectate(true))
	if net == null and not replay.events.is_empty():
		var h: Button = hud.add_results_button("Highlights")
		if h != null:
			h.pressed.connect(watch_highlights)


## The results' Highlights: the replay as a reel of the race's moments.
func watch_highlights() -> void:
	watch_replay(false)
	if replay.playing:
		replay.start_reel()


# ------------------------------------------------------------ spectating

## After your finish: watch the rest of the race live from any car.
var spectating := false
var _spec_i := 0


var _spec_prev_mode := 0


func spectate(on: bool) -> void:
	if on == spectating:
		return
	spectating = on
	if on:
		_spec_prev_mode = cam.mode
		if car.body != null:
			car.body.set_cockpit_view(false)
		# Start on the leader still running, else the leader.
		var ordered := entrants.duplicate()
		ordered.sort_custom(_by_position)
		_spec_i = entrants.find(ordered[0])
		for e in ordered:
			if not e.finished and e.car.visible:
				_spec_i = entrants.find(e)
				break
		_spec_show()
		hud.show_spectate(true)
	else:
		cam.set_target(car)
		cam.set_mode(_spec_prev_mode)
		cam.snap()
		hud.show_spectate(false)


func spectate_step(d: int) -> void:
	var n := entrants.size()
	for k in range(1, n + 1):
		var i := posmod(_spec_i + d * k, n)
		if entrants[i].car.visible:
			_spec_i = i
			break
	_spec_show()


func _spec_show() -> void:
	var e: Entrant = entrants[_spec_i]
	cam.set_target(e.car)
	cam.set_mode(0)
	cam.snap()
	hud.set_spectate_label("P%d  %s%s" % [e.position, e.name, "  (finished)" if e.finished else ""], e.car.spec["color"])


func _on_replay_closed() -> void:
	if _replay_from_pause:
		hud.set_paused(true)


## Slipstream for the cars simulated here (scripts/car_contacts.gd).
func _slipstream() -> void:
	var mine: Array = []
	var all: Array = []
	for e in entrants:
		if e.eliminated:
			continue
		all.append(e.car)
		if not e.remote:
			mine.append(e.car)
	CarContacts.slipstream(mine, all)


func _cycle_camera() -> void:
	var m := cam.cycle()
	hud.set_camera_name(cam.mode_name())
	save.set_setting("camera", m)


func _on_chat(from: int, text: String) -> void:
	var players: Dictionary = Net.get_meta("players", {})
	var who := "Host" if from == 1 else "Friend"
	if players.has(from):
		who = String(players[from].get("name", who))
	hud.show_chat(who, text)
	# A bubble over their car too.
	for e in entrants:
		if e.net_id == from and e.car != null:
			_chat_bubble(e.car, text)


func _chat_bubble(c: Node3D, text: String) -> void:
	var old := c.get_node_or_null("ChatBubble")
	if old != null:
		old.free()
	var l := Label3D.new()
	l.name = "ChatBubble"
	l.text = text
	l.font = UIStyle.font("extrabold", true)
	l.font_size = 64
	l.pixel_size = 0.01
	l.outline_size = 14
	l.modulate = UIStyle.YELLOW
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.position = Vector3(0, 2.9, 0)
	l.visibility_range_end = 220.0
	c.add_child(l)
	get_tree().create_timer(3.5).timeout.connect(func():
		if is_instance_valid(l):
			l.queue_free())


## Damage (the "Damage" setting; scripts/car_damage.gd): only in races
## with pit stops to mend it, never in a time trial or a checkpoint run.
var damage_on := false

func _setup_damage() -> void:
	var want := bool(save.get_setting("damage"))
	if net != null:
		want = String(_net_cfg.get("damage", "on")) == "on"
	elif event.has("damage"):
		want = bool(event["damage"])
	damage_on = want and mode == "race" and weekend != null and ev_type != "checkpoint"
	car_contact.connect(func(a: RaceCar, b: RaceCar, closing: float):
		if damage_on and int(state) == 1:
			CarDamage.contact(a, b, closing))
	for e in entrants:
		if e.remote or e.car.hull != null:
			continue
		e.car.damage_enabled = damage_on
		e.car.damaged.connect(_on_damaged.bind(e))


func _on_damaged(part: String, level: int, e: Entrant) -> void:
	if part == "repaired":
		if e.is_player:
			hud.set_damage("")
		return
	if e.finished or e.dnf:
		return
	if e.is_player:
		_hurt = true
		var what := CarDamage.describe(e.car)
		hud.set_damage(what)
		if part == "wing" and level == 2:
			engineer.say("We've lost the front wing! Box, box, box for a new nose.", 5.0)
			hud.show_banner("Front wing gone: box for a new nose", UIStyle.RED, 3.0)
			if weekend != null and e.pit_phase == 0 and not e.pit_req:
				e.pit_req = true
				e.next_compound = weekend.player_next()
		elif part == "wing":
			engineer.say("Front wing damage. You'll lose grip in the fast stuff. Box if it gets worse.", 5.0)
			hud.show_banner("Front wing damaged", UIStyle.YELLOW, 2.5)
		elif part == "steering":
			engineer.say("Steering's bent, the car will pull. We can fix it at the stop.", 5.0)
			hud.show_banner("Steering bent", UIStyle.YELLOW, 2.5)
		return
	# The bots box to mend anything that costs them real time.
	if weekend == null or e.pit_phase > 0 or e.pit_req:
		return
	var laps_left: float = float(total_laps) - e.progress / track.total_length
	if laps_left > 0.7 and (e.car.wing_damage == 2 or e.car.pull != 0.0 or laps_left > 2.5):
		e.pit_req = true
		e.next_compound = Tyres.best_for(weekend.wetness, laps_left, track.total_length)


## Car-to-car contact between the cars simulated on this phone
## (scripts/car_contacts.gd); other players' cars are handled by NetRace.
## A car-to-car contact began: (car_a, car_b, closing speed m/s).
signal car_contact(a: RaceCar, b: RaceCar, closing: float)
var _touching := {}
func _car_contacts(delta: float) -> void:
	var cars: Array = []
	for e in entrants:
		if not e.remote and not e.car.freeze and not e.car.is_ghost:
			cars.append(e.car)
	for hit in CarContacts.step(cars, delta, _touching):
		car_contact.emit(hit[0], hit[1], hit[2])


func leave_to_menu() -> void:
	_quit_to_menu()


func go_to_lobby() -> void:
	save.save()
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/lobby.tscn")


func _quit_to_menu() -> void:
	if net != null:
		net.ended = true
		Net.leave()
	save.save()
	get_tree().paused = false
	var back := String(event.get("return_to", "res://scenes/menu.tscn"))
	save.pending_event = {}
	save.challenge = {}
	get_tree().change_scene_to_file(back if net == null else "res://scenes/hub.tscn")


## Pause only when you actually leave the game (home, app switcher, screen
## off, a call). Not on a plain focus loss: on Android that also happens
## when an edge swipe shows the system bars over the full-screen game, or
## a gesture overlay pops up, while you're still driving.
## Android Back: close the replay, leave the results, or pause / resume.
func go_back() -> void:
	var photos := find_children("*", "PhotoMode", true, false)
	if not photos.is_empty():
		(photos[0] as PhotoMode).close()
	elif replay != null and replay.playing:
		replay.stop()
	elif _results_shown:
		_quit_to_menu()
	elif hud != null:
		hud.set_paused(not hud.pause_panel.visible)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if replay != null and replay.playing:
			replay.set_paused(true)
		elif hud != null and not hud.is_paused() and not _results_shown:
			hud.set_paused(true)
		if save != null:
			save.save()


## Photo mode from the pause menu (scripts/photo_mode.gd): the race stays
## paused, the HUD steps aside till you're done.
var photo: PhotoMode

func open_photo() -> void:
	if photo != null or net != null:
		return
	hud.visible = false
	photo = PhotoMode.new()
	add_child(photo)
	photo.open(car, cam)
	photo.closed.connect(func():
		hud.visible = true
		photo = null)


## A game controller drives (scripts/pad.gd): its buttons are the car's,
## not the screen's, until the pause menu, the results or a replay.
func pad_driving() -> bool:
	return hud != null and not hud.pause_panel.visible and not _results_shown and not (replay != null and replay.playing) and not spectating


func _unhandled_input(event: InputEvent) -> void:
	if replay.playing:
		return
	if event is InputEventJoypadButton and event.pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_START:
				if not _results_shown:
					hud.set_paused(not hud.pause_panel.visible)
			JOY_BUTTON_Y:
				if pad_driving():
					_cycle_camera()
			JOY_BUTTON_BACK:
				if pad_driving() and state != State.GRID:
					_reset_to_track(player, true)
			JOY_BUTTON_RIGHT_SHOULDER:
				if pad_driving() and weekend != null and mode == "race":
					weekend.toggle_box()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_P:
				hud.set_paused(not hud.is_paused())
			KEY_C:
				_cycle_camera()
			KEY_R:
				if state != State.GRID:
					_reset_to_track(player, true)


# ------------------------------------------------------------ per frame

func _read_input() -> void:
	var t: TouchControls = hud.touch
	var steer := 0.0
	var control := String(save.get_setting("control_mode"))
	if control == "tilt" and not WebBridge.has_tilt() and race_time > 1.0:
		# A browser with no tilt sensor (a laptop, or motion not allowed):
		# steer by dragging instead.
		control = "drag"
		if t.mode != "drag":
			t.mode = "drag"
			t._layout()
			t.queue_redraw()
			hud.show_banner("No tilt sensor here: drag on the left to steer", UIStyle.YELLOW, 4.0)
	if control == "tilt":
		var acc := WebBridge.accelerometer()
		# In landscape, gravity along the screen's x axis = steering-wheel roll.
		# Full lock at roughly 30 degrees of tilt.
		var s := acc.x / (GRAVITY * 0.5) * float(save.get_setting("tilt_sensitivity"))
		if bool(save.get_setting("invert_tilt")):
			s = -s
		if absf(s) < 0.04:
			s = 0.0
		# Smooth out hand tremor and sensor noise (~60 ms).
		_tilt = lerpf(_tilt, clampf(s, -1.0, 1.0), 1.0 - exp(-16.0 * get_physics_process_delta_time()))
		steer = _tilt
	else:
		steer = t.steer
	var gas: float = t.gas
	var brk: float = t.brake
	if thumbs.is_valid():
		var raw: Array = thumbs.call()
		steer = raw[0]; gas = raw[1]; brk = raw[2]

	# A game controller (scripts/pad.gd), once it's being used.
	if Pad.active:
		var p: Vector3 = Pad.drive()
		steer = p.x; gas = p.y; brk = p.z
		if t.visible:
			t.visible = false             # (back when the screen is touched)
			t.release_all()

	# Keyboard, for testing on a computer.
	if Input.is_physical_key_pressed(KEY_LEFT) or Input.is_physical_key_pressed(KEY_A):
		steer = -1.0
	if Input.is_physical_key_pressed(KEY_RIGHT) or Input.is_physical_key_pressed(KEY_D):
		steer = 1.0
	if Input.is_physical_key_pressed(KEY_UP) or Input.is_physical_key_pressed(KEY_W):
		gas = 1.0
	if Input.is_physical_key_pressed(KEY_DOWN) or Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_SPACE):
		brk = 1.0

	# Steering assist (like RR3's): adds a little racing-line steering while
	# your own input is small, and fades out completely as soon as you steer
	# yourself, so it never holds you back from using the whole track (or
	# leaving it). No invisible walls. Moderate = half the help.
	var steer_help: float = _assist_level("steer_assist")
	# Driving your own pit stop: the assists take you in, not round the lap.
	var to_pits: bool = weekend != null and weekend.routing(player)
	var route := (func(i: int) -> float: return weekend.route_lat(player, i)) if to_pits else Callable()
	car.no_reverse = to_pits and player.pit_phase >= 1
	if steer_help > 0.0:
		if _assist_driver == null:
			_assist_driver = AIDriver.new()
		var share := STEER_ASSIST_BLEND * steer_help * clampf(1.0 - absf(steer) * 1.4, 0.0, 1.0)
		if share > 0.0:
			var fix := clampf(_assist_driver.line_steer(car, track, player.idx, route) - steer, -0.4, 0.4)
			# Moderate never steers against you (it only adds to your turn);
			# Full may pull you back towards the line, which beginners need.
			if steer_help < 1.0 and absf(steer) > 0.06 and signf(fix) != signf(steer):
				fix *= 0.25
			steer = clampf(steer + fix * share, -1.0, 1.0)

	# Brake assist: brakes for you when arriving at a corner too fast.
	# Full: brakes to the ideal corner speed. Moderate: only steps in when
	# you're clearly too fast, and more gently, so late braking is yours.
	var brake_help: float = _assist_level("brake_assist")
	if brake_help > 0.0 and state == State.RACING:
		if _assist_profile.size() != track.size():
			_assist_profile = track.speed_profile(car.spec)
		if _assist_centre.size() != track.size():
			_assist_centre = track.speed_profile(car.spec, true)
		var v := car.forward_speed()
		var ahead := (player.idx + 3 + int(absf(v) * 0.05)) % track.size()
		var full := brake_help >= 1.0
		# Off the racing line the corner is tighter: blend towards the speeds
		# for the middle of the road the further you are from the line.
		var off_line := absf(track.lateral(car.global_position, player.idx) - track.line_offset[player.idx])
		var planned: float = lerpf(_assist_profile[ahead], minf(_assist_profile[ahead], _assist_centre[ahead]), clampf(off_line / 3.0, 0.0, 1.0))
		var target: float = planned * (1.04 if full else 1.12)
		var margin := 1.0 if full else 2.5
		if to_pits:
			# Down to the limit at the speed line, and stopped on your marks.
			var ps := track.pit_ps_of(car.global_position, player.idx)
			target = minf(target, weekend.route_speed(player, ps + maxf(v, 0.0) * 0.15))
			margin = 0.3 if full else 1.5
		if v > target + margin:
			var assist := clampf((v - target) / ((2.0 if to_pits else 6.0) if full else 10.0), 0.0, 1.0 if full else 0.6)
			brk = maxf(brk, assist)
			gas = minf(gas, 1.0 - assist)
		if to_pits and full and target < 0.3 and player.pit_phase == 1:
			brk = 1.0                      # on your marks: held there for the crew
			gas = 0.0

	# Wedged against a wall with the throttle down: recover automatically
	# when assists are on (otherwise the RESET button is there).
	# (Not in the pit lane: held in the box, or queueing for it, isn't stuck.)
	if steer_help > 0.0 and state == State.RACING and gas > 0.5 and absf(car.forward_speed()) < 1.0 and car.controls_enabled and not car.freeze and player.pit_phase == 0:
		_wedged += get_physics_process_delta_time()
		if _wedged > 3.0:
			_wedged = 0.0
			_reset_to_track(player, false)
			hud.show_warning("Car reset to track")
	else:
		_wedged = 0.0

	car.steer_input = steer
	car.throttle = gas
	car.brake_input = brk


func _physics_process(delta: float) -> void:
	if replay.playing:
		return                          # the replay is posing the cars
	_tick += 1
	if weekend != null and weekend.player_in_pit():
		weekend.drive_player()
	elif autopilot != null:
		autopilot.update(car, track)
	elif input_driver != null:
		input_driver.update(car, track)          # (tests: a stand-in for your thumbs)
	else:
		_read_input()
	if player.get_meta("limiter", false) and autopilot == null and not (weekend != null and weekend.player_in_pit()):
		# Pit limiter: holds you at 80 km/h however hard you press.
		car.throttle = minf(car.throttle, clampf((Weekend.PIT_SPEED - 0.6 - car.forward_speed()) * 0.5, 0.0, 1.0))
		# Came in too fast: it brings you down to the limit (the penalty's
		# already been given at the line).
		var over := car.forward_speed() - Weekend.PIT_SPEED
		if over > 0.5:
			car.brake_input = maxf(car.brake_input, clampf(over / 4.0, 0.2, 0.8))

	_car_contacts(delta)
	match state:
		State.GRID:
			_update_lights(delta)
		State.RACING, State.FINISHED:
			race_time += delta

	# AI drivers think at 60 Hz (half the physics rate) and check traffic at
	# 30 Hz: plenty for driving, and keeps a full grid cheap on a phone.
	if _tick % 4 == 0 and state != State.QUALI:
		_traffic()
	if weekend != null:
		weekend.pre_drive()
	if _tick % 2 == 0 and state != State.QUALI:
		for e in entrants:
			if e.ai != null and not (e.finished and e.car.forward_speed() < 1.0) and not e.eliminated:
				e.ai.update(e.car, track)
				if e.finished and not e.dnf:
					e.ai.speed_cap = 25.0      # cool-down lap

	if net != null:
		net.physics_tick(delta)
	for e in entrants:
		_update_entrant(e, delta)
	if weekend != null:
		weekend.physics(delta)
	if control != null and (state == State.RACING or state == State.FINISHED):
		control.physics(delta)
		if _tick % 12 == 0:
			control.tick(12.0 / Engine.physics_ticks_per_second)
	engineer.tick(delta)
	if (_tick % 6 == 0 or state == State.FINISHED) and (net == null or Net.is_host()):
		_update_positions()

	# Grass and gravel: less grip and more rolling drag per wheel that's on
	# them (kerbs and asphalt run-off count as track). Going well wide invalidates a time-trial lap.
	if _tick % 2 == 0:
		for e in entrants:
			for w in e.car.wheels:
				w.surface = track.surface_at(e.idx, track.lateral(w.global_position, e.idx))
	var lat := absf(track.lateral(car.global_position, player.idx))
	if ev_type == "checkpoint" and state == State.RACING and not player.finished:
		cp_left -= delta
		if cp_left <= 0.0:
			cp_left = 0.0
			_checkpoint_over()
		else:
			hud.set_clock(cp_left)
	if mode == "time_trial" and state == State.RACING and lat > invalid_limit and lap_valid and lesson == null and ev_type != "rally":
		lap_valid = false
		hud.show_warning("Track limits: lap invalidated", 2.5)

	_save_timer += delta
	if _save_timer > 30.0:
		_save_timer = 0.0
		save.save()
	if state != State.GRID:
		save.add_distance(absf(car.forward_speed()) * delta)

	_update_ghost()
	_update_ideal()

	if line_guide != null and line_guide.visible:
		if _assist_profile.size() != track.size():
			_assist_profile = track.speed_profile(car.spec)
		# (Leading into the pits only on the way to the entry, or in the lane.)
		if weekend != null and weekend.routing(player):
			line_guide.update_guide(car, track, _assist_profile, player.idx, delta,
				func(i: int) -> float: return weekend.route_lat(player, i),
				func(ps: float) -> float: return weekend.route_speed(player, ps))
		else:
			line_guide.update_guide(car, track, _assist_profile, player.idx, delta)

	if _tick % 2 == 1:
		_slipstream()
	if net != null and _results_shown and _tick % 30 == 0 and hud.replay_button != null:
		# With friends, the replay opens once every car is home (watching
		# stops this phone's part of the race).
		var done := true
		for e in entrants:
			done = done and e.finished
		hud.replay_button.disabled = not done
		hud.replay_button.text = "Replay" if done else "Replay soon"
	if _tick % 3 == 0:
		_update_hud()
	if spectating and _tick % 30 == 0:
		var se: Entrant = entrants[_spec_i]
		hud.set_spectate_label("P%d  %s%s" % [se.position, se.name, "  (finished)" if se.finished else ""], se.car.spec["color"])
	replay.capture(delta)


func _update_lights(delta: float) -> void:
	if net != null:
		if Net.is_host():
			if not net.all_ready(delta):
				return                    # wait for everyone's phone to load
			lights_time += delta
		# Clients: lights_time comes from the host.
	else:
		lights_time += delta
	var lit := clampi(int(lights_time), 0, 5)
	if lights_time < lights_out_at:
		hud.show_lights(lit, false)
		_start_lights(lit)
	else:
		hud.show_lights(0, true)
		_start_lights(0)
		state = State.RACING
		race_time = 0.0
		for e in entrants:
			e.car.controls_enabled = true
			e.lap_start = 0.0
			var drv: AIDriver = e.ai if e.ai != null else (autopilot if e.is_player else null)
			if drv != null:
				# Start from the grid column, not the racing line.
				var i := (e.idx + 6) % track.size()
				drv.lane_offset = track.lateral(e.car.global_position, e.idx) - track.line_offset[i]
		hud.show_center("GO!")
		get_tree().create_timer(0.8).timeout.connect(func(): hud.show_center(""))
		if out_lap:
			get_tree().create_timer(1.0).timeout.connect(func():
				if out_lap:
					hud.show_banner("Run-up: the clock starts at the line", UIStyle.PAPER, 4.0))


func _update_entrant(e: Entrant, delta: float) -> void:
	var n := track.size()
	e.prev_idx = e.idx
	e.idx = track.track_index(e.car.global_position, e.idx)
	if e.ghost > 0.0:
		e.ghost -= delta
		if e.ghost <= 0.0 and not e.remote and not e.dnf:
			e.car.set_ghost(false)
	if state == State.GRID or state == State.QUALI:
		return
	if not e.finished:
		var kmh := (e.car.remote_vel if e.remote else e.car.linear_velocity).length() * 3.6
		e.top_speed = maxf(e.top_speed, kmh)
	# Checkpoints at 25/50/75% must be passed in order.
	var quarter := int(e.idx * 4 / n)
	if quarter == e.next_checkpoint and e.next_checkpoint < 4:
		e.next_checkpoint += 1
	if not track.drs_zones.is_empty() and CarSpecs.has_drs(e.car.spec):
		_update_drs(e)
	# Sector lines at a third and two thirds of the lap.
	for k in [0, 1]:
		var line: int = n * (k + 1) / 3
		if e.sector == k and e.prev_idx < line and e.idx >= line and e.idx - e.prev_idx < n / 4:
			_complete_sector(e, k)
	_update_minis(e)
	# The run-up of a time trial: the clock waits at zero for the line.
	if out_lap and e.is_player:
		e.lap_start = race_time
		e.sector_start = race_time
		e.mini_start = race_time
	# Crossing the line forwards.
	if e.prev_idx > n * 0.9 and e.idx < n * 0.1:
		if out_lap and e.is_player:
			out_lap = false              # (the clock starts now: the first timed lap)
			_ghost_rec = PackedFloat32Array()
		elif e.next_checkpoint >= 4 and not e.finished:
			_complete_lap(e)
		e.next_checkpoint = 1
	e.progress = e.lap * track.total_length + track.cum[e.idx]
	if e.idx > n * 0.9 and e.lap == 0 and e.next_checkpoint == 1:
		e.progress -= track.total_length        # still behind the line at the start

	# Continuous collision only for a hard, fast hit square-on to a barrier
	# (so nothing tunnels through a thin wall at 300 km/h). Not for glances:
	# Godot's CCD stops the car dead at the first touch.
	if not e.remote:
		var vlat := absf(e.car.linear_velocity.dot(track.rights[e.idx]))
		e.car.continuous_cd = vlat > 18.0
	# Beyond the barriers (or under the track): back on after a second.
	if not e.remote and state == State.RACING and not e.finished:
		var pos := e.car.global_position
		var lat := track.lateral(pos, e.idx)
		var beyond := absf(lat) > track.wall_at(e.idx, signf(lat)) + 1.2
		if beyond or pos.y < track.points[e.idx].y - 3.0:
			e.outside += delta
			if e.outside > 1.0:
				e.outside = 0.0
				_reset_to_track(e, false)
				if e.is_player:
					hud.show_banner("Back on track", UIStyle.YELLOW, 2.0)
					if mode == "time_trial":
						lap_valid = false
				return
		else:
			e.outside = 0.0
	# AI recovery: flipped or stuck for a while -> back on the racing line.
	var ai_driven := e.ai != null or (e.is_player and autopilot != null)
	if ai_driven and not e.finished and e.pit_phase == 0 and not e.dnf:
		var flipped := e.car.global_basis.y.y < 0.35
		var slow := e.car.forward_speed() < 4.0
		var off_road := absf(track.lateral(e.car.global_position, e.idx)) > track.road_half + 4.0
		e.stuck = e.stuck + delta if (flipped or slow or off_road) else maxf(e.stuck - delta, 0.0)
		if e.stuck > 3.5:
			e.stuck = 0.0
			_reset_to_track(e, false)
	elif e.is_player:
		# Sitting still against something with the throttle on: point at Reset.
		if state == State.RACING and not e.finished and e.pit_phase == 0 and e.car.controls_enabled and e.car.linear_velocity.length() < 1.5 and e.car.throttle > 0.3:
			_still += delta
			if _still > 4.0:
				_still = -6.0
				hud.show_banner("Stuck? Tap Reset", UIStyle.YELLOW, 3.0)
		else:
			_still = 0.0
		if e.car.global_basis.y.y < 0.35 and e.car.linear_velocity.length() < 4.0:
			e.stuck += delta
			if e.stuck > 2.0:
				e.stuck = 0.0
				_reset_to_track(e, false)
		else:
			e.stuck = 0.0


## True if the car passed sample `mark` between its last two positions.
func _crossed(e: Entrant, mark: int) -> bool:
	var n := track.size()
	var step := posmod(e.idx - e.prev_idx, n)
	var to_mark := posmod(mark - e.prev_idx, n)
	return step < n / 4 and to_mark > 0 and to_mark <= step


## DRS: armed at the detection line if within 1 s of the car ahead (from
## lap 2 in a race; always in a time trial); open through the zone until
## the driver brakes.
func _update_drs(e: Entrant) -> void:
	for z in track.drs_zones:
		if _crossed(e, z["detect"]):
			e.drs_armed = mode == "time_trial" or (e.lap >= 1 and _gap_ahead(e) < 1.0)
	var zone := track.drs_zone_at(e.idx)
	if zone < 0:
		if e.car.drs_open:
			e.drs_armed = false
		e.car.drs_open = false
	elif e.drs_armed and state == State.RACING:
		if e.car.brake_input > 0.05:
			e.car.drs_open = false
			e.drs_armed = false
		elif e.car.throttle > 0.5:
			e.car.drs_open = true


## Seconds behind the car one place ahead (99 if leading).
## Time gap (s) between a car ahead and one behind, at the follower's pace.
func _gap_seconds(ahead: Entrant, behind: Entrant) -> float:
	return maxf(ahead.progress - behind.progress, 0.0) / maxf(behind.car.forward_speed(), 15.0)


func _gap_ahead(e: Entrant) -> float:
	for o in entrants:
		if o.position == e.position - 1:
			return (o.progress - e.progress) / maxf(e.car.forward_speed(), 15.0)
	return 99.0


## Purple: fastest of anyone this session (time trial: your all-time best).
## Green: your best this session. Yellow: slower. Grey: lap not valid.
func _rate(t: float, pb: float, session_best: float, my_best: float) -> Color:
	if not (mode == "race" or lap_valid):
		return UIStyle.FOG
	var fastest: bool = t <= session_best and (pb < 0.0 or t <= pb or mode == "race")
	if mode == "time_trial":
		fastest = pb < 0.0 or t <= pb
	if fastest:
		return UIStyle.PURPLE
	if t <= my_best:
		return UIStyle.GREEN
	return UIStyle.YELLOW


## The first sector/minisector of a race also covers the run from the grid,
## so it never counts as a best.
func _standing_start(e: Entrant, first: bool) -> bool:
	return first and e.lap == 0 and mode == "race"


func _complete_sector(e: Entrant, k: int) -> void:
	var t := race_time - e.sector_start
	e.sector_start = race_time
	e.sector = (k + 1) % 3
	if t < 3.0:
		return
	var counts := not _standing_start(e, k == 0)
	if not e.is_player:
		if counts:
			session_sectors[k] = minf(session_sectors[k], t)
		return
	var pb: float = save.get_best_sector(lap_key, k)
	var colour := UIStyle.YELLOW
	if counts:
		colour = _rate(t, pb, session_sectors[k], _my_session_sectors[k])
		if colour != UIStyle.FOG:
			_my_session_sectors[k] = minf(_my_session_sectors[k], t)
			session_sectors[k] = minf(session_sectors[k], t)
			save.submit_sector(lap_key, k, t)
	hud.show_sector(k, t, (t - pb) if pb > 0.0 else 0.0, colour)
	if k == _lap_sectors.size():
		_lap_sectors.append(int(round(t * 1000.0)))


## Minisector lines are equal slices of the lap; the last one is the finish
## line, completed in _complete_lap.
func _update_minis(e: Entrant) -> void:
	var n := track.size()
	if e.mini < MINIS - 1 and _crossed(e, n * (e.mini + 1) / MINIS):
		_complete_mini(e, e.mini)
		return
	# A reset that jumped the car forward: skip the minisectors it missed.
	var cur: int = clampi(e.idx * MINIS / n, 0, MINIS - 1)
	var ahead := posmod(cur - e.mini, MINIS)
	if ahead >= 2 and ahead < MINIS / 2:
		if e.is_player:
			for m in range(e.mini, cur):
				hud.show_mini(m, -1.0, 0.0, UIStyle.FOG)
		if not e.finished:
			for m in range(ahead):
				e.marks.append(race_time)
		e.mini = cur
		e.mini_start = race_time


func _complete_mini(e: Entrant, m: int) -> void:
	if not e.finished:
		e.marks.append(race_time)        # a timing line (gaps on the tower)
	var t := race_time - e.mini_start
	e.mini_start = race_time
	e.mini = (m + 1) % MINIS
	if t < 0.3:
		return
	var counts := not _standing_start(e, m == 0)
	if not e.is_player:
		if counts:
			session_minis[m] = minf(session_minis[m], t)
		return
	if ev_type == "checkpoint" and (m + 1) % (MINIS / CP_PER_LAP) == 0 and state == State.RACING and not e.finished:
		_checkpoint_gate()
	var pb: float = save.get_best_mini(lap_key, m)
	var colour := UIStyle.YELLOW
	if counts:
		colour = _rate(t, pb, session_minis[m], _my_session_minis[m])
		if colour != UIStyle.FOG:
			_my_session_minis[m] = minf(_my_session_minis[m], t)
			session_minis[m] = minf(session_minis[m], t)
			if save.submit_mini(lap_key, m, t) and mode == "time_trial":
				hud.set_ideal(save.ideal_lap(lap_key, MINIS))
	hud.show_mini(m, t, (t - pb) if pb > 0.0 else 0.0, colour)


func _complete_lap(e: Entrant) -> void:
	if e.sector == 2:
		_complete_sector(e, 2)
	e.sector = 0
	e.sector_start = race_time
	if e.mini == MINIS - 1:
		_complete_mini(e, MINIS - 1)
	e.mini = 0
	e.mini_start = race_time
	var lap_time := race_time - e.lap_start
	e.lap_start = race_time
	if e.position == 1 and not e.finished:
		e.laps_led += 1
	e.lap_log.append([lap_time, e.compound, e.pitted_lap])
	e.pitted_lap = false
	e.lap += 1
	e.last_lap = lap_time
	if e.best_lap < 0.0 or lap_time < e.best_lap:
		e.best_lap = lap_time
	if mode == "race" and e.lap >= total_laps:
		e.finished = true
		e.finish_time = race_time
	if (ev_type == "time_trial" or ev_type == "rally") and e.is_player and e.lap >= total_laps:
		e.finished = true
		e.finish_time = race_time
	if e.finished and (net == null or Net.is_host()):
		_update_positions()              # (the order at the flag, before anyone's told)
	replay.on_lap(e, lap_time)
	engineer.on_lap(e, lap_time)
	if ev_type == "eliminator" and e.lap > _elim_lap and e.lap < total_laps and not e.eliminated:
		_elim_lap = e.lap
		# (Quick races can knock out more than one a lap, so a big grid is
		# down to the last few by the final lap. With friends the host
		# decides, and tells everyone.)
		if net == null or Net.is_host():
			for k in int(event.get("elim_per_lap", _elim_per_lap)):
				_eliminate_last()
	if e.is_player and not e.eliminated:
		_player_lap(lap_time)
		if e.finished:
			_player_finished()


func _player_lap(lap_time: float) -> void:
	var ms := int(round(lap_time * 1000.0))
	if mode == "race" or lap_valid:
		var prev_best: int = save.get_best_lap(lap_key)
		var is_best: bool = save.submit_lap(lap_key, ms)
		if is_best and mode == "time_trial" and _ghost_rec.size() > 14 * 7:
			_my_best_ghost = _ghost_rec.duplicate()
			if challenge.is_empty():
				_ghost_play = _my_best_ghost      # (racing a friend's ghost: theirs stays)
			_save_ghost_data(_my_best_ghost)
		_post_lap(ms, is_best)
		if not challenge.is_empty() and mode == "time_trial" and lap_valid:
			var theirs := float(challenge.get("lap_ms", 0)) / 1000.0
			var who := String(challenge.get("name", "your friend"))
			if theirs > 0.0:
				get_tree().create_timer(2.2).timeout.connect(func():
					if lap_time < theirs:
						hud.show_banner("You beat %s's lap by %.3f s!" % [who, theirs - lap_time], UIStyle.GREEN, 4.0)
					else:
						hud.show_banner("%.3f s off %s's lap" % [lap_time - theirs, who], UIStyle.YELLOW, 3.0))
		if is_best:
			var msg := "New best lap  " + Hud.fmt_time(lap_time)
			if prev_best >= 0:
				msg += "   -%.3f" % ((prev_best - ms) / 1000.0)
			hud.show_banner(msg, UIStyle.PURPLE)
		elif prev_best >= 0:
			hud.show_banner("Lap %d  %s   +%.3f" % [player.lap, Hud.fmt_time(lap_time), (ms - prev_best) / 1000.0], UIStyle.PAPER)
	else:
		hud.show_banner("Lap %d  %s   invalid (track limits)" % [player.lap, Hud.fmt_time(lap_time)], UIStyle.RED)
	lap_valid_last = mode == "race" or lap_valid
	_last_lap_rec = _ghost_rec
	lap_valid = true
	_ghost_rec = PackedFloat32Array()
	_lap_sectors = []
	if mode == "race" and player.lap == total_laps - 1:
		hud.show_center("Final lap")
		get_tree().create_timer(1.5).timeout.connect(func(): hud.show_center(""))


## A lap for the online leaderboard (scripts/world_board.gd): every lap you
## drive, and the ghost with a new best in a time trial. Only clean
## time-trial laps rank (no slipstream, no traffic, a flying start).
func _post_lap(ms: int, is_best: bool) -> void:
	var board := get_node_or_null("/root/Board")
	if board == null or not board.sharing() or autopilot != null or DisplayServer.get_name() == "headless":
		return
	if (MyTracks.is_mine(track_id) and not MyTracks.is_shared(track_id)) or ev_type == "lesson":
		return          # (tracks you drew aren't on the world leaderboard unless shared, nor school runs)
	var ranked: bool = mode == "time_trial" and lap_valid and net == null and ev_type in ["", "time_trial"]
	var lap := {"track": track_id, "car": car_id, "lap_ms": ms, "ranked": ranked,
		"mode": (ev_type if ev_type != "" else mode) + ("_online" if net != null else ""),
		"weather": ("wet" if weekend != null and weekend.wetness > 0.3 else "dry"),
		"assists": {"tc": bool(save.get_setting("traction_control")), "abs": bool(save.get_setting("abs")),
			"brake": String(save.get_setting("brake_assist")), "steer": String(save.get_setting("steer_assist")),
			"auto_accel": bool(save.get_setting("auto_accelerate")), "controls": String(save.get_setting("control_mode"))},
		"setup": save.my_setup(car_id)}
	if _lap_sectors.size() == 3:
		lap["sectors"] = _lap_sectors.duplicate()
	board.post_lap(lap, _my_best_ghost if ranked and is_best else PackedFloat32Array(), GHOST_HZ)
	if not bool(save.get_setting("online_notice_seen")):
		save.set_setting("online_notice_seen", true)
		get_tree().create_timer(3.5).timeout.connect(_online_notice)
	if ranked and is_best:
		_rank_wanted = true
		if not board.posted.is_connected(_on_lap_posted):
			board.posted.connect(_on_lap_posted)


## A new best is on the leaderboard: where it puts you.
func _on_lap_posted(_kept: int) -> void:
	if not _rank_wanted:
		return
	_rank_wanted = false
	var board := get_node_or_null("/root/Board")
	# (A method, not a lambda: if you've left the race before the answer
	# comes, it finds nobody and is dropped.)
	board.rank(track_id, car_id, _show_world_rank)


func _show_world_rank(r: Variant) -> void:
	if r is Dictionary and not (r as Dictionary).is_empty() and is_instance_valid(hud):
		hud.show_banner("World P%d of %d" % [int(r["rank"]), int(r["total"])], UIStyle.PURPLE, 4.0)


func _online_notice() -> void:
	if is_instance_valid(hud):
		hud.show_banner("Your laps go to the world leaderboard (name and times only). Off in Settings.", UIStyle.PAPER, 5.0)


func _player_finished() -> void:
	state = State.FINISHED
	if autopilot == null:
		# Hand the car to the AI for the cool-down lap (taken back on a restart).
		autopilot = AIDriver.new()
		autopilot.speed_cap = 30.0
		_cooldown_pilot = true
	if ev_type == "time_trial" or ev_type == "rally":
		hud.show_center("")
	elif ev_type == "checkpoint":
		hud.show_center("Time's up")
		hud.set_clock(-1.0)
	else:
		hud.show_center("P%d" % player.position)
	# (Waits while paused, and doesn't fire into a race restarted meanwhile.)
	# With a time penalty still to add, until it has run out: anyone who
	# crosses the line within it finishes ahead, before points and rewards
	# are settled on the place you really finished in.
	var session := _session
	var wait := maxf(2.5, float(player.pen_pending) + 0.5)
	get_tree().create_timer(wait, false).timeout.connect(func():
		if session == _session:
			_show_results())


func _show_results() -> void:
	if _results_shown or not player.finished:
		return
	_results_shown = true
	hud.show_center("")
	if ev_type != "time_trial" and ev_type != "checkpoint" and ev_type != "rally" and ev_type != "lesson":
		if net == null or Net.is_host():
			_update_positions()
		save.record_race(track_id, car_id, player.position, entrants.size())
	var rows := result_rows()
	var fastest: Entrant = _fastest_lap()
	if ev_type != "time_trial" and ev_type != "checkpoint" and ev_type != "lesson" and ev_type != "rally":
		_count_feats(fastest == player)
	var rank := _award_rank(fastest == player)
	var watch := func(): watch_replay(false)
	var reward := _settle_rewards()
	last_reward = reward
	var live := live_results if mode == "race" else Callable()
	if ev_type == "champ_round":
		# Points are in: no retries, on to the standings.
		hud.show_results(rows, func(): _quit_to_menu(), func(): _quit_to_menu(), "Standings", rank, watch, reward, live)
	elif net == null:
		hud.show_results(rows, func(): _restart(), func(): _quit_to_menu(), "Try again" if not event.is_empty() else "Race again", rank, watch, reward, live)
		if mode == "time_trial" and ev_type == "":
			_add_share_button()
	elif Net.is_host():
		var pr := party_result()
		if pr.get("party", "") == "series" and not pr["final"]:
			hud.show_results(rows, func(): net.next_round(pr["totals"]), func(): _quit_to_menu(), "Next race (%d of %d)" % [int(pr["round"]) + 2, int(pr["rounds"])], rank, watch, pr, live, func(): net.back_to_lobby())
		elif pr.get("party", "") == "series":
			hud.show_results(rows, func(): net.back_to_lobby(), func(): _quit_to_menu(), "Back to the lobby", rank, watch, pr, live)
		else:
			hud.show_results(rows, func(): net.rematch(), func(): _quit_to_menu(), "Rematch", rank, watch, pr, live, func(): net.back_to_lobby())
	else:
		# Friends can't start it, but they can ask for one.
		var pr := party_result()
		if pr.get("party", "") == "series":
			hud.show_results(rows, Callable(), func(): _quit_to_menu(), "", rank, watch, pr, live)
		else:
			hud.show_results(rows, func(): Net.chat(Net.CHAT.find("Rematch?")), func(): _quit_to_menu(), "Ask for a rematch", rank, watch, pr, live, Callable(), true)
	if net != null and hud.replay_button != null:
		hud.replay_button.disabled = true      # until every car is home (see _physics_process)
	_add_watch_buttons()


func _fastest_lap() -> Entrant:
	var fastest: Entrant = null
	for e in entrants:
		if e.best_lap > 0.0 and (fastest == null or e.best_lap < fastest.best_lap):
			fastest = e
	return fastest


## The classification as it stands (cars still racing show where they are).
func result_rows() -> Array:
	var rows: Array = []
	var ordered := entrants.duplicate()
	ordered.sort_custom(_by_position)
	var winner: Entrant = ordered[0]
	var fastest := _fastest_lap()
	for i in ordered.size():
		var e: Entrant = ordered[i]
		var gap := ""
		if e.dnf:
			gap = "DNF"
		elif e.eliminated:
			gap = "Out, lap %d" % (e.lap + 1)
		elif e == winner:
			gap = Hud.fmt_time(e.finish_time + e.pen_pending) if e.finished else "Lap %d/%d" % [mini(e.lap + 1, total_laps), total_laps]
		elif e.finished and winner.finished:
			gap = "+%.3f" % ((e.finish_time + e.pen_pending) - (winner.finish_time + winner.pen_pending))
		else:
			var laps_down: int = winner.lap - e.lap if winner.finished else 0
			gap = ("+%d lap%s" % [laps_down, "" if laps_down == 1 else "s"]) if laps_down >= 1 else ("Lap %d/%d" % [mini(e.lap + 1, total_laps), total_laps])
		if e.pen_pending > 0.0 and not e.dnf:
			gap += "  (+%ds)" % int(round(e.pen_pending))
		rows.append({"pos": i + 1, "name": e.name, "team": e.team, "gap": gap,
			"best": Hud.fmt_time(e.best_lap) if e.best_lap > 0.0 else "-", "player": e.is_player,
			"color": e.car.spec["color"], "fastest": e == fastest})
	return rows


## Race stats for every driver (the results screen's second tab).
func stats_rows() -> Array:
	var rows: Array = []
	var ordered := entrants.duplicate()
	ordered.sort_custom(_by_position)
	var fastest := _fastest_lap()
	for i in ordered.size():
		var e: Entrant = ordered[i]
		var status := ""
		if e.dnf:
			status = "DNF"
		elif e.eliminated:
			status = "OUT"
		rows.append({"pos": i + 1, "name": e.name, "team": e.team, "color": e.car.spec["color"], "player": e.is_player,
			"status": status, "reason": e.dnf_reason, "grid": e.grid, "best": Hud.fmt_time(e.best_lap) if e.best_lap > 0.0 else "-",
			"best_fast": e == fastest, "top": e.top_speed, "stints": e.stints.duplicate(), "stops": e.stops,
			"pen": e.pen_total, "led": e.laps_led, "laps": e.lap_log.duplicate(true)})
	return rows


func live_results() -> Dictionary:
	if net == null or Net.is_host():
		_update_positions()
	return {"rows": result_rows(), "stats": stats_rows()}


## Credits (and career stars) for this finish, once per race.
var _rewarded := false

func _settle_rewards() -> Dictionary:
	if net != null or _rewarded or player == null:
		return {}
	_rewarded = true
	if event.is_empty():
		return {}
	if ev_type == "champ_round":
		var order: Array = []
		var ordered := entrants.duplicate()
		ordered.sort_custom(_by_position)
		var fastest := -1
		var fl := INF
		for e in ordered:
			order.append(maxi(e.driver, 0) if not e.is_player else 0)
			if e.best_lap > 0.0 and e.best_lap < fl:
				fl = e.best_lap
				fastest = 0 if e.is_player else e.driver
		var reached := Career.reached(save)
		var out := Championship.record_round(save, order, fastest)
		return {"champ": out, "event": event, "position": player.position, "promoted": _promotion(reached)}
	if ev_type == "checkpoint":
		return _checkpoint_reward()
	if not event.has("id") or String(event["id"]) == "":
		return {}
	var stars := 0
	if ev_type == "time_trial" or ev_type == "rally":
		stars = Career.stars_for_lap(player.best_lap, tt_targets)
	else:
		stars = Career.stars_for_position(ev_type, player.position)
	var prev: int = save.career_stars(String(event["id"]))
	var reached := Career.reached(save)
	var had: Array = Career.rewards_unlocked(save)
	var fresh: int = save.set_career_stars(String(event["id"]), stars)
	var now: Array = Career.rewards_unlocked(save)
	var rewards: Array = []
	for r in Career.REWARDS:
		if now.has(String(r[1])) and not had.has(String(r[1])):
			rewards.append(String(r[2]))
	return {"event": event, "stars": stars, "prev": prev, "new": fresh,
		"targets": tt_targets, "best": player.best_lap, "position": player.position,
		"rival": _rival_result(), "rewards": rewards, "promoted": _promotion(reached)}


## The series you've just been promoted to ("" if none): stars won now
## took you up the ladder from `reached`.
func _promotion(reached: int) -> String:
	var now := Career.reached(save)
	if now <= reached:
		return ""
	save.set_setting("career_series", now)
	return String(Career.SERIES[now]["name"])


# ------------------------------------------------------------ checkpoint run

## The clock and the gates for a new run. Each stretch is allowed what the
## car takes at its limit (the speed profile) times a margin for the
## difficulty; the margin shrinks a little with every gate, so in the end
## the clock always wins.
func _checkpoint_setup() -> void:
	var prof := track.speed_profile(car.spec)
	var n := track.size()
	cp_seg = PackedFloat32Array()
	cp_seg.resize(CP_PER_LAP)
	for g in CP_PER_LAP:
		var a := n * g / CP_PER_LAP
		var b := n * (g + 1) / CP_PER_LAP
		var t := 0.0
		for i in range(a, b):
			t += Track.SPACING / maxf(prof[i], 8.0)
		cp_seg[g] = t
	# Scaled to a real lap at the car's limits (the gold time trial lap: the
	# profile alone leaves out accelerating and braking).
	var total := 0.0
	for g in CP_PER_LAP:
		total += cp_seg[g]
	var lap := track.lap_estimate(car.spec)
	for g in CP_PER_LAP:
		cp_seg[g] *= lap / maxf(total, 1.0)
	cp_gates = 0
	_cp_distance = -1.0
	# The first stretch includes the standing start (about 3 s lost).
	cp_left = cp_seg[0] * _cp_margin(0) + 6.0
	hud.set_clock(cp_left)
	if _cp_gates_node == null:
		_cp_gates_node = _build_gates()
		add_child(_cp_gates_node)


func _cp_margin(k: int) -> float:
	var base := {"easy": 1.25, "medium": 1.15, "hard": 1.08}.get(_difficulty, 1.15) as float
	return base * pow(0.987, k)


func _checkpoint_gate() -> void:
	cp_gates += 1
	var g := cp_gates % CP_PER_LAP
	var add := cp_seg[g] * _cp_margin(cp_gates)
	cp_left += add
	hud.set_clock(cp_left, add)
	engineer.buzz(40)


func _checkpoint_over() -> void:
	if player.finished:
		return
	_cp_distance = checkpoint_distance()
	player.finished = true
	player.finish_time = race_time
	_player_finished()


## How far the run got (m): whole laps, then the way round this one (once
## the clock has run out, where it ran out).
func checkpoint_distance() -> float:
	if _cp_distance >= 0.0:
		return _cp_distance
	return player.lap * track.total_length + track.cum[player.idx]


func _checkpoint_reward() -> Dictionary:
	var d := checkpoint_distance()
	var prev: float = save.checkpoint_best(lap_key)
	var fresh: bool = save.submit_checkpoint(lap_key, d)
	var out := {"checkpoint": true, "distance": d, "best": maxf(prev, d), "prev": prev, "new_best": fresh,
		"gates": cp_gates, "laps": d / track.total_length}
	# Daily challenge: stars by how many laps the run lasted.
	if event.has("id") and String(event["id"]) != "":
		var stars := Career.stars_for_checkpoint(d / track.total_length)
		out["stars"] = stars
		out["prev_stars"] = save.career_stars(String(event["id"]))
		out["new_stars"] = save.set_career_stars(String(event["id"]), stars)
	return out


## Gates over the road at each checkpoint: two posts and a lit beam.
func _build_gates() -> Node3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := track.size()
	for g in CP_PER_LAP:
		var i := n * (g + 1) / CP_PER_LAP % n
		var p: Vector3 = track.points[i]
		var r: Vector3 = track.rights[i]
		var w := track.road_half + Track.KERB_W + 0.6
		var basis := Basis.looking_at(-track.tangents[i], Vector3.UP)
		for side in [-1.0, 1.0]:
			MeshKit.box(st, Vector3(0.35, 5.2, 0.35), p + r * w * side + Vector3.UP * 2.6, Color(0.1, 0.1, 0.12), basis.get_euler() * (180.0 / PI))
		MeshKit.box(st, Vector3(w * 2.0 + 0.35, 0.6, 0.3), p + Vector3.UP * 5.0, Color(1.0, 0.45, 0.05), basis.get_euler() * (180.0 / PI))
	var mesh := MeshKit.finish(st)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.emission_enabled = true
	m.emission = Color(1.0, 0.45, 0.05)
	m.emission_energy_multiplier = 0.6
	mesh.surface_set_material(0, m)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var holder := Node3D.new()
	holder.add_child(mi)
	return holder


## Career races: this series' rival, {} otherwise (quick races, the daily
## challenge, time trials, the championship).
func rival_info() -> Dictionary:
	if event.is_empty() or ev_type in ["time_trial", "checkpoint", "season", "champ_round"]:
		return {}
	var id := String(event.get("id", ""))
	if id == "" or id.begins_with("daily"):
		return {}
	var si := int(event.get("series", -1))
	if si < 0 or si >= Career.SERIES.size():
		return {}
	return Career.RIVALS.get(String(Career.SERIES[si]["id"]), {})


func _tag(c: Node3D, text: String, col: Color) -> void:
	var tag := Label3D.new()
	tag.text = text
	tag.font = UIStyle.font("bold", true)
	tag.font_size = 56
	tag.pixel_size = 0.012
	tag.outline_size = 14
	tag.modulate = col
	tag.outline_modulate = Color(0, 0, 0, 0.7)
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.no_depth_test = true
	tag.position = Vector3(0, 1.9, 0)
	tag.visibility_range_end = 120.0
	c.add_child(tag)


## The rival's result against yours, kept as a head-to-head record.
func _rival_result() -> Dictionary:
	var rv := rival_info()
	if rv.is_empty():
		return {}
	var them: Entrant = null
	for e in entrants:
		if e.rival:
			them = e
	if them == null:
		return {}
	var beat: bool = player.position < them.position
	var sid := String(Career.SERIES[int(event["series"])]["id"])
	if not save.data.has("rivals"):
		save.data["rivals"] = {}
	var rec: Dictionary = save.data["rivals"].get(sid, {"won": 0, "lost": 0})
	rec[("won" if beat else "lost")] = int(rec.get("won" if beat else "lost", 0)) + 1
	save.data["rivals"][sid] = rec
	save.save()
	return {"name": rv["name"], "beat": beat, "won": int(rec["won"]), "lost": int(rec["lost"]), "their_pos": them.position}


## Eliminator: the last car still running is out.
func _eliminate_last() -> void:
	_update_positions()
	var left := 0
	var last: Entrant = null
	for e in entrants:
		if e.eliminated:
			continue
		left += 1
		if last == null or e.position > last.position:
			last = e
	if last == null or left <= 1:
		return
	last.eliminated = true
	last.finished = true
	last.finish_time = race_time
	last.car.set_ghost(true)
	last.car.visible = false
	last.car.controls_enabled = false
	last.car.freeze = true
	_update_positions()
	if net != null and Net.is_host():
		net.send_elim(last)
	if last.is_player:
		hud.show_banner("You're out!  P%d" % last.position, UIStyle.RED)
		_player_finished()
	else:
		hud.show_banner("%s is out" % last.name, UIStyle.RED, 2.5)


## With friends, on the other phones: the host has knocked this car out.
func apply_elimination(slot: int) -> void:
	for e in entrants:
		if e.slot != slot or e.eliminated:
			continue
		e.eliminated = true
		e.finished = true
		e.finish_time = race_time
		e.car.set_ghost(true)
		e.car.visible = false
		e.car.controls_enabled = false
		if e.is_player:
			e.car.freeze = true
			hud.show_banner("You're out!  P%d" % e.position, UIStyle.RED)
			_player_finished()
		else:
			hud.show_banner("%s is out" % e.name, UIStyle.RED, 2.5)


## Party modes with friends, at the flag: the teams' points, or the series
## standings after this race (worked out the same on every phone, from the
## finishing order and the points so far in the start message).
func party_result() -> Dictionary:
	# (By the positions on the tower: the host's, the same on every phone.)
	var ordered := entrants.duplicate()
	ordered.sort_custom(func(a, b): return a.position < b.position)
	if party == "teams":
		var pts := [0, 0]
		var best := [99, 99]
		for i in ordered.size():
			var e: Entrant = ordered[i]
			if e.squad < 0 or e.dnf:
				continue
			if i < POINTS.size():
				pts[e.squad] += POINTS[i]
			best[e.squad] = mini(best[e.squad], i + 1)
		var win := 0 if pts[0] > pts[1] or (pts[0] == pts[1] and best[0] < best[1]) else 1
		return {"party": "teams", "points": pts, "winner": win, "mine": player.squad}
	if party.begins_with("series"):
		var s: Dictionary = _net_cfg.get("series", {})
		var before: Dictionary = s.get("points", {})
		var totals := {}
		for k in before:
			totals[str(k)] = before[k]
		var names := {}
		var gained := {}
		for i in ordered.size():
			var e: Entrant = ordered[i]
			if e.net_id <= 0:
				continue
			var key := str(e.net_id)
			names[key] = e.name
			var p: int = POINTS[i] if i < POINTS.size() and not e.dnf else 0
			gained[key] = p
			totals[key] = int(totals.get(key, 0)) + p
		var table: Array = []
		for key in names:
			table.append([String(names[key]), int(totals[key]), int(gained[key]), key == str(player.net_id)])
		table.sort_custom(func(a, b): return a[1] > b[1])
		var rnd := int(s.get("round", 0))
		var rounds := int(s.get("rounds", 3))
		return {"party": "series", "round": rnd, "rounds": rounds, "table": table, "totals": totals,
			"final": rnd + 1 >= rounds, "next_track": String((s.get("tracks", []) as Array)[rnd + 1]) if rnd + 1 < (s.get("tracks", []) as Array).size() else ""}
	return {}


## Rank points for this finish (races only, once per race).
func _award_rank(fastest_lap: bool) -> Dictionary:
	if mode != "race" or _ranked or player == null or not player.finished:
		return {}
	_ranked = true
	var humans := 0
	for e in entrants:
		if e.is_player or e.net_id > 0:
			humans += 1
	var award := Ranks.race_points(player.position, entrants.size(), _difficulty, total_laps, fastest_lap, humans > 1)
	var before := int(save.data.get("rank_points", 0))
	var after: int = save.add_rank_points(int(award["total"]))
	if Net.is_online():
		Net.set_meta("my_rp", after)
	return {"award": award, "before": before, "after": after}


# ------------------------------------------------------------ race order

func _by_position(a: Entrant, b: Entrant) -> bool:
	# Knocked out (eliminator): behind everyone still in, the last out ahead.
	if a.eliminated != b.eliminated:
		return b.eliminated
	if a.eliminated:
		return a.finish_time > b.finish_time
	# Retired: behind everyone still running, the furthest first.
	if a.dnf != b.dnf:
		return b.dnf
	if a.dnf:
		return a.progress > b.progress
	# Finished cars by finishing time (plus penalties not served), then
	# everyone else by distance covered.
	if a.finished and b.finished:
		return a.finish_time + a.pen_pending < b.finish_time + b.pen_pending
	if a.finished != b.finished:
		return a.finished
	return a.progress > b.progress


func _update_positions() -> void:
	var ordered := entrants.duplicate()
	ordered.sort_custom(_by_position)
	for i in range(ordered.size()):
		(ordered[i] as Entrant).position = i + 1
	# Overtakes (achievements): places gained on the track, not in the pits.
	if player != null and mode == "race":
		if state == State.RACING and race_time > 4.0 and player.pit_phase == 0 and _pos_prev > 0 and player.position < _pos_prev:
			_overtakes += _pos_prev - player.position
		_pos_prev = player.position


var _overtakes := 0
var _pos_prev := 0
var _hurt := false                 # your car was damaged this race


## What this race counts towards the achievements (scripts/achievements.gd).
func _count_feats(fastest_mine: bool) -> void:
	var A := Achievements
	A.bump(save, "overtakes", _overtakes)
	_overtakes = 0
	var pole: bool = weekend != null and weekend.quali_done and player.grid == 1
	if pole:
		A.bump(save, "poles")
	if fastest_mine and entrants.size() > 1:
		A.bump(save, "fastest_laps")
	if car.hull != null:
		A.bump(save, "boat_races")
	if net != null:
		A.bump(save, "friends_races")
	if MyTracks.is_mine(track_id):
		A.bump(save, "my_track_races")
	if player.position == 1 and entrants.size() > 1 and not player.dnf:
		if pole and fastest_mine and player.laps_led >= total_laps:
			A.bump(save, "grand_slams")
		if player.grid == entrants.size() and entrants.size() >= 12:
			A.bump(save, "back_wins")
		if weekend != null and weekend.wetness > 0.5:
			A.bump(save, "wet_wins")
		if player.pen_total <= 0.0 and not _hurt:
			A.bump(save, "clean_wins")
		if player.stops > 0:
			A.bump(save, "pit_wins")
		if String(car.spec.get("body", "")) == "kart":
			A.bump(save, "kart_wins")
	var fresh := A.check(save)
	if not fresh.is_empty():
		get_tree().create_timer(1.5).timeout.connect(func(): A.toast(self, fresh))


## Simple racecraft: when a slower car is just ahead on a similar line, pull
## out to pass if faster, otherwise hold back to its speed. Slow or stopped
## cars (crashed, spun) are obstacles to drive around, never cars to queue behind.
## Racecraft for every AI-driven car, 30 times a second:
##  - keeps a gap it could always stop in behind the car ahead in its path;
##  - overtakes only into free space (no car alongside or about to be);
##  - never steers into a car that is alongside;
##  - off the start, holds its grid column until the field has spread out.
const CAR_LEN := 5.4
const SIDE_CLEAR := 2.95          # centre-to-centre lateral spacing when alongside
const FOLLOW_DECEL := 7.0         # m/s^2: braking assumed when keeping a safe gap

func _traffic() -> void:
	if entrants.size() < 2 or state == State.GRID:
		return
	var L := track.total_length
	var n := track.size()
	var lim := maxf(track.road_half - 1.2, 0.5)
	for e in entrants:
		var drv: AIDriver = e.ai
		if drv == null and e.is_player:
			drv = autopilot
		if drv == null or e.pit_phase > 0 or e.eliminated or e.dnf:
			continue
		var my_s: float = track.cum[e.idx]
		var my_lat := track.lateral(e.car.global_position, e.idx)
		var v := e.car.forward_speed()
		var line_here: float = track.line_offset[(e.idx + 6) % n]
		var lead: Entrant = null
		var blue: Entrant = null
		var lead_gap := 999.0
		var lead_lat := 0.0
		var beside: Array[float] = []        # lateral positions of cars alongside
		var hold_gap := 999.0                # the car just ahead, anywhere across the track
		var hold_v := 0.0
		for o in entrants:
			if o == e or o.ghost > 0.0 or o.eliminated or o.pit_phase > 0 or not o.car.visible:
				continue
			var gap := fposmod(track.cum[o.idx] - my_s + L * 0.5, L) - L * 0.5
			# Blue flags: a car lapping us, close behind: move over and let it by.
			if gap < 0.0 and gap > -45.0 and float(o.progress) - float(e.progress) > L * 0.5 and not e.finished:
				blue = o
			# Mirrors: a faster car coming up behind counts as alongside sooner.
			var mirror := CAR_LEN * 1.4 + maxf(o.car.forward_speed() - v, 0.0) * 0.8
			if gap < -mirror or gap > 80.0:
				continue
			if gap > 0.5 and gap < hold_gap and not o.finished and absf(o.car.forward_speed()) > 12.0:
				hold_gap = gap
				hold_v = o.car.forward_speed()
			var o_lat := track.lateral(o.car.global_position, o.idx)
			var dlat := o_lat - my_lat
			# Ahead and in our path (even if only partly): the car to follow.
			if gap > 0.5 and absf(dlat) < 2.6 and gap < lead_gap:
				lead = o
				lead_gap = gap
				lead_lat = o_lat
			# Overlapping lengthwise: keep lateral clearance from it.
			if gap < CAR_LEN * 1.4 and absf(dlat) < SIDE_CLEAR + 1.6:
				beside.append(o_lat)

		var cap := 999.0
		var target := line_here + drv.lane_offset    # by default: keep the current lane
		var returning := true
		if lead != null:
			var o_v := lead.car.forward_speed()
			var room := lead_gap - CAR_LEN
			# Safe following (Gipps): slow enough to stop behind them even if
			# they brake as hard as we can, allowing a reaction delay.
			cap = sqrt(o_v * o_v + 2.0 * FOLLOW_DECEL * maxf(room, 0.0)) - FOLLOW_DECEL * 0.35
			if room < 1.0:
				cap = minf(cap, o_v - 2.0)
			# Faster than them, or they're slow: look for a way past (not by
			# swapping sides mid-corner: a move starts on the way in, or
			# waits for the exit).
			var bend := maxf(absf(track.curv[e.idx]), absf(track.curv[(e.idx + 12) % n]))
			var mid_corner := bend > 1.0 / 220.0 and absf(drv.lane_offset) < 0.8
			# (Under yellow flags or the VSC: no overtaking, except past a crawling car.)
			var flags: bool = control != null and control.no_passing(e.idx) and o_v > 15.0
			if lead_gap < 45.0 and (v > o_v + 0.5 or o_v < 15.0) and not mid_corner and not flags:
				var room_right := track.road_half - lead_lat
				var room_left := track.road_half + lead_lat
				var sides := [1.0, -1.0] if room_right > room_left else [-1.0, 1.0]
				for side in sides:
					var want: float = clampf(lead_lat + side * 3.1, -lim, lim)
					if absf(want - lead_lat) < 2.6:
						continue                   # not enough road on that side
					if _lane_free(want, beside):
						target = want
						returning = false
						break
		elif e.lap == 0 and e.progress < 280.0 and drv.lane_offset != 0.0:
			# Opening run: stay in the grid column, merge gently.
			target = line_here + move_toward(drv.lane_offset, 0.0, 0.02)
			returning = false
		if returning and lead == null:
			target = line_here                         # back to the racing line
		if blue != null:
			# Off the line to the side away from the faster car, easing off a touch.
			var b_lat := track.lateral(blue.car.global_position, blue.idx)
			var away := -signf(b_lat - my_lat) if absf(b_lat - my_lat) > 0.3 else -signf(line_here + 0.01)
			target = clampf(line_here + away * 3.2, -lim, lim)
			cap = minf(cap, maxf(v * 0.97, 15.0))
		# Never steer into a car alongside: keep SIDE_CLEAR from each.
		for b in beside:
			if absf(target - b) < SIDE_CLEAR:
				var away := signf(my_lat - b)
				if away == 0.0:
					away = 1.0
				target = b + away * SIDE_CLEAR
		target = clampf(target, -lim, lim)
		if control != null and not e.finished:
			cap = minf(cap, control.ai_cap(e))
			# VSC / Safety Car: hold position. Never past the car ahead, on
			# whichever side it is (so not past you either).
			if control.sc.out:
				# The Safety Car is the car to follow when it's the next one up.
				var sg := fposmod(control.sc.s_pos() - my_s, L)
				if sg > 0.5 and sg < hold_gap:
					hold_gap = sg
					hold_v = control.sc.speed()
			if hold_gap < 900.0 and control.hold_positions():
				cap = minf(cap, sqrt(hold_v * hold_v + 2.0 * FOLLOW_DECEL * maxf(hold_gap - CAR_LEN - 6.0, 0.0)) - FOLLOW_DECEL * 0.35)
		drv.speed_cap = maxf(cap, 4.0)
		var want_offset := target - line_here
		drv.lane_offset = move_toward(drv.lane_offset, want_offset, 0.09)


func _lane_free(lat: float, beside: Array[float]) -> bool:
	for b in beside:
		if absf(lat - b) < SIDE_CLEAR:
			return false
	return true


# ------------------------------------------------------------ HUD

func _update_hud() -> void:
	var lap_time := race_time - player.lap_start if state != State.GRID else 0.0
	var best_ms: int = save.get_best_lap(lap_key)
	var shown_lap := mini(player.lap + 1, total_laps) if mode == "race" else player.lap + 1
	if state != State.QUALI:
		hud.update_timing(shown_lap, lap_time, player.last_lap,
			best_ms / 1000.0 if best_ms >= 0 else -1.0, lap_valid or mode == "race")
	if weekend != null and mode == "race":
		hud.set_tyres(player.compound, player.wear, player.pit_req, player.next_compound, player.pit_phase > 0, bool(player.get_meta("limiter", false)))
	hud.update_engine(car.gear, car.rpm, float(car.spec["upshift_rpm"]), float(car.spec["redline"]),
		float(car.spec["idle_rpm"]), car.speed_kmh())
	hud.set_tow(car.tow)
	if CarSpecs.has_drs(car.spec) and not track.drs_zones.is_empty():
		hud.set_drs(3 if car.drs_open else (2 if player.drs_armed else 1))
	else:
		hud.set_drs(0)
	if _tick % 9 == 0:
		var dots: Array = []
		for e in entrants:
			dots.append([e.car.global_position, e.car.spec["color"], e.is_player])
		hud.update_map(dots)
		if control != null:
			hud.minimap.set_flags(control.yellow)
	if mode == "race" and _tick % 12 == 0:
		hud.update_tower(player.position, entrants.size(), tower_rows())


## Everyone in race order, for the timing tower: interval to the car ahead
## and gap to the leader (from the timing lines: steady, like real timing),
## tyres, and what's going on (in the pits, penalties, retired).
func tower_rows() -> Array:
	var ordered := entrants.duplicate()
	ordered.sort_custom(func(a, b): return a.position < b.position if a.position != b.position else _by_position(a, b))
	var fastest: Entrant = null
	for e in ordered:
		if e.best_lap > 0.0 and (fastest == null or e.best_lap < fastest.best_lap):
			fastest = e
	var rows: Array = []
	var leader: Entrant = ordered[0] if not ordered.is_empty() else null
	for i in ordered.size():
		var e: Entrant = ordered[i]
		var status := ""
		if e.dnf:
			status = "DNF"
		elif e.eliminated:
			status = "OUT"
		elif e.pit_phase > 0:
			status = "PIT"
		elif e.finished:
			status = "FIN"
		elif e == fastest and e.lap >= 2:
			status = "FL"
		var iv := "Leader" if i == 0 else gap_text(ordered[i - 1], e)
		var ld := ("Lap %d" % mini(e.lap + 1, total_laps)) if i == 0 else gap_text(leader, e)
		if e.dnf or e.eliminated:
			iv = ""
			ld = ""
		rows.append({"pos": i + 1, "name": e.name, "color": e.car.spec["color"], "player": e.is_player,
			"compound": e.compound if weekend != null else "", "int": iv, "ldr": ld, "status": status,
			"pen": e.pen_pending, "stops": e.stops})
	return rows


## Seconds from car a (ahead) to car b, from when each crossed the last
## timing line b has crossed (24 a lap). < 0: b is that many laps down.
func timing_gap(a: Entrant, b: Entrant) -> float:
	if a.finished and b.finished and not a.dnf and not b.dnf:
		return (b.finish_time + b.pen_pending) - (a.finish_time + a.pen_pending)
	var kb := b.marks.size() - 1
	if kb >= 0 and a.marks.size() > kb:
		var down := (a.marks.size() - 1 - kb) / MINIS
		if down >= 1:
			return -float(down)
		return maxf(b.marks[kb] - a.marks[kb], 0.0)
	return maxf(a.progress - b.progress, 0.0) / maxf(b.car.forward_speed(), 15.0)


func gap_text(a: Entrant, b: Entrant) -> String:
	var g := timing_gap(a, b)
	if g < 0.0:
		return "+%d LAP%s" % [int(-g), "" if g > -1.5 else "S"]
	return "+%.1f" % g if g < 100.0 else "+%d" % int(g)


# ------------------------------------------------------------ ghost car

func _ghost_path() -> String:
	return GhostShare.ghost_path(lap_key)


func _load_ghost() -> void:
	if not challenge.is_empty():
		_ghost_play = challenge["samples"]
		return
	if FileAccess.file_exists(_ghost_path()):
		var f := FileAccess.open(_ghost_path(), FileAccess.READ)
		var v: Variant = f.get_var()
		if v is PackedFloat32Array:
			_ghost_play = v


func _save_ghost() -> void:
	_save_ghost_data(_ghost_play)


func _save_ghost_data(d: PackedFloat32Array) -> void:
	DirAccess.make_dir_recursive_absolute("user://ghosts")
	var f := FileAccess.open(_ghost_path(), FileAccess.WRITE)
	if f != null:
		f.store_var(d)


## Your saved best lap here (the ghost file), for sharing.
func best_ghost() -> PackedFloat32Array:
	if _my_best_ghost.size() > 14 * 7:
		return _my_best_ghost
	if FileAccess.file_exists(_ghost_path()):
		var f := FileAccess.open(_ghost_path(), FileAccess.READ)
		var v: Variant = f.get_var()
		if v is PackedFloat32Array:
			return v
	return PackedFloat32Array()


func _add_share_button() -> void:
	var b: Button = hud.add_results_button("Share lap")
	if b == null:
		return
	b.pressed.connect(func():
		b.disabled = true
		b.text = "Sending..."
		share_lap(func(ok: bool, res: Variant):
			if not is_instance_valid(b):
				return
			if ok:
				var code := String(res)
				DisplayServer.clipboard_set(code)
				b.text = "Code %s" % code
				hud.show_banner("Code %s copied: a friend types it in Time trial to race your lap" % code, UIStyle.PURPLE, 6.0)
				var text := "Beat my %s lap at %s in Apex Circuit! Quick race, Time trial, type ghost code %s" % [UIStyle.fmt_time(float(save.get_best_lap(lap_key)) / 1000.0), track.track_name, code]
				if OS.has_feature("mobile"):
					OS.shell_open("https://wa.me/?text=" + text.uri_encode())
			else:
				b.disabled = false
				b.text = "Share lap"
				hud.show_banner(String(res), UIStyle.YELLOW, 4.0)))


## Time trial: send your best lap here to a friend as a code.
func share_lap(on_done: Callable) -> void:
	var gs := GhostShare.new()
	add_child(gs)
	gs.done.connect(func(ok, res):
		on_done.call(ok, res)
		gs.queue_free())
	gs.share_best(save, track_id, car_id, GHOST_HZ, best_ghost())


## The pause menu's "Share my best lap" (a time trial never ends on its own,
## so this is where you share from mid-session).
func share_from_pause() -> void:
	hud.show_banner("Sending your best lap...", UIStyle.PURPLE, 3.0)
	share_lap(func(ok: bool, res: Variant):
		if not ok:
			hud.show_banner(String(res), UIStyle.YELLOW, 4.0)
			return
		var code := String(res)
		DisplayServer.clipboard_set(code)
		hud.show_banner("Ghost code %s copied: a friend types it in Quick race, Time trial" % code, UIStyle.PURPLE, 8.0)
		if OS.has_feature("mobile"):
			OS.shell_open("https://wa.me/?text=" + GhostShare.invite_text(save, track.track_name, save.get_best_lap(lap_key), code).uri_encode()))


func ghost_ready() -> bool:
	return ghost_car != null and _ghost_play.size() > 14 * 7


func _make_ghost_car() -> void:
	ghost_car = RaceCar.new()
	if not challenge.is_empty():
		# Your friend's car, in their paint.
		ghost_car.setup(CarSpecs.apply_paint(CarSpecs.get_spec(car_id, int(challenge.get("team", 0)) if CarSpecs.has_teams(car_id) else 0), challenge.get("paint", {})))
	else:
		ghost_car.setup(CarSpecs.get_spec(car_id, int(save.get_setting("team")) if CarSpecs.has_teams(car_id) else 0))
	ghost_car.freeze = true
	ghost_car.collision_layer = 0
	ghost_car.collision_mask = 0
	add_child(ghost_car)
	ghost_car.set_physics_process(false)
	ghost_car.collision_layer = 0
	ghost_car.collision_mask = 0
	for g in ghost_car.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		gi.transparency = 0.62
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The ideal lap for this track and car: the AI at full pace on the racing
## line (tests/make_ideal_laps.gd). Shown as a purple ghost each lap from
## the line, with your time against it (setting "Ghost car: the ideal lap").
func _load_ideal() -> void:
	var path := "res://data/ideal/%s__%s.bin" % [track.track_id, car_id]
	if not FileAccess.file_exists(path):
		return
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	var v: Variant = f.get_var()
	if not (v is Dictionary) or not (v as Dictionary).has("xf"):
		return
	_ideal = v["xf"]
	_ideal_hz = float(v.get("hz", GHOST_HZ))
	ideal_time = float(v.get("time", -1.0))
	# How far into the lap each sample is, for the time against it.
	var count := _ideal.size() / 7
	_ideal_dist.resize(count)
	var hint := 0
	var prev := 0.0
	var L := track.total_length
	for k in count:
		var p := Vector3(_ideal[k * 7], _ideal[k * 7 + 1], _ideal[k * 7 + 2])
		hint = track.track_index(p, hint) if k > 0 else track.nearest_index(p, -1)
		var d: float = track.cum[hint]
		if k < 20 and d > L * 0.5:
			d -= L                             # (just before the line at the start)
		if k > count - 20 and d < L * 0.5:
			d += L                             # (just past it at the end)
		prev = maxf(prev, d)
		_ideal_dist[k] = prev


func _update_ideal() -> void:
	var show := bool(save.get_setting("ideal_ghost")) and state == State.RACING and not player.finished and replay != null and not replay.playing
	if show and _ideal.is_empty() and ideal_time == -1.0:
		ideal_time = -2.0                      # (looked once)
		_load_ideal()
	if not show or _ideal.size() < 14 * 7:
		if ideal_car != null:
			ideal_car.visible = false
		hud.set_ideal_delta(NAN, ideal_time)
		return
	if ideal_car == null:
		ideal_car = _ghost_body(Color(0.62, 0.3, 1.0), 0.55)
	var lap_t := race_time - player.lap_start
	var t := lap_t * _ideal_hz
	var count := _ideal.size() / 7
	var i := int(t)
	if i + 1 >= count:
		ideal_car.visible = false
	else:
		var f := t - i
		var a := i * 7
		var b := a + 7
		var p := Vector3(_ideal[a], _ideal[a + 1], _ideal[a + 2]).lerp(Vector3(_ideal[b], _ideal[b + 1], _ideal[b + 2]), f)
		var qa := Quaternion(_ideal[a + 3], _ideal[a + 4], _ideal[a + 5], _ideal[a + 6])
		var qb := Quaternion(_ideal[b + 3], _ideal[b + 4], _ideal[b + 5], _ideal[b + 6])
		ideal_car.global_transform = Transform3D(Basis(qa.slerp(qb, f)), p)
		ideal_car.visible = p.distance_to(car.global_position) > 2.5
	# Your time against it, at the point you've reached.
	var d: float = track.cum[player.idx]
	if lap_t < 6.0 and d > track.total_length * 0.5:
		d -= track.total_length
	var k := clampi(_ideal_dist.bsearch(d), 1, count - 1)
	var d0 := _ideal_dist[k - 1]
	var d1 := _ideal_dist[k]
	var tg := (float(k - 1) + clampf((d - d0) / maxf(d1 - d0, 0.01), 0.0, 1.0)) / _ideal_hz
	hud.set_ideal_delta(lap_t - tg if lap_t > 1.0 else NAN, ideal_time)


## A see-through copy of your car for a ghost.
func _ghost_body(color: Color, transparency: float) -> RaceCar:
	var spec := CarSpecs.get_spec(car_id, int(save.get_setting("team")) if CarSpecs.has_teams(car_id) else 0)
	spec["color"] = color
	var g := RaceCar.new()
	g.setup(spec)
	g.freeze = true
	add_child(g)
	g.set_physics_process(false)
	g.collision_layer = 0
	g.collision_mask = 0
	for m in g.find_children("*", "GeometryInstance3D", true, false):
		var gi := m as GeometryInstance3D
		gi.transparency = transparency
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


## Records this lap and replays the best one, in step with the lap clock.
func _update_ghost() -> void:
	if state != State.RACING:
		return
	var t := (race_time - player.lap_start) * GHOST_HZ
	# Record.
	while _ghost_rec.size() / 7 <= int(t):
		var xf := car.global_transform
		var q := xf.basis.get_rotation_quaternion()
		_ghost_rec.append_array([xf.origin.x, xf.origin.y, xf.origin.z, q.x, q.y, q.z, q.w])
	if mode != "time_trial":
		return
	# Replay.
	var show := bool(save.get_setting("ghost")) and _ghost_play.size() > 14 * 7
	if not show:
		if ghost_car != null:
			ghost_car.visible = false
		return
	if ghost_car == null:
		_make_ghost_car()
	# The ghost keeps lapping: past the end of its lap it goes round again
	# (until you cross the line and it starts the lap beside you).
	var count := _ghost_play.size() / 7
	if t >= count - 1:
		t = fmod(t, float(count - 1))
	var i := int(t)
	var f := t - i
	var a := i * 7
	var b := a + 7
	var p := Vector3(_ghost_play[a], _ghost_play[a + 1], _ghost_play[a + 2]).lerp(
		Vector3(_ghost_play[b], _ghost_play[b + 1], _ghost_play[b + 2]), f)
	var qa := Quaternion(_ghost_play[a + 3], _ghost_play[a + 4], _ghost_play[a + 5], _ghost_play[a + 6])
	var qb := Quaternion(_ghost_play[b + 3], _ghost_play[b + 4], _ghost_play[b + 5], _ghost_play[b + 6])
	ghost_car.global_transform = Transform3D(Basis(qa.slerp(qb, f)), p)
	# Fade it out when it's right on top of you.
	ghost_car.visible = p.distance_to(car.global_position) > 2.5

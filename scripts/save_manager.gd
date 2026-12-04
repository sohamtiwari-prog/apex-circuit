extends Node
## Persistent player profile.
##
## Progress must never be lost, so every save is:
##   1. written to a temporary file,
##   2. read back and verified,
##   3. the previous good save is copied to a backup,
##   4. the temporary file is renamed over the real save.
## On load, a corrupt or missing save falls back to the backup.

const SAVE_DIR := "user://save"
const SAVE_PATH := SAVE_DIR + "/profile.json"
const BACKUP_PATH := SAVE_DIR + "/profile.bak.json"
const TMP_PATH := SAVE_DIR + "/profile.tmp.json"
const SCHEMA_VERSION := 9
## Other drivers on this phone wait here (<id>.json, and <id>_ghosts/ for
## their best-lap ghosts) while someone else drives.
const DRIVERS_DIR := SAVE_DIR + "/drivers"
const GHOSTS_DIR := "user://ghosts"
const BACKUP_PREFIX := "APEX1:"

signal saved

var data: Dictionary = {}
## The career/championship event about to be raced (not saved): the race
## scene reads it, and clears it when you leave.
var pending_event: Dictionary = {}
## A friend's lap to race (scripts/ghost_share.gd), for the next time trial
## only (not kept in the save file).
var challenge: Dictionary = {}


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	data = _load()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		save()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_go_back()


## Android's Back button / gesture (project setting quit_on_go_back is off,
## so it no longer closes the game from anywhere, mid-race included): the
## screen's own back if it has one (a race pauses; the lobby leaves the
## game properly), otherwise to the main menu; on the main menu it quits.
func _go_back() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.has_method("go_back"):
		scene.go_back()
	elif scene.scene_file_path.ends_with("hub.tscn"):
		save()
		get_tree().quit()
	else:
		get_tree().change_scene_to_file("res://scenes/hub.tscn")


func default_profile() -> Dictionary:
	# Always a deep copy: the literal below is built from constants, and the
	# loader merges saved data into the result, so it must never be shared.
	return _DEFAULTS.duplicate(true)


const _DEFAULTS := {
	"schema": SCHEMA_VERSION,
	"settings": {
		"control_mode": "tilt",       # "tilt", "drag" or "buttons"
		"auto_accelerate": false,
		"invert_tilt": false,
		"tilt_sensitivity": 1.0,
		"camera": 0,
		"traction_control": true,
		"abs": true,
		"brake_assist": "full",       # "off", "moderate" or "full"
		"steer_assist": "full",
		"racing_line": false,
		"ghost": true,
		"time_of_day": "auto",      # "auto" (the track's own), "day", "sunset" or "night"
		"player_name": "",          # multiplayer
		"last_ip": "",
		"server_url": "",
		"graphics": "high",         # "high" or "saver"
		"car": "gp26",
		"team": 0,
		"track": "silvermoor",
		"land_car": "",             # (the car to go back to from the powerboats)
		"land_track": "",
		"mode": "race",             # "race" or "time_trial"
		"race_type": "race",        # quick race: race, eliminator, duel, overtake, checkpoint
		"laps": 3,
		"opponents": 19,
		"difficulty": "medium",     # easy, medium, hard
		"garage_car": "gp26",       # the car on the home screen
		"paint_car": "",            # the car in the paint shop
		"career_series": 0,
		"career_car": {},           # series id -> the car you last raced in it
		"qualifying": false,        # quick race: qualifying session first
		"tyres": "medium",          # quick race: starting compound
		"weather": "dry",           # dry, wet, changing
		"vibration": true,          # phone buzzes on contact, kerbs, grass
		"speed_blur": true,         # the edges of the picture streak at speed
		"engineer": true,           # race engineer radio messages
		"race_control": true,       # flags, penalties, VSC, retirements (scripts/race_control.gd)
		"pit_mode": "manual",       # manual: you drive the pit lane; auto: the car drives itself
		"ideal_ghost": false,       # the ideal-lap ghost car (races and time trial)
		"look": "dark",             # menus: "light", "dark" or "auto" (match the phone)
		"web_tuned": false,         # (iPhone browser: battery saver set once, on the first visit)
		"home_tip_seen": false,     # (iPhone browser: the Add to Home Screen tip was dismissed)
		"share_laps": true,         # your laps go up to the online leaderboard (scripts/world_board.gd)
		"online_id": "",            # (this phone's random id on the leaderboard)
		"online_notice_seen": false,
	},
	"best_laps": {},                  # "track|car" -> milliseconds
	"best_sectors": {},               # "track|car" -> [ms, ms, ms], best of each sector
	"best_minis": {},                 # "track|car" -> [ms x 24], best of each minisector
	"rank_points": 0,                 # driver ranking (scripts/ranks.gd); only ever goes up
	"ranked_races": 0,
	"stats": {
		"laps": 0,
		"distance_m": 0.0,
		"races": 0,
		"wins": 0,
		"podiums": 0,
	},
	"best_finish": {},               # "track|car" -> best race position
	"career": {},                    # event id -> best stars (0..3)
	"school": {},                    # driving school lesson id -> best medal (1 bronze .. 3 gold)
	"career_open": 0,                # the highest career series kept open whatever the stars (Career.reached)
	"championship": {},              # the season in progress (scripts/championship.gd)
	"trophies": [],                  # finished seasons: {series, position, year}
	"checkpoint_best": {},           # "track|car" -> metres, the furthest checkpoint run
	"paint": {},                     # car id -> your own paint (CarSpecs.apply_paint)
	"setup": {},                     # car id -> your setup (CarSpecs.apply_setup)
	"rivals": {},                    # series id -> {"won": n, "lost": n} against its rival
	"my_tracks": [],                 # tracks you drew (scripts/my_tracks.gd)
	# Who's driving: made on the first visit (scripts/driver_screen.gd).
	"driver": {"id": "", "created": false, "name": "", "number": 26, "helmet": "ffd200", "helmet2": "000000"},
}


# ---------------------------------------------------------------- settings

func get_setting(key: String) -> Variant:
	return data["settings"].get(key, default_profile()["settings"].get(key))


func set_setting(key: String, value: Variant) -> void:
	data["settings"][key] = value
	save()


# ---------------------------------------------------------------- laps

func lap_key(track_id: String, car_id: String) -> String:
	return track_id + "|" + car_id


## Best lap in milliseconds, or -1 if none recorded.
func get_best_lap(track_id: String) -> int:
	if data["best_laps"].has(track_id):
		return int(data["best_laps"][track_id])
	return -1


## Records a completed valid lap. Returns true if it is a new best.
func submit_lap(track_id: String, ms: int) -> bool:
	data["stats"]["laps"] = int(data["stats"]["laps"]) + 1
	var best := get_best_lap(track_id)
	var is_best := best < 0 or ms < best
	if is_best:
		data["best_laps"][track_id] = ms
	save()
	return is_best


## Adds rank points from a race; saves. Returns the new total.
func add_rank_points(points: int) -> int:
	data["rank_points"] = int(data.get("rank_points", 0)) + maxi(points, 0)
	data["ranked_races"] = int(data.get("ranked_races", 0)) + 1
	save()
	return int(data["rank_points"])


func record_race(track_id: String, car_id: String, position: int, field: int) -> void:
	var st: Dictionary = data["stats"]
	st["races"] = int(st["races"]) + 1
	if position == 1:
		st["wins"] = int(st["wins"]) + 1
	if position <= 3:
		st["podiums"] = int(st["podiums"]) + 1
	var key := lap_key(track_id, car_id)
	var best := int(data["best_finish"].get(key, 99))
	if position < best:
		data["best_finish"][key] = position
	save()


func add_distance(meters: float) -> void:
	data["stats"]["distance_m"] = float(data["stats"]["distance_m"]) + meters


# ---------------------------------------------------------------- io

func save() -> void:
	if data.is_empty():
		return
	var text := JSON.stringify(data, "\t")
	if text.contains("nan") or text.contains("inf"):
		# (A stray NaN or infinity anywhere would make the whole file
		# unreadable JSON, and every later save would be refused.)
		_finite(data)
		text = JSON.stringify(data, "\t")
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if f == null:
		push_error("Save: cannot open temp file (%s)" % FileAccess.get_open_error())
		return
	f.store_string(text)
	f.flush()
	f.close()
	if _read(TMP_PATH) == null:
		push_error("Save: verification failed, keeping previous save")
		return
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.copy_absolute(SAVE_PATH, BACKUP_PATH)
	if DirAccess.rename_absolute(TMP_PATH, SAVE_PATH) != OK:
		# Some platforms refuse to rename over an existing file.
		DirAccess.remove_absolute(SAVE_PATH)
		DirAccess.rename_absolute(TMP_PATH, SAVE_PATH)
	saved.emit()


## Replaces any NaN or infinite number in v (in place) with 0.
static func _finite(v: Variant) -> void:
	if v is Dictionary:
		for k in v:
			var x: Variant = v[k]
			if x is float and not is_finite(x):
				v[k] = 0.0
			elif x is Dictionary or x is Array:
				_finite(x)
	elif v is Array:
		for i in (v as Array).size():
			var x: Variant = v[i]
			if x is float and not is_finite(x):
				v[i] = 0.0
			elif x is Dictionary or x is Array:
				_finite(x)


func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	return parsed


func _load() -> Dictionary:
	var loaded: Variant = _read(SAVE_PATH)
	if loaded == null:
		loaded = _read(BACKUP_PATH)
	var profile := default_profile()
	if loaded != null:
		_merge(profile, loaded)
	_migrate(profile)
	return profile


## Upgrades saves from older versions in place.
func _migrate(profile: Dictionary) -> void:
	# v1 stored best laps per track only (all set with the Vanta GT).
	var laps: Dictionary = profile["best_laps"]
	for key in laps.keys():
		if not String(key).contains("|"):
			var new_key := lap_key(String(key), "vanta_gt")
			if not laps.has(new_key):
				laps[new_key] = laps[key]
			laps.erase(key)
	# Assists were on/off before they had levels: on -> full.
	var st: Dictionary = profile["settings"]
	for key in ["brake_assist", "steer_assist"]:
		if typeof(st.get(key)) == TYPE_BOOL:
			st[key] = "full" if st[key] else "off"
	# The night garage became the menus' own look: saves that just matched
	# the phone move to it once (a look picked on purpose stays).
	if not bool(st.get("look_dark_default", false)):
		st["look_dark_default"] = true
		if String(st.get("look", "auto")) == "auto":
			st["look"] = "dark"
	# v6: no money and no upgrades: every car is open to everyone.
	for key in ["credits", "owned_cars", "upgrades", "upgrade_jobs", "upgrade_refund"]:
		profile.erase(key)
	if int(profile.get("schema", 1)) < 5 and String(profile["settings"].get("time_of_day", "")) == "day":
		profile["settings"]["time_of_day"] = "auto"      # so the night races are at night
	# v3: tracks got real elevation and start on the real timing line, so
	# sector splits and ghost laps from before no longer line up.
	if int(profile.get("schema", 1)) < 3:
		profile["best_sectors"] = {}
		profile["best_minis"] = {}
		var dir := DirAccess.open("user://ghosts")
		if dir != null:
			for f in dir.get_files():
				dir.remove(f)
	# v7: drivers. A save with progress in it already belongs to someone.
	var d: Dictionary = profile["driver"]
	if String(d.get("id", "")) == "":
		d["id"] = new_driver_id()
	if not bool(d.get("created", false)):
		var used: bool = int(profile.get("ranked_races", 0)) > 0 or not (profile["career"] as Dictionary).is_empty() \
			or not (profile["best_laps"] as Dictionary).is_empty() or String(st.get("player_name", "")) != ""
		if used:
			d["created"] = true
			d["name"] = String(st.get("player_name", "")) if String(st.get("player_name", "")) != "" else "Driver"
	# v8: Grand Prix only. Cars that have gone are the GP car; a season in
	# a class that has gone is over (its trophies stay in the cabinet).
	for key in ["car", "garage_car", "paint_car"]:
		if String(st.get(key, "")) != "" and not CarSpecs.is_known(String(st.get(key, ""))):
			st[key] = "gp26"
	var cs: Dictionary = profile.get("championship", {})
	if cs.has("class") and Championship.class_info(String(cs["class"]))["id"] != String(cs["class"]):
		profile["championship"] = {}
	# v9: the career is a ladder, karts to Grand Prix, opened by promotion.
	# A driver from before it was already racing Grand Prix: they keep it
	# (and everything below it), and carry on in it.
	var schema := int(profile.get("schema", 1))
	if schema < 9:
		var gp := Career.series_index("gp")
		var raced: bool = bool(d.get("created", false)) or not (profile["career"] as Dictionary).is_empty() \
			or not (profile["best_laps"] as Dictionary).is_empty()
		profile["career_open"] = gp if raced else 0
		st["career_series"] = gp if raced else 0
	st["career_series"] = clampi(int(st.get("career_series", 0)), 0, Career.SERIES.size() - 1)
	profile["schema"] = SCHEMA_VERSION


# ---------------------------------------------------------------- cars

## A car's spec (every car races as it comes).
## Your car: its spec, in your own paint if you've made one for it.
func car_spec(car_id: String, team := 0) -> Dictionary:
	if CarSpecs.is_boat(car_id):
		return CarSpecs.apply_paint(CarSpecs.get_spec(car_id, team), my_paint(car_id))
	return CarSpecs.apply_setup(CarSpecs.apply_paint(CarSpecs.get_spec(car_id, team), my_paint(car_id)), my_setup(car_id))


## Your setup for a car (CarSpecs.apply_setup), {} for the car's own.
func my_setup(car_id: String) -> Dictionary:
	return data.get("setup", {}).get(car_id, {})


func set_setup(car_id: String, st: Dictionary) -> void:
	if not data.has("setup"):
		data["setup"] = {}
	data["setup"][car_id] = st
	save()


## Your paint for a car (scripts/paint_shop.gd), {} if none.
func my_paint(car_id: String) -> Dictionary:
	return data.get("paint", {}).get(car_id, {})


func set_paint(car_id: String, p: Dictionary) -> void:
	if not data.has("paint"):
		data["paint"] = {}
	data["paint"][car_id] = p
	save()


# ---------------------------------------------------------------- career

## Checkpoint run: the furthest you've gone (metres) on this track in this
## car; submit returns true for a new best.
func checkpoint_best(key: String) -> float:
	return float(data.get("checkpoint_best", {}).get(key, 0.0))


func submit_checkpoint(key: String, metres: float) -> bool:
	if not data.has("checkpoint_best"):
		data["checkpoint_best"] = {}
	if metres <= checkpoint_best(key):
		return false
	data["checkpoint_best"][key] = metres
	save()
	return true


func career_stars(event_id: String) -> int:
	return int(data["career"].get(event_id, 0))


## Records an event result; returns how many stars are new.
func set_career_stars(event_id: String, stars: int) -> int:
	var old := career_stars(event_id)
	if stars > old:
		data["career"][event_id] = stars
		save()
		return stars - old
	return 0


## Personal best time (s) for sector k (0..2), or -1.
func get_best_sector(key: String, k: int) -> float:
	var arr: Array = data["best_sectors"].get(key, [-1, -1, -1])
	return float(arr[k]) / 1000.0 if int(arr[k]) > 0 else -1.0


## Records a sector time; returns true if it's a new personal best.
func submit_sector(key: String, k: int, seconds: float) -> bool:
	if not data["best_sectors"].has(key):
		data["best_sectors"][key] = [-1, -1, -1]
	var arr: Array = data["best_sectors"][key]
	var ms := int(round(seconds * 1000.0))
	if int(arr[k]) <= 0 or ms < int(arr[k]):
		arr[k] = ms
		return true
	return false


## Personal best time (s) for minisector m, or -1.
func get_best_mini(key: String, m: int) -> float:
	var arr: Array = data["best_minis"].get(key, [])
	if m >= arr.size():
		return -1.0
	return float(arr[m]) / 1000.0 if int(arr[m]) > 0 else -1.0


## Records a minisector time; returns true if it's a new personal best.
func submit_mini(key: String, m: int, seconds: float) -> bool:
	if not data["best_minis"].has(key):
		data["best_minis"][key] = []
	var arr: Array = data["best_minis"][key]
	while arr.size() <= m:
		arr.append(-1)
	var ms := int(round(seconds * 1000.0))
	if int(arr[m]) <= 0 or ms < int(arr[m]):
		arr[m] = ms
		return true
	return false


## Ideal lap: the sum of your best minisectors (-1 until every one is set).
func ideal_lap(key: String, count: int) -> float:
	var arr: Array = data["best_minis"].get(key, [])
	if arr.size() < count:
		return -1.0
	var total := 0
	for i in count:
		if int(arr[i]) <= 0:
			return -1.0
		total += int(arr[i])
	return total / 1000.0


## Strength of an assist setting: 0 off, 0.5 moderate, 1 full.
func assist_level(key: String) -> float:
	var v: Variant = get_setting(key)
	if typeof(v) == TYPE_BOOL:
		return 1.0 if v else 0.0
	match String(v):
		"full":
			return 1.0
		"moderate":
			return 0.5
	return 0.0


# ---------------------------------------------------------------- drivers

static func new_driver_id() -> String:
	var chars := "abcdefghjkmnpqrstuvwxyz23456789"
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var id := ""
	for i in 8:
		id += chars[rng.randi_range(0, chars.length() - 1)]
	return id


func driver() -> Dictionary:
	return data["driver"]


## Name, number and helmet (and the multiplayer name goes with the name).
func set_driver(name: String, number: int, helmet: String, helmet2: String) -> void:
	var d := driver()
	d["name"] = name.strip_edges().substr(0, 16)
	d["number"] = clampi(number, 1, 99)
	d["helmet"] = helmet.trim_prefix("#")
	d["helmet2"] = helmet2.trim_prefix("#")
	d["created"] = true
	data["settings"]["player_name"] = d["name"]
	save()


## Everyone who drives on this phone: you first, then the others by name.
## Each: id, name, number, helmet, helmet2, rp, active.
func drivers() -> Array:
	var me := driver()
	var out: Array = [{"id": me["id"], "name": me["name"], "number": me["number"], "helmet": me["helmet"],
		"helmet2": me["helmet2"], "rp": int(data.get("rank_points", 0)), "active": true}]
	var dir := DirAccess.open(DRIVERS_DIR)
	if dir == null:
		return out
	var rest: Array = []
	for f in dir.get_files():
		if not f.ends_with(".json"):
			continue
		var p: Variant = _read(DRIVERS_DIR + "/" + f)
		if p == null or not (p as Dictionary).has("driver"):
			continue
		var d: Dictionary = p["driver"]
		rest.append({"id": String(d.get("id", f.get_basename())), "name": String(d.get("name", "Driver")),
			"number": int(d.get("number", 26)), "helmet": String(d.get("helmet", "ffd200")),
			"helmet2": String(d.get("helmet2", "000000")), "rp": int(p.get("rank_points", 0)), "active": false})
	rest.sort_custom(func(a, b): return String(a["name"]).naturalnocasecmp_to(String(b["name"])) < 0)
	return out + rest


## Puts the current driver aside (their save and their ghost laps).
## (A seat nobody has sat in yet, a driver never created, is just cleared.)
func _park() -> void:
	if not bool(driver().get("created", false)):
		if DirAccess.dir_exists_absolute(GHOSTS_DIR):
			_remove_dir(GHOSTS_DIR)
		return
	save()
	DirAccess.make_dir_recursive_absolute(DRIVERS_DIR)
	var id := String(driver()["id"])
	DirAccess.copy_absolute(SAVE_PATH, DRIVERS_DIR + "/%s.json" % id)
	var gd := DRIVERS_DIR + "/%s_ghosts" % id
	if DirAccess.dir_exists_absolute(gd):
		_remove_dir(gd)
	if DirAccess.dir_exists_absolute(GHOSTS_DIR):
		DirAccess.rename_absolute(GHOSTS_DIR, gd)


## A clean seat: a new driver to create (driver_screen.gd asks who).
func new_driver() -> void:
	_park()
	data = default_profile()
	data["driver"]["id"] = new_driver_id()
	save()


func switch_driver(id: String) -> bool:
	if id == String(driver()["id"]):
		return true
	var path := DRIVERS_DIR + "/%s.json" % id
	var p: Variant = _read(path)
	if p == null:
		return false
	_park()
	var profile := default_profile()
	_merge(profile, p)
	_migrate(profile)
	data = profile
	DirAccess.remove_absolute(path)
	var gd := DRIVERS_DIR + "/%s_ghosts" % id
	if DirAccess.dir_exists_absolute(gd):
		DirAccess.rename_absolute(gd, GHOSTS_DIR)
	save()
	return true


## Removes a driver waiting on this phone (never the one driving).
func delete_driver(id: String) -> void:
	if id == String(driver()["id"]):
		return
	DirAccess.remove_absolute(DRIVERS_DIR + "/%s.json" % id)
	var gd := DRIVERS_DIR + "/%s_ghosts" % id
	if DirAccess.dir_exists_absolute(gd):
		_remove_dir(gd)


func _remove_dir(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)
	DirAccess.remove_absolute(path)


## All your progress as one line of text: paste it into a chat to
## yourself, a note, an email. Restore it on any phone or browser.
## (Best-lap ghosts stay behind: they're big, and you set them again.)
func backup_code() -> String:
	save()
	var raw := JSON.stringify(data).to_utf8_buffer()
	var packed := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	return BACKUP_PREFIX + str(raw.size()) + ":" + Marshalls.raw_to_base64(packed)


## Reads a backup code. {} if it isn't one (or is damaged).
static func read_backup(code: String) -> Dictionary:
	var c := code.strip_edges().replace("\n", "").replace(" ", "")
	if not c.begins_with(BACKUP_PREFIX):
		return {}
	var rest := c.substr(BACKUP_PREFIX.length())
	var size := int(rest.get_slice(":", 0))
	if size <= 0 or size > 4 * 1024 * 1024:
		return {}
	var packed := Marshalls.base64_to_raw(rest.get_slice(":", 1))
	if packed.is_empty():
		return {}
	var raw := packed.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	if raw.size() != size:
		return {}
	var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not (parsed as Dictionary).has("settings"):
		return {}
	return parsed


## Restores a backup as a driver on this phone and puts them in the seat:
## the driver who was driving waits in the list, nothing is overwritten.
## (The same driver restored again replaces their earlier copy.) Returns
## "" or what's wrong.
func restore_backup(code: String) -> String:
	var p := read_backup(code)
	if p.is_empty():
		return "That isn't a whole backup code. Copy all of it, from APEX1: to the end."
	var id := String((p.get("driver", {}) as Dictionary).get("id", ""))
	if id == String(driver()["id"]):
		# Yourself, restored over yourself.
		var profile := default_profile()
		_merge(profile, p)
		_migrate(profile)
		data = profile
		save()
		return ""
	_park()
	delete_driver(id)
	var profile := default_profile()
	_merge(profile, p)
	_migrate(profile)
	profile["driver"]["created"] = true
	data = profile
	save()
	return ""


## Overlays saved values onto defaults so new fields added in later
## versions get sensible defaults instead of breaking old saves.
func _merge(base: Dictionary, over: Dictionary) -> void:
	for key in over:
		if base.has(key) and typeof(base[key]) == TYPE_DICTIONARY and typeof(over[key]) == TYPE_DICTIONARY:
			_merge(base[key], over[key])
		else:
			base[key] = over[key]

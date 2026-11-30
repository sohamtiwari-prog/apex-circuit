class_name Achievements
extends RefCounted
## Achievements: things you've done, from the profile's totals and a few
## counters the race keeps (stats in save.data["stats"]). Unlocked ones are
## kept in save.data["achievements"] (id -> when); check() finds new ones
## after a race, a lesson, a photo or a saved track, and toast() shows them.
## The Records screen lists them all, with how far you've got.

## [id, title, what to do, stat or test, target]
const LIST := [
	["first_race", "Lights out", "Finish a race", "races", 1],
	["first_win", "First win", "Win a race", "wins", 1],
	["wins_10", "Ten wins", "Win 10 races", "wins", 10],
	["wins_50", "Fifty wins", "Win 50 races", "wins", 50],
	["podiums_25", "Podium regular", "Finish on the podium 25 times", "podiums", 25],
	["laps_100", "Lapping it up", "Drive 100 laps", "laps", 100],
	["laps_1000", "Iron man", "Drive 1,000 laps", "laps", 1000],
	["km_500", "Long haul", "Drive 500 km", "km", 500],
	["km_5000", "Five thousand", "Drive 5,000 km", "km", 5000],
	["overtakes_50", "Making moves", "Overtake 50 cars", "overtakes", 50],
	["overtakes_500", "Overtaker", "Overtake 500 cars", "overtakes", 500],
	["pole", "Pole position", "Top qualifying", "poles", 1],
	["fastest_lap", "Fastest lap", "Set a race's fastest lap", "fastest_laps", 1],
	["grand_slam", "Grand slam", "Pole, win, fastest lap and lead every lap of a race", "grand_slams", 1],
	["from_back", "From the back", "Win from last on the grid, 12 cars or more", "back_wins", 1],
	["wet_win", "Rain master", "Win a race in the wet", "wet_wins", 1],
	["clean_win", "Clean sheet", "Win without a penalty or a scratch on the car", "clean_wins", 1],
	["pit_win", "Strategist", "Win a race with a pit stop", "pit_wins", 1],
	["kart_win", "Kart racer", "Win a race in a kart", "kart_wins", 1],
	["boat_race", "On the water", "Race a powerboat", "boat_races", 1],
	["friends", "Friends race", "Race your friends", "friends_races", 1],
	["promoted", "Moving up", "Get promoted out of karting", "series", 1],
	["gp_driver", "Grand Prix driver", "Reach the Grand Prix series", "series", 4],
	["champion", "Champion", "Win a championship", "titles", 1],
	["stars_45", "Star collector", "Win 45 career stars", "stars", 45],
	["daily", "Daily driver", "Three stars in a daily challenge", "daily_3", 1],
	["school_all", "Graduate", "A medal in every driving school lesson", "school_passed", 8],
	["school_gold", "Top of the class", "Gold in every driving school lesson", "school_gold", 8],
	["architect", "Architect", "Save a track you built", "my_tracks", 1],
	["track_day", "Track day", "Race on a track you built", "my_track_races", 1],
	["globetrotter", "Globetrotter", "Set a lap at every Grand Prix circuit", "gp_tracks", -1],
	["photo", "Photographer", "Save a photo in photo mode", "photos", 1],
]


static func _stats(save: Node) -> Dictionary:
	if not save.data.has("stats") or typeof(save.data["stats"]) != TYPE_DICTIONARY:
		save.data["stats"] = {}
	return save.data["stats"]


## Adds to a counter in the profile's stats.
static func bump(save: Node, key: String, by := 1) -> void:
	var st := _stats(save)
	st[key] = int(st.get(key, 0)) + by


## How far along: the value the target is measured against.
static func progress(save: Node, key: String) -> float:
	var st := _stats(save)
	match key:
		"km":
			return float(st.get("distance_m", 0.0)) / 1000.0
		"series":
			return float(Career.reached(save))
		"titles":
			var n := 0
			for t in save.data.get("trophies", []):
				if int(t.get("position", 9)) == 1:
					n += 1
			return float(n)
		"stars":
			return float(Career.total_stars(save))
		"daily_3":
			var n := 0
			var c: Dictionary = save.data.get("career", {})
			for k in c:
				if String(k).begins_with("daily_") and int(c[k]) >= 3:
					n += 1
			return float(n)
		"school_passed", "school_gold":
			var n := 0
			for l in Lesson.LESSONS:
				var m := Lesson.medal(save, String(l["id"]))
				if m >= (3 if key == "school_gold" else 1):
					n += 1
			return float(n)
		"my_tracks":
			return float((save.data.get("my_tracks", []) as Array).size())
		"gp_tracks":
			var n := 0
			for t in Track.CATALOG:
				if bool(t.get("kart", false)) or t.has("water") or String(t["id"]) == "kestrel_park":
					continue
				var any := false
				for c in CarSpecs.CATALOG:
					if save.get_best_lap(save.lap_key(String(t["id"]), String(c))) > 0:
						any = true
						break
				if any:
					n += 1
			return float(n)
	return float(st.get(key, 0))


## What an achievement asks for (-1 in LIST: every Grand Prix circuit).
static func target(a: Array) -> float:
	if float(a[4]) >= 0.0:
		return float(a[4])
	var n := 0
	for t in Track.CATALOG:
		if not (bool(t.get("kart", false)) or t.has("water") or String(t["id"]) == "kestrel_park"):
			n += 1
	return float(n)


static func unlocked(save: Node) -> Dictionary:
	if not save.data.has("achievements") or typeof(save.data["achievements"]) != TYPE_DICTIONARY:
		save.data["achievements"] = {}
	return save.data["achievements"]


static func count(save: Node) -> int:
	return unlocked(save).size()


## Unlocks whatever has been earned; returns the new ones' titles.
static func check(save: Node) -> Array[String]:
	var got := unlocked(save)
	var fresh: Array[String] = []
	for a in LIST:
		if got.has(a[0]):
			continue
		if progress(save, String(a[3])) >= target(a):
			got[a[0]] = int(Time.get_unix_time_from_system())
			fresh.append(String(a[1]))
	if not fresh.is_empty():
		save.save()
	return fresh


## A banner sliding down at the top of whatever screen this is.
static func toast(at: Node, titles: Array) -> void:
	if titles.is_empty() or at == null or not at.is_inside_tree():
		return
	var layer := CanvasLayer.new()
	layer.layer = 40
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	at.get_tree().root.add_child(layer)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.INK, 0.94), false, UIStyle.APEX, 6))
	p.set_anchors_preset(Control.PRESET_CENTER_TOP)
	p.offset_left = -300
	p.offset_right = 300
	p.offset_top = -120
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	v.add_child(UIStyle.label("Achievement%s unlocked" % ("" if titles.size() == 1 else "s"), 18, UIStyle.APEX, "bold", true))
	v.add_child(UIStyle.label(", ".join(titles), 26, UIStyle.PAPER, "extrabold"))
	var t := layer.create_tween()
	t.tween_property(p, "offset_top", 18.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.tween_interval(3.5)
	t.tween_property(p, "offset_top", -140.0, 0.3)
	t.tween_callback(layer.queue_free)

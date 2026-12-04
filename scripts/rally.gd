class_name Rally
extends RefCounted
## Rally stages: narrow loose-surface roads through the forest, the canyon
## and the snow, one car at a time against the clock, from a standing
## start, one run (scripts/rally_screen.gd lists them).
##
## Each stage is a track like the ones you draw in the builder (a loop of
## control points, its own hills and landscape: scripts/my_tracks.gd), made
## here from a seed: a winding ring, wobbled, with hairpins and fast
## sections, checked like a drawn track. Its road is gravel or snow: the
## car has a fraction of its asphalt grip there (ROAD_GRIP), slides more,
## and throws up dust or spray. Ids are "my_rally_<stage>", so like your own
## tracks they're never on the world leaderboard or in Friends games.

const STAGES := [
	{"id": "forest", "name": "Forest Sprint", "surface": "gravel", "style": "forest", "tod": "day",
		"seed": 11, "a": 520.0, "b": 330.0, "hills": 2, "wobble": 0.22, "jitter": 55.0, "points": 30},
	{"id": "ridge", "name": "Pine Ridge", "surface": "gravel", "style": "forest", "tod": "sunset",
		"seed": 23, "a": 820.0, "b": 480.0, "hills": 3, "wobble": 0.26, "jitter": 70.0, "points": 40},
	{"id": "canyon", "name": "Red Canyon", "surface": "gravel", "style": "desert", "tod": "day",
		"seed": 37, "a": 700.0, "b": 420.0, "hills": 2, "wobble": 0.3, "jitter": 60.0, "points": 36},
	{"id": "lake", "name": "Frozen Lake", "surface": "snow", "style": "forest", "tod": "day",
		"seed": 41, "a": 600.0, "b": 360.0, "hills": 1, "wobble": 0.2, "jitter": 50.0, "points": 32},
	{"id": "glacier", "name": "Glacier Pass", "surface": "snow", "style": "forest", "tod": "sunset",
		"seed": 59, "a": 880.0, "b": 520.0, "hills": 3, "wobble": 0.28, "jitter": 70.0, "points": 42},
	{"id": "midnight", "name": "Midnight Forest", "surface": "gravel", "style": "forest", "tod": "night",
		"seed": 67, "a": 680.0, "b": 400.0, "hills": 2, "wobble": 0.24, "jitter": 60.0, "points": 36},
	{"id": "dunes", "name": "Desert Dunes", "surface": "gravel", "style": "desert", "tod": "sunset",
		"seed": 71, "a": 640.0, "b": 380.0, "hills": 1, "wobble": 0.25, "jitter": 60.0, "points": 34},
	{"id": "coast", "name": "Coastal Run", "surface": "gravel", "style": "park", "tod": "day",
		"seed": 83, "a": 760.0, "b": 450.0, "hills": 2, "wobble": 0.27, "jitter": 65.0, "points": 38},
	{"id": "arctic", "name": "Arctic Night", "surface": "snow", "style": "forest", "tod": "night",
		"seed": 113, "a": 600.0, "b": 360.0, "hills": 1, "wobble": 0.2, "jitter": 50.0, "points": 32},
]
## Share of the car's asphalt grip on each surface.
const ROAD_GRIP := {"asphalt": 1.0, "gravel": 0.72, "snow": 0.52}
const SURFACE_NAMES := {"gravel": "Gravel", "snow": "Snow and ice"}
const CAR := "rally"

static var _cache := {}


static func is_stage(id: String) -> bool:
	return id.begins_with("my_rally_")


static func stage(key: String) -> Dictionary:
	for s in STAGES:
		if String(s["id"]) == key:
			return s
	return {}


static func id_of(key: String) -> String:
	return "my_rally_" + key


## The stage as a track (what MyTracks.get_track hands Track.build).
static func track_of(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var s := stage(id.trim_prefix("my_rally_"))
	if s.is_empty():
		return {}
	var t := {"id": id, "name": String(s["name"]), "style": String(s["style"]), "tod": String(s["tod"]),
		"hills": int(s["hills"]), "width": 0, "seed": int(s["seed"]), "surface": String(s["surface"]),
		"rally": true, "ctrl": _layout(s)}
	_cache[id] = t
	return t


## A winding ring from the stage's seed: an ellipse whose radius wanders
## (two slow waves and a random jog at each point), then rounded off until
## nothing in it is too tight or runs into itself.
static func _layout(s: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(s["seed"])
	var n := int(s["points"])
	var a := float(s["a"])
	var b := float(s["b"])
	var w := float(s["wobble"])
	var f1 := rng.randi_range(2, 4)
	var f2 := rng.randi_range(5, 7)
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var pts: Array = []
	for k in n:
		var ang := TAU * k / n
		var r := 1.0 + w * (0.6 * sin(ang * f1 + p1) + 0.4 * sin(ang * f2 + p2))
		var p := Vector2(cos(ang) * a * r, sin(ang) * b * r)
		var tang := Vector2(-sin(ang) * a, cos(ang) * b).normalized()
		var side := Vector2(-tang.y, tang.x)
		p += side * rng.randf_range(-1.0, 1.0) * float(s["jitter"]) + tang * rng.randf_range(-0.3, 0.3) * float(s["jitter"])
		pts.append(p)
	for _round in 12:
		var bad := MyTracks.problems(pts, 0)
		if bad.is_empty():
			break
		# Pull every point a little towards its neighbours.
		var sm: Array = []
		for k in n:
			var prev: Vector2 = pts[(k - 1 + n) % n]
			var next: Vector2 = pts[(k + 1) % n]
			sm.append((pts[k] as Vector2).lerp((prev + next) * 0.5, 0.35))
		pts = sm
	var out: Array = []
	for p in MyTracks.tidy(pts):
		out.append([int(round(p.x / 2.0) * 2.0), int(round(p.y / 2.0) * 2.0)])
	return out


## The event that runs a stage (save.pending_event).
static func event(key: String) -> Dictionary:
	var s := stage(key)
	return {"id": "rally_" + key, "type": "rally", "track": id_of(key), "car": CAR, "laps": 1,
		"opponents": 0, "skill": 0.93, "cars": [CAR], "series": 0, "series_name": "Rally",
		"title": String(s.get("name", "Stage")), "tod": String(s.get("tod", "day")),
		"return_to": "res://scenes/rally.tscn"}


## Medal (star) times: the stage at the car's limit on its surface.
static func targets(track: Track, spec: Dictionary, grip: float) -> Array:
	var n := track.size()
	var t := track.segment_time(spec, 0, n - 1, 0.0, grip) + 2.0
	var out := []
	for f in Career.TT_FACTORS:
		out.append(snappedf(t * float(f), 0.1))
	return out

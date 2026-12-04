class_name Track
extends Node3D
## A race circuit built procedurally from a centreline.
##
## Tracks come from data files (tracks/<id>.json, imported from real circuit
## outlines by tools/import_circuit.py, with real elevation from
## tools/elevation_from_telemetry.py and a landscape heightmap from
## tools/terrain.py) or from a list of control points.
## The centreline is sampled every SPACING metres; every other system (road
## mesh, walls, lap timing, AI) works off those samples.

const KERB_W := 1.3
const KERB_RISE := 0.035
const LINE_W := 0.3
const SPACING := 2.0
const ROAD_Y := 0.0
const GROUND_Y := -0.08
const GRID := 24.0

## Tracks available in the game, in menu order.
const CATALOG := [
	{"id": "silvermoor", "name": "Silvermoor Circuit", "desc": "Britain · 5.86 km · fast and flowing", "style": "park"},
	{"id": "brianza", "name": "Autodromo di Brianza", "desc": "Italy · 5.77 km · temple of speed", "style": "park"},
	{"id": "ardennes", "name": "Circuit des Ardennes", "desc": "Belgium · 6.96 km · long and legendary", "style": "forest"},
	{"id": "riviera", "name": "Riviera Street Circuit", "desc": "Monaco · 3.30 km · tight streets, no room for error", "style": "city"},
	{"id": "styria", "name": "Styria Ring", "desc": "Austria · 4.29 km · short, fast, heavy braking", "style": "park"},
	{"id": "entrelagos", "name": "Autodromo Entrelagos", "desc": "Brazil · 4.28 km · anticlockwise classic", "style": "park"},
	{"id": "desert", "name": "Desert Sun International Circuit", "desc": "Bahrain · 5.39 km · stop-and-go in the sand", "style": "desert"},
	{"id": "ile_royale", "name": "Circuit Île-Royale", "desc": "Canada · 4.35 km · walls close, big stops", "style": "park"},
	{"id": "pannonia", "name": "Pannonia Ring", "desc": "Hungary · 4.37 km · twisty, hilly, hard to pass", "style": "park"},
	{"id": "marina", "name": "Marina Lights Street Circuit", "desc": "Singapore · 4.93 km · night race in the city", "style": "city", "night": true},
	{"id": "gulf", "name": "Gulf Lights Circuit", "desc": "Abu Dhabi · 5.28 km · under the lights", "style": "desert", "night": true},
	{"id": "lakeside", "name": "Lakeside Park Circuit", "desc": "Australia · 5.28 km · fast sweeps round the lake", "style": "park"},
	{"id": "duinen", "name": "Circuit Duinen", "desc": "Netherlands · 4.26 km · up and down the dunes", "style": "park"},
	{"id": "caspian", "name": "Caspian City Circuit", "desc": "Azerbaijan · 5.97 km · old-town walls, endless straight", "style": "city"},
	{"id": "lone_star", "name": "Lone Star Circuit", "desc": "USA · 5.51 km · up the hill to turn 1, then the esses", "style": "park"},
	{"id": "red_sea", "name": "Red Sea Street Circuit", "desc": "Saudi Arabia · 6.18 km · fastest streets, under the lights", "style": "city", "night": true},
	{"id": "isebay", "name": "Ise Bay Circuit", "desc": "Japan · 5.81 km · figure of eight: the esses, over the bridge, 130R", "style": "park"},
	{"id": "jiading", "name": "Jiading International Circuit", "desc": "China · 5.45 km · the snail, then a 1.2 km straight", "style": "park"},
	{"id": "coral_bay", "name": "Coral Bay Autodrome", "desc": "Miami · 5.40 km · round the stadium, a tight chicane by the marina", "style": "city"},
	{"id": "santerno", "name": "Autodromo del Santerno", "desc": "Italy · 4.89 km · old school, up and down by the river", "style": "forest"},
	{"id": "valles", "name": "Circuit del Vallès", "desc": "Spain · 4.66 km · every kind of corner, the test track", "style": "park"},
	{"id": "tres_volcanes", "name": "Autódromo Tres Volcanes", "desc": "Mexico · 4.29 km · thin air, a huge straight, through the stadium", "style": "park"},
	{"id": "neon_strip", "name": "Neon Strip Circuit", "desc": "Las Vegas · 6.21 km · night race down the boulevard", "style": "city", "night": true},
	{"id": "pearl_coast", "name": "Pearl Coast International Circuit", "desc": "Qatar · 5.41 km · fast sweepers under the lights", "style": "desert", "night": true},
	{"id": "kestrel_park", "name": "Kestrel Park", "desc": "Original club circuit · 2.06 km", "style": "park"},
	# Kart circuits: narrow, short, tight; the karting series races here (and
	# only karts do).
	{"id": "pinecrest", "name": "Pinecrest Kart Circuit", "desc": "Kart circuit · 1.19 km · hairpins in the pines", "style": "forest", "kart": true},
	{"id": "harbourline", "name": "Harbourline Karting", "desc": "Kart circuit · 1.57 km · two hairpins by the water", "style": "city", "kart": true},
	{"id": "redrock", "name": "Red Rock Raceway", "desc": "Kart circuit · 1.28 km · fast sweepers in the canyon", "style": "desert", "kart": true},
	{"id": "mills", "name": "Mills Mills", "desc": "Kart circuit · 1.00 km · eight corners, two hairpins", "style": "park", "kart": true},
	# Powerboat courses: laps round buoys on open water (only boats race here).
	{"id": "lago_brisa", "name": "Lago Brisa", "desc": "Powerboat course · lake in the hills · long straights, buoy hairpins", "style": "park", "water": "lake"},
	{"id": "porto_solmar", "name": "Porto Solmar Harbour", "desc": "Powerboat course · city harbour · tight and twisty by the quays", "style": "city", "water": "harbour"},
]

# Original club circuit, defined by control points (x, z) in metres.
const KESTREL_LAYOUT := [
	Vector2(0, 0), Vector2(150, 0), Vector2(300, 0), Vector2(380, 20),
	Vector2(420, 80), Vector2(410, 160), Vector2(360, 210), Vector2(300, 220),
	Vector2(260, 260), Vector2(270, 330), Vector2(320, 380), Vector2(330, 440),
	Vector2(290, 480), Vector2(230, 470), Vector2(180, 420), Vector2(120, 400),
	Vector2(40, 420), Vector2(-40, 440), Vector2(-120, 420), Vector2(-170, 360),
	Vector2(-160, 290), Vector2(-110, 250), Vector2(-120, 180), Vector2(-170, 130),
	Vector2(-160, 60), Vector2(-100, 10), Vector2(-50, 0),
]

var track_id := "kestrel_park"
var track_name := "Kestrel Park"
var road_half := 6.5          # half the asphalt width
var wall_offset := 19.0
var style := "park"             # park, forest, city, desert
## The road: "asphalt", or a rally stage's "gravel" or "snow" (scripts/rally.gd),
## with that share of the tyres' grip.
var surface := "asphalt"
var road_grip := 1.0

var points := PackedVector3Array()
var tangents := PackedVector3Array()
var rights := PackedVector3Array()
var ups := PackedVector3Array()             # road surface normal (tilts with the slope)
var htangents := PackedVector3Array()       # level direction of travel (for buildings, signs)
var cum := PackedFloat32Array()
var curv := PackedFloat32Array()     # signed, 1/radius; negative = right-hander
var total_length := 0.0
var _grid := {}
# Barrier distance from the centreline per sample, left and right. Usually
# wall_offset, pulled in where the barrier would fold over itself (inside
# tight corners) or cross the barrier of a neighbouring stretch of track.
var wall_left := PackedFloat32Array()
var wall_right := PackedFloat32Array()

# Racing line (see tools/racing_line.py): lateral offset per sample.
var line_offset := PackedFloat32Array()
var line_points := PackedVector3Array()
var line_curv := PackedFloat32Array()      # signed, 1/radius of the racing line
var line_curv_safe := PackedFloat32Array() # |curvature|, max over the surrounding 30 m (for speed planning)
var line_margin := 1.35
var _profiles := {}

## Footprints of every large scenery object placed: [{"xf": Transform3D, "size": Vector3}]
## (unscaled transform, box size). Used to keep scenery off the road.
var scenery_boxes: Array = []
var trackside: Trackside
var team_car := "gp26"         # whose team colours mark the pit boxes
var kart := false               # a kart circuit: a tighter grid

# Landscape heightmap (tools/terrain.py): true ground heights on a grid.
var terrain_h := PackedFloat32Array()
var _tx0 := 0.0
var _tz0 := 0.0
var _tstep := 8.0
var _tw := 0
var _th := 0
var terrain_base := 0.0
var terrain_wild := PackedByteArray()      # 0 mown by the track .. 255 rough land
var sea_level := NAN                       # coastal tracks: water height
var terrain_drawn := PackedFloat32Array()  # heights as drawn (pushed down under the road)
var _ground_mat: ShaderMaterial
var road_mat: ShaderMaterial               # (rain sets its wetness)
var pit_side := 1.0                        # which side of the main straight the pits are

# Pit lane (beside the main straight, where there's room; not on street
# circuits). Distances along it ("ps") run from the start of the entry road:
#   0 .. PIT_ENTRY_LEN          entry road, from the track edge to the lane
#   .. + PIT_STRAIGHT_LEN       the lane behind the pit wall, garages beyond
#   .. + PIT_EXIT_LEN           exit road back to the track edge
# Laterals are unsigned (times pit_side).
# The lengths and where the lane starts are fitted to each circuit.
var PIT_ENTRY_LEN := 130.0
var PIT_STRAIGHT_LEN := 440.0
var PIT_EXIT_LEN := 130.0
var PIT_BEFORE_LINE := 260.0               # the lane starts this far before the line
const GARAGE_LEN := 12.0
const GARAGE_DEPTH := 14.0
var has_pit_lane := false
var pit_s0 := 0.0                          # centreline distance where the entry road starts
var pit_off := 19.0                        # the pit wall's lateral (the barrier line)
var pit_boxes := {}                        # team index -> ps of its box
var pit_reason := ""                       # why there's no pit lane (tools)
var detail := 1.0                          # scenery density (0.55 in battery saver)
var night := false                         # floodlit night race (set before build)
## Tree tops by 6 m cell (for replay cameras: is the view blocked?).
const TREE_CELL := 6.0
var tree_tops := {}
## Tunnels (sample index ranges, end may run past the lap), for sight lines.
const TUNNEL_H := 6.6
var tunnels: Array = []
## Powerboat courses: the water, buoys and shore (scripts/water_course.gd).
var boat_course := false
var course: WaterCourse


func add_tunnel(i0: int, i1: int) -> void:
	var n := points.size()
	var box := AABB(points[i0 % n], Vector3.ZERO)
	for k in range(i0, i1):
		box = box.expand(points[k % n])
	tunnels.append({"i0": i0, "i1": i1, "box": box.grow(40.0)})


func in_tunnel(i: int) -> bool:
	var n := points.size()
	for t in tunnels:
		var k := posmod(i - int(t["i0"]), n)
		if k < int(t["i1"]) - int(t["i0"]):
			return true
	return false


## For sight lines: 1 inside a tunnel's bore, -1 in its walls or the
## buildings over it, 0 nowhere near a tunnel.
func tunnel_at(p: Vector3) -> int:
	var n := points.size()
	for t in tunnels:
		if not (t["box"] as AABB).has_point(p):
			continue
		var best := -1
		var best_d := INF
		for k in range(int(t["i0"]), int(t["i1"]), 3):
			var q: Vector3 = points[k % n]
			var d := (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z)
			if d < best_d:
				best_d = d
				best = k % n
		best = track_index(p, best)
		if not in_tunnel(best):
			continue
		var lat := lateral(p, best)
		if absf(lat) <= wall_at(best, signf(lat)) + 0.4 and p.y < points[best].y + TUNNEL_H:
			return 1
		if absf(lat) < wall_offset + 30.0:
			return -1
	return 0


static func catalog_entry(id: String) -> Dictionary:
	if MyTracks.is_mine(id):
		var e := MyTracks.entry(id)
		if not e.is_empty():
			return e
	for t in CATALOG:
		if t["id"] == id:
			return t
	return CATALOG[0]


## A powerboat course (open water, buoys) rather than a road circuit.
static func is_boat_course(id: String) -> bool:
	return String(catalog_entry(id).get("water", "")) != ""


static func is_kart_track(id: String) -> bool:
	return bool(catalog_entry(id).get("kart", false))


## The circuits a car races on: karts on the kart circuits, everything else
## on the full-size ones.
static func ids_for(car_id: String) -> Array:
	var kart := car_id == "kart"
	var boat := CarSpecs.is_boat(car_id)
	var out := []
	for t in CATALOG:
		if String(t.get("water", "")) != "":
			if boat:
				out.append(String(t["id"]))
		elif not boat and bool(t.get("kart", false)) == kart:
			out.append(String(t["id"]))
	return out


static func catalog_name(id: String) -> String:
	if MyTracks.is_mine(id):
		return String(catalog_entry(id)["name"])
	for t in CATALOG:
		if t["id"] == id:
			return t["name"]
	return id


func build(id: String = "kestrel_park") -> void:
	track_id = id
	track_name = catalog_name(id)
	var sv := get_node_or_null("/root/Save") if is_inside_tree() else null
	if sv != null and String(sv.get_setting("graphics")) == "saver":
		detail = 0.55
	if OS.has_feature("web"):
		detail = minf(detail, 0.35)
	style = catalog_entry(id)["style"]
	kart = bool(catalog_entry(id).get("kart", false))
	boat_course = is_boat_course(id)
	if boat_course:
		_load_file("res://tracks/%s.json" % id, false)
		_derive()
		_derive_line()
		_derive_runoff()
		_derive_drs()
		_build_grid()
		_derive_walls()
		course = WaterCourse.new()
		add_child(course)
		course.build(self, String(catalog_entry(id)["water"]))
		return
	var mine := MyTracks.get_track(id) if MyTracks.is_mine(id) else {}
	if not mine.is_empty():
		_load_custom(mine, true)
	elif id == "kestrel_park" and not FileAccess.file_exists("res://tracks/kestrel_park.json"):
		road_half = 6.5
		wall_offset = 19.0
		_sample_control(KESTREL_LAYOUT)
	else:
		_load_file("res://tracks/%s.json" % id, true)
	_derive()
	_derive_line()
	if not mine.is_empty():
		MyTracks.lines[id] = line_offset
	_derive_runoff()
	_derive_drs()
	_build_grid()
	_find_bridges()
	_derive_walls()
	_plan_pit_lane()
	_build_ground()
	_build_road()
	_build_rubber()
	_build_walls()
	_build_bridges()
	trackside = Trackside.new()
	add_child(trackside)
	trackside.build(self)
	_build_scenery()


# ------------------------------------------------------------ queries

func size() -> int:
	return points.size()


## Nearest centerline sample. Pass the previous result as `hint` for a
## fast local search; -1 searches the whole track.
func nearest_index(pos: Vector3, hint: int = -1) -> int:
	var n := points.size()
	var best := 0
	var best_d := INF
	if hint < 0:
		for i in range(n):
			var p: Vector3 = points[i]
			# (Height counts double: where the track crosses itself, the
			# road you're on, not the one 5 m above or below.)
			var d := (p.x - pos.x) * (p.x - pos.x) + (p.z - pos.z) * (p.z - pos.z) + 4.0 * (p.y - pos.y) * (p.y - pos.y)
			if d < best_d:
				best_d = d
				best = i
	else:
		for k in range(-60, 61):
			var i := (hint + k + n) % n
			var p: Vector3 = points[i]
			var d := (p.x - pos.x) * (p.x - pos.x) + (p.z - pos.z) * (p.z - pos.z) + 4.0 * (p.y - pos.y) * (p.y - pos.y)
			if d < best_d:
				best_d = d
				best = i
	return best


## Cheap per-frame tracking: walks from `hint` towards the nearest sample.
## Cars move well under a sample per tick, so this takes a few steps.
func track_index(pos: Vector3, hint: int) -> int:
	if hint < 0:
		return nearest_index(pos, -1)
	var n := points.size()
	var best := hint
	var p: Vector3 = points[best]
	var best_d := (p.x - pos.x) * (p.x - pos.x) + (p.z - pos.z) * (p.z - pos.z)
	for dir in [1, -1]:
		var i: int = best
		for step in range(40):
			var j: int = (i + dir + n) % n
			var q: Vector3 = points[j]
			var d := (q.x - pos.x) * (q.x - pos.x) + (q.z - pos.z) * (q.z - pos.z)
			if d >= best_d:
				break
			best_d = d
			best = j
			i = j
	return best


var _corners: Array = []            # [[first sample, last sample], ...] in lap order
static var CORNER_R := 180.0          # (tests/corners_test.gd)
static var CORNER_MIN := 16.0
static var CORNER_MERGE := 40.0

## The corners, numbered like the real circuits: every stretch tighter than
## a 250 m radius (a chicane is two), from the start line on.
func corners() -> Array:
	if not _corners.is_empty() or points.is_empty():
		return _corners
	var n := points.size()
	var w := int(12.0 / SPACING)
	var sm := PackedFloat32Array()
	sm.resize(n)
	for i in n:
		var s := 0.0
		for k in range(-w, w + 1):
			s += curv[(i + k + n) % n]
		sm[i] = s / float(2 * w + 1)
	var runs: Array = []
	var i := 0
	while i < n:
		if absf(sm[i]) > 1.0 / CORNER_R:
			var sgn := signf(sm[i])
			var j := i
			while j + 1 < n and absf(sm[j + 1]) > 1.0 / (CORNER_R * 1.25) and signf(sm[j + 1]) == sgn:
				j += 1
			if (j - i + 1) * SPACING >= CORNER_MIN:
				# (Same way again straight after: one corner, e.g. a double apex.)
				if not runs.is_empty() and signf(sm[runs[-1][0]]) == sgn and (i - int(runs[-1][1])) * SPACING < CORNER_MERGE:
					runs[-1][1] = j
				else:
					runs.append([i, j])
			i = j + 1
		else:
			i += 1
	_corners = runs
	return _corners


## "turn 7", or "the run to turn 8" on a straight.
func corner_name(idx: int) -> String:
	var cs := corners()
	if cs.is_empty():
		return "sector %d" % (idx * 3 / maxi(points.size(), 1) + 1)
	var n := points.size()
	for k in cs.size():
		var a: int = cs[k][0]
		var b: int = cs[k][1]
		# The corner itself, its braking zone and its exit.
		if idx >= a - int(40.0 / SPACING) and idx <= b + int(60.0 / SPACING):
			return "turn %d" % (k + 1)
	for k in cs.size():
		if int(cs[k][0]) > idx:
			return "the run to turn %d" % (k + 1)
	return "the run to turn 1"


## Signed lateral offset from the centerline (+ = right of travel).
func lateral(pos: Vector3, idx: int) -> float:
	var p: Vector3 = points[idx]
	var r: Vector3 = rights[idx]
	return (pos - p).dot(r)


## Transform for a car sitting on the centerline at `idx`, facing along
## the track (+Z of the car = direction of travel).
func pose_at(idx: int, height: float, lateral_offset := 0.0) -> Transform3D:
	var n := points.size()
	idx = (idx + n) % n
	var t: Vector3 = tangents[idx]
	var b := Basis.looking_at(-t, Vector3.UP)
	var p: Vector3 = points[idx] + rights[idx] * lateral_offset + Vector3.UP * height
	return Transform3D(b, p)


func dist_to_centerline(pos: Vector3, radius: float = 30.0) -> float:
	var cx := int(floor(pos.x / GRID))
	var cz := int(floor(pos.z / GRID))
	var r := int(ceil(radius / GRID))
	var best := INF
	for dx in range(-r, r + 1):
		for dz in range(-r, r + 1):
			var key := Vector2i(cx + dx, cz + dz)
			if _grid.has(key):
				for i in _grid[key]:
					var q: Vector3 = points[i]
					var d := Vector2(q.x - pos.x, q.z - pos.z).length()
					if d < best:
						best = d
	return best


# ------------------------------------------------------------ sampling

func _load_file(path: String, with_terrain := false) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var data: Dictionary = JSON.parse_string(f.get_as_text())
	track_name = data.get("name", track_name)
	road_half = float(data.get("half_width", 7.0))
	wall_offset = float(data.get("wall_offset", 24.0))
	points = PackedVector3Array()
	if data.has("control"):
		# (Laid out by control points: a powerboat course.)
		var layout: Array = []
		for c in data["control"]:
			layout.append(Vector2(float(c[0]), float(c[1])))
		_sample_control(layout)
		return
	var elev: Array = data.get("elev", [])
	var pts: Array = data["points"]
	for k in pts.size():
		var p: Array = pts[k]
		var y := float(elev[k]) if k < elev.size() else 0.0
		points.append(Vector3(float(p[0]), ROAD_Y + y, float(p[1])))
	terrain_h = PackedFloat32Array()
	if with_terrain and data.has("terrain"):
		var tm: Dictionary = data["terrain"]
		var bytes := FileAccess.get_file_as_bytes(path.get_basename() + ".terrain")
		_tw = int(tm["w"])
		_th = int(tm["h"])
		if bytes.size() >= _tw * _th * 2:
			_tx0 = float(tm["x0"])
			_tz0 = float(tm["z0"])
			_tstep = float(tm["step"])
			terrain_base = float(tm.get("base", 0.0))
			var off := float(tm["offset"])
			var sc := float(tm["scale"])
			terrain_h.resize(_tw * _th)
			for k in _tw * _th:
				terrain_h[k] = off + sc * bytes.decode_u16(k * 2)
			if bytes.size() >= _tw * _th * 3:
				terrain_wild = bytes.slice(_tw * _th * 2, _tw * _th * 3)
			sea_level = float(tm.get("sea_level", NAN))
	line_offset = PackedFloat32Array()
	if data.has("line"):
		for o in data["line"]:
			line_offset.append(float(o))
		line_margin = float(data.get("line_margin", 1.35))


## Centreline of a catalog track without building anything (menu maps).
static func outline(id: String) -> PackedVector3Array:
	var t := Track.new()
	var mine := MyTracks.get_track(id) if MyTracks.is_mine(id) else {}
	if not mine.is_empty():
		t._load_custom(mine, false)
	elif id == "kestrel_park" and not FileAccess.file_exists("res://tracks/kestrel_park.json"):
		t._sample_control(KESTREL_LAYOUT)
	else:
		t._load_file("res://tracks/%s.json" % id, false)
	var pts := t.points
	t.free()
	return pts


## Track length in metres from its outline.
static func outline_length(pts: PackedVector3Array) -> float:
	var total := 0.0
	for i in range(pts.size()):
		total += pts[i].distance_to(pts[(i + 1) % pts.size()])
	return total


func _sample_control(layout: Array) -> void:
	var curve := Curve3D.new()
	curve.bake_interval = SPACING
	var n := layout.size()
	for i in range(n + 1):
		var p: Vector2 = layout[i % n]
		var pv: Vector2 = layout[(i - 1 + n) % n]
		var nx: Vector2 = layout[(i + 1) % n]
		var h: Vector2 = (nx - pv) * 0.2
		curve.add_point(Vector3(p.x, ROAD_Y, p.y), Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, h.y))
	# Resample at exactly SPACING metres so distances and curvature are uniform.
	var length := curve.get_baked_length()
	var count_target := int(round(length / SPACING))
	var step := length / count_target
	points = PackedVector3Array()
	for k in range(count_target):
		var b: Vector3 = curve.sample_baked(k * step, true)
		points.append(Vector3(b.x, ROAD_Y, b.z))


# ------------------------------------------------------------ your own tracks

## A track drawn in the track builder (scripts/my_tracks.gd): the loop
## through its control points, started on its longest straight, over hills
## of its own, with a landscape made to fit (with_terrain).
func _load_custom(t: Dictionary, with_terrain: bool) -> void:
	track_name = String(t.get("name", "My track"))
	surface = String(t.get("surface", "asphalt"))
	road_grip = float(Rally.ROAD_GRIP.get(surface, 1.0))
	road_half = MyTracks.half_width(t)
	wall_offset = MyTracks.wall_offset(t)
	_sample_control(MyTracks.control(t))
	_start_on_straight()
	_custom_elevation(t)
	terrain_h = PackedFloat32Array()
	line_offset = PackedFloat32Array()
	var cached: Variant = MyTracks.lines.get(String(t.get("id", "")))
	if cached is PackedFloat32Array and (cached as PackedFloat32Array).size() == points.size():
		line_offset = cached
	if with_terrain:
		_custom_terrain(t)


## The lap starts 60% of the way down the longest straight: the grid behind
## the line, the pit lane alongside, the run to turn 1 ahead.
func _start_on_straight() -> void:
	var flat := PackedVector2Array()
	for p in points:
		flat.append(Vector2(p.x, p.z))
	var start := straight_start(flat, SPACING)
	if start <= 0:
		return
	var n := points.size()
	var rotated := PackedVector3Array()
	rotated.resize(n)
	for i in n:
		rotated[i] = points[(start + i) % n]
	points = rotated


## Where a drawn loop's lap starts (a sample index): 60% of the way down
## its longest straight. (The track builder marks the same place.)
static func straight_start(pts: PackedVector2Array, step: float) -> int:
	var n := pts.size()
	if n < 20:
		return 0
	var k := maxi(2, int(round(12.0 / step)))
	var straight := []
	straight.resize(n)
	for i in n:
		var t1 := (pts[i] - pts[(i - k + n) % n]).normalized()
		var t2 := (pts[(i + k) % n] - pts[i]).normalized()
		straight[i] = absf(t1.angle_to(t2)) / (k * step) < 1.0 / 500.0
	var best_s := 0
	var best_len := 0
	for i in n:
		if not straight[i] or straight[(i - 1 + n) % n]:
			continue
		var j := 0
		while j < n and straight[(i + j) % n]:
			j += 1
		if j > best_len:
			best_len = j
			best_s = i
	if best_len == 0:
		return 0
	return (best_s + int(best_len * 0.6)) % n


## Smooth noise for a track's hills (m), the same function everywhere so
## the land and the road agree.
static func _hill_noise(seed: int) -> FastNoiseLite:
	var nz := FastNoiseLite.new()
	nz.seed = seed
	nz.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	nz.frequency = 1.0 / 650.0
	nz.fractal_type = FastNoiseLite.FRACTAL_FBM
	nz.fractal_octaves = 2
	nz.fractal_gain = 0.35
	return nz


## The road follows the hills, smoothed out along the lap and held to the
## gradients a real circuit has (up to about 8%; 11% in the mountains).
func _custom_elevation(t: Dictionary) -> void:
	var hills := clampi(int(t.get("hills", 0)), 0, MyTracks.HILL_AMP.size() - 1)
	var amp: float = MyTracks.HILL_AMP[hills]
	var n := points.size()
	_no_ground = PackedByteArray()
	if n < 10:
		return
	# Where it crosses itself: the later pass climbs over on a bridge.
	var flat := PackedVector2Array()
	for p in points:
		flat.append(Vector2(p.x, p.z))
	var plan: Array = MyTracks.bridge_plan(flat, 0, SPACING)["bridges"]
	if amp <= 0.0 and plan.is_empty():
		return
	var y := PackedFloat32Array()
	y.resize(n)
	if amp > 0.0:
		var nz := _hill_noise(int(t.get("seed", 0)))
		for i in n:
			y[i] = amp * nz.get_noise_2d(points[i].x, points[i].z) * 1.6
		var w := 20
		for _pass in 3:
			var acc := 0.0
			for d in range(-w, w + 1):
				acc += y[(d + n) % n]
			var sm := PackedFloat32Array()
			sm.resize(n)
			for i in n:
				sm[i] = acc / (2 * w + 1)
				acc += y[(i + w + 1) % n] - y[(i - w + n) % n]
			y = sm
	var grade := 0.11 if hills >= 3 else 0.08
	# Over a bridge: the road over rises and the road under dips until
	# there's room between them (the hills keep their grades).
	var lift := []
	for b in plan:
		lift.append([0.0, 0.0])
	for _round in 6:
		var short := false
		for k in plan.size():
			var b: Dictionary = plan[k]
			var gap: float = y[int(b["over"])] - y[int(b["under"])]
			if gap < BRIDGE_GAP - 0.05:
				short = true
				var need := BRIDGE_GAP - gap + 0.3
				_bump(y, int(b["over"]), need * 0.6, MyTracks.BRIDGE_RAMP * 0.8)
				_bump(y, int(b["under"]), -need * 0.4, MyTracks.BRIDGE_RAMP * 0.7)
		_limit_grade(y, grade)
		if not short:
			break
	for i in n:
		points[i].y = ROAD_Y + y[i]
	# The land doesn't come up to the road on a bridge (the road under it
	# shapes the ground there).
	if not plan.is_empty():
		_no_ground.resize(n)
		for b in plan:
			var span := int((wall_offset + 30.0) / SPACING)
			for d in range(-span, span + 1):
				_no_ground[posmod(int(b["over"]) + d, n)] = 1


## Metres between the road over a bridge and the road under it.
const BRIDGE_GAP := 7.0
var _no_ground := PackedByteArray()


## A smooth rise (or dip) of `h` m at sample c, easing out over `reach` m.
func _bump(y: PackedFloat32Array, c: int, h: float, reach: float) -> void:
	var n := y.size()
	var span := int(reach / SPACING)
	for d in range(-span, span + 1):
		var u := float(d) / span
		y[posmod(c + d, n)] += h * 0.5 * (1.0 + cos(PI * u))


## No climb steeper than `grade` either way round the lap.
func _limit_grade(y: PackedFloat32Array, grade: float) -> void:
	var n := y.size()
	var dmax := grade * SPACING
	for _pass in 6:
		for i in range(1, n * 2):
			var a := (i - 1) % n
			var b := i % n
			y[b] = clampf(y[b], y[a] - dmax, y[a] + dmax)
		for i in range(n * 2 - 2, -1, -1):
			var a := (i + 1) % n
			var b := i % n
			y[b] = clampf(y[b], y[a] - dmax, y[a] + dmax)


## A landscape for a track you drew (what tools/terrain.py does for the real
## ones, quicker): the ground held at the road's height out past the
## barriers, then easing into the hills and rolling land of the scenery
## style, and flat again at the edge where the horizon takes over.
func _custom_terrain(t: Dictionary) -> void:
	var n := points.size()
	if n < 10:
		return
	var step := 8.0
	var margin := 340.0
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for p in points:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	lo -= Vector2(margin, margin)
	hi += Vector2(margin, margin)
	var w := int(ceil((hi.x - lo.x) / step)) + 1
	var h := int(ceil((hi.y - lo.y) / step)) + 1
	var cells := w * h
	# Nearest centreline sample to every vertex: seeded under the road, then
	# passed across the grid both ways (a distance transform).
	var near := PackedInt32Array()
	near.resize(cells)
	near.fill(-1)
	var dist := PackedFloat32Array()
	dist.resize(cells)
	dist.fill(INF)
	for i in n:
		if not _no_ground.is_empty() and _no_ground[i] == 1:
			continue
		var p := points[i]
		var cx := int(round((p.x - lo.x) / step))
		var cz := int(round((p.z - lo.y) / step))
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				var ix := cx + dx
				var iz := cz + dz
				if ix < 0 or iz < 0 or ix >= w or iz >= h:
					continue
				var k := iz * w + ix
				var d := Vector2(lo.x + ix * step - p.x, lo.y + iz * step - p.z).length()
				if d < dist[k]:
					dist[k] = d
					near[k] = i
	var fwd := [Vector2i(-1, 0), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
	var back := [Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1)]
	for sweep in 2:
		var offs: Array = fwd if sweep == 0 else back
		var z0 := 0 if sweep == 0 else h - 1
		var z1 := h if sweep == 0 else -1
		var dzs := 1 if sweep == 0 else -1
		var iz := z0
		while iz != z1:
			var ix := 0 if sweep == 0 else w - 1
			while ix >= 0 and ix < w:
				var k := iz * w + ix
				var vx := lo.x + ix * step
				var vz := lo.y + iz * step
				for o in offs:
					var jx: int = ix + o.x
					var jz: int = iz + o.y
					if jx < 0 or jz < 0 or jx >= w or jz >= h:
						continue
					var c := near[jz * w + jx]
					if c < 0 or c == near[k]:
						continue
					var q := points[c]
					var d := Vector2(vx - q.x, vz - q.z).length()
					if d < dist[k]:
						dist[k] = d
						near[k] = c
				ix += 1 if sweep == 0 else -1
			iz += dzs
	var hills := clampi(int(t.get("hills", 0)), 0, MyTracks.HILL_AMP.size() - 1)
	var amp: float = MyTracks.HILL_AMP[hills]
	var nz := _hill_noise(int(t.get("seed", 0)))
	var roll := FastNoiseLite.new()
	roll.seed = int(t.get("seed", 0)) + 7
	roll.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
	roll.frequency = 1.0 / 200.0
	roll.fractal_octaves = 2
	var roll_amp: float = {"park": 7.0, "forest": 14.0, "desert": 3.0, "city": 3.0}.get(style, 6.0)
	var ys := PackedFloat32Array()
	ys.resize(n)
	for i in n:
		ys[i] = points[i].y
	var sorted := ys.duplicate()
	sorted.sort()
	var base := sorted[n / 2]
	var shelf := wall_offset + 26.0
	var hs := PackedFloat32Array()
	hs.resize(cells)
	var wild := PackedByteArray()
	wild.resize(cells)
	for iz in h:
		for ix in w:
			var k := iz * w + ix
			var x := lo.x + ix * step
			var z := lo.y + iz * step
			var d := dist[k]
			var road_y := ys[near[k]] - 0.15 if near[k] >= 0 else base
			var land := base + amp * nz.get_noise_2d(x, z) * 1.6
			var out := clampf((d - shelf) / 150.0, 0.0, 1.0)
			out = out * out * (3.0 - 2.0 * out)
			var y := lerpf(road_y, land, out) + roll.get_noise_2d(x, z) * roll_amp * out
			# Ease to the base height at the border.
			var e := minf(minf(ix, w - 1 - ix), minf(iz, h - 1 - iz)) * step
			var taper := clampf(e / 140.0, 0.0, 1.0)
			taper = taper * taper * (3.0 - 2.0 * taper)
			hs[k] = base + (y - base) * taper
			wild[k] = int(round(clampf((d - wall_offset - 10.0) / 35.0, 0.0, 1.0) * 255.0))
	terrain_h = hs
	terrain_wild = wild
	_tx0 = lo.x
	_tz0 = lo.y
	_tstep = step
	_tw = w
	_th = h
	terrain_base = base


func _derive() -> void:
	var count := points.size()
	tangents.resize(count)
	rights.resize(count)
	ups.resize(count)
	htangents.resize(count)
	cum.resize(count)
	curv.resize(count)
	var d := 0.0
	for i in range(count):
		var t: Vector3 = (points[(i + 1) % count] - points[(i - 1 + count) % count]).normalized()
		tangents[i] = t
		rights[i] = t.cross(Vector3.UP).normalized()
		ups[i] = rights[i].cross(t).normalized()
		htangents[i] = Vector3(t.x, 0.0, t.z).normalized()
		cum[i] = d
		d += points[i].distance_to(points[(i + 1) % count])
	total_length = d
	for i in range(count):
		var a: Vector3 = htangents[(i - 4 + count) % count]
		var b: Vector3 = htangents[(i + 4) % count]
		curv[i] = a.cross(b).y / (8.0 * SPACING)


## Where the track crosses over itself (Ise Bay's figure of eight): each
## bridge is the run of samples of the upper road that pass over the lower
## one. {"i0", "i1": upper road samples, "lower": the lower road's sample
## under the middle, "drop": metres between the two roads}.
var bridges: Array = []
const BRIDGE_CLEAR := 3.0           # roads at least this far apart in height cross on a bridge


func _find_bridges() -> void:
	bridges.clear()
	var n := points.size()
	var over := PackedInt32Array()
	over.resize(n)
	over.fill(-1)
	var reach := road_half + KERB_W + 4.0
	for i in n:
		var p: Vector3 = points[i]
		var cx := int(floor(p.x / GRID))
		var cz := int(floor(p.z / GRID))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var key := Vector2i(cx + dx, cz + dz)
				if not _grid.has(key):
					continue
				for j in _grid[key]:
					var arc := absi(int(j) - i)
					arc = mini(arc, n - arc)
					var q: Vector3 = points[j]
					if arc < 100 or p.y - q.y < BRIDGE_CLEAR:
						continue
					if Vector2(q.x - p.x, q.z - p.z).length() < reach:
						over[i] = j
	var i := 0
	while i < n:
		if over[i] < 0:
			i += 1
			continue
		var i0 := i
		while i < n and over[i] >= 0:
			i += 1
		var mid := (i0 + i - 1) / 2
		bridges.append({"i0": i0, "i1": i, "lower": over[mid], "drop": points[mid].y - points[over[mid]].y})


## The bridge itself: a concrete deck under the upper road (its road and
## verges are the driving surface on top) from barrier to barrier, with
## a fascia along each side and a beam under each edge, and an abutment
## wall each side of the road underneath, where the bank meets the deck.
func _build_bridges() -> void:
	if bridges.is_empty():
		return
	var n := points.size()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deck := 1.2
	for b in bridges:
		var k0 := int(b["i0"]) - 8
		var k1 := int(b["i1"]) + 8
		for k in range(k0, k1):
			var i := posmod(k, n)
			var j := posmod(k + 1, n)
			var li := wall_at(i, -1.0) + 0.6
			var ri := wall_at(i, 1.0) + 0.6
			var lj := wall_at(j, -1.0) + 0.6
			var rj := wall_at(j, 1.0) + 0.6
			var top_i: Vector3 = points[i] + Vector3.UP * (GROUND_Y - 0.04)
			var top_j: Vector3 = points[j] + Vector3.UP * (GROUND_Y - 0.04)
			var a_l := top_i - rights[i] * li
			var a_r := top_i + rights[i] * ri
			var b_l := top_j - rights[j] * lj
			var b_r := top_j + rights[j] * rj
			var dn := Vector3.DOWN * deck
			# Underside.
			_quad(st, a_l + dn, b_l + dn, b_r + dn, a_r + dn)
			# Fascias (outside faces of the deck's edges), up past the verge.
			var up := Vector3.UP * 0.35
			_quad(st, a_l + dn, a_l + up, b_l + up, b_l + dn)
			_quad(st, b_r + dn, b_r + up, a_r + up, a_r + dn)
		_abutments(st, b)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.61, 0.58)
	mat.roughness = 0.9
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	add_child(mi)


## Two walls along the lower road, each side, under the bridge: from the
## lower road's barrier line up to the deck, as long as the deck is wide.
func _abutments(st: SurfaceTool, b: Dictionary) -> void:
	var n := points.size()
	var lo := int(b["lower"])
	var mid: int = (int(b["i0"]) + int(b["i1"])) / 2
	var top_y: float = points[mid].y + GROUND_Y - 1.24
	for side in [-1.0, 1.0]:
		for k in range(lo - 14, lo + 14):
			var i := posmod(k, n)
			var j := posmod(k + 1, n)
			var a: Vector3 = points[i] + rights[i] * wall_at(i, side) * side
			var c: Vector3 = points[j] + rights[j] * wall_at(j, side) * side
			# Only under the deck: within the upper road's barriers.
			var up_i := track_index(a, mid)
			if absf(lateral(a, up_i)) > maxf(wall_at(up_i, -1.0), wall_at(up_i, 1.0)) + 0.6:
				continue
			var a0 := Vector3(a.x, a.y + GROUND_Y - 0.3, a.z)
			var c0 := Vector3(c.x, c.y + GROUND_Y - 0.3, c.z)
			var a1 := Vector3(a.x, top_y, a.z)
			var c1 := Vector3(c.x, top_y, c.z)
			_quad(st, a0, a1, c1, c0)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
	st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)


func on_bridge(i: int) -> bool:
	for b in bridges:
		if i >= int(b["i0"]) - 6 and i < int(b["i1"]) + 6:
			return true
	return false


func _build_grid() -> void:
	_grid.clear()
	for i in range(points.size()):
		var p: Vector3 = points[i]
		var key := Vector2i(int(floor(p.x / GRID)), int(floor(p.z / GRID)))
		if not _grid.has(key):
			_grid[key] = []
		_grid[key].append(i)


# ------------------------------------------------------------ materials

func _noise_texture(freq: float, dark: Color, light: Color) -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.frequency = freq
	var grad := Gradient.new()
	grad.set_color(0, dark)
	grad.set_color(1, light)
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	tex.color_ramp = grad
	return tex


# ------------------------------------------------------------ ground

func _ground_color() -> Color:
	if surface == "snow":
		return Color(0.86, 0.89, 0.93)
	match style:
		"desert":
			return Color(0.78, 0.62, 0.42)
		"city":
			return Color(0.36, 0.36, 0.38)
		"forest":
			return Color(0.15, 0.25, 0.1)
	return Color(0.18, 0.29, 0.115)


func _build_ground() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground.gdshader")
	var base := _ground_color()
	mat.set_shader_parameter("base_color", base)
	mat.set_shader_parameter("noise_tex", _noise_texture(0.02, Color(0, 0, 0), Color(1, 1, 1)))
	# Tufts and hollows in the turf: a bump that catches the sun close up.
	var bump := _noise_texture(0.09, Color(0, 0, 0), Color(1, 1, 1))
	bump.as_normal_map = true
	bump.bump_strength = 7.0
	mat.set_shader_parameter("tuft_normal", bump)
	match style:
		"desert":
			mat.set_shader_parameter("alt_color", base.lightened(0.04))
			mat.set_shader_parameter("stripe_strength", 0.0)
			mat.set_shader_parameter("blades", 0.35)
			mat.set_shader_parameter("dryness", 0.0)
			mat.set_shader_parameter("far_color", Color(0.82, 0.7, 0.52))
			mat.set_shader_parameter("wild_color", Color(0.74, 0.58, 0.38))
			mat.set_shader_parameter("wild_color2", Color(0.84, 0.7, 0.5))
		"city":
			mat.set_shader_parameter("alt_color", base)
			mat.set_shader_parameter("stripe_strength", 0.0)
			mat.set_shader_parameter("blades", 0.3)
			mat.set_shader_parameter("dryness", 0.1)
			mat.set_shader_parameter("far_color", base)
			# Hillside town: terraces and gardens.
			mat.set_shader_parameter("wild_color", Color(0.5, 0.47, 0.42))
			mat.set_shader_parameter("wild_color2", Color(0.24, 0.34, 0.18))
		"forest":
			mat.set_shader_parameter("alt_color", base.lightened(0.09))
			mat.set_shader_parameter("far_color", base.lerp(Color(0.35, 0.45, 0.42), 0.35))
			mat.set_shader_parameter("dryness", 0.12)
			mat.set_shader_parameter("wild_color", Color(0.08, 0.17, 0.06))
			mat.set_shader_parameter("wild_color2", Color(0.17, 0.15, 0.08))
		_:
			mat.set_shader_parameter("alt_color", base.lightened(0.1).lerp(Color(0.32, 0.4, 0.16), 0.12))
			mat.set_shader_parameter("stripe_strength", 0.8)
			mat.set_shader_parameter("dryness", 0.2)
			mat.set_shader_parameter("far_color", base.lerp(Color(0.42, 0.5, 0.48), 0.35))
			mat.set_shader_parameter("wild_color", Color(0.16, 0.27, 0.1))
			mat.set_shader_parameter("wild_color2", Color(0.28, 0.33, 0.14))
	_ground_mat = mat
	var floor_y := GROUND_Y
	if not terrain_h.is_empty():
		_build_terrain(mat)
		floor_y = terrain_base - 0.3
		if not is_nan(sea_level):
			floor_y = sea_level - 6.0
			_build_water()
	# Far ground out to the horizon: a ring AROUND the landscape (which eases
	# down to this level at its edge), never across it.
	var mi := MeshInstance3D.new()
	if terrain_h.is_empty():
		var plane := PlaneMesh.new()
		plane.size = Vector2(6000, 6000)
		mi.mesh = plane
		mi.position = Vector3(0, floor_y, 0)
	else:
		mi.mesh = _far_ring(floor_y)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Driving surfaces are the road and verge meshes; this is only a safety
	# net far below (a car that gets under the track is put back on it).
	var body := StaticBody3D.new()
	var lowest := INF
	for p in points:
		lowest = minf(lowest, p.y)
	body.position.y = (lowest - 25.0) if not terrain_h.is_empty() else GROUND_Y
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	body.add_child(cs)
	add_child(body)


## Sea for coastal tracks: one big water plane (the terrain has a sea bed).
func _build_water() -> void:
	# The sea: real swell, sky reflections (scripts/water.gd).
	var w := Water.create(self, "sea", sea_level, 0.55)
	# (The seabed, from the landscape: shallows and surf at the shore.)
	if not terrain_h.is_empty():
		w.set_ground(terrain_h, _tw, _th, _tx0, _tz0, _tstep)


## 0 on the mown shelf by the track .. 1 on open land (from the terrain file;
## -1 if this track has none). Cheap: a lookup, not a search.
func wildness(x: float, z: float) -> float:
	if terrain_wild.is_empty():
		return -1.0
	var ix := clampi(int(round((x - _tx0) / _tstep)), 0, _tw - 1)
	var iz := clampi(int(round((z - _tz0) / _tstep)), 0, _th - 1)
	return terrain_wild[iz * _tw + ix] / 255.0


## Height of the drawn landscape at (x, z), interpolated across the same
## triangles the mesh uses (tests check it stays under the road and verges).
func drawn_ground(x: float, z: float) -> float:
	if terrain_drawn.is_empty():
		return -INF
	var fx := clampf((x - _tx0) / _tstep, 0.0, _tw - 1.001)
	var fz := clampf((z - _tz0) / _tstep, 0.0, _th - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var k := iz * _tw + ix
	var a := terrain_drawn[k]
	var b := terrain_drawn[k + 1]
	var c := terrain_drawn[k + _tw]
	var d := terrain_drawn[k + _tw + 1]
	# Triangles (a, b, c) and (b, d, c).
	if tx + tz <= 1.0:
		return a + (b - a) * tx + (c - a) * tz
	return d + (c - d) * (1.0 - tx) + (b - d) * (1.0 - tz)


## True if (x, z) is open water.
func is_water(x: float, z: float) -> bool:
	return not is_nan(sea_level) and ground_height(x, z) < sea_level - 0.5


## Flat ground from the landscape's edge out to 3 km beyond it.
func far_ring_rect() -> Rect2:
	return Rect2(_tx0, _tz0, _tstep * (_tw - 1), _tstep * (_th - 1))


func _far_ring(y: float) -> ArrayMesh:
	var r := far_ring_rect()
	var x0 := r.position.x
	var z0 := r.position.y
	var x1 := r.end.x
	var z1 := r.end.y
	var big := 3000.0
	var quads := [
		[Vector2(x0 - big, z0 - big), Vector2(x1 + big, z0)],        # south strip
		[Vector2(x0 - big, z1), Vector2(x1 + big, z1 + big)],        # north strip
		[Vector2(x0 - big, z0), Vector2(x0, z1)],                    # west
		[Vector2(x1, z0), Vector2(x1 + big, z1)],                    # east
	]
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	for q in quads:
		var a: Vector2 = q[0]
		var b: Vector2 = q[1]
		var p00 := Vector3(a.x, y, a.y)
		var p10 := Vector3(b.x, y, a.y)
		var p01 := Vector3(a.x, y, b.y)
		var p11 := Vector3(b.x, y, b.y)
		for p in [p00, p10, p01, p01, p10, p11]:
			v.append(p)
			nrm.append(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nrm
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Ground height (m) at a world position: the landscape heightmap, or the
## flat ground if this track has none.
func ground_height(x: float, z: float) -> float:
	if terrain_h.is_empty():
		return GROUND_Y
	var fx := clampf((x - _tx0) / _tstep, 0.0, _tw - 1.001)
	var fz := clampf((z - _tz0) / _tstep, 0.0, _th - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var tx := fx - ix
	var tz := fz - iz
	var k := iz * _tw + ix
	var a := lerpf(terrain_h[k], terrain_h[k + 1], tx)
	var b := lerpf(terrain_h[k + _tw], terrain_h[k + _tw + 1], tx)
	return lerpf(a, b, tz)


## Landscape mesh. Under the road and verges (out to just past the
## barriers) it is pushed down out of sight, so those always sit on top.
func _build_terrain(mat: Material) -> void:
	var hs := terrain_h.duplicate()
	var n := points.size()
	for i in n:
		var p: Vector3 = points[i]
		var t := Vector2(tangents[i].x, tangents[i].z).normalized()
		var r := Vector2(rights[i].x, rights[i].z).normalized()
		# Push down every vertex of every triangle that touches the road or the
		# verges (out to a grid step past them), so a steep bank behind the
		# barrier can't slant up through the verge.
		# (How fast the road actually turns here: curv is smoothed, and in a
		# kart hairpin the samples fan out faster than it says.)
		var tp := Vector2(tangents[(i - 1 + n) % n].x, tangents[(i - 1 + n) % n].z).normalized()
		var tn := Vector2(tangents[(i + 1) % n].x, tangents[(i + 1) % n].z).normalized()
		var span := maxf(Vector2(points[(i + 1) % n].x - points[(i - 1 + n) % n].x, points[(i + 1) % n].z - points[(i - 1 + n) % n].z).length(), 0.1)
		var kc := maxf(absf(curv[i]), absf(tp.angle_to(tn)) / span)
		var extra := 2.5 + _tstep + 1.0
		var reach := maxf(wall_at(i, -1.0), wall_at(i, 1.0)) + extra + _tstep
		var ix0 := int(floor((p.x - reach - _tx0) / _tstep))
		var ix1 := int(ceil((p.x + reach - _tx0) / _tstep))
		var iz0 := int(floor((p.z - reach - _tz0) / _tstep))
		var iz1 := int(ceil((p.z + reach - _tz0) / _tstep))
		for iz in range(maxi(iz0, 0), mini(iz1, _th - 1) + 1):
			for ix in range(maxi(ix0, 0), mini(ix1, _tw - 1) + 1):
				var rel := Vector2(_tx0 + ix * _tstep - p.x, _tz0 + iz * _tstep - p.z)
				var lat := rel.dot(r)
				# Samples fan out on the outside of corners: widen the slab there.
				if absf(rel.dot(t)) > 1.3 * (1.0 + absf(lat * kc)) + 0.3:
					continue
				if absf(lat) <= wall_at(i, signf(lat)) + extra:
					var k := iz * _tw + ix
					hs[k] = minf(hs[k], p.y - 0.5)
	terrain_drawn = hs
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	verts.resize(_tw * _th)
	norms.resize(_tw * _th)
	cols.resize(_tw * _th)
	var has_wild := terrain_wild.size() == _tw * _th
	for iz in _th:
		for ix in _tw:
			var k := iz * _tw + ix
			verts[k] = Vector3(_tx0 + ix * _tstep, hs[k], _tz0 + iz * _tstep)
			var hl := terrain_h[k - 1] if ix > 0 else terrain_h[k]
			var hr := terrain_h[k + 1] if ix < _tw - 1 else terrain_h[k]
			var hd := terrain_h[k - _tw] if iz > 0 else terrain_h[k]
			var hu := terrain_h[k + _tw] if iz < _th - 1 else terrain_h[k]
			norms[k] = Vector3(hl - hr, 2.0 * _tstep, hd - hu).normalized()
			cols[k] = Color(1, 1, 1, terrain_wild[k] / 255.0 if has_wild else 0.0)
	# Tiles of 32 x 32 cells, so the parts off screen aren't drawn.
	var tile := 32
	for ty in range(0, _th - 1, tile):
		for tx in range(0, _tw - 1, tile):
			var w := mini(tile, _tw - 1 - tx) + 1
			var h := mini(tile, _th - 1 - ty) + 1
			var tv := PackedVector3Array()
			var tn := PackedVector3Array()
			var tc := PackedColorArray()
			tv.resize(w * h)
			tn.resize(w * h)
			tc.resize(w * h)
			for y in h:
				for x in w:
					var k := (ty + y) * _tw + tx + x
					tv[y * w + x] = verts[k]
					tn[y * w + x] = norms[k]
					tc[y * w + x] = cols[k]
			var idx := PackedInt32Array()
			idx.resize((w - 1) * (h - 1) * 6)
			var q := 0
			for y in h - 1:
				for x in w - 1:
					var a := y * w + x
					var b := a + 1
					var c := a + w
					var d := c + 1
					idx[q] = a; idx[q + 1] = b; idx[q + 2] = c
					idx[q + 3] = b; idx[q + 4] = d; idx[q + 5] = c
					q += 6
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = tv
			arrays[Mesh.ARRAY_NORMAL] = tn
			arrays[Mesh.ARRAY_COLOR] = tc
			arrays[Mesh.ARRAY_INDEX] = idx
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)


# ------------------------------------------------------------ road

func _kerb_mask() -> Array[bool]:
	var n := points.size()
	if surface != "asphalt":
		var none: Array[bool] = []
		none.resize(n)
		none.fill(false)
		return none
	var raw: Array[bool] = []
	raw.resize(n)
	for i in range(n):
		raw[i] = absf(curv[i]) > 1.0 / 110.0
	var out: Array[bool] = []
	out.resize(n)
	for i in range(n):
		var on := false
		for k in range(-5, 6):
			if raw[(i + k + n) % n]:
				on = true
				break
		out[i] = on
	return out


## Rubber laid down in the braking zones: dark streaks along the racing
## line where cars brake hardest, fading in and out.
func _build_rubber() -> void:
	var n := points.size()
	if line_offset.size() != n:
		return
	var prof := speed_profile(CarSpecs.get_spec("gp26"))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	var lanes := []
	for k in 4:
		lanes.append([[-0.78, 0.78][k % 2] + rng.randf_range(-0.35, 0.35), rng.randf_range(0.22, 0.34)])
	var count := 0
	for i in n:
		var j := (i + 1) % n
		# Braking here: the planned speed falls over the next few metres.
		var drop := prof[i] - prof[(i + 4) % n]
		var a := clampf(drop / 3.0, 0.0, 1.0)
		var a2 := clampf((prof[j] - prof[(j + 4) % n]) / 3.0, 0.0, 1.0)
		if a < 0.05 and a2 < 0.05:
			continue
		for lane in lanes:
			var off: float = lane[0]
			var w: float = lane[1]
			var p0: Vector3 = points[i] + rights[i] * (line_offset[i] + off) + ups[i] * 0.008
			var p1: Vector3 = points[j] + rights[j] * (line_offset[j] + off) + ups[j] * 0.008
			var r0: Vector3 = rights[i] * w * 0.5
			var r1: Vector3 = rights[j] * w * 0.5
			var c0 := Color(0.02, 0.02, 0.02, 0.32 * a)
			var c1 := Color(0.02, 0.02, 0.02, 0.32 * a2)
			for v in [[p0 - r0, c0], [p1 - r1, c1], [p1 + r1, c1], [p0 - r0, c0], [p1 + r1, c1], [p0 + r0, c0]]:
				st.set_color(v[1])
				st.set_normal(ups[i])
				st.add_vertex(v[0])
			count += 1
	if count == 0:
		return
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _pt(i: int, j: int, t: float, off: float, dy := 0.0) -> Vector3:
	var a: Vector3 = points[i] + rights[i] * off
	var b: Vector3 = points[j] + rights[j] * off
	return a.lerp(b, t) + Vector3(0, dy, 0)


func _band(st: SurfaceTool, faces: PackedVector3Array, i: int, j: int,
		off0: float, off1: float, col: Color, t0: float = 0.0, t1: float = 1.0,
		dy0 := 0.0, dy1 := 0.0) -> void:
	var up: Vector3 = ups[i] if ups.size() == points.size() else Vector3.UP
	var seg: float = points[i].distance_to(points[j])
	var v0: float = (cum[i] + t0 * seg) / 8.0
	var v1: float = (cum[i] + t1 * seg) / 8.0
	var p00 := _pt(i, j, t0, off0, dy0)
	var p01 := _pt(i, j, t0, off1, dy1)
	var p10 := _pt(i, j, t1, off0, dy0)
	var p11 := _pt(i, j, t1, off1, dy1)
	var l0: float = lerpf(line_offset[i], line_offset[j], t0) if line_offset.size() == points.size() else 0.0
	var l1: float = lerpf(line_offset[i], line_offset[j], t1) if line_offset.size() == points.size() else 0.0
	var verts := [p00, p10, p01, p01, p10, p11]
	var uvs := [Vector2(off0 / 8.0, v0), Vector2(off0 / 8.0, v1), Vector2(off1 / 8.0, v0),
		Vector2(off1 / 8.0, v0), Vector2(off0 / 8.0, v1), Vector2(off1 / 8.0, v1)]
	var uv2s := [Vector2(off0, l0), Vector2(off0, l1), Vector2(off1, l0),
		Vector2(off1, l0), Vector2(off0, l1), Vector2(off1, l1)]
	for k in range(6):
		st.set_color(col)
		st.set_normal(up)
		st.set_uv(uvs[k])
		st.set_uv2(uv2s[k])
		st.add_vertex(verts[k])
		faces.append(verts[k])


# ------------------------------------------------------------ run-off

const RUNOFF_NONE := 0
const RUNOFF_GRAVEL := 1
const RUNOFF_ASPHALT := 2

## Per sample, for the left (index 0) and right (index 1) side: what lies
## beyond the kerb (grass, gravel trap or asphalt run-off) and how wide.
var runoff_type: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]
var runoff_width := 0.0


func _derive_runoff() -> void:
	var n := points.size()
	runoff_type = [PackedByteArray(), PackedByteArray()]
	for side in range(2):
		runoff_type[side].resize(n)
		runoff_type[side].fill(RUNOFF_NONE)
	runoff_width = clampf(wall_offset - road_half - KERB_W - 3.0, 0.0, 16.0)
	if style == "city" or runoff_width < 3.0 or surface != "asphalt":
		return
	var gravel_share := 0.3
	if style == "forest":
		gravel_share = 0.65
	elif style == "desert":
		gravel_share = 0.15
	# Corners: runs of samples tighter than ~350 m radius.
	var i := 0
	var corner := 0
	while i < n:
		if absf(curv[i]) < 1.0 / 350.0:
			i += 1
			continue
		var start := i
		var sum := 0.0
		while i < n and absf(curv[i]) >= 1.0 / 350.0:
			sum += curv[i]
			i += 1
		var outside := 1 if sum > 0.0 else 0          # left-hander -> outside is the right
		var h := fposmod(sin(float(corner) * 12.9898 + float(n) * 0.37) * 43758.5453, 1.0)
		var kind := RUNOFF_GRAVEL if h < gravel_share else RUNOFF_ASPHALT
		# From the braking zone to well past the exit, where cars run wide.
		for k in range(start - 20, i + 45):
			runoff_type[outside][posmod(k, n)] = kind
		for k in range(start - 5, i + 10):
			var inside := 1 - outside
			if runoff_type[inside][posmod(k, n)] == RUNOFF_NONE:
				runoff_type[inside][posmod(k, n)] = RUNOFF_ASPHALT if kind == RUNOFF_ASPHALT else RUNOFF_NONE
		corner += 1


## DRS zones on the long straights: [{"detect": idx, "start": idx, "end": idx}]
var drs_zones: Array = []


func _derive_drs() -> void:
	drs_zones.clear()
	var n := points.size()
	if n == 0:
		return
	# Find straight runs (|curvature| < 1/700 m, smoothed), longest first.
	var straight := PackedByteArray()
	straight.resize(n)
	for i in range(n):
		var worst := 0.0
		for k in range(-6, 7, 3):
			worst = maxf(worst, absf(curv[posmod(i + k, n)]))
		straight[i] = 1 if worst < 1.0 / 250.0 else 0
	# Start the scan in a corner so a straight across the line stays whole.
	var first := 0
	while first < n and straight[first] == 1:
		first += 1
	var runs: Array = []
	var i := 0
	while i < n:
		var a := (first + i) % n
		if straight[a] == 0:
			i += 1
			continue
		var run_len := 0
		while i < n and straight[(first + i) % n] == 1:
			run_len += 1
			i += 1
		runs.append([a, run_len])
	runs.sort_custom(func(x, y): return x[1] > y[1])
	for r in runs:
		var length_m: float = r[1] * SPACING
		if length_m < 420.0 or drs_zones.size() >= 3:
			continue
		var start: int = (int(r[0]) + int(70.0 / SPACING)) % n
		var end: int = (int(r[0]) + int(r[1]) - int(50.0 / SPACING)) % n
		var detect: int = posmod(start - int(140.0 / SPACING), n)
		drs_zones.append({"detect": detect, "start": start, "end": end})


## Index of the DRS zone that sample idx is inside, or -1.
func drs_zone_at(idx: int) -> int:
	var n := points.size()
	for z in range(drs_zones.size()):
		var a: int = drs_zones[z]["start"]
		var b: int = drs_zones[z]["end"]
		if posmod(idx - a, n) <= posmod(b - a, n):
			return z
	return -1


## Surface under a point: 0 track (asphalt/kerb/run-off asphalt), 1 grass,
## 2 gravel. Used by the car physics through race.gd.
func surface_at(idx: int, lat: float) -> int:
	var a := absf(lat)
	if a <= road_half + KERB_W + 1.0:
		return 0
	if has_pit_lane and in_pit_lane(idx, lat):
		return 0
	if runoff_type[0].size() == points.size():
		var kind := runoff_type[1 if lat > 0.0 else 0][idx]
		if kind != RUNOFF_NONE and a <= road_half + KERB_W + 1.0 + runoff_width:
			return 2 if kind == RUNOFF_GRAVEL else 0
	return 1


func _build_road() -> void:
	var n := points.size()
	var kerb := _kerb_mask()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The grass verges alongside: drawn with the ground's own material, so
	# they're the same grass (mown stripes and all) as the land beyond, not
	# a band of green paint.
	var gst := SurfaceTool.new()
	gst.begin(Mesh.PRIMITIVE_TRIANGLES)
	var faces := PackedVector3Array()

	# Alpha = material code for the road shader.
	var asphalt := Color(0.25, 0.252, 0.265, 1.0)
	# A rally stage: a loose road (drawn with the gravel trap's grain), no lines.
	var loose := surface != "asphalt"
	if surface == "gravel":
		asphalt = Color(0.5, 0.42, 0.31, 0.66) if style != "desert" else Color(0.72, 0.5, 0.34, 0.66)
	elif surface == "snow":
		asphalt = Color(0.6, 0.64, 0.7, 0.66)       # packed, rutted snow: greyer than the drifts
	var white := Color(0.93, 0.93, 0.93, 0.0)
	var red := Color(0.82, 0.12, 0.09, 0.0)
	var verge := _ground_color().lightened(0.06)
	verge.a = 0.0
	if style == "city":
		verge = Color(0.42, 0.42, 0.44, 0.0)
	var black := Color(0.1, 0.1, 0.1, 0.0)
	var gravel := Color(0.78, 0.69, 0.52, 0.66)
	if style == "desert":
		gravel = Color(0.86, 0.74, 0.55, 0.66)
	var runoff := Color(0.28, 0.283, 0.29, 0.33)
	var green_paint := Color(0.15, 0.32, 0.22, 0.0)      # (the run-off paint: muted, not lime)
	var h := road_half
	var outer := h + KERB_W
	var low := GROUND_Y + 0.012
	# Grass verges from the kerb (or run-off) out to just past the barrier:
	# the driving surface off the road, drawn with the ground material.
	var v_verts := PackedVector3Array()
	var v_norms := PackedVector3Array()
	var have_terrain := not terrain_h.is_empty()

	for i in range(n):
		var j := (i + 1) % n
		var kc: Color = verge
		if kerb[i]:
			kc = red if int(cum[i] / 3.0) % 2 == 0 else white
		if kerb[i]:
			# Kerbs stand proud of the road: a rounded 3.5 cm hump you feel.
			# (Drawn raised; the collision surface stays flat so a kerb
			# never throws a car.)
			var k1 := h + KERB_W * 0.45
			var no_col := PackedVector3Array()
			_band(st, no_col, i, j, -k1, -h, kc, 0.0, 1.0, KERB_RISE, 0.0)
			_band(st, no_col, i, j, -outer, -k1, kc, 0.0, 1.0, 0.0, KERB_RISE)
			_band(st, no_col, i, j, h, k1, kc, 0.0, 1.0, 0.0, KERB_RISE)
			_band(st, no_col, i, j, k1, outer, kc, 0.0, 1.0, KERB_RISE, 0.0)
			for v in [_pt(i, j, 0.0, -outer), _pt(i, j, 1.0, -outer), _pt(i, j, 0.0, -h), _pt(i, j, 0.0, -h), _pt(i, j, 1.0, -outer), _pt(i, j, 1.0, -h),
					_pt(i, j, 0.0, h), _pt(i, j, 1.0, h), _pt(i, j, 0.0, outer), _pt(i, j, 0.0, outer), _pt(i, j, 1.0, h), _pt(i, j, 1.0, outer)]:
				faces.append(v)
		else:
			_band(gst, faces, i, j, -outer, -h, kc)
			_band(gst, faces, i, j, h, outer, kc)
		_band(st, faces, i, j, -h, -h + LINE_W, asphalt if loose else white)
		_band(st, faces, i, j, h - LINE_W, h, asphalt if loose else white)
		for side in [-1.0, 1.0]:
			var kind := RUNOFF_NONE
			if runoff_type[0].size() == n:
				kind = runoff_type[1 if side > 0.0 else 0][i]
			var ramp_col: Color = verge
			if kind == RUNOFF_ASPHALT:
				ramp_col = green_paint
			elif kind == RUNOFF_GRAVEL:
				ramp_col = runoff
			# Short ramp down to the surroundings, so rejoining never catches a step.
			var rst := gst if ramp_col == verge else st
			if side < 0.0:
				_band(rst, faces, i, j, -outer - 1.0, -outer, ramp_col, 0.0, 1.0, low, 0.0)
			else:
				_band(rst, faces, i, j, outer, outer + 1.0, ramp_col, 0.0, 1.0, 0.0, low)
			if kind != RUNOFF_NONE:
				var a := outer + 1.0
				var b := outer + 1.0 + runoff_width
				var col: Color = gravel if kind == RUNOFF_GRAVEL else runoff
				if kind == RUNOFF_ASPHALT:
					# Painted strip next to the kerb, then plain run-off.
					var stripe := 1.8
					if side < 0.0:
						_band(st, faces, i, j, -a - stripe, -a, green_paint, 0.0, 1.0, low, low)
						_band(st, faces, i, j, -b, -a - stripe, col, 0.0, 1.0, low, low)
					else:
						_band(st, faces, i, j, a, a + stripe, green_paint, 0.0, 1.0, low, low)
						_band(st, faces, i, j, a + stripe, b, col, 0.0, 1.0, low, low)
				elif side < 0.0:
					_band(st, faces, i, j, -b, -a, col, 0.0, 1.0, low, low)
				else:
					_band(st, faces, i, j, a, b, col, 0.0, 1.0, low, low)
			if have_terrain:
				var v0 := outer + 1.0 + (runoff_width if kind != RUNOFF_NONE else 0.0)
				var v1 := maxf(wall_at(i, side), wall_at(j, side)) + 2.5
				if v1 > v0:
					# Straight into packed arrays (much faster than SurfaceTool).
					var lift := Vector3(0, low, 0)
					var a0: Vector3 = points[i] + rights[i] * (v0 * side) + lift
					var a1: Vector3 = points[i] + rights[i] * (v1 * side) + lift
					var b0: Vector3 = points[j] + rights[j] * (v0 * side) + lift
					var b1: Vector3 = points[j] + rights[j] * (v1 * side) + lift
					var quad := [a0, b0, a1, a1, b0, b1] if side > 0.0 else [a1, b1, a0, a0, b1, b0]
					for v in quad:
						v_verts.append(v)
						v_norms.append(ups[i])
						faces.append(v)
		if i == 0:
			# Chequered start/finish line: 2 rows x 20 cells.
			var cells := 20
			var w := (2.0 * (h - LINE_W)) / cells
			for row in range(2):
				for c in range(cells):
					var o0 := -h + LINE_W + c * w
					var col: Color = white if (c + row) % 2 == 0 else black
					_band(st, faces, i, j, o0, o0 + w, col, row * 0.5, row * 0.5 + 0.5)
		else:
			_band(st, faces, i, j, -h + LINE_W, h - LINE_W, asphalt)
		# DRS detection and activation lines (white, across the road).
		for z in drs_zones:
			if i == z["detect"] or i == z["start"]:
				_band(st, faces, i, j, -h + LINE_W, h - LINE_W, Color(0.93, 0.93, 0.93, 0.0), 0.3, 0.45, 0.006, 0.006)

	_grid_boxes(st, white)

	var mat := ShaderMaterial.new()
	road_mat = mat
	mat.shader = load("res://shaders/road.gdshader")
	mat.set_shader_parameter("road_half", road_half)
	mat.set_shader_parameter("kerb_w", KERB_W)
	var grain := _noise_texture(0.06, Color(0, 0, 0), Color(1, 1, 1))
	mat.set_shader_parameter("grain", grain)
	# The same grain as a normal map (the road shader's fine bump), built
	# here, synchronously.
	var gimg: Image = (grain.noise as FastNoiseLite).get_seamless_image(256, 256)
	gimg.convert(Image.FORMAT_RGB8)
	gimg.bump_map_to_normal_map(4.8)
	gimg.generate_mipmaps()
	mat.set_shader_parameter("grain_normal", ImageTexture.create_from_image(gimg))

	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var gmi := MeshInstance3D.new()
	gmi.mesh = gst.commit()
	gmi.material_override = _ground_mat
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gmi)
	if have_terrain:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v_verts
		arrays[Mesh.ARRAY_NORMAL] = v_norms
		var cols := PackedColorArray()
		cols.resize(v_verts.size())
		cols.fill(Color(1, 1, 1, 0))       # mown
		arrays[Mesh.ARRAY_COLOR] = cols
		var vmesh := ArrayMesh.new()
		vmesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var vmi := MeshInstance3D.new()
		vmi.mesh = vmesh
		vmi.material_override = _ground_mat
		vmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(vmi)

	var body := StaticBody3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)


## Grid slot k: how far back from the line (m) and how far across. Karts
## line up half as far apart as single-seaters.
func grid_slot(k: int) -> Vector2:
	if boat_course:
		# Boats: two abreast, well apart, a boat and a half between rows.
		return Vector2(10.0 + (k / 2) * 11.0 + (k % 2) * 5.5, (-1.0 if k % 2 == 0 else 1.0) * 5.0)
	var row := 4.0 if kart else 8.0
	var back := row * 0.75 + (k / 2) * row + (k % 2) * row * 0.5
	return Vector2(back, (-1.0 if k % 2 == 0 else 1.0) * minf(road_half * 0.45, 3.2 if not kart else 1.6))


## The starting grid painted on the road: for each slot (where race.gd's
## _grid_pose puts the cars) a white line across in front of the car and
## short lines back along each side of it.
func _grid_boxes(st: SurfaceTool, white: Color) -> void:
	var n := points.size()
	var paint := PackedVector3Array()          # (paint only: not part of the collision surface)
	var lift := 0.006
	for k in 20:
		var g := grid_slot(k)
		var idx := (n - int(g.x / SPACING)) % n
		var side := g.y
		var hw := 0.75 if kart else 1.15
		# The front line, 2.6 m ahead of the car's middle (1.1 for a kart), 0.3 m deep.
		var s0: float = cum[idx] + (1.1 if kart else 2.6)
		var i := idx
		while cum[(i + 1) % n] <= s0 and (i + 1) % n != 0:
			i = (i + 1) % n
		var j := (i + 1) % n
		var seg: float = points[i].distance_to(points[j])
		var t0 := clampf((s0 - cum[i]) / seg, 0.0, 0.85)
		var t1 := minf(t0 + 0.3 / seg, 1.0)
		_band(st, paint, i, j, side - hw, side + hw, white, t0, t1, lift, lift)
		# Side lines, back from the front line.
		for e in [-hw, hw - 0.15]:
			_band(st, paint, idx, (idx + 1) % n, side + e, side + e + 0.15, white, 0.65, 1.0, lift, lift)


# ------------------------------------------------------------ walls

## Barrier offset at sample i on a side (-1 left, +1 right).
func wall_at(i: int, side: float) -> float:
	var n := points.size()
	if wall_left.size() != n:
		return wall_offset
	i = (i % n + n) % n
	return wall_right[i] if side > 0.0 else wall_left[i]


func _derive_walls() -> void:
	var n := points.size()
	var min_off := road_half + KERB_W + 3.0
	var step := 3
	for side in [-1.0, 1.0]:
		var coarse := PackedFloat32Array()
		for i in range(0, n, step):
			var o := wall_offset
			# A barrier point belongs to this stretch only if no centreline is
			# closer to it than its own; otherwise pull it in.
			while o > min_off:
				var p: Vector3 = points[i] + rights[i] * o * side
				if dist_to_centerline(p, o + 2.0) >= o - 0.75:
					break
				o -= 0.5
			# On the inside of a tight corner, well short of its centre: a
			# barrier out near the middle of the bend folds over itself and
			# a car could get through where it does (Lone Star, wide run-off).
			var c := 0.0
			for d in range(-8, 9):
				var cv: float = curv[(i + d + n) % n]
				if side * cv < 0.0:
					c = maxf(c, absf(cv))
			if c > 0.0:
				o = minf(o, maxf(min_off, 0.6 / c))
			coarse.append(maxf(o, min_off))
		# Spread each pull-in to its neighbours, then smooth, so the barrier
		# eases in and out instead of stepping.
		var m := coarse.size()
		var lo := PackedFloat32Array()
		lo.resize(m)
		for k in m:
			var v := coarse[k]
			for d in range(-3, 4):
				v = minf(v, coarse[(k + d + m) % m])
			lo[k] = v
		var out := PackedFloat32Array()
		out.resize(n)
		for i in n:
			var k := i / step
			var acc := 0.0
			for d in range(-2, 3):
				acc += lo[(k + d + m) % m]
			out[i] = minf(acc / 5.0, lo[k] + 1.5)
		if side > 0.0:
			wall_right = out
		else:
			wall_left = out

## Room above a point on a barrier line before another stretch of road
## (a bridge over it), less a margin for the cars up there; INF if none.
func _headroom(at: Vector3) -> float:
	var room := INF
	var reach := road_half + KERB_W + 6.0
	var cx := int(floor(at.x / GRID))
	var cz := int(floor(at.z / GRID))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key := Vector2i(cx + dx, cz + dz)
			if not _grid.has(key):
				continue
			for j in _grid[key]:
				var q: Vector3 = points[j]
				if q.y - at.y > 1.5 and Vector2(q.x - at.x, q.z - at.z).length() < reach:
					room = minf(room, q.y - at.y - 0.6)
	return room


## Invisible collision boxes along both barrier lines (the visible
## barriers are drawn by Trackside).
func _build_walls() -> void:
	var n := points.size()
	var step := 3
	var body := StaticBody3D.new()
	body.set_meta("barrier", true)
	add_child(body)
	for side in [-1.0, 1.0]:
		for i in range(0, n, step):
			var j := (i + step) % n
			var oi := wall_at(i, side)
			var oj := wall_at(j, side)
			var a: Vector3 = points[i] + rights[i] * oi * side
			var b: Vector3 = points[j] + rights[j] * oj * side
			var mid := (a + b) * 0.5
			var dir := b - a
			dir.y = 0
			var length := dir.length()
			if length < 0.1:
				continue
			var basis := Basis.looking_at(-dir / length, Vector3.UP)
			# Thick and tall, so a car at 300 km/h can't step through or hop
			# over it. The face towards the track is where it always was; the
			# extra thickness goes outwards, unless another stretch of track
			# is there.
			var outward: Vector3 = rights[i] * side
			var thick := 2.6
			if dist_to_centerline(mid + outward * 3.2, oi + 4.0) < oi + 2.0:
				thick = 0.8
			# (5 m: a car that hits the wall at 300 km/h can be thrown a few
			# metres up; it must still land on the right side. Under a bridge
			# it stops short of the road above.)
			var height := minf(5.0, _headroom(mid + outward * (thick * 0.5 - 0.35)) - GROUND_Y + 0.3)
			height = maxf(height, 1.2)
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(thick, height, length + 0.6)
			cs.shape = shape
			var centre := mid + outward * (thick * 0.5 - 0.35)
			cs.transform = Transform3D(basis, centre + Vector3.UP * (GROUND_Y + height * 0.5 - 0.3))
			body.add_child(cs)
	# The pit wall: between the track and the pit lane, along the lane.
	if has_pit_lane:
		for i in range(0, n, step):
			var j := (i + step) % n
			var psi := pit_ps(i)
			var psj := pit_ps(j)
			if psi < PIT_ENTRY_LEN or psj > PIT_ENTRY_LEN + PIT_STRAIGHT_LEN or psj < psi:
				continue
			var a: Vector3 = points[i] + rights[i] * pit_off * pit_side
			var b: Vector3 = points[j] + rights[j] * pit_off * pit_side
			var dir := b - a
			dir.y = 0
			var length := dir.length()
			if length < 0.1:
				continue
			var cs := CollisionShape3D.new()
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.8, 3.6, length + 0.6)
			cs.shape = shape
			var outward: Vector3 = rights[i] * pit_side
			cs.transform = Transform3D(Basis.looking_at(-dir / length, Vector3.UP), (a + b) * 0.5 + outward * 0.05 + Vector3.UP * (GROUND_Y + 1.5))
			body.add_child(cs)


# ------------------------------------------------------------ scenery

func _build_scenery() -> void:
	if style == "city":
		_build_city()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in range(points.size()):
		var p: Vector3 = points[i]
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z))
		hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	lo -= Vector2(220, 220)
	hi += Vector2(220, 220)

	var kinds := {"broad": [], "conifer": [], "palm": []}
	var tints := {"broad": [], "conifer": [], "palm": []}
	var attempts := 1500
	if style == "forest":
		attempts = 3000
	elif style == "desert":
		attempts = 260
	# Woods: trees cluster where this noise is high (the Ardennes is nearly
	# all forest; parkland circuits have copses on the hills).
	var woods := FastNoiseLite.new()
	woods.seed = points.size()
	woods.frequency = 1.0 / 180.0
	var wood_cut := -0.35 if style == "forest" else 0.08
	var band := 0
	if style == "forest":
		band = 6500
	elif style == "park" and not terrain_h.is_empty():
		band = 3400
	var total := int((attempts + band) * detail)
	for k in range(total):
		var pos: Vector3
		if k < int(attempts * detail):
			pos = Vector3(rng.randf_range(lo.x, hi.x), GROUND_Y, rng.randf_range(lo.y, hi.y))
		else:
			# Close to the circuit, where they're seen.
			var i := rng.randi() % points.size()
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			pos = points[i] + rights[i] * side * (wall_offset + rng.randf_range(10.0, 230.0))
			if woods.get_noise_2d(pos.x, pos.z) < wood_cut:
				continue
		var wild := wildness(pos.x, pos.z)
		if wild < 0.0:
			if dist_to_centerline(pos, wall_offset + 14.0) < wall_offset + 7.0:
				continue
		elif wild <= 0.0:
			continue                   # the mown shelf by the track (wall + 10 m)
		pos.y = ground_height(pos.x, pos.z) - 0.25
		if is_water(pos.x, pos.z):
			continue
		# Stands and pits are all on the shelf, so only check nearby trees.
		if wild < 0.99 and _reserved(pos, 4.0):
			continue
		var kind := "broad"
		match style:
			"forest":
				kind = "conifer" if rng.randf() < 0.75 else "broad"
			"desert":
				kind = "palm"
			_:
				kind = "broad" if rng.randf() < 0.7 else "conifer"
		var sc := rng.randf_range(0.8, 1.45)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.15), sc))
		kinds[kind].append(Transform3D(b, pos))
		var cell := Vector2i(floori(pos.x / TREE_CELL), floori(pos.z / TREE_CELL))
		tree_tops[cell] = maxf(float(tree_tops.get(cell, -INF)), pos.y + (13.0 if kind == "conifer" else 10.0) * sc)
		var g := rng.randf()
		tints[kind].append(Color(0.85 + 0.25 * g, 0.9 + 0.15 * g, 0.8 + 0.2 * rng.randf()))
	# Hedgerows and tree lines across the land (field edges, lanes): rows of
	# big trees close together, so the countryside reads as fields and woods
	# rather than trees dotted about.
	if (style == "park" or style == "forest") and not OS.has_feature("web"):
		var rows := int(26 * detail) if style == "park" else int(14 * detail)
		for r in rows:
			var a := Vector2(rng.randf_range(lo.x, hi.x), rng.randf_range(lo.y, hi.y))
			var ang := rng.randf() * TAU
			var dir := Vector2(cos(ang), sin(ang))
			var length := rng.randf_range(260.0, 900.0)
			var t := 0.0
			while t < length:
				t += rng.randf_range(5.5, 9.0)
				var bend := sin(t / 140.0 + r) * 18.0
				var q := a + dir * t + Vector2(-dir.y, dir.x) * bend
				var pos := Vector3(q.x, 0.0, q.y)
				var wild := wildness(pos.x, pos.z)
				if wild < 0.0:
					if dist_to_centerline(pos, wall_offset + 14.0) < wall_offset + 7.0:
						continue
				elif wild <= 0.0:
					continue
				if is_water(pos.x, pos.z):
					continue
				pos.y = ground_height(pos.x, pos.z) - 0.25
				if wild < 0.99 and _reserved(pos, 4.0):
					continue
				var kind := "broad" if rng.randf() < (0.85 if style == "park" else 0.4) else "conifer"
				var sc := rng.randf_range(1.0, 1.6)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.9, 1.2), sc))
				kinds[kind].append(Transform3D(b, pos))
				var cell := Vector2i(floori(pos.x / TREE_CELL), floori(pos.z / TREE_CELL))
				tree_tops[cell] = maxf(float(tree_tops.get(cell, -INF)), pos.y + (13.0 if kind == "conifer" else 10.0) * sc)
				var g := rng.randf()
				tints[kind].append(Color(0.8 + 0.25 * g, 0.86 + 0.18 * g, 0.75 + 0.2 * rng.randf()))
	for kind in kinds:
		if kinds[kind].is_empty():
			continue
		# (Leaf cards only with the high graphics setting.)
		_chunked_multimesh(_tree_mesh(kind, detail >= 0.99), kinds[kind], tints[kind], _tree_mesh(kind + "_far"))


## True if pos is inside (or within margin of) any reserved scenery box.
func _reserved(pos: Vector3, margin: float) -> bool:
	for box in scenery_boxes:
		var xf: Transform3D = box["xf"]
		var size: Vector3 = box["size"]
		var local := xf.affine_inverse() * pos
		if absf(local.x) < size.x * 0.5 + margin and absf(local.z) < size.z * 0.5 + margin:
			return true
	return false


static var _tree_cache := {}

## Low-poly tree models: broadleaf, conifer, palm (vertex-coloured, ~150 tris).
static func _tree_mesh(kind: String, leaves := true) -> ArrayMesh:
	var key := kind if leaves else kind + "|bare"
	if _tree_cache.has(key):
		return _tree_cache[key]
	var st := MeshKit.new_tool()
	var cards: Array = []
	var up := Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3.ZERO)   # lathe axis X -> Y
	var bark := Color(0.33, 0.24, 0.16)
	match kind:
		"broad":
			MeshKit.lathe(st, [Vector2(0.0, 0.32), Vector2(2.6, 0.22), Vector2(3.4, 0.12)], 6, bark, up)
			var leaf := Color(0.19, 0.34, 0.12)
			# Branches into a lumpy crown of several clumps, darker underneath.
			for b in [Vector3(1.1, 3.6, 0.5), Vector3(-0.9, 3.8, -0.7), Vector3(0.2, 4.4, 1.0)]:
				MeshKit.tube(st, [Vector3(0, 2.4, 0), b], 0.1, 4, bark)
			var clumps := [[Vector3(0, 4.7, 0), Vector3(2.5, 2.1, 2.5), leaf], [Vector3(1.3, 3.9, 0.6), Vector3(1.8, 1.5, 1.8), leaf.darkened(0.08)],
				[Vector3(-1.1, 4.1, -0.9), Vector3(1.9, 1.6, 1.9), leaf.lightened(0.04)], [Vector3(-0.2, 6.1, 0.3), Vector3(1.6, 1.3, 1.6), leaf.lightened(0.1)],
				[Vector3(0.6, 5.3, -1.3), Vector3(1.4, 1.2, 1.4), leaf]]
			var seed := 1
			for cl in clumps:
				# The solid crown sits a little inside the leaves.
				_canopy(st, cl[0], cl[1] * (0.86 if leaves else 1.0), (cl[2] as Color).darkened(0.12 if leaves else 0.0), seed)
				_leaf_cards(cards, cl[0], cl[1], Vector3(0, 4.9, 0), cl[2], 4, seed)
				seed += 1
		"conifer":
			MeshKit.lathe(st, [Vector2(0.0, 0.25), Vector2(1.6, 0.18)], 6, bark, up)
			var needle := Color(0.09, 0.2, 0.1)
			# Drooping tiers with ragged edges (a lathe per tier, 11 sides).
			for tier in range(5):
				var y0 := 1.0 + tier * 1.65
				var r := 2.7 - tier * 0.48
				var col := needle.lightened(tier * 0.05)
				MeshKit.lathe(st, [Vector2(y0 - 0.25, r * 0.92), Vector2(y0 + 0.4, r * 0.76), Vector2(y0 + 2.6, 0.05)], 8, col.darkened(0.1), up)
				MeshKit.lathe(st, [Vector2(y0 - 0.25, 0.1), Vector2(y0 - 0.25, r * 0.92)], 8, col.darkened(0.35), up)
				# Drooping boughs round the tier's edge: ragged, see-through.
				for b in 6:
					var ang := TAU * (b + 0.5 * (tier % 2)) / 6.0
					var out := Vector3(cos(ang), 0, sin(ang))
					var c := Vector3(0, y0 + 0.55, 0) + out * r * 0.62
					_card(cards, c, out.lerp(Vector3.UP, 0.55).normalized(), out, Vector2(r * 1.15, r * 0.9), col.lightened(0.05), Vector3(0, y0 + 1.5, 0), 1)
		"palm":
			var path := []
			for k in range(8):
				var t := k / 7.0
				path.append(Vector3(sin(t * 1.4) * 0.9, t * 7.5, 0))
			MeshKit.tube(st, path, 0.22, 6, Color(0.45, 0.36, 0.24))
			var crown: Vector3 = path[path.size() - 1]
			var frond := Color(0.25, 0.42, 0.14)
			for k in range(8):
				var ang := TAU * k / 8.0
				var dir := Vector3(cos(ang), 0, sin(ang))
				var prev := crown
				for seg in range(4):
					var t := (seg + 1) / 4.0
					var p2: Vector3 = crown + dir * (t * 3.6) + Vector3(0, 0.6 * t - 1.8 * t * t, 0)
					var side := dir.cross(Vector3.UP) * (0.45 * (1.0 - t * 0.6))
					MeshKit._quad(st, prev - side, p2 - side, p2 + side, prev + side, frond)
					MeshKit._quad(st, prev + side, p2 + side, p2 - side, prev - side, frond.darkened(0.15))
					prev = p2
		# Far versions (~1/10 the triangles), shown beyond ~260 m.
		"broad_far":
			MeshKit.ellipsoid(st, Vector3(0, 5.1, 0), Vector3(2.9, 2.8, 2.9), 5, Color(0.16, 0.3, 0.1))
			MeshKit.lathe(st, [Vector2(0.0, 0.3), Vector2(2.6, 0.2)], 3, bark, up)
		"conifer_far":
			MeshKit.lathe(st, [Vector2(0.6, 2.6), Vector2(4.0, 1.7), Vector2(9.6, 0.05)], 5, Color(0.08, 0.19, 0.09), up)
		"palm_far":
			MeshKit.lathe(st, [Vector2(0.0, 0.22), Vector2(7.3, 0.18)], 3, Color(0.45, 0.36, 0.24), up)
			MeshKit.lathe(st, [Vector2(6.0, 3.4), Vector2(7.8, 0.3)], 5, Color(0.25, 0.42, 0.14), up)
	var mesh := MeshKit.finish(st)
	mesh.surface_set_material(0, _foliage_material())
	if not cards.is_empty() and leaves:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = cards[0]
		arrays[Mesh.ARRAY_NORMAL] = cards[1]
		arrays[Mesh.ARRAY_TEX_UV] = cards[2]
		arrays[Mesh.ARRAY_COLOR] = cards[3]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(1, _leaf_material())
	_tree_cache[key] = mesh
	return mesh


## Leaf cards round a clump of the crown (centre, radii): quads facing out
## at random angles, lit as if part of a round crown (their normals point
## away from the middle of the tree), so the crown is ragged and soft.
static func _leaf_cards(cards: Array, centre: Vector3, radii: Vector3, tree_mid: Vector3, col: Color, count: int, seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919
	for k in count:
		var u := rng.randf() * TAU
		var v := rng.randf_range(-0.35, 1.0)          # mostly the top and sides
		var dir := Vector3(cos(u) * sqrt(1.0 - v * v), v, sin(u) * sqrt(1.0 - v * v))
		var c := centre + dir * radii * 0.72
		var face := (dir + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.6), rng.randf_range(-0.6, 0.6))).normalized()
		var up := Vector3.UP.rotated(face, rng.randf_range(-0.8, 0.8)) if absf(face.y) < 0.95 else Vector3.FORWARD
		var s := radii.x * rng.randf_range(1.15, 1.5)
		_card(cards, c, face, up, Vector2(s, s), col.lightened(rng.randf_range(-0.06, 0.1)), tree_mid, 0)
	# One across the middle each way, so the crown is never see-through.
	_card(cards, centre, Vector3(1, 0, 0.2).normalized(), Vector3.UP, Vector2(radii.x * 1.8, radii.y * 1.8), col.darkened(0.05), tree_mid, 0)
	_card(cards, centre, Vector3(-0.2, 0, 1).normalized(), Vector3.UP, Vector2(radii.x * 1.8, radii.y * 1.8), col.darkened(0.05), tree_mid, 0)


## One leaf card (two triangles). half = 0: broadleaf texture (left half of
## the atlas), 1: conifer bough (right half).
static func _card(cards: Array, c: Vector3, face: Vector3, up: Vector3, size: Vector2, col: Color, tree_mid: Vector3, half: int) -> void:
	if cards.is_empty():
		cards.append_array([PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray()])
	var right := up.cross(face).normalized()
	var upv := face.cross(right).normalized()
	var hx := right * size.x * 0.5
	var hy := upv * size.y * 0.5
	var corners := [c - hx - hy, c + hx - hy, c + hx + hy, c - hx + hy]
	var u0 := 0.5 * half
	var uvs := [Vector2(u0, 1), Vector2(u0 + 0.5, 1), Vector2(u0 + 0.5, 0), Vector2(u0, 0)]
	# (Packed arrays are values: take them out, add, put them back.)
	var vs: PackedVector3Array = cards[0]
	var ns: PackedVector3Array = cards[1]
	var ts: PackedVector2Array = cards[2]
	var cs: PackedColorArray = cards[3]
	for k in [0, 1, 2, 0, 2, 3]:
		var p: Vector3 = corners[k]
		vs.append(p)
		# Normals from the middle of the crown, tipped towards the card's face.
		ns.append(((p - tree_mid).normalized() * 0.75 + face * 0.25).normalized())
		ts.append(uvs[k])
		cs.append(col)
	cards[0] = vs
	cards[1] = ns
	cards[2] = ts
	cards[3] = cs


static var _leaf_mat: StandardMaterial3D

static func _leaf_material() -> StandardMaterial3D:
	if _leaf_mat != null:
		return _leaf_mat
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.albedo_texture = _leaf_texture()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.45
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# Light comes through the leaves a little.
	m.backlight_enabled = true
	m.backlight = Color(0.22, 0.3, 0.1)
	_leaf_mat = m
	return m


static var _leaf_tex: ImageTexture

## Atlas of two halves: a clump of broad leaves, and a conifer bough (a
## stem with needles either side). Shades of grey-green to tint with the
## vertex colour; the leaves are lighter on top.
static func _leaf_texture() -> ImageTexture:
	if _leaf_tex != null:
		return _leaf_tex
	var w := 256
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	# Broad leaves: small ellipses scattered over a rough disc, the outer
	# ones sparser.
	for k in 900:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 60.0
		if r > 46.0 and rng.randf() < 0.75:
			continue
		var cx := 64.0 + cos(a) * r
		var cy := 64.0 + sin(a) * r * 0.92
		var lit := 0.55 + 0.45 * (1.0 - (cy - 4.0) / 120.0) + rng.randf_range(-0.15, 0.2)
		_leaf_blob(img, cx, cy, rng.randf_range(2.6, 4.6), rng.randf_range(1.4, 2.4), rng.randf() * PI, lit, 0, w)
	# Conifer bough: needles along a drooping stem, either side.
	for k in 1400:
		var t := rng.randf()
		var sx := 128.0 + 8.0 + t * 112.0
		var sy := 30.0 + t * t * 60.0
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		var len := (1.0 - t * 0.6) * rng.randf_range(10.0, 26.0)
		var ang := PI * 0.5 + side * rng.randf_range(0.5, 1.1) + t * 0.4
		var d := rng.randf() * len
		var lit := 0.6 + 0.4 * (1.0 - float(side > 0)) + rng.randf_range(-0.15, 0.15)
		_leaf_blob(img, sx + cos(ang) * d, sy + sin(ang) * d * side, rng.randf_range(1.6, 3.2), 0.9, ang, lit, 128, w)
	img.generate_mipmaps()
	_leaf_tex = ImageTexture.create_from_image(img)
	return _leaf_tex


static func _leaf_blob(img: Image, cx: float, cy: float, rx: float, ry: float, ang: float, lit: float, x_lo: int, w: int) -> void:
	var c := cos(ang)
	var s := sin(ang)
	var r := int(ceil(maxf(rx, ry))) + 1
	var g := clampf(lit, 0.25, 1.3)
	var col := Color(g * 0.95, g, g * 0.82, 1.0).clamp()
	for y in range(int(cy) - r, int(cy) + r + 1):
		if y < 0 or y >= img.get_height():
			continue
		for x in range(int(cx) - r, int(cx) + r + 1):
			if x < x_lo or x >= x_lo + 128 or x >= w:
				continue
			var dx := x - cx
			var dy := y - cy
			var u := (dx * c + dy * s) / rx
			var v := (-dx * s + dy * c) / ry
			if u * u + v * v <= 1.0:
				img.set_pixel(x, y, col.darkened(0.25 * (u * u + v * v)))


static var _foliage_mat: StandardMaterial3D
static var _foliage_imgs: Array = []

## Leaves: a speckled clump texture with bumps, mapped without UVs, so the
## low-poly crowns read as foliage rather than smooth balls.
static func _foliage_material() -> StandardMaterial3D:
	if _foliage_mat != null:
		return _foliage_mat
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = 0.92
	# Built here, synchronously (a NoiseTexture2D would build on a thread).
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.09
	noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	var img: Image = noise.get_seamless_image(128, 128)
	img.convert(Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var v := img.get_pixel(x, y).r
			var g := lerpf(1.25, 0.55, v)
			img.set_pixel(x, y, Color(g, g * 1.04, g * 0.88).clamp())
	img.generate_mipmaps()
	mat.albedo_texture = ImageTexture.create_from_image(img)
	# (No normal map: with triplanar mapping it costs six texture reads per
	# leaf pixel; the shaded texture alone reads as leaves.)
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(0.7, 0.7, 0.7)
	_foliage_mat = mat
	return mat


## A lumpy clump of leaves: an ellipsoid pushed in and out by noise, shaded
## darker underneath and inside.
static func _canopy(st: SurfaceTool, centre: Vector3, radii: Vector3, col: Color, seed: int) -> void:
	# (Coarse: the leaf cards round it give the crown its outline.)
	var seg := 7
	var rows := 4
	var pts := []
	for i in rows + 1:
		var v := PI * i / rows - PI / 2
		var ring := []
		for k in seg:
			var u := TAU * k / seg
			var dir := Vector3(cos(v) * cos(u), sin(v), cos(v) * sin(u))
			var bump := 1.0 + 0.16 * sin(u * 3.0 + seed * 1.7) * cos(v * 2.0 + seed) + 0.1 * sin(u * 5.0 - seed + v * 3.0)
			ring.append(centre + dir * radii * bump)
		pts.append(ring)
	for i in rows:
		for k in seg:
			var a: Vector3 = pts[i][k]
			var b: Vector3 = pts[i][(k + 1) % seg]
			var c: Vector3 = pts[i + 1][(k + 1) % seg]
			var d: Vector3 = pts[i + 1][k]
			var shade := 0.55 + 0.45 * float(i) / rows
			MeshKit._quad(st, a, b, c, d, Color(col.r * shade, col.g * shade, col.b * shade))


## MultiMeshes grouped by 150 m cells, so distant groups can be culled; with
## a far mesh, near cells draw the full model and far cells the cheap one.
func _chunked_multimesh(mesh: Mesh, xforms: Array, cols: Array, far_mesh: Mesh = null) -> void:
	var cell := 150.0 if far_mesh != null else 300.0
	if OS.has_feature("web"):
		cell *= 4.0                    # (WebGL drew nothing at all with too many of them)
	var cells := {}
	for k in range(xforms.size()):
		var p: Vector3 = xforms[k].origin
		var key := Vector2i(int(floor(p.x / cell)), int(floor(p.z / cell)))
		if not cells.has(key):
			cells[key] = []
		cells[key].append(k)
	for key in cells:
		var idxs: Array = cells[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = idxs.size()
		for q in range(idxs.size()):
			mm.set_instance_transform(q, xforms[idxs[q]])
			mm.set_instance_color(q, cols[idxs[q]])
		var reach := 1100.0 if style != "forest" else 900.0
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = reach if far_mesh == null else 270.0
		mmi.visibility_range_end_margin = 100.0 if far_mesh == null else 20.0
		add_child(mmi)
		if far_mesh != null:
			var lo := MultiMesh.new()
			lo.transform_format = MultiMesh.TRANSFORM_3D
			lo.use_colors = true
			lo.mesh = far_mesh
			lo.instance_count = idxs.size()
			for q in range(idxs.size()):
				lo.set_instance_transform(q, mm.get_instance_transform(q))
				lo.set_instance_color(q, mm.get_instance_color(q))
			var far := MultiMeshInstance3D.new()
			far.multimesh = lo
			far.visibility_range_begin = 270.0
			far.visibility_range_begin_margin = 20.0
			far.visibility_range_end = reach
			far.visibility_range_end_margin = 80.0
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(far)


func _multimesh(mesh: Mesh, xforms: Array[Transform3D], cols: Array, base: Color, material: Material = null) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not cols.is_empty()
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for k in range(xforms.size()):
		mm.set_instance_transform(k, xforms[k])
		if mm.use_colors:
			mm.set_instance_color(k, cols[k])
	var mat := StandardMaterial3D.new()
	mat.albedo_color = base
	mat.vertex_color_use_as_albedo = mm.use_colors
	mat.roughness = 0.95
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material if material != null else mat
	add_child(mmi)


## Street circuit: apartment blocks and hotels right behind the barriers.
func _build_city() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var n := points.size()
	var xforms: Array[Transform3D] = []
	var cols: Array[Color] = []
	var have_ground := not terrain_h.is_empty()
	var palette := [Color(0.93, 0.88, 0.78), Color(0.95, 0.8, 0.62), Color(0.86, 0.72, 0.6),
		Color(0.9, 0.9, 0.88), Color(0.98, 0.86, 0.7), Color(0.8, 0.74, 0.7)]
	# Rows of blocks: the front row right behind the barriers, then two more
	# behind it (a city, not a single street), where the land allows.
	for row in 3:
		for side in [-1.0, 1.0]:
			var i := row * 7
			var back := 0.0 if row == 0 else 34.0 * row + rng.randf_range(-4.0, 4.0)
			while i < n:
				var w := rng.randf_range(14.0, 30.0)
				var depth := rng.randf_range(14.0, 26.0)
				var h := rng.randf_range(12.0, 48.0) * (1.0 + 0.15 * row)
				var p: Vector3 = points[i] + rights[i] * side * (wall_offset + 2.5 + back + depth * 0.5)
				var b := Basis.looking_at(-htangents[i], Vector3.UP)
				var foot := Transform3D(b, p)
				var beyond: Vector3 = points[i] + rights[i] * side * (wall_offset + back + depth + 30.0)
				var seaside := is_water(beyond.x, beyond.z) or is_water(p.x, p.z)
				if not seaside and footprint_clear(foot, Vector3(depth, h, w), wall_offset - road_half - KERB_W + 1.5) and not _reserved(p, maxf(w, depth) * 0.5):
					# On a hillside: stand on the lowest corner, rise above the highest.
					var g := INF
					var gt := -INF
					for c in [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(-0.5, 0, 0.5), Vector3(0.5, 0, 0.5)]:
						var q: Vector3 = foot * Vector3(c.x * depth, 0, c.z * w)
						var gh := ground_height(q.x, q.z) if have_ground else p.y + GROUND_Y
						g = minf(g, minf(gh, p.y + GROUND_Y))
						gt = maxf(gt, gh)
					var tall := h + maxf(gt - g, 0.0)
					xforms.append(Transform3D(Basis(b.x * depth, b.y * tall, b.z * w), Vector3(p.x, g - 0.5 + tall * 0.5, p.z)))
					cols.append(palette[rng.randi() % palette.size()])
					scenery_boxes.append({"xf": foot, "size": Vector3(depth, h, w)})
				i += int(w / SPACING) + 1
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var facade := ShaderMaterial.new()
	facade.shader = load("res://shaders/building.gdshader")
	facade.set_shader_parameter("night", 1.0 if night else 0.0)
	_multimesh(box, xforms, cols, Color.WHITE, facade)


## True if a box (unscaled transform + size) stays clear of the road and
## kerbs everywhere on its footprint, by at least `margin` metres.
## pit: the pit buildings themselves may stand by the pit lane.
func footprint_clear(xf: Transform3D, size: Vector3, margin := 1.0, pit := false) -> bool:
	var limit := road_half + KERB_W + margin
	var nx := maxi(2, int(size.x / 4.0))
	var nz := maxi(2, int(size.z / 4.0))
	for ix in range(nx + 1):
		for iz in range(nz + 1):
			var local := Vector3(size.x * (float(ix) / nx - 0.5), 0.0, size.z * (float(iz) / nz - 0.5))
			var p := xf * local
			if dist_to_centerline(p, limit + 2.0) < limit:
				return false
			if has_pit_lane and not pit and in_pit_area(p, margin):
				return false
	return true


# ------------------------------------------------------------ pit lane

func pit_total() -> float:
	return PIT_ENTRY_LEN + PIT_STRAIGHT_LEN + PIT_EXIT_LEN


## Distance along the pit lane for a centreline distance (negative before
## the entry; past pit_total() after the exit).
func pit_ps_at(s: float) -> float:
	var d := fposmod(s - pit_s0, total_length)
	return d - total_length if d > total_length * 0.5 else d


func pit_ps(i: int) -> float:
	return pit_ps_at(cum[(i % points.size() + points.size()) % points.size()])


## pit_ps for a position (to the centimetre, not the nearest sample).
func pit_ps_of(p: Vector3, i: int) -> float:
	var k := (i % points.size() + points.size()) % points.size()
	return pit_ps_at(cum[k] + (p - points[k]).dot(tangents[k]))


## Unsigned lateral of the middle of the lane cars drive along.
func pit_lane_lat(ps: float) -> float:
	var edge := road_half - 1.6
	var lane := pit_off + 3.6
	if ps <= 0.0:
		return edge
	if ps < PIT_ENTRY_LEN:
		return lerpf(edge, lane, _smoother(ps / PIT_ENTRY_LEN))
	var x := ps - PIT_ENTRY_LEN - PIT_STRAIGHT_LEN
	if x <= 0.0:
		return lane
	if x < PIT_EXIT_LEN:
		return lerpf(lane, edge, _smoother(x / PIT_EXIT_LEN))
	return edge


## Unsigned lateral of the box lane in front of the garages.
func pit_box_lat() -> float:
	return pit_off + 9.2


## Unsigned [inner, outer] edges of the pit tarmac at ps.
func pit_tarmac(ps: float) -> Vector2:
	if ps >= PIT_ENTRY_LEN and ps <= PIT_ENTRY_LEN + PIT_STRAIGHT_LEN:
		return Vector2(pit_off + 0.6, pit_off + 11.0)
	var c := pit_lane_lat(ps)
	return Vector2(c - 4.4, c + 4.0)


func in_pit_lane(idx: int, lat: float) -> bool:
	if signf(lat) != pit_side:
		return false
	var ps := pit_ps(idx)
	if ps < 0.0 or ps > pit_total():
		return false
	var t := pit_tarmac(ps)
	return absf(lat) >= t.x - 0.8 and absf(lat) <= t.y + 0.8


## True if a point is on (or within margin of) the pit lane or its roads.
func in_pit_area(p: Vector3, margin := 1.0) -> bool:
	var i := nearest_index(p)
	var ps := pit_ps(i)
	if ps < -margin or ps > pit_total() + margin:
		return false
	var lat := lateral(p, i)
	if signf(lat) != pit_side:
		return false
	var t := pit_tarmac(clampf(ps, 0.0, pit_total()))
	return absf(lat) >= minf(t.x, road_half + KERB_W) - margin and absf(lat) <= t.y + margin


static func _smoother(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * x * (x * (x * 6.0 - 15.0) + 10.0)


## Puts the pit lane beside the main straight on whichever side has room:
## pushes that side's barrier out round it (so the entry and exit roads and
## the lane are driveable and the ground is cut flat for them), and records
## the team boxes. Street circuits keep their pits on the straight itself.
func _plan_pit_lane() -> void:
	has_pit_lane = false
	if total_length < 1500.0 or kart or surface != "asphalt":
		return                  # (karting has no pit stops)
	var n := points.size()
	pit_off = wall_offset
	# Longest lane that fits, the line about two-thirds of the way along it.
	var fitted := false
	for straight in [440.0, 380.0, 320.0, 270.0]:
		for frac in [0.6, 0.45, 0.75, 0.3, 0.85]:
			for roads in [130.0, 100.0]:
				PIT_STRAIGHT_LEN = straight
				PIT_BEFORE_LINE = straight * frac
				PIT_ENTRY_LEN = roads
				PIT_EXIT_LEN = roads
				pit_s0 = fposmod(-PIT_BEFORE_LINE - PIT_ENTRY_LEN, total_length)
				for side in [-1.0, 1.0]:
					pit_side = side
					if _pit_fits(side):
						fitted = true
						break
				if fitted:
					break
			if fitted:
				break
		if fitted:
			break
	if not fitted:
		pit_side = 1.0
		return
	has_pit_lane = true
	pit_reason = ""
	# Barrier: out round the roads and the lane (the garages' fronts along it).
	var arr := wall_right if pit_side > 0.0 else wall_left
	var target := PackedFloat32Array()
	target.resize(n)
	for i in n:
		target[i] = arr[i]
		var ps := pit_ps(i)
		if ps < -24.0 or ps > pit_total() + 24.0:
			continue
		var t := pit_tarmac(clampf(ps, 0.0, pit_total()))
		var want := t.y + 0.9
		if ps >= PIT_ENTRY_LEN and ps <= PIT_ENTRY_LEN + PIT_STRAIGHT_LEN:
			want = pit_off + 12.2
		target[i] = maxf(arr[i], want)
	for i in n:
		var acc := 0.0
		for d in range(-3, 4):
			acc = maxf(acc, target[(i + d + n) % n])
		arr[i] = acc
	if pit_side > 0.0:
		wall_right = arr
	else:
		wall_left = arr
	# Team boxes: garages are GARAGE_LEN long from the lane's start, the team
	# colours repeating; each team uses its garage nearest the start that
	# leaves room to slow down first.
	pit_boxes.clear()
	var g := 0
	while (g + 1) * GARAGE_LEN <= PIT_STRAIGHT_LEN:
		var ps := PIT_ENTRY_LEN + (g + 0.5) * GARAGE_LEN
		var team := g % 10
		if ps > PIT_ENTRY_LEN + 40.0 and ps < PIT_ENTRY_LEN + PIT_STRAIGHT_LEN - 60.0 and not pit_boxes.has(team):
			pit_boxes[team] = ps
		g += 1
	# Keep trees and props off it.
	var step := 6
	for i in range(0, n, step):
		var ps := pit_ps(i)
		if ps < 0.0 or ps > pit_total():
			continue
		var t := pit_tarmac(ps)
		var inner := maxf(t.x, road_half + KERB_W + 0.5)
		var mid := (inner + t.y) * 0.5
		scenery_boxes.append({"xf": Transform3D(Basis.looking_at(-htangents[i], Vector3.UP), points[i] + rights[i] * pit_side * mid),
			"size": Vector3(t.y - inner + 2.0, 3.0, step * SPACING + 2.0), "overhead": false, "pit": true, "lane": true})


func _pit_fits(side: float) -> bool:
	var n := points.size()
	var orig := wall_right if side > 0.0 else wall_left
	var total := pit_total()
	for i in range(0, n, 2):
		var ps := pit_ps(i)
		if ps < -10.0 or ps > total + 10.0:
			continue
		var straight := ps >= PIT_ENTRY_LEN and ps <= PIT_ENTRY_LEN + PIT_STRAIGHT_LEN
		var t := pit_tarmac(clampf(ps, 0.0, total))
		var reach := (pit_off + 12.0 + GARAGE_DEPTH + 1.0) if straight else (t.y + 4.0)
		# The lane's offset can't fold over on the inside of a bend.
		var inside := (curv[i] < 0.0 and side > 0.0) or (curv[i] > 0.0 and side < 0.0)
		if inside and absf(curv[i]) * reach > 0.6:
			pit_reason = "bend at ps %.0f (r %.0f m)" % [ps, 1.0 / maxf(absf(curv[i]), 1e-6)]
			return false
		# Along the lane the barrier must be the full distance out (the pit
		# wall) and nothing else may be nearer than this stretch of track.
		if straight and orig[i] < pit_off - 0.5:
			pit_reason = "barrier pulled in at ps %.0f (%.1f)" % [ps, orig[i]]
			return false
		for lat in [t.y + 1.0, reach]:
			var p: Vector3 = points[i] + rights[i] * side * lat
			if dist_to_centerline(p, lat + 3.0) < lat - 1.0:
				pit_reason = "other track near ps %.0f at %.0f m" % [ps, lat]
				return false
	return true


# ------------------------------------------------------------ racing line

func _derive_line() -> void:
	var n := points.size()
	if line_offset.size() != n:
		_optimise_line()
	line_points.resize(n)
	for i in range(n):
		line_points[i] = points[i] + rights[i] * line_offset[i]
	line_curv.resize(n)
	var k := 6
	for i in range(n):
		var a: Vector3 = line_points[(i - k + n) % n]
		var b: Vector3 = line_points[i]
		var c: Vector3 = line_points[(i + k) % n]
		var t1 := (b - a).normalized()
		var t2 := (c - b).normalized()
		var ang := atan2(t1.cross(t2).y, t1.dot(t2))
		# The two chords' midpoints are k samples apart, so the heading
		# changes by `ang` over k * SPACING metres.
		line_curv[i] = ang / (k * SPACING)
	# Plan speeds for the tightest point nearby, so noise in the data can't
	# make a corner look briefly straight (and the AI accelerate mid-corner).
	line_curv_safe.resize(n)
	var span := 8
	for i in range(n):
		var m := 0.0
		for j in range(-span, span + 1):
			m = maxf(m, absf(line_curv[(i + j + n) % n]))
		line_curv_safe[i] = m


## Same algorithm as tools/racing_line.py, for tracks defined in code.
func _optimise_line() -> void:
	var n := points.size()
	var w := maxf(0.0, road_half - line_margin)
	var off := PackedFloat32Array()
	off.resize(n)
	off.fill(0.0)
	var line := PackedVector3Array()
	line.resize(n)
	var scales := [3, 6, 12, 24]
	for it in range(400):
		var k: int = scales[it % scales.size()]
		for i in range(n):
			line[i] = points[i] + rights[i] * off[i]
		var nxt := off.duplicate()
		for i in range(n):
			var m: Vector3 = (-line[(i - 2 * k + n * 2) % n] + 4.0 * line[(i - k + n) % n]
				+ 4.0 * line[(i + k) % n] - line[(i + 2 * k) % n]) / 6.0
			var target := (m - points[i]).dot(rights[i])
			nxt[i] = clampf(off[i] + 0.6 * (target - off[i]), -w, w)
		off = nxt
	for _pass in range(20):
		var sm := off.duplicate()
		for i in range(n):
			sm[i] = clampf((off[(i - 1 + n) % n] + 2.0 * off[i] + off[(i + 1) % n]) * 0.25, -w, w)
		off = sm
	line_offset = off


## Fastest speed (m/s) at every sample for a car following the racing line:
## corner limits from tyre grip plus downforce, then braking zones worked
## backwards from each corner. Cached per car.
## centre = true: the same for a car driving the middle of the road
## (tighter than the racing line), used by brake assist when you're off-line.
## A flying lap's time (s) for a car driven at `pace` of its cornering
## and braking limits: the speed profile, plus how fast it can actually
## accelerate out of each corner (power, traction and drag).
func lap_estimate(spec: Dictionary, pace := 1.0) -> float:
	var prof := speed_profile(spec)
	var n := prof.size()
	var m := float(spec["mass"])
	var p := float(spec["power"])
	var f_max := float(spec["max_drive_force"])
	var drag := float(spec["drag"])
	# Start the lap at the speed it would really carry over the line.
	var v := prof[n - 1] * pace
	for _loop in 2:
		var t := 0.0
		for i in n:
			var cap := prof[i] * pace
			var a := (minf(f_max, p / maxf(v, 1.0)) - drag * v * v) / m
			v = minf(sqrt(maxf(v * v + 2.0 * maxf(a, 0.0) * SPACING, 0.0)), cap)
			t += SPACING / maxf(v, 3.0)
		if _loop == 1:
			return t
	return 0.0


## Seconds from sample a to sample b (round the lap) at the car's limit,
## arriving at a at v0 m/s; `grip` scales the corners and the braking (a wet
## track). The driving school's medal times start from this.
func segment_time(spec: Dictionary, a: int, b: int, v0: float, grip := 1.0) -> float:
	var prof := speed_profile(spec)
	var n := prof.size()
	var m := float(spec["mass"])
	var p := float(spec["power"])
	var f_max := float(spec["max_drive_force"])
	var drag := float(spec["drag"])
	var count := posmod(b - a, n)
	if count == 0:
		count = n
	var g := sqrt(clampf(grip, 0.1, 1.0))
	var caps := PackedFloat32Array()
	caps.resize(count + 1)
	for k in count + 1:
		caps[k] = prof[(a + k) % n] * g
	var v := minf(v0, caps[0])
	var t := 0.0
	for k in count:
		var a_drive := (minf(f_max, p / maxf(v, 1.0)) - drag * v * v) / m
		v = minf(sqrt(maxf(v * v + 2.0 * maxf(a_drive, 0.0) * SPACING, 0.0)), caps[k + 1])
		t += SPACING / maxf(v, 3.0)
	return t


func speed_profile(spec: Dictionary, centre := false) -> PackedFloat32Array:
	var key: String = String(spec["id"]) + String(spec.get("variant", "")) + ("|centre" if centre else "")
	if _profiles.has(key):
		return _profiles[key]
	var n := points.size()
	var a0: float = spec["ai_grip"]
	var a1: float = spec["ai_grip_aero"]
	var curv_used := line_curv_safe
	if centre:
		curv_used = PackedFloat32Array()
		curv_used.resize(n)
		for i in range(n):
			var m := 0.0
			for k in range(-8, 9):
				m = maxf(m, absf(curv[posmod(i + k, n)]))
			curv_used[i] = m
	var v := PackedFloat32Array()
	v.resize(n)
	for i in range(n):
		var kk := curv_used[i]
		v[i] = 99.0 if kk <= a1 + 0.00001 else minf(sqrt(a0 / (kk - a1)), 99.0)
	var base_dec: float = spec["ai_brake"]
	var aero_dec: float = float(spec["brake_aero"]) * 0.8
	var max_dec: float = float(spec["brake_max"]) * 0.8
	for _loop in range(2):
		for j in range(n - 1, -1, -1):
			var nx := v[(j + 1) % n]
			var dec := minf(base_dec + aero_dec * nx * nx, max_dec)
			v[j] = minf(v[j], sqrt(nx * nx + 2.0 * dec * SPACING))
	_profiles[key] = v
	return v

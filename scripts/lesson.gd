class_name Lesson
extends Node
## The driving school (scripts/school_screen.gd lists the lessons): short
## drills on real corners, each scored with a bronze, silver or gold medal.
##
## A lesson is an event of type "lesson" (race.gd runs it as a time trial
## with no one else on track). The car is put on the road `runup` metres
## before the part that's timed, already moving, held for a moment while the
## task is read out, then let go. The clock runs from `from` to `to` (metres
## round the lap); leaving the track (all four wheels past the kerb, well
## wide) or spinning ends the attempt. "stop" lessons are scored on where you
## come to a halt instead: the middle of a box painted on the road.

const LESSONS := [
	{"id": "stop", "title": "Stop in the box", "car": "f4", "track": "kestrel_park",
		"task": "Brake hard and stop with the car in the yellow box.",
		"tip": "Brake firmly and early, then ease off as you slow so you stop right in the middle.",
		"kind": "stop", "from": 60.0, "to": 300.0, "v0": 150.0, "runup": 0.0,
		"assists": {"brake_assist": "off", "steer_assist": "full", "abs": true, "traction_control": true, "racing_line": false},
		"medals": [1.5, 4.0, 8.0]},
	{"id": "chicane", "title": "Brake for the chicane", "car": "gp26", "track": "brianza",
		"task": "Flat out down the straight, then brake for the first chicane. No brake assist.",
		"tip": "Brake at the 100 m board, hard and in a straight line; turn in only once you've slowed.",
		"from": 600.0, "to": 1100.0, "v0": 300.0, "runup": 150.0,
		"assists": {"brake_assist": "off", "steer_assist": "off", "abs": true, "traction_control": true, "racing_line": false}},
	{"id": "esses", "title": "Through the esses", "car": "f3", "track": "silvermoor",
		"task": "Follow the racing line through the fast esses. Green: power, yellow: lift, red: brake.",
		"tip": "Each corner sets up the next: a tidy exit from one is a fast entry into the other.",
		"from": 3450.0, "to": 4300.0, "v0": 230.0, "runup": 150.0,
		"assists": {"brake_assist": "off", "steer_assist": "off", "abs": true, "traction_control": true, "racing_line": true}},
	{"id": "hairpin", "title": "Power out of the hairpin", "car": "gp26", "track": "riviera",
		"task": "Traction control is off. Get round the hairpin and the next corner without spinning.",
		"tip": "Squeeze the throttle on as the steering straightens; too much too soon and the rear lets go.",
		"from": 1130.0, "to": 1700.0, "v0": 70.0, "runup": 60.0,
		"assists": {"brake_assist": "off", "steer_assist": "off", "abs": true, "traction_control": false, "racing_line": false}},
	{"id": "kart", "title": "Kart hairpins", "car": "kart", "track": "pinecrest",
		"task": "Three hairpins in a row in a 125 cc kart. Keep the speed up through them.",
		"tip": "A kart has no gears to help: carry your speed, brake less, turn early.",
		"from": 60.0, "to": 720.0, "v0": 90.0, "runup": 60.0,
		"assists": {"brake_assist": "off", "steer_assist": "off", "abs": true, "traction_control": true, "racing_line": false}},
	{"id": "eau_rouge", "title": "Up the hill flat out", "car": "f2", "track": "ardennes",
		"task": "Down the hill, through the compression and up the other side without lifting too much.",
		"tip": "Use all the road on the exit; the car is light at the top, so keep the steering smooth.",
		"from": 850.0, "to": 1550.0, "v0": 260.0, "runup": 150.0,
		"assists": {"brake_assist": "off", "steer_assist": "off", "abs": true, "traction_control": true, "racing_line": false}},
	{"id": "wet", "title": "In the wet", "car": "f2", "track": "ardennes", "weather": "wet",
		"task": "Rain, on wet tyres. Brake early and get round the slow corners on the road.",
		"tip": "Everything takes longer in the wet: brake sooner, turn in gently, and wait for grip before the power.",
		"from": 2150.0, "to": 2850.0, "v0": 220.0, "runup": 150.0,
		"assists": {"brake_assist": "off", "steer_assist": "off", "abs": true, "traction_control": true, "racing_line": false}},
	{"id": "lap", "title": "A lap on your own", "car": "gp26", "track": "silvermoor",
		"task": "A full flying lap of Silvermoor with every assist off.",
		"tip": "Put it all together: brake in a straight line, hit the apex, power out. Don't go wide.",
		"from": 0.0, "to": -1.0, "v0": 280.0, "runup": 300.0,
		"assists": {"brake_assist": "off", "steer_assist": "off", "abs": true, "traction_control": true, "racing_line": false}},
]

## Medal times against the segment at the car's limit (Track.segment_time):
## gold, silver, bronze.
const FACTORS := [1.04, 1.10, 1.2]
const BOX_LEN := 10.0

var race: Node
var def: Dictionary
var targets: Array = []          # gold, silver, bronze (s, or m for "stop")
var phase := 0                   # 0 reading the task, 1 run-up, 2 timed, 3 done
var _t := 0.0
var _dist := 0.0                 # metres travelled since the car was let go
var _prev_cum := 0.0
var _start_at := 0.0             # metres round the lap where the car is placed
var _timer := 0.0
var _layer: CanvasLayer
var _panel: PanelContainer
var _clock: Label
var _result: PanelContainer
var _box: MeshInstance3D
var result := {}                 # the attempt's outcome (tests): medal 0..3, time, reason


static func by_id(id: String) -> Dictionary:
	for l in LESSONS:
		if String(l["id"]) == id:
			return l
	return {}


static func index_of(id: String) -> int:
	for k in LESSONS.size():
		if String(LESSONS[k]["id"]) == id:
			return k
	return -1


## The event that runs a lesson (save.pending_event).
static func event(id: String) -> Dictionary:
	var l := by_id(id)
	var ev := {"id": "school_" + id, "type": "lesson", "lesson": id, "track": l["track"], "car": l["car"],
		"laps": 99, "opponents": 0, "skill": 0.93, "cars": [l["car"]], "series": 0,
		"series_name": "Driving school", "title": l["title"], "assists": l["assists"],
		"return_to": "res://scenes/school.tscn", "tod": "day", "damage": false}
	if l.has("weather"):
		ev["weather"] = l["weather"]
	return ev


static func medal(save: Node, id: String) -> int:
	var s: Dictionary = save.data.get("school", {})
	return int(s.get(id, 0))


static func total(save: Node) -> int:
	var n := 0
	for l in LESSONS:
		n += medal(save, String(l["id"]))
	return n


func setup(r: Node) -> void:
	race = r
	def = by_id(String(r.event.get("lesson", "")))
	_build_ui()
	if String(def.get("kind", "")) == "stop":
		targets = def["medals"]
		_paint_box()
	else:
		var tr: Track = race.track
		var a := _idx_at(float(def["from"]))
		var b := _idx_at(_to_m())
		targets = []
		var grip := 1.0
		if race.weekend != null and race.weekend.wetness > 0.0:
			grip = Tyres.grip("wet", 0.0, race.weekend.wetness)
		var t: float = tr.segment_time(race.car.spec, a, b, float(def["v0"]) / 3.6, grip)
		for f in FACTORS:
			targets.append(snappedf(t * f, 0.1))


func _to_m() -> float:
	var to := float(def["to"])
	return race.track.total_length if to < 0.0 else to


func _idx_at(m: float) -> int:
	var tr: Track = race.track
	var n := tr.size()
	m = fposmod(m, tr.total_length)
	var lo := 0
	var hi := n - 1
	while lo < hi:
		var mid := (lo + hi) / 2
		if tr.cum[mid] < m:
			lo = mid + 1
		else:
			hi = mid
	return lo


## A new attempt (the race's restart calls this too).
func reset() -> void:
	phase = 0
	_t = 0.0
	_dist = 0.0
	_timer = 0.0
	result = {}
	if _result != null:
		_result.queue_free()
		_result = null
	var tr: Track = race.track
	_start_at = float(def["from"]) - float(def.get("runup", 0.0))
	var i := _idx_at(_start_at)
	race._place(race.player, tr.pose_at(i, race.car.spawn_height(), tr.line_offset[i]))
	race.player.idx = i
	race.player.prev_idx = i
	race.car.freeze = true
	race.car.controls_enabled = false
	race.state = race.State.RACING
	race.race_time = 0.0
	race.lights_out_at = 1e9
	race.hud.show_lights(0, true)
	race.hud.show_center("")
	race.out_lap = true
	race.cam.snap()
	_prev_cum = tr.cum[i]
	race.hud.show_banner(String(def["task"]), UIStyle.YELLOW, 4.5)
	_show_targets()


func _physics_process(delta: float) -> void:
	if race == null or race.player == null:
		return
	var car: RaceCar = race.car
	var tr: Track = race.track
	match phase:
		0:
			_t += delta
			if _t > 2.6:
				phase = 1
				car.freeze = false
				car.controls_enabled = true
				car.linear_velocity = car.global_basis.z * float(def["v0"]) / 3.6
				car.reset_controls()
				_prev_cum = tr.cum[race.player.idx]
			return
		3:
			return
	# How far round since letting go (unwrapped over the line).
	var c: float = tr.cum[race.player.idx]
	var d := c - _prev_cum
	if d < -tr.total_length * 0.5:
		d += tr.total_length
	elif d > tr.total_length * 0.5:
		d -= tr.total_length
	_prev_cum = c
	_dist += d
	var at := _start_at + _dist
	var lat := absf(tr.lateral(car.global_position, race.player.idx))
	var fwd := car.global_basis.z
	var heading := fwd.dot(tr.tangents[race.player.idx])
	if String(def.get("kind", "")) == "stop":
		_stop_tick(at, lat)
		return
	if phase == 1 and at >= float(def["from"]):
		phase = 2
		_timer = 0.0
	if phase == 2:
		_timer += delta
		_clock.text = UIStyle.fmt_time(_timer)
		if at >= _to_m():
			_finish(_timer, "")
			return
	if lat > tr.road_half + Track.KERB_W + 1.5 and phase == 2:
		_finish(-1.0, "Off the track. Stay on the road (the kerbs count).")
	elif heading < 0.35 and car.speed_kmh() > 8.0:
		_finish(-1.0, "Spun. Smoother on the throttle and the steering.")
	elif phase >= 1 and car.speed_kmh() < 3.0 and _dist > 30.0:
		_t += delta
		if _t > 6.0:
			_finish(-1.0, "Stopped on the track.")
	else:
		_t = 0.0


## The box: scored on where you stop, measured to its middle.
func _stop_tick(at: float, lat: float) -> void:
	var car: RaceCar = race.car
	var mid := float(def["to"])
	var off := at - mid
	_clock.text = "%+.1f m" % off if absf(off) < 60.0 else "%d m to go" % int(-off)
	if lat > race.track.road_half + Track.KERB_W + 1.5:
		_finish(-1.0, "Off the track. Brake in a straight line.")
	elif off > float(targets[2]) + BOX_LEN * 0.5 + 15.0:
		_finish(-1.0, "Overshot the box. Brake earlier.")
	elif car.speed_kmh() < 0.5 and _dist > 20.0:
		_finish(absf(off), "")


func _finish(score: float, reason: String) -> void:
	phase = 3
	race.car.controls_enabled = false
	var m := 0
	if score >= 0.0:
		for k in 3:
			if score <= float(targets[k]):
				m = 3 - k
				break
	result = {"medal": m, "score": score, "reason": reason}
	var key := String(def["id"])
	var save: Node = race.save
	if not save.data.has("school") or typeof(save.data["school"]) != TYPE_DICTIONARY:
		save.data["school"] = {}
	var prev := int(save.data["school"].get(key, 0))
	if m > prev:
		save.data["school"][key] = m
		save.save()
		Achievements.toast(self, Achievements.check(save))
	result["prev"] = prev
	if m == 0 and reason == "":
		reason = "Not quick enough for a medal: bronze is %s." % _fmt(float(targets[2]))
	_show_result(m, score, reason, prev)


func _fmt(v: float) -> String:
	return ("%.1f m" % v) if String(def.get("kind", "")) == "stop" else UIStyle.fmt_time(v)


# ------------------------------------------------------------ on screen

const MEDAL_COL := [Color(0.55, 0.55, 0.58), Color(0.80, 0.52, 0.28), Color(0.78, 0.80, 0.84), Color(1.0, 0.82, 0.18)]
const MEDAL_NAME := ["No medal", "Bronze", "Silver", "Gold"]


func _build_ui() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.INK, 0.82), false, UIStyle.APEX, 6))
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -250
	_panel.offset_right = 250
	_panel.offset_top = 92
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(v)
	var title := UIStyle.label("Driving school: " + String(def.get("title", "")), 20, UIStyle.APEX, "bold", true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(title)
	_clock = UIStyle.label("", 34, UIStyle.PAPER, "display", true)
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_clock)
	var tg := UIStyle.label("", 16, UIStyle.FOG, "semibold", true)
	tg.name = "Targets"
	tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(tg)


func _show_targets() -> void:
	var tg: Label = _panel.find_child("Targets", true, false)
	if tg == null or targets.size() < 3:
		return
	var unit := "within " if String(def.get("kind", "")) == "stop" else ""
	tg.text = "Gold %s%s   Silver %s   Bronze %s" % [unit, _fmt(float(targets[0])), _fmt(float(targets[1])), _fmt(float(targets[2]))]
	_clock.text = "0:00.000" if String(def.get("kind", "")) != "stop" else ""


func _show_result(m: int, score: float, reason: String, prev: int) -> void:
	if _result != null:
		_result.queue_free()
	_result = PanelContainer.new()
	_result.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.INK, 0.94), false, MEDAL_COL[m], 8))
	_result.set_anchors_preset(Control.PRESET_CENTER)
	_result.offset_left = -330
	_result.offset_right = 330
	_result.offset_top = -170
	_result.offset_bottom = 170
	_layer.add_child(_result)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	_result.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(h)
	var disc := MedalDisc.new()
	disc.level = m
	disc.custom_minimum_size = Vector2(84, 84)
	h.add_child(disc)
	var tv := VBoxContainer.new()
	tv.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(tv)
	tv.add_child(UIStyle.label(MEDAL_NAME[m] + ("!" if m > 0 else ""), 40, MEDAL_COL[m] if m > 0 else UIStyle.PAPER, "display"))
	if score >= 0.0:
		tv.add_child(UIStyle.label(("Stopped %s from the middle" % _fmt(score)) if String(def.get("kind", "")) == "stop" else ("Time " + _fmt(score)), 22, UIStyle.PAPER, "semibold"))
	if m > prev and prev > 0:
		tv.add_child(UIStyle.label("Better than your %s" % MEDAL_NAME[prev].to_lower(), 18, UIStyle.GREEN, "semibold"))
	var msg := reason if reason != "" else ("Next: " + String(def["tip"]) if m < 3 else "Top marks. On to the next lesson.")
	if m < 3 and reason == "":
		msg = "Tip: " + String(def["tip"])
	var why := UIStyle.label(msg, 18, UIStyle.FOG, "semibold")
	why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	why.custom_minimum_size = Vector2(560, 0)
	why.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(why)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	row.add_child(UIStyle.button("Driving school", func(): _go(""), false, 22))
	row.add_child(UIStyle.button("Try again", func(): _go(String(def["id"])), m < 3, 22))
	var k := index_of(String(def["id"]))
	if k + 1 < LESSONS.size():
		var nb := UIStyle.button("Next lesson", func(): _go(String(LESSONS[k + 1]["id"])), m >= 1, 22)
		row.add_child(nb)
	race.hud.touch.visible = false


## Another lesson (or this one again), or back to the school ("").
func _go(id: String) -> void:
	var save: Node = race.save
	if id == "":
		save.pending_event = {}
		get_tree().change_scene_to_file("res://scenes/school.tscn")
		return
	save.pending_event = event(id)
	get_tree().change_scene_to_file("res://scenes/race.tscn")


## The box painted on the road ("stop" lessons).
func _paint_box() -> void:
	var tr: Track = race.track
	var mid := float(def["to"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := _idx_at(mid - BOX_LEN * 0.5)
	var b := _idx_at(mid + BOX_LEN * 0.5)
	var w := tr.road_half * 0.75
	for i in range(a, b):
		for side in [-1.0, 1.0]:
			var p0: Vector3 = tr.points[i] + tr.rights[i] * side * w + Vector3.UP * 0.03
			var p1: Vector3 = tr.points[i + 1] + tr.rights[i + 1] * side * w + Vector3.UP * 0.03
			var q0: Vector3 = p0 - tr.rights[i] * side * 0.5
			var q1: Vector3 = p1 - tr.rights[i + 1] * side * 0.5
			st.add_vertex(p0); st.add_vertex(p1); st.add_vertex(q1)
			st.add_vertex(p0); st.add_vertex(q1); st.add_vertex(q0)
	for i in [a, b - 1]:
		var l: Vector3 = tr.points[i] - tr.rights[i] * w + Vector3.UP * 0.03
		var r: Vector3 = tr.points[i] + tr.rights[i] * w + Vector3.UP * 0.03
		var f: Vector3 = tr.tangents[i] * 0.5
		st.add_vertex(l); st.add_vertex(r); st.add_vertex(r + f)
		st.add_vertex(l); st.add_vertex(r + f); st.add_vertex(l + f)
	_box = MeshInstance3D.new()
	_box.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.82, 0.1)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.82, 0.1) * 0.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_box.material_override = mat
	race.add_child(_box)


## A medal drawn as a disc with a ribbon (0: an empty ring).
class MedalDisc extends Control:
	var level := 0

	func _draw() -> void:
		var c := size * 0.5 + Vector2(0, 6)
		var r := minf(size.x, size.y) * 0.36
		var col: Color = Lesson.MEDAL_COL[level]
		if level > 0:
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.8, -r * 0.6), c + Vector2(-r * 0.25, -r * 2.0), c + Vector2(r * 0.25, -r * 2.0), c + Vector2(r * 0.8, -r * 0.6)]), Color(0.1, 0.35, 0.85))
			draw_circle(c, r, col)
			draw_circle(c, r * 0.72, col.darkened(0.18))
			draw_arc(c, r * 0.72, 0, TAU, 40, col.lightened(0.3), 2.0, true)
		else:
			draw_arc(c, r, 0, TAU, 40, Color(1, 1, 1, 0.35), 3.0, true)

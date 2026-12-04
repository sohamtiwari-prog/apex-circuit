extends Node3D
## Rally: nine stages (scripts/rally.gd) on gravel and snow, each a card with
## its map, surface and your stars; the chosen one's details on the right
## with your best time and Start. The rally car only.

var save: Node
var room: Showroom
var ui: CanvasLayer
var si := 0
var _grid: GridContainer
var _detail: VBoxContainer
static var _outlines := {}


func _ready() -> void:
	UIStyle.use_menus()
	save = get_node("/root/Save")
	save.pending_event = {}
	room = Showroom.new()
	add_child(room)
	room.build(Vector3(5.0, 1.8, 6.2), Vector3(-0.6, 0.0, 1.4), 40.0)
	room.spin = 0.15
	room.show_spec(save.car_spec(Rally.CAR, int(save.get_setting("team"))))
	for k in Rally.STAGES.size():
		if save.career_stars("rally_" + String(Rally.STAGES[k]["id"])) < 3:
			si = k
			break
	_build_ui()
	UIStyle.reveal_boards.call_deferred(self)
	_refresh()


func go_back() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


func _stars() -> int:
	var n := 0
	for s in Rally.STAGES:
		n += save.career_stars("rally_" + String(s["id"]))
	return n


func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(v)
	var head: Array = UIStyle.header("Rally", go_back, "%d / %d stars" % [_stars(), Rally.STAGES.size() * 3])
	v.add_child(head[0])
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(body)
	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	body.add_child(_grid)
	var panel := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.92), false)
	sb.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", sb)
	panel.custom_minimum_size = Vector2(420, 0)
	body.add_child(panel)
	_detail = VBoxContainer.new()
	_detail.add_theme_constant_override("separation", 8)
	panel.add_child(_detail)


func _refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for c in _detail.get_children():
		c.queue_free()
	for k in Rally.STAGES.size():
		_grid.add_child(_card(k))
	_build_detail()


func _outline(key: String) -> PackedVector3Array:
	if not _outlines.has(key):
		var flat := MyTracks.sample(MyTracks.control(Rally.track_of(Rally.id_of(key))), 8.0)
		var pts := PackedVector3Array()
		for p in flat:
			pts.append(Vector3(p.x, 0, p.y))
		_outlines[key] = pts
	return _outlines[key]


func _card(k: int) -> Control:
	var s: Dictionary = Rally.STAGES[k]
	var key := String(s["id"])
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.9), false)
	if k == si:
		UIStyle.grid_box(sb, UIStyle.PAPER)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func():
		si = k
		_refresh())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -10
	v.offset_top = 8
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var t := UIStyle.label(String(s["name"]), 24, UIStyle.PAPER, "extrabold", true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var st := StarRow.new()
	st.custom_minimum_size = Vector2(84, 28)
	st.stars = save.career_stars("rally_" + key)
	top.add_child(st)
	v.add_child(UIStyle.label("%s%s" % [Rally.SURFACE_NAMES[String(s["surface"])], ", at night" if String(s["tod"]) == "night" else ""], 18, UIStyle.FOG, "semibold"))
	var foot := HBoxContainer.new()
	foot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(foot)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(gap)
	var map := MiniMap.new()
	map.show_panel = false
	map.line_width = 3.0
	map.custom_minimum_size = Vector2(130, 0)
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	foot.add_child(map)
	map.set_points.call_deferred(_outline(key))
	return b


func _build_detail() -> void:
	var s: Dictionary = Rally.STAGES[si]
	var key := String(s["id"])
	var id := Rally.id_of(key)
	_detail.add_child(UIStyle.label("Stage %d" % (si + 1), 20, UIStyle.FOG, "bold", true))
	_detail.add_child(UIStyle.label(String(s["name"]), 30, UIStyle.PAPER, "display"))
	var km := MyTracks.length_of(MyTracks.sample(MyTracks.control(Rally.track_of(id)), 4.0)) / 1000.0
	var surf := String(s["surface"])
	var facts := "%.1f km of %s, %s" % [km, Rally.SURFACE_NAMES[surf].to_lower(), String(MyTracks.HILL_NAMES[int(s["hills"])]).to_lower()]
	_detail.add_child(UIStyle.label(facts, 19, UIStyle.PAPER, "medium"))
	var tip := "Gravel: about three quarters of the grip of tarmac. Brake earlier, turn in early, and let the car slide." if surf == "gravel" else "Snow and ice: half the grip. Everything gentle, and brake long before the corner."
	var tl := UIStyle.label(tip, 17, UIStyle.FOG, "medium")
	tl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(tl)
	_detail.add_child(UIStyle.label(String(Career.TYPE_RULES["rally"]), 17, UIStyle.FOG, "medium"))
	var best: int = save.get_best_lap(save.lap_key(id, Rally.CAR))
	_detail.add_child(UIStyle.label(("Your best  " + UIStyle.fmt_time(best / 1000.0)) if best > 0 else "No time set yet", 22, UIStyle.PURPLE if best > 0 else UIStyle.FOG, "bold", true))
	var st := StarRow.new()
	st.custom_minimum_size = Vector2(160, 40)
	st.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	st.stars = save.career_stars("rally_" + key)
	_detail.add_child(st)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(sp)
	_detail.add_child(UIStyle.label(CarSpecs.display_name(Rally.CAR) + ", four-wheel drive", 18, UIStyle.FOG, "semibold"))
	var go := UIStyle.go_button("Start the stage", func():
		save.pending_event = Rally.event(key)
		get_tree().change_scene_to_file("res://scenes/race.tscn"), 30)
	go.custom_minimum_size = Vector2(0, 76)
	_detail.add_child(go)

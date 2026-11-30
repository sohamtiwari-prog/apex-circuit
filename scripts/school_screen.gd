extends Node3D
## The driving school: eight lessons (scripts/lesson.gd), each a card with
## its corner, car and best medal; the chosen one's task and tip on the
## right with Start. Gold in all eight is 24 medal points.

var save: Node
var room: Showroom
var ui: CanvasLayer
var li := 0
var _grid: GridContainer
var _detail: VBoxContainer
var _head_pill: Label


func _ready() -> void:
	UIStyle.use_menus()
	save = get_node("/root/Save")
	save.pending_event = {}
	room = Showroom.new()
	add_child(room)
	room.build(Vector3(5.0, 1.8, 6.2), Vector3(-0.6, 0.0, 1.4), 40.0)
	room.spin = 0.15
	# The first lesson without gold.
	for k in Lesson.LESSONS.size():
		if Lesson.medal(save, String(Lesson.LESSONS[k]["id"])) < 3:
			li = k
			break
	_build_ui()
	UIStyle.reveal_boards.call_deferred(self)
	_refresh()


func go_back() -> void:
	get_tree().change_scene_to_file("res://scenes/hub.tscn")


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
	var head: Array = UIStyle.header("Driving school", go_back, _pill())
	v.add_child(head[0])
	if head.size() > 1 and head[1] is Label:
		_head_pill = head[1]
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(body)
	_grid = GridContainer.new()
	_grid.columns = 4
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


func _pill() -> String:
	var golds := 0
	for l in Lesson.LESSONS:
		if Lesson.medal(save, String(l["id"])) == 3:
			golds += 1
	return "%d of %d gold" % [golds, Lesson.LESSONS.size()]


func _refresh() -> void:
	for c in _grid.get_children():
		c.queue_free()
	for c in _detail.get_children():
		c.queue_free()
	for k in Lesson.LESSONS.size():
		_grid.add_child(_card(k))
	_build_detail()


func _card(k: int) -> Control:
	var l: Dictionary = Lesson.LESSONS[k]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.9), false)
	if k == li:
		UIStyle.grid_box(sb, UIStyle.PAPER)
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	b.pressed.connect(func():
		li = k
		_refresh())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -10
	v.offset_top = 8
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(top)
	var t := UIStyle.label("%d" % (k + 1), 26, UIStyle.FOG, "display", true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(t)
	var disc := Lesson.MedalDisc.new()
	disc.level = Lesson.medal(save, String(l["id"]))
	disc.custom_minimum_size = Vector2(40, 40)
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(disc)
	var name := UIStyle.label(String(l["title"]), 22, UIStyle.PAPER, "extrabold")
	name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name)
	var sub := UIStyle.label(CarSpecs.display_name(String(l["car"])), 16, UIStyle.FOG, "semibold")
	v.add_child(sub)
	return b


func _build_detail() -> void:
	var l: Dictionary = Lesson.LESSONS[li]
	_detail.add_child(UIStyle.label("Lesson %d" % (li + 1), 20, UIStyle.FOG, "bold", true))
	_detail.add_child(UIStyle.label(String(l["title"]), 30, UIStyle.PAPER, "display"))
	var task := UIStyle.label(String(l["task"]), 19, UIStyle.PAPER, "medium")
	task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(task)
	var where := "%s, %s" % [String(Track.catalog_entry(String(l["track"]))["name"]), CarSpecs.display_name(String(l["car"]))]
	if l.has("weather"):
		where += ", wet"
	_detail.add_child(UIStyle.label(where, 18, UIStyle.FOG, "semibold"))
	var off: Array[String] = []
	var a: Dictionary = l["assists"]
	if String(a.get("brake_assist", "")) == "off":
		off.append("brake assist")
	if String(a.get("steer_assist", "")) == "off":
		off.append("steering assist")
	if not bool(a.get("traction_control", true)):
		off.append("traction control")
	if not off.is_empty():
		_detail.add_child(UIStyle.label("Off for this lesson: " + ", ".join(off), 17, UIStyle.YELLOW, "semibold"))
	var tip := UIStyle.label("Tip: " + String(l["tip"]), 17, UIStyle.FOG, "medium")
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail.add_child(tip)
	var m := Lesson.medal(save, String(l["id"]))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_detail.add_child(row)
	var disc := Lesson.MedalDisc.new()
	disc.level = m
	disc.custom_minimum_size = Vector2(48, 48)
	row.add_child(disc)
	var ml := UIStyle.label("Best: " + Lesson.MEDAL_NAME[m].to_lower() if m > 0 else "Not passed yet", 20, Lesson.MEDAL_COL[m] if m > 0 else UIStyle.FOG, "bold")
	ml.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ml.size_flags_vertical = Control.SIZE_FILL
	row.add_child(ml)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(sp)
	var go := UIStyle.go_button("Start lesson", func():
		save.pending_event = Lesson.event(String(l["id"]))
		get_tree().change_scene_to_file("res://scenes/race.tscn"), 30)
	go.custom_minimum_size = Vector2(0, 76)
	_detail.add_child(go)

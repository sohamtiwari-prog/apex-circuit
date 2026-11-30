class_name Hud
extends CanvasLayer
## Race HUD (see UIStyle for the look):
##   top-left   timing tower: position, lap, the cars around you
##   top-right  camera / reset / pause, then the lap timing panel
##   right      live circuit map
##   bottom     rev gauge with shift lights, gear and speed; pedals
## plus start lights, banners, the pause menu and the classification.

signal restart_requested
signal reset_requested
signal camera_requested
signal settings_changed
signal menu_requested
signal chat_requested(index: int)
signal replay_requested
signal share_requested
signal box_requested
signal box_choice(compound: String)     # "" = stay out
signal spectate_step(dir: int)
signal spectate_close
signal photo_requested
var replay_button: Button             # on the results screen
var replay_available := true:          # pause menu "Watch replay" (single player)
	set(v):
		replay_available = v
		if _menu_buttons.has("replay"):
			_menu_buttons["replay"].visible = v

var share_available := false:         # pause menu "Share my best lap" (free time trial)
	set(v):
		share_available = v
		if _menu_buttons.has("share"):
			_menu_buttons["share"].visible = v

var touch: TouchControls
var gauge: RevGauge
var minimap: MiniMap
var center_label: Label
var banner: PanelContainer
var banner_label: Label
var warn: PanelContainer
var warn_label: Label
var pause_panel: Control
var results_panel: Control
var cam_button: Button
var _menu_buttons := {}

# Timing tower
var _tower: VBoxContainer
var _pos_big: Label
var _pos_of: Label
var _lap_lbl: Label
var _rows_box: VBoxContainer
# Lap timing panel
var _time_lbl: Label
var _last_val: Label
var _best_val: Label
var _delta_lbl: Label
var _sector_bars: Array[ColorRect] = []
var _mini_rects: Array[ColorRect] = []
var _mini_cols: Array[Color] = []
var _mini_cur := 0
var _mini_lbl: Label
var _mini_time := 0.0
var _ideal_val: Label
var _pulse := 0.0
var _timing_panel: PanelContainer
# Multiplayer quick chat
var _chat_btn: Button
var _chat_row: HBoxContainer
var _chat_toast: PanelContainer
var _chat_toast_lbl: Label
var _chat_time := 0.0
var _chat_open_time := 0.0
const MINI_IDLE := Color(0.945, 0.953, 0.965, 0.13)
var _drs: PanelContainer
var _drs_lbl: Label
var _drs_state := -1
var _delta_time := 0.0
# Start lights
var lights_box: PanelContainer
var lights: Array[Panel] = []

var _race_mode := false
var net_mode := false:                 # multiplayer: the game never pauses
	set(v):
		net_mode = v
		if _menu_buttons.has("restart"):
			(_menu_buttons["restart"] as Button).visible = not v
		if _menu_buttons.has("photo"):
			(_menu_buttons["photo"] as Button).visible = not v
var _last_valid := true
var _total_laps := 0
var _best_seen := -1.0
# Looked up at runtime (not by global name) so this script also compiles in tests.
var save: Node
var _banner_time := 0.0
var _warn_time := 0.0


func _ready() -> void:
	save = get_node("/root/Save")
	process_mode = Node.PROCESS_MODE_ALWAYS
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	touch = TouchControls.new()
	touch.process_mode = Node.PROCESS_MODE_PAUSABLE
	root.add_child(touch)

	_build_tower(root)
	_build_timing(root)
	_build_gauge(root)
	_build_minimap(root)
	_build_drs(root)
	_build_tow(root)
	_build_tyres(root)
	_build_pit_picker(root)
	_build_pit_stop(root)
	_build_action(root)
	_build_radio(root)
	_build_flag(root)
	_build_race_control(root)
	_build_messages(root)
	_build_clock(root)
	_build_lights(root)
	_build_pause_menu(root)
	_build_results(root)
	set_paused(false)


# ------------------------------------------------------------ layout

func _build_tower(root: Control) -> void:
	_tower = VBoxContainer.new()
	_tower.position = Vector2(18, 14)
	_tower.add_theme_constant_override("separation", 3)
	_tower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_tower)
	var head := PanelContainer.new()
	head.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.86), true, UIStyle.APEX))
	head.custom_minimum_size = Vector2(TOWER_W, 0)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tower.add_child(head)
	var hv := VBoxContainer.new()
	hv.add_theme_constant_override("separation", -6)
	hv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(hv)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hv.add_child(h)
	_pos_big = UIStyle.label("P1", 32, UIStyle.PAPER, "display")
	h.add_child(_pos_big)
	_pos_of = UIStyle.label("/20", 22, UIStyle.FOG, "bold", true)
	_pos_of.size_flags_vertical = Control.SIZE_SHRINK_END
	_pos_of.custom_minimum_size = Vector2(0, 40)
	h.add_child(_pos_of)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(sp)
	_lap_lbl = UIStyle.label("Lap 1", 24, UIStyle.PAPER, "bold", true)
	_lap_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_lap_lbl.size_flags_vertical = Control.SIZE_FILL
	h.add_child(_lap_lbl)
	_tower_mode_lbl = UIStyle.label("", 14, UIStyle.FOG, "bold", true)
	_tower_mode_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hv.add_child(_tower_mode_lbl)
	# Tap the header: around you / whole field, interval / gap to the leader.
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var clear := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(st, clear)
	tap.pressed.connect(cycle_tower)
	head.add_child(tap)
	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 2)
	_rows_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tower.add_child(_rows_box)
	for i in TOWER_SLOTS:
		_tower_slots.append(_make_tower_slot())
	_show_tower_mode()


const TOWER_W := 262.0
const TOWER_SLOTS := 24
var _tower_slots: Array = []       # [{box, dots, row, sb, pos, bar, name, tyre, status, gap, pen, me}]
var _tower_mode_lbl: Label
var tower_full := false            # the whole field (else the cars around you)
var tower_leader := false          # gaps to the leader (else to the car ahead)
var _tower_rows: Array = []
var _tower_pos := 1
var _tower_total := 1


## Tap on the tower: around you (interval) -> the whole field on a board
## (interval) -> the board with gaps to the leader -> around you.
func cycle_tower() -> void:
	if not tower_full:
		tower_full = true
		tower_leader = false
	elif not tower_leader:
		tower_leader = true
	else:
		tower_full = false
		tower_leader = false
	_show_tower_mode()
	if not _tower_rows.is_empty():
		update_tower(_tower_pos, _tower_total, _tower_rows)


func _show_tower_mode() -> void:
	if _tower_mode_lbl != null:
		_tower_mode_lbl.text = ("Tap to close" if tower_leader else "Tap: gap to leader") if tower_full else "Tap: whole field"
	if _board != null:
		_board.visible = tower_full and gauge.visible
	if _rows_box != null:
		_rows_box.visible = not tower_full
	var big := true
	for sl in _tower_slots:
		var fs := 20 if big else 17
		for key in ["pos", "name", "gap"]:
			(sl[key] as Label).add_theme_font_size_override("font_size", fs)
		(sl["status"] as Label).add_theme_font_size_override("font_size", fs - 3)
		(sl["pen"] as Label).add_theme_font_size_override("font_size", fs - 4)
		(sl["row"] as Control).custom_minimum_size = Vector2(TOWER_W, 30 if big else 23)
		(sl["tyre"] as Control).custom_minimum_size = Vector2(22, 22) if big else Vector2(18, 18)
		(sl["bar"] as Control).custom_minimum_size = Vector2(5, 20 if big else 16)


func _make_tower_slot() -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.visible = false
	_rows_box.add_child(box)
	var dots := UIStyle.outlined(UIStyle.label("·  ·  ·", 14, UIStyle.FOG, "bold"), 3)
	dots.custom_minimum_size = Vector2(TOWER_W, 10)
	dots.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(dots)
	var row := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.8))
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	row.add_theme_stylebox_override("panel", sb)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	var p := UIStyle.label("", 20, UIStyle.PAPER, "extrabold", true)
	p.custom_minimum_size = Vector2(26, 0)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(p)
	var bar := ColorRect.new()
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)
	var name := UIStyle.label("", 20, UIStyle.PAPER, "bold")
	name.custom_minimum_size = Vector2(52, 0)
	h.add_child(name)
	var tyre := TyreBadge.new()
	tyre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tyre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tyre)
	var status := UIStyle.label("", 17, UIStyle.YELLOW, "extrabold", true)
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(status)
	var pen := UIStyle.label("", 16, UIStyle.RED, "extrabold", true)
	h.add_child(pen)
	var gap := UIStyle.label("", 20, UIStyle.FOG, "semibold", true)
	gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gap.custom_minimum_size = Vector2(66, 0)
	h.add_child(gap)
	return {"box": box, "dots": dots, "row": row, "sb": sb, "pos": p, "bar": bar, "name": name,
		"tyre": tyre, "status": status, "pen": pen, "gap": gap, "me": null}


# ------------------------------------------------------------ the whole field

var _board: PanelContainer
var _board_title: Label
var _board_cols: Array = []          # two VBoxes
var _board_slots: Array = []         # [{row, sb, pos, bar, name, tyre, stops, gap, me}]

## Everyone at once: two columns at the top of the screen, each car with
## its driver, tyres (and stops made) and gap. Tap to close.
func _build_board() -> void:
	_board = PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.INK, 0.84), false, UIStyle.APEX, 6)
	sb.set_content_margin_all(12)
	_board.add_theme_stylebox_override("panel", sb)
	_board.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_board.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_board.offset_top = 64
	_board.visible = false
	gauge.get_parent().add_child(_board)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.add_child(v)
	_board_title = UIStyle.label("", 16, UIStyle.FOG, "bold", true)
	v.add_child(_board_title)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cols)
	for c in 2:
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 2)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cols.add_child(col)
		_board_cols.append(col)
	var tap := Button.new()
	tap.flat = true
	tap.focus_mode = Control.FOCUS_NONE
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var clear := StyleBoxEmpty.new()
	for st in ["normal", "hover", "pressed", "focus"]:
		tap.add_theme_stylebox_override(st, clear)
	tap.pressed.connect(cycle_tower)
	_board.add_child(tap)


func _board_slot(col: VBoxContainer) -> Dictionary:
	var row := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.85))
	sb.content_margin_top = 0
	sb.content_margin_bottom = 0
	sb.content_margin_left = 6
	sb.content_margin_right = 8
	row.add_theme_stylebox_override("panel", sb)
	row.custom_minimum_size = Vector2(318, 25)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(h)
	var p := UIStyle.label("", 17, UIStyle.PAPER, "extrabold", true)
	p.custom_minimum_size = Vector2(24, 0)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(p)
	var bar := ColorRect.new()
	bar.custom_minimum_size = Vector2(4, 16)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(bar)
	var name := UIStyle.label("", 17, UIStyle.PAPER, "bold")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.clip_text = true
	h.add_child(name)
	var tyre := TyreBadge.new()
	tyre.custom_minimum_size = Vector2(18, 18)
	tyre.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tyre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(tyre)
	var stops := UIStyle.label("", 13, UIStyle.FOG, "semibold")
	stops.custom_minimum_size = Vector2(44, 0)
	h.add_child(stops)
	var gap := UIStyle.label("", 17, UIStyle.FOG, "semibold", true)
	gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	gap.custom_minimum_size = Vector2(70, 0)
	h.add_child(gap)
	return {"row": row, "sb": sb, "pos": p, "bar": bar, "name": name, "tyre": tyre, "stops": stops, "gap": gap, "me": null}


func _update_board(rows: Array) -> void:
	if _board == null:
		_build_board()
	_board.visible = tower_full and gauge.visible
	if not _board.visible:
		return
	_board_title.text = "Running order, " + ("gap to the leader" if tower_leader else "interval to the car ahead") + ". Tap to " + ("close" if tower_leader else "show gaps to the leader")
	var per_col := int(ceil(rows.size() / 2.0))
	while _board_slots.size() < rows.size():
		var k := _board_slots.size()
		_board_slots.append(_board_slot(_board_cols[0 if k < per_col else 1]))
	for k in _board_slots.size():
		var sl: Dictionary = _board_slots[k]
		var on := k < rows.size()
		(sl["row"] as Control).visible = on
		if not on:
			continue
		var r: Dictionary = rows[k]
		var mine: bool = r["player"]
		if sl["me"] != mine:
			sl["me"] = mine
			(sl["sb"] as StyleBoxFlat).bg_color = Color(UIStyle.APEX, 0.95) if mine else Color(UIStyle.TARMAC, 0.85)
			var ink := UIStyle.INK if mine else UIStyle.PAPER
			(sl["pos"] as Label).add_theme_color_override("font_color", ink)
			(sl["name"] as Label).add_theme_color_override("font_color", ink)
			(sl["gap"] as Label).add_theme_color_override("font_color", Color(ink, 0.85) if mine else UIStyle.FOG)
			(sl["stops"] as Label).add_theme_color_override("font_color", Color(ink, 0.7) if mine else UIStyle.FOG)
		(sl["pos"] as Label).text = str(r["pos"])
		(sl["bar"] as ColorRect).color = r.get("color", UIStyle.FOG)
		(sl["name"] as Label).text = "YOU" if mine else String(r["name"])
		var tb: TyreBadge = sl["tyre"]
		tb.visible = String(r.get("compound", "")) != ""
		tb.compound = String(r.get("compound", "medium"))
		var n := int(r.get("stops", 0))
		var st := String(r.get("status", ""))
		(sl["stops"] as Label).text = st if st in ["PIT", "DNF", "OUT", "FIN"] else ("%d stop%s" % [n, "" if n == 1 else "s"] if n > 0 else "")
		var pen := float(r.get("pen", 0.0))
		(sl["gap"] as Label).text = String(r["ldr"] if tower_leader else r["int"]) + (("  +%ds" % int(round(pen))) if pen > 0.0 else "")
	_board.reset_size()
	_board.offset_left = -_board.size.x * 0.5
	_board.offset_right = _board.size.x * 0.5


## The live order. rows (everyone, in order): {pos, name, color, player,
## compound, int, ldr, status, pen, stops}. Rows are reused (no flicker).
func update_tower(pos: int, total: int, rows: Array) -> void:
	_tower_rows = rows
	_tower_pos = pos
	_tower_total = total
	_update_board(rows)
	_pos_big.text = "P%d" % pos
	_pos_of.text = "/%d" % total
	var me := clampi(pos - 1, 0, maxi(rows.size() - 1, 0))
	for i in rows.size():
		if rows[i]["player"]:
			me = i
	# Which rows: everyone if they fit, else the front and the cars around you.
	var show: Array[int] = []
	var vp_h := get_viewport().get_visible_rect().size.y if is_inside_tree() else 720.0
	var fit := 7                       # (the whole field is on the board)
	if rows.size() <= fit:
		for i in rows.size():
			show.append(i)
	else:
		var front := 3 if not tower_full else maxi(fit - 4, 3)
		for i in mini(front, rows.size()):
			show.append(i)
		for i in range(me - 2, me + 3):
			if i >= 0 and i < rows.size() and not show.has(i) and show.size() < fit:
				show.append(i)
		show.sort()
	var last := -1
	for k in _tower_slots.size():
		var sl: Dictionary = _tower_slots[k]
		if k >= show.size():
			(sl["box"] as Control).visible = false
			continue
		var i: int = show[k]
		var r: Dictionary = rows[i]
		(sl["box"] as Control).visible = true
		(sl["dots"] as Control).visible = last >= 0 and i > last + 1
		last = i
		var mine: bool = r["player"]
		if sl["me"] != mine:
			sl["me"] = mine
			(sl["sb"] as StyleBoxFlat).bg_color = Color(UIStyle.APEX, 0.95) if mine else Color(UIStyle.TARMAC, 0.8)
			var ink := UIStyle.INK if mine else UIStyle.PAPER
			(sl["pos"] as Label).add_theme_color_override("font_color", ink)
			(sl["name"] as Label).add_theme_color_override("font_color", ink)
			(sl["gap"] as Label).add_theme_color_override("font_color", Color(ink, 0.8) if mine else UIStyle.FOG)
		(sl["pos"] as Label).text = str(r["pos"])
		(sl["bar"] as ColorRect).color = r.get("color", UIStyle.FOG)
		(sl["name"] as Label).text = "YOU" if mine else UIStyle.code(String(r["name"]))
		var tb: TyreBadge = sl["tyre"]
		tb.visible = r.get("compound", "") != ""
		tb.compound = String(r.get("compound", "medium"))
		var st := String(r.get("status", ""))
		var stl: Label = sl["status"]
		stl.text = st
		stl.add_theme_color_override("font_color", UIStyle.YELLOW if st == "PIT" else (UIStyle.RED if st == "DNF" else (UIStyle.PURPLE if st == "FL" else (Color(UIStyle.INK, 0.8) if mine else UIStyle.FOG))))
		var pen := float(r.get("pen", 0.0))
		(sl["pen"] as Label).text = ("+%ds" % int(round(pen))) if pen > 0.0 else ""
		(sl["gap"] as Label).text = String(r["ldr"] if tower_leader else r["int"])


func _build_timing(root: Control) -> void:
	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	col.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	col.offset_right = -16
	col.offset_top = 12
	col.alignment = BoxContainer.ALIGNMENT_BEGIN
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(col)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.add_theme_constant_override("separation", 10)
	col.add_child(bar)
	_chat_btn = UIStyle.button("Chat", func(): _toggle_chat(), false, 22)
	_chat_btn.custom_minimum_size = Vector2(100, 60)
	_chat_btn.visible = false
	bar.add_child(_chat_btn)
	cam_button = UIStyle.button("Chase", func(): camera_requested.emit(), false, 22)
	cam_button.custom_minimum_size = Vector2(118, 60)
	bar.add_child(cam_button)
	var rb := UIStyle.button("Reset", func(): reset_requested.emit(), false, 22)
	rb.custom_minimum_size = Vector2(104, 60)
	bar.add_child(rb)
	var pb := UIStyle.button("II", func(): set_paused(true), false, 24)
	pb.custom_minimum_size = Vector2(70, 60)
	bar.add_child(pb)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.8)))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_END
	panel.custom_minimum_size = Vector2(236, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(panel)
	_timing_panel = panel
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -4)
	panel.add_child(v)
	_time_lbl = UIStyle.label("0:00.000", 40, UIStyle.PAPER, "extrabold", true)
	_time_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_time_lbl)
	_last_val = _timing_row(v, "Last")
	_best_val = _timing_row(v, "Best")
	_ideal_val = _timing_row(v, "Ideal")
	_ideal_val.get_parent().visible = false
	# Per sector: a strip of 8 minisectors over the sector bar. Grey until
	# driven, then purple / green / yellow; the one being driven pulses.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	v.add_child(gap)
	var sec := HBoxContainer.new()
	sec.add_theme_constant_override("separation", 6)
	v.add_child(sec)
	for k in range(3):
		var col_box := VBoxContainer.new()
		col_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col_box.add_theme_constant_override("separation", 3)
		sec.add_child(col_box)
		var strip := HBoxContainer.new()
		strip.add_theme_constant_override("separation", 2)
		col_box.add_child(strip)
		for m in range(8):
			var r := ColorRect.new()
			r.color = MINI_IDLE
			r.custom_minimum_size = Vector2(0, 10)
			r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			strip.add_child(r)
			_mini_rects.append(r)
			_mini_cols.append(MINI_IDLE)
		var b := ColorRect.new()
		b.color = Color(UIStyle.PAPER, 0.15)
		b.custom_minimum_size = Vector2(0, 5)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col_box.add_child(b)
		_sector_bars.append(b)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0, 4)
	v.add_child(gap2)
	_mini_lbl = UIStyle.label("Mini 1  0.000", 19, UIStyle.PAPER, "semibold", true)
	_mini_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mini_lbl.modulate.a = 0.0
	v.add_child(_mini_lbl)
	_delta_lbl = UIStyle.label("", 22, UIStyle.GREEN, "bold", true)
	_delta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_delta_lbl.visible = false
	v.add_child(_delta_lbl)


func _timing_row(parent: Node, name: String) -> Label:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var n := UIStyle.label(name, 20, UIStyle.FOG, "semibold")
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(n)
	var val := UIStyle.label("-:--.---", 22, UIStyle.PAPER, "bold", true)
	h.add_child(val)
	return val


func _build_gauge(root: Control) -> void:
	gauge = RevGauge.new()
	gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	gauge.custom_minimum_size = Vector2(300, 176)
	gauge.size = Vector2(300, 176)
	gauge.offset_left = -150
	gauge.offset_right = 150
	gauge.offset_top = -194
	gauge.offset_bottom = -18
	root.add_child(gauge)


func _build_drs(root: Control) -> void:
	_drs = PanelContainer.new()
	_drs.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_drs.offset_left = -262
	_drs.offset_right = -170
	_drs.offset_top = -74
	_drs.offset_bottom = -30
	_drs.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drs.visible = false
	root.add_child(_drs)
	_drs_lbl = UIStyle.label("DRS", 26, UIStyle.FOG, "extrabold", true)
	_drs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_drs.add_child(_drs_lbl)


var _tow: PanelContainer
var _tow_bar: ColorRect

## Slipstream: a pill that fills as the tow gets stronger.
func _build_tow(root: Control) -> void:
	_tow = PanelContainer.new()
	_tow.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tow.offset_left = -440
	_tow.offset_right = -276
	_tow.offset_top = -74
	_tow.offset_bottom = -30
	_tow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tow.visible = false
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.75))
	sb.border_color = Color("5ec8ff")
	sb.set_border_width_all(3)
	_tow.add_theme_stylebox_override("panel", sb)
	root.add_child(_tow)
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(0, 32)
	_tow.add_child(stack)
	_tow_bar = ColorRect.new()
	_tow_bar.color = Color("5ec8ff", 0.45)
	_tow_bar.position = Vector2(-8, -2)
	_tow_bar.size = Vector2(0, 36)
	stack.add_child(_tow_bar)
	var l := UIStyle.label("SLIPSTREAM", 24, Color("5ec8ff"), "extrabold", true)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_child(l)


# ------------------------------------------------------------ tyres and pits

var _tyre_btn: Button
var _tyre_badge: TyreBadge
var _tyre_lbl: Label
var _tyre_bar: ColorRect

## Tyre panel, right of the rev gauge: compound, wear, and BOX (tap).
func _build_tyres(root: Control) -> void:
	_tyre_btn = Button.new()
	_tyre_btn.focus_mode = Control.FOCUS_NONE
	_tyre_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_tyre_btn.offset_left = 172
	_tyre_btn.offset_right = 352
	_tyre_btn.offset_top = -96
	_tyre_btn.offset_bottom = -26
	_tyre_btn.visible = false
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.75))
	for st in ["normal", "hover", "pressed", "focus"]:
		_tyre_btn.add_theme_stylebox_override(st, sb)
	_tyre_btn.pressed.connect(func(): box_requested.emit())
	root.add_child(_tyre_btn)
	# Damage, just above it (scripts/car_damage.gd): mended at the stop.
	_damage = PanelContainer.new()
	_damage.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.INK, 0.8), false, UIStyle.RED, 6))
	_damage.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_damage.offset_left = 172
	_damage.offset_right = 352
	_damage.offset_top = -136
	_damage.offset_bottom = -102
	_damage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage.visible = false
	root.add_child(_damage)
	_damage_lbl = UIStyle.label("", 15, UIStyle.PAPER, "bold", true)
	_damage_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_damage_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage.add_child(_damage_lbl)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -10
	h.add_theme_constant_override("separation", 10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tyre_btn.add_child(h)
	_tyre_badge = TyreBadge.new()
	_tyre_badge.custom_minimum_size = Vector2(46, 46)
	_tyre_badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_tyre_badge)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	_tyre_lbl = UIStyle.label("", 20, UIStyle.PAPER, "extrabold", true)
	v.add_child(_tyre_lbl)
	var back := ColorRect.new()
	back.color = Color(UIStyle.PAPER, 0.15)
	back.custom_minimum_size = Vector2(0, 7)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(back)
	_tyre_bar = ColorRect.new()
	_tyre_bar.size = Vector2(0, 7)
	_tyre_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(_tyre_bar)


var _damage: PanelContainer
var _damage_lbl: Label

## What's broken on your car ("" when nothing is).
func set_damage(what: String) -> void:
	if _damage == null:
		return
	_damage_lbl.text = what.substr(0, 1).to_upper() + what.substr(1) if what != "" else ""
	_damage_lbl.add_theme_color_override("font_color", UIStyle.RED if what.contains("gone") else UIStyle.YELLOW)
	_damage.visible = what != "" and _tyre_btn != null and _tyre_btn.visible


func set_tyres(compound: String, wear: float, box: bool, next: String, pitting: bool, limiter := false) -> void:
	if _tyre_btn == null:
		return
	_tyre_btn.visible = gauge.visible
	if _damage != null:
		_damage.visible = _damage_lbl.text != "" and gauge.visible
	_tyre_badge.compound = compound
	var left := 1.0 - clampf(wear, 0.0, 1.0)
	if pitting and limiter:
		_tyre_lbl.text = "LIMITER 80" if fmod(_pulse, 0.8) < 0.55 else ""
	elif pitting:
		_tyre_lbl.text = "PIT LANE"
	elif box:
		_tyre_lbl.text = "BOX > " + String(Tyres.LETTER.get(next, "M"))
	else:
		_tyre_lbl.text = "%d%%  BOX?" % int(round(left * 100.0)) if wear > 0.7 else "%d%%" % int(round(left * 100.0))
	_tyre_lbl.add_theme_color_override("font_color", UIStyle.YELLOW if box or pitting else (UIStyle.RED if wear > 0.8 else UIStyle.PAPER))
	_tyre_bar.size.x = (_tyre_bar.get_parent() as Control).size.x * left
	_tyre_bar.color = UIStyle.GREEN if wear < 0.6 else (UIStyle.YELLOW if wear < 0.8 else UIStyle.RED)
	var sb := _tyre_btn.get_theme_stylebox("normal") as StyleBoxFlat
	sb.border_color = UIStyle.YELLOW
	sb.set_border_width_all(3 if box else 0)


# ------------------------------------------------------------ pit board

var _pit_pick: PanelContainer
var _pit_pick_row: HBoxContainer
var _pit_pick_time := 0.0
var _pit_info: Label

## Tyre choice above the tyre panel: tap a compound to box this lap for it
## (the engineer's pick is marked), or stay out.
func _build_pit_picker(root: Control) -> void:
	_pit_pick = PanelContainer.new()
	_pit_pick.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.INK, 0.9), false, UIStyle.YELLOW, 6))
	_pit_pick.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_pit_pick.offset_left = 92
	_pit_pick.offset_right = 520
	_pit_pick.offset_top = -214
	_pit_pick.offset_bottom = -104
	_pit_pick.visible = false
	root.add_child(_pit_pick)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_pit_pick.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 14)
	v.add_child(top)
	top.add_child(UIStyle.label("Box this lap for:", 17, UIStyle.YELLOW, "bold", true))
	_pit_info = UIStyle.label("", 16, UIStyle.PAPER, "semibold", true)
	top.add_child(_pit_info)
	_pit_pick_row = HBoxContainer.new()
	_pit_pick_row.add_theme_constant_override("separation", 8)
	v.add_child(_pit_pick_row)


func open_pit_picker(recommended: String, boxed: bool, current: String, info := "") -> void:
	if _pit_pick.visible:
		_pit_pick.visible = false
		return
	_pit_info.text = info
	_pit_info.visible = info != ""
	for c in _pit_pick_row.get_children():
		c.queue_free()
	for comp in Tyres.COMPOUNDS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(78, 66)
		var chosen: bool = boxed and comp == current
		var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.95), false)
		if comp == recommended:
			sb.border_color = UIStyle.YELLOW
			sb.set_border_width_all(3)
		if chosen:
			sb.bg_color = Color(UIStyle.YELLOW, 0.35)
		for st in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, sb)
		var h := HBoxContainer.new()
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		var badge := TyreBadge.new()
		badge.compound = comp
		badge.custom_minimum_size = Vector2(42, 42)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(badge)
		var c: String = comp
		b.pressed.connect(func():
			_pit_pick.visible = false
			box_choice.emit(c))
		_pit_pick_row.add_child(b)
	if boxed:
		var stay := UIStyle.button("Stay out", func():
			_pit_pick.visible = false
			box_choice.emit(""), false, 18)
		stay.custom_minimum_size = Vector2(96, 66)
		_pit_pick_row.add_child(stay)
	_pit_pick.reset_size()
	_pit_pick.visible = true
	_pit_pick_time = 6.0


var _stop: PanelContainer
var _stop_time: Label
var _stop_note: Label
var _stop_bar: ColorRect
var _stop_need := 0.0
var _stop_hide := 0.0

## The stop: a timer from the moment the car stops, and how the crew are
## getting on.
func _build_pit_stop(root: Control) -> void:
	_stop = PanelContainer.new()
	_stop.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.INK, 0.86), false, UIStyle.YELLOW, 6))
	_stop.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_stop.offset_left = -130
	_stop.offset_right = 130
	_stop.offset_top = 262
	_stop.offset_bottom = 380
	_stop.visible = false
	_stop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_stop)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stop.add_child(v)
	var t := UIStyle.label("PIT STOP", 17, UIStyle.YELLOW, "extrabold", true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_stop_time = UIStyle.label("0.0", 48, UIStyle.PAPER, "extrabold", true)
	_stop_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_stop_time)
	var back := ColorRect.new()
	back.color = Color(UIStyle.PAPER, 0.15)
	back.custom_minimum_size = Vector2(220, 6)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(back)
	_stop_bar = ColorRect.new()
	_stop_bar.color = UIStyle.YELLOW
	_stop_bar.size = Vector2(0, 6)
	back.add_child(_stop_bar)
	_stop_note = UIStyle.label("", 16, UIStyle.RED, "bold", true)
	_stop_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_stop_note)


func show_pit_stop(need: float, slow: bool, penalty := 0.0) -> void:
	_stop_need = need
	_stop_time.text = "0.0"
	_stop_time.add_theme_color_override("font_color", UIStyle.PAPER)
	_stop_note.text = ("Serving %d s penalty" % int(round(penalty))) if penalty > 0.0 else ("Slow stop!" if slow else "")
	_stop_bar.size.x = 0.0
	_stop.visible = true
	_stop_hide = 0.0


func update_pit_stop(t: float) -> void:
	if not _stop.visible:
		return
	_stop_time.text = "%.1f" % t
	_stop_bar.size.x = 220.0 * clampf(t / maxf(_stop_need, 0.1), 0.0, 1.0)


## A restart: no stop in progress any more.
func hide_pit_stop() -> void:
	if _stop != null:
		_stop.visible = false
		_stop_hide = 0.0


func finish_pit_stop(t: float) -> void:
	_stop_time.text = "%.1f s" % t
	_stop_time.add_theme_color_override("font_color", UIStyle.GREEN if t < 3.0 else (UIStyle.YELLOW if t < 4.5 else UIStyle.RED))
	_stop_bar.size.x = 220.0
	_stop_bar.color = UIStyle.GREEN
	_stop_hide = 2.2


func _pit_ui_tick(delta: float) -> void:
	if _pit_pick_time > 0.0:
		_pit_pick_time -= delta
		if _pit_pick_time <= 0.0:
			_pit_pick.visible = false
	if _stop_hide > 0.0:
		_stop_hide -= delta
		if _stop_hide <= 0.0:
			_stop.visible = false
			_stop_bar.color = UIStyle.YELLOW


## A tyre: dark rubber ring with the compound's coloured band and letter.
class TyreBadge extends Control:
	var compound := "medium":
		set(v):
			if v != compound:
				compound = v
				queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(0.08, 0.08, 0.09))
		draw_arc(c, r * 0.72, 0, TAU, 40, Tyres.COLOR.get(compound, Color.WHITE), r * 0.16, true)
		var f := UIStyle.font("extrabold", false)
		var fs := int(r * 0.9)
		var t := String(Tyres.LETTER.get(compound, "M"))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, c + Vector2(-w * 0.5, fs * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)


# ------------------------------------------------------------ radio and flags

var _radio: PanelContainer
var _radio_lbl: Label
var _radio_time := 0.0
var _flag: PanelContainer
var _flag_lbl: Label
var _flag_swatch: ColorRect
var _flag_kind := ""
var _flag_text := ""


## Race engineer messages: a radio card under the timing tower.
func _build_radio(root: Control) -> void:
	_radio = PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.88), true, UIStyle.GREEN)
	_radio.add_theme_stylebox_override("panel", sb)
	# Right-hand side, under the lap timing (the tower can be the whole field).
	_radio.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_radio.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_radio.offset_right = -16
	_radio.offset_top = 300
	_radio.custom_minimum_size = Vector2(0, 0)
	_radio.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_radio.visible = false
	root.add_child(_radio)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	_radio.add_child(v)
	v.add_child(UIStyle.label("RADIO", 16, UIStyle.GREEN, "extrabold", true))
	_radio_lbl = UIStyle.label("", 21, UIStyle.PAPER, "bold")
	_radio_lbl.custom_minimum_size = Vector2(400, 0)
	_radio_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_radio_lbl)


func show_radio(text: String, secs := 4.5) -> void:
	if _radio == null:
		return
	_radio_lbl.text = text
	_radio.visible = text != "" and gauge.visible
	_radio_lbl.custom_minimum_size.x = clampf(UIStyle.font("bold").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 4.0, 160.0, 400.0)
	_radio.reset_size()
	_radio.offset_left = _radio.offset_right - _radio.size.x
	_radio_time = secs


## Flag signal at the top of the screen: yellow, blue, or none ("").
func _build_flag(root: Control) -> void:
	_flag = PanelContainer.new()
	_flag.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.9)))
	_flag.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_flag.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_flag.offset_top = 18
	_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flag.visible = false
	root.add_child(_flag)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_flag.add_child(h)
	_flag_swatch = ColorRect.new()
	_flag_swatch.custom_minimum_size = Vector2(46, 32)
	_flag_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_flag_swatch)
	_flag_lbl = UIStyle.label("", 26, UIStyle.PAPER, "extrabold", true)
	h.add_child(_flag_lbl)


func set_flag(kind: String, text := "") -> void:
	if _flag == null or (kind == _flag_kind and text == _flag_text):
		return
	_flag_kind = kind
	_flag_text = text
	_flag.visible = kind != ""
	match kind:
		"yellow":
			_flag_swatch.color = Color("ffd21f")
			_flag_lbl.text = text if text != "" else "YELLOW FLAG"
		"double":
			_flag_swatch.color = Color("ffd21f")
			_flag_lbl.text = text if text != "" else "DOUBLE YELLOW: slow down"
		"vsc":
			_flag_swatch.color = Color("ffd21f")
			_flag_lbl.text = text if text != "" else "VIRTUAL SAFETY CAR"
		"sc":
			_flag_swatch.color = Color("ffd21f")
			_flag_lbl.text = text if text != "" else "SAFETY CAR"
		"chequered":
			_flag_swatch.color = UIStyle.PAPER
			_flag_lbl.text = text if text != "" else "CHEQUERED FLAG"
		"blue":
			_flag_swatch.color = Color("2a7cff")
			_flag_lbl.text = text if text != "" else "BLUE FLAG: let them by"
		"green":
			_flag_swatch.color = UIStyle.GREEN
			_flag_lbl.text = "GREEN: track clear"
	_flag.reset_size()


# ------------------------------------------------------------ race control

var _rc: PanelContainer
var _rc_lbl: Label
var _rc_time := 0.0
var _rc_lines: Array[String] = []

## Race control messages, top centre under the flag (the last two, ~6 s).
func _build_race_control(root: Control) -> void:
	_rc = PanelContainer.new()
	var sb := UIStyle.panel(Color(0.02, 0.03, 0.07, 0.9), true, Color("ffd21f"))
	_rc.add_theme_stylebox_override("panel", sb)
	_rc.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_rc.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_rc.offset_top = 72
	_rc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rc.visible = false
	root.add_child(_rc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rc.add_child(v)
	v.add_child(UIStyle.label("RACE CONTROL", 14, Color("ffd21f"), "extrabold", true))
	_rc_lbl = UIStyle.label("", 19, UIStyle.PAPER, "bold")
	_rc_lbl.custom_minimum_size = Vector2(0, 0)
	v.add_child(_rc_lbl)


func show_race_control(text: String, mine := false) -> void:
	if _rc == null or (_rc_lines.has(text) and _rc_time > 0.0):
		return                       # (already up)
	_rc_lines.append(text)
	while _rc_lines.size() > 2:
		_rc_lines.pop_front()
	_rc_lbl.text = "\n".join(_rc_lines)
	_rc_lbl.add_theme_color_override("font_color", UIStyle.APEX if mine else UIStyle.PAPER)
	_rc.visible = gauge.visible
	_rc.reset_size()
	_rc.offset_left = -_rc.size.x * 0.5
	_rc.offset_right = _rc.size.x * 0.5
	_rc_time = 6.0


# ------------------------------------------------------------ ideal lap

var _ideal_lbl: Label

## Your time against the ideal-lap ghost (NAN: hidden).
func set_ideal_delta(delta: float, ideal_time: float) -> void:
	if is_nan(delta):
		if _ideal_lbl != null:
			_ideal_lbl.visible = false
		return
	if _ideal_lbl == null:
		# (Under the lap timer, top right: the middle stays clear.)
		_ideal_lbl = UIStyle.outlined(UIStyle.label("", 22, UIStyle.PURPLE, "extrabold", true), 5)
		_ideal_lbl.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		_ideal_lbl.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		_ideal_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_ideal_lbl.offset_top = 228
		_ideal_lbl.offset_left = -420
		_ideal_lbl.offset_right = -28
		_ideal_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gauge.get_parent().add_child(_ideal_lbl)
	_ideal_lbl.text = "IDEAL %s   %s%.2f" % [fmt_time(ideal_time) if ideal_time > 0.0 else "", "+" if delta >= 0.0 else "-", absf(delta)]
	_ideal_lbl.add_theme_color_override("font_color", UIStyle.GREEN if delta < 0.0 else (UIStyle.PURPLE if delta < 1.0 else UIStyle.PAPER))
	_ideal_lbl.visible = gauge.visible


# ------------------------------------------------------------ pit guide

var _pit_guide: Label

## Driving your own stop: distance to your box, then STOP.
func set_pit_guide(text: String, color: Color) -> void:
	if _pit_guide == null:
		_pit_guide = UIStyle.outlined(UIStyle.label("", 40, UIStyle.YELLOW, "extrabold", true), 6)
		_pit_guide.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_pit_guide.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_pit_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_pit_guide.offset_top = 410
		_pit_guide.offset_left = -300
		_pit_guide.offset_right = 300
		_pit_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gauge.get_parent().add_child(_pit_guide)
	_pit_guide.text = text
	_pit_guide.add_theme_color_override("font_color", color)
	_pit_guide.visible = text != "" and gauge.visible


# ------------------------------------------------------------ penalty card

var _pen_card: PanelContainer
var _pen_big: Label
var _pen_why: Label
var _pen_time := 0.0

## Your time penalty: one card in the middle of the screen for a few seconds.
## Your penalty: a compact strip at the top (out of the way of the road),
## like the broadcast graphic: "+5s" in a red block, the reason beside it.
func show_penalty(secs: int, why: String) -> void:
	if _pen_card == null:
		_pen_card = PanelContainer.new()
		var sb := UIStyle.panel(Color(UIStyle.INK, 0.9), true, UIStyle.RED, 4)
		sb.content_margin_left = 0
		sb.content_margin_top = 0
		sb.content_margin_bottom = 0
		_pen_card.add_theme_stylebox_override("panel", sb)
		_pen_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
		_pen_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_pen_card.offset_top = 122
		_pen_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gauge.get_parent().add_child(_pen_card)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pen_card.add_child(row)
		var block := PanelContainer.new()
		var bs := UIStyle.panel(UIStyle.RED, true, Color(0, 0, 0, 0), 3)
		bs.content_margin_left = 12
		bs.content_margin_right = 12
		block.add_theme_stylebox_override("panel", bs)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(block)
		_pen_big = UIStyle.label("", 30, UIStyle.PAPER, "extrabold", true)
		_pen_big.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		block.add_child(_pen_big)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -6)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(v)
		var head := UIStyle.label("TIME PENALTY", 18, UIStyle.PAPER, "extrabold", true)
		v.add_child(head)
		_pen_why = UIStyle.label("", 15, UIStyle.FOG, "semibold")
		v.add_child(_pen_why)
	_pen_big.text = "+%ds" % secs
	_pen_why.text = (why[0].to_upper() + why.substr(1) if why.length() > 0 else "") + ", served at your next stop"
	_pen_card.visible = gauge.visible
	# (Under the running order board when that's open.)
	_pen_card.offset_top = (_board.offset_top + _board.size.y + 10.0) if _board != null and _board.visible else 122.0
	_pen_card.reset_size()
	_pen_card.offset_left = -_pen_card.size.x * 0.5
	_pen_card.offset_right = _pen_card.size.x * 0.5
	_pen_card.modulate.a = 1.0
	_pen_time = 4.0


# ------------------------------------------------------------ action button

var _action: Button

func _build_action(root: Control) -> void:
	_action = UIStyle.button("", Callable(), false, 24)
	_action.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_action.offset_left = -150
	_action.offset_right = 150
	_action.offset_top = 150
	_action.offset_bottom = 212
	_action.visible = false
	root.add_child(_action)


## A single button under the banner (e.g. "Skip qualifying").
func show_action(text: String, cb: Callable) -> void:
	for c in _action.pressed.get_connections():
		_action.pressed.disconnect(c["callable"])
	_action.text = text
	_action.pressed.connect(cb)
	_action.visible = true


func hide_action() -> void:
	_action.visible = false


## Qualifying classification, your tyre choice for the race, and Start.
func show_quali(rows: Array, compound: String, weather: String, on_start: Callable) -> void:
	for c in results_panel.get_children():
		c.queue_free()
	touch.release_all()
	touch.visible = false
	_set_live_visible(false)
	var chosen := [compound]
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28 if side != "left" else 44)
	results_panel.add_child(margin)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	margin.add_child(cols)
	var me := {}
	for r in rows:
		if r["player"]:
			me = r
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(420, 0)
	left.add_theme_constant_override("separation", 4)
	cols.add_child(left)
	left.add_child(UIStyle.label("Qualifying", 30, UIStyle.FOG, "bold", true))
	left.add_child(UIStyle.label("P%d" % int(me.get("pos", 0)), 120, UIStyle.APEX if int(me.get("pos", 99)) <= 3 else UIStyle.PAPER, "extrabold", true))
	left.add_child(UIStyle.label(String(me.get("time", "")) + ("   pole!" if int(me.get("pos", 0)) == 1 else ""), 30, UIStyle.PURPLE if int(me.get("pos", 0)) == 1 else UIStyle.PAPER, "bold", true))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp)
	var wl := {"dry": "Dry race", "wet": "Wet race: wets are fitted", "changing": "Rain expected during the race"}
	left.add_child(UIStyle.label("Race tyres, " + String(wl.get(weather, "")).to_lower(), 20, UIStyle.FOG, "bold", true))
	var tyres := HBoxContainer.new()
	tyres.add_theme_constant_override("separation", 8)
	left.add_child(tyres)
	var btns := {}
	var paint := func():
		for k in btns:
			var b: Button = btns[k]
			var sb := UIStyle.panel(Color(UIStyle.TARMAC_2, 0.95) if k != chosen[0] else Color(Tyres.COLOR[k], 0.9))
			for st in ["normal", "hover", "pressed", "focus"]:
				b.add_theme_stylebox_override(st, sb)
			b.add_theme_color_override("font_color", UIStyle.INK if k == chosen[0] else UIStyle.PAPER)
			b.add_theme_color_override("font_hover_color", UIStyle.INK if k == chosen[0] else UIStyle.PAPER)
	for k in Tyres.COMPOUNDS:
		var b := UIStyle.button(String(Tyres.NAMES[k]), func():
			chosen[0] = k
			paint.call(), false, 22)
		b.custom_minimum_size = Vector2(0, 58)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tyres.add_child(b)
		btns[k] = b
	paint.call()
	var go := UIStyle.button("Start the race", func():
		results_panel.visible = false
		touch.visible = true
		_set_live_visible(true)
		on_start.call(chosen[0]), true, 34)
	UIStyle.make_go(go, 34)
	go.custom_minimum_size = Vector2(0, 80)
	left.add_child(go)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)
	right.add_child(UIStyle.label("Starting grid", 36, UIStyle.PAPER, "extrabold", true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 24
	right.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	for r in rows:
		var rr: Dictionary = r.duplicate()
		rr["best"] = r["time"]
		rr["fastest"] = int(r["pos"]) == 1
		list.add_child(_result_row(rr))
	results_panel.visible = true


func set_tow(t: float) -> void:
	if _tow == null:
		return
	var on := t > 0.12 and gauge.visible
	_tow.visible = on
	if on:
		_tow_bar.size.x = (_tow.size.x - 12.0) * clampf(t, 0.0, 1.0)


## 0 hidden, 1 not available, 2 available (opens on the next straight), 3 open.
func set_drs(st: int) -> void:
	if st == _drs_state:
		return
	_drs_state = st
	_drs.visible = st > 0
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.75))
	sb.set_border_width_all(0)
	match st:
		2:
			sb.border_color = UIStyle.GREEN
			sb.set_border_width_all(3)
			_drs_lbl.add_theme_color_override("font_color", UIStyle.GREEN)
		3:
			sb.bg_color = UIStyle.GREEN
			_drs_lbl.add_theme_color_override("font_color", UIStyle.INK)
		_:
			_drs_lbl.add_theme_color_override("font_color", Color(UIStyle.FOG, 0.7))
	_drs.add_theme_stylebox_override("panel", sb)


func _build_minimap(root: Control) -> void:
	minimap = MiniMap.new()
	# Beside the timing panel (placed each frame in _place_minimap), so the
	# panel can grow without covering it.
	minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	minimap.size = Vector2(180, 180)
	root.add_child(minimap)


func _build_messages(root: Control) -> void:
	center_label = UIStyle.outlined(UIStyle.label("", 132, UIStyle.PAPER, "extrabold", true), 10)
	center_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(center_label)

	banner = PanelContainer.new()
	banner.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.9), true, UIStyle.APEX))
	banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	banner.offset_top = 176
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.visible = false
	root.add_child(banner)
	banner_label = UIStyle.label("", 34, UIStyle.PAPER, "bold", true)
	banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(banner_label)

	warn = PanelContainer.new()
	warn.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.9), true, UIStyle.YELLOW))
	warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	warn.grow_horizontal = Control.GROW_DIRECTION_BOTH
	warn.offset_top = 240
	warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	warn.visible = false
	root.add_child(warn)
	warn_label = UIStyle.label("", 24, UIStyle.YELLOW, "bold", true)
	warn.add_child(warn_label)


var _clock: PanelContainer
var _clock_lbl: Label
var _clock_add: Label
var _clock_add_time := 0.0
var _clock_text := ""


## Checkpoint run: the clock, top middle, and what the last gate added.
func _build_clock(root: Control) -> void:
	_clock = PanelContainer.new()
	_clock.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.88), true, UIStyle.APEX))
	_clock.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_clock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_clock.offset_top = 16
	_clock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock.visible = false
	root.add_child(_clock)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -8)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clock.add_child(v)
	_clock_lbl = UIStyle.label("", 44, UIStyle.PAPER, "display")
	_clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_lbl.custom_minimum_size = Vector2(190, 0)
	v.add_child(_clock_lbl)
	_clock_add = UIStyle.label("", 28, UIStyle.GREEN, "bold", true)
	_clock_add.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock_add.modulate.a = 0.0
	v.add_child(_clock_add)


## secs < 0 hides the clock; added > 0 flashes "+x.x s" under it.
func set_clock(secs: float, added := 0.0) -> void:
	if _clock == null:
		return
	if secs < 0.0:
		_clock.visible = false
		return
	_clock.visible = true
	var txt := "%.1f" % secs
	if txt != _clock_text:
		_clock_text = txt
		_clock_lbl.text = txt
		var col := UIStyle.RED if secs < 5.0 else (UIStyle.YELLOW if secs < 10.0 else UIStyle.PAPER)
		_clock_lbl.add_theme_color_override("font_color", col)
	if added > 0.0:
		_clock_add.text = "+%.1f s" % added
		_clock_add.modulate.a = 1.0
		_clock_add_time = 1.6


func _build_lights(root: Control) -> void:
	lights_box = PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.INK, 0.9), false, Color(0, 0, 0, 0), 12)
	sb.set_content_margin_all(14)
	lights_box.add_theme_stylebox_override("panel", sb)
	lights_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lights_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lights_box.offset_top = 30
	lights_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lights_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	lights_box.add_child(h)
	for i in range(5):
		var pod := VBoxContainer.new()
		pod.add_theme_constant_override("separation", 8)
		h.add_child(pod)
		for k in range(2):
			var lamp := Panel.new()
			lamp.custom_minimum_size = Vector2(46, 46)
			lamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pod.add_child(lamp)
			lights.append(lamp)
	lights_box.visible = false


# ------------------------------------------------------------ pause menu

func _build_pause_menu(root: Control) -> void:
	pause_panel = ColorRect.new()
	(pause_panel as ColorRect).color = Color(UIStyle.INK, 0.6)
	pause_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(pause_panel)
	var frame := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.97), false, UIStyle.APEX, 6)
	sb.set_content_margin_all(26)
	frame.add_theme_stylebox_override("panel", sb)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 60
	frame.offset_right = -60
	frame.offset_top = 40
	frame.offset_bottom = -40
	pause_panel.add_child(frame)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 34)
	frame.add_child(cols)

	# Left: what to do next.
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(330, 0)
	left.add_theme_constant_override("separation", 12)
	cols.add_child(left)
	left.add_child(UIStyle.label("Paused", 36, UIStyle.PAPER, "display"))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
	left.add_child(gap)
	_menu_buttons["resume"] = _menu_button(left, "Resume", func(): set_paused(false), true)
	_menu_buttons["restart"] = _menu_button(left, "Restart", func():
		set_paused(false)
		restart_requested.emit())
	_menu_buttons["reset"] = _menu_button(left, "Put car back on track", func():
		set_paused(false)
		reset_requested.emit())
	_menu_buttons["replay"] = _menu_button(left, "Watch replay", func(): replay_requested.emit())
	_menu_buttons["photo"] = _menu_button(left, "Photo mode", func(): photo_requested.emit())
	_menu_buttons["photo"].visible = not net_mode
	_menu_buttons["share"] = _menu_button(left, "Share my best lap", func():
		set_paused(false)
		share_requested.emit())
	_menu_buttons["share"].visible = share_available
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp)
	_menu_buttons["quit"] = _menu_button(left, "Quit to menu", func(): menu_requested.emit())
	_menu_buttons["quit"].add_theme_color_override("font_color", UIStyle.STOP)
	_menu_buttons["quit"].add_theme_color_override("font_hover_color", UIStyle.STOP)

	# Right: driving settings, as rows of setting + value.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	right.add_child(UIStyle.label("Driving", 30, UIStyle.FOG, "bold", true))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.scroll_deadzone = 24       # a slightly moving tap still presses a button
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	scroll.add_child(v)
	_setting(v, "controls", "Steering", func():
		var order := ["tilt", "drag", "buttons"]
		var i := order.find(String(save.get_setting("control_mode")))
		save.set_setting("control_mode", order[(i + 1) % order.size()]))
	_setting(v, "sens", "Steering sensitivity", func():
		var steps := [0.6, 0.8, 1.0, 1.3, 1.6, 2.0]
		var cur := float(save.get_setting("tilt_sensitivity"))
		var nxt: float = steps[0]
		for s in steps:
			if s > cur + 0.01:
				nxt = s
				break
		save.set_setting("tilt_sensitivity", nxt))
	_setting(v, "invert", "Invert tilt", func(): _toggle("invert_tilt"))
	_setting(v, "auto", "Auto-accelerate", func(): _toggle("auto_accelerate"))
	_setting(v, "steer_assist", "Steering assist", func(): _cycle_level("steer_assist"))
	_setting(v, "brake_assist", "Brake assist", func(): _cycle_level("brake_assist"))
	_setting(v, "tc", "Traction control", func(): _toggle("traction_control"))
	_setting(v, "abs", "ABS", func(): _toggle("abs"))
	_setting(v, "line", "Racing line", func(): _toggle("racing_line"))
	_setting(v, "ghost", "Ghost car: your best (time trial)", func(): _toggle("ghost"))
	_setting(v, "ideal_ghost", "Ghost car: the ideal lap", func(): _toggle("ideal_ghost"))
	_setting(v, "pit_mode", "Pit stops", func(): save.set_setting("pit_mode", "auto" if save.get_setting("pit_mode") == "manual" else "manual"))
	_setting(v, "vibration", "Vibration", func(): _toggle("vibration"))
	_setting(v, "speed_blur", "Speed blur", func(): _toggle("speed_blur"))
	_setting(v, "engineer", "Race engineer radio", func(): _toggle("engineer"))
	_setting(v, "share_laps", "Online leaderboard: share my laps", func(): _toggle("share_laps"))
	_setting(v, "graphics", "Graphics", func():
		save.set_setting("graphics", "saver" if save.get_setting("graphics") != "saver" else "high"))
	_refresh_menu()


func _menu_button(parent: Node, text: String, cb: Callable, primary := false) -> Button:
	var b := UIStyle.button(text, cb, primary, 28)
	if primary:
		UIStyle.make_go(b, 30)
	b.custom_minimum_size = Vector2(0, 68)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(b)
	return b


## Off -> Moderate -> Full -> Off.
func _cycle_level(key: String) -> void:
	var order := ["off", "moderate", "full"]
	var cur: float = save.assist_level(key)
	var i := 0 if cur <= 0.0 else (1 if cur < 1.0 else 2)
	save.set_setting(key, order[(i + 1) % 3])


func _level_name(key: String) -> String:
	var cur: float = save.assist_level(key)
	return "Off" if cur <= 0.0 else ("Moderate" if cur < 1.0 else "Full")


func _toggle(key: String) -> void:
	save.set_setting(key, not bool(save.get_setting(key)))


## A settings row: name on the left, current value on the right; tap to change.
func _setting(parent: Node, key: String, text: String, change: Callable) -> void:
	var b := UIStyle.button("", func():
		change.call()
		_refresh_menu(), false, 24)
	b.custom_minimum_size = Vector2(0, 62)
	parent.add_child(b)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 26
	h.offset_right = -26
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var name := UIStyle.label(text, 24, UIStyle.PAPER, "semibold")
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name.size_flags_vertical = Control.SIZE_FILL
	h.add_child(name)
	var val := UIStyle.label("", 24, UIStyle.APEX, "bold", true)
	val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	val.size_flags_vertical = Control.SIZE_FILL
	h.add_child(val)
	_menu_buttons[key] = val


func _refresh_menu() -> void:
	var on_off := func(k: String) -> String: return "On" if bool(save.get_setting(k)) else "Off"
	var control := String(save.get_setting("control_mode"))
	(_menu_buttons["controls"] as Label).text = {"tilt": "Tilt phone", "drag": "Wheel (left thumb)", "buttons": "Buttons"}.get(control, "Tilt phone")
	(_menu_buttons["sens"] as Label).text = "%.1fx" % float(save.get_setting("tilt_sensitivity"))
	(_menu_buttons["invert"] as Label).text = on_off.call("invert_tilt")
	(_menu_buttons["auto"] as Label).text = on_off.call("auto_accelerate")
	(_menu_buttons["steer_assist"] as Label).text = _level_name("steer_assist")
	(_menu_buttons["brake_assist"] as Label).text = _level_name("brake_assist")
	(_menu_buttons["tc"] as Label).text = on_off.call("traction_control")
	(_menu_buttons["abs"] as Label).text = on_off.call("abs")
	(_menu_buttons["line"] as Label).text = on_off.call("racing_line")
	(_menu_buttons["ghost"] as Label).text = on_off.call("ghost")
	(_menu_buttons["ideal_ghost"] as Label).text = on_off.call("ideal_ghost")
	(_menu_buttons["pit_mode"] as Label).text = "You drive" if save.get_setting("pit_mode") != "auto" else "Automatic"
	(_menu_buttons["vibration"] as Label).text = on_off.call("vibration")
	(_menu_buttons["speed_blur"] as Label).text = on_off.call("speed_blur")
	(_menu_buttons["engineer"] as Label).text = on_off.call("engineer")
	(_menu_buttons["share_laps"] as Label).text = on_off.call("share_laps")
	(_menu_buttons["graphics"] as Label).text = "Battery saver" if save.get_setting("graphics") == "saver" else "High"
	touch.configure(control, bool(save.get_setting("auto_accelerate")), float(save.get_setting("tilt_sensitivity")))
	settings_changed.emit()


func set_paused(p: bool) -> void:
	get_tree().paused = p and not net_mode
	pause_panel.visible = p
	if p:
		# On top of everything made since (the running-order board, pit
		# guide, penalty card): those would cover the menu and take its taps.
		pause_panel.move_to_front()
	touch.release_all()
	if not p:
		save.save()


func is_paused() -> bool:
	return get_tree().paused


# ------------------------------------------------------------ live display

static func fmt_time(seconds: float) -> String:
	return UIStyle.fmt_time(seconds)


func set_camera_name(n: String) -> void:
	cam_button.text = n


func update_timing(lap: int, lap_time: float, last: float, best: float, valid: bool) -> void:
	_lap_lbl.text = ("Lap %d/%d" % [maxi(lap, 1), _total_laps]) if _race_mode else ("Lap %d" % maxi(lap, 1))
	_time_lbl.text = fmt_time(lap_time)
	if valid != _last_valid:
		_last_valid = valid
		_time_lbl.add_theme_color_override("font_color", UIStyle.PAPER if valid else UIStyle.RED)
	_last_val.text = fmt_time(last)
	_best_val.text = fmt_time(best)
	if best > 0.0 and absf(best - _best_seen) > 0.0005:
		_best_seen = best
		_best_val.add_theme_color_override("font_color", UIStyle.PURPLE)


func show_sector(k: int, t: float, delta: float, colour: Color) -> void:
	if k == 0:
		for b in _sector_bars:
			b.color = Color(UIStyle.PAPER, 0.15)
	_sector_bars[k].color = colour
	_delta_lbl.visible = true
	var d := ("  %+.3f" % delta) if absf(delta) > 0.0005 else ""
	_delta_lbl.text = "Sector %d  %.3f%s" % [k + 1, t, d]
	_delta_lbl.add_theme_color_override("font_color", colour if colour != UIStyle.FOG else UIStyle.PAPER)
	_delta_time = 4.0


func reset_sectors() -> void:
	for b in _sector_bars:
		b.color = Color(UIStyle.PAPER, 0.15)
	for m in _mini_rects.size():
		_mini_cols[m] = MINI_IDLE
		_mini_rects[m].color = MINI_IDLE
	_mini_cur = 0
	_mini_lbl.modulate.a = 0.0
	minimap.clear_minis()


## Minisector m done in t seconds (t < 0: skipped). delta is vs your best.
func show_mini(m: int, t: float, delta: float, colour: Color) -> void:
	var count := _mini_rects.size()
	if m == 0:
		# A new lap: clear the old one except this first minisector.
		for i in count:
			_mini_cols[i] = MINI_IDLE
			_mini_rects[i].color = MINI_IDLE
		minimap.clear_minis()
	_mini_cols[m] = colour
	_mini_rects[m].color = colour
	minimap.set_mini(m, count, colour)
	_mini_cur = (m + 1) % count
	if t < 0.0:
		return
	var d := ("  %+.3f" % delta) if absf(delta) > 0.0005 else ""
	_mini_lbl.text = "Mini %d  %.3f%s" % [m + 1, t, d]
	_mini_lbl.add_theme_color_override("font_color", colour if colour != UIStyle.FOG else UIStyle.PAPER)
	_mini_lbl.modulate.a = 1.0
	_mini_time = 3.0


## Ideal lap (sum of your best minisectors), time trial only; t < 0 hides it.
func set_ideal(t: float) -> void:
	_ideal_val.get_parent().visible = t > 0.0
	_ideal_val.text = fmt_time(t)


## Results: rank points earned (with the breakdown) and progress to the next
## rank, animated from where you were; a banner when you move up.
func _rank_column(cols: Control, rank: Dictionary) -> void:
	var award: Dictionary = rank["award"]
	var before: int = rank["before"]
	var after: int = rank["after"]
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.add_theme_constant_override("separation", 2)
	cols.add_child(col)
	col.add_child(UIStyle.label("Rank points", 30, UIStyle.FOG, "bold", true))
	var gain := UIStyle.label("+0", 76, UIStyle.APEX, "extrabold", true)
	col.add_child(gain)
	for line in award["lines"]:
		var h := HBoxContainer.new()
		col.add_child(h)
		var n := UIStyle.label(String(line[0]), 20, UIStyle.FOG, "semibold")
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(n)
		h.add_child(UIStyle.label(String(line[1]), 20, UIStyle.PAPER, "bold", true))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)
	var promoted := Ranks.tier_index(after) > Ranks.tier_index(before) or Ranks.stars_of(after) > Ranks.stars_of(before)
	if promoted:
		var up := UIStyle.label("Promoted!", 30, Ranks.tier_color(after), "extrabold", true)
		col.add_child(up)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	var badge := RankBadge.new()
	badge.custom_minimum_size = Vector2(72, 80)
	badge.rp = before
	row.add_child(badge)
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", -4)
	row.add_child(names)
	var tier := UIStyle.label(Ranks.tier_name(before), 30, Ranks.tier_color(before), "extrabold", true)
	names.add_child(tier)
	var total := UIStyle.label("%d RP" % before, 20, UIStyle.FOG, "bold", true)
	names.add_child(total)
	var bar := _rank_bar(col)
	var next := UIStyle.label("", 19, UIStyle.FOG, "semibold")
	col.add_child(next)
	var set_rp := func(v: float):
		var rp := int(round(v))
		var pr := Ranks.progress(rp)
		bar.size.x = bar.get_parent().size.x * clampf(float(pr.x) / maxf(pr.y, 1), 0.0, 1.0)
		bar.color = Ranks.tier_color(rp)
		gain.text = "+%d" % (rp - before)
		total.text = "%d RP" % rp
		tier.text = Ranks.tier_name(rp)
		tier.add_theme_color_override("font_color", Ranks.tier_color(rp))
		badge.rp = rp
		next.text = "%d RP to %s" % [pr.y - pr.x, Ranks.next_name(rp)]
	set_rp.call(float(before))
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_interval(0.5)
	tw.tween_method(set_rp, float(before), float(after), 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Championship round: points scored, where that leaves you.
func _champ_column(cols: Control, reward: Dictionary, rank: Dictionary) -> void:
	var ev: Dictionary = reward["event"]
	var out: Dictionary = reward["champ"]
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.add_theme_constant_override("separation", 4)
	cols.add_child(col)
	col.add_child(UIStyle.label(String(ev.get("series_name", "Championship")), 22, UIStyle.FOG, "bold", true))
	col.add_child(UIStyle.label("Round %d of %d" % [int(ev["round"]) + 1, int(ev["rounds"])], 34, UIStyle.PAPER, "extrabold", true))
	col.add_child(UIStyle.label("+%d points" % int(out["gained"]), 64, UIStyle.APEX, "extrabold", true))
	var b := int(out["before"])
	var a := int(out["after"])
	var move := "" if a == b else ("  (up from P%d)" % b if a < b else "  (down from P%d)" % b)
	col.add_child(UIStyle.label("Championship: P%d%s" % [a, move], 24, UIStyle.GREEN if a < b else UIStyle.PAPER, "bold", true))
	if out.has("final"):
		var f: Dictionary = out["final"]
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, 10)
		col.add_child(sp)
		col.add_child(UIStyle.label("CHAMPION!" if int(f["position"]) == 1 else "Season over: P%d" % int(f["position"]), 40, UIStyle.YELLOW, "extrabold", true))
		if int(f.get("new_stars", 0)) > 0:
			col.add_child(UIStyle.label("+%d career stars" % int(f["new_stars"]), 24, UIStyle.YELLOW, "bold", true))
	_promoted_line(col, reward)
	var sp2 := Control.new()
	sp2.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp2)
	if not rank.is_empty():
		col.add_child(UIStyle.label("+%d RP   %s" % [int(rank["after"]) - int(rank["before"]), Ranks.tier_name(int(rank["after"]))], 22, Ranks.tier_color(int(rank["after"])), "bold", true))


## Promoted up the career ladder: the next series is open.
func _promoted_line(col: Control, reward: Dictionary) -> void:
	var to := String(reward.get("promoted", ""))
	if to == "":
		return
	var box := PanelContainer.new()
	var sb := UIStyle.panel(UIStyle.YELLOW, true, Color(0, 0, 0, 0), 4)
	sb.set_content_margin_all(10)
	box.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -2)
	box.add_child(v)
	v.add_child(UIStyle.label("Promoted to %s" % to, 30, Color.BLACK, "display"))
	v.add_child(UIStyle.label("Its career events and championship are open.", 17, Color.BLACK, "semibold"))
	col.add_child(box)


## Career event result: stars (new ones flash in), what they were for, and
## rank points.
func _reward_column(cols: Control, reward: Dictionary, rank: Dictionary) -> void:
	var ev: Dictionary = reward["event"]
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.add_theme_constant_override("separation", 4)
	cols.add_child(col)
	col.add_child(UIStyle.label(String(ev.get("series_name", "Career")), 22, UIStyle.FOG, "bold", true))
	col.add_child(UIStyle.label(Career.TYPE_NAMES.get(String(ev["type"]), "Race"), 34, UIStyle.PAPER, "extrabold", true))
	var stars := StarRow.new()
	stars.custom_minimum_size = Vector2(300, 84)
	stars.stars = int(reward["prev"])
	col.add_child(stars)
	var got := int(reward["stars"])
	var msg := ""
	if int(reward["new"]) > 0:
		msg = "%d new star%s!" % [int(reward["new"]), "" if int(reward["new"]) == 1 else "s"]
	elif got == 0:
		msg = "No stars this time"
	else:
		msg = "Matched your best"
	col.add_child(UIStyle.label(msg, 26, UIStyle.YELLOW if int(reward["new"]) > 0 else UIStyle.FOG, "bold", true))
	if String(ev["type"]) == "time_trial":
		var names := ["Gold", "Silver", "Bronze"]
		var tg: Array = reward["targets"]
		for k in mini(tg.size(), 3):
			var h := HBoxContainer.new()
			col.add_child(h)
			var n := UIStyle.label("%s  %d star%s" % [names[k], 3 - k, "" if k == 2 else "s"], 20, UIStyle.FOG, "semibold")
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(n)
			var beat: bool = float(reward["best"]) > 0.0 and float(reward["best"]) <= float(tg[k])
			h.add_child(UIStyle.label(UIStyle.fmt_time(float(tg[k])), 20, UIStyle.GREEN if beat else UIStyle.PAPER, "bold", true))
	else:
		col.add_child(UIStyle.label(String(Career.TYPE_RULES.get(String(ev["type"]), "")), 18, UIStyle.FOG, "medium"))
		(col.get_child(col.get_child_count() - 1) as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var rv: Dictionary = reward.get("rival", {})
	if not rv.is_empty():
		var txt := ("You beat %s (P%d)" if rv["beat"] else "%s beat you (P%d)") % [String(rv["name"]), int(rv["their_pos"])]
		col.add_child(UIStyle.label(txt, 24, UIStyle.GREEN if rv["beat"] else UIStyle.RED, "bold", true))
		col.add_child(UIStyle.label("Head to head: you %d - %d" % [int(rv["won"]), int(rv["lost"])], 19, UIStyle.FOG, "semibold"))
	for r in reward.get("rewards", []):
		var rl := UIStyle.label("Unlocked: " + String(r), 20, UIStyle.YELLOW, "bold", true)
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(rl)
	_promoted_line(col, reward)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)
	if not rank.is_empty():
		col.add_child(UIStyle.label("+%d RP   %s" % [int(rank["after"]) - int(rank["before"]), Ranks.tier_name(int(rank["after"]))], 22, Ranks.tier_color(int(rank["after"])), "bold", true))
	# New stars light up one by one.
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	for s in range(int(reward["prev"]) + 1, got + 1):
		tw.tween_interval(0.45)
		tw.tween_callback(func(): stars.stars = s)


var _res_lower: HBoxContainer


var _spec_bar: PanelContainer
var _spec_lbl: Label
var _spec_swatch: ColorRect


## Watching the race after your finish: the results make way for a bar
## with the car you're watching, arrows to change, and back to the results.
func show_spectate(on: bool) -> void:
	results_panel.visible = not on
	if _spec_bar == null:
		_spec_bar = PanelContainer.new()
		_spec_bar.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.9), true, UIStyle.APEX))
		_spec_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		_spec_bar.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_spec_bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
		_spec_bar.offset_bottom = -24
		add_child(_spec_bar)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 14)
		_spec_bar.add_child(h)
		var prev := UIStyle.button("‹", func(): spectate_step.emit(-1), false, 40)
		prev.custom_minimum_size = Vector2(76, 64)
		h.add_child(prev)
		_spec_swatch = ColorRect.new()
		_spec_swatch.custom_minimum_size = Vector2(10, 44)
		_spec_swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(_spec_swatch)
		_spec_lbl = UIStyle.label("", 30, UIStyle.PAPER, "extrabold", true)
		_spec_lbl.custom_minimum_size = Vector2(360, 0)
		_spec_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(_spec_lbl)
		var next := UIStyle.button("›", func(): spectate_step.emit(1), false, 40)
		next.custom_minimum_size = Vector2(76, 64)
		h.add_child(next)
		var back := UIStyle.button("Results", func(): spectate_close.emit(), true, 26)
		back.custom_minimum_size = Vector2(0, 64)
		h.add_child(back)
	_spec_bar.visible = on
	_spec_bar.move_to_front()


func set_spectate_label(text: String, col: Color) -> void:
	if _spec_lbl != null:
		_spec_lbl.text = text
		_spec_swatch.color = col


## One more button on the results screen, beside Replay and Menu.
func add_results_button(text: String) -> Button:
	if _res_lower == null or not is_instance_valid(_res_lower):
		return null
	# (A row of their own, under Replay and Menu.)
	var row := _res_lower.get_parent().get_node_or_null("Extra") as HBoxContainer
	if row == null:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 10)
		_res_lower.get_parent().add_child(gap)
		row = HBoxContainer.new()
		row.name = "Extra"
		row.add_theme_constant_override("separation", 12)
		_res_lower.get_parent().add_child(row)
	var b := UIStyle.button(text, Callable(), false, 24)
	b.custom_minimum_size = Vector2(0, 60)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_color_override("font_disabled_color", Color(UIStyle.PAPER, 0.8))
	row.add_child(b)
	return b


## Party modes with friends: the teams' points, or the series table.
func _party_column(cols: Control, reward: Dictionary, rank: Dictionary) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.add_theme_constant_override("separation", 6)
	cols.add_child(col)
	var squads: Array = load("res://scripts/race.gd").SQUADS
	if reward["party"] == "teams":
		col.add_child(UIStyle.label("Team race", 34, UIStyle.PAPER, "extrabold", true))
		var win := int(reward["winner"])
		var mine := int(reward["mine"])
		var head := "Your team wins!" if win == mine else ("Team %s wins" % squads[win][0])
		col.add_child(UIStyle.label(head, 34, squads[win][1], "extrabold", true))
		for s in 2:
			var h := HBoxContainer.new()
			col.add_child(h)
			var n := UIStyle.label("Team %s%s" % [squads[s][0], "  (you)" if s == mine else ""], 26, squads[s][1], "bold", true)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(n)
			h.add_child(UIStyle.label("%d pts" % int(reward["points"][s]), 30, UIStyle.PAPER, "extrabold", true))
		col.add_child(UIStyle.label("25-18-15-12-10-8-6-4-2-1 for the top 10", 18, UIStyle.FOG, "medium"))
	else:
		var fin: bool = reward["final"]
		col.add_child(UIStyle.label("Series, race %d of %d" % [int(reward["round"]) + 1, int(reward["rounds"])], 26, UIStyle.FOG, "bold", true))
		var table: Array = reward["table"]
		if fin and not table.is_empty():
			col.add_child(UIStyle.label("%s is champion!" % String(table[0][0]) if not table[0][3] else "You're the champion!", 32, UIStyle.YELLOW, "extrabold", true))
		for k in table.size():
			var r: Array = table[k]
			var h := HBoxContainer.new()
			col.add_child(h)
			var n := UIStyle.label("%d  %s" % [k + 1, String(r[0])], 24, UIStyle.APEX if r[3] else UIStyle.PAPER, "bold", true)
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(n)
			h.add_child(UIStyle.label("+%d" % int(r[2]), 20, UIStyle.GREEN, "bold", true))
			var tot := UIStyle.label("%d" % int(r[1]), 26, UIStyle.PAPER, "extrabold", true)
			tot.custom_minimum_size = Vector2(60, 0)
			tot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			h.add_child(tot)
		if not fin and String(reward.get("next_track", "")) != "":
			col.add_child(UIStyle.label("Next: %s" % Track.catalog_name(String(reward["next_track"])), 20, UIStyle.FOG, "semibold"))
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(sp)
	if not rank.is_empty():
		col.add_child(UIStyle.label("+%d RP   %s" % [int(rank["after"]) - int(rank["before"]), Ranks.tier_name(int(rank["after"]))], 22, Ranks.tier_color(int(rank["after"])), "bold", true))


## Checkpoint run: how far, against your best, gates passed, and stars
## (daily challenge).
func _checkpoint_column(cols: Control, reward: Dictionary) -> void:
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.add_theme_constant_override("separation", 6)
	cols.add_child(col)
	col.add_child(UIStyle.label("Checkpoint run", 34, UIStyle.PAPER, "extrabold", true))
	if reward.has("stars"):
		var stars := StarRow.new()
		stars.custom_minimum_size = Vector2(300, 84)
		stars.stars = int(reward["stars"])
		col.add_child(stars)
	if reward["new_best"]:
		col.add_child(UIStyle.label("New best!" if float(reward["prev"]) > 0.0 else "First run here", 34, UIStyle.YELLOW, "extrabold", true))
		if float(reward["prev"]) > 0.0:
			col.add_child(UIStyle.label("+%.2f km on your old best" % ((float(reward["distance"]) - float(reward["prev"])) / 1000.0), 22, UIStyle.GREEN, "bold", true))
	else:
		col.add_child(UIStyle.label("Your best  %.2f km" % (float(reward["best"]) / 1000.0), 26, UIStyle.PURPLE, "bold", true))
	col.add_child(UIStyle.label("%d gates, %.2f laps" % [int(reward["gates"]), float(reward["laps"])], 22, UIStyle.FOG, "semibold"))
	var rules := UIStyle.label(String(Career.TYPE_RULES["checkpoint"]), 18, UIStyle.FOG, "medium")
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(rules)


func _rank_bar(parent: Control) -> ColorRect:
	var back := ColorRect.new()
	back.color = Color(UIStyle.PAPER, 0.12)
	back.custom_minimum_size = Vector2(0, 12)
	parent.add_child(back)
	var fill := ColorRect.new()
	fill.size = Vector2(0, 12)
	back.add_child(fill)
	return fill


func update_engine(gear: int, rpm: float, shift_rpm: float, redline: float, idle := 1000.0, kmh := -1.0) -> void:
	gauge.set_engine(gear, rpm, shift_rpm, redline, idle, kmh if kmh >= 0.0 else float(gauge.speed))


func update_speed(kmh: float) -> void:
	gauge.speed = int(round(kmh))
	gauge.queue_redraw()


func set_race_mode(race: bool, laps: int) -> void:
	_race_mode = race
	_total_laps = laps
	_rows_box.visible = race
	_tower_mode_lbl.visible = race
	_pos_big.visible = race
	_pos_of.visible = race
	if not race:
		_lap_lbl.add_theme_font_size_override("font_size", 30)


func set_track(points: PackedVector3Array) -> void:
	minimap.set_points(points)


## Multiplayer: show the Chat button; phrases go out through chat_requested.
func enable_chat(phrases: Array) -> void:
	_chat_btn.visible = true
	_chat_row = HBoxContainer.new()
	_chat_row.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_chat_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_chat_row.offset_top = 84
	_chat_row.add_theme_constant_override("separation", 8)
	_chat_row.visible = false
	add_child(_chat_row)
	for i in phrases.size():
		var k: int = i
		var b := UIStyle.button(String(phrases[i]), func():
			chat_requested.emit(k)
			_chat_row.visible = false, false, 22)
		b.custom_minimum_size = Vector2(0, 58)
		_chat_row.add_child(b)
	_chat_toast = PanelContainer.new()
	_chat_toast.add_theme_stylebox_override("panel", UIStyle.panel(Color(UIStyle.TARMAC, 0.88)))
	_chat_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_chat_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_chat_toast.offset_top = 14
	_chat_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chat_toast.visible = false
	add_child(_chat_toast)
	_chat_toast_lbl = UIStyle.label("", 24, UIStyle.PAPER, "bold", true)
	_chat_toast.add_child(_chat_toast_lbl)


func _toggle_chat() -> void:
	if _chat_row == null:
		return
	_chat_row.visible = not _chat_row.visible
	_chat_open_time = 5.0


func show_chat(who: String, text: String) -> void:
	if _chat_toast == null:
		return
	_chat_toast_lbl.text = "%s:  %s" % [who, text]
	_chat_toast.visible = true
	_chat_toast.move_to_front()           # (over the results too: "Rematch?")
	_chat_toast.reset_size()
	_chat_time = 3.5


func _place_minimap() -> void:
	if _timing_panel == null:
		return
	var r := _timing_panel.get_global_rect()
	minimap.position = Vector2(r.position.x - minimap.size.x - 18.0, r.position.y)


func update_map(cars: Array) -> void:
	minimap.set_cars(cars)


func show_lights(lit: int, out: bool) -> void:
	lights_box.visible = not out
	for i in range(lights.size()):
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(23)
		var on := (i / 2) < lit
		sb.bg_color = UIStyle.RED if on else Color(0.16, 0.04, 0.04)
		if on:
			sb.shadow_color = Color(UIStyle.RED, 0.6)
			sb.shadow_size = 10
		lights[i].add_theme_stylebox_override("panel", sb)


# ------------------------------------------------------------ messages

func show_center(text: String) -> void:
	center_label.text = text


func show_banner(text: String, color: Color, secs := 3.5) -> void:
	banner_label.text = text
	banner_label.add_theme_color_override("font_color", color)
	(banner.get_theme_stylebox("panel") as StyleBoxFlat).border_color = color
	banner.visible = text != ""
	banner.reset_size()
	banner.offset_left = -banner.size.x * 0.5
	banner.offset_right = banner.size.x * 0.5
	_banner_time = secs


func show_warning(text: String, secs := 1.5) -> void:
	warn_label.text = text
	warn.visible = text != ""
	warn.reset_size()
	warn.offset_left = -warn.size.x * 0.5
	warn.offset_right = warn.size.x * 0.5
	_warn_time = secs


func _process(delta: float) -> void:
	if _radio_time > 0.0:
		_radio_time -= delta
		if _radio_time <= 0.0:
			_radio.visible = false
	if _clock_add_time > 0.0:
		_clock_add_time -= delta
		_clock_add.modulate.a = clampf(_clock_add_time / 0.5, 0.0, 1.0)
	if _banner_time > 0.0:
		_banner_time -= delta
		if _banner_time <= 0.0:
			banner.visible = false
	_pulse += delta
	_place_minimap()
	if _chat_time > 0.0:
		_chat_time -= delta
		if _chat_time <= 0.0:
			_chat_toast.visible = false
	if _chat_row != null and _chat_row.visible:
		_chat_open_time -= delta
		if _chat_open_time <= 0.0:
			_chat_row.visible = false
	if _mini_cur < _mini_rects.size() and _mini_cols[_mini_cur] == MINI_IDLE:
		_mini_rects[_mini_cur].color = Color(UIStyle.PAPER, 0.3 + 0.25 * sin(_pulse * 6.0))
	if _mini_time > 0.0:
		_mini_time -= delta
		if _mini_time <= 0.0:
			_mini_lbl.modulate.a = 0.0
	if _delta_time > 0.0:
		_delta_time -= delta
		if _delta_time <= 0.0:
			_delta_lbl.visible = false
	if _warn_time > 0.0:
		_warn_time -= delta
		if _warn_time <= 0.0:
			warn.visible = false
	_pit_ui_tick(delta)
	_results_tick(delta)
	if _pen_time > 0.0:
		_pen_time -= delta
		_pen_card.modulate.a = clampf(_pen_time / 0.4, 0.0, 1.0)      # (fades out)
		if _pen_time <= 0.0:
			_pen_card.visible = false
	if _rc_time > 0.0:
		_rc_time -= delta
		if _rc_time <= 0.0:
			_rc.visible = false
			_rc_lines.clear()


# ------------------------------------------------------------ classification

func _build_results(root: Control) -> void:
	results_panel = ColorRect.new()
	(results_panel as ColorRect).color = Color(UIStyle.INK, 0.97)
	results_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	results_panel.visible = false
	results_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	root.add_child(results_panel)


func hide_results() -> void:
	results_panel.visible = false
	_set_live_visible(true)


func _set_live_visible(on: bool) -> void:
	_tower.visible = on
	_drs.visible = on and _drs_state > 0
	gauge.visible = on
	minimap.visible = on
	_time_lbl.get_parent().get_parent().get_parent().visible = on


## rows: [{pos, name, team, gap, best, player, color, fastest}]
## live (optional): returns {"rows": rows, "stats": stats rows} for a
## results screen that keeps updating while others are still racing, with a
## Race stats tab (see _stats_row).
## on_lobby: a "Lobby" button too (the host, racing friends); ask_once:
## the main button is a request (a friend asking for a rematch), so it
## stays on this screen and can only be tapped once.
func show_results(rows: Array, on_restart: Callable, on_menu: Callable, again_text := "Race again", rank: Dictionary = {}, on_replay: Callable = Callable(), reward: Dictionary = {}, live: Callable = Callable(), on_lobby: Callable = Callable(), ask_once := false) -> void:
	results_panel.move_to_front()
	_res_live = live
	_res_tab = 0
	_res_detail = ""
	_res_sig = ""
	_res_t = 0.5
	_res_big = null
	for c in results_panel.get_children():
		c.queue_free()
	touch.release_all()
	touch.visible = false
	_set_live_visible(false)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28 if side != "left" else 44)
	results_panel.add_child(margin)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 36)
	margin.add_child(cols)

	# Left: your result, and what next.
	var me := {}
	for r in rows:
		if r["player"]:
			me = r
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 0)
	cols.add_child(left)
	var tt: bool = reward.has("event") and reward["event"]["type"] == "time_trial"
	var cp: bool = reward.has("checkpoint")
	if cp:
		left.add_child(UIStyle.label("You reached", 30, UIStyle.FOG, "bold", true))
		var dl := UIStyle.label("%.2f km" % (float(reward["distance"]) / 1000.0), 50, UIStyle.APEX if reward["new_best"] else UIStyle.PAPER, "display")
		dl.custom_minimum_size = Vector2(0, 150)
		dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		left.add_child(dl)
	elif tt:
		left.add_child(UIStyle.label("Best lap", 30, UIStyle.FOG, "bold", true))
		var bt := UIStyle.label(String(me.get("best", "-")), 46, UIStyle.PAPER, "display")
		bt.custom_minimum_size = Vector2(0, 150)
		bt.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		left.add_child(bt)
	else:
		left.add_child(UIStyle.label("You finished", 30, UIStyle.FOG, "bold", true))
		var big := UIStyle.label("P%d" % int(me.get("pos", 0)), 104, UIStyle.APEX if int(me.get("pos", 99)) <= 3 else UIStyle.PAPER, "display")
		left.add_child(big)
		_res_big = big
		left.add_child(UIStyle.label("of %d" % rows.size(), 30, UIStyle.FOG, "bold", true))
	if me.get("best", "-") != "-" and not tt and not cp:
		var bl := UIStyle.label("Best lap %s" % me["best"], 26, UIStyle.PURPLE if me.get("fastest", false) else UIStyle.PAPER, "bold", true)
		bl.custom_minimum_size = Vector2(0, 54)
		bl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		left.add_child(bl)
	var sp := Control.new()
	sp.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(sp)
	if on_restart.is_valid() and ask_once:
		var ask: Button
		ask = UIStyle.button(again_text, func():
			on_restart.call()
			ask.disabled = true
			ask.text = "Asked: the host decides", true, 26)
		ask.custom_minimum_size = Vector2(0, 74)
		ask.add_theme_color_override("font_disabled_color", Color(UIStyle.INK, 0.6))
		left.add_child(ask)
	elif on_restart.is_valid():
		var again := UIStyle.button(again_text, func():
			touch.visible = true
			_set_live_visible(true)
			on_restart.call(), true, 30)
		UIStyle.make_go(again, 30)
		again.custom_minimum_size = Vector2(0, 74)
		left.add_child(again)
	else:
		var wait := UIStyle.label("The host starts the next race", 22, UIStyle.FOG, "semibold")
		wait.custom_minimum_size = Vector2(0, 74)
		wait.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		left.add_child(wait)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	left.add_child(gap)
	var lower := HBoxContainer.new()
	lower.add_theme_constant_override("separation", 12)
	left.add_child(lower)
	replay_button = null
	if on_replay.is_valid():
		var rp := UIStyle.button("Replay", func(): on_replay.call(), false, 26)
		rp.custom_minimum_size = Vector2(0, 64)
		rp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rp.add_theme_color_override("font_disabled_color", Color(UIStyle.FOG, 0.5))
		rp.add_theme_stylebox_override("disabled", UIStyle.panel(Color(UIStyle.TARMAC, 0.5)))
		lower.add_child(rp)
		replay_button = rp
	if on_lobby.is_valid():
		var lb := UIStyle.button("Lobby", func(): on_lobby.call(), false, 26)
		lb.custom_minimum_size = Vector2(0, 64)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lower.add_child(lb)
	var menu := UIStyle.button("Menu", func(): on_menu.call(), false, 26)
	menu.custom_minimum_size = Vector2(0, 64)
	menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower.add_child(menu)
	_res_lower = lower

	var kids := cols.get_child_count()
	if cp:
		_checkpoint_column(cols, reward)
	elif reward.has("champ"):
		_champ_column(cols, reward, rank)
	elif reward.has("event"):
		_reward_column(cols, reward, rank)
	elif reward.has("party"):
		_party_column(cols, reward, rank)
	elif not rank.is_empty():
		_rank_column(cols, rank)
	_res_mid = cols.get_child(kids) if cols.get_child_count() > kids else null

	# Right: the classification, and (live) the race stats.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	cols.add_child(right)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	right.add_child(tabs)
	_res_tabs.clear()
	var names := ["Classification", "Race stats"] if live.is_valid() else ["Classification"]
	for k in names.size():
		var kk := k
		var tb := UIStyle.button(names[k], func(): _set_res_tab(kk), false, 24)
		tb.custom_minimum_size = Vector2(0, 54)
		tabs.add_child(tb)
		_res_tabs.append(tb)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 24
	right.add_child(scroll)
	_res_scroll = scroll
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	_res_list = list
	_res_data = {"rows": rows, "stats": []}
	if live.is_valid():
		_res_data = live.call()
	_fill_results()
	_style_res_tabs()
	results_panel.visible = true


var _res_live: Callable
var _res_data := {}
var _res_tab := 0
var _res_detail := ""             # stats: the driver opened (name), "" for the table
var _res_sig := ""
var _res_t := 0.0
var _res_list: VBoxContainer
var _res_scroll: ScrollContainer
var _res_tabs: Array[Button] = []
var _res_big: Label
var _res_mid: Control


func _set_res_tab(k: int) -> void:
	_res_tab = k
	_res_detail = ""
	_style_res_tabs()
	_fill_results()
	if _res_scroll != null:
		_res_scroll.scroll_vertical = 0


func _style_res_tabs() -> void:
	for k in _res_tabs.size():
		var on := k == _res_tab
		var b: Button = _res_tabs[k]
		var sb := UIStyle.panel(UIStyle.PAPER if on else Color(UIStyle.TARMAC_2, 0.9))
		for st in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(st, sb)
		b.add_theme_color_override("font_color", UIStyle.INK if on else UIStyle.FOG)
		b.add_theme_color_override("font_hover_color", UIStyle.INK if on else UIStyle.FOG)
	# The stats table wants the room of the middle column.
	if _res_mid != null:
		_res_mid.visible = _res_tab == 0


## Every half second while the results are up: the order and gaps as the
## others finish (and penalties are applied).
func _results_tick(delta: float) -> void:
	if not results_panel.visible or not _res_live.is_valid():
		return
	_res_t -= delta
	if _res_t > 0.0:
		return
	_res_t = 0.5
	_res_data = _res_live.call()
	if _res_big != null:
		for r in _res_data.get("rows", []):
			if r["player"]:
				_res_big.text = "P%d" % int(r["pos"])
	_fill_results()


func _fill_results() -> void:
	if _res_list == null:
		return
	var sig := "%d|%s|%s" % [_res_tab, _res_detail, str(_res_data.get("rows" if _res_tab == 0 else "stats", []))]
	if sig == _res_sig:
		return
	_res_sig = sig
	for c in _res_list.get_children():
		_res_list.remove_child(c)
		c.queue_free()
	if _res_tab == 0:
		for r in _res_data.get("rows", []):
			_res_list.add_child(_result_row(r))
		return
	var stats: Array = _res_data.get("stats", [])
	if _res_detail != "":
		for r in stats:
			if String(r["name"]) == _res_detail:
				_driver_detail(r)
				return
		_res_detail = ""
	_res_list.add_child(_stats_head())
	for r in stats:
		_res_list.add_child(_stats_row(r))


func _result_row(r: Dictionary) -> Control:
	var mine: bool = r["player"]
	var row := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.APEX, 0.95) if mine else Color(UIStyle.TARMAC_2, 0.95))
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	row.add_theme_stylebox_override("panel", sb)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	row.add_child(h)
	var ink := UIStyle.INK if mine else UIStyle.PAPER
	var p := UIStyle.label(str(r["pos"]), 26, ink, "extrabold", true)
	p.custom_minimum_size = Vector2(34, 0)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(p)
	var bar := ColorRect.new()
	bar.color = r.get("color", UIStyle.FOG)
	bar.custom_minimum_size = Vector2(6, 26)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)
	var name := UIStyle.label("You" if mine else String(r["name"]), 24, ink, "bold")
	name.custom_minimum_size = Vector2(170, 0)
	h.add_child(name)
	var team := UIStyle.label(String(r["team"]), 20, Color(ink, 0.75) if mine else UIStyle.FOG, "semibold")
	team.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	team.clip_text = true
	h.add_child(team)
	var gap := UIStyle.label(String(r["gap"]), 22, ink, "bold", true)
	gap.custom_minimum_size = Vector2(118, 0)
	gap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(gap)
	var best_col := UIStyle.PURPLE if r.get("fastest", false) else (Color(ink, 0.75) if mine else UIStyle.FOG)
	var best := UIStyle.label(String(r["best"]), 20, best_col, "semibold", true)
	best.custom_minimum_size = Vector2(96, 0)
	best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(best)
	return row


# ------------------------------------------------------------ race stats

const STATS_COLS := [["Driver", 150], ["Grid", 80], ["Best lap", 96], ["Top", 58], ["Tyres", 118], ["Pen", 46], ["Led", 38]]


func _stats_head() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	var p := UIStyle.label("", 16, UIStyle.FOG, "bold")
	p.custom_minimum_size = Vector2(46, 0)
	h.add_child(p)
	for c in STATS_COLS:
		var l := UIStyle.label(String(c[0]), 16, UIStyle.FOG, "bold")
		l.custom_minimum_size = Vector2(float(c[1]), 0)
		h.add_child(l)
	var hint := UIStyle.label("Tap a driver for lap times", 15, UIStyle.FOG, "semibold")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(hint)
	return h


## rows: {pos, name, team, color, player, status, reason, grid, best,
## best_fast, top, stints [compounds], stops, pen, led, laps [[time,
## compound, pitted]]}. Tap a driver for their race lap by lap.
func _stats_row(r: Dictionary) -> Control:
	var mine: bool = r["player"]
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 40)
	var sb := UIStyle.panel(Color(UIStyle.APEX, 0.95) if mine else Color(UIStyle.TARMAC_2, 0.95))
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, sb)
	var name := String(r["name"])
	b.pressed.connect(func():
		_res_detail = name
		_fill_results()
		if _res_scroll != null:
			_res_scroll.scroll_vertical = 0)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 4
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var ink := UIStyle.INK if mine else UIStyle.PAPER
	var dim := Color(ink, 0.75) if mine else UIStyle.FOG
	var status := String(r.get("status", ""))
	var p := UIStyle.label(str(r["pos"]) if status == "" else status, 20, ink, "extrabold", true)
	p.custom_minimum_size = Vector2(42, 0)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(p)
	var grid := int(r["grid"])
	var moved: int = grid - int(r["pos"])
	var arrow := "" if status != "" else ("  +%d" % moved if moved > 0 else ("  -%d" % -moved if moved < 0 else "  ="))
	var pen := float(r["pen"])
	var cells: Array = [
		["You" if mine else name, ink, "bold"],
		["P%d%s" % [grid, arrow], (UIStyle.GREEN if moved > 0 else (UIStyle.RED if moved < 0 else dim)) if not mine and status == "" else dim, "semibold"],
		[String(r["best"]), UIStyle.PURPLE if r.get("best_fast", false) else ink, "semibold"],
		["%d" % int(r["top"]), dim, "semibold"],
		["", ink, ""],
		[("+%d" % int(pen)) if pen > 0.0 else "-", UIStyle.RED if pen > 0.0 and not mine else dim, "bold"],
		[str(r["led"]), dim, "semibold"],
	]
	for k in cells.size():
		var w := float(STATS_COLS[k][1])
		if k == 4:
			var tyres := HBoxContainer.new()
			tyres.custom_minimum_size = Vector2(w, 0)
			tyres.add_theme_constant_override("separation", 2)
			tyres.mouse_filter = Control.MOUSE_FILTER_IGNORE
			for comp in r.get("stints", []):
				var tb := TyreBadge.new()
				tb.compound = String(comp)
				tb.custom_minimum_size = Vector2(22, 22)
				tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tyres.add_child(tb)
			h.add_child(tyres)
			continue
		var l := UIStyle.label(String(cells[k][0]), 19, cells[k][1], String(cells[k][2]), k > 0)
		l.custom_minimum_size = Vector2(w, 0)
		l.clip_text = true
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(l)
	return b


## One driver's race: summary and every lap (tyre, pit stops, best lap).
func _driver_detail(r: Dictionary) -> void:
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	_res_list.add_child(top)
	var back := UIStyle.button("‹ All drivers", func():
		_res_detail = ""
		_fill_results(), false, 20)
	back.custom_minimum_size = Vector2(170, 48)
	top.add_child(back)
	var bar := ColorRect.new()
	bar.color = r.get("color", UIStyle.FOG)
	bar.custom_minimum_size = Vector2(6, 30)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(bar)
	var who := UIStyle.label("%s   %s" % ["You" if r["player"] else String(r["name"]), String(r.get("team", ""))], 24, UIStyle.PAPER, "extrabold")
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(who)
	var status := String(r.get("status", ""))
	var finish := ("P%d" % int(r["pos"])) if status == "" else status
	var summary := "Started P%d, finished %s. Best lap %s. Top speed %d km/h. %d stop%s. Penalties %s. Laps led %d." % [
		int(r["grid"]), finish, String(r["best"]), int(r["top"]), int(r["stops"]), "" if int(r["stops"]) == 1 else "s",
		("+%d s" % int(r["pen"])) if float(r["pen"]) > 0.0 else "none", int(r["led"])]
	if String(r.get("reason", "")) != "":
		summary += " Retired: " + String(r["reason"]).to_lower()
	var sl := UIStyle.label(summary, 18, UIStyle.FOG, "semibold")
	sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sl.custom_minimum_size = Vector2(400, 0)
	_res_list.add_child(sl)
	var laps: Array = r.get("laps", [])
	var best := INF
	for lp in laps:
		best = minf(best, float(lp[0]))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 28)
	grid.add_theme_constant_override("v_separation", 4)
	_res_list.add_child(grid)
	for k in laps.size():
		var lp: Array = laps[k]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 10)
		grid.add_child(h)
		var n := UIStyle.label("Lap %d" % (k + 1), 19, UIStyle.FOG, "semibold", true)
		n.custom_minimum_size = Vector2(72, 0)
		h.add_child(n)
		var t := float(lp[0])
		var tl := UIStyle.label(fmt_time(t), 20, UIStyle.PURPLE if t <= best else UIStyle.PAPER, "bold", true)
		tl.custom_minimum_size = Vector2(104, 0)
		h.add_child(tl)
		var tb := TyreBadge.new()
		tb.compound = String(lp[1])
		tb.custom_minimum_size = Vector2(22, 22)
		tb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tb)
		if bool(lp[2]):
			h.add_child(UIStyle.label("PIT", 17, UIStyle.YELLOW, "extrabold", true))
	if laps.is_empty():
		_res_list.add_child(UIStyle.label("No laps completed yet.", 20, UIStyle.FOG, "semibold"))

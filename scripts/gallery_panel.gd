class_name GalleryPanel
extends CanvasLayer
## The track gallery (from the track builder): tracks people built and
## shared, the track of the week on top, sorted by most liked, newest or
## most raced. Like one, open it in the builder, or race it (it's saved in
## My tracks, and its laps go to its own world leaderboard).
## (server/gallery.sql; the calls are in scripts/world_board.gd.)

signal open_in_builder(t: Dictionary)

const SORTS := [["top", "Most liked"], ["new", "Newest"], ["played", "Most raced"]]

var board: Node
var save: Node
var sort := "top"
var _list: VBoxContainer
var _week: VBoxContainer
var _status: Label
var _sort_btns := {}
var rows: Array = []                 # (tests) what the last page showed


static func open(parent: Node) -> GalleryPanel:
	var g := GalleryPanel.new()
	g.layer = 60
	parent.add_child(g)
	g._build()
	g.refresh()
	return g


func _build() -> void:
	board = get_node("/root/Board")
	save = get_node("/root/Save")
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var sheet := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.TARMAC, 0.97), false)
	sb.set_content_margin_all(20)
	sheet.add_theme_stylebox_override("panel", sb)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.offset_left = 40
	sheet.offset_right = -40
	sheet.offset_top = 24
	sheet.offset_bottom = -24
	root.add_child(sheet)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	sheet.add_child(v)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	v.add_child(top)
	var title := UIStyle.label("Track gallery", 30, UIStyle.PAPER, "display")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	for s in SORTS:
		var key: String = s[0]
		var b := UIStyle.button(s[1], func():
			sort = key
			refresh(), key == sort, 20)
		b.custom_minimum_size = Vector2(0, 50)
		top.add_child(b)
		_sort_btns[key] = b
	var close := UIStyle.button("Close", func(): queue_free(), false, 22)
	close.custom_minimum_size = Vector2(120, 50)
	top.add_child(close)
	_status = UIStyle.label("", 18, UIStyle.FOG, "semibold")
	v.add_child(_status)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.scroll_deadzone = 24
	v.add_child(scroll)
	var all := VBoxContainer.new()
	all.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	all.add_theme_constant_override("separation", 10)
	scroll.add_child(all)
	_week = VBoxContainer.new()
	_week.add_theme_constant_override("separation", 6)
	all.add_child(_week)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	all.add_child(_list)


func go_back() -> void:
	queue_free()


func refresh() -> void:
	for k in _sort_btns:
		var b: Button = _sort_btns[k]
		if k == sort:
			UIStyle._button_styles(b, UIStyle.APEX, UIStyle.INK, UIStyle.APEX.darkened(0.12), UIStyle.INK)
		else:
			UIStyle._button_styles(b, Color(UIStyle.TARMAC_2, 0.82), UIStyle.PAPER, UIStyle.APEX, UIStyle.INK)
	if not board.configured():
		_status.text = "The gallery needs the online leaderboard, which isn't set up in this version."
		return
	_status.text = "Loading..."
	board.gallery(sort, Callable(self, "_on_page"))
	board.track_of_week(Callable(self, "_on_week"))


func _on_week(row: Variant) -> void:
	for c in _week.get_children():
		c.queue_free()
	if not (row is Dictionary) or (row as Dictionary).is_empty():
		return
	_week.add_child(UIStyle.label("Track of the week", 20, UIStyle.APEX, "bold", true))
	var r := _row(row, true)
	if r != null:
		_week.add_child(r)


func _on_page(page: Variant) -> void:
	for c in _list.get_children():
		c.queue_free()
	if page == null:
		_status.text = "Can't reach the gallery. Check your connection."
		return
	rows = page
	_status.text = "No tracks shared yet. Build one and tap Share to gallery." if rows.is_empty() else "%d tracks" % rows.size()
	for row in rows:
		var r := _row(row, false)
		if r != null:
			_list.add_child(r)


func _row(row: Dictionary, big: bool) -> Control:
	var t := MyTracks.decode(String(row.get("code", "")))
	if t.is_empty():
		return null
	t["name"] = String(row.get("name", t.get("name", "Track")))
	var panel := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.TARMAC_2, 0.92), false, UIStyle.APEX if big else Color(0, 0, 0, 0), 6)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	panel.add_child(h)
	var mm := MiniMap.new()
	mm.show_panel = false
	mm.line_width = 3.0
	mm.custom_minimum_size = Vector2(170 if big else 140, 96 if big else 78)
	mm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(mm)
	var flat := MyTracks.sample(MyTracks.control(t), 8.0)
	var pts := PackedVector3Array()
	for p in flat:
		pts.append(Vector3(p.x, 0, p.y))
	mm.set_points.call_deferred(pts)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 0)
	h.add_child(info)
	info.add_child(UIStyle.label(String(t["name"]), 26 if big else 23, UIStyle.PAPER, "extrabold", true))
	var by := "by %s%s" % [String(row.get("author", "")), "  (you)" if bool(row.get("mine", false)) else ""]
	info.add_child(UIStyle.label(by, 17, UIStyle.FOG, "semibold"))
	var facts := "%.2f km   %s" % [float(row.get("length_m", 0)) / 1000.0, MyTracks.STYLE_NAMES.get(String(row.get("style", "park")), "Parkland")]
	var br := int(row.get("bridges", 0))
	if br > 0:
		facts += "   %d bridge%s" % [br, "" if br == 1 else "s"]
	facts += "   raced %d times" % int(row.get("plays", 0))
	info.add_child(UIStyle.label(facts, 17, UIStyle.FOG, "semibold"))
	var liked := [bool(row.get("liked", false))]
	var likes := [int(row.get("likes", 0))]
	var like := UIStyle.button("", Callable(), liked[0], 20)
	like.custom_minimum_size = Vector2(120, 52)
	var paint := func():
		like.text = ("Liked  %d" if liked[0] else "Like  %d") % likes[0]
		if liked[0]:
			UIStyle._button_styles(like, UIStyle.APEX, UIStyle.INK, UIStyle.APEX.darkened(0.12), UIStyle.INK)
		else:
			UIStyle._button_styles(like, Color(UIStyle.TARMAC_2, 0.82), UIStyle.PAPER, UIStyle.APEX, UIStyle.INK)
	paint.call()
	like.pressed.connect(func():
		liked[0] = not liked[0]
		likes[0] += 1 if liked[0] else -1
		paint.call()
		board.like_track(String(t["id"]), liked[0], Callable()))
	h.add_child(like)
	var look := UIStyle.button("Open", func():
		open_in_builder.emit(t)
		queue_free(), false, 20)
	look.custom_minimum_size = Vector2(100, 52)
	h.add_child(look)
	var race := UIStyle.button("Race", func(): race_it(t), true, 22)
	race.custom_minimum_size = Vector2(110, 52)
	h.add_child(race)
	return panel


## Saves it in My tracks (as a shared one) and opens Quick race on it.
func race_it(t: Dictionary) -> void:
	t["shared"] = true
	var id := MyTracks.store(t)
	board.played_track(id)
	var car := String(save.get_setting("car"))
	if CarSpecs.is_boat(car) or not CarSpecs.is_known(car):
		var land := String(save.get_setting("land_car"))
		save.set_setting("car", land if CarSpecs.CATALOG.has(land) else Garage.STARTER)
	save.set_setting("track", id)
	save.set_setting("mode", "race")
	get_tree().change_scene_to_file("res://scenes/menu.tscn")

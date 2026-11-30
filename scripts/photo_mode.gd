class_name PhotoMode
extends CanvasLayer
## Photo mode (from the pause menu, or a replay): the game stands still and
## a free camera circles the car. Drag to move round it, pinch (or the mouse
## wheel, or − / +) to move in and out; a lens from wide to telephoto; tilt;
## a soft background (depth of field, where the renderer has it); a look
## (natural, vivid, warm, black and white, cinema bars); Save takes the
## picture without any of this on it.
##
## Where photos go (PhotoMode.save_png):
##   Android      Pictures/Apex Circuit (the gallery finds them there)
##   iPhone/iPad  the Files app: On My iPhone > Apex Circuit > Photos
##   browser      a download
##   computer     the game's data folder, photos/

signal closed

const LOOKS := ["Natural", "Vivid", "Warm", "Black & white", "Cinema"]

var focus: Node3D
var cam: Camera3D
var _prev_cam: Camera3D
var _yaw := 0.0
var _pitch := 0.25
var _dist := 7.0
var _roll := 0.0
var _fov := 50.0
var _look := 0
var _dof := false
var _ui: Control
var _grade: ColorRect
var _bars: Array[ColorRect] = []
var _toast: Label
var _touches := {}
var _pinch0 := 0.0
var _dist0 := 0.0
var _chips := {}
var _attrs: CameraAttributesPractical
var last_path := ""                  # (tests) where the last photo went


## Opens over `world`, looking at `target`, starting from `from_cam`'s view.
func open(target: Node3D, from_cam: Camera3D) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	focus = target
	_prev_cam = from_cam
	cam = Camera3D.new()
	cam.process_mode = Node.PROCESS_MODE_ALWAYS
	cam.near = 0.05
	cam.far = 3000.0
	_attrs = CameraAttributesPractical.new()
	cam.attributes = _attrs
	add_child(cam)
	# Start where the game's camera was.
	var c := from_cam.global_position if from_cam != null else target.global_position + Vector3(0, 3, -7)
	var d := c - _centre()
	_dist = clampf(d.length(), 2.5, 40.0)
	_yaw = atan2(d.x, d.z)
	_pitch = clampf(asin(clampf(d.y / maxf(d.length(), 0.01), -1.0, 1.0)), -0.05, 1.45)
	_fov = from_cam.fov if from_cam != null else 50.0
	cam.current = true
	_build_ui()
	_place()


func _centre() -> Vector3:
	return focus.global_position + Vector3.UP * 0.45


func _place() -> void:
	var dir := Vector3(sin(_yaw) * cos(_pitch), sin(_pitch), cos(_yaw) * cos(_pitch))
	var p := _centre() + dir * _dist
	# Never under the ground: keep the camera above the road's height there.
	p.y = maxf(p.y, focus.global_position.y - 0.15)
	cam.global_position = p
	cam.look_at(_centre(), Vector3.UP)
	cam.rotate_object_local(Vector3.FORWARD, _roll)
	cam.fov = _fov
	_attrs.dof_blur_far_enabled = _dof
	_attrs.dof_blur_far_distance = _dist + 3.0
	_attrs.dof_blur_far_transition = 12.0
	_attrs.dof_blur_amount = 0.12
	_attrs.dof_blur_near_enabled = false


func close() -> void:
	if _prev_cam != null and is_instance_valid(_prev_cam):
		_prev_cam.current = true
	if cam != null:
		cam.queue_free()
	closed.emit()
	queue_free()


# ------------------------------------------------------------ controls

func _unhandled_input(event: InputEvent) -> void:
	if _ui == null or not _ui.visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			_touches[t.index] = t.position
		else:
			_touches.erase(t.index)
		if _touches.size() == 2:
			var pts: Array = _touches.values()
			_pinch0 = (pts[0] as Vector2).distance_to(pts[1])
			_dist0 = _dist
	elif event is InputEventScreenDrag:
		var g := event as InputEventScreenDrag
		_touches[g.index] = g.position
		if _touches.size() >= 2:
			var pts: Array = _touches.values()
			var now := (pts[0] as Vector2).distance_to(pts[1])
			if _pinch0 > 10.0:
				_dist = clampf(_dist0 * _pinch0 / maxf(now, 10.0), 2.5, 40.0)
		else:
			_turn(g.relative)
		_place()
	elif event is InputEventMouseMotion and (event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT and DisplayServer.is_touchscreen_available() == false:
		_turn((event as InputEventMouseMotion).relative)
		_place()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_dist = clampf(_dist * 0.9, 2.5, 40.0)
			_place()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_dist = clampf(_dist * 1.1, 2.5, 40.0)
			_place()
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) > 0.2:
			if jm.axis == JOY_AXIS_RIGHT_X or jm.axis == JOY_AXIS_LEFT_X:
				_yaw -= jm.axis_value * 0.06
			elif jm.axis == JOY_AXIS_RIGHT_Y or jm.axis == JOY_AXIS_LEFT_Y:
				_pitch = clampf(_pitch + jm.axis_value * 0.04, -0.05, 1.45)
			_place()


func _turn(rel: Vector2) -> void:
	_yaw -= rel.x * 0.008
	_pitch = clampf(_pitch + rel.y * 0.006, -0.05, 1.45)


func _build_ui() -> void:
	# The look: a grade over the picture (and cinema bars), under the controls.
	_grade = ColorRect.new()
	_grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GRADE
	var mat := ShaderMaterial.new()
	mat.shader = sh
	_grade.material = mat
	_grade.visible = false
	add_child(_grade)
	for top in [true, false]:
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		if top:
			bar.offset_bottom = 84
		else:
			bar.offset_top = -84
		bar.visible = false
		add_child(bar)
		_bars.append(bar)
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_ui)
	# Top: what this is, and the way out.
	var top_row := HBoxContainer.new()
	top_row.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_row.offset_left = 28
	top_row.offset_right = -28
	top_row.offset_top = 20
	top_row.add_theme_constant_override("separation", 12)
	_ui.add_child(top_row)
	var title := UIStyle.label("Photo mode", 30, UIStyle.PAPER, "display", true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_row.add_child(title)
	top_row.add_child(UIStyle.label("Drag to move round, pinch to move in", 18, UIStyle.FOG, "semibold", true))
	top_row.add_child(UIStyle.button("Done", close, false, 24))
	# Bottom: lens, tilt, blur, look, and Save.
	var panel := PanelContainer.new()
	var sb := UIStyle.panel(Color(UIStyle.INK, 0.78), false)
	sb.set_content_margin_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 24
	panel.offset_right = -24
	panel.offset_top = -170
	panel.offset_bottom = -20
	_ui.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var r1 := HBoxContainer.new()
	r1.add_theme_constant_override("separation", 10)
	v.add_child(r1)
	r1.add_child(_small("Closer", func(): _dist = clampf(_dist * 0.85, 2.5, 40.0); _place()))
	r1.add_child(_small("Further", func(): _dist = clampf(_dist * 1.18, 2.5, 40.0); _place()))
	r1.add_child(_slider("Lens", 15.0, 90.0, _fov, func(x: float): _fov = x; _place(), true))
	r1.add_child(_slider("Tilt", -0.5, 0.5, 0.0, func(x: float): _roll = x; _place()))
	var dof := _small("Background: sharp", func(): pass)
	dof.pressed.connect(func():
		_dof = not _dof
		dof.text = "Background: soft" if _dof else "Background: sharp"
		_place())
	dof.visible = String(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) != "gl_compatibility" and not OS.has_feature("web")
	r1.add_child(dof)
	var r2 := HBoxContainer.new()
	r2.add_theme_constant_override("separation", 8)
	v.add_child(r2)
	for k in LOOKS.size():
		var b := UIStyle.button(LOOKS[k], func(): _set_look(k), k == _look, 20)
		b.custom_minimum_size = Vector2(0, 52)
		r2.add_child(b)
		_chips[k] = b
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(sp)
	var save_b := UIStyle.go_button("Save photo", take, 26)
	save_b.custom_minimum_size = Vector2(240, 56)
	r2.add_child(save_b)
	_toast = UIStyle.label("", 22, UIStyle.GREEN, "bold", true)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.offset_top = 80
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_toast)


func _small(text: String, cb: Callable) -> Button:
	var b := UIStyle.button(text, cb, false, 20)
	b.custom_minimum_size = Vector2(0, 52)
	return b


func _slider(name: String, lo: float, hi: float, at: float, cb: Callable, invert := false) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var l := UIStyle.label(name, 20, UIStyle.FOG, "semibold", true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_FILL
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = (hi - lo) / 200.0
	s.value = (hi + lo - at) if invert else at
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.custom_minimum_size = Vector2(160, 40)
	s.value_changed.connect(func(x: float): cb.call((hi + lo - x) if invert else x))
	h.add_child(s)
	return h


func _set_look(k: int) -> void:
	_look = k
	(_grade.material as ShaderMaterial).set_shader_parameter("look", k)
	_grade.visible = k != 0
	for b in _bars:
		b.visible = k == 4
	for j in _chips:
		var on: bool = j == k
		var b: Button = _chips[j]
		if on:
			UIStyle._button_styles(b, UIStyle.APEX, UIStyle.INK, UIStyle.APEX.darkened(0.12), UIStyle.INK)
		else:
			UIStyle._button_styles(b, Color(UIStyle.TARMAC_2, 0.82), UIStyle.PAPER, UIStyle.APEX, UIStyle.INK)


## Takes the picture: the controls hidden for a frame, the look kept.
func take() -> void:
	_ui.visible = false
	_toast.text = ""
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_ui.visible = true
	var where := save_png(img)
	last_path = where
	var save: Node = get_node_or_null("/root/Save")
	if where != "" and save != null:
		Achievements.bump(save, "photos")
		Achievements.toast(self, Achievements.check(save))
	_toast.text = ("Saved: " + where) if where != "" else "Couldn't save the photo here"
	_toast.add_theme_color_override("font_color", UIStyle.GREEN if where != "" else UIStyle.RED)
	var t := create_tween()
	t.tween_interval(3.0)
	t.tween_callback(func(): _toast.text = "")


## Saves a picture where this phone keeps pictures; returns where (as you'd
## describe it), or "" if it couldn't.
static func save_png(img: Image) -> String:
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var name := "apex_%s.png" % stamp
	if OS.has_feature("web"):
		var b64 := Marshalls.raw_to_base64(img.save_png_to_buffer())
		JavaScriptBridge.eval("""(function(){var a=document.createElement('a');a.href='data:image/png;base64,%s';a.download='%s';document.body.appendChild(a);a.click();a.remove();})()""" % [b64, name], true)
		return "your downloads"
	var dirs: Array = []
	if OS.get_name() == "Android":
		dirs.append([OS.get_system_dir(OS.SYSTEM_DIR_PICTURES) + "/Apex Circuit", "Pictures/Apex Circuit"])
	elif OS.get_name() == "iOS":
		dirs.append([OS.get_user_data_dir() + "/Photos", "Files: Apex Circuit/Photos"])
	dirs.append([OS.get_user_data_dir() + "/photos", "the game's photos folder"])
	for d in dirs:
		var path := String(d[0])
		if DirAccess.make_dir_recursive_absolute(path) != OK and not DirAccess.dir_exists_absolute(path):
			continue
		if img.save_png(path + "/" + name) == OK:
			return String(d[1])
	return ""


const GRADE := """
shader_type canvas_item;
uniform sampler2D screen: hint_screen_texture, filter_linear;
uniform int look = 0;
void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;
	if (look == 1) {
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(l), c, 1.35);
		c = (c - 0.5) * 1.12 + 0.5;
	} else if (look == 2) {
		c *= vec3(1.08, 1.0, 0.86);
		c = mix(c, c * c * (3.0 - 2.0 * c), 0.35);
	} else if (look == 3) {
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		l = (l - 0.5) * 1.2 + 0.5;
		c = vec3(l);
	} else if (look == 4) {
		float l = dot(c, vec3(0.299, 0.587, 0.114));
		c = mix(vec3(l), c, 0.8) * vec3(0.98, 1.0, 1.04);
		c = (c - 0.5) * 1.08 + 0.5;
		vec2 v = SCREEN_UV - 0.5;
		c *= 1.0 - dot(v, v) * 0.6;
	}
	COLOR = vec4(clamp(c, 0.0, 1.0), 1.0);
}
"""

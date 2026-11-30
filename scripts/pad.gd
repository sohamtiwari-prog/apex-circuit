extends Node
## Game controllers (autoload "Pad"): any Bluetooth or USB pad the phone,
## iPad or browser sees (Xbox, PlayStation, Switch Pro, the clip-on phone
## ones; Android, iOS's Game Controller support, the browser's Gamepad API).
##
## Driving (scripts/race.gd reads drive()):
##   left stick / d-pad   steer          RT (R2) or A (Cross)  throttle
##   LT (L2) or X (Square) brake          Y (Triangle)          camera
##   Start / Options      pause           View / Share          reset the car
##   RB (R1)              the pit board (box this lap)
## Menus: the d-pad or stick moves a yellow ring between buttons, A presses,
## B goes back (the same as Android's Back). The ring only shows once the pad
## is used; touching the screen hides it again.
##
## A screen that's being driven says so with pad_driving() -> true: then the
## pad's buttons drive the car and never press a button on the screen.

signal used_changed(active: bool)

const DEAD := 0.12              # stick dead zone
const TRIGGER_DEAD := 0.06
var active := false             # the last thing touched was the pad
var device := -1                # (tests: read this device even with none connected)
var _ring: Control
var _scan_t := 0.0
var _scene: Node


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_ring = Control.new()
	_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.draw.connect(_draw_ring)
	layer.add_child(_ring)
	Input.joy_connection_changed.connect(func(_d: int, on: bool):
		if not on and Input.get_connected_joypads().is_empty():
			_set_active(false))


func connected() -> bool:
	return not Input.get_connected_joypads().is_empty()


func _set_active(on: bool) -> void:
	if on == active:
		return
	active = on
	used_changed.emit(on)
	if on:
		_scan()
	_ring.queue_redraw()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		_set_active(true)
		_pad_button(event as InputEventJoypadButton)
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.4:
		_set_active(true)
	elif event is InputEventScreenTouch or event is InputEventMouseButton:
		_set_active(false)


func _driving() -> bool:
	var s := get_tree().current_scene
	return s != null and s.has_method("pad_driving") and bool(s.pad_driving())


## Buttons the screens don't handle themselves: B is Back.
func _pad_button(e: InputEventJoypadButton) -> void:
	if e.button_index == JOY_BUTTON_B and not _driving():
		var f := get_viewport().gui_get_focus_owner()
		if f is LineEdit and (f as LineEdit).is_editing():
			return
		get_viewport().set_input_as_handled()
		var save: Node = get_node_or_null("/root/Save")
		if save != null:
			save._go_back()


## Steering -1..1 (+ right), throttle 0..1, brake 0..1 from the first pad.
func drive() -> Vector3:
	var pads := Input.get_connected_joypads()
	if pads.is_empty() and device < 0:
		return Vector3.ZERO
	var d: int = pads[0] if not pads.is_empty() else device
	var x := Input.get_joy_axis(d, JOY_AXIS_LEFT_X)
	var s := 0.0
	if absf(x) > DEAD:
		# A little curve: fine control near the centre, full lock at the edge.
		var u := (absf(x) - DEAD) / (1.0 - DEAD)
		s = signf(x) * clampf(pow(u, 1.35), 0.0, 1.0)
	if Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_LEFT):
		s = -1.0
	elif Input.is_joy_button_pressed(d, JOY_BUTTON_DPAD_RIGHT):
		s = 1.0
	var gas := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT)
	var brk := Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT)
	gas = 0.0 if gas < TRIGGER_DEAD else (gas - TRIGGER_DEAD) / (1.0 - TRIGGER_DEAD)
	brk = 0.0 if brk < TRIGGER_DEAD else (brk - TRIGGER_DEAD) / (1.0 - TRIGGER_DEAD)
	if Input.is_joy_button_pressed(d, JOY_BUTTON_A):
		gas = 1.0
	if Input.is_joy_button_pressed(d, JOY_BUTTON_X):
		brk = 1.0
	return Vector3(clampf(s, -1.0, 1.0), clampf(gas, 0.0, 1.0), clampf(brk, 0.0, 1.0))


func _process(delta: float) -> void:
	var s := get_tree().current_scene
	if s != _scene:
		_scene = s
		_scan_t = 0.0
	if not active:
		return
	if _driving():
		if get_viewport().gui_get_focus_owner() != null:
			get_viewport().gui_release_focus()
		_ring.queue_redraw()
		return
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_scan()
	_ring.queue_redraw()


## Every button on screen can take the focus; if nothing has it (or what
## has it went away), the first one does.
func _scan() -> void:
	var s := get_tree().current_scene
	if s == null or _driving():
		return
	var first: Control = null
	var best := INF
	for n in s.find_children("*", "Control", true, false):
		var c := n as Control
		if c is ScrollContainer:
			(c as ScrollContainer).follow_focus = true
		if not (c is BaseButton or c is LineEdit or c is Slider):
			continue
		if c is BaseButton and c.focus_mode == Control.FOCUS_NONE:
			c.focus_mode = Control.FOCUS_ALL
			# (Focused, a button keeps its own colours: the ring marks it.)
			if c is Button and c.has_theme_color_override("font_color") and not c.has_theme_color_override("font_focus_color"):
				c.add_theme_color_override("font_focus_color", c.get_theme_color("font_color"))
		if not c.is_visible_in_tree() or (c is BaseButton and (c as BaseButton).disabled):
			continue
		var r := c.get_global_rect()
		# Top-left first, rows before columns.
		var score := r.position.y * 4.0 + r.position.x
		if score < best:
			best = score
			first = c
	var f := get_viewport().gui_get_focus_owner()
	if (f == null or not f.is_visible_in_tree()) and first != null:
		first.grab_focus()


func _draw_ring() -> void:
	if not active or _driving():
		return
	var f := get_viewport().gui_get_focus_owner()
	if f == null or not f.is_visible_in_tree():
		return
	var xf := f.get_global_transform_with_canvas()
	var r := Rect2(xf * Vector2.ZERO, xf.basis_xform(f.size)).grow(5.0)
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_border_width_all(4)
	sb.border_color = Color(1.0, 0.82, 0.0)
	sb.set_corner_radius_all(10)
	sb.anti_aliasing = true
	_ring.draw_style_box(sb, r)

class_name AIDriver
extends RefCounted
## Drives a RaceCar along the track's racing line.
##   Steering: pure pursuit on the racing line (bicycle-model geometry).
##   Speed:    the car's precomputed speed profile (Track.speed_profile),
##             scaled by skill, so braking points and corner speeds are
##             planned ahead without per-frame searching.
## lane_offset moves the car off the line, e.g. to overtake.

var idx := -1
var lane_offset := 0.0        # metres right of the racing line
var skill := 1.0              # 1.0 = the profile's full pace
var speed_cap := 999.0        # m/s, set by race logic when blocked
var grip_scale := 1.0         # worn tyres / wet track: corners and braking scale with sqrt(grip)
## Pit lane: signed lateral to aim for at a sample (off the road allowed).
var path_lat: Callable
var target_speed := 0.0
var _profile := PackedFloat32Array()
var _wing := 0                # the front wing damage the profile was planned for


## Steering input (-1..1) that follows the racing line; does not touch the car.
## `lat_at` (optional): the path to follow instead of the racing line,
## metres right of the centre line at a sample (NAN: the racing line there).
func line_steer(car: RaceCar, track: Track, at_idx: int, lat_at: Callable = Callable()) -> float:
	var n := track.size()
	var v := car.forward_speed()
	var look := clampf(5.0 + absf(v) * 0.32, 6.0, 34.0)
	var ti := (at_idx + int(look / Track.SPACING)) % n
	var tgt: Vector3 = track.line_points[ti]
	if lat_at.is_valid():
		var lat: float = lat_at.call(ti)
		if not is_nan(lat):
			tgt = track.points[ti] + track.rights[ti] * lat
	var fwd := car.global_basis.z
	fwd.y = 0.0
	var to := tgt - car.global_position
	to.y = 0.0
	var ld := maxf(to.length(), 1.0)
	var alpha := fwd.normalized().signed_angle_to(to / ld, Vector3.UP)
	var wheelbase: float = float(car.spec["wheel_front_z"]) - float(car.spec["wheel_rear_z"])
	var delta := atan2(2.0 * wheelbase * sin(alpha), ld)
	return car.input_for_angle(-delta, v)


func update(car: RaceCar, track: Track) -> void:
	var n := track.size()
	if _profile.size() != n or car.wing_damage != _wing:
		# A damaged front wing: the front gives up first in fast corners,
		# so plan them on the downforce the front axle has left.
		_wing = car.wing_damage
		var sp := car.spec
		if _wing > 0:
			sp = car.spec.duplicate()
			sp["ai_grip_aero"] = float(sp["ai_grip_aero"]) * (1.0 - float(RaceCar.WING_LOSS[_wing]) * 0.9)
			sp["variant"] = String(sp.get("variant", "")) + "|wing%d" % _wing
		_profile = track.speed_profile(sp)
	var pos := car.global_position
	idx = track.track_index(pos, idx)
	var v := car.forward_speed()

	# --- steering
	var look := clampf(5.0 + absf(v) * 0.32, 6.0, 34.0)
	var ti := (idx + int(look / Track.SPACING)) % n
	var w := maxf(0.0, track.road_half - 1.1)
	var off := clampf(track.line_offset[ti] + lane_offset, -w, w)
	if path_lat.is_valid():
		off = float(path_lat.call(ti))
	var tgt: Vector3 = track.points[ti] + track.rights[ti] * off
	var fwd := car.global_basis.z
	fwd.y = 0.0
	var to := tgt - pos
	to.y = 0.0
	var ld := maxf(to.length(), 1.0)
	var alpha := fwd.normalized().signed_angle_to(to / ld, Vector3.UP)   # + = target to the left
	var wheelbase: float = float(car.spec["wheel_front_z"]) - float(car.spec["wheel_rear_z"])
	var delta := atan2(2.0 * wheelbase * sin(alpha), ld)
	# Within the tyres: never turn the front wheels further from where the
	# front axle is actually going than the tyres' peak slip. Asking for more
	# just slides the front; and when the rear steps out this turns the
	# wheels the other way (opposite lock) instead of steering into a spin.
	# (Angles in the car's frame, the same side positive as the steering.)
	var bx := car.global_basis.x
	var vlat := car.linear_velocity.dot(bx)
	var vlon := car.linear_velocity.dot(car.global_basis.z)
	var yaw := car.angular_velocity.dot(car.global_basis.y)
	var rear_slide := false
	var over_rotating := false
	if vlon > 8.0:
		var beta_f := atan2(vlat + yaw * float(car.spec["wheel_front_z"]), vlon)
		var beta_r := atan2(vlat + yaw * float(car.spec["wheel_rear_z"]), vlon)
		var ap := deg_to_rad(float(car.spec["slip_peak_front"])) * 1.15
		delta = clampf(delta, beta_f - ap, beta_f + ap)
		rear_slide = absf(beta_r) > deg_to_rad(float(car.spec["slip_peak_rear"])) * 1.4
		# Rotating faster than the bend asks for (the rear starting to come
		# round on the way in): ease the turn-in and the brakes now, before
		# it's a slide the steering can't catch at speed.
		var bend := absf(float(track.line_curv[idx])) * vlon
		over_rotating = absf(yaw) > bend * 1.3 + 0.15 and signf(yaw) == signf(delta)
		if over_rotating:
			delta *= 0.7
	car.steer_input = car.input_for_angle(-delta, v)

	# --- speed: look slightly ahead in the profile to allow for response lag
	var ahead := idx + 3 + int(absf(v) * 0.04)
	# Off the racing line the corner is tighter: give a little speed away.
	var off_line := clampf((absf(lane_offset) - 0.6) * 0.022, 0.0, 0.12)
	target_speed = minf(_profile[ahead % n] * skill * (1.0 - off_line) * sqrt(grip_scale), speed_cap)
	var err := target_speed - v
	if speed_cap <= 0.0:
		# Told to stop (a pit box): hold it on the brakes. (A touch of
		# throttle, or brake-at-a-standstill would select reverse.)
		car.throttle = 0.06
		car.brake_input = 1.0
		return
	var lock := absf(car.steer_input)
	if rear_slide:
		# The rear's sliding: off the brakes (locked or loaded rears won't
		# grip) and just a breath of throttle while the opposite lock catches it.
		car.throttle = 0.12
		car.brake_input = 0.0
		return
	if lock > 0.9 and v > 14.0 and err > -0.8:
		# On full lock and still not turning enough (pushed wide, a tighter
		# line than planned): off the throttle and a touch of brake to load
		# the front, rather than ploughing on into the run-off.
		car.throttle = 0.0
		car.brake_input = 0.25
		return
	if err > 0.3:
		# Feed the power in as the lock comes off: full throttle on full
		# lock pushes the front straight on (or the rear round).
		var room_t := clampf(1.3 - lock, 0.3, 1.0) if absf(v) > 8.0 else 1.0
		car.throttle = clampf(err / 2.0, minf(0.35, room_t), room_t)
		car.brake_input = 0.0
	elif err < -0.8:
		car.throttle = 0.0
		# Share the tyres between braking and turning (trail braking): hard
		# on the brakes at full lock would ask for more grip than there is
		# and the car would plough straight on.
		var turn := absf(car.steer_input)
		var room := clampf(1.3 - turn, 0.45, 1.0)
		if over_rotating:
			room = minf(room, 0.4)
		car.brake_input = clampf(-err / 3.0, 0.15, room)
	else:
		car.throttle = 0.3
		car.brake_input = 0.0

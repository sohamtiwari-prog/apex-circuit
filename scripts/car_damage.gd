class_name CarDamage
extends RefCounted
## What a hit breaks (races with "Damage" on; the effects are in car.gd).
##
##  Front wing  the nose going into a barrier or the back of another car:
##              a firm knock bends it (an endplate hanging off: a bit of
##              understeer in fast corners), a big one tears it off (the
##              car runs wide in every fast corner). Single-seaters only.
##  Steering    a heavy side-on hit (a barrier, a wheel banging wheels)
##              bends a steering arm: the car pulls to one side.
## Light contact never does anything: a rub, a tap, a brush with the wall.
## A pit stop mends it all (scripts/weekend.gd, a few seconds more in the box).

const WING_BENT := 5.0        # m/s of velocity change, nose first
const WING_GONE := 10.0
const ARM_BENT := 9.0         # m/s side-on
const PULL := 0.06            # share of the grip a bent arm steers by


static func has_wing(c: RaceCar) -> bool:
	return String(c.spec.get("body", "")) == "gp"


## A barrier took dv (m/s, horizontal) off the car's velocity.
static func wall(c: RaceCar, dv: Vector3) -> void:
	var size := dv.length()
	if size < WING_BENT:
		return
	var fwd := c.global_basis.z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var back := dv.normalized().dot(fwd)        # 1: stopped dead, nose first
	# Pushed backwards: the nose took it. Pushed sideways: a wheel did.
	if back > 0.55:
		_hit_wing(c, size)
	elif size > ARM_BENT and absf(back) < 0.8:
		var side := signf(dv.dot(c.global_basis.x))
		_bend(c, side)


## Two cars touched with this closing speed (m/s).
static func contact(a: RaceCar, b: RaceCar, closing: float) -> void:
	if closing < WING_BENT * 0.8:
		return
	for pair in [[a, b], [b, a]]:
		var me: RaceCar = pair[0]
		var other: RaceCar = pair[1]
		if not me.damage_enabled or me.remote:
			continue
		var d := other.global_position - me.global_position
		var along := d.dot(me.global_basis.z)
		var side := d.dot(me.global_basis.x)
		if along > 2.2 and absf(side) < 1.6:
			_hit_wing(me, closing)                 # into the back of them
		elif absf(side) > 1.0 and absf(along) < 2.5 and closing > ARM_BENT * 0.9:
			_bend(me, -signf(side))                # banged wheels


static func _hit_wing(c: RaceCar, size: float) -> void:
	if not has_wing(c):
		if size > ARM_BENT * 1.3:
			_bend(c, 1.0 if randf() < 0.5 else -1.0)
		return
	var level := 2 if size >= WING_GONE else 1
	if level <= c.wing_damage:
		return
	c.wing_damage = level
	c.apply_damage()
	c.damaged.emit("wing", level)


## A bent steering arm: the car pulls towards `side` (+1 = to its left).
static func _bend(c: RaceCar, side: float) -> void:
	if c.pull != 0.0:
		return
	c.pull = -side * PULL
	c.damaged.emit("steering", 1)


## Extra seconds in the box to mend it.
static func repair_time(c: RaceCar) -> float:
	var t := 0.0
	if c.wing_damage > 0:
		t += 4.5                    # a new nose
	if c.pull != 0.0:
		t += 3.0
	return t


static func describe(c: RaceCar) -> String:
	var parts: Array[String] = []
	if c.wing_damage == 2:
		parts.append("front wing gone")
	elif c.wing_damage == 1:
		parts.append("front wing damaged")
	if c.pull != 0.0:
		parts.append("steering bent")
	return ", ".join(parts)

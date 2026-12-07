class_name Formation
extends RefCounted
## Group movement: a block formation facing the direction of travel, short
## ranged / armoured units in front, artillery and AA behind, each unit given
## its own slot. The group moves at the speed of its slowest member while it
## travels together.

const SPACING := 1.7
const AIR_SPACING := 2.4


## unit id -> slot position.
static func slots(units: Array, target: Vector2) -> Dictionary:
	var out := {}
	if units.is_empty():
		return out
	if units.size() == 1:
		out[units[0].id] = target
		return out
	var centroid := Vector2.ZERO
	for u in units:
		centroid += u.pos
	centroid /= units.size()
	var fwd := target - centroid
	if fwd.length() < 0.5:
		fwd = Vector2(0, -1)
	fwd = fwd.normalized()
	var right := Vector2(-fwd.y, fwd.x)
	var ground: Array = []
	var air: Array = []
	for u in units:
		if u.is_air():
			air.append(u)
		else:
			ground.append(u)
	_block(ground, target, fwd, right, SPACING, out)
	_block(air, target, fwd, right, AIR_SPACING, out)
	return out


static func _block(group: Array, target: Vector2, fwd: Vector2, right: Vector2, spacing: float, out: Dictionary) -> void:
	var n := group.size()
	if n == 0:
		return
	var cols := maxi(1, int(ceil(sqrt(n * 2.0))))
	var rows := int(ceil(float(n) / cols))
	# Front rows: short range first; back: long range (artillery, AA).
	var sorted := group.duplicate()
	sorted.sort_custom(func(a, b): return _rank(a) < _rank(b))
	var i := 0
	for r in rows:
		var row: Array = sorted.slice(i, mini(i + cols, n))
		i += cols
		# Within a row, keep left-to-right order to avoid crossing paths.
		row.sort_custom(func(a, b): return a.pos.dot(right) < b.pos.dot(right))
		var cnt := row.size()
		for c in cnt:
			var off := right * (c - (cnt - 1) * 0.5) * spacing - fwd * r * spacing
			out[row[c].id] = target + off


static func _rank(u: SimUnit) -> float:
	match u.type:
		"heavy_tank", "mech": return 0.0
		"light_tank": return 1.0
		"constructor", "harvester": return 4.0
		"aa_vehicle": return 3.0
		"artillery": return 5.0
	return 2.0


## Common speed for a group that is reasonably close together.
static func group_speed(units: Array) -> float:
	var s := 1e9
	var c := Vector2.ZERO
	for u in units:
		s = minf(s, u.speed)
		c += u.pos
	c /= maxf(1, units.size())
	for u in units:
		if u.pos.distance_to(c) > 22.0:
			return 0.0 # too spread out: everyone at full speed
	return s if units.size() > 1 else 0.0

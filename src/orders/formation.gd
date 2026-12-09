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


# --- Shaped formations (Operation 002 #004) -------------------------------------
## A drag from `a` to `b` defines the front line: its centre, width and
## facing (perpendicular to the line, towards the direction of travel). Slots
## are laid out front to back in rows; front-line types take the front rows.
## Ground slots snap to open, distinct tiles so terrain, buildings and narrow
## passages bend the shape instead of producing unreachable slots.

const SHAPES := ["line", "column", "wedge", "block"]
const SHAPE_NAMES := {"line": "Line", "column": "Column", "wedge": "Wedge", "block": "Block"}


## Facing for a front line a->b: the perpendicular pointing away from the
## units (so a drag in front of the group faces forward).
static func drag_facing(units: Array, a: Vector2, b: Vector2) -> Vector2:
	var d := b - a
	if d.length() < 0.01:
		d = Vector2(1, 0)
	var f := Vector2(d.y, -d.x).normalized()
	var c := _centroid(units)
	if f.dot((a + b) * 0.5 - c) < 0.0:
		f = -f
	return f


static func _centroid(units: Array) -> Vector2:
	var c := Vector2.ZERO
	for u in units:
		c += u.pos
	return c / maxf(1, units.size())


## unit id -> slot for a shaped formation centred on the front line midpoint.
static func shaped_slots(world: SimWorld, units: Array, centre: Vector2, facing: Vector2, width: float, shape: String) -> Dictionary:
	var out := {}
	if units.is_empty():
		return out
	facing = facing.normalized() if facing.length() > 0.01 else Vector2(0, -1)
	var right := Vector2(-facing.y, facing.x)
	var ground: Array = []
	var air: Array = []
	for u in units:
		(air if u.is_air() else ground).append(u)
	var used := {}
	for grp in [ground, air]:
		if grp.is_empty():
			continue
		var sp: float = AIR_SPACING if grp[0].is_air() else SPACING
		var rows := shape_rows(grp.size(), width, shape, sp)
		var sorted: Array = grp.duplicate()
		sorted.sort_custom(func(p, q): return _rank(p) < _rank(q) or (_rank(p) == _rank(q) and p.id < q.id))
		var i := 0
		for row in rows:
			var members: Array = sorted.slice(i, i + row.size())
			i += row.size()
			members.sort_custom(func(p, q): return p.pos.dot(right) < q.pos.dot(right))
			for k in members.size():
				var off: Vector2 = row[k]
				var p := centre + right * off.x + facing * off.y
				out[members[k].id] = p if members[k].is_air() else _snap(world, members[k], p, used)
	return out


## Slot offsets (x: along the front, right positive; y: forward, <= 0) grouped
## into rows from front to back, each row sorted left to right.
static func shape_rows(n: int, width: float, shape: String, sp: float) -> Array:
	var rows: Array = []
	match shape:
		"wedge":
			var r := 1
			while r * (r + 1) / 2 < n:
				r += 1
			var sx := clampf(width / maxf(1.0, r - 1.0), sp, sp * 3.0) if r > 1 else sp
			var left := n
			for k in r:
				var cnt := mini(k + 1, left)
				left -= cnt
				var row: Array = []
				for j in cnt:
					row.append(Vector2((j - (cnt - 1) * 0.5) * sx, -k * sp))
				rows.append(row)
		_:
			var cols := clampi(int(floor(width / sp)) + 1, 1, n)
			var sx := sp
			match shape:
				"column":
					cols = clampi(int(floor(width / sp)) + 1, 1, 3)
				"line":
					sx = clampf(width / maxf(1.0, cols - 1.0), sp, sp * 3.0) if cols > 1 else sp
				"block":
					cols = maxi(cols, mini(n, int(ceil(sqrt(float(n))))))
			cols = mini(cols, n)
			var left := n
			var k := 0
			while left > 0:
				var cnt := mini(cols, left)
				left -= cnt
				var row: Array = []
				for j in cnt:
					row.append(Vector2((j - (cnt - 1) * 0.5) * sx, -k * sp))
				rows.append(row)
				k += 1
	return rows


## Nearest open tile to `p` for the unit's movement class that no other slot
## took yet (spiral search); the point itself if nothing is found nearby.
static func _snap(world: SimWorld, u: SimUnit, p: Vector2, used: Dictionary) -> Vector2:
	var c := Vector2i(int(p.x), int(p.y))
	for r in 7:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var t := c + Vector2i(dx, dy)
				if used.has(t) or not world.nav.is_open(u.move_class, t.x, t.y):
					continue
				used[t] = true
				return p if r == 0 else Vector2(t.x + 0.5, t.y + 0.5)
	return p

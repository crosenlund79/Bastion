class_name Survey
extends RefCounted
## Geological survey. Survey aircraft scan the ground beneath them: scanned
## cells record a mineral signal (strong near any deposit, including ones not
## yet found), and hidden advanced deposits inside the scan are discovered.
## The signal is the geological intelligence overlay: a rising reading points
## the next flight towards an undiscovered deposit.

const SIGNAL_RANGE := 44.0


static func scan_radius(army: Army) -> float:
	var r: float = Defs.UNITS.survey.scan
	if army.has_tech("deep_survey"):
		r *= 1.5
	return r


static func update(world: SimWorld, _dt: float) -> void:
	for u in world.units:
		if not u.alive or u.type != "survey":
			continue
		scan(world, world.armies[u.army], u.pos, scan_radius(world.armies[u.army]))


static func scan(world: SimWorld, army: Army, p: Vector2, r: float) -> void:
	var cs := Army.SURVEY_CELL
	var cr := int(ceil(r / cs))
	var cx := int(p.x) / cs
	var cy := int(p.y) / cs
	var rows := army.surveyed.size() / army.survey_w
	for dy in range(-cr, cr + 1):
		for dx in range(-cr, cr + 1):
			var x := cx + dx
			var y := cy + dy
			if x < 0 or y < 0 or x >= army.survey_w or y >= rows:
				continue
			var centre := Vector2((x + 0.5) * cs, (y + 0.5) * cs)
			if centre.distance_to(p) > r:
				continue
			var k := y * army.survey_w + x
			if army.surveyed[k] == 0:
				army.surveyed[k] = 1
				army.survey_signal[k] = signal_at(world, centre)
	for d in world.map.deposits:
		if d.is_known(army.index):
			continue
		if d.center.distance_to(p) <= r + d.radius:
			d.known[army.index] = true
			army.stats.deposits_found += 1
			var label := "Rare-earth deposit discovered" if d.type == "rare" else "Mineral deposit discovered"
			world.notify(army.index, label, d.center, "discovery")
			world.emit("discovered", {"army": army.index, "deposit": d.id})


## Geological reading 0..1 at a point: proximity to concentrated minerals.
static func signal_at(world: SimWorld, p: Vector2) -> float:
	var s := 0.0
	for d in world.map.deposits:
		var w := 1.0 if d.type == "rare" else 0.45
		s += w * clampf(1.0 - p.distance_to(d.center) / SIGNAL_RANGE, 0.0, 1.0)
	return clampf(s, 0.0, 1.0)


## Fraction of a rectangle of survey cells already scanned.
static func coverage(army: Army, rect: Rect2) -> float:
	var cs := Army.SURVEY_CELL
	var n := 0
	var done := 0
	var rows := army.surveyed.size() / army.survey_w
	for y in range(int(rect.position.y) / cs, int(rect.end.y) / cs):
		for x in range(int(rect.position.x) / cs, int(rect.end.x) / cs):
			if x < 0 or y < 0 or x >= army.survey_w or y >= rows:
				continue
			n += 1
			if army.surveyed[y * army.survey_w + x] == 1:
				done += 1
	return float(done) / maxf(1.0, n)


## A lawnmower sweep over `rect` (waypoints).
static func sweep(rect: Rect2, spacing: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var y := rect.position.y + spacing * 0.5
	var left := true
	while y < rect.end.y:
		if left:
			pts.append(Vector2(rect.position.x + 2, y))
			pts.append(Vector2(rect.end.x - 2, y))
		else:
			pts.append(Vector2(rect.end.x - 2, y))
			pts.append(Vector2(rect.position.x + 2, y))
		left = not left
		y += spacing
	return pts


## The least-surveyed 32x32 region, preferring ones near `from`.
static func next_region(world: SimWorld, army: Army, from: Vector2) -> Rect2:
	var best := Rect2()
	var bs := -1e9
	var size := 32.0
	for ry in int(world.map.h / size):
		for rx in int(world.map.w / size):
			var rect := Rect2(rx * size, ry * size, size, size)
			var cov := coverage(army, rect)
			if cov > 0.6:
				continue
			var dist := (rect.get_center()).distance_to(from)
			var score := (1.0 - cov) * 100.0 - dist * 0.6
			if score > bs:
				bs = score
				best = rect
	return best

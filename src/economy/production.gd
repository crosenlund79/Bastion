class_name Production
extends RefCounted
## Unit manufacturing at factories. Costs drain progressively while a unit is
## built (production stalls when materials run out); speed scales with power,
## staffing and crew experience. Engineering knowledge is checked when a unit
## is queued and again while it is built.

const MAX_QUEUE := 10


static func can_produce(world: SimWorld, b: SimBuilding, unit_type: String) -> String:
	if not b.built:
		return "Under construction"
	if not b.def.get("produces", []).has(unit_type):
		return "Cannot build here"
	var u: Dictionary = Defs.UNITS[unit_type]
	if not world.armies[b.army].has_tech(u.tech):
		return "Requires %s" % Defs.TECHS[u.tech].name
	return ""


static func enqueue(world: SimWorld, b: SimBuilding, unit_type: String, count: int = 1) -> bool:
	if can_produce(world, b, unit_type) != "":
		return false
	for i in count:
		if b.queue.size() >= MAX_QUEUE:
			break
		b.queue.append(unit_type)
	return true


static func update(world: SimWorld, b: SimBuilding, dt: float) -> void:
	b.assist_n = 0
	if not b.built:
		b.stalled = ""
		return
	if b.queue.is_empty():
		b.stalled = ""
		return
	var type: String = b.queue[0]
	var u: Dictionary = Defs.UNITS[type]
	var army: Army = world.armies[b.army]
	if not army.has_tech(u.tech):
		b.stalled = "Requires %s" % Defs.TECHS[u.tech].name
		return
	var eff := b.efficiency()
	if eff <= 0.0:
		b.stalled = "No power" if b.power_eff <= 0.0 else "No personnel"
		return
	var assisters := assisting(world, b)
	var dp := minf(dt / float(u.time) * eff * speed_mult(assisters.size()), 1.0 - b.prod_progress)
	var why := army.try_spend(u.cost, dp)
	if why != "":
		b.stalled = why
		return
	b.stalled = ""
	b.operating = true
	b.prod_progress += dp
	b.assist_n = assisters.size()
	if b.prod_progress >= 0.9999:
		b.prod_progress = 0.0
		b.queue.pop_front()
		if b.repeat:
			b.queue.append(type)
		var unit := world.spawn_unit(b.army, type, exit_point(world, b, Defs.UNITS[type].move))
		army.stats.units_built += 1
		world.emit("produced", {"id": unit.id, "factory": b.id})
		var rally := b.rally
		if rally == Vector2.INF:
			rally = exit_point(world, b, unit.move_class) + (exit_point(world, b, unit.move_class) - b.pos).normalized() * 3.0
		if unit.is_harvester():
			pass # harvesters find work on their own
		elif unit.type == "survey" and b.rally == Vector2.INF:
			pass # survey aircraft start surveying
		else:
			if unit.type == "survey":
				unit.auto_survey = false
			unit.orders.append({"t": "move", "p": rally})


## Production speed multiplier with `n` assisting constructors.
static func speed_mult(n: int) -> float:
	if Defs.FACTORY_ASSIST_MAX > 0:
		n = mini(n, Defs.FACTORY_ASSIST_MAX)
	return 1.0 + Defs.FACTORY_ASSIST_RATE * n


## Constructors of the building's army that are assisting it and in reach.
static func assisting(world: SimWorld, b: SimBuilding) -> Array:
	var out: Array = []
	var r := float(maxi(b.size.x, b.size.y)) * 0.75 + UnitControl.BUILD_REACH + 1.0
	for u in world.units_near(b.pos, r):
		if u.army != b.army or not u.is_constructor() or u.orders.is_empty():
			continue
		var o: Dictionary = u.orders[0]
		if o.t == "assist" and int(o.id) == b.id and b.dist_to(u.pos) <= UnitControl.BUILD_REACH:
			out.append(u)
	if Defs.FACTORY_ASSIST_MAX > 0 and out.size() > Defs.FACTORY_ASSIST_MAX:
		out.sort_custom(func(a, c): return a.id < c.id)
		out.resize(Defs.FACTORY_ASSIST_MAX)
	return out


## Where a new unit appears: the tile in front of the building's south side
## (towards the map centre for aircraft it is the building itself).
static func exit_point(world: SimWorld, b: SimBuilding, move_class: int) -> Vector2:
	if move_class == Defs.MOVE_AIR:
		return b.pos
	var centre := Vector2(world.map.w * 0.5, world.map.h * 0.5)
	var dir := (centre - b.pos)
	var cand: Array = []
	# Candidate exits on each side, preferring the side facing the map centre.
	cand.append(Vector2(b.pos.x, b.tile.y + b.size.y + 0.5))
	cand.append(Vector2(b.pos.x, b.tile.y - 0.5))
	cand.append(Vector2(b.tile.x + b.size.x + 0.5, b.pos.y))
	cand.append(Vector2(b.tile.x - 0.5, b.pos.y))
	cand.sort_custom(func(a, c): return (a - b.pos).dot(dir) > (c - b.pos).dot(dir))
	for p in cand:
		if world.nav.is_open(move_class, int(p.x), int(p.y)):
			return p
	var t := world.nav.nearest_open(move_class, Vector2i(int(cand[0].x), int(cand[0].y)), 10)
	return Vector2(t.x + 0.5, t.y + 0.5) if t.x >= 0 else b.pos

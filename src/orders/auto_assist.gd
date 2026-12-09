class_name AutoAssist
extends RefCounted
## Constructor Auto Assist (Operation 002 #011). An idle constructor with
## Auto Assist on looks for committed work near it, in priority order:
##   1. unfinished structures (committed construction),
##   2. paving blueprints,
##   3. production buildings that are producing (factory assistance).
## Coordination: each project accepts a limited number of helpers, and a
## candidate's score adds a penalty per constructor already there, so helpers
## spread out instead of piling up. Nothing beyond AUTO_ASSIST_RANGE is
## considered (no long trips). Automatic work is only joined while the army
## holds more than Defs.AUTO_ASSIST_RESERVE and is dropped below half of it.
## Automatic orders carry "auto": true; any manual order replaces them, and
## with Auto Assist off a constructor only executes explicit orders.

const CROWD_PENALTY := 6.0
const AVOID_TIME := 60.0   ## seconds an unreachable target is skipped


static func _avoided(world: SimWorld, u: SimUnit, id: int) -> bool:
	return world.time < float(u.auto_avoid.get(id, -1.0))


static func reserve_ok(world: SimWorld, army: int, factor: float = 1.0) -> bool:
	var a: Army = world.armies[army]
	return float(a.res.ore) > float(Defs.AUTO_ASSIST_RESERVE.ore) * factor


## Give `u` an automatic order if suitable work exists. Returns true if it did.
static func find_work(world: SimWorld, u: SimUnit) -> bool:
	if not reserve_ok(world, u.army):
		return false
	var helpers := _helpers(world, u)
	var r := Defs.AUTO_ASSIST_RANGE
	# 1. Committed construction.
	var best: SimBuilding = null
	var bs := INF
	for b in world.army_buildings(u.army, "", false):
		if b.built or not b.alive or _avoided(world, u, b.id):
			continue
		var d: float = b.dist_to(u.pos)
		var n: int = helpers.get(b.id, 0)
		if d > r or n >= site_cap(b):
			continue
		var s: float = d + CROWD_PENALTY * n
		if s < bs:
			bs = s
			best = b
	if best != null:
		u.orders.append({"t": "build", "site": best.id, "auto": true})
		return true
	# 2. Paving blueprints.
	var bj := {}
	bs = INF
	for j in world.pave_jobs:
		if int(j.army) != u.army or (j.tiles as Array).is_empty():
			continue
		var n := Paving.workers(world, j)
		if n >= maxi(1, (j.tiles as Array).size() / 4):
			continue
		var d := _nearest_tile_dist(u.pos, j.tiles)
		if d > r:
			continue
		var s: float = d + CROWD_PENALTY * n
		if s < bs:
			bs = s
			bj = j
	if not bj.is_empty():
		u.orders.append({"t": "pave", "job": bj.id, "auto": true})
		return true
	# 3. Factory assistance.
	best = null
	bs = INF
	for b in world.army_buildings(u.army):
		if not b.built or not b.def.has("produces") or b.queue.is_empty() or b.stalled != "" or _avoided(world, u, b.id):
			continue
		var d: float = b.dist_to(u.pos)
		var n: int = helpers.get(b.id, 0)
		if d > r or (Defs.FACTORY_ASSIST_MAX > 0 and n >= Defs.FACTORY_ASSIST_MAX):
			continue
		var s: float = d + CROWD_PENALTY * n
		if s < bs:
			bs = s
			best = b
	if best != null:
		u.orders.append({"t": "assist", "id": best.id, "auto": true})
		return true
	return false


## Re-evaluate a running automatic order: drop it when the reserve is
## exhausted, when assisted production stops, or when committed construction
## (higher priority) needs hands while this one only assists a factory.
static func should_drop(world: SimWorld, u: SimUnit, o: Dictionary) -> bool:
	if not u.auto_assist:
		return true
	if o.t != "repair" and not reserve_ok(world, u.army, 0.5):
		return true
	if o.t == "assist":
		var b := world.get_entity(int(o.id)) as SimBuilding
		if b == null or b.queue.is_empty() or b.stalled != "":
			return true
		var helpers := _helpers(world, u)
		for s in world.army_buildings(u.army, "", false):
			if not s.built and s.alive and s.dist_to(u.pos) <= Defs.AUTO_ASSIST_RANGE and int(helpers.get(s.id, 0)) < site_cap(s) and not _avoided(world, u, s.id):
				return true
	return false


## Helpers a construction site accepts: larger structures take more.
static func site_cap(b: SimBuilding) -> int:
	return maxi(2, ceili(b.size.x * b.size.y / 4.0))


## Constructors (other than `u`) per target id currently building / assisting.
static func _helpers(world: SimWorld, u: SimUnit) -> Dictionary:
	var out := {}
	for c in world.army_units(u.army, "constructor"):
		if c == u or c.orders.is_empty():
			continue
		var o: Dictionary = c.orders[0]
		var id := -1
		if o.t == "build":
			id = int(o.site)
		elif o.t == "assist":
			id = int(o.id)
		if id >= 0:
			out[id] = int(out.get(id, 0)) + 1
	return out


static func _nearest_tile_dist(p: Vector2, tiles: Array) -> float:
	var bd := INF
	var step := maxi(1, tiles.size() / 64)
	for k in range(0, tiles.size(), step):
		var t: Vector2i = tiles[k]
		bd = minf(bd, p.distance_to(Vector2(t.x + 0.5, t.y + 0.5)))
	return bd

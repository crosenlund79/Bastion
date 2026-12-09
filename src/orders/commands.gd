class_name Commands
extends RefCounted
## The only way the player interface and the AI change the simulation. Every
## command is validated against the issuing army (ownership, tech, placement,
## zone rules), so the AI plays by exactly the same rules as the player.
##
## issue(world, army, {"type": ..., ...}) -> bool
##   move / amove {units, pos, queue, formation?}   formation = {shape, facing, width}
##                                         attack {units, target, queue}
##   patrol {units, pos, queue}            guard {units, target, queue}
##   stop {units}  hold {units}            stance {units, stance}
##   build {units, building, tile, queue}  build_line {units, building, from, to, queue}
##   repair {units, target, queue}         harvest {units, deposit}   harvest_auto {units}
##   construct {units, site, queue}        (resume an unfinished site)
##   survey {units, pos, queue}            auto_survey {units, on}
##   produce {building, unit, count}       cancel_produce {building, index}
##   repeat {building, on}                 rally {building, pos}
##   research {tech}                       cancel_research {tech}
##   assist {units, target, queue}         (constructors help a production building)
##   pave {units, tiles, queue}            cancel_pave {job}     auto_assist {units, on}


static func issue(world: SimWorld, army_i: int, cmd: Dictionary) -> bool:
	if army_i < 0 or army_i >= world.armies.size() or world.armies[army_i].defeated:
		return false
	match cmd.get("type", ""):
		"move", "amove":
			return _move(world, army_i, cmd)
		"attack":
			return _attack(world, army_i, cmd)
		"patrol":
			return _patrol(world, army_i, cmd)
		"guard":
			return _guard(world, army_i, cmd)
		"stop":
			for u in own_units(world, army_i, cmd.units):
				u.orders.clear()
				u.hold = false
				u.target_id = -1
				u.home = u.pos
				u.clear_path()
				if u.type == "survey":
					u.auto_survey = false
			return true
		"hold":
			for u in own_units(world, army_i, cmd.units):
				u.orders.clear()
				u.hold = true
				u.home = u.pos
				u.clear_path()
			return true
		"stance":
			for u in own_units(world, army_i, cmd.units):
				u.stance = int(cmd.stance)
				if u.stance == SimUnit.STANCE_HOLD_FIRE:
					u.target_id = -1
			return true
		"build":
			return _build(world, army_i, cmd)
		"build_line":
			return _build_line(world, army_i, cmd)
		"repair":
			var b := world.get_entity(int(cmd.target)) as SimBuilding
			if b == null or b.army != army_i:
				return false
			for u in own_units(world, army_i, cmd.units):
				if u.is_constructor():
					_give(u, {"t": "repair", "id": b.id}, cmd.get("queue", false))
			return true
		"pave":
			# Operation 002 #010: commit a paving blueprint; selected constructors start on it.
			var tiles: Array = cmd.get("tiles", [])
			if tiles.is_empty() or tiles.size() > Defs.PAVE_MAX_TILES:
				return false
			var jid := Paving.commit(world, army_i, tiles)
			if jid < 0:
				return false
			for u in own_units(world, army_i, cmd.get("units", [])):
				if u.is_constructor():
					_give(u, {"t": "pave", "job": jid}, cmd.get("queue", false))
			return true
		"cancel_pave":
			return Paving.cancel(world, army_i, int(cmd.job))
		"auto_assist":
			for u in own_units(world, army_i, cmd.units):
				if u.is_constructor():
					u.auto_assist = bool(cmd.on)
					if not u.auto_assist:
						u.orders = u.orders.filter(func(o): return not o.get("auto", false))
			return true
		"assist":
			var f := world.get_entity(int(cmd.target)) as SimBuilding
			if f == null or f.army != army_i or not f.built or not f.def.has("produces"):
				return false
			var any_c := false
			for u in own_units(world, army_i, cmd.units):
				if u.is_constructor():
					_give(u, {"t": "assist", "id": f.id}, cmd.get("queue", false))
					any_c = true
			return any_c
		"construct":
			var site := world.get_entity(int(cmd.site)) as SimBuilding
			if site == null or site.army != army_i or site.built:
				return false
			var any := false
			for u in own_units(world, army_i, cmd.units):
				if u.is_constructor():
					_give(u, {"t": "build", "site": site.id}, cmd.get("queue", false))
					any = true
			return any
		"harvest":
			var d := int(cmd.deposit)
			if d < 0 or d >= world.map.deposits.size() or not world.map.deposits[d].is_known(army_i):
				return false
			for u in own_units(world, army_i, cmd.units):
				if u.is_harvester():
					u.orders.clear()
					u.h_manual_deposit = d
					u.h_avoid.erase(d)
					u.h_state = SimUnit.H_SEEK if u.cargo <= 0.0 else SimUnit.H_TO_REFINERY
					u.clear_path()
			return true
		"harvest_auto":
			# Clear persistent assignments: back to the nearest suitable deposit.
			var any := false
			for u in own_units(world, army_i, cmd.units):
				if u.is_harvester() and u.h_manual_deposit >= 0:
					u.h_manual_deposit = -1
					if u.h_state == SimUnit.H_WAIT or u.h_state == SimUnit.H_TO_DEPOSIT:
						u.h_state = SimUnit.H_SEEK
					any = true
			return any
		"survey":
			var rect := Rect2(cmd.pos - Vector2(20, 20), Vector2(40, 40))
			for u in own_units(world, army_i, cmd.units):
				if u.type == "survey":
					u.auto_survey = false
					_give(u, {"t": "survey", "pts": Survey.sweep(rect, Survey.scan_radius(world.armies[army_i]) * 1.6), "i": 0}, cmd.get("queue", false))
			return true
		"auto_survey":
			for u in own_units(world, army_i, cmd.units):
				if u.type == "survey":
					u.auto_survey = bool(cmd.on)
					if u.auto_survey:
						u.orders.clear()
			return true
		"produce":
			var b := _own_building(world, army_i, cmd.building)
			return b != null and Production.enqueue(world, b, cmd.unit, int(cmd.get("count", 1)))
		"cancel_produce":
			var b := _own_building(world, army_i, cmd.building)
			var i := int(cmd.get("index", b.queue.size() - 1 if b != null else -1))
			if b == null or i < 0 or i >= b.queue.size():
				return false
			if i == 0:
				b.prod_progress = 0.0 # materials already spent are lost
			b.queue.remove_at(i)
			return true
		"repeat":
			var b := _own_building(world, army_i, cmd.building)
			if b == null:
				return false
			b.repeat = bool(cmd.on)
			return true
		"rally":
			var b := _own_building(world, army_i, cmd.building)
			if b == null:
				return false
			b.rally = cmd.pos
			return true
		"research":
			return Research.enqueue(world.armies[army_i], cmd.tech)
		"cancel_research":
			Research.cancel(world.armies[army_i], cmd.tech)
			return true
	return false


static func own_units(world: SimWorld, army_i: int, ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		var u := world.get_entity(int(id)) as SimUnit
		if u != null and u.army == army_i:
			out.append(u)
	return out


static func _own_building(world: SimWorld, army_i: int, id) -> SimBuilding:
	var b := world.get_entity(int(id)) as SimBuilding
	if b == null or b.army != army_i:
		return null
	return b


static func _give(u: SimUnit, order: Dictionary, queue: bool) -> void:
	# Manual orders always take priority over automatic (Auto Assist) work.
	if queue and not u.orders.is_empty() and u.orders.all(func(o): return o.get("auto", false)):
		queue = false
	if not queue:
		u.orders.clear()
		u.clear_path()
		u.target_id = -1
	u.hold = false
	u.orders.append(order)


static func _move(world: SimWorld, army_i: int, cmd: Dictionary) -> bool:
	var units := own_units(world, army_i, cmd.units)
	if units.is_empty():
		return false
	var p: Vector2 = cmd.pos
	p = p.clamp(Vector2(1, 1), Vector2(world.map.w - 2, world.map.h - 2))
	var slots := Formation.slots(units, p)
	var face := Vector2.ZERO
	if cmd.has("formation"):
		# Operation 002 #004: {shape, facing, width}; units turn to face on arrival.
		var fm: Dictionary = cmd.formation
		face = Vector2(fm.get("facing", Vector2(0, -1)))
		var shape := String(fm.get("shape", "block"))
		if not Formation.SHAPES.has(shape):
			shape = "block"
		slots = Formation.shaped_slots(world, units, p, face, clampf(float(fm.get("width", 0.0)), 0.0, 120.0), shape)
	var fs := Formation.group_speed(units)
	for u in units:
		if u.type == "survey":
			u.auto_survey = false
		var o := {"t": cmd.type, "p": slots[u.id], "fs": fs}
		if face != Vector2.ZERO and not u.is_air():
			o["face"] = face.normalized()
		_give(u, o, cmd.get("queue", false))
	return true


static func _attack(world: SimWorld, army_i: int, cmd: Dictionary) -> bool:
	var t := world.get_entity(int(cmd.target))
	if t == null or t.army == army_i:
		return false
	var known: bool = world.visible_to(army_i, t) or world.armies[army_i].known_buildings.has(t.id)
	if not known:
		return false
	var any := false
	for u in own_units(world, army_i, cmd.units):
		if Combat.can_attack(u, t):
			_give(u, {"t": "attack", "id": t.id}, cmd.get("queue", false))
			any = true
	return any


static func _patrol(world: SimWorld, army_i: int, cmd: Dictionary) -> bool:
	var units := own_units(world, army_i, cmd.units)
	if units.is_empty():
		return false
	var slots := Formation.slots(units, cmd.pos)
	for u in units:
		var last: Dictionary = u.orders.back() if not u.orders.is_empty() else {}
		if cmd.get("queue", false) and last.get("t", "") == "patrol":
			last.pts.append(slots[u.id])
		else:
			var start: Vector2 = u.pos
			if cmd.get("queue", false) and not u.orders.is_empty() and u.orders.back().has("p"):
				start = u.orders.back().p
			_give(u, {"t": "patrol", "pts": [start, slots[u.id]], "i": 1}, cmd.get("queue", false))
	return true


static func _guard(world: SimWorld, army_i: int, cmd: Dictionary) -> bool:
	var g := world.get_entity(int(cmd.target))
	if g == null or g.army != army_i:
		return false
	for u in own_units(world, army_i, cmd.units):
		if u != g:
			_give(u, {"t": "guard", "id": g.id}, cmd.get("queue", false))
	return true


# --- Construction ---------------------------------------------------------------

## Why `type` cannot be placed at `tile` by `army_i` ("" = allowed).
static func can_place(world: SimWorld, army_i: int, type: String, tile: Vector2i) -> String:
	if not Defs.BUILDINGS.has(type) or not Defs.BUILDINGS[type].buildable:
		return "Not buildable"
	var d: Dictionary = Defs.BUILDINGS[type]
	var army: Army = world.armies[army_i]
	if not army.has_tech(d.tech):
		return "Requires %s" % Defs.TECHS[d.tech].name
	var size: Vector2i = d.size
	var m := world.map
	var lo := 1e9
	var hi := -1e9
	for y in range(tile.y, tile.y + size.y):
		for x in range(tile.x, tile.x + size.x):
			if x < 1 or y < 1 or x >= m.w - 1 or y >= m.h - 1:
				return "Out of bounds"
			var i := m.idx(x, y)
			if m.passable[Defs.MOVE_TRACKED][i] == 0:
				return "Terrain too rough"
			if world.occupancy[i] != 0:
				return "Occupied"
			if m.deposit_at[i] >= 0:
				return "Mineral deposit"
			lo = minf(lo, m.height[i])
			hi = maxf(hi, m.height[i])
	if hi - lo > 0.35:
		return "Ground not level"
	var centre := Vector2(tile.x + size.x * 0.5, tile.y + size.y * 0.5)
	# Ground units in the way (other armies) block placement.
	for u in world.units_near(centre, maxf(size.x, size.y)):
		if not u.is_air() and u.army != army_i and Rect2(Vector2(tile), Vector2(size)).has_point(u.pos):
			return "Blocked by units"
	match int(d.zone):
		Defs.ZONE_HEARTLAND:
			if not world.in_heartland(army_i, centre):
				return "Industry must be inside the heartland"
		Defs.ZONE_DEFENCE:
			if not world.in_heartland(army_i, centre) and not _in_node_zone(world, army_i, centre):
				return "Defences need the heartland or a Defence Node zone"
		Defs.ZONE_FREE:
			if not army.fog.is_explored(centre):
				return "Unexplored ground"
	# Never inside an enemy's heartland or node zones.
	for o in world.armies:
		if o.index == army_i:
			continue
		if world.in_heartland(o.index, centre):
			return "Enemy territory"
		if _in_node_zone(world, o.index, centre):
			return "Enemy territory"
	return ""


static func _in_node_zone(world: SimWorld, army_i: int, p: Vector2) -> bool:
	for b in world.buildings:
		if b.alive and b.army == army_i and b.type == "node" and b.built and b.pos.distance_to(p) <= Defs.NODE_ZONE_RADIUS:
			return true
	return false


static func _build(world: SimWorld, army_i: int, cmd: Dictionary) -> bool:
	var units: Array = []
	for u in own_units(world, army_i, cmd.get("units", [])):
		if u.is_constructor():
			units.append(u)
	var tile: Vector2i = cmd.tile
	if can_place(world, army_i, cmd.building, tile) != "":
		return false
	var site := world.place_building(army_i, cmd.building, tile, false)
	for u in units:
		_give(u, {"t": "build", "site": site.id}, cmd.get("queue", false))
	return true


## A straight line of walls (or pylons) between two tiles; invalid tiles skipped.
static func _build_line(world: SimWorld, army_i: int, cmd: Dictionary) -> bool:
	var units: Array = []
	for u in own_units(world, army_i, cmd.get("units", [])):
		if u.is_constructor():
			units.append(u)
	var tiles := line_tiles(cmd.from, cmd.to, 1 if cmd.building == "wall" else 10)
	var sites: Array = []
	for t in tiles:
		if can_place(world, army_i, cmd.building, t) == "":
			sites.append(world.place_building(army_i, cmd.building, t, false))
	if sites.is_empty():
		return false
	var first := true
	for s in sites:
		for u in units:
			_give(u, {"t": "build", "site": s.id}, cmd.get("queue", false) or not first)
		first = false
	return true


## Tiles on a line (Bresenham-like, 4-connected for walls), every `step` tiles.
static func line_tiles(a: Vector2i, b: Vector2i, step: int = 1) -> Array:
	var out: Array = []
	var d := b - a
	var n := maxi(absi(d.x), absi(d.y))
	if n == 0:
		return [a]
	var last := Vector2i(-999, -999)
	var i := 0
	while i <= n:
		var t := float(i) / n
		var p := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
		if step == 1 and last.x != -999 and p.x != last.x and p.y != last.y:
			out.append(Vector2i(p.x, last.y)) # keep walls 4-connected (no diagonal gaps)
		if p != last:
			out.append(p)
		last = p
		i += step
	if step > 1 and out.back() != b:
		out.append(b)
	return out

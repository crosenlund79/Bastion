class_name SimWorld
extends RefCounted
## The authoritative battlefield simulation. Fixed 10 Hz tick, deterministic
## for a given seed and command sequence, independent of rendering (runs
## headless in tests and benchmarks). The player's interface and the AI both
## change it only through Commands (src/orders/commands.gd).
##
## Tick order: spatial index -> power -> personnel / research (1 Hz) ->
## intelligence (fog, survey) -> production -> units (orders, movement,
## harvesting, construction) -> weapons -> projectiles -> removal -> victory.

const HASH := 8
const PATH_BUDGET := 16       ## path searches per tick (others wait a tick)

var map: GameMap
var nav: Navigation
var armies: Array = []
var entities := {}            ## id -> SimEntity
var units: Array = []
var buildings: Array = []
var projectiles: Array = []
var events: Array = []        ## drained by the presentation layer
var next_id := 1
var tick_n := 0
var time := 0.0
var rng := RandomNumberGenerator.new()
var occupancy := PackedInt32Array()   ## building id per tile (0 = none)
var winner := -1
var path_budget := 0
var record_events := true
var profile := false
var perf := {}                ## system -> accumulated usec
var _hash := {}
var _bhash := {}
var _bhash_dirty := true
var _dead: Array = []
var paved := PackedByteArray()  ## army + 1 per paved tile (Paving)
var pave_jobs: Array = []       ## paving blueprints (Paving)
var pave_version := 0
var paved_log := PackedInt32Array()  ## tile indices in the order they were paved (presentation)


static func create(p_seed: int = 1, armies_n: int = 2) -> SimWorld:
	var w := SimWorld.new()
	w.rng.seed = p_seed
	w.map = MapGenerator.generate(p_seed)
	w.nav = Navigation.new(w.map)
	w.occupancy.resize(w.map.w * w.map.h)
	w.paved.resize(w.map.w * w.map.h)
	var names := ["Bastion Directorate", "Ashkar Consortium"]
	var colors := [Color(0.25, 0.45, 0.85), Color(0.82, 0.22, 0.16)]
	for i in armies_n:
		var a := Army.new(i, names[i % 2] if i < 2 else "Army %d" % (i + 1), colors[i % 2], w.map.w, w.map.h)
		w.armies.append(a)
	return w


## Standard skirmish opening: Industrial Command, two construction vehicles.
func setup_start(slot: int) -> void:
	var a: Army = armies[slot]
	var t: Vector2i = map.starts[slot]
	var hq := place_building(slot, "hq", t, true)
	a.hq_id = hq.id
	Personnel.fill_vacancies(self, a)
	var c := hq.pos
	var dir := (Vector2(128, 128) - c).normalized()
	spawn_unit(slot, "constructor", c + dir * 5.5 + dir.orthogonal() * 1.5)
	spawn_unit(slot, "constructor", c + dir * 5.5 - dir.orthogonal() * 1.5)


func army(i: int) -> Army:
	return armies[i]


func get_entity(id: int) -> SimEntity:
	var e: SimEntity = entities.get(id)
	if e == null or not e.alive:
		return null
	return e


func hq(army_i: int) -> SimBuilding:
	return get_entity(armies[army_i].hq_id) as SimBuilding


func heartland_center(army_i: int) -> Vector2:
	var h := hq(army_i)
	if h == null:
		return Vector2(-9999, -9999)
	return h.pos


func in_heartland(army_i: int, p: Vector2) -> bool:
	return p.distance_to(heartland_center(army_i)) <= Defs.HEARTLAND_RADIUS


func spawn_unit(army_i: int, type: String, p: Vector2) -> SimUnit:
	var u := SimUnit.new(next_id, army_i, type, p)
	next_id += 1
	if not u.is_air():
		var t := nav.nearest_open(u.move_class, Vector2i(int(p.x), int(p.y)), 12)
		if t.x >= 0 and not nav.is_open(u.move_class, int(p.x), int(p.y)):
			u.pos = Vector2(t.x + 0.5, t.y + 0.5)
			u.prev_pos = u.pos
			u.home = u.pos
	if u.type == "survey":
		u.auto_survey = true
	entities[u.id] = u
	units.append(u)
	emit("spawn", {"id": u.id})
	return u


## Places a structure (construction site unless `complete`). No validation:
## Commands.can_place() checks placement rules.
func place_building(army_i: int, type: String, t: Vector2i, complete: bool = false) -> SimBuilding:
	var b := SimBuilding.new(next_id, army_i, type, t)
	next_id += 1
	if armies[army_i].has_tech("reinforced_concrete"):
		b.max_hp *= 1.3
	if complete:
		b.built = true
		b.progress = 1.0
		b.hp = b.max_hp
	else:
		b.hp = b.max_hp * 0.05
	entities[b.id] = b
	buildings.append(b)
	for y in range(t.y, t.y + b.size.y):
		for x in range(t.x, t.x + b.size.x):
			occupancy[y * map.w + x] = b.id
	nav.set_blocked(Rect2i(t, b.size), true)
	_bhash_dirty = true
	_evict_units(b)
	emit("place", {"id": b.id})
	return b


## Units standing on a new footprint step aside.
func _evict_units(b: SimBuilding) -> void:
	for u in units_near(b.pos, maxf(b.size.x, b.size.y)):
		if u.is_air() or not b.contains_tile(int(u.pos.x), int(u.pos.y)):
			continue
		var t := nav.nearest_open(u.move_class, Vector2i(int(u.pos.x), int(u.pos.y)), 10)
		if t.x >= 0:
			u.pos = Vector2(t.x + 0.5, t.y + 0.5)
			u.prev_pos = u.pos
			u.clear_path()


func complete_building(b: SimBuilding) -> void:
	b.built = true
	b.progress = 1.0
	b.hp = maxf(b.hp, b.max_hp * 0.98)
	emit("built", {"id": b.id})
	if b.def.has("free_unit"):
		var exit := Production.exit_point(self, b, Defs.MOVE_TRACKED)
		spawn_unit(b.army, b.def.free_unit, exit)
	Personnel.fill_vacancies(self, armies[b.army])
	PowerGrid.update(self, armies[b.army])
	notify(b.army, "%s complete" % b.def.name, b.pos, "built")


func building_at(x: int, y: int) -> SimBuilding:
	if not map.in_bounds(x, y):
		return null
	var id := occupancy[y * map.w + x]
	if id == 0:
		return null
	return get_entity(id) as SimBuilding


func emit(type: String, data: Dictionary) -> void:
	if not record_events:
		return
	data["type"] = type
	events.append(data)


var _attack_warned := {}  ## army -> [time, pos] of the last "under attack" alert


func notify(army_i: int, text: String, p: Vector2 = Vector2.INF, kind: String = "info") -> void:
	emit("notify", {"army": army_i, "text": text, "pos": p, "kind": kind})


func drain_events() -> Array:
	var e := events
	events = []
	return e


# --- Spatial queries ---------------------------------------------------------

func _rebuild_hash() -> void:
	_hash.clear()
	for u in units:
		var k := (int(u.pos.x) / HASH) + (int(u.pos.y) / HASH) * 1024
		var arr: Array = _hash.get(k, [])
		if arr.is_empty():
			_hash[k] = arr
		arr.append(u)
	if _bhash_dirty:
		_bhash.clear()
		for b in buildings:
			var k0: int = (b.tile.x / HASH) + (b.tile.y / HASH) * 1024
			var k1: int = ((b.tile.x + b.size.x) / HASH) + ((b.tile.y + b.size.y) / HASH) * 1024
			for k in [k0, k1, (b.tile.x / HASH) + ((b.tile.y + b.size.y) / HASH) * 1024, ((b.tile.x + b.size.x) / HASH) + (b.tile.y / HASH) * 1024]:
				var arr: Array = _bhash.get(k, [])
				if arr.is_empty():
					_bhash[k] = arr
				if not arr.has(b):
					arr.append(b)
		_bhash_dirty = false


func units_near(p: Vector2, r: float) -> Array:
	var out := []
	var x0 := int(p.x - r) / HASH
	var x1 := int(p.x + r) / HASH
	var y0 := int(p.y - r) / HASH
	var y1 := int(p.y + r) / HASH
	var r2 := r * r
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var arr = _hash.get(cx + cy * 1024)
			if arr == null:
				continue
			for u in arr:
				if u.alive and u.pos.distance_squared_to(p) <= r2:
					out.append(u)
	return out


func buildings_near(p: Vector2, r: float) -> Array:
	var out := []
	var x0 := int(p.x - r) / HASH
	var x1 := int(p.x + r) / HASH
	var y0 := int(p.y - r) / HASH
	var y1 := int(p.y + r) / HASH
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var arr = _bhash.get(cx + cy * 1024)
			if arr == null:
				continue
			for b in arr:
				if b.alive and b.dist_to(p) <= r and not out.has(b):
					out.append(b)
	return out


# --- Damage -----------------------------------------------------------------

func damage(target: SimEntity, amount: float, source: SimEntity) -> void:
	if not target.alive or amount <= 0.0:
		return
	target.hp -= amount
	target.last_hit_time = time
	if source != null:
		target.last_attacker = source.id
	if target is SimBuilding:
		Personnel.casualties(self, target, amount)
		if target.army == 0 or target.army == 1:
			if time - float(target.get_meta("warned", -100.0)) > 20.0:
				target.set_meta("warned", time)
				# One alert per area: a wall line under fire is one event.
				var last: Array = _attack_warned.get(target.army, [-100.0, Vector2.INF])
				if time - float(last[0]) > 15.0 or target.pos.distance_to(last[1]) > 20.0:
					_attack_warned[target.army] = [time, target.pos]
					notify(target.army, "%s under attack" % target.def.name, target.pos, "attack")
	if target.hp <= 0.0:
		kill(target, source)


func kill(e: SimEntity, source: SimEntity) -> void:
	if not e.alive:
		return
	e.alive = false
	e.hp = 0.0
	_dead.append(e)
	var a: Army = armies[e.army]
	if source != null and source.army != e.army:
		armies[source.army].stats.kills += 1
		if source is SimUnit:
			source.kills += 1
	if e is SimBuilding:
		var b := e as SimBuilding
		a.stats.buildings_lost += 1
		Personnel.building_lost(self, b)
		for y in range(b.tile.y, b.tile.y + b.size.y):
			for x in range(b.tile.x, b.tile.x + b.size.x):
				occupancy[y * map.w + x] = 0
		nav.set_blocked(Rect2i(b.tile, b.size), false)
		_bhash_dirty = true
		emit("destroyed", {"id": b.id, "building": true, "etype": b.type, "army": b.army,
			"pos": b.pos, "size": b.size, "built": b.built})
		if b.built:
			notify(b.army, "%s destroyed" % b.def.name, b.pos, "loss")
		if b.id == a.hq_id:
			a.defeated = true
			notify(b.army, "Industrial Command lost", b.pos, "loss")
		PowerGrid.update(self, a)
	else:
		a.stats.units_lost += 1
		emit("destroyed", {"id": e.id, "building": false, "etype": e.type, "army": e.army,
			"pos": e.pos, "air": e.is_air()})


func _remove_dead() -> void:
	if _dead.is_empty():
		return
	for e in _dead:
		entities.erase(e.id)
		if e is SimBuilding:
			buildings.erase(e)
		else:
			units.erase(e)
	_dead.clear()


# --- Tick -------------------------------------------------------------------

func tick() -> void:
	if winner >= 0:
		return
	tick_n += 1
	time += Defs.TICK
	path_budget = PATH_BUDGET
	nav.now = time
	var t0 := 0
	if profile:
		t0 = Time.get_ticks_usec()
	for u in units:
		u.prev_pos = u.pos
		u.prev_facing = u.facing
	_rebuild_hash()
	_mark("hash", t0)
	if tick_n % 5 == 0:
		t0 = _now()
		for a in armies:
			PowerGrid.update(self, a)
		_mark("power", t0)
	if tick_n % 10 == 0:
		t0 = _now()
		for a in armies:
			Personnel.update(self, a, 1.0)
			Research.update(self, a, 1.0)
		_mark("personnel_research", t0)
	if tick_n % 3 == 0:
		t0 = _now()
		for a in armies:
			Intel.update(self, a)
		_mark("fog", t0)
	if tick_n % 5 == 2:
		t0 = _now()
		Survey.update(self, 0.5)
		_mark("survey", t0)
	t0 = _now()
	for b in buildings:
		if b.alive:
			Production.update(self, b, Defs.TICK)
	_mark("production", t0)
	t0 = _now()
	for u in units:
		if u.alive:
			UnitControl.update(self, u, Defs.TICK)
	_mark("units", t0)
	t0 = _now()
	Combat.update(self, Defs.TICK)
	_mark("combat", t0)
	_remove_dead()
	if tick_n % 10 == 5:
		_check_victory()


func _now() -> int:
	return Time.get_ticks_usec() if profile else 0


func _mark(key: String, t0: int) -> void:
	if profile:
		perf[key] = perf.get(key, 0) + Time.get_ticks_usec() - t0


func _check_victory() -> void:
	var alive := []
	for a in armies:
		if not a.defeated:
			alive.append(a.index)
	if alive.size() == 1 and armies.size() > 1:
		winner = alive[0]
		emit("game_over", {"winner": winner})


## Personnel currently assigned to structures.
func crew_count(army_i: int) -> int:
	var n := 0
	for b in buildings:
		if b.army == army_i and b.alive:
			n += b.crew.size()
	return n


func army_buildings(army_i: int, type: String = "", built_only: bool = true) -> Array:
	var out := []
	for b in buildings:
		if b.alive and b.army == army_i and (type == "" or b.type == type) and (b.built or not built_only):
			out.append(b)
	return out


func army_units(army_i: int, type: String = "") -> Array:
	var out := []
	for u in units:
		if u.alive and u.army == army_i and (type == "" or u.type == type):
			out.append(u)
	return out


## Is entity e visible to army a (own entities always are)?
func visible_to(a: int, e: SimEntity) -> bool:
	if e.army == a:
		return true
	if e is SimBuilding:
		var b := e as SimBuilding
		var fog: FogOfWar = armies[a].fog
		for p in [b.pos, Vector2(b.tile), Vector2(b.tile + b.size - Vector2i.ONE)]:
			if fog.is_visible(p):
				return true
		return false
	return armies[a].fog.is_visible(e.pos)

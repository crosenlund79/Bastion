class_name UnitControl
extends RefCounted
## Executes unit orders and standing behaviour: movement along paths with
## turning and separation, attack / attack-move / patrol / guard, stances and
## hold position, construction and repair, harvesting and surveying.
##
## Order dictionaries ("t" = type):
##   move {p, fs}   amove {p, fs}   attack {id}   patrol {pts, i}   guard {id}
##   build {site}   repair {id}     survey {pts, i}   assist {id} (production)
##   pave {job, tile, prog} (Paving)   any order may carry "auto" (Auto Assist)

const TURN := {Defs.MOVE_WHEELED: 3.6, Defs.MOVE_TRACKED: 2.4, Defs.MOVE_LEGGED: 4.5, Defs.MOVE_AIR: 2.2}
const LEASH_AGGRESSIVE := 14.0
const LEASH_DEFENSIVE := 5.0
const BUILD_REACH := 3.0


static func update(world: SimWorld, u: SimUnit, dt: float) -> void:
	u.moving = false
	u.work_id = -1
	u.work_tile = Vector2i(-1, -1)
	var o := u.current_order()
	if o.get("auto", false) and u.is_constructor() and (world.tick_n + u.id) % 10 == 3 and AutoAssist.should_drop(world, u, o):
		finish(u)
		o = u.current_order()
	if o.is_empty():
		_idle(world, u, dt)
	else:
		match o.t:
			"move":
				if go_to(world, u, o.p, 0.5 if not u.is_air() else 1.0, dt, o.get("fs", 0.0)):
					if _turned(u, o, dt):
						finish(u)
			"amove":
				if not _engage(world, u, dt, u.vision + 1.0, u.pos, 999.0):
					if go_to(world, u, o.p, 0.8, dt, o.get("fs", 0.0)):
						if _turned(u, o, dt):
							finish(u)
			"attack":
				_attack(world, u, o, dt)
			"patrol":
				_patrol(world, u, o, dt)
			"guard":
				_guard(world, u, o, dt)
			"build":
				_build(world, u, o, dt)
			"repair":
				_repair(world, u, o, dt)
			"assist":
				_assist(world, u, o, dt)
			"pave":
				Paving.work(world, u, o, dt)
			"survey":
				_survey(world, u, o, dt)
			_:
				finish(u)
	if not u.is_air() and (world.tick_n + u.id) % 2 == 0:
		_separate(world, u)


## Formation facing on arrival (move orders with "face"): true once turned.
static func _turned(u: SimUnit, o: Dictionary, dt: float) -> bool:
	if not o.has("face"):
		return true
	var f: Vector2 = o.face
	_face(u, u.pos + f, dt)
	return absf(angle_difference(u.facing, f.angle())) < 0.12 or u.orders.size() > 1


static func finish(u: SimUnit) -> void:
	if not u.orders.is_empty():
		u.orders.pop_front()
	u.home = u.pos
	u.clear_path()
	if u.orders.is_empty():
		u.target_id = -1


# --- Idle behaviour -----------------------------------------------------------

static func _idle(world: SimWorld, u: SimUnit, dt: float) -> void:
	if u.is_harvester():
		Harvesting.update(world, u, dt)
		return
	if u.is_constructor():
		if (world.tick_n + u.id) % 10 == 0:
			_auto_repair(world, u)
			if u.orders.is_empty() and u.auto_assist:
				AutoAssist.find_work(world, u)
		return
	if u.type == "survey":
		if u.auto_survey and (world.tick_n + u.id) % 10 == 0:
			var rect := Survey.next_region(world, world.armies[u.army], u.pos)
			if rect.size.x > 0.0:
				u.orders.append({"t": "survey", "pts": Survey.sweep(rect, Survey.scan_radius(world.armies[u.army]) * 1.6), "i": 0, "auto": true})
				return
		_hover(world, u, dt)
		return
	if not u.has_weapons() or u.stance == SimUnit.STANCE_HOLD_FIRE:
		_hover(world, u, dt)
		return
	if u.hold:
		return # weapons fire at whatever comes into range (Combat)
	var engaged := false
	if u.stance == SimUnit.STANCE_AGGRESSIVE:
		engaged = _engage(world, u, dt, u.vision + 1.0, u.home, LEASH_AGGRESSIVE)
	else:
		engaged = _engage(world, u, dt, u.max_range() + 1.5, u.home, LEASH_DEFENSIVE)
	if not engaged:
		if u.pos.distance_to(u.home) > 1.5 and not u.is_air():
			go_to(world, u, u.home, 1.0, dt)
		else:
			_hover(world, u, dt)


static func _hover(world: SimWorld, u: SimUnit, dt: float) -> void:
	if u.is_air():
		if u.type == "fighter":
			_orbit(world, u, u.home, 5.0, dt)
		elif u.pos.distance_to(u.home) > 1.0:
			go_to(world, u, u.home, 0.8, dt)


static func _auto_repair(world: SimWorld, u: SimUnit) -> void:
	for b in world.buildings_near(u.pos, 10.0):
		if b.army == u.army and b.built and b.hp < b.max_hp * 0.97 and world.time - b.last_hit_time > 3.0:
			u.orders.append({"t": "repair", "id": b.id, "auto": true})
			return


# --- Combat behaviour -----------------------------------------------------------

## Engage the best visible enemy within `acquire_r` (keeping within `leash_r` of
## `leash`). Returns true while engaging (movement handled here).
static func _engage(world: SimWorld, u: SimUnit, dt: float, acquire_r: float, leash: Vector2, leash_r: float) -> bool:
	if not u.has_weapons() or u.stance == SimUnit.STANCE_HOLD_FIRE:
		return false
	var t := world.get_entity(u.target_id)
	if t != null and (t.army == u.army or not Combat.can_attack(u, t) or not world.visible_to(u.army, t)
			or _dist(u, t) > acquire_r + 4.0 or t.pos.distance_to(leash) > leash_r + u.max_range()):
		t = null
	if t == null:
		u.target_id = -1
		# A weapon already tracking something in range is the cheapest pick.
		for w in u.weapons:
			var wt := world.get_entity(w.tgt) if w.tgt >= 0 else null
			if wt != null and wt.army != u.army and Combat.can_attack(u, wt) and world.visible_to(u.army, wt):
				t = wt
				break
	if t == null:
		if (world.tick_n + u.id) % 6 != 0:
			return false
		t = Combat.acquire(world, u, u.pos, acquire_r)
		if t == null or t.pos.distance_to(leash) > leash_r + u.max_range():
			return false
		u.target_id = t.id
	var rng := Combat.engage_range(world, u, t)
	var d := _dist(u, t)
	if u.is_air():
		if u.type == "fighter":
			_orbit(world, u, t.pos, 3.5, dt)
		elif d > rng * 0.8:
			go_to(world, u, t.pos, rng * 0.7, dt)
		else:
			_face(u, t.pos, dt)
		return true
	if d > rng * 0.92:
		if u.hold:
			return false
		go_to(world, u, t.pos, rng * 0.8, dt)
	else:
		u.clear_path()
		_face(u, t.pos, dt)
	return true


static func _dist(u: SimEntity, t: SimEntity) -> float:
	if t is SimBuilding:
		return t.dist_to(u.pos)
	return u.pos.distance_to(t.pos)


static func _attack(world: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var t := world.get_entity(o.id)
	if t == null or t.army == u.army or not Combat.can_attack(u, t):
		finish(u)
		return
	var visible := world.visible_to(u.army, t)
	if not visible and not (t is SimBuilding and world.armies[u.army].known_buildings.has(t.id)):
		# Lost sight: go to the last position and give up if nothing is there.
		if go_to(world, u, o.get("last", t.pos), 1.5, dt):
			finish(u)
		return
	o["last"] = t.pos
	u.target_id = t.id
	var rng := Combat.engage_range(world, u, t)
	if u.is_air() and u.type == "fighter":
		_orbit(world, u, t.pos, 3.5, dt)
		return
	if _dist(u, t) > rng * 0.92:
		go_to(world, u, t.pos, rng * 0.8, dt)
	else:
		u.clear_path()
		_face(u, t.pos, dt)


static func _patrol(world: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var pts: Array = o.pts
	if pts.is_empty():
		finish(u)
		return
	if _engage(world, u, dt, u.vision + 1.0, u.pos, LEASH_AGGRESSIVE):
		return
	var i: int = o.i % pts.size()
	if go_to(world, u, pts[i], 1.2, dt):
		o.i = (i + 1) % pts.size()
		u.clear_path()


static func _guard(world: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var g := world.get_entity(o.id)
	if g == null or g.army != u.army:
		finish(u)
		return
	# Protect the guarded: engage threats near it, then return.
	if u.has_weapons():
		var t := world.get_entity(u.target_id)
		if t == null or t.pos.distance_to(g.pos) > 12.0 or not world.visible_to(u.army, t):
			u.target_id = -1
			if (world.tick_n + u.id) % 4 == 0:
				t = Combat.acquire(world, u, g.pos, 10.0)
				if t != null:
					u.target_id = t.id
		if t != null:
			var rng := Combat.engage_range(world, u, t)
			if u.is_air() and u.type == "fighter":
				_orbit(world, u, t.pos, 3.5, dt)
			elif _dist(u, t) > rng * 0.92:
				go_to(world, u, t.pos, rng * 0.8, dt)
			else:
				_face(u, t.pos, dt)
			return
	var follow := 3.0 if not (g is SimBuilding) else 2.0 + maxf(g.size.x, g.size.y) * 0.6
	if u.is_air() and u.type == "fighter":
		_orbit(world, u, g.pos, 4.0, dt)
	elif _dist(u, g) > follow:
		go_to(world, u, g.pos, follow * 0.8, dt)


static func _survey(world: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var pts: PackedVector2Array = o.pts
	if o.i >= pts.size():
		finish(u)
		return
	if go_to(world, u, pts[o.i], 1.5, dt):
		o.i += 1


# --- Construction ----------------------------------------------------------------

static func approach_point(world: SimWorld, u: SimUnit, b: SimBuilding) -> Vector2:
	# Open tiles around the footprint, nearest to the unit first; the first
	# one the unit can actually reach wins (sites on cliffs may only be
	# reachable from one side).
	var cands: Array = []
	for y in range(b.tile.y - 2, b.tile.y + b.size.y + 2):
		for x in range(b.tile.x - 2, b.tile.x + b.size.x + 2):
			if b.contains_tile(x, y) or not world.nav.is_open(u.move_class, x, y):
				continue
			cands.append(Vector2(x + 0.5, y + 0.5))
	cands.sort_custom(func(p, q): return p.distance_squared_to(u.pos) < q.distance_squared_to(u.pos))
	for i in mini(cands.size(), 4):
		if world.nav.reachable(u.move_class, u.pos, cands[i]):
			return cands[i]
	return Vector2.INF


static func _build(world: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var site := world.get_entity(o.site) as SimBuilding
	if site == null or site.built:
		finish(u)
		return
	if site.dist_to(u.pos) > BUILD_REACH:
		if not o.has("ap"):
			o["ap"] = approach_point(world, u, site)
			o["tries"] = 0
		if o.ap == Vector2.INF or int(o.tries) > 3:
			_unreachable(world, u, o, site, "%s site cannot be reached" % site.def.name)
			return
		if go_to(world, u, o.ap, 0.4, dt) and site.dist_to(u.pos) > BUILD_REACH:
			o["tries"] = int(o.tries) + 1
			o["ap"] = approach_point(world, u, site)
		return
	_face(u, site.pos, dt)
	var army: Army = world.armies[u.army]
	var dp := minf(dt / float(site.def.time), 1.0 - site.progress)
	var why := army.try_spend(site.def.cost, dp)
	if why != "":
		site.stalled = why
		return
	site.stalled = ""
	u.work_id = site.id
	site.progress += dp
	site.hp = minf(site.max_hp, site.hp + site.max_hp * dp * 0.95)
	if world.tick_n % 5 == 0:
		world.emit("building_work", {"id": u.id, "site": site.id})
	if site.progress >= 0.9999:
		world.complete_building(site)
		finish(u)


## A target out of reach: tell the player about their own orders; automatic
## ones (Auto Assist) quietly skip the target for a while instead of retrying
## the path search every few ticks.
static func _unreachable(world: SimWorld, u: SimUnit, o: Dictionary, target: SimBuilding, text: String) -> void:
	if o.get("auto", false):
		u.auto_avoid[target.id] = world.time + AutoAssist.AVOID_TIME
	else:
		world.notify(u.army, text, target.pos, "error")
	finish(u)


static func _repair(world: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var b := world.get_entity(o.id) as SimBuilding
	if b == null or b.army != u.army or not b.built or b.hp >= b.max_hp - 0.5:
		finish(u)
		return
	if b.dist_to(u.pos) > BUILD_REACH:
		if o.get("auto", false) and b.dist_to(u.pos) > 14.0:
			finish(u)
			return
		if not o.has("ap"):
			o["ap"] = approach_point(world, u, b)
		if o.ap == Vector2.INF or (go_to(world, u, o.ap, 0.4, dt) and b.dist_to(u.pos) > BUILD_REACH):
			finish(u)
		return
	_face(u, b.pos, dt)
	var dp := minf(dt / (float(b.def.time) * 1.5 + 6.0), (b.max_hp - b.hp) / b.max_hp)
	var cost := {"ore": b.def.cost.ore * 0.3, "rare": 0.0}
	if world.armies[u.army].try_spend(cost, dp) == "":
		b.hp = minf(b.max_hp, b.hp + b.max_hp * dp)
		u.work_id = b.id


## Assist a production building (Operation 002 #002): stand by in reach;
## Production.update counts the constructor while the building is producing.
## The order persists (also while the factory is idle) until replaced; a
## damaged factory is repaired first.
static func _assist(world: SimWorld, u: SimUnit, o: Dictionary, dt: float) -> void:
	var b := world.get_entity(int(o.id)) as SimBuilding
	if b == null or b.army != u.army or not b.built or not b.def.has("produces"):
		finish(u)
		return
	if b.dist_to(u.pos) > BUILD_REACH:
		if not o.has("ap"):
			o["ap"] = approach_point(world, u, b)
			o["tries"] = 0
		if o.ap == Vector2.INF or int(o.tries) > 3:
			_unreachable(world, u, o, b, "%s cannot be reached for assistance" % b.def.name)
			return
		if go_to(world, u, o.ap, 0.4, dt) and b.dist_to(u.pos) > BUILD_REACH:
			o["tries"] = int(o.tries) + 1
			o["ap"] = approach_point(world, u, b)
		return
	o.erase("ap")
	_face(u, b.pos, dt)
	if b.assist_n > 0: # production ran earlier this tick and counted us
		u.work_id = b.id
	if b.hp < b.max_hp * 0.97 and world.time - b.last_hit_time > 3.0:
		u.orders.push_front({"t": "repair", "id": b.id})


# --- Movement ------------------------------------------------------------------

static func _face(u: SimUnit, p: Vector2, dt: float) -> void:
	var want := (p - u.pos).angle()
	u.facing = rotate_toward(u.facing, want, TURN[u.move_class] * dt)


## Move towards `target`; returns true on arrival within `tol` (or when no
## closer approach is possible). Paths are requested within the tick budget.
static func go_to(world: SimWorld, u: SimUnit, target: Vector2, tol: float, dt: float, fs: float = 0.0) -> bool:
	if u.is_air():
		return _fly(world, u, target, tol, dt)
	var d := u.pos.distance_to(target)
	if d <= tol:
		u.clear_path()
		return true
	if u.path.is_empty() or u.path_goal.distance_to(target) > maxf(1.5, d * 0.25):
		# Recently found unreachable: treat as arrived for a while rather than
		# searching again every tick.
		if u.path_fail_goal.distance_to(target) < 2.0 and world.time - u.path_fail_t < 3.0:
			return true
		if world.path_budget <= 0:
			return false
		world.path_budget -= 1
		u.path = world.nav.find_path(u.move_class, u.pos, target)
		u.path_i = 0
		u.path_goal = target
		u.stuck_t = 0.0
		u.last_progress_pos = u.pos
		if u.path.is_empty():
			u.path_fail_goal = target
			u.path_fail_t = world.time
			return true # unreachable: give up
		if u.path[u.path.size() - 1].distance_to(target) > tol + 1.5:
			u.path_fail_goal = target
			u.path_fail_t = world.time
	while u.path_i < u.path.size():
		var wp: Vector2 = u.path[u.path_i]
		var last := u.path_i == u.path.size() - 1
		var reach := tol if last else 0.7
		if u.pos.distance_to(wp) <= reach:
			u.path_i += 1
		else:
			break
	if u.path_i >= u.path.size():
		u.clear_path()
		return true # reached the end of a (possibly partial) path
	_step(world, u, u.path[u.path_i], dt, fs)
	# Stuck detection.
	u.stuck_t += dt
	if u.stuck_t >= 1.5:
		var moved := u.pos.distance_to(u.last_progress_pos)
		u.stuck_t = 0.0
		u.last_progress_pos = u.pos
		if moved < u.speed * 0.25:
			u.stuck_count += 1
			if u.stuck_count >= 3 and d < 4.0:
				u.stuck_count = 0
				u.clear_path()
				return true
			u.path = PackedVector2Array() # re-plan
		else:
			u.stuck_count = 0
	return false


static func _step(world: SimWorld, u: SimUnit, wp: Vector2, dt: float, fs: float) -> void:
	var to := wp - u.pos
	var want := to.angle()
	u.facing = rotate_toward(u.facing, want, TURN[u.move_class] * dt)
	var diff := absf(angle_difference(u.facing, want))
	var spd := u.speed * world.map.speed_mult(u.move_class, int(u.pos.x), int(u.pos.y))
	if fs > 0.0 and fs < spd:
		spd = fs
	if diff > 1.1:
		spd *= 0.1
	else:
		spd *= maxf(0.25, cos(diff))
	var step := minf(spd * dt, to.length())
	var mv := Vector2.from_angle(u.facing) * step
	if u.move_class == Defs.MOVE_LEGGED or diff < 0.25:
		mv = to.normalized() * step # walkers side-step precisely
	_try_move(world, u, u.pos + mv)
	u.moving = true


static func _try_move(world: SimWorld, u: SimUnit, np: Vector2) -> void:
	if world.nav.is_open(u.move_class, int(np.x), int(np.y)):
		u.pos = np
		return
	var a := Vector2(np.x, u.pos.y)
	if world.nav.is_open(u.move_class, int(a.x), int(a.y)):
		u.pos = a
		return
	var b := Vector2(u.pos.x, np.y)
	if world.nav.is_open(u.move_class, int(b.x), int(b.y)):
		u.pos = b


## Soft separation between ground units.
static func _separate(world: SimWorld, u: SimUnit) -> void:
	var push := Vector2.ZERO
	for o in world.units_near(u.pos, u.radius + 0.9):
		if o == u or o.is_air():
			continue
		var dv: Vector2 = u.pos - o.pos
		var dist := dv.length()
		var min_d: float = (u.radius + o.radius) * 0.95
		if dist >= min_d:
			continue
		if dist < 0.001:
			dv = Vector2.from_angle(float(u.id))
			dist = 0.001
		var w := 0.5
		if u.moving and not o.moving:
			w = 0.25 # moving units squeeze past idle ones
		elif o.moving and not u.moving:
			w = 0.75
		if o.is_harvester() and o.h_state == SimUnit.H_UNLOAD:
			w = 1.0
		push += dv / dist * (min_d - dist) * w
	if push == Vector2.ZERO:
		return
	if u.is_harvester() and u.h_state == SimUnit.H_UNLOAD:
		return
	push = (push * 2.0).limit_length(0.36) # runs every other tick
	_try_move(world, u, u.pos + push)


static func _fly(world: SimWorld, u: SimUnit, target: Vector2, tol: float, dt: float) -> bool:
	var to := target - u.pos
	var d := to.length()
	if d <= tol:
		return true
	var want := to.angle()
	var turn: float = TURN[Defs.MOVE_AIR] * (0.8 if u.type == "fighter" else 1.4)
	u.facing = rotate_toward(u.facing, want, turn * dt)
	var diff := absf(angle_difference(u.facing, want))
	var spd := u.speed
	if u.type != "fighter" and diff > 0.8:
		spd *= 0.35
	var mv := Vector2.from_angle(u.facing) * minf(spd * dt, d + 1.0)
	if u.type != "fighter" and d < 3.0:
		mv = to.normalized() * minf(spd * dt, d)
	# Light separation between aircraft.
	for o in world.units_near(u.pos, 1.6):
		if o != u and o.is_air():
			var dv: Vector2 = u.pos - o.pos
			if dv.length() > 0.01:
				mv += dv.normalized() * 0.04
	u.pos = (u.pos + mv).clamp(Vector2(1, 1), Vector2(world.map.w - 1, world.map.h - 1))
	u.moving = true
	return false


## Fighters circle a point at their cruising speed.
static func _orbit(world: SimWorld, u: SimUnit, c: Vector2, r: float, dt: float) -> void:
	u.orbit_angle += dt * u.speed / maxf(r, 1.0) * 0.8
	var p := c + Vector2.from_angle(u.orbit_angle) * r
	_fly(world, u, p, 0.3, dt)
